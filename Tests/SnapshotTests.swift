import AppKit
import SwiftUI
import XCTest

/// Renderiza las vistas a PNG y las imprime en base64 (prefijo SNAP:) para revisarlas desde CI.
@MainActor
final class SnapshotTests: XCTestCase {
    private func emit<V: View>(_ name: String, _ view: V, scheme: ColorScheme = .dark) {
        let renderer = ImageRenderer(content: view.environment(\.colorScheme, scheme).environment(\.locale, HoursFormat.locale))
        renderer.scale = 2
        guard let image = renderer.nsImage,
              let tiff = image.tiffRepresentation,
              let rep = NSBitmapImageRep(data: tiff),
              let png = rep.representation(using: .png, properties: [:])
        else { return XCTFail("No se pudo renderizar \(name)") }
        guard ProcessInfo.processInfo.environment["SNAPSHOTS"] == "1" else { return }
        let b64 = png.base64EncodedString()
        var index = 0
        var start = b64.startIndex
        while start < b64.endIndex {
            let end = b64.index(start, offsetBy: 4000, limitedBy: b64.endIndex) ?? b64.endIndex
            print("SNAP:\(name):\(index):\(b64[start..<end])")
            start = end
            index += 1
        }
    }

    private var wallpaper: some View {
        LinearGradient(colors: [Color(red: 0.10, green: 0.16, blue: 0.30), Color(red: 0.30, green: 0.12, blue: 0.28)],
                       startPoint: .topLeading, endPoint: .bottomTrailing)
    }

    private func widget<V: View>(_ content: V, width: CGFloat, margin: CGFloat = 16) -> some View {
        content
            .padding(margin)
            .frame(width: width, height: 170)
            .background(Color.black.opacity(0.35), in: RoundedRectangle(cornerRadius: 22, style: .continuous))
            .overlay(RoundedRectangle(cornerRadius: 22, style: .continuous).strokeBorder(.white.opacity(0.15)))
            .padding(24)
            .background(wallpaper)
    }

    func testWidgets() {
        let done = HoursEntry(date: .now, hoursToday: 6.5, hoursWeek: 30, state: .live)
        let small: [(String, (HoursEntry) -> AnyView)] = [
            ("1_horas", { AnyView(SmallHoursView(entry: $0)) }),
            ("2_iconos", { AnyView(SmallIconsView(entry: $0)) }),
            ("3_porcentaje", { AnyView(SmallPercentView(entry: $0)) }),
            ("4_debajo", { AnyView(SmallCaptionsView(entry: $0)) }),
            ("5_lista", { AnyView(SmallListView(entry: $0)) }),
            ("6_concentrico", { AnyView(SmallConcentricView(entry: $0)) }),
        ]
        for (name, make) in small {
            let margin: CGFloat = name == "5_lista" ? 0 : 16
            emit("small_\(name)", widget(make(.preview), width: 170, margin: margin))
            emit("small_\(name)_meta", widget(make(done), width: 170, margin: margin))
        }
        emit("widget_medium", widget(MediumHoursView(entry: .preview), width: 364))
        let levels = [
            ("30", HoursEntry(date: .now, hoursToday: 1.8, hoursWeek: 9, state: .live)),
            ("65", HoursEntry(date: .now, hoursToday: 3.9, hoursWeek: 19.5, state: .live)),
            ("90", HoursEntry(date: .now, hoursToday: 5.4, hoursWeek: 27, state: .live)),
        ]
        for (percent, entry) in levels {
            emit("color_\(percent)", widget(SmallHoursView(entry: entry), width: 170))
            emit("faces_\(percent)", widget(SmallIconsView(entry: entry), width: 170))
            emit("faces_medium_\(percent)", widget(MediumHoursView(entry: entry), width: 364))
        }
    }

    func testDashboard() {
        let stats = DashboardStats.placeholder
        let content = VStack(alignment: .leading, spacing: 20) {
            VStack(alignment: .leading, spacing: 2) {
                Text("Hola, Daniel").font(.largeTitle.weight(.bold))
                Text(Date.now, format: .dateTime.weekday(.wide).day().month(.wide))
                    .font(.title3).foregroundStyle(.secondary)
            }
            HStack(spacing: 16) {
                HoursCard(title: "Hoy", systemImage: "sun.max.fill", hours: stats.hoursToday, goal: 6, tint: RingAppearance.standard.color(hours: stats.hoursToday, goal: 6))
                HoursCard(title: "Esta semana", systemImage: "calendar", hours: stats.hoursWeek, goal: 30, tint: RingAppearance.standard.color(hours: stats.hoursWeek, goal: 30))
            }
            Grid(horizontalSpacing: 16, verticalSpacing: 16) {
                GridRow {
                    StatTile(title: "Resueltos hoy", value: stats.resolvedToday, systemImage: "checkmark.circle.fill", tint: .green)
                    StatTile(title: "Resueltos esta semana", value: stats.resolvedWeek, systemImage: "checkmark.seal.fill", tint: .mint)
                }
                GridRow {
                    StatTile(title: "En progreso", value: stats.inProgress, systemImage: "circle.lefthalf.filled", tint: .indigo)
                    StatTile(title: "Por hacer", value: stats.toDo, systemImage: "circle.dashed", tint: .gray)
                }
            }
        }
        .padding(28)
        .frame(width: 620)
        emit("dashboard_dark", content.background(Color(white: 0.13)), scheme: .dark)
        emit("dashboard_light", content.background(Color(white: 0.94)), scheme: .light)
    }
}
