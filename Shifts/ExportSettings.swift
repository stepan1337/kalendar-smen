import Foundation

@MainActor
final class ExportSettings: ObservableObject {
    @Published var period: ExportPeriod {
        didSet { Self.save(period, for: Keys.period) }
    }
    @Published var telegramOptions: ExportOptions {
        didSet { Self.save(telegramOptions, for: Keys.telegramOptions) }
    }
    @Published var pngOptions: ExportOptions {
        didSet { Self.save(pngOptions, for: Keys.pngOptions) }
    }
    @Published var botToken: String

    private enum Keys {
        static let period = "export.period.v1"
        static let telegramOptions = "export.telegramOptions.v1"
        static let pngOptions = "export.pngOptions.v1"
    }

    init() {
        let defaults = UserDefaults.standard
        period = Self.load(ExportPeriod.self, from: Keys.period, defaults: defaults) ?? ExportPeriod.currentMonth()
        telegramOptions = Self.load(ExportOptions.self, from: Keys.telegramOptions, defaults: defaults) ?? ExportOptions()
        pngOptions = Self.load(ExportOptions.self, from: Keys.pngOptions, defaults: defaults) ?? ExportOptions()
        botToken = Keychain.get("telegramBotToken") ?? ""
    }

    var tokenReady: Bool {
        !botToken.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
    }

    var tokenIsSaved: Bool {
        let stored = Keychain.get("telegramBotToken") ?? ""
        return tokenReady && botToken.trimmingCharacters(in: .whitespacesAndNewlines) == stored
    }

    func saveToken() {
        let value = botToken.trimmingCharacters(in: .whitespacesAndNewlines)
        botToken = value
        Keychain.set(value, for: "telegramBotToken")
    }

    private static func load<T: Decodable>(_ type: T.Type, from key: String, defaults: UserDefaults) -> T? {
        guard let data = defaults.data(forKey: key) else { return nil }
        return try? JSONDecoder().decode(type, from: data)
    }

    private static func save<T: Encodable>(_ value: T, for key: String) {
        guard let data = try? JSONEncoder().encode(value) else { return }
        UserDefaults.standard.set(data, forKey: key)
    }
}
