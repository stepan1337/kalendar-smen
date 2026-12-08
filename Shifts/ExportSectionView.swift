import SwiftUI
import UIKit

struct ExportSectionView: View {
    @EnvironmentObject private var store: Store
    @EnvironmentObject private var exportSettings: ExportSettings
    @Environment(\.colorScheme) private var colorScheme
    @StateObject private var telegram = TelegramExporter()

    @State private var sendShifts = true
    @State private var sendOffs = true
    @State private var sendHours = true
    @State private var sendTips = true
    @State private var sendPay = true
    @State private var sendNotes = true
    @State private var sendCalendar = true
    @State private var sendChart = true
    @State private var sendTypes = true

    @State private var exportError: String?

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

    private var allBinding: Binding<Bool> {
        Binding(
            get: {
                sendShifts && sendOffs && sendHours && sendTips && sendPay &&
                sendNotes && sendCalendar && sendChart && sendTypes
            },
            set: { value in
                sendShifts = value
                sendOffs = value
                sendHours = value
                sendTips = value
                sendPay = value
                sendNotes = value
                sendCalendar = value
                sendChart = value
                sendTypes = value
            }
        )
    }

    private var anySelected: Bool {
        sendShifts || sendOffs || sendHours || sendTips || sendPay ||
        sendNotes || sendCalendar || sendChart || sendTypes
    }

    private var pngAnySelected: Bool {
        pngShifts || pngOffs || pngHours || pngPay || pngTips ||
        pngNotes || pngCalendar || pngChart || pngTypes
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

            HintText(text: "Один период применяется и к Telegram, и к PNG.")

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
                toggleRow("Смены и события", isOn: $sendShifts)
                Divider().padding(.leading, 16)
                toggleRow("Выходные", isOn: $sendOffs)
                Divider().padding(.leading, 16)
                toggleRow("Часы", isOn: $sendHours)
                Divider().padding(.leading, 16)
                toggleRow("Оплата", isOn: $sendPay)
                Divider().padding(.leading, 16)
                toggleRow("Чаевые", isOn: $sendTips)
                Divider().padding(.leading, 16)
                toggleRow("Заметки", isOn: $sendNotes)
                Divider().padding(.leading, 16)
                toggleRow("Календарь", isOn: $sendCalendar)
                Divider().padding(.leading, 16)
                toggleRow("График", isOn: $sendChart)
                Divider().padding(.leading, 16)
                toggleRow("Расшифровка цветов", isOn: $sendTypes)
                Divider().padding(.leading, 16)
                toggleRow("Всё вместе", isOn: allBinding)
            }
            .card()

            Button {
                let periodData = store.periodData(for: exportSettings.period)
                let options = ExportOptions(
                    shifts: sendShifts,
                    hours: sendHours,
                    tips: sendTips,
                    pay: sendPay,
                    notes: sendNotes,
                    offs: sendOffs,
                    calendar: sendCalendar,
                    chart: sendChart,
                    types: sendTypes
                )
                let report = TelegramReport.build(periodData: periodData, options: options)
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

            HintText(text: "Откроется ваш бот. Нажмите в нём Start и вернитесь в приложение — данные придут в чат. Статистика отправляется за выбранный период. Галочки выбирают, что попадёт в сообщение: таблица смен, итоги, график, расшифровка цветов и заметки. Если Telegram не открывается, проверьте VPN.")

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
                toggleRow("Расшифровка цветов", isOn: $pngTypes)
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
                exportError = "Не удалось создать PNG."
            }
            isRenderingPNG = false
        }
    }
}
