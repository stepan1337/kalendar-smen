import Foundation

@MainActor
final class ExportSettings: ObservableObject {
    @Published var period: ExportPeriod
    @Published var botToken: String

    init() {
        period = ExportPeriod.currentMonth()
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
}
