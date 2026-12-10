import SwiftUI
import WidgetKit

enum HoursMetric: CaseIterable {
    case today, week

    var symbol: String {
        switch self {
        case .today: "sun.max.fill"
        case .week: "calendar"
        }
    }

    var label: String {
        switch self {
        case .today: "Hoy"
        case .week: "Semana"
        }
    }
}

extension HoursEntry {
    func hours(_ metric: HoursMetric) -> Double {
        switch metric {
        case .today: hoursToday
        case .week: hoursWeek
        }
    }

    func goal(_ metric: HoursMetric) -> Double {
        switch metric {
        case .today: appearance.dailyGoal
        case .week: appearance.weeklyGoal
        }
    }

    func progress(_ metric: HoursMetric) -> Double {
        guard state != .notConfigured, goal(metric) > 0 else { return 0 }
        return hours(metric) / goal(metric)
    }

    func level(_ metric: HoursMetric) -> RingLevel {
        state == .notConfigured ? .medium : appearance.level(forProgress: progress(metric))
    }

    func tint(_ metric: HoursMetric) -> Color {
        appearance.color(forProgress: progress(metric))
    }

    func hoursText(_ metric: HoursMetric) -> String {
        state == .notConfigured ? "—" : HoursFormat.short(hours(metric))
    }

    func percentText(_ metric: HoursMetric) -> String {
        state == .notConfigured ? "—" : HoursFormat.percent(hours(metric), goal: goal(metric))
    }

    func accessibilityText(_ metric: HoursMetric) -> String {
        "\(metric.label): \(hoursText(metric)) de \(HoursFormat.short(goal(metric)))"
    }
}

struct SmallRingsRow<Center: View>: View {
    let entry: HoursEntry
    var lineWidth: CGFloat = 6
    @ViewBuilder var center: (HoursMetric) -> Center

