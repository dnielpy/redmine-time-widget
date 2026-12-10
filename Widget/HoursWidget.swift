import SwiftUI
import WidgetKit

// MARK: - Timeline

struct HoursEntry: TimelineEntry {
    enum Status { case live, cached, notConfigured }

    let date: Date
    let hoursToday: Double
    let hoursWeek: Double
    let state: Status

    var todayProgress: Double { hoursToday / Goals.dailyHours }
    var weekProgress: Double { hoursWeek / Goals.weeklyHours }

    static let preview = HoursEntry(date: .now, hoursToday: 4.5, hoursWeek: 22, state: .live)
}

struct HoursProvider: TimelineProvider {
    func placeholder(in context: Context) -> HoursEntry { .preview }

    func getSnapshot(in context: Context, completion: @escaping (HoursEntry) -> Void) {
        if context.isPreview {
            completion(.preview)
            return
        }
        Task { completion(await Self.loadEntry()) }
    }

    func getTimeline(in context: Context, completion: @escaping (Timeline<HoursEntry>) -> Void) {
        Task {
            let entry = await Self.loadEntry()
            let period = StatsPeriod()
            // Cada 15 minutos, y justo a medianoche para que "hoy" vuelva a cero.
            let next = min(Date.now.addingTimeInterval(15 * 60), period.nextMidnight.addingTimeInterval(5))
            completion(Timeline(entries: [entry], policy: .after(next)))
        }
    }

    /// Pide las horas a Redmine; si falla (sin red, sin llavero…) usa la última foto que guardó la app.
    static func loadEntry() async -> HoursEntry {
        let period = StatsPeriod()
        if let credentials = CredentialsStore.load() {
            do {
                let hours = try await StatsService(client: RedmineClient(credentials: credentials)).hours(period: period)
                return HoursEntry(date: .now, hoursToday: hours.today, hoursWeek: hours.week, state: .live)
            } catch {
                // cae al snapshot
            }
        }
        if let snapshot = SharedStore.shared.snapshot {
            let sameDay = period.calendar.isDate(snapshot.updatedAt, inSameDayAs: period.now)
            let sameWeek = snapshot.updatedAt >= period.weekStart
            return HoursEntry(
                date: .now,
                hoursToday: sameDay ? snapshot.hoursToday : 0,
                hoursWeek: sameWeek ? snapshot.hoursWeek : 0,
                state: .cached
            )
        }
        return HoursEntry(date: .now, hoursToday: 0, hoursWeek: 0, state: .notConfigured)
    }
}

// MARK: - Widget

struct HoursWidget: Widget {
    let kind = "RedmineHoursWidget"

    var body: some WidgetConfiguration {
        StaticConfiguration(kind: kind, provider: HoursProvider()) { entry in
            HoursWidgetView(entry: entry)
                .containerBackground(.fill.tertiary, for: .widget)
        }
        .configurationDisplayName("Horas de Redmine")
        .description("Horas registradas hoy (meta 6 h) y esta semana (meta 30 h).")
        .supportedFamilies([.systemSmall, .systemMedium])
    }
}

struct HoursWidgetView: View {
    @Environment(\.widgetFamily) private var family
    let entry: HoursEntry

    var body: some View {
        switch family {
        case .systemMedium:
            MediumHoursView(entry: entry)
        default:
            SmallHoursView(entry: entry)
        }
    }
}

// MARK: - Ring

/// Anillo como el widget de Baterías: blanco mientras avanza, verde al llegar a la meta.
struct WidgetRing<Center: View>: View {
    let progress: Double
    var lineWidth: CGFloat = 6
    @ViewBuilder var center: () -> Center

    private var reached: Bool { progress >= 1 }

