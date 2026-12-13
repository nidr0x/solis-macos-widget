import SwiftUI
import WidgetKit

struct SettingsView: View {
    @State private var baseURL: String = ""
    @State private var accessToken: String = ""
    @State private var batteryEntityID: String = SolisConfig.defaultBatteryEntityID
    @State private var solarEntityID: String = SolisConfig.defaultSolarEntityID

    @State private var statusMessage: String?
    @State private var isError: Bool = false
    @State private var isTesting: Bool = false
    @State private var lastSnapshot: SolisSnapshot?

    private let client = HomeAssistantClient()

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            HStack(spacing: 10) {
                Image(systemName: "sun.max.fill")
                    .font(.title2)
                    .foregroundStyle(.orange)
                VStack(alignment: .leading, spacing: 2) {
                    Text("Solis Widget for macOS")
                        .font(.headline)
                    Text("Configure your Home Assistant connection to power the desktop widget.")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
            }

            Form {
                TextField("Home Assistant URL", text: $baseURL, prompt: Text("http://homeassistant.local:8123"))
                SecureField("Long-Lived Access Token", text: $accessToken, prompt: Text("Home Assistant token"))
                TextField("Battery entity (%)", text: $batteryEntityID)
                TextField("Solar power entity (W)", text: $solarEntityID)
            }
            .formStyle(.grouped)

            if let snapshot = lastSnapshot {
                HStack(spacing: 20) {
                    Label("Battery: \(snapshot.formattedBattery)", systemImage: "battery.100")
                        .font(.subheadline.weight(.medium))
                    Label("Solar: \(snapshot.formattedSolar)", systemImage: "sun.max.fill")
                        .font(.subheadline.weight(.medium))
                }
                .padding(10)
                .frame(maxWidth: .infinity, alignment: .leading)
                .background(.quaternary.opacity(0.4), in: RoundedRectangle(cornerRadius: 8))
            }

            if let statusMessage {
                Text(statusMessage)
                    .font(.caption)
                    .foregroundStyle(isError ? .red : .green)
            }

            HStack {
                Button("Test connection") {
                    Task { await testConnection() }
                }
                .disabled(isTesting)

                Spacer()

                Button("Save & update widget") {
                    saveConfig()
                }
                .buttonStyle(.borderedProminent)
            }
        }
        .padding(20)
        .onAppear(perform: loadConfig)
    }

    private func loadConfig() {
        let config = SolisConfig.load()
        baseURL = config.baseURL
        accessToken = config.accessToken
        batteryEntityID = config.batteryEntityID
        solarEntityID = config.solarEntityID
    }

    private func currentConfig() -> SolisConfig {
        SolisConfig(
            baseURL: baseURL,
            accessToken: accessToken,
            batteryEntityID: batteryEntityID,
            solarEntityID: solarEntityID
        )
    }

    private func saveConfig() {
        let config = currentConfig()
        config.save()
        WidgetCenter.shared.reloadAllTimelines()
        isError = false
        statusMessage = "Configuration saved and widget updated."
    }

    private func testConnection() async {
        isTesting = true
        statusMessage = nil
        defer { isTesting = false }

        let config = currentConfig()
        do {
            let snapshot = try await client.fetchSnapshot(config: config)
            lastSnapshot = snapshot
            config.save()
            WidgetCenter.shared.reloadAllTimelines()
            isError = false
            statusMessage = "Connection successful. Widget updated."
        } catch {
            isError = true
            statusMessage = error.localizedDescription
        }
    }
}
