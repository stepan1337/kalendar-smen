import Foundation
import UIKit

enum TelegramError: LocalizedError {
    case api(String)
    case timeout
    case cancelled
    case noToken

    var errorDescription: String? {
        switch self {
        case .api(let message): return message
        case .timeout: return "Бот не получил /start. Попробуйте ещё раз."
        case .cancelled: return "Отправка отменена."
        case .noToken: return "Сначала вставьте токен своего бота."
        }
    }
}

@MainActor
final class TelegramExporter: ObservableObject {
    @Published private(set) var status = ""
    @Published private(set) var isBusy = false

    func send(report: String, token: String) {
        start(token: token) { chatID, cleanToken in
            try await self.sendText(report, chatID: chatID, token: cleanToken)
        }
    }

    func sendDatabase(url: URL, token: String) {
        start(token: token) { chatID, cleanToken in
            try await self.sendDocument(url, chatID: chatID, token: cleanToken)
        }
    }

    private func start(token: String, action: @escaping (Int64, String) async throws -> Void) {
        guard !isBusy else { return }
        let cleanToken = token.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !cleanToken.isEmpty else {
            status = "Ошибка: \(TelegramError.noToken.localizedDescription)"
            return
        }

        isBusy = true
        status = "Готовлю отправку…"
        Task {
            defer { isBusy = false }
            do {
                let username = try await botUsername(token: cleanToken)
                let payload = String(UUID().uuidString.replacingOccurrences(of: "-", with: "").prefix(32))
                _ = try? await api("deleteWebhook", ["drop_pending_updates": false], token: cleanToken)

                var backgroundTask: UIBackgroundTaskIdentifier = .invalid
                backgroundTask = UIApplication.shared.beginBackgroundTask(withName: "TelegramExport") {
                    if backgroundTask != .invalid {
                        UIApplication.shared.endBackgroundTask(backgroundTask)
                        backgroundTask = .invalid
                    }
                }
                defer {
                    if backgroundTask != .invalid {
                        UIApplication.shared.endBackgroundTask(backgroundTask)
                    }
                }

                if let tgURL = URL(string: "tg://resolve?domain=\(username)&start=\(payload)") {
                    UIApplication.shared.open(tgURL, options: [:]) { opened in
                        if !opened, let webURL = URL(string: "https://t.me/\(username)?start=\(payload)") {
                            UIApplication.shared.open(webURL)
                        }
                    }
                }
                status = "Нажмите Start в своём боте и вернитесь в приложение."

                let chatID = try await waitForStart(payload: payload, token: cleanToken)
                status = "Отправляю данные…"
                try await action(chatID, cleanToken)
                status = "Готово! Данные отправлены в Telegram."
            } catch {
                status = "Ошибка: \(error.localizedDescription)"
            }
        }
    }

    private func botUsername(token: String) async throws -> String {
        let me = try await api("getMe", [:], token: token)
        guard let username = (me["result"] as? [String: Any])?["username"] as? String else {
            throw TelegramError.api("Не удалось определить имя бота. Проверьте токен.")
        }
        return username
    }

    private func waitForStart(payload: String, token: String) async throws -> Int64 {
        var offset = 0
        let deadline = Date().addingTimeInterval(180)

        while Date() < deadline {
            if Task.isCancelled { throw TelegramError.cancelled }

            let json = try await api("getUpdates", [
                "offset": offset,
                "timeout": 0,
                "allowed_updates": ["message"]
            ], token: token)

            if let updates = json["result"] as? [[String: Any]] {
                for update in updates {
                    if let id = (update["update_id"] as? NSNumber)?.intValue {
                        offset = max(offset, id + 1)
                    }
                    guard let message = update["message"] as? [String: Any],
                          let text = message["text"] as? String,
                          let chat = message["chat"] as? [String: Any],
                          let chatID = (chat["id"] as? NSNumber)?.int64Value else { continue }
                    if text.contains("/start") && text.contains(payload) {
                        return chatID
                    }
                }
            }

            try await Task.sleep(nanoseconds: 1_500_000_000)
        }

        throw TelegramError.timeout
    }

