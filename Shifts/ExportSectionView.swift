import SwiftUI
import UIKit

struct ExportSectionView: View {
    @EnvironmentObject private var store: Store
    @EnvironmentObject private var exportSettings: ExportSettings
    @Environment(\.colorScheme) private var colorScheme
    @StateObject private var telegram = TelegramExporter()

    @State private var exportError: String?
    @State private var pngImage: UIImage?
    @State private var pngFileURL: URL?
    @State private var showPNGPreview = false
    @State private var isRenderingPNG = false

    private var allBinding: Binding<Bool> {
        Binding(
            get: {
                let o = exportSettings.telegramOptions
                return o.shifts && o.offs && o.hours && o.tips && o.pay &&
                    o.notes && o.calendar && o.chart && o.types && o.planned && o.paid
            },
            set: { value in
                exportSettings.telegramOptions = ExportOptions(
                    shifts: value,
                    hours: value,
                    tips: value,
                    pay: value,
                    notes: value,
                    offs: value,
                    calendar: value,
                    chart: value,
                    types: value,
                    planned: value,
                    paid: value
                )
            }
        )
    }

    private var anySelected: Bool {
        exportSettings.telegramOptions.anySelected
    }

    private var pngAnySelected: Bool {
        exportSettings.pngOptions.anySelected
    }

    private var pngAllBinding: Binding<Bool> {
        Binding(
            get: {
                let o = exportSettings.pngOptions
                return o.shifts && o.offs && o.hours && o.tips && o.pay &&
                    o.notes && o.calendar && o.chart && o.types && o.planned && o.paid
            },
            set: { value in
                exportSettings.pngOptions = ExportOptions(
                    shifts: value,
                    hours: value,
                    tips: value,
                    pay: value,
                    notes: value,
                    offs: value,
                    calendar: value,
                    chart: value,
                    types: value,
                    planned: value,
                    paid: value
                )
            }
        )
    }

