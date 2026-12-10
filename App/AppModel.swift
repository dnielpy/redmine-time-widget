import Foundation
import Observation
import WidgetKit

@MainActor
@Observable
final class AppModel {
    enum Phase: Equatable {
        case onboarding
        case dashboard
    }

    private(set) var phase: Phase
    private(set) var credentials: RedmineCredentials?
    private(set) var user: RedmineUser?
    private(set) var stats: DashboardStats?
    private(set) var statuses: [IssueStatus] = []
    private(set) var isLoading = false
    var errorMessage: String?

    var mapping: StatusMapping {
        didSet {
            guard mapping != oldValue else { return }
            store.statusMapping = mapping
            store.mappingIsCustom = true
            Task { await refresh() }
        }
    }

    var appearance: RingAppearance {
        didSet {
            guard appearance != oldValue else { return }
            store.appearance = appearance
            WidgetCenter.shared.reloadAllTimelines()
        }
    }

    private let store: SharedStore

    init(store: SharedStore = .shared) {
        self.store = store
        self.mapping = store.statusMapping ?? .empty
        self.appearance = store.appearance
        self.stats = store.snapshot
        if let credentials = CredentialsStore.load(store: store) {
            self.credentials = credentials
            self.phase = .dashboard
        } else {
            self.phase = .onboarding
        }
    }

    var greetingName: String {
        user?.shortName ?? store.userName ?? ""
    }

    // MARK: Onboarding

    func connect(urlString: String, apiKey: String) async throws {
        guard let url = RedmineClient.normalizedBaseURL(from: urlString) else { throw RedmineError.invalidURL }
        let key = apiKey.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !key.isEmpty else { throw RedmineError.unauthorized }

        let credentials = RedmineCredentials(baseURL: url, apiKey: key)
        let me = try await RedmineClient(credentials: credentials).currentUser()

        try KeychainStore.save(key)
        store.baseURL = url
        store.userName = me.shortName
        self.credentials = credentials
        self.user = me
        self.phase = .dashboard
        await refresh()
    }

    func signOut() {
        KeychainStore.delete()
        store.reset()
        credentials = nil
        user = nil
        stats = nil
        statuses = []
        mapping = .empty
        store.mappingIsCustom = false
        errorMessage = nil
        phase = .onboarding
        WidgetCenter.shared.reloadAllTimelines()
    }

    // MARK: Data

    func refresh() async {
        guard let credentials, !isLoading else { return }
        isLoading = true
        defer { isLoading = false }

        let client = RedmineClient(credentials: credentials)
        do {
            if user == nil {
                user = try await client.currentUser()
                store.userName = user?.shortName
            }
            if statuses.isEmpty {
                statuses = try await client.issueStatuses()
                if !store.mappingIsCustom {
                    let detected = StatusMapping.automatic(from: statuses)
                    store.statusMapping = detected
                    if detected != mapping {
                        // Asignar sin disparar didSet (que marcaría el mapeo como personalizado).
                        withoutCustomMark { mapping = detected }
                    }
                }
            }
            guard let user else { return }
            let stats = try await StatsService(client: client).dashboard(me: user.id, mapping: mapping)
            self.stats = stats
            store.snapshot = stats
            store.hoursSnapshot = HoursSnapshot(hoursToday: stats.hoursToday, hoursWeek: stats.hoursWeek, updatedAt: stats.updatedAt)
            errorMessage = nil
            WidgetCenter.shared.reloadAllTimelines()
        } catch {
            errorMessage = stats == nil ? error.localizedDescription : nil
        }
    }

    func resetMappingToAutomatic() {
        store.mappingIsCustom = false
        withoutCustomMark { mapping = StatusMapping.automatic(from: statuses) }
        store.statusMapping = mapping
    }

    private func withoutCustomMark(_ body: () -> Void) {
        let wasCustom = store.mappingIsCustom
        body()
        store.mappingIsCustom = wasCustom
    }
}
