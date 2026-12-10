import SwiftUI
import WidgetKit

// MARK: - Timeline

struct HoursEntry: TimelineEntry {
    enum Status { case live, cached, notConfigured }

    let date: Date
    let hoursToday: Double
    let hoursWeek: Double
    let state: Status

    var todayProgress: Double { hoursToday / Goals.dailyHours }
    var weekProgress: Double { hoursWeek / Goals.weeklyHours }

    static let preview = HoursEntry(date: .now, hoursToday: 4.5, hoursWeek: 22, state: .live)
}

struct HoursProvider: TimelineProvider {
    func placeholder(in context: Context) -> HoursEntry { .preview }

    func getSnapshot(in context: Context, completion: @escaping (HoursEntry) -> Void) {
        if context.isPreview {
            completion(.preview)
            return
        }
        Task { completion(await Self.loadEntry()) }
    }

    func getTimeline(in context: Context, completion: @escaping (Timeline<HoursEntry>) -> Void) {
        Task {
            let entry = await Self.loadEntry()
            let period = StatsPeriod()
            // Cada 15 minutos, y justo a medianoche para que "hoy" vuelva a cero.
            let next = min(Date.now.addingTimeInterval(15 * 60), period.nextMidnight.addingTimeInterval(5))
            completion(Timeline(entries: [entry], policy: .after(next)))
        }
    }

    /// Pide las horas a Redmine; si falla (sin red, sin llavero…) usa la última foto que guardó la app.
    static func loadEntry() async -> HoursEntry {
        let period = StatsPeriod()
        if let credentials = CredentialsStore.load() {
            do {
                let hours = try await StatsService(client: RedmineClient(credentials: credentials)).hours(period: period)
                return HoursEntry(date: .now, hoursToday: hours.today, hoursWeek: hours.week, state: .live)
            } catch {
                // cae al snapshot
            }
        }
        if let snapshot = SharedStore.shared.snapshot {
            let sameDay = period.calendar.isDate(snapshot.updatedAt, inSameDayAs: period.now)
            let sameWeek = snapshot.updatedAt >= period.weekStart
            return HoursEntry(
                date: .now,
                hoursToday: sameDay ? snapshot.hoursToday : 0,
                hoursWeek: sameWeek ? snapshot.hoursWeek : 0,
                state: .cached
            )
        }
        return HoursEntry(date: .now, hoursToday: 0, hoursWeek: 0, state: .notConfigured)
    }
}

// MARK: - Widget

struct HoursWidget: Widget {
    let kind = "RedmineHoursWidget"

    var body: some WidgetConfiguration {
        StaticConfiguration(kind: kind, provider: HoursProvider()) { entry in
            HoursWidgetView(entry: entry)
                .environment(\.locale, HoursFormat.locale)
                .containerBackground(.fill.tertiary, for: .widget)
        }
        .configurationDisplayName("Horas de Redmine")
        .description("Horas registradas hoy (meta 6 h) y esta semana (meta 30 h).")
        .supportedFamilies([.systemSmall, .systemMedium])
    }
}

struct HoursWidgetView: View {
    @Environment(\.widgetFamily) private var family
    let entry: HoursEntry

    var body: some View {
        switch family {
        case .systemMedium:
            MediumHoursView(entry: entry)
        default:
            SmallHoursView(entry: entry)
        }
    }
}

// MARK: - Ring

/// Anillo como el widget de Baterías: blanco mientras avanza, verde al llegar a la meta.
struct WidgetRing<Center: View>: View {
    let progress: Double
    var lineWidth: CGFloat = 6
    @ViewBuilder var center: () -> Center

    private var reached: Bool { progress >= 1 }

    var body: some View {
        ZStack {
            Circle()
                .stroke(.primary.opacity(0.18), lineWidth: lineWidth)
            Circle()
                .trim(from: 0, to: min(max(progress, 0), 1))
                .stroke(reached ? Color.green : Color.primary,
                        style: StrokeStyle(lineWidth: lineWidth, lineCap: .round))
                .rotationEffect(.degrees(-90))
                .opacity(progress > 0 ? 1 : 0)
                .widgetAccentable()
            center()
        }
        .padding(lineWidth / 2)
        .aspectRatio(1, contentMode: .fit)
    }
}

// MARK: - Small (igual que el widget de Baterías: cuadrícula 2×2 de anillos con icono)

struct SmallHoursView: View {
    let entry: HoursEntry

    var body: some View {
        Grid(horizontalSpacing: 10, verticalSpacing: 10) {
            GridRow {
                slot(progress: entry.todayProgress, symbol: "sun.max.fill")
                    .accessibilityLabel("Hoy: \(HoursFormat.short(entry.hoursToday)) de \(HoursFormat.short(Goals.dailyHours))")
                slot(progress: entry.weekProgress, symbol: "calendar")
                    .accessibilityLabel("Semana: \(HoursFormat.short(entry.hoursWeek)) de \(HoursFormat.short(Goals.weeklyHours))")
            }
            GridRow {
                // Huecos libres para próximas estadísticas, como los anillos vacíos de Baterías.
                WidgetRing(progress: 0, lineWidth: 6) { EmptyView() }
                WidgetRing(progress: 0, lineWidth: 6) { EmptyView() }
            }
        }
        .accessibilityElement(children: .contain)
    }

    private func slot(progress: Double, symbol: String) -> some View {
        WidgetRing(progress: entry.state == .notConfigured ? 0 : progress, lineWidth: 6) {
            Image(systemName: symbol)
                .font(.system(size: 20, weight: .regular))
                .foregroundStyle(.primary)
        }
    }
}

// MARK: - Medium (como Baterías mediano: anillos en fila con el valor debajo)

struct MediumHoursView: View {
    let entry: HoursEntry

    var body: some View {
        HStack(spacing: 0) {
            column(progress: entry.todayProgress, symbol: "sun.max.fill",
                   hours: entry.hoursToday, goal: Goals.dailyHours, label: "Hoy")
            column(progress: entry.weekProgress, symbol: "calendar",
                   hours: entry.hoursWeek, goal: Goals.weeklyHours, label: "Semana")
        }
    }

    private func column(progress: Double, symbol: String, hours: Double, goal: Double, label: String) -> some View {
        VStack(spacing: 8) {
            WidgetRing(progress: entry.state == .notConfigured ? 0 : progress, lineWidth: 6) {
                Image(systemName: symbol)
                    .font(.system(size: 22, weight: .regular))
                    .foregroundStyle(.primary)
            }
            .frame(height: 76)
            VStack(spacing: 1) {
                Text(entry.state == .notConfigured ? "—" : HoursFormat.short(hours))
                    .font(.system(size: 15, weight: .semibold))
                    .monospacedDigit()
                    .contentTransition(.numericText(value: hours))
                Text("\(label) · \(HoursFormat.short(goal))")
                    .font(.system(size: 11))
                    .foregroundStyle(.secondary)
            }
        }
        .frame(maxWidth: .infinity)
        .accessibilityElement(children: .combine)
    }
}

// MARK: - Previews

#Preview("Pequeño", as: .systemSmall) {
    HoursWidget()
} timeline: {
    HoursEntry.preview
    HoursEntry(date: .now, hoursToday: 6.5, hoursWeek: 30, state: .live)
}

#Preview("Mediano", as: .systemMedium) {
    HoursWidget()
} timeline: {
    HoursEntry.preview
}
