import SwiftUI

struct OnboardingView: View {
    @Environment(AppModel.self) private var model

    @State private var url = ""
    @State private var apiKey = ""
    @State private var isConnecting = false
    @State private var error: String?
    @FocusState private var focused: Field?

    private enum Field { case url, key }

    private var canConnect: Bool {
        !url.trimmingCharacters(in: .whitespaces).isEmpty
            && !apiKey.trimmingCharacters(in: .whitespaces).isEmpty
            && !isConnecting
    }

    var body: some View {
        VStack(spacing: 28) {
            VStack(spacing: 14) {
                AppGlyph()
                    .frame(width: 84, height: 84)
                Text("Redmine Time Widget")
                    .font(.largeTitle.weight(.bold))
                Text("Tus horas y tickets de Redmine, de un vistazo y en el escritorio.")
                    .font(.title3)
                    .foregroundStyle(.secondary)
                    .multilineTextAlignment(.center)
                    .fixedSize(horizontal: false, vertical: true)
            }

            VStack(alignment: .leading, spacing: 16) {
                field(title: "Servidor de Redmine", systemImage: "server.rack") {
                    TextField("https://redmine.tuempresa.com", text: $url)
                        .focused($focused, equals: .url)
                        .onSubmit { focused = .key }
                }
                field(title: "Clave de acceso API", systemImage: "key.fill") {
                    SecureField("Pega aquí tu API key", text: $apiKey)
                        .focused($focused, equals: .key)
                        .onSubmit(connect)
                }
                Label {
                    Text("En Redmine: **Mi cuenta › Clave de acceso API › Mostrar**. Se guarda cifrada en tu Llavero.")
                } icon: {
                    Image(systemName: "lock.fill")
                }
                .font(.callout)
                .foregroundStyle(.secondary)
                .fixedSize(horizontal: false, vertical: true)
            }
            .padding(20)
            .glassCard()

            if let error {
                Label(error, systemImage: "exclamationmark.triangle.fill")
                    .font(.callout)
                    .foregroundStyle(.red)
                    .multilineTextAlignment(.leading)
                    .fixedSize(horizontal: false, vertical: true)
                    .transition(.opacity)
            }

            Button(action: connect) {
                HStack(spacing: 8) {
                    if isConnecting {
                        ProgressView().controlSize(.small)
                    }
                    Text(isConnecting ? "Conectando…" : "Conectar")
                }
                .frame(maxWidth: .infinity)
            }
            .buttonStyle(.borderedProminent)
            .controlSize(.extraLarge)
            .keyboardShortcut(.defaultAction)
            .disabled(!canConnect)
        }
        .frame(width: 420)
        .padding(40)
        .animation(.smooth, value: error)
        .onAppear { focused = .url }
    }

    private func field<Content: View>(title: String, systemImage: String, @ViewBuilder content: () -> Content) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            Label(title, systemImage: systemImage)
                .font(.subheadline.weight(.semibold))
                .foregroundStyle(.secondary)
            content()
                .textFieldStyle(.roundedBorder)
                .controlSize(.large)
        }
    }

    private func connect() {
        guard canConnect else { return }
        isConnecting = true
        error = nil
        Task {
            do {
                try await model.connect(urlString: url, apiKey: apiKey)
            } catch {
                self.error = error.localizedDescription
            }
            isConnecting = false
        }
    }
}

/// Icono de la app dibujado con SwiftUI: dos anillos como en el widget.
struct AppGlyph: View {
    var body: some View {
        GeometryReader { proxy in
            let side = min(proxy.size.width, proxy.size.height)
            ZStack {
                RoundedRectangle(cornerRadius: side * 0.23, style: .continuous)
                    .fill(.linearGradient(colors: [Color(white: 0.22), Color(white: 0.08)], startPoint: .top, endPoint: .bottom))
                RoundedRectangle(cornerRadius: side * 0.23, style: .continuous)
                    .strokeBorder(.white.opacity(0.15), lineWidth: 1)
                HStack(spacing: side * 0.08) {
                    RingGauge(progress: 0.75, lineWidth: side * 0.07, tint: .white, track: .white.opacity(0.18)) {
                        Image(systemName: "sun.max.fill").font(.system(size: side * 0.13)).foregroundStyle(.white)
                    }
                    RingGauge(progress: 1, lineWidth: side * 0.07, tint: .green, track: .white.opacity(0.18)) {
                        Image(systemName: "calendar").font(.system(size: side * 0.13)).foregroundStyle(.white)
                    }
                }
                .padding(side * 0.12)
            }
            .frame(width: side, height: side)
        }
        .aspectRatio(1, contentMode: .fit)
    }
}
