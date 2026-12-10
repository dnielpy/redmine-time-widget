import SwiftUI

struct SettingsView: View {
    var body: some View {
        TabView {
            AccountSettings()
                .tabItem { Label("Cuenta", systemImage: "person.crop.circle") }
            StatusSettings()
                .tabItem { Label("Estados", systemImage: "list.bullet.circle") }
        }
        .frame(width: 480, height: 440)
    }
}

private struct AccountSettings: View {
    @Environment(AppModel.self) private var model
    @State private var confirmSignOut = false

    var body: some View {
        Form {
            Section("Conexión") {
                LabeledContent("Servidor", value: model.credentials?.baseURL.absoluteString ?? "—")
                LabeledContent("Usuario", value: model.user?.displayName ?? model.greetingName)
                LabeledContent("API key") {
                    Label("Guardada en el Llavero", systemImage: "lock.fill")
                        .foregroundStyle(.secondary)
                }
            }
            Section("Metas") {
                LabeledContent("Día", value: HoursFormat.short(Goals.dailyHours))
                LabeledContent("Semana", value: HoursFormat.short(Goals.weeklyHours))
            }
            Section {
                Button("Cerrar sesión…", role: .destructive) { confirmSignOut = true }
                    .disabled(model.credentials == nil)
            } footer: {
                Text("Borra la API key del Llavero y vuelve a la pantalla de inicio.")
            }
        }
        .formStyle(.grouped)
        .confirmationDialog("¿Cerrar sesión de Redmine?", isPresented: $confirmSignOut) {
            Button("Cerrar sesión", role: .destructive) { model.signOut() }
        }
    }
}

private struct StatusSettings: View {
    @Environment(AppModel.self) private var model

    var body: some View {
        Form {
            if model.statuses.isEmpty {
                Text("Conéctate a Redmine para ver sus estados.")
                    .foregroundStyle(.secondary)
            } else {
                group("En progreso", keyPath: \.inProgress,
                      footer: "Tickets asignados a ti en estos estados.")
                group("Por hacer", keyPath: \.toDo,
                      footer: "Tickets asignados a ti en estos estados.")
                group("Resuelto", keyPath: \.resolved,
                      footer: "Cuenta un ticket como resuelto cuando tú lo mueves a uno de estos estados.")
                Section {
                    Button("Volver a la detección automática") { model.resetMappingToAutomatic() }
                }
            }
        }
        .formStyle(.grouped)
    }

    private func group(_ title: String, keyPath: WritableKeyPath<StatusMapping, Set<Int>>, footer: String) -> some View {
        Section {
            ForEach(model.statuses) { status in
                Toggle(isOn: binding(status.id, keyPath)) {
                    HStack {
                        Text(status.name)
                        if status.isClosed == true {
                            Text("cerrado")
                                .font(.caption)
                                .foregroundStyle(.secondary)
                        }
                    }
                }
            }
        } header: {
            Text(title)
        } footer: {
            Text(footer)
        }
    }

    private func binding(_ id: Int, _ keyPath: WritableKeyPath<StatusMapping, Set<Int>>) -> Binding<Bool> {
        Binding(
            get: { model.mapping[keyPath: keyPath].contains(id) },
            set: { isOn in
                var mapping = model.mapping
                if isOn { mapping[keyPath: keyPath].insert(id) } else { mapping[keyPath: keyPath].remove(id) }
                model.mapping = mapping
            }
        )
    }
}
