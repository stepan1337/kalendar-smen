import SwiftUI

enum AppTab: String, CaseIterable {
    case schedule
    case types
    case stats
    case payment
    case settings

    var title: String {
        switch self {
        case .schedule: return "Календарь"
        case .types: return "Типы"
        case .stats: return "Статистика"
        case .payment: return "Параметры смены"
        case .settings: return "Настройки"
        }
    }
}

struct RootView: View {
    @State private var tab: AppTab = .schedule

    @AppStorage("reminderEnabled") private var reminderEnabled = false
    @AppStorage("reminderHour") private var reminderHour = 20
    @AppStorage("reminderMinute") private var reminderMinute = 55
    @AppStorage("reminderMessage") private var reminderMessage = ReminderManager.defaultMessage

    var body: some View {
        VStack(spacing: 0) {
            ScrollViewReader { proxy in
                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(spacing: 4) {
                        ForEach(AppTab.allCases, id: \.self) { item in
                            Button {
                                withAnimation(.easeOut(duration: 0.15)) { tab = item }
                            } label: {
                                Text(item.title)
                                    .font(.subheadline.weight(.medium))
                                    .foregroundStyle(tab == item ? Color.primary : Color.secondary)
                                    .padding(.horizontal, 14)
                                    .padding(.vertical, 6)
                                    .background(
                                        Capsule().fill(tab == item ? Color.appCard : Color.clear)
                                    )
                                    .fixedSize()
                            }
                            .buttonStyle(.plain)
                            .id(item)
                        }
                    }
                    .padding(.horizontal, 16)
                    .padding(.vertical, 10)
                }
                .onChange(of: tab) { _, newTab in
                    withAnimation(.easeOut(duration: 0.2)) {
                        proxy.scrollTo(newTab, anchor: .center)
                    }
                }
            }

            ZStack {
                ScheduleView()
                    .opacity(tab == .schedule ? 1 : 0)
                    .allowsHitTesting(tab == .schedule)
                    .accessibilityHidden(tab != .schedule)

                TypesView()
                    .opacity(tab == .types ? 1 : 0)
                    .allowsHitTesting(tab == .types)
                    .accessibilityHidden(tab != .types)

                StatisticsView()
                    .opacity(tab == .stats ? 1 : 0)
                    .allowsHitTesting(tab == .stats)
                    .accessibilityHidden(tab != .stats)

                ShiftSettingsView()
                    .opacity(tab == .payment ? 1 : 0)
                    .allowsHitTesting(tab == .payment)
                    .accessibilityHidden(tab != .payment)

                AppSettingsView()
                    .opacity(tab == .settings ? 1 : 0)
                    .allowsHitTesting(tab == .settings)
                    .accessibilityHidden(tab != .settings)
            }
        }
        .background(Color.appBackground)
        .onAppear {
            ReminderManager.sync(
                enabled: reminderEnabled,
                hour: reminderHour,
                minute: reminderMinute,
                message: reminderMessage
            )
#if DEBUG
            if let raw = ProcessInfo.processInfo.environment["START_TAB"],
               let value = AppTab(rawValue: raw) {
                tab = value
            }
#endif
        }
        .onChange(of: tab) { _, _ in hideKeyboard() }
    }
}

@main
struct ShiftsApp: App {
    @StateObject private var store = Store()
    @StateObject private var exportSettings = ExportSettings()

    var body: some Scene {
        WindowGroup {
            RootView()
                .environmentObject(store)
                .environmentObject(exportSettings)
                .tint(.accentColor)
                .preferredColorScheme(store.data.settings.theme.colorScheme)
        }
    }
}