    var body: some View {
        HStack(spacing: 12) {
            ForEach(HoursMetric.allCases, id: \.self) { metric in
                WidgetRing(progress: entry.progress(metric), tint: entry.tint(metric), lineWidth: lineWidth) {
                    center(metric)
                }
                .accessibilityElement(children: .ignore)
                .accessibilityLabel(entry.accessibilityText(metric))
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }
}

struct MetricFace: View {
    let entry: HoursEntry
    let metric: HoursMetric
    var size: CGFloat = 22

    var body: some View {
        FaceGlyph(level: entry.level(metric), size: size)
    }
}

// MARK: - Variantes

struct SmallIconsView: View {
    let entry: HoursEntry

    var body: some View {
        SmallRingsRow(entry: entry) { MetricFace(entry: entry, metric: $0, size: 26) }
    }
}

struct SmallPercentView: View {
    let entry: HoursEntry

    var body: some View {
        SmallRingsRow(entry: entry) { metric in
            Text(entry.percentText(metric))
                .font(.system(size: 14, weight: .semibold, design: .rounded))
                .monospacedDigit()
                .lineLimit(1)
                .minimumScaleFactor(0.6)
                .padding(.horizontal, 6)
        }
    }
}

struct SmallCaptionsView: View {
    let entry: HoursEntry

    var body: some View {
        HStack(spacing: 12) {
            ForEach(HoursMetric.allCases, id: \.self) { metric in
                VStack(spacing: 6) {
                    WidgetRing(progress: entry.progress(metric), tint: entry.tint(metric), lineWidth: 6) {
                        MetricFace(entry: entry, metric: metric, size: 24)
                    }
                    VStack(spacing: 0) {
                        Text(entry.hoursText(metric))
                            .font(.system(size: 15, weight: .semibold))
                            .monospacedDigit()
                            .lineLimit(1)
                            .minimumScaleFactor(0.7)
                        Text(metric.label)
                            .font(.system(size: 11))
                            .foregroundStyle(.secondary)
                    }
                }
                .frame(maxWidth: .infinity)
                .accessibilityElement(children: .ignore)
                .accessibilityLabel(entry.accessibilityText(metric))
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }
}

struct SmallListView: View {
    static let margin: CGFloat = 12

    let entry: HoursEntry

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            ForEach(HoursMetric.allCases, id: \.self) { metric in
                HStack(spacing: 10) {
                    WidgetRing(progress: entry.progress(metric), tint: entry.tint(metric), lineWidth: 6) {
                        MetricFace(entry: entry, metric: metric, size: 26)
                    }
                    .frame(width: 62, height: 62)
                    VStack(alignment: .leading, spacing: 0) {
                        Text(entry.hoursText(metric))
                            .font(.system(size: 24, weight: .semibold))
                            .monospacedDigit()
                            .lineLimit(1)
                            .minimumScaleFactor(0.7)
                        Text(metric.label)
                            .font(.system(size: 13))
                            .foregroundStyle(.secondary)
                            .lineLimit(1)
                    }
                    Spacer(minLength: 0)
                }
                .accessibilityElement(children: .ignore)
                .accessibilityLabel(entry.accessibilityText(metric))
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .leading)
        .padding(Self.margin)
    }
}

struct SmallConcentricView: View {
    let entry: HoursEntry

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            ZStack {
                WidgetRing(progress: entry.progress(.week), tint: entry.tint(.week), lineWidth: 8) { EmptyView() }
                WidgetRing(progress: entry.progress(.today), tint: entry.tint(.today), lineWidth: 8) { EmptyView() }
                    .padding(11)
            }
            .frame(width: 70, height: 70)
            .accessibilityHidden(true)
            Spacer(minLength: 6)
            ForEach(HoursMetric.allCases, id: \.self) { metric in
                HStack(spacing: 5) {
                    Image(systemName: metric.symbol)
                        .font(.system(size: 11))
                        .foregroundStyle(.secondary)
                        .frame(width: 14)
                    Text(entry.hoursText(metric))
                        .font(.system(size: 15, weight: .semibold))
                        .monospacedDigit()
                    Text(metric.label)
                        .font(.system(size: 11))
                        .foregroundStyle(.secondary)
                }
                .lineLimit(1)
                .accessibilityElement(children: .ignore)
                .accessibilityLabel(entry.accessibilityText(metric))
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .leading)
    }
}

// MARK: - Widgets

protocol SmallHoursStyle {
    associatedtype Content: View
    static var kind: String { get }
    static var displayName: String { get }
    static var summary: String { get }
    @MainActor @ViewBuilder static func view(_ entry: HoursEntry) -> Content
}

struct SmallHoursWidget<Style: SmallHoursStyle>: Widget {
    var body: some WidgetConfiguration {
        StaticConfiguration(kind: Style.kind, provider: HoursProvider()) { entry in
            Style.view(entry)
                .environment(\.locale, HoursFormat.locale)
                .containerBackground(for: .widget) { Color.clear }
        }
        .configurationDisplayName(Style.displayName)
        .description(Style.summary)
        .supportedFamilies([.systemSmall])
    }
}

enum IconsStyle: SmallHoursStyle {
    static let kind = "RedmineHoursIcons"
    static let displayName = "Horas · Iconos"
    static let summary = "Dos anillos con icono, sin números."
    static func view(_ entry: HoursEntry) -> some View { SmallIconsView(entry: entry) }
}

enum PercentStyle: SmallHoursStyle {
    static let kind = "RedmineHoursPercent"
    static let displayName = "Horas · Porcentaje"
    static let summary = "Dos anillos con el porcentaje de la meta en el centro."
    static func view(_ entry: HoursEntry) -> some View { SmallPercentView(entry: entry) }
}

enum CaptionsStyle: SmallHoursStyle {
    static let kind = "RedmineHoursCaptions"
    static let displayName = "Horas · Debajo"
    static let summary = "Dos anillos con icono y las horas debajo."
    static func view(_ entry: HoursEntry) -> some View { SmallCaptionsView(entry: entry) }
}

struct SmallListWidget: Widget {
    var body: some WidgetConfiguration {
        StaticConfiguration(kind: "RedmineHoursList", provider: HoursProvider()) { entry in
            SmallListView(entry: entry)
                .environment(\.locale, HoursFormat.locale)
                .containerBackground(for: .widget) { Color.clear }
        }
        .configurationDisplayName("Horas · Lista")
        .description("Hoy y la semana en filas, con las horas al lado del anillo.")
        .supportedFamilies([.systemSmall])
        .contentMarginsDisabled()
    }
}

enum ConcentricStyle: SmallHoursStyle {
    static let kind = "RedmineHoursConcentric"
    static let displayName = "Horas · Concéntrico"
    static let summary = "Anillos concéntricos (fuera la semana, dentro hoy) con las horas abajo."
    static func view(_ entry: HoursEntry) -> some View { SmallConcentricView(entry: entry) }
}

