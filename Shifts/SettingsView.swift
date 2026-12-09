import SwiftUI

struct ShiftSettingsView: View {
    @EnvironmentObject private var store: Store

    @State private var rateText = ""
    @State private var dayRateText = ""
    @State private var currencyText = ""
    @State private var loaded = false

    private var mode: PayMode { store.data.settings.payMode }

    var body: some View {
        ScrollView {
            VStack(spacing: 8) {
                SectionTitle(text: "Как считать оплату")

                VStack(spacing: 0) {
                    Picker("Режим", selection: modeBinding) {
                        ForEach(PayMode.allCases, id: \.self) { item in
                            Text(item.title).tag(item)
                        }
                    }
                    .pickerStyle(.segmented)
                    .padding(16)

                    Divider().padding(.leading, 16)

                    if mode == .hour {
                        fieldRow(title: "Сколько платят за час", text: $rateText)
                    } else {
                        fieldRow(title: "Сколько платят за рабочий день", text: $dayRateText)
                    }

                    Divider().padding(.leading, 16)
                    fieldRow(title: "Валюта", text: $currencyText, decimal: false)
                }
                .card()

                HintText(text: "Выбери, как платят: за отработанные часы или фиксированно за смену. Чаевые считаются отдельно и прибавляются к итогу.")

                SectionTitle(text: "Итоги за всё время")
                TotalsCard()
            }
            .padding(.horizontal, 16)
            .padding(.top, 8)
            .padding(.bottom, 12)
        }
        .onAppear {
            guard !loaded else { return }
            loadFields()
            loaded = true
        }
        .scrollDismissesKeyboard(.interactively)
        .keyboardDoneBar()
        .onChange(of: store.resetVersion) { _, _ in
            loadFields()
        }
        .onChange(of: rateText) { _, value in
            store.updateSettings { $0.rate = Format.parse(value) }
        }
        .onChange(of: dayRateText) { _, value in
            store.updateSettings { $0.dayRate = Format.parse(value) }
        }
        .onChange(of: currencyText) { _, value in
            store.updateSettings { $0.currency = value.trimmingCharacters(in: .whitespaces) }
        }
    }

    private var modeBinding: Binding<PayMode> {
        Binding(
            get: { store.data.settings.payMode },
            set: { next in
                store.updateSettings { $0.payMode = next }
            }
        )
    }

    private func loadFields() {
        rateText = store.data.settings.rate > 0 ? Format.hours(store.data.settings.rate) : ""
        dayRateText = store.data.settings.dayRate > 0 ? Format.hours(store.data.settings.dayRate) : ""
        currencyText = store.data.settings.currency
    }

    private func fieldRow(title: String, text: Binding<String>, decimal: Bool = true) -> some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(title)
                .font(.caption)
                .foregroundStyle(Color.appHint)
            TextField("0", text: text)
                .font(.body)
#if os(iOS)
                .keyboardType(decimal ? .decimalPad : .default)
#endif
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 12)
    }
}
