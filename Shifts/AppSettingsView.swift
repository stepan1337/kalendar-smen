import SwiftUI
import UniformTypeIdentifiers
import UIKit
import UserNotifications

struct AppSettingsView: View {
    @EnvironmentObject private var store: Store
    @Environment(\.colorScheme) private var colorScheme
    @StateObject private var telegram = TelegramExporter()

    @State private var showShare = false
    @State private var exportURL: URL?
    @State private var showImport = false
    @State private var alert: SettingsAlert?

    @State private var sendShifts = true
    @State private var sendHours = true
    @State private var sendTips = true
    @State private var sendPay = true
    @State private var sendNotes = true

    @State private var exportPeriod = ExportPeriod.currentMonth()
    @State private var databaseScope: DatabaseScope = .all

    @State private var pngShifts = true
    @State private var pngOffs = true
    @State private var pngHours = true
    @State private var pngPay = true
    @State private var pngTips = true
    @State private var pngNotes = true
    @State private var pngCalendar = true
    @State private var pngChart = true
    @State private var pngTypes = true
    @State private var pngImage: UIImage?
    @State private var pngFileURL: URL?
    @State private var showPNGPreview = false
    @State private var isRenderingPNG = false

    @State private var botToken = ""
    @State private var loadedToken = false

    @AppStorage("reminderEnabled") private var reminderEnabled = false
    @AppStorage("reminderHour") private var reminderHour = 20
    @AppStorage("reminderMinute") private var reminderMinute = 55
    @AppStorage("reminderMessage") private var reminderMessage = ReminderManager.defaultMessage
    @State private var reminderTime = Date()
    @State private var notificationsDenied = false

    private enum DatabaseScope: String, CaseIterable, Identifiable {
        case all = "Весь календарь"
        case period = "Выбранный период"

        var id: String { rawValue }
    }

    private enum SettingsAlert: Identifiable {
        case restore(AppData)
        case delete
        case error(String)

        var id: String {
            switch self {
            case .restore: return "restore"
            case .delete: return "delete"
            case .error(let message): return "error-" + message
            }
        }
    }

    private var themeBinding: Binding<AppTheme> {
        Binding(
            get: { store.data.settings.theme },
            set: { next in store.updateSettings { $0.theme = next } }
        )
    }

    private var allBinding: Binding<Bool> {
        Binding(
            get: { sendShifts && sendHours && sendTips && sendPay && sendNotes },
            set: { value in
                sendShifts = value
                sendHours = value
                sendTips = value
                sendPay = value
                sendNotes = value
            }
        )
    }

    private var anySelected: Bool {
        sendShifts || sendHours || sendTips || sendPay || sendNotes
    }

    private var pngAnySelected: Bool {
        pngShifts || pngOffs || pngHours || pngPay || pngTips || pngNotes || pngCalendar || pngChart || pngTypes
    }

    private var pngColorScheme: ColorScheme {
        switch store.data.settings.theme {
        case .light: return .light
        case .dark: return .dark
        case .system: return colorScheme
        }
    }

    private var pngAllBinding: Binding<Bool> {
        Binding(
            get: {
                pngShifts && pngOffs && pngHours && pngPay && pngTips &&
                pngNotes && pngCalendar && pngChart && pngTypes
            },
            set: { value in
                pngShifts = value
                pngOffs = value
                pngHours = value
                pngPay = value
                pngTips = value
                pngNotes = value
                pngCalendar = value
                pngChart = value
                pngTypes = value
            }
        )
    }

    private var tokenReady: Bool {
        !botToken.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
    }

    private var tokenIsSaved: Bool {
        let saved = Keychain.get("telegramBotToken") ?? ""
        return tokenReady && botToken.trimmingCharacters(in: .whitespacesAndNewlines) == saved
    }

