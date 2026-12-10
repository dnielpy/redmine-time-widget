import Foundation

/// Hoy y la semana actual (lunes a domingo) en la zona horaria del Mac.
struct StatsPeriod: Sendable {
    let now: Date
    let todayStart: Date
    let weekStart: Date
    let calendar: Calendar

    init(now: Date = .now, calendar: Calendar = .mondayFirst) {
        self.now = now
        self.calendar = calendar
        self.todayStart = calendar.startOfDay(for: now)
        self.weekStart = calendar.dateInterval(of: .weekOfYear, for: now)?.start ?? calendar.startOfDay(for: now)
    }

    var todayString: String { dayString(todayStart) }
    var weekStartString: String { dayString(weekStart) }

    /// Inicio del día siguiente: el widget se refresca a medianoche para poner "hoy" a cero.
    var nextMidnight: Date { calendar.date(byAdding: .day, value: 1, to: todayStart) ?? now.addingTimeInterval(86_400) }

    func dayString(_ date: Date) -> String {
        let formatter = DateFormatter()
        formatter.calendar = calendar
        formatter.timeZone = calendar.timeZone
        formatter.locale = Locale(identifier: "en_US_POSIX")
        formatter.dateFormat = "yyyy-MM-dd"
        return formatter.string(from: date)
    }
}

extension Calendar {
    /// Gregoriano con semanas ISO (empiezan el lunes).
    static var mondayFirst: Calendar {
        var calendar = Calendar(identifier: .gregorian)
        calendar.firstWeekday = 2
        calendar.minimumDaysInFirstWeek = 4
        calendar.timeZone = .current
        calendar.locale = .current
        return calendar
    }
}

struct HoursSummary: Equatable, Sendable {
    var today: Double
    var week: Double
}

struct StatsService: Sendable {
    let client: RedmineClient

    // MARK: Hours

    func hours(period: StatsPeriod = StatsPeriod()) async throws -> HoursSummary {
        let entries = try await client.myTimeEntries(from: period.weekStartString, to: period.todayString)
        return Self.summarize(entries, today: period.todayString)
    }

    static func summarize(_ entries: [TimeEntry], today: String) -> HoursSummary {
        let week = entries.reduce(0) { $0 + $1.hours }
        let todayHours = entries.filter { $0.spentOn == today }.reduce(0) { $0 + $1.hours }
        return HoursSummary(today: todayHours, week: week)
    }

    // MARK: Counts

    /// Tickets asignados a mí en cualquiera de los estados dados.
    func assignedCount(statuses: Set<Int>) async throws -> Int {
        try await withThrowingTaskGroup(of: Int.self) { group in
            for status in statuses {
                group.addTask {
                    try await client.issueCount(["assigned_to_id": "me", "status_id": String(status)])
                }
            }
            return try await group.reduce(0, +)
        }
    }

    // MARK: Resolved

    /// Tickets que *yo* pasé a un estado "resuelto" hoy y en lo que va de semana.
    ///
    /// Redmine no guarda una fecha de resolución para estados que no cierran (p. ej. DONE),
    /// así que se mira el historial (journals) de los tickets candidatos y se busca el cambio
    /// de estado hecho por el usuario actual.
    func resolvedCounts(me: Int, resolved: Set<Int>, period: StatsPeriod = StatsPeriod()) async throws -> (today: Int, week: Int) {
        guard !resolved.isEmpty else { return (0, 0) }

        // 1. Candidatos: tickets hoy en un estado resuelto, tocados esta semana, asignados a mí o actualizados por mí.
        let since = ">=" + period.weekStartString
        var candidateIDs = Set<Int>()
        try await withThrowingTaskGroup(of: [IssueSummary].self) { group in
            for status in resolved {
                group.addTask {
                    try await client.issues(["assigned_to_id": "me", "status_id": String(status), "updated_on": since])
                }
                group.addTask {
                    // `updated_by` existe desde Redmine 3.4; si el servidor no lo soporta, se ignora.
                    (try? await client.issues(["updated_by": "me", "status_id": String(status), "updated_on": since])) ?? []
                }
            }
            for try await issues in group {
                candidateIDs.formUnion(issues.map(\.id))
            }
        }

        // 2. Historial de cada candidato, en tandas de 6 peticiones en paralelo.
        let ids = Array(candidateIDs)
        var dates: [Date] = []
        for batchStart in stride(from: 0, to: ids.count, by: 6) {
            let batch = ids[batchStart..<min(batchStart + 6, ids.count)]
            let found = try await withThrowingTaskGroup(of: Date?.self) { group -> [Date] in
                for id in batch {
                    group.addTask {
                        let issue = try await client.issueWithJournals(id)
                        return Self.resolutionDate(journals: issue.journals ?? [], me: me, resolved: resolved, since: period.weekStart)
                    }
                }
                var result: [Date] = []
                for try await date in group {
                    if let date { result.append(date) }
                }
                return result
            }
            dates += found
        }

        let week = dates.count
        let today = dates.filter { $0 >= period.todayStart }.count
        return (today, week)
    }

    /// Último momento (desde `since`) en que `me` movió el ticket de un estado no resuelto a uno resuelto.
    static func resolutionDate(journals: [Journal], me: Int, resolved: Set<Int>, since: Date) -> Date? {
        journals
            .filter { $0.user?.id == me && $0.createdOn >= since }
            .filter { journal in
                (journal.details ?? []).contains { detail in
                    guard detail.property == "attr", detail.name == "status_id",
                          let newValue = detail.newValue.flatMap(Int.init), resolved.contains(newValue)
                    else { return false }
                    let oldValue = detail.oldValue.flatMap(Int.init)
                    return oldValue.map { !resolved.contains($0) } ?? true
                }
            }
            .map(\.createdOn)
            .max()
    }

    // MARK: Everything

    func dashboard(me: Int, mapping: StatusMapping, period: StatsPeriod = StatsPeriod()) async throws -> DashboardStats {
        async let hoursTask = self.hours(period: period)
        async let inProgressTask = self.assignedCount(statuses: mapping.inProgress)
        async let toDoTask = self.assignedCount(statuses: mapping.toDo)
        async let resolvedTask = self.resolvedCounts(me: me, resolved: mapping.resolved, period: period)

        let (h, p, t, r) = try await (hoursTask, inProgressTask, toDoTask, resolvedTask)
        return DashboardStats(
            hoursToday: h.today, hoursWeek: h.week,
            resolvedToday: r.today, resolvedWeek: r.week,
            inProgress: p, toDo: t,
            updatedAt: period.now
        )
    }
}
