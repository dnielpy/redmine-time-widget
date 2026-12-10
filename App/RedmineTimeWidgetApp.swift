import SwiftUI

@main
struct RedmineTimeWidgetApp: App {
    @State private var model = AppModel()

    var body: some Scene {
        Window("Redmine Time Widget", id: "main") {
            RootView()
                .environment(model)
                .environment(\.locale, HoursFormat.locale)
        }
        .windowStyle(.hiddenTitleBar)
        .windowResizability(.contentSize)
        .defaultPosition(.center)
        .commands {
            CommandGroup(replacing: .newItem) {}
            CommandMenu("Redmine") {
                Button("Actualizar") {
                    Task { await model.refresh() }
                }
                .keyboardShortcut("r")
                .disabled(model.phase != .dashboard)
            }
        }

        Settings {
            SettingsView()
                .environment(model)
                .environment(\.locale, HoursFormat.locale)
        }
    }
}

struct RootView: View {
    @Environment(AppModel.self) private var model

    var body: some View {
        ZStack {
            switch model.phase {
            case .onboarding:
                OnboardingView()
                    .transition(.opacity.combined(with: .scale(scale: 0.98)))
            case .dashboard:
                DashboardView()
                    .transition(.opacity)
            }
        }
        .animation(.smooth, value: model.phase)
        .background(VisualEffectBackground().ignoresSafeArea())
    }
}
