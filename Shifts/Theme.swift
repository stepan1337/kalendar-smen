import SwiftUI
#if os(iOS)
import UIKit
#else
import AppKit
#endif

extension Color {
#if os(iOS)
    static let appBackground = Color(.systemGroupedBackground)
    static let appCard = Color(.secondarySystemGroupedBackground)
    static let appField = Color(.tertiarySystemGroupedBackground)
#else
    static let appBackground = Color(nsColor: .windowBackgroundColor)
    static let appCard = Color(nsColor: .controlBackgroundColor)
    static let appField = Color(nsColor: .underPageBackgroundColor)
#endif
    static let appHint = Color.secondary
    static let workTint = Color.accentColor
}

extension AppTheme {
    var colorScheme: ColorScheme? {
        switch self {
        case .system: return nil
        case .light: return .light
        case .dark: return .dark
        }
    }
}

extension Color {
    init?(hex: String) {
        var value = hex.trimmingCharacters(in: .whitespacesAndNewlines).uppercased()
        if value.hasPrefix("#") { value.removeFirst() }
        guard value.count == 6, let number = UInt64(value, radix: 16) else { return nil }
        let red = Double((number >> 16) & 0xFF) / 255
        let green = Double((number >> 8) & 0xFF) / 255
        let blue = Double(number & 0xFF) / 255
        self = Color(.sRGB, red: red, green: green, blue: blue, opacity: 1)
    }

    static func hexString(from color: Color) -> String {
#if os(iOS)
        let resolved = UIColor(color)
        var red: CGFloat = 0
        var green: CGFloat = 0
        var blue: CGFloat = 0
        var alpha: CGFloat = 0
        if resolved.getRed(&red, green: &green, blue: &blue, alpha: &alpha) {
            return String(format: "#%02X%02X%02X", Int(round(red * 255)), Int(round(green * 255)), Int(round(blue * 255)))
        }
#else
        if let resolved = NSColor(color).usingColorSpace(.sRGB) {
            return String(format: "#%02X%02X%02X", Int(round(resolved.redComponent * 255)), Int(round(resolved.greenComponent * 255)), Int(round(resolved.blueComponent * 255)))
        }
#endif
        return "#2481CC"
    }
}

extension ShiftType {
    static func defaultColor(for kind: ShiftKind) -> Color {
        switch kind {
        case .work: return .accentColor
        case .off: return .gray
        case .event: return .purple
        }
    }

    var color: Color {
        if let colorHex, let parsed = Color(hex: colorHex) { return parsed }
        return ShiftType.defaultColor(for: kind)
    }
}

func hideKeyboard() {
#if os(iOS)
    UIApplication.shared.sendAction(#selector(UIResponder.resignFirstResponder), to: nil, from: nil, for: nil)
#endif
}

private struct CardBackground: ViewModifier {
    func body(content: Content) -> some View {
        content
            .background(Color.appCard, in: RoundedRectangle(cornerRadius: 16, style: .continuous))
    }
}

extension View {
    func card() -> some View {
        modifier(CardBackground())
    }

    /// Кнопка «Готово» над клавиатурой для текстовых полей.
    func keyboardDoneBar() -> some View {
        modifier(KeyboardDoneBarModifier())
    }
}

private struct KeyboardDoneBarModifier: ViewModifier {
    @State private var visible = false

    func body(content: Content) -> some View {
        content
            .safeAreaInset(edge: .bottom, spacing: 0) {
                if visible {
                    HStack {
                        Spacer()
                        Button("Готово") {
                            hideKeyboard()
                        }
                        .buttonStyle(.borderedProminent)
                        .controlSize(.large)
                    }
                    .padding(.horizontal, 16)
                    .padding(.vertical, 8)
                    .background(.regularMaterial)
                }
            }
            .onReceive(NotificationCenter.default.publisher(for: UIResponder.keyboardWillShowNotification)) { _ in
                visible = true
            }
            .onReceive(NotificationCenter.default.publisher(for: UIResponder.keyboardWillHideNotification)) { _ in
                visible = false
            }
    }
}

struct SectionTitle: View {
    let text: String

    var body: some View {
        Text(text.uppercased())
            .font(.footnote.weight(.semibold))
            .foregroundStyle(Color.appHint)
            .padding(.horizontal, 16)
            .frame(maxWidth: .infinity, alignment: .leading)
    }
}

struct HintText: View {
    let text: String

    var body: some View {
        Text(text)
            .font(.footnote)
            .foregroundStyle(Color.appHint)
            .padding(.horizontal, 16)
            .frame(maxWidth: .infinity, alignment: .leading)
    }
}

struct TotalsCard: View {
    @EnvironmentObject private var store: Store

    var body: some View {
        let stats = store.stats()
        let currency = store.data.settings.currency
        let payTitle = store.payMode == .day ? "По дням" : "По часам"

        VStack(spacing: 0) {
            row(title: "Отработано смен", value: String(stats.shifts))
            Divider().padding(.leading, 16)
            row(title: "Выходных", value: String(stats.offs))
            Divider().padding(.leading, 16)
            row(title: "Отработано часов", value: Format.hours(stats.hours) + " ч")
            Divider().padding(.leading, 16)
            row(title: payTitle, value: Format.money(stats.pay, currency))
            Divider().padding(.leading, 16)
            row(title: "Чаевые", value: Format.money(stats.tips, currency))
            Divider().padding(.leading, 16)
            row(title: "Всего заработано", value: Format.money(stats.total, currency), accent: true)
        }
        .card()
    }

    private func row(title: String, value: String, accent: Bool = false) -> some View {
        HStack {
            Text(title)
                .foregroundStyle(accent ? Color.accentColor : Color.primary)
            Spacer()
            Text(value)
                .foregroundStyle(accent ? Color.accentColor : Color.secondary)
        }
        .font(.body)
        .padding(.horizontal, 16)
        .padding(.vertical, 12)
    }
}
