import Foundation

enum SharedQuotaStore {
    static let appGroupID = "FZAC539XC4.group.com.pourya.RateLimitWidget"
    static let fileName = "quota_snapshot.json"

    struct Payload: Codable {
        let snapshots: [ProviderSnapshot]
        let updatedAt: Date
        let metricModeRaw: String
        let languageRaw: String?
        let widgetThemeRaw: String?

        var metricMode: DisplayMetricMode {
            DisplayMetricMode(rawValue: metricModeRaw) ?? .remaining
        }

        var language: AppLanguage {
            languageRaw.flatMap(AppLanguage.init(rawValue:)) ?? .systemDefault
        }

        var widgetTheme: WidgetTheme {
            widgetThemeRaw.flatMap(WidgetTheme.init(rawValue:)) ?? .glass
        }
    }

    static var containerURL: URL? {
        if let url = FileManager.default.containerURL(forSecurityApplicationGroupIdentifier: appGroupID) {
            return url
        }
        let home = FileManager.default.homeDirectoryForCurrentUser
        return home.appendingPathComponent("Library/Group Containers/\(appGroupID)", isDirectory: true)
    }

    static var snapshotFileURL: URL? {
        containerURL?.appendingPathComponent(fileName)
    }

    static func save(
        snapshots: [ProviderSnapshot],
        metricMode: DisplayMetricMode,
        language: AppLanguage,
        widgetTheme: WidgetTheme
    ) {
        guard let url = snapshotFileURL else { return }
        let dir = url.deletingLastPathComponent()
        try? FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)

        let payload = Payload(
            snapshots: snapshots,
            updatedAt: Date(),
            metricModeRaw: metricMode.rawValue,
            languageRaw: language.rawValue,
            widgetThemeRaw: widgetTheme.rawValue
        )

        let encoder = JSONEncoder()
        encoder.dateEncodingStrategy = .iso8601
        if let data = try? encoder.encode(payload) {
            try? data.write(to: url, options: .atomic)
        }
    }

    static func load() -> Payload? {
        guard let url = snapshotFileURL,
              let data = try? Data(contentsOf: url) else {
            return nil
        }
        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .iso8601
        return try? decoder.decode(Payload.self, from: data)
    }
}
