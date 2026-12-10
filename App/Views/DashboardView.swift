import SwiftUI

struct DashboardView: View {
    @Environment(AppModel.self) private var model

    private var stats: DashboardStats { model.stats ?? .zero }
    private var isPlaceholder: Bool { model.stats == nil }

    var body: some View {
        VStack(alignment: .leading, spacing: 20) {
            header

            HStack(spacing: 16) {
                HoursCard(
                    title: "Hoy",
                    systemImage: "sun.max.fill",
                    hours: stats.hoursToday,
                    goal: model.appearance.dailyGoal,
                    tint: model.appearance.color(hours: stats.hoursToday, goal: model.appearance.dailyGoal)
                )
                HoursCard(
                    title: "Esta semana",
                    systemImage: "calendar",
                    hours: stats.hoursWeek,
                    goal: model.appearance.weeklyGoal,
                    tint: model.appearance.color(hours: stats.hoursWeek, goal: model.appearance.weeklyGoal)
                )
            }

            Grid(horizontalSpacing: 16, verticalSpacing: 16) {
                GridRow {
                    StatTile(title: "Resueltos hoy", value: stats.resolvedToday,
                             systemImage: "checkmark.circle.fill", tint: .green)
                    StatTile(title: "Resueltos esta semana", value: stats.resolvedWeek,
                             systemImage: "checkmark.seal.fill", tint: .mint)
                }
                GridRow {
                    StatTile(title: "En progreso", value: stats.inProgress,
                             systemImage: "circle.lefthalf.filled", tint: .indigo)
                    StatTile(title: "Por hacer", value: stats.toDo,
                             systemImage: "circle.dashed", tint: .gray)
                }
            }

            footer
        }
        .redacted(reason: isPlaceholder && model.isLoading ? .placeholder : [])
        .padding(.horizontal, 28)
        .padding(.bottom, 24)
        .padding(.top, 44) // deja sitio a los botones de semáforo (barra de título oculta)
        .frame(width: 620)
        .task {
            await model.refresh()
            // Mientras la ventana esté abierta, refresca cada 20 minutos.
            while !Task.isCancelled {
                try? await Task.sleep(for: .seconds(1200))
                await model.refresh()
            }
        }
    }

    private var header: some View {
        HStack(alignment: .center, spacing: 14) {
            VStack(alignment: .leading, spacing: 2) {
                Text(model.greetingName.isEmpty ? "Hola" : "Hola, \(model.greetingName)")
                    .font(.largeTitle.weight(.bold))
                Text(Date.now, format: .dateTime.weekday(.wide).day().month(.wide))
                    .font(.title3)
                    .foregroundStyle(.secondary)
            }
            Spacer()
            Button {
                Task { await model.refresh() }
            } label: {
                ZStack {
                    Image(systemName: "arrow.clockwise")
                        .opacity(model.isLoading ? 0 : 1)
                    if model.isLoading {
                        ProgressView().controlSize(.small)
                    }
                }
                .frame(width: 18, height: 18)
            }
            .help("Actualizar (⌘R)")
            .disabled(model.isLoading)

            SettingsLink {
                Image(systemName: "gearshape")
                    .frame(width: 18, height: 18)
            }
            .help("Ajustes")
        }
        .buttonStyle(.bordered)
        .buttonBorderShape(.circle)
        .controlSize(.large)
    }

    @ViewBuilder
    private var footer: some View {
        HStack(spacing: 6) {
            if let error = model.errorMessage {
                Image(systemName: "exclamationmark.triangle.fill")
                    .foregroundStyle(.yellow)
                Text(error)
                    .lineLimit(2)
            } else if let updated = model.stats?.updatedAt {
                Image(systemName: "clock")
                Text("Última lectura hace \(updated, style: .relative)")
            }
            Spacer()
            Text("Meta: \(HoursFormat.short(model.appearance.dailyGoal)) al día · \(HoursFormat.short(model.appearance.weeklyGoal)) a la semana")
        }
        .font(.footnote)
        .foregroundStyle(.secondary)
    }
}

extension DashboardStats {
    static let zero = DashboardStats(
        hoursToday: 0, hoursWeek: 0, resolvedToday: 0, resolvedWeek: 0, inProgress: 0, toDo: 0, updatedAt: .now
    )
}

// MARK: - Cards

struct HoursCard: View {
    let title: String
    let systemImage: String
    let hours: Double
    let goal: Double
    let tint: Color

    private var progress: Double { goal > 0 ? hours / goal : 0 }
    private var done: Bool { progress >= 1 }
    private var ringTint: Color { tint }

    var body: some View {
        HStack(spacing: 18) {
            RingGauge(progress: progress, lineWidth: 11, tint: ringTint) {
                Image(systemName: done ? "checkmark" : systemImage)
                    .font(.system(size: 22, weight: .semibold))
                    .foregroundStyle(ringTint)
                    .contentTransition(.symbolEffect(.replace))
            }
            .frame(width: 92, height: 92)

            VStack(alignment: .leading, spacing: 4) {
                Text(title)
                    .font(.headline)
                    .foregroundStyle(.secondary)
                HStack(alignment: .firstTextBaseline, spacing: 3) {
                    Text(HoursFormat.number(hours))
                        .font(.system(size: 38, weight: .semibold, design: .rounded))
                        .contentTransition(.numericText(value: hours))
                    Text("/ \(HoursFormat.short(goal))")
                        .font(.system(.title3, design: .rounded))
                        .foregroundStyle(.secondary)
                }
                Text(subtitle)
                    .font(.subheadline)
                    .foregroundStyle(done ? AnyShapeStyle(tint) : AnyShapeStyle(.secondary))
            }
            Spacer(minLength: 0)
        }
        .padding(20)
        .frame(maxWidth: .infinity)
        .glassCard()
        .animation(.smooth, value: hours)
        .accessibilityElement(children: .combine)
    }

    private var subtitle: String {
        if done { return "¡Meta cumplida! · \(HoursFormat.percent(hours, goal: goal))" }
        return "Faltan \(HoursFormat.short(goal - hours)) · \(HoursFormat.percent(hours, goal: goal))"
    }
}

struct StatTile: View {
    let title: String
    let value: Int
    let systemImage: String
    let tint: Color

    var body: some View {
        HStack(spacing: 14) {
            Image(systemName: systemImage)
                .font(.system(size: 20, weight: .semibold))
                .foregroundStyle(tint)
                .frame(width: 42, height: 42)
                .background(tint.opacity(0.16), in: Circle())
            VStack(alignment: .leading, spacing: 0) {
                Text(value, format: .number)
                    .font(.system(size: 30, weight: .semibold, design: .rounded))
                    .contentTransition(.numericText(value: Double(value)))
                Text(title)
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
            }
            Spacer(minLength: 0)
        }
        .padding(16)
        .frame(maxWidth: .infinity)
        .glassCard(cornerRadius: 18)
        .animation(.smooth, value: value)
        .accessibilityElement(children: .combine)
    }
}

#Preview {
    DashboardView()
        .environment(AppModel())
        .background(VisualEffectBackground())
}
