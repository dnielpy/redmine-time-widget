import SwiftUI

struct SettingsView: View {
    var body: some View {
        TabView {
            AccountSettings()
                .tabItem { Label("Cuenta", systemImage: "person.crop.circle") }
            GoalsSettings()
                .tabItem { Label("Metas y colores", systemImage: "circle.circle") }
            StatusSettings()
                .tabItem { Label("Estados", systemImage: "list.bullet.circle") }
        }
        .frame(width: 480, height: 520)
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

private struct GoalsSettings: View {
    @Environment(AppModel.self) private var model

    var body: some View {
        @Bindable var model = model
        Form {
            Section {
                Stepper(value: $model.appearance.dailyGoal, in: 0.5...24, step: 0.5) {
                    LabeledContent("Al día", value: HoursFormat.short(model.appearance.dailyGoal))
                }
                Stepper(value: $model.appearance.weeklyGoal, in: 1...100, step: 1) {
                    LabeledContent("A la semana", value: HoursFormat.short(model.appearance.weeklyGoal))
                }
            } header: {
                Text("Metas")
            } footer: {
                Text("El anillo se completa al llegar a la meta.")
            }

            Section {
                Stepper(value: lowThreshold, in: 0.05...0.95, step: 0.05) {
                    LabeledContent("Hasta", value: percent(model.appearance.lowThreshold))
                }
                Stepper(value: highThreshold, in: 0.1...1, step: 0.05) {
                    LabeledContent("Desde", value: percent(model.appearance.highThreshold))
                }
            } header: {
                Text("Rangos")
            } footer: {
                Text("Por debajo del primer valor el anillo usa el color bajo; desde el segundo, el alto; entre los dos, el medio.")
            }

            Section("Colores") {
                colorRow("Bajo", detail: "menos de \(percent(model.appearance.lowThreshold))", level: .low)
                colorRow("Medio", detail: "\(percent(model.appearance.lowThreshold)) – \(percent(model.appearance.highThreshold))", level: .medium)
                colorRow("Alto", detail: "\(percent(model.appearance.highThreshold)) o más", level: .high)
            }

            Section {
                Button("Restablecer valores por defecto") { model.appearance = .standard }
                    .disabled(model.appearance == .standard)
            }
        }
        .formStyle(.grouped)
    }

    private var lowThreshold: Binding<Double> {
        Binding(
            get: { model.appearance.lowThreshold },
            set: { value in
                model.appearance.lowThreshold = value
                if model.appearance.highThreshold <= value {
                    model.appearance.highThreshold = min(value + 0.05, 1)
                }
            }
        )
    }

    private var highThreshold: Binding<Double> {
        Binding(
            get: { model.appearance.highThreshold },
            set: { value in
                model.appearance.highThreshold = value
                if model.appearance.lowThreshold >= value {
                    model.appearance.lowThreshold = max(value - 0.05, 0.05)
                }
            }
        )
    }

    private func colorRow(_ title: String, detail: String, level: RingLevel) -> some View {
        ColorPicker(selection: colorBinding(level), supportsOpacity: false) {
            HStack {
                Text(title)
                Text(detail)
                    .foregroundStyle(.secondary)
            }
        }
    }

    private func colorBinding(_ level: RingLevel) -> Binding<Color> {
        Binding(
            get: { model.appearance.color(level) },
            set: { model.appearance.setCustomColor(RGBAColor($0), for: level) }
        )
    }

    private func percent(_ value: Double) -> String {
        value.formatted(.percent.precision(.fractionLength(0)).locale(HoursFormat.locale))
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