    private func sendText(_ report: String, chatID: Int64, token: String) async throws {
        for chunk in chunks(report) {
            _ = try await api("sendMessage", [
                "chat_id": chatID,
                "text": chunk,
                "parse_mode": "HTML",
                "disable_web_page_preview": true
            ], token: token)
        }
    }

    private func sendDocument(_ url: URL, chatID: Int64, token: String) async throws {
        let boundary = "Boundary-\(UUID().uuidString)"
        let fileData = try Data(contentsOf: url)
        var body = Data()

        func append(_ text: String) {
            body.append(Data(text.utf8))
        }

        append("--\(boundary)\r\n")
        append("Content-Disposition: form-data; name=\"chat_id\"\r\n\r\n\(chatID)\r\n")
        append("--\(boundary)\r\n")
        append("Content-Disposition: form-data; name=\"caption\"\r\n\r\nРезервная копия «Смены»\r\n")
        append("--\(boundary)\r\n")
        append("Content-Disposition: form-data; name=\"document\"; filename=\"shifts-backup.db\"\r\n")
        append("Content-Type: application/octet-stream\r\n\r\n")
        body.append(fileData)
        append("\r\n--\(boundary)--\r\n")

        guard let apiURL = URL(string: "https://api.telegram.org/bot\(token)/sendDocument") else {
            throw TelegramError.api("Некорректный адрес Telegram API.")
        }
        var request = URLRequest(url: apiURL)
        request.httpMethod = "POST"
        request.setValue("multipart/form-data; boundary=\(boundary)", forHTTPHeaderField: "Content-Type")
        request.httpBody = body
        request.timeoutInterval = 60

        let (data, _) = try await URLSession.shared.data(for: request)
        try validate(data)
    }

    private func api(_ method: String, _ params: [String: Any], token: String) async throws -> [String: Any] {
        guard let url = URL(string: "https://api.telegram.org/bot\(token)/\(method)") else {
            throw TelegramError.api("Некорректный адрес Telegram API.")
        }
        var request = URLRequest(url: url)
        request.httpMethod = "POST"
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")
        request.httpBody = try JSONSerialization.data(withJSONObject: params)
        request.timeoutInterval = 30

        let (data, _) = try await URLSession.shared.data(for: request)
        guard let json = try JSONSerialization.jsonObject(with: data) as? [String: Any] else {
            throw TelegramError.api("Telegram вернул непонятный ответ.")
        }
        if (json["ok"] as? Bool) != true {
            throw TelegramError.api(json["description"] as? String ?? "Ошибка Telegram API.")
        }
        return json
    }

    private func validate(_ data: Data) throws {
        guard let json = try JSONSerialization.jsonObject(with: data) as? [String: Any] else {
            throw TelegramError.api("Telegram вернул непонятный ответ.")
        }
        if (json["ok"] as? Bool) != true {
            throw TelegramError.api(json["description"] as? String ?? "Ошибка Telegram API.")
        }
    }

    private func chunks(_ text: String, limit: Int = 4000) -> [String] {
        let blocks = text.components(separatedBy: "\n\n")
        var result: [String] = []
        var current = ""

        func flush() {
            if !current.isEmpty {
                result.append(current)
                current = ""
            }
        }

        for block in blocks {
            if block.count <= limit {
                let candidate = current.isEmpty ? block : current + "\n\n" + block
                if candidate.count > limit {
                    flush()
                    current = block
                } else {
                    current = candidate
                }
                continue
            }

            flush()
            var rest = block
            while rest.count > limit {
                let prefix = String(rest.prefix(limit))
                if let newline = prefix.lastIndex(of: "\n") {
                    result.append(String(rest[..<newline]))
                    rest = String(rest[rest.index(after: newline)...])
                } else {
                    result.append(prefix)
                    rest = String(rest.dropFirst(limit))
                }
            }
            current = rest
        }

        flush()
        return result
    }
}
