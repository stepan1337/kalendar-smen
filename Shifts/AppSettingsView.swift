import SwiftUI
import UniformTypeIdentifiers
import UIKit
import UserNotifications

struct AppSettingsView: View {
    @EnvironmentObject private var store: Store

    @State private var showShare = false
    @State private var exportURL: URL?
    @State private var showImport = false
    @State private var alert: SettingsAlert?

    @AppStorage("reminderEnabled") private var reminderEnabled = false
    @AppStorage("reminderHour") private var reminderHour = 20
    @AppStorage("reminderMinute") private var reminderMinute = 55
    @AppStorage("reminderMessage") private var reminderMessage = ReminderManager.defaultMessage
    @State private var reminderTime = Date()
    @State private var notificationsDenied = false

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
}
