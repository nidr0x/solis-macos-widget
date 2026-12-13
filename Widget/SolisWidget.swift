import AppIntents
import SwiftUI
import WidgetKit

struct RefreshSolisWidgetIntent: AppIntent {
    static var title: LocalizedStringResource = "Refresh Solis"
    static var description = IntentDescription("Refreshes home battery state of charge and live solar production from Home Assistant.")

    func perform() async throws -> some IntentResult {
        WidgetCenter.shared.reloadAllTimelines()
        return .result()
    }
}

struct SolisEntry: TimelineEntry {
    let date: Date
    let snapshot: SolisSnapshot?
    let errorMessage: String?
}

struct SolisTimelineProvider: TimelineProvider {
    private let client = HomeAssistantClient()

    func placeholder(in context: Context) -> SolisEntry {
        SolisEntry(
            date: Date(),
            snapshot: SolisSnapshot(batteryPercent: 78, solarPowerWatts: 2450),
            errorMessage: nil
        )
    }

    func getSnapshot(in context: Context, completion: @escaping (SolisEntry) -> Void) {
        if context.isPreview {
            completion(placeholder(in: context))
            return
        }
        Task {
            let entry = await loadEntry()
            completion(entry)
        }
    }

    func getTimeline(in context: Context, completion: @escaping (Timeline<SolisEntry>) -> Void) {
        Task {
            let entry = await loadEntry()
            let nextRefresh = Calendar.current.date(byAdding: .minute, value: 5, to: Date()) ?? Date().addingTimeInterval(300)
            completion(Timeline(entries: [entry], policy: .after(nextRefresh)))
        }
    }

    private func loadEntry() async -> SolisEntry {
        let config = SolisConfig.load()
        guard config.isConfigured else {
            return SolisEntry(date: Date(), snapshot: nil, errorMessage: "Open Solis Widget to configure Home Assistant")
        }

        do {
            let snapshot = try await client.fetchSnapshot(config: config)
            return SolisEntry(date: Date(), snapshot: snapshot, errorMessage: nil)
        } catch {
            return SolisEntry(date: Date(), snapshot: nil, errorMessage: error.localizedDescription)
        }
    }
}

struct SolisWidgetEntryView: View {
    @Environment(\.widgetFamily) private var family
    let entry: SolisEntry

    private let maxSolarWatts: Double = 5000

    var body: some View {
        Group {
            if let snapshot = entry.snapshot {
                switch family {
                case .systemMedium:
                    mediumView(snapshot: snapshot)
                default:
                    smallView(snapshot: snapshot)
                }
            } else {
                errorView(message: entry.errorMessage ?? "No data")
            }
        }
        .containerBackground(for: .widget) {
            widgetBackground(snapshot: entry.snapshot)
        }
    }

    private func widgetBackground(snapshot: SolisSnapshot?) -> some View {
        let battColor = batteryColor(for: snapshot?.batteryPercent)
        return ZStack {
            LinearGradient(
                colors: [
                    Color(red: 0.07, green: 0.09, blue: 0.14),
                    Color(red: 0.04, green: 0.05, blue: 0.09),
                ],
                startPoint: .topLeading,
                endPoint: .bottomTrailing
            )
            RadialGradient(
                colors: [battColor.opacity(0.24), .clear],
                center: .topLeading,
                startRadius: 4,
                endRadius: 150
            )
            RadialGradient(
                colors: [Color.orange.opacity(0.26), .clear],
                center: .bottomTrailing,
                startRadius: 4,
                endRadius: 160
            )
        }
    }