    var body: some View {
        ZStack {
            Circle()
                .stroke(.primary.opacity(0.18), lineWidth: lineWidth)
            Circle()
                .trim(from: 0, to: min(max(progress, 0), 1))
                .stroke(reached ? Color.green : Color.primary,
                        style: StrokeStyle(lineWidth: lineWidth, lineCap: .round))
                .rotationEffect(.degrees(-90))
                .widgetAccentable()
            center()
        }
        .padding(lineWidth / 2)
    }
}

// MARK: - Small (2 anillos + valores)

struct SmallHoursView: View {
    let entry: HoursEntry

    var body: some View {
        VStack(spacing: 10) {
            HStack(spacing: 12) {
                column(progress: entry.todayProgress, symbol: "sun.max.fill",
                       value: entry.hoursToday, label: "Hoy")
                column(progress: entry.weekProgress, symbol: "calendar",
                       value: entry.hoursWeek, label: "Semana")
            }
            if entry.state == .notConfigured {
                Text("Abre la app para conectar")
                    .font(.caption2)
                    .foregroundStyle(.secondary)
            }
        }
        .padding(2)
    }

    private func column(progress: Double, symbol: String, value: Double, label: String) -> some View {
        VStack(spacing: 6) {
            WidgetRing(progress: progress, lineWidth: 6) {
                Image(systemName: progress >= 1 ? "checkmark" : symbol)
                    .font(.system(size: 17, weight: .semibold))
                    .foregroundStyle(progress >= 1 ? Color.green : Color.primary)
            }
            .frame(width: 58, height: 58)
            VStack(spacing: 0) {
                Text(entry.state == .notConfigured ? "—" : HoursFormat.short(value))
                    .font(.system(size: 15, weight: .semibold, design: .rounded))
                    .monospacedDigit()
                    .contentTransition(.numericText(value: value))
                Text(label)
                    .font(.system(size: 11, weight: .medium))
                    .foregroundStyle(.secondary)
            }
        }
        .frame(maxWidth: .infinity)
    }
}

// MARK: - Medium (anillos con detalle)

struct MediumHoursView: View {
    let entry: HoursEntry

    var body: some View {
        HStack(spacing: 18) {
            block(title: "Hoy", symbol: "sun.max.fill", hours: entry.hoursToday,
                  goal: Goals.dailyHours, progress: entry.todayProgress)
            Divider().opacity(0.4)
            block(title: "Semana", symbol: "calendar", hours: entry.hoursWeek,
                  goal: Goals.weeklyHours, progress: entry.weekProgress)
        }
        .padding(.horizontal, 4)
    }

    private func block(title: String, symbol: String, hours: Double, goal: Double, progress: Double) -> some View {
        HStack(spacing: 12) {
            WidgetRing(progress: progress, lineWidth: 8) {
                Text(HoursFormat.percent(hours, goal: goal))
                    .font(.system(size: 13, weight: .semibold, design: .rounded))
                    .monospacedDigit()
                    .minimumScaleFactor(0.7)
            }
            .frame(width: 70, height: 70)
            VStack(alignment: .leading, spacing: 2) {
                Label(title, systemImage: symbol)
                    .font(.system(size: 12, weight: .semibold))
                    .foregroundStyle(.secondary)
                Text(entry.state == .notConfigured ? "—" : HoursFormat.number(hours))
                    .font(.system(size: 26, weight: .semibold, design: .rounded))
                    .monospacedDigit()
                    .contentTransition(.numericText(value: hours))
                Text("de \(HoursFormat.short(goal))")
                    .font(.system(size: 11))
                    .foregroundStyle(.secondary)
            }
            Spacer(minLength: 0)
        }
    }
}

// MARK: - Previews

#Preview("Pequeño", as: .systemSmall) {
    HoursWidget()
} timeline: {
    HoursEntry.preview
    HoursEntry(date: .now, hoursToday: 6.5, hoursWeek: 30, state: .live)
}

#Preview("Mediano", as: .systemMedium) {
    HoursWidget()
} timeline: {
    HoursEntry.preview
}
