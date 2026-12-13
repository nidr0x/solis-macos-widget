import Foundation

public struct SolisSnapshot: Sendable {
    public let batteryPercent: Double?
    public let solarPowerWatts: Double?
    public let solarUnit: String
    public let updatedAt: Date

    public init(
        batteryPercent: Double?,
        solarPowerWatts: Double?,
        solarUnit: String = "W",
        updatedAt: Date = Date()
    ) {
        self.batteryPercent = batteryPercent
        self.solarPowerWatts = solarPowerWatts
        self.solarUnit = solarUnit
        self.updatedAt = updatedAt
    }

    public var formattedBattery: String {
        guard let batteryPercent else { return "--%" }
        return "\(Int(batteryPercent.rounded()))%"
    }

    public var formattedSolar: String {
        guard let solarPowerWatts else { return "-- W" }
        if solarUnit.lowercased() == "kw" {
            return String(format: "%.2f kW", solarPowerWatts)
        }
        if abs(solarPowerWatts) >= 1000 {
            return String(format: "%.2f kW", solarPowerWatts / 1000.0)
        }
        return "\(Int(solarPowerWatts.rounded())) W"
    }
}

public enum HomeAssistantError: LocalizedError {
    case notConfigured
    case invalidURL
    case httpError(Int)
    case invalidResponse

    public var errorDescription: String? {
        switch self {
        case .notConfigured:
            return "Configure your Home Assistant URL and token in the app."
        case .invalidURL:
            return "Invalid Home Assistant URL."
        case .httpError(let code):
            return "HTTP error \(code) from Home Assistant."
        case .invalidResponse:
            return "Unexpected response from Home Assistant."
        }
    }
}

private struct HAStateResponse: Decodable {
    let entity_id: String
    let state: String
    let attributes: HAAttributes?
}

private struct HAAttributes: Decodable {
    let unit_of_measurement: String?
}

public struct HomeAssistantClient: Sendable {
    private let session: URLSession

    public init(session: URLSession = .shared) {
        self.session = session
    }

    public func fetchSnapshot(config: SolisConfig) async throws -> SolisSnapshot {
        guard config.isConfigured else {
            throw HomeAssistantError.notConfigured
        }

        async let batteryState = fetchEntityState(entityID: config.batteryEntityID, config: config)
        async let solarState = fetchEntityState(entityID: config.solarEntityID, config: config)

        let (battery, solar) = try await (batteryState, solarState)

        let batteryValue = Double(battery.state)
        let solarValue = Double(solar.state)
        let solarUnit = solar.attributes?.unit_of_measurement ?? "W"

        return SolisSnapshot(
            batteryPercent: batteryValue,
            solarPowerWatts: solarValue,
            solarUnit: solarUnit,
            updatedAt: Date()
        )
    }

    private func fetchEntityState(entityID: String, config: SolisConfig) async throws -> HAStateResponse {
        let trimmedBase = config.baseURL
            .trimmingCharacters(in: .whitespacesAndNewlines)
            .trimmingCharacters(in: CharacterSet(charactersIn: "/"))

        guard let url = URL(string: "\(trimmedBase)/api/states/\(entityID)") else {
            throw HomeAssistantError.invalidURL
        }

        var request = URLRequest(url: url)
        request.httpMethod = "GET"
        request.timeoutInterval = 10
        request.setValue("Bearer \(config.accessToken)", forHTTPHeaderField: "Authorization")
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")

        let (data, response) = try await session.data(for: request)
        guard let http = response as? HTTPURLResponse else {
            throw HomeAssistantError.invalidResponse
        }
        guard (200...299).contains(http.statusCode) else {
            throw HomeAssistantError.httpError(http.statusCode)
        }

        return try JSONDecoder().decode(HAStateResponse.self, from: data)
    }
}
