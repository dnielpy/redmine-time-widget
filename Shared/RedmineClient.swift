import Foundation

struct RedmineCredentials: Equatable, Sendable {
    var baseURL: URL
    var apiKey: String
}

enum RedmineError: LocalizedError, Equatable {
    case invalidURL
    case missingCredentials
    case unauthorized
    case forbidden
    case notFound
    case http(Int)
    case network(String)
    case decoding(String)

    var errorDescription: String? {
        switch self {
        case .invalidURL:
            "La URL de Redmine no es válida."
        case .missingCredentials:
            "Falta configurar la URL o la API key."
        case .unauthorized:
            "La API key no es válida. Revísala en Redmine › Mi cuenta › Clave de acceso API."
        case .forbidden:
            "Redmine rechazó la petición (403). ¿Está activada la API REST en el servidor?"
        case .notFound:
            "No se encontró Redmine en esa URL (404)."
        case .http(let code):
            "Redmine respondió con un error \(code)."
        case .network(let message):
            "No se pudo conectar con Redmine: \(message)"
        case .decoding:
            "La respuesta de Redmine no tiene el formato esperado."
        }
    }
}

/// Cliente mínimo de la API REST de Redmine.
///
/// Replica las llamadas de lectura de `mcp-server-redmine` (cabecera `X-Redmine-API-Key`,
/// endpoints `.json`), pero en Swift nativo: un widget de macOS corre en sandbox y no puede
/// lanzar un proceso Node/stdio, así que la app habla directamente con la misma API que el MCP.
struct RedmineClient: Sendable {
    let credentials: RedmineCredentials
    var session: URLSession = .shared

    static let pageSize = 100

    // MARK: Endpoints

    func currentUser() async throws -> RedmineUser {
        let envelope: UserEnvelope = try await get("users/current.json")
        return envelope.user
    }

    func issueStatuses() async throws -> [IssueStatus] {
        let envelope: IssueStatusesEnvelope = try await get("issue_statuses.json")
        return envelope.issueStatuses
    }

    /// Todas las entradas de tiempo del usuario actual entre dos días (inclusive), paginando.
    func myTimeEntries(from: String, to: String) async throws -> [TimeEntry] {
        var all: [TimeEntry] = []
        var offset = 0
        while true {
            let page: TimeEntriesPage = try await get("time_entries.json", query: [
                "user_id": "me",
                "from": from,
                "to": to,
                "limit": String(Self.pageSize),
                "offset": String(offset),
            ])
            all += page.timeEntries
            offset += page.timeEntries.count
            let total = page.totalCount ?? all.count
            if page.timeEntries.isEmpty || offset >= total || offset >= 2_000 { break }
        }
        return all
    }

    /// Cantidad de tickets que cumplen un filtro (solo lee `total_count`).
    func issueCount(_ filters: [String: String]) async throws -> Int {
        var query = filters
        query["limit"] = "1"
        let page: IssuesPage = try await get("issues.json", query: query)
        return page.totalCount ?? page.issues.count
    }

    /// Tickets que cumplen un filtro, paginando hasta `maxResults`.
    func issues(_ filters: [String: String], maxResults: Int = 300) async throws -> [IssueSummary] {
        var all: [IssueSummary] = []
        var offset = 0
        while true {
            var query = filters
            query["limit"] = String(Self.pageSize)
            query["offset"] = String(offset)
            let page: IssuesPage = try await get("issues.json", query: query)
            all += page.issues
            offset += page.issues.count
            let total = page.totalCount ?? all.count
            if page.issues.isEmpty || offset >= total || all.count >= maxResults { break }
        }
        return all
    }

    func issueWithJournals(_ id: Int) async throws -> IssueDetail {
        let envelope: IssueEnvelope = try await get("issues/\(id).json", query: ["include": "journals"])
        return envelope.issue
    }

    // MARK: Transport

    func get<T: Decodable>(_ path: String, query: [String: String] = [:]) async throws -> T {
        let request = try makeRequest(path: path, query: query)
        let data: Data
        let response: URLResponse
        do {
            (data, response) = try await session.data(for: request)
        } catch {
            throw RedmineError.network(error.localizedDescription)
        }
        if let http = response as? HTTPURLResponse {
            switch http.statusCode {
            case 200..<300: break
            case 401: throw RedmineError.unauthorized
            case 403: throw RedmineError.forbidden
            case 404: throw RedmineError.notFound
            default: throw RedmineError.http(http.statusCode)
            }
        }
        do {
            return try Self.decoder.decode(T.self, from: data)
        } catch {
            throw RedmineError.decoding(String(describing: error))
        }
    }

    func makeRequest(path: String, query: [String: String]) throws -> URLRequest {
        let base = credentials.baseURL.absoluteString.trimmingCharacters(in: CharacterSet(charactersIn: "/"))
        guard var components = URLComponents(string: base + "/" + path) else { throw RedmineError.invalidURL }
        if !query.isEmpty {
            // Codificación estricta: Redmine usa valores como ">=2026-12-07" en los filtros.
            components.percentEncodedQuery = query
                .sorted { $0.key < $1.key }
                .map { "\(Self.encode($0.key))=\(Self.encode($0.value))" }
                .joined(separator: "&")
        }
        guard let url = components.url else { throw RedmineError.invalidURL }
        var request = URLRequest(url: url, cachePolicy: .reloadIgnoringLocalCacheData, timeoutInterval: 30)
        request.setValue(credentials.apiKey, forHTTPHeaderField: "X-Redmine-API-Key")
        request.setValue("application/json", forHTTPHeaderField: "Accept")
        return request
    }

    private static let allowed: CharacterSet = {
        var set = CharacterSet.alphanumerics
        set.insert(charactersIn: "-._~")
        return set
    }()

    static func encode(_ value: String) -> String {
        value.addingPercentEncoding(withAllowedCharacters: allowed) ?? value
    }

    static let decoder: JSONDecoder = {
        let decoder = JSONDecoder()
        decoder.keyDecodingStrategy = .convertFromSnakeCase
        decoder.dateDecodingStrategy = .custom { decoder in
            let container = try decoder.singleValueContainer()
            let string = try container.decode(String.self)
            if let date = RedmineDate.parse(string) { return date }
            throw DecodingError.dataCorruptedError(in: container, debugDescription: "Fecha inválida: \(string)")
        }
        return decoder
    }()

    /// Acepta "redmine.empresa.com", "https://redmine.empresa.com/" o con subruta.
    static func normalizedBaseURL(from input: String) -> URL? {
        var text = input.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !text.isEmpty else { return nil }
        if !text.lowercased().hasPrefix("http://") && !text.lowercased().hasPrefix("https://") {
            text = "https://" + text
        }
        while text.hasSuffix("/") { text.removeLast() }
        guard let url = URL(string: text), let host = url.host, !host.isEmpty else { return nil }
        return url
    }
}

enum RedmineDate {
    private static let withFraction: ISO8601DateFormatter = {
        let f = ISO8601DateFormatter()
        f.formatOptions = [.withInternetDateTime, .withFractionalSeconds]
        return f
    }()

    private static let plain: ISO8601DateFormatter = {
        let f = ISO8601DateFormatter()
        f.formatOptions = [.withInternetDateTime]
        return f
    }()

    static func parse(_ string: String) -> Date? {
        plain.date(from: string) ?? withFraction.date(from: string)
    }
}