    private func smallView(snapshot: SolisSnapshot) -> some View {
        let pct = min(max((snapshot.batteryPercent ?? 0) / 100.0, 0), 1)
        let battColor = batteryColor(for: snapshot.batteryPercent)

        return VStack(alignment: .leading, spacing: 0) {
            HStack {
                HStack(spacing: 4) {
                    Image(systemName: "bolt.house.fill")
                        .font(.system(size: 10, weight: .semibold))
                        .foregroundStyle(.white.opacity(0.7))
                    Text("SOLIS")
                        .font(.system(size: 10, weight: .bold, design: .rounded))
                        .tracking(0.8)
                        .foregroundStyle(.white.opacity(0.7))
                }
                Spacer()
                Button(intent: RefreshSolisWidgetIntent()) {
                    Image(systemName: "arrow.clockwise")
                        .font(.system(size: 10, weight: .semibold))
                        .foregroundStyle(.white.opacity(0.55))
                }
                .buttonStyle(.plain)
            }

            Spacer(minLength: 6)

            HStack(spacing: 10) {
                ZStack {
                    Circle()
                        .stroke(.white.opacity(0.12), lineWidth: 6)
                    Circle()
                        .trim(from: 0, to: pct)
                        .stroke(
                            AngularGradient(
                                colors: [battColor.opacity(0.7), battColor],
                                center: .center
                            ),
                            style: StrokeStyle(lineWidth: 6, lineCap: .round)
                        )
                        .rotationEffect(.degrees(-90))
                        .shadow(color: battColor.opacity(0.55), radius: 4)
                    Image(systemName: "bolt.fill")
                        .font(.system(size: 14, weight: .bold))
                        .foregroundStyle(battColor)
                }
                .frame(width: 44, height: 44)

                VStack(alignment: .leading, spacing: 1) {
                    Text(snapshot.formattedBattery)
                        .font(.system(size: 24, weight: .bold, design: .rounded).monospacedDigit())
                        .foregroundStyle(.white)
                    Text("Battery")
                        .font(.system(size: 10, weight: .medium))
                        .foregroundStyle(.white.opacity(0.6))
                }
            }

            Spacer(minLength: 10)

            HStack(spacing: 8) {
                ZStack {
                    Circle()
                        .fill(Color.orange.opacity(0.22))
                    Image(systemName: "sun.max.fill")
                        .font(.system(size: 13, weight: .semibold))
                        .foregroundStyle(
                            LinearGradient(colors: [.yellow, .orange], startPoint: .top, endPoint: .bottom)
                        )
                }
                .frame(width: 28, height: 28)

                VStack(alignment: .leading, spacing: 0) {
                    Text(snapshot.formattedSolar)
                        .font(.system(size: 15, weight: .bold, design: .rounded).monospacedDigit())
                        .foregroundStyle(.white)
                    Text("Solar production")
                        .font(.system(size: 9, weight: .medium))
                        .foregroundStyle(.white.opacity(0.55))
                }
                Spacer(minLength: 0)
            }
            .padding(.horizontal, 8)
            .padding(.vertical, 6)
            .background(.white.opacity(0.07), in: RoundedRectangle(cornerRadius: 12, style: .continuous))
            .overlay(
                RoundedRectangle(cornerRadius: 12, style: .continuous)
                    .stroke(.white.opacity(0.1), lineWidth: 0.75)
            )
        }
        .padding(4)
    }

