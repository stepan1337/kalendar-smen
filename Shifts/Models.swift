import Foundation

enum ShiftKind: String, Codable, CaseIterable {
    case work
    case off
    case event

    var title: String {
        switch self {
        case .work: return "Рабочая"
        case .off: return "Выходная"
        case .event: return "Событие"
        }
    }
}

enum PayMode: String, Codable, CaseIterable {
    case hour
    case day

    var title: String {
        switch self {
        case .hour: return "По часам"
        case .day: return "За день"
        }
    }
}

enum AppTheme: String, Codable, CaseIterable {
    case system
    case light
    case dark

    var title: String {
        switch self {
        case .system: return "Системная"
        case .light: return "Светлая"
        case .dark: return "Тёмная"
        }
    }
}

struct ShiftType: Identifiable, Codable, Hashable {
    var id: Int
    var name: String
    var kind: ShiftKind
    var colorHex: String? = nil
}

struct Shift: Identifiable, Codable, Hashable {
    var id: Int
    var day: String
    var typeID: Int
    var hours: Double
    var tips: Double
    var updatedAt: Int
    /// Фактически выплаченная сумма по смене. nil — выплата ещё не отмечена.
    var paid: Double? = nil
}

struct Settings: Codable, Equatable {
    var rate: Double
    var dayRate: Double
    var payMode: PayMode
    var currency: String
    var theme: AppTheme

    init(
        rate: Double = 0,
        dayRate: Double = 0,
        payMode: PayMode = .hour,
        currency: String = "₽",
        theme: AppTheme = .system
    ) {
        self.rate = rate
        self.dayRate = dayRate
        self.payMode = payMode
        self.currency = currency
        self.theme = theme
    }

    private enum CodingKeys: String, CodingKey {
        case rate
        case dayRate
        case payMode
        case currency
        case theme
    }

    init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        rate = try container.decodeIfPresent(Double.self, forKey: .rate) ?? 0
        dayRate = try container.decodeIfPresent(Double.self, forKey: .dayRate) ?? 0
        payMode = try container.decodeIfPresent(PayMode.self, forKey: .payMode) ?? .hour
        currency = try container.decodeIfPresent(String.self, forKey: .currency) ?? "₽"
        theme = try container.decodeIfPresent(AppTheme.self, forKey: .theme) ?? .system
    }
}

struct AppData: Codable {
    var types: [ShiftType] = []
    var shifts: [Shift] = []
    var settings: Settings = Settings()
    var nextTypeID: Int = 1
    var nextShiftID: Int = 1
    var notes: [String: String]?
}
