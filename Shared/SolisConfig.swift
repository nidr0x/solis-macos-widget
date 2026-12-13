import Darwin
import Foundation

public struct SolisConfig: Codable, Sendable {
    public static let defaultBatteryEntityID = "sensor.solis_s6_eh1p_battery_soc"
    public static let defaultSolarEntityID = "sensor.solis_s6_eh1p_total_pv_power"

    public let baseURL: String
    public let accessToken: String
    public let batteryEntityID: String
    public let solarEntityID: String

    public var isConfigured: Bool {
        !baseURL.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
            && !accessToken.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
    }

    public init(
        baseURL: String,
        accessToken: String,
        batteryEntityID: String = SolisConfig.defaultBatteryEntityID,
        solarEntityID: String = SolisConfig.defaultSolarEntityID
    ) {
        self.baseURL = baseURL
        self.accessToken = accessToken
        self.batteryEntityID = batteryEntityID
        self.solarEntityID = solarEntityID
    }

    private static var realHomeDirectory: URL {
        if let pw = getpwuid(getuid()), let dir = pw.pointee.pw_dir {
            return URL(fileURLWithPath: String(cString: dir), isDirectory: true)
        }
        return FileManager.default.homeDirectoryForCurrentUser
    }

    private static var configDirectoryURL: URL {
        realHomeDirectory.appendingPathComponent(".solis-widget", isDirectory: true)
    }

    private static var configFileURL: URL {
        configDirectoryURL.appendingPathComponent("config.json", isDirectory: false)
    }

    public static func load() -> SolisConfig {
        if let data = try? Data(contentsOf: configFileURL),
           let decoded = try? JSONDecoder().decode(SolisConfig.self, from: data) {
            return SolisConfig(
                baseURL: decoded.baseURL,
                accessToken: decoded.accessToken,
                batteryEntityID: decoded.batteryEntityID.isEmpty ? defaultBatteryEntityID : decoded.batteryEntityID,
                solarEntityID: decoded.solarEntityID.isEmpty ? defaultSolarEntityID : decoded.solarEntityID
            )
        }
        return SolisConfig(baseURL: "", accessToken: "")
    }

    public func save() {
        let cleaned = SolisConfig(
            baseURL: baseURL
                .trimmingCharacters(in: .whitespacesAndNewlines)
                .trimmingCharacters(in: CharacterSet(charactersIn: "/")),
            accessToken: accessToken.trimmingCharacters(in: .whitespacesAndNewlines),
            batteryEntityID: batteryEntityID.trimmingCharacters(in: .whitespacesAndNewlines),
            solarEntityID: solarEntityID.trimmingCharacters(in: .whitespacesAndNewlines)
        )

        let fm = FileManager.default
        try? fm.createDirectory(at: Self.configDirectoryURL, withIntermediateDirectories: true)
        if let data = try? JSONEncoder().encode(cleaned) {
            try? data.write(to: Self.configFileURL, options: [.atomic])
            try? fm.setAttributes([.posixPermissions: 0o600], ofItemAtPath: Self.configFileURL.path)
        }
    }
}