    private func mediumView(snapshot: SolisSnapshot) -> some View {
        let pct = min(max((snapshot.batteryPercent ?? 0) / 100.0, 0), 1)
        let battColor = batteryColor(for: snapshot.batteryPercent)
        let solarWatts = max(snapshot.solarPowerWatts ?? 0, 0)
        let solarRatio = min(solarWatts / maxSolarWatts, 1.0)

        return VStack(alignment: .leading, spacing: 10) {
            HStack {
                HStack(spacing: 5) {
                    Image(systemName: "bolt.house.fill")
                        .font(.system(size: 11, weight: .semibold))
                        .foregroundStyle(.orange)
                    Text("HOME ENERGY")
                        .font(.system(size: 10, weight: .bold, design: .rounded))
                        .tracking(0.9)
                        .foregroundStyle(.white.opacity(0.75))
                }
                Spacer()
                Text(snapshot.updatedAt, style: .time)
                    .font(.system(size: 10, weight: .medium, design: .rounded).monospacedDigit())
                    .foregroundStyle(.white.opacity(0.45))
                Button(intent: RefreshSolisWidgetIntent()) {
                    Image(systemName: "arrow.clockwise")
                        .font(.system(size: 10, weight: .semibold))
                        .foregroundStyle(.white.opacity(0.6))
                }
                .buttonStyle(.plain)
            }

            HStack(spacing: 10) {
                // Battery ring card
                HStack(spacing: 10) {
                    ZStack {
                        Circle()
                            .stroke(.white.opacity(0.12), lineWidth: 6)
                        Circle()
                            .trim(from: 0, to: pct)
                            .stroke(
                                AngularGradient(
                                    colors: [battColor.opacity(0.65), battColor],
                                    center: .center
                                ),
                                style: StrokeStyle(lineWidth: 6, lineCap: .round)
                            )
                            .rotationEffect(.degrees(-90))
                            .shadow(color: battColor.opacity(0.55), radius: 5)
                        Image(systemName: "bolt.fill")
                            .font(.system(size: 14, weight: .bold))
                            .foregroundStyle(battColor)
                    }
                    .frame(width: 44, height: 44)

                    VStack(alignment: .leading, spacing: 2) {
                        Text("BATTERY")
                            .font(.system(size: 9, weight: .bold, design: .rounded))
                            .tracking(0.6)
                            .foregroundStyle(.white.opacity(0.55))
                            .lineLimit(1)
                            .minimumScaleFactor(0.8)
                        Text(snapshot.formattedBattery)
                            .font(.system(size: 22, weight: .bold, design: .rounded).monospacedDigit())
                            .foregroundStyle(.white)
                            .lineLimit(1)
                            .minimumScaleFactor(0.7)
                        Text(batteryLabel(for: snapshot.batteryPercent))
                            .font(.system(size: 10, weight: .medium))
                            .foregroundStyle(battColor)
                            .lineLimit(1)
                            .minimumScaleFactor(0.8)
                    }
                    Spacer(minLength: 0)
                }
                .padding(.horizontal, 10)
                .padding(.vertical, 10)
                .frame(maxWidth: .infinity, maxHeight: .infinity)
                .background(.white.opacity(0.06), in: RoundedRectangle(cornerRadius: 16, style: .continuous))
                .overlay(
                    RoundedRectangle(cornerRadius: 16, style: .continuous)
                        .stroke(.white.opacity(0.1), lineWidth: 0.75)
                )

                // Solar card
                VStack(alignment: .leading, spacing: 6) {
                    HStack(spacing: 6) {
                        ZStack {
                            Circle()
                                .fill(Color.orange.opacity(0.22))
                            Image(systemName: "sun.max.fill")
                                .font(.system(size: 13, weight: .semibold))
                                .foregroundStyle(
                                    LinearGradient(colors: [.yellow, .orange], startPoint: .top, endPoint: .bottom)
                                )
                        }
                        .frame(width: 24, height: 24)

                        Text("SOLAR")
                            .font(.system(size: 9, weight: .bold, design: .rounded))
                            .tracking(0.6)
                            .foregroundStyle(.white.opacity(0.55))
                            .lineLimit(1)
                    }

                    Text(snapshot.formattedSolar)
                        .font(.system(size: 22, weight: .bold, design: .rounded).monospacedDigit())
                        .foregroundStyle(.white)
                        .minimumScaleFactor(0.75)
                        .lineLimit(1)

                    GeometryReader { geo in
                        ZStack(alignment: .leading) {
                            Capsule()
                                .fill(.white.opacity(0.12))
                            Capsule()
                                .fill(
                                    LinearGradient(
                                        colors: [.yellow, .orange],
                                        startPoint: .leading,
                                        endPoint: .trailing
                                    )
                                )
                                .frame(width: max(8, geo.size.width * solarRatio))
                                .shadow(color: .orange.opacity(0.5), radius: 4)
                        }
                    }
                    .frame(height: 6)
                }
                .padding(.horizontal, 10)
                .padding(.vertical, 10)
                .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .leading)
                .background(.white.opacity(0.06), in: RoundedRectangle(cornerRadius: 16, style: .continuous))
                .overlay(
                    RoundedRectangle(cornerRadius: 16, style: .continuous)
                        .stroke(.white.opacity(0.1), lineWidth: 0.75)
                )
            }
        }
    }

    private func errorView(message: String) -> some View {
        VStack(spacing: 8) {
            Image(systemName: "exclamationmark.triangle.fill")
                .font(.title3)
                .foregroundStyle(.yellow)
            Text(message)
                .font(.caption)
                .multilineTextAlignment(.center)
                .foregroundStyle(.white.opacity(0.75))
        }
        .padding(8)
    }

    private func batteryColor(for percent: Double?) -> Color {
        guard let percent else { return .secondary }
        switch percent {
        case 50...: return Color(red: 0.22, green: 0.88, blue: 0.52)
        case 20..<50: return Color(red: 1.0, green: 0.78, blue: 0.18)
        default: return Color(red: 1.0, green: 0.34, blue: 0.34)
        }
    }

    private func batteryLabel(for percent: Double?) -> String {
        guard let percent else { return "No data" }
        switch percent {
        case 80...: return "High"
        case 50..<80: return "Optimal"
        case 20..<50: return "Medium"
        default: return "Low"
        }
    }
}

@main
struct SolisWidget: Widget {
    let kind: String = "SolisWidget"

    var body: some WidgetConfiguration {
        StaticConfiguration(kind: kind, provider: SolisTimelineProvider()) { entry in
            SolisWidgetEntryView(entry: entry)
        }
        .configurationDisplayName("Solis Energy")
        .description("Displays your home battery charge and live solar production from Home Assistant.")
        .supportedFamilies([.systemSmall, .systemMedium])
    }
}
