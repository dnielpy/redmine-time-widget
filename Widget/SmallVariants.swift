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

    var goal: Double {
        switch self {
        case .today: Goals.dailyHours
        case .week: Goals.weeklyHours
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

    func progress(_ metric: HoursMetric) -> Double {
        state == .notConfigured ? 0 : hours(metric) / metric.goal
    }

    func hoursText(_ metric: HoursMetric) -> String {
        state == .notConfigured ? "—" : HoursFormat.short(hours(metric))
    }

    func percentText(_ metric: HoursMetric) -> String {
        state == .notConfigured ? "—" : HoursFormat.percent(hours(metric), goal: metric.goal)
    }

    func accessibilityText(_ metric: HoursMetric) -> String {
        "\(metric.label): \(hoursText(metric)) de \(HoursFormat.short(metric.goal))"
    }
}

struct SmallRingsRow<Center: View>: View {
    let entry: HoursEntry
    var lineWidth: CGFloat = 6
    @ViewBuilder var center: (HoursMetric) -> Center

    var body: some View {
        HStack(spacing: 12) {
            ForEach(HoursMetric.allCases, id: \.self) { metric in
                WidgetRing(progress: entry.progress(metric), lineWidth: lineWidth) {
                    center(metric)
                }
                .accessibilityElement(children: .ignore)
                .accessibilityLabel(entry.accessibilityText(metric))
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }
}

private struct MetricIcon: View {
    let metric: HoursMetric
    var size: CGFloat = 20

    var body: some View {
        Image(systemName: metric.symbol)
            .font(.system(size: size, weight: .regular))
            .foregroundStyle(.primary)
    }
}

// MARK: - Variantes

struct SmallIconsView: View {
    let entry: HoursEntry

    var body: some View {
        SmallRingsRow(entry: entry) { MetricIcon(metric: $0) }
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
                    WidgetRing(progress: entry.progress(metric), lineWidth: 6) {
                        MetricIcon(metric: metric, size: 18)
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
    let entry: HoursEntry

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            ForEach(HoursMetric.allCases, id: \.self) { metric in
                HStack(spacing: 8) {
                    WidgetRing(progress: entry.progress(metric), lineWidth: 5) {
                        MetricIcon(metric: metric, size: 15)
                    }
                    .frame(width: 44, height: 44)
                    VStack(alignment: .leading, spacing: 0) {
                        Text(entry.hoursText(metric))
                            .font(.system(size: 20, weight: .semibold))
                            .monospacedDigit()
                            .lineLimit(1)
                            .minimumScaleFactor(0.7)
                        Text("\(metric.label) · \(HoursFormat.short(metric.goal))")
                            .font(.system(size: 11))
                            .foregroundStyle(.secondary)
                            .lineLimit(1)
                            .minimumScaleFactor(0.8)
                    }
                    Spacer(minLength: 0)
                }
                .accessibilityElement(children: .ignore)
                .accessibilityLabel(entry.accessibilityText(metric))
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .leading)
    }
}

struct SmallConcentricView: View {
    let entry: HoursEntry

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            ZStack {
                WidgetRing(progress: entry.progress(.week), lineWidth: 8) { EmptyView() }
                WidgetRing(progress: entry.progress(.today), lineWidth: 8) { EmptyView() }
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
                .containerBackground(.fill.tertiary, for: .widget)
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

enum ListStyle: SmallHoursStyle {
    static let kind = "RedmineHoursList"
    static let displayName = "Horas · Lista"
    static let summary = "Hoy y la semana en filas, con las horas al lado del anillo."
    static func view(_ entry: HoursEntry) -> some View { SmallListView(entry: entry) }
}

enum ConcentricStyle: SmallHoursStyle {
    static let kind = "RedmineHoursConcentric"
    static let displayName = "Horas · Concéntrico"
    static let summary = "Anillos concéntricos (fuera la semana, dentro hoy) con las horas abajo."
    static func view(_ entry: HoursEntry) -> some View { SmallConcentricView(entry: entry) }
}
