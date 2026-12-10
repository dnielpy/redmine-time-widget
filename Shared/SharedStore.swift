import Foundation
import Security

/// App Group compartido entre la app y el widget. El identificador lleva el prefijo del Team
/// (`ABCDE12345.com.dnielpy.redminetimewidget`) y se inyecta en el Info.plist desde project.yml.
enum AppGroup {
    static var identifier: String? {
        guard let value = Bundle.main.object(forInfoDictionaryKey: "RTWAppGroup") as? String,
              !value.isEmpty, !value.hasPrefix("$(")
        else { return nil }
        return value
    }
}

/// Configuración no secreta + última foto de las estadísticas, en el App Group.
final class SharedStore: @unchecked Sendable {
    static let shared = SharedStore()

    let defaults: UserDefaults

    init(defaults: UserDefaults? = nil) {
        self.defaults = defaults ?? AppGroup.identifier.flatMap(UserDefaults.init(suiteName:)) ?? .standard
    }

    private enum Key {
        static let baseURL = "redmine.baseURL"
        static let mapping = "redmine.statusMapping"
        static let mappingIsCustom = "redmine.statusMapping.custom"
        static let snapshot = "dashboard.snapshot"
        static let userName = "redmine.userName"
        static let hours = "widget.hoursSnapshot"
        static let appearance = "rings.appearance"
    }

    var baseURL: URL? {
        get { defaults.string(forKey: Key.baseURL).flatMap(URL.init(string:)) }
        set { defaults.set(newValue?.absoluteString, forKey: Key.baseURL) }
    }

    var userName: String? {
        get { defaults.string(forKey: Key.userName) }
        set { defaults.set(newValue, forKey: Key.userName) }
    }

    var statusMapping: StatusMapping? {
        get { decode(Key.mapping) }
        set { encode(newValue, Key.mapping) }
    }

    /// true cuando el usuario tocó el mapeo en Ajustes (no se vuelve a autodetectar).
    var mappingIsCustom: Bool {
        get { defaults.bool(forKey: Key.mappingIsCustom) }
        set { defaults.set(newValue, forKey: Key.mappingIsCustom) }
    }

    var snapshot: DashboardStats? {
        get { decode(Key.snapshot) }
        set { encode(newValue, Key.snapshot) }
    }

    var hoursSnapshot: HoursSnapshot? {
        get { decode(Key.hours) }
        set { encode(newValue, Key.hours) }
    }

    var appearance: RingAppearance {
        get { decode(Key.appearance) ?? .standard }
        set { encode(newValue, Key.appearance) }
    }

    var latestHours: HoursSnapshot? {
        let fromDashboard = snapshot.map { HoursSnapshot(hoursToday: $0.hoursToday, hoursWeek: $0.hoursWeek, updatedAt: $0.updatedAt) }
        return [hoursSnapshot, fromDashboard].compactMap { $0 }.max { $0.updatedAt < $1.updatedAt }
    }

    func reset() {
        for key in [Key.baseURL, Key.mapping, Key.mappingIsCustom, Key.snapshot, Key.userName, Key.hours] {
            defaults.removeObject(forKey: key)
        }
    }

    private func decode<T: Decodable>(_ key: String) -> T? {
        guard let data = defaults.data(forKey: key) else { return nil }
        return try? JSONDecoder().decode(T.self, from: data)
    }

    private func encode<T: Encodable>(_ value: T?, _ key: String) {
        guard let value, let data = try? JSONEncoder().encode(value) else {
            defaults.removeObject(forKey: key)
            return
        }
        defaults.set(data, forKey: key)
    }
}

/// La API key vive en el Llavero.
///
/// Orden de intentos al guardar:
/// 1. Llavero moderno (data protection) en el grupo compartido con el widget (`keychain-access-groups`).
/// 2. Llavero moderno solo para la app.
/// 3. Llavero clásico del inicio de sesión (si la firma no trae perfil de aprovisionamiento).
/// En los casos 2 y 3 el widget no ve la clave y muestra la última foto que guardó la app.
enum KeychainStore {
    static let service = "com.dnielpy.RedmineTimeWidget"
    static let account = "redmine-api-key"

    enum KeychainError: LocalizedError {
        case unhandled(OSStatus)
        var errorDescription: String? {
            if case .unhandled(let status) = self {
                let message = SecCopyErrorMessageString(status, nil) as String? ?? "\(status)"
                return "No se pudo guardar la API key en el Llavero: \(message) (\(status))"
            }
            return nil
        }
    }

    private enum Variant: CaseIterable {
        case sharedGroup, dataProtection, legacy
    }

    static var sharedGroup: String? {
        guard let value = Bundle.main.object(forInfoDictionaryKey: "RTWKeychainGroup") as? String,
              !value.isEmpty, !value.hasPrefix("$("), !value.hasPrefix(".")
        else { return nil }
        return value
    }

    private static func query(_ variant: Variant) -> [String: Any]? {
        var query: [String: Any] = [
            kSecClass as String: kSecClassGenericPassword,
            kSecAttrService as String: service,
            kSecAttrAccount as String: account,
        ]
        switch variant {
        case .sharedGroup:
            guard let group = sharedGroup else { return nil }
            query[kSecUseDataProtectionKeychain as String] = true
            query[kSecAttrAccessGroup as String] = group
        case .dataProtection:
            query[kSecUseDataProtectionKeychain as String] = true
        case .legacy:
            break
        }
        return query
    }

    static func save(_ apiKey: String) throws {
        delete()
        let data = Data(apiKey.utf8)
        var lastStatus: OSStatus = errSecSuccess
        for variant in Variant.allCases {
            guard var query = query(variant) else { continue }
            query[kSecValueData as String] = data
            query[kSecAttrLabel as String] = "Redmine Time Widget – API key"
            if variant != .legacy {
                query[kSecAttrAccessible as String] = kSecAttrAccessibleAfterFirstUnlock
            }
            lastStatus = SecItemAdd(query as CFDictionary, nil)
            if lastStatus == errSecSuccess { return }
        }
        throw KeychainError.unhandled(lastStatus)
    }

    /// El widget (.appex) no lee el llavero clásico: macOS mostraría un diálogo pidiendo permiso.
    private static var isExtension: Bool { Bundle.main.bundleURL.pathExtension == "appex" }

    static func load() -> String? {
        for variant in Variant.allCases {
            if variant == .legacy && isExtension { continue }
            guard var query = query(variant) else { continue }
            query[kSecReturnData as String] = true
            query[kSecMatchLimit as String] = kSecMatchLimitOne
            var item: CFTypeRef?
            if SecItemCopyMatching(query as CFDictionary, &item) == errSecSuccess,
               let data = item as? Data, let key = String(data: data, encoding: .utf8), !key.isEmpty {
                return key
            }
        }
        return nil
    }

    static func delete() {
        for variant in Variant.allCases {
            if let query = query(variant) { SecItemDelete(query as CFDictionary) }
        }
    }
}

/// Lo que hace falta para hablar con Redmine, leído del App Group + Llavero.
enum CredentialsStore {
    static func load(store: SharedStore = .shared) -> RedmineCredentials? {
        guard let url = store.baseURL, let key = KeychainStore.load() else { return nil }
        return RedmineCredentials(baseURL: url, apiKey: key)
    }
}
