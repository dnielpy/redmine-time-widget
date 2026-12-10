import Foundation

// MARK: - Redmine REST payloads
//
// Mismos endpoints y formas que usa mcp-server-redmine (src/client/redmine.ts):
// /users/current.json, /time_entries.json, /issues.json, /issues/:id.json, /issue_statuses.json

struct IDName: Codable, Hashable, Sendable {
    let id: Int
    let name: String?
}

struct RedmineUser: Codable, Hashable, Sendable {
    let id: Int
    let login: String?
    let firstname: String?
    let lastname: String?

    var displayName: String {
        [firstname, lastname].compactMap { $0 }.joined(separator: " ")
    }

    var shortName: String {
        firstname?.split(separator: " ").first.map(String.init) ?? login ?? ""
    }
}

struct IssueStatus: Codable, Hashable, Identifiable, Sendable {
    let id: Int
    let name: String
    let isClosed: Bool?
}

struct TimeEntry: Codable, Hashable, Sendable {
    let id: Int
    let hours: Double
    let spentOn: String
}

struct IssueSummary: Codable, Hashable, Sendable {
    let id: Int
    let status: IDName?
    let subject: String?
}

struct JournalDetail: Codable, Hashable, Sendable {
    let property: String
    let name: String
    let oldValue: String?
    let newValue: String?
}

struct Journal: Codable, Hashable, Sendable {
    let id: Int
    let user: IDName?
    let createdOn: Date
    let details: [JournalDetail]?
}

struct IssueDetail: Codable, Hashable, Sendable {
    let id: Int
    let status: IDName?
    let journals: [Journal]?
}

// Sobres JSON (las claves llegan en snake_case y se decodifican con .convertFromSnakeCase)
struct UserEnvelope: Decodable { let user: RedmineUser }
struct IssueStatusesEnvelope: Decodable { let issueStatuses: [IssueStatus] }
struct IssueEnvelope: Decodable { let issue: IssueDetail }

struct TimeEntriesPage: Decodable {
    let timeEntries: [TimeEntry]
    let totalCount: Int?
}

struct IssuesPage: Decodable {
    let issues: [IssueSummary]
    let totalCount: Int?
}

// MARK: - App models

/// Todo lo que muestra el dashboard. Se guarda en el App Group para que el widget tenga un respaldo.
struct DashboardStats: Codable, Equatable, Sendable {
    var hoursToday: Double
    var hoursWeek: Double
    var resolvedToday: Int
    var resolvedWeek: Int
    var inProgress: Int
    var toDo: Int
    var updatedAt: Date

    static let placeholder = DashboardStats(
        hoursToday: 4.5, hoursWeek: 22, resolvedToday: 2, resolvedWeek: 7,
        inProgress: 3, toDo: 5, updatedAt: .now
    )
}

struct HoursSnapshot: Codable, Equatable, Sendable {
    var hoursToday: Double
    var hoursWeek: Double
    var updatedAt: Date
}

/// Qué estados de Redmine cuentan como "En progreso", "Por hacer" y "Resuelto".
/// Cada Redmine nombra sus estados distinto, así que se detecta automáticamente y se puede ajustar en Ajustes.
struct StatusMapping: Codable, Equatable, Sendable {
    var inProgress: Set<Int>
    var toDo: Set<Int>
    var resolved: Set<Int>

    static let empty = StatusMapping(inProgress: [], toDo: [], resolved: [])

    static func automatic(from statuses: [IssueStatus]) -> StatusMapping {
        var mapping = StatusMapping.empty
        for status in statuses {
            let key = normalize(status.name)
            if inProgressKeys.contains(where: { key.contains($0) }) {
                mapping.inProgress.insert(status.id)
            } else if toDoKeys.contains(key) || key.hasPrefix("todo") {
                mapping.toDo.insert(status.id)
            } else if resolvedKeys.contains(where: { key.contains($0) }) {
                mapping.resolved.insert(status.id)
            } else if status.isClosed == true, !notResolvedKeys.contains(where: { key.contains($0) }) {
                mapping.resolved.insert(status.id)
            }
        }
        return mapping
    }

    static func normalize(_ name: String) -> String {
        name.folding(options: [.caseInsensitive, .diacriticInsensitive], locale: nil)
            .lowercased()
            .filter { $0.isLetter || $0.isNumber }
    }

    private static let inProgressKeys = ["progress", "progreso", "encurso", "doing", "working"]
    private static let toDoKeys: Set<String> = [
        "todo", "new", "nuevo", "nueva", "open", "abierto", "abierta", "pendiente", "backlog", "porhacer",
    ]
    private static let resolvedKeys = [
        "done", "resolved", "resuelt", "hecho", "terminad", "complet", "fixed", "releaseready", "closed", "cerrad",
    ]
    private static let notResolvedKeys = ["cancel", "reject", "rechaz", "duplic", "wontfix", "invalid"]
}

enum Goals {
    /// 100 % del anillo de "hoy".
    static let dailyHours: Double = 6
    /// 100 % del anillo de "semana".
    static let weeklyHours: Double = 30
}
