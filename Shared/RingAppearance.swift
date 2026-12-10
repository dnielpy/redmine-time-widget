import AppKit
import SwiftUI

struct RGBAColor: Codable, Equatable, Sendable {
    var red: Double
    var green: Double
    var blue: Double
    var alpha: Double

    init(red: Double, green: Double, blue: Double, alpha: Double = 1) {
        self.red = red
        self.green = green
        self.blue = blue
        self.alpha = alpha
    }

    init?(_ color: Color) {
        guard let srgb = NSColor(color).usingColorSpace(.sRGB) else { return nil }
        self.init(red: srgb.redComponent, green: srgb.greenComponent, blue: srgb.blueComponent, alpha: srgb.alphaComponent)
    }

    var color: Color { Color(.sRGB, red: red, green: green, blue: blue, opacity: alpha) }
}

enum RingLevel: CaseIterable, Sendable {
    case low, medium, high

    var systemColor: Color {
        switch self {
        case .low: .red
        case .medium: .yellow
        case .high: .green
        }
    }
}

/// Metas, umbrales y colores de los anillos. Se guarda en el App Group para que el widget lo lea.
struct RingAppearance: Codable, Equatable, Sendable {
    var dailyGoal: Double
    var weeklyGoal: Double
    var lowThreshold: Double
    var highThreshold: Double
    var lowColor: RGBAColor?
    var mediumColor: RGBAColor?
    var highColor: RGBAColor?

    static let standard = RingAppearance(
        dailyGoal: 6, weeklyGoal: 30, lowThreshold: 0.5, highThreshold: 0.8,
        lowColor: nil, mediumColor: nil, highColor: nil
    )

    func level(forProgress progress: Double) -> RingLevel {
        if progress < lowThreshold { return .low }
        if progress < highThreshold { return .medium }
        return .high
    }

    func customColor(_ level: RingLevel) -> RGBAColor? {
        switch level {
        case .low: lowColor
        case .medium: mediumColor
        case .high: highColor
        }
    }

    mutating func setCustomColor(_ color: RGBAColor?, for level: RingLevel) {
        switch level {
        case .low: lowColor = color
        case .medium: mediumColor = color
        case .high: highColor = color
        }
    }

    func color(_ level: RingLevel) -> Color {
        customColor(level)?.color ?? level.systemColor
    }

    func color(forProgress progress: Double) -> Color {
        color(level(forProgress: progress))
    }

    func color(hours: Double, goal: Double) -> Color {
        color(forProgress: goal > 0 ? hours / goal : 0)
    }
}