    private var pngColorScheme: ColorScheme {
        switch store.data.settings.theme {
        case .light: return .light
        case .dark: return .dark
        case .system: return colorScheme
        }
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            SectionTitle(text: "Экспорт")
                .padding(.top, 8)

            Text("Период экспорта")
                .font(.caption)
                .foregroundStyle(Color.appHint)

            ExportPeriodPicker(period: $exportSettings.period)
                .padding(16)
                .card()

            HintText(text: "Один период применяется и к Telegram, и к PNG. Настройки Telegram и PNG хранятся отдельно и сохраняются после перезапуска.")

            SectionTitle(text: "Telegram")
                .padding(.top, 8)

            VStack(spacing: 0) {
                VStack(alignment: .leading, spacing: 6) {
                    Text("Токен вашего бота")
                        .font(.caption)
                        .foregroundStyle(Color.appHint)
                    SecureField("123456789:AA...", text: $exportSettings.botToken)
                        .textInputAutocapitalization(.never)
                        .autocorrectionDisabled()
                }
                .padding(16)

                Divider().padding(.leading, 16)

                Button {
                    exportSettings.saveToken()
                    hideKeyboard()
                } label: {
                    HStack(spacing: 8) {
                        Image(systemName: "key.fill")
                        Text("Сохранить токен")
                        Spacer()
                        if exportSettings.tokenIsSaved {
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
                toggleRow("Смены и события", isOn: $exportSettings.telegramOptions.shifts)
                Divider().padding(.leading, 16)
                toggleRow("Выходные", isOn: $exportSettings.telegramOptions.offs)
                Divider().padding(.leading, 16)
                toggleRow("Часы", isOn: $exportSettings.telegramOptions.hours)
                Divider().padding(.leading, 16)
                toggleRow("Расчётный заработок", isOn: $exportSettings.telegramOptions.pay)
                Divider().padding(.leading, 16)
                toggleRow("Чаевые", isOn: $exportSettings.telegramOptions.tips)
                Divider().padding(.leading, 16)
                toggleRow("Планируемый заработок", isOn: $exportSettings.telegramOptions.planned)
                Divider().padding(.leading, 16)
                toggleRow("Фактические выплаты", isOn: $exportSettings.telegramOptions.paid)
                Divider().padding(.leading, 16)
                toggleRow("Заметки", isOn: $exportSettings.telegramOptions.notes)
                Divider().padding(.leading, 16)
                toggleRow("Календарь", isOn: $exportSettings.telegramOptions.calendar)
                Divider().padding(.leading, 16)
                toggleRow("График", isOn: $exportSettings.telegramOptions.chart)
                Divider().padding(.leading, 16)
                toggleRow("Расшифровка цветов", isOn: $exportSettings.telegramOptions.types)
                Divider().padding(.leading, 16)
                toggleRow("Всё вместе", isOn: allBinding)
            }
            .card()

            Button {
                let periodData = store.periodData(for: exportSettings.period)
                let report = TelegramReport.build(
                    periodData: periodData,
                    options: exportSettings.telegramOptions
                )
                telegram.send(report: report, token: exportSettings.botToken)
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
                        .fill(anySelected && exportSettings.tokenReady ? Color.accentColor : Color.gray.opacity(0.3))
                )
                .foregroundStyle(Color.white)
            }
            .buttonStyle(.plain)
            .disabled(!anySelected || !exportSettings.tokenReady || telegram.isBusy)
            .padding(.top, 4)

            if !telegram.status.isEmpty {
                Text(telegram.status)
                    .font(.footnote)
                    .foregroundStyle(telegram.status.hasPrefix("Ошибка") ? Color.red : Color.appHint)
                    .frame(maxWidth: .infinity, alignment: .leading)
            }

            HintText(text: "Откроется ваш бот. Нажмите в нём Start и вернитесь в приложение — данные придут в чат. Галочки выбирают, что попадёт в сообщение: таблица, расчётный и планируемый заработок, фактические выплаты, чаевые, график, расшифровка цветов и заметки. Если Telegram не открывается, проверьте VPN.")

            SectionTitle(text: "PNG")
                .padding(.top, 8)

            VStack(spacing: 0) {
                toggleRow("Смены и события", isOn: $exportSettings.pngOptions.shifts)
                Divider().padding(.leading, 16)
                toggleRow("Выходные", isOn: $exportSettings.pngOptions.offs)
                Divider().padding(.leading, 16)
                toggleRow("Часы", isOn: $exportSettings.pngOptions.hours)
                Divider().padding(.leading, 16)
                toggleRow("Расчётный заработок", isOn: $exportSettings.pngOptions.pay)
                Divider().padding(.leading, 16)
                toggleRow("Чаевые", isOn: $exportSettings.pngOptions.tips)
                Divider().padding(.leading, 16)
                toggleRow("Планируемый заработок", isOn: $exportSettings.pngOptions.planned)
                Divider().padding(.leading, 16)
                toggleRow("Фактические выплаты", isOn: $exportSettings.pngOptions.paid)
                Divider().padding(.leading, 16)
                toggleRow("Заметки", isOn: $exportSettings.pngOptions.notes)
                Divider().padding(.leading, 16)
                toggleRow("Календарь", isOn: $exportSettings.pngOptions.calendar)
                Divider().padding(.leading, 16)
                toggleRow("График", isOn: $exportSettings.pngOptions.chart)
                Divider().padding(.leading, 16)
                toggleRow("Расшифровка цветов", isOn: $exportSettings.pngOptions.types)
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

            HintText(text: "PNG можно сохранить в Фото или отправить в Telegram, WhatsApp и другие приложения через системное меню. Галочки PNG не влияют на Telegram и наоборот.")
        }
        .sheet(isPresented: $showPNGPreview) {
            if let pngImage {
                PNGPreviewSheet(image: pngImage, fileURL: pngFileURL)
            }
        }
        .alert("Ошибка", isPresented: Binding(
            get: { exportError != nil },
            set: { if !$0 { exportError = nil } }
        )) {
            Button("OK", role: .cancel) {}
        } message: {
            Text(exportError ?? "")
        }
    }

    private func toggleRow(_ title: String, isOn: Binding<Bool>) -> some View {
        Toggle(title, isOn: isOn)
            .padding(.horizontal, 16)
            .padding(.vertical, 10)
    }

    private func generatePNG() {
        let periodData = store.periodData(for: exportSettings.period)
        let options = exportSettings.pngOptions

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
                exportError = "Не удалось создать PNG."
            }
            isRenderingPNG = false
        }
    }
}
