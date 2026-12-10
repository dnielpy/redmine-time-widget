import SwiftUI

/// Anillo de progreso al estilo de los widgets de Apple (Baterías, Actividad).
struct RingGauge<Center: View>: View {
    var progress: Double
    var lineWidth: CGFloat
    var tint: Color
    var track: Color = .primary.opacity(0.16)
    @ViewBuilder var center: () -> Center

    private var clamped: Double { min(max(progress, 0), 1) }

    var body: some View {
        ZStack {
            Circle()
                .stroke(track, lineWidth: lineWidth)
            Circle()
                .trim(from: 0, to: clamped)
                .stroke(tint, style: StrokeStyle(lineWidth: lineWidth, lineCap: .round))
                .rotationEffect(.degrees(-90))
                .opacity(clamped > 0 ? 1 : 0)
            center()
                .padding(lineWidth)
        }
        .padding(lineWidth / 2)
        .animation(.smooth(duration: 0.6), value: clamped)
        .accessibilityElement(children: .combine)
        .accessibilityValue(Text(clamped, format: .percent.precision(.fractionLength(0))))
    }
}

extension RingGauge where Center == EmptyView {
    init(progress: Double, lineWidth: CGFloat, tint: Color) {
        self.init(progress: progress, lineWidth: lineWidth, tint: tint) { EmptyView() }
    }
}

enum HoursFormat {
    /// La interfaz está en español, así que fechas y números también (aunque macOS esté en inglés).
    static let locale = Locale(identifier: "es_ES")

    /// "4,5 h", "30 h"
    static func short(_ hours: Double) -> String {
        hours.formatted(.number.precision(.fractionLength(0...1)).locale(locale)) + " h"
    }

    /// Solo el número: "4,5"
    static func number(_ hours: Double) -> String {
        hours.formatted(.number.precision(.fractionLength(0...1)).locale(locale))
    }

    static func percent(_ hours: Double, goal: Double) -> String {
        (goal > 0 ? hours / goal : 0).formatted(.percent.precision(.fractionLength(0)).locale(locale))
    }
}