    private var reminderBinding: Binding<Bool> {
        Binding(
            get: { reminderEnabled },
            set: { next in
                if next {
                    Task {
                        let granted = await ReminderManager.requestPermission()
                        await MainActor.run {
                            if granted {
                                reminderEnabled = true
                                notificationsDenied = false
                                scheduleReminder()
                            } else {
                                reminderEnabled = false
                                notificationsDenied = true
                            }
                        }
                    }
                } else {
                    reminderEnabled = false
                    ReminderManager.sync(
                        enabled: false,
                        hour: reminderHour,
                        minute: reminderMinute,
                        message: reminderMessage
                    )
                }
            }
        )
    }

    private func scheduleReminder() {
        ReminderManager.sync(
            enabled: reminderEnabled,
            hour: reminderHour,
            minute: reminderMinute,
            message: reminderMessage
        )
    }

    private func updateReminderTime(_ date: Date) {
        let components = Calendar.current.dateComponents([.hour, .minute], from: date)
        reminderHour = components.hour ?? 20
        reminderMinute = components.minute ?? 55
        if reminderEnabled {
            scheduleReminder()
        }
    }

    var body: some View {
        ScrollView {
            VStack(spacing: 8) {
                SectionTitle(text: "Оформление")

                VStack(spacing: 0) {
                    Picker("Тема", selection: themeBinding) {
                        ForEach(AppTheme.allCases, id: \.self) { item in
                            Text(item.title).tag(item)
                        }
                    }
                    .pickerStyle(.segmented)
                    .padding(16)
                }
                .card()

                HintText(text: "«Системная» следует настройкам iPhone. Светлую или тёмную можно включить вручную.")

                SectionTitle(text: "Напоминания")
                    .padding(.top, 8)

                VStack(spacing: 0) {
                    Toggle("Напоминать про часы и чаевые", isOn: reminderBinding)
                        .padding(.horizontal, 16)
                        .padding(.vertical, 12)

                    if reminderEnabled {
                        Divider().padding(.leading, 16)

                        DatePicker("Время", selection: $reminderTime, displayedComponents: .hourAndMinute)
                            .padding(.horizontal, 16)
                            .padding(.vertical, 10)
                            .onChange(of: reminderTime) { _, date in
                                updateReminderTime(date)
                            }

                        Divider().padding(.leading, 16)

                        VStack(alignment: .leading, spacing: 6) {
                            Text("Текст напоминания")
                                .font(.caption)
                                .foregroundStyle(Color.appHint)
                            TextField("Пора проставить часы и чаевые", text: $reminderMessage)
                                .onChange(of: reminderMessage) { _, _ in
                                    scheduleReminder()
                                }
                        }
                        .padding(16)
                    }
                }
                .card()

                HintText(text: "Уведомление приходит каждый день в выбранное время, даже если приложение закрыто. Разрешите уведомления при первом включении.")

                if notificationsDenied {
                    Button("Открыть настройки уведомлений") {
                        if let url = URL(string: UIApplication.openSettingsURLString) {
                            UIApplication.shared.open(url)
                        }
                    }
                    .font(.footnote.weight(.medium))
                    .foregroundStyle(Color.accentColor)
                }

                SectionTitle(text: "Сохранение и восстановление")
                    .padding(.top, 8)

                VStack(spacing: 0) {
                    Button {
                        exportBackup()
                    } label: {
                        actionRow(
                            icon: "square.and.arrow.up",
                            title: "Сохранить календарь в файл",
                            subtitle: "Файл .db со сменами, типами, заметками и настройками"
                        )
                    }
                    .buttonStyle(.plain)

                    Divider().padding(.leading, 16)

                    Button {
                        showImport = true
                    } label: {
                        actionRow(
                            icon: "square.and.arrow.down",
                            title: "Восстановить из файла",
                            subtitle: "Заменит текущие данные содержимым сохранённого .db"
                        )
                    }
                    .buttonStyle(.plain)
                }
                .card()

                HintText(text: "Файл можно сохранить в «Файлы», отправить в Telegram или на почту. При восстановлении текущий календарь заменяется данными из файла.")

                SectionTitle(text: "Период экспорта")
                    .padding(.top, 8)

                ExportPeriodPicker(period: $exportPeriod)
                    .padding(16)
                    .card()

                HintText(text: "Один период применяется и к Telegram, и к PNG.")

                SectionTitle(text: "Telegram")
                    .padding(.top, 8)

                VStack(spacing: 0) {
                    VStack(alignment: .leading, spacing: 6) {
                        Text("Токен вашего бота")
                            .font(.caption)
                            .foregroundStyle(Color.appHint)
                        SecureField("123456789:AA...", text: $botToken)
                            .textInputAutocapitalization(.never)
                            .autocorrectionDisabled()
                    }
                    .padding(16)

                    Divider().padding(.leading, 16)

                    Button {
                        Keychain.set(botToken.trimmingCharacters(in: .whitespacesAndNewlines), for: "telegramBotToken")
                        hideKeyboard()
                    } label: {
                        HStack(spacing: 8) {
                            Image(systemName: "key.fill")
                            Text("Сохранить токен")
                            Spacer()
                            if tokenIsSaved {
                                Image(systemName: "checkmark.circle.fill")
                                    .foregroundStyle(Color.green)
                            }
                        }
                        .padding(16)
                        .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                }
                .card()

                HintText(text: "Создайте своего бота у @BotFather и вставьте сюда его токен. Данные будут отправляться через вашего бота, а не через наш. Токен хранится в Keychain.")

                VStack(spacing: 0) {
                    toggleRow("Смены", isOn: $sendShifts)
                    Divider().padding(.leading, 16)
                    toggleRow("Часы", isOn: $sendHours)
                    Divider().padding(.leading, 16)
                    toggleRow("Чаевые", isOn: $sendTips)
                    Divider().padding(.leading, 16)
                    toggleRow("Ставка и оплата", isOn: $sendPay)
                    Divider().padding(.leading, 16)
                    toggleRow("Заметки", isOn: $sendNotes)
                    Divider().padding(.leading, 16)
                    toggleRow("Всё вместе", isOn: allBinding)
                }
                .card()

                Button {
                    let periodData = store.periodData(for: exportPeriod)
                    let options = ExportOptions(
                        shifts: sendShifts,
                        hours: sendHours,
                        tips: sendTips,
                        pay: sendPay,
                        notes: sendNotes
                    )
                    let report = TelegramReport.build(periodData: periodData, options: options)
                    telegram.send(report: report, token: botToken)
                } label: {
                    HStack(spacing: 8) {
                        Image(systemName: "paperplane.fill")
                        Text("Выгрузить статистику в Telegram")
                    }
                    .font(.body.weight(.medium))
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 13)
                    .background(
                        RoundedRectangle(cornerRadius: 12, style: .continuous)
                            .fill(anySelected && tokenReady ? Color.accentColor : Color.gray.opacity(0.3))
                    )
                    .foregroundStyle(Color.white)
                }
                .buttonStyle(.plain)
                .disabled(!anySelected || !tokenReady || telegram.isBusy)
                .padding(.top, 4)

                VStack(alignment: .leading, spacing: 6) {
                    Text("Что выгружать в .db")
                        .font(.caption)
                        .foregroundStyle(Color.appHint)
                    Picker("Что выгружать в .db", selection: $databaseScope) {
                        ForEach(DatabaseScope.allCases) { scope in
                            Text(scope.rawValue).tag(scope)
                        }
                    }
                    .pickerStyle(.segmented)
                }
                .padding(.top, 6)

                Button {
                    do {
                        let data = databaseScope == .all ? store.data : store.exportData(for: exportPeriod)
                        let url = try BackupManager.export(data)
                        telegram.sendDatabase(url: url, token: botToken)
                    } catch {
                        alert = .error(error.localizedDescription)
                    }
                } label: {
                    HStack(spacing: 8) {
                        Image(systemName: "doc.badge.arrow.up")
                        Text("Выгрузить календарь Telegram")
                            .lineLimit(1)
                            .minimumScaleFactor(0.75)
                    }
                    .font(.body.weight(.medium))
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 12)
                    .background(
                        RoundedRectangle(cornerRadius: 12, style: .continuous)
                            .stroke(tokenReady ? Color.accentColor : Color.gray.opacity(0.4), lineWidth: 1)
                    )
                    .foregroundStyle(tokenReady ? Color.accentColor : Color.gray)
                }
                .buttonStyle(.plain)
                .disabled(!tokenReady || telegram.isBusy)
                .padding(.top, 2)

                if databaseScope == .period {
                    Text("При восстановлении такого файла календарь заменится только выбранным периодом.")
                        .font(.caption)
                        .foregroundStyle(Color.orange)
                        .frame(maxWidth: .infinity, alignment: .leading)
                }

                if !telegram.status.isEmpty {
                    Text(telegram.status)
                        .font(.footnote)
                        .foregroundStyle(telegram.status.hasPrefix("Ошибка") ? Color.red : Color.appHint)
                        .frame(maxWidth: .infinity, alignment: .leading)
                }

                HintText(text: "Откроется ваш бот. Нажмите в нём Start и вернитесь в приложение — данные придут в чат. Статистика отправляется за выбранный период, .db — весь календарь или выбранный период. Заметки включаются, если включена галочка «Заметки». Если Telegram не открывается, проверьте VPN.")

                SectionTitle(text: "PNG")
                    .padding(.top, 8)

                VStack(spacing: 0) {
                    toggleRow("Смены и события", isOn: $pngShifts)
                    Divider().padding(.leading, 16)
                    toggleRow("Выходные", isOn: $pngOffs)
                    Divider().padding(.leading, 16)
                    toggleRow("Часы", isOn: $pngHours)
                    Divider().padding(.leading, 16)
                    toggleRow("Оплата", isOn: $pngPay)
                    Divider().padding(.leading, 16)
                    toggleRow("Чаевые", isOn: $pngTips)
                    Divider().padding(.leading, 16)
                    toggleRow("Заметки", isOn: $pngNotes)
                    Divider().padding(.leading, 16)
                    toggleRow("Календарь", isOn: $pngCalendar)
                    Divider().padding(.leading, 16)
                    toggleRow("График", isOn: $pngChart)
                    Divider().padding(.leading, 16)
                    toggleRow("Легенда типов", isOn: $pngTypes)
                    Divider().padding(.leading, 16)
                    toggleRow("Всё вместе", isOn: pngAllBinding)
                }
                .card()

                Button {
                    generatePNG()
                } label: {
                    HStack(spacing: 8) {
                        Image(systemName: "photo.on.rectangle")
                        Text("Сгенерировать PNG")
                    }
                    .font(.body.weight(.medium))
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 13)
                    .background(
                        RoundedRectangle(cornerRadius: 12, style: .continuous)
                            .fill(pngAnySelected ? Color.accentColor : Color.gray.opacity(0.3))
                    )
                    .foregroundStyle(Color.white)
                }
                .buttonStyle(.plain)
                .disabled(!pngAnySelected || isRenderingPNG)
                .padding(.top, 4)

                if isRenderingPNG {
                    ProgressView("Готовлю изображение…")
                        .font(.footnote)
                        .padding(.top, 4)
                }

                HintText(text: "PNG можно сохранить в Фото или отправить в Telegram, WhatsApp и другие приложения через системное меню.")

                SectionTitle(text: "Опасная зона")
                    .padding(.top, 8)

                VStack(spacing: 0) {
                    Button {
                        alert = .delete
                    } label: {
                        actionRow(
                            icon: "trash",
                            title: "Удалить все данные",
                            subtitle: "Смены, типы, заметки и настройки без возможности восстановления",
                            destructive: true
                        )
                    }
                    .buttonStyle(.plain)
                }
                .card()
            }
            .padding(.horizontal, 16)
            .padding(.top, 8)
            .padding(.bottom, 12)
        }
        .onAppear {
            if !loadedToken {
                botToken = Keychain.get("telegramBotToken") ?? ""
                loadedToken = true
            }

            let components = DateComponents(hour: reminderHour, minute: reminderMinute)
            reminderTime = Calendar.current.date(from: components) ?? Date()

            if reminderEnabled {
                ReminderManager.sync(enabled: true, hour: reminderHour, minute: reminderMinute, message: reminderMessage)
            }

            Task {
                let status = await ReminderManager.authorizationStatus()
                if status == .denied {
                    await MainActor.run { notificationsDenied = true }
                }
            }
        }
        .scrollDismissesKeyboard(.interactively)
        .sheet(isPresented: $showShare) {
            if let exportURL {
                ShareSheet(items: [exportURL])
            }
        }
        .sheet(isPresented: $showPNGPreview) {
            if let pngImage {
                PNGPreviewSheet(image: pngImage, fileURL: pngFileURL)
            }
        }
        .fileImporter(
            isPresented: $showImport,
            allowedContentTypes: [.data, .item],
            allowsMultipleSelection: false
        ) { result in
            handleImport(result)
        }
        .alert(item: $alert) { item in
            switch item {
            case .restore(let data):
                return Alert(
                    title: Text("Заменить все данные?"),
                    message: Text("Текущие смены, типы, заметки и настройки будут заменены содержимым файла."),
                    primaryButton: .destructive(Text("Заменить")) {
                        store.replaceAll(data)
                    },
                    secondaryButton: .cancel(Text("Отмена"))
                )
            case .delete:
                return Alert(
                    title: Text("Удалить все данные?"),
                    message: Text("Смены, типы, заметки и настройки будут удалены без возможности восстановления."),
                    primaryButton: .destructive(Text("Удалить")) {
                        store.resetAll()
                    },
                    secondaryButton: .cancel(Text("Отмена"))
                )
            case .error(let message):
                return Alert(
                    title: Text("Ошибка"),
                    message: Text(message),
                    dismissButton: .default(Text("OK"))
                )
            }
        }
    }

    private func actionRow(icon: String, title: String, subtitle: String, destructive: Bool = false) -> some View {
        HStack(spacing: 12) {
            Image(systemName: icon)
                .font(.body.weight(.medium))
                .foregroundStyle(destructive ? Color.red : Color.accentColor)
                .frame(width: 24)
            VStack(alignment: .leading, spacing: 2) {
                Text(title)
                    .foregroundStyle(destructive ? Color.red : Color.primary)
                Text(subtitle)
                    .font(.caption)
                    .foregroundStyle(Color.appHint)
            }
            Spacer(minLength: 8)
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 12)
        .contentShape(Rectangle())
    }

    private func toggleRow(_ title: String, isOn: Binding<Bool>) -> some View {
        Toggle(title, isOn: isOn)
            .padding(.horizontal, 16)
            .padding(.vertical, 10)
    }

    private func exportBackup() {
        do {
            exportURL = try BackupManager.export(store.data)
            showShare = true
        } catch {
            alert = .error(error.localizedDescription)
        }
    }

    private func handleImport(_ result: Result<[URL], Error>) {
        switch result {
        case .success(let urls):
            guard let url = urls.first else { return }
            let access = url.startAccessingSecurityScopedResource()
            defer { if access { url.stopAccessingSecurityScopedResource() } }
            do {
                let data = try BackupManager.load(from: url)
                alert = .restore(data)
            } catch {
                alert = .error(error.localizedDescription)
            }
        case .failure(let error):
            alert = .error(error.localizedDescription)
        }
    }

    private func generatePNG() {
        let periodData = store.periodData(for: exportPeriod)
        let options = ExportOptions(
            shifts: pngShifts,
            hours: pngHours,
            tips: pngTips,
            pay: pngPay,
            notes: pngNotes,
            offs: pngOffs,
            calendar: pngCalendar,
            chart: pngChart,
            types: pngTypes
        )

        isRenderingPNG = true
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.05) {
            if let image = ExportImageRenderer.render(
                periodData: periodData,
                options: options,
                colorScheme: pngColorScheme
            ) {
                pngImage = image
                pngFileURL = ExportImageRenderer.writePNG(image)
                showPNGPreview = true
            } else {
                alert = .error("Не удалось создать PNG.")
            }
            isRenderingPNG = false
        }
    }
}
