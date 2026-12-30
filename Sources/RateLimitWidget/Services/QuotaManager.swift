import Combine
import Foundation
import SwiftUI
import WidgetKit

@MainActor
final class QuotaManager: ObservableObject {
    @Published var snapshots: [ProviderID: ProviderSnapshot] = [:]
    @Published var enabledProviders: Set<ProviderID>
    @Published var isRefreshing: Bool = false
    @Published var now: Date = Date()

    @AppStorage("displayMetricMode") var metricModeRaw: String = DisplayMetricMode.remaining.rawValue
    @AppStorage("refreshIntervalMinutes") var refreshIntervalMinutes: Int = 3
    @AppStorage("menuBarDisplayStyle") var menuBarStyleRaw: String = MenuBarDisplayStyle.iconOnly.rawValue
    @AppStorage("appLanguage") var languageRaw: String = AppLanguage.systemDefault.rawValue
    @AppStorage("widgetTheme") var widgetThemeRaw: String = WidgetTheme.glass.rawValue

    private static let enabledProvidersKey = "enabledProvidersList"

    var metricMode: DisplayMetricMode {
        get { DisplayMetricMode(rawValue: metricModeRaw) ?? .remaining }
        set {
            metricModeRaw = newValue.rawValue
            syncToWidget()
            objectWillChange.send()
        }
    }

    var menuBarStyle: MenuBarDisplayStyle {
        get { MenuBarDisplayStyle(rawValue: menuBarStyleRaw) ?? .iconOnly }
        set {
            menuBarStyleRaw = newValue.rawValue
            objectWillChange.send()
        }
    }

    var language: AppLanguage {
        get { AppLanguage(rawValue: languageRaw) ?? .systemDefault }
        set {
            languageRaw = newValue.rawValue
            syncToWidget()
            objectWillChange.send()
        }
    }

    var widgetTheme: WidgetTheme {
        get { WidgetTheme(rawValue: widgetThemeRaw) ?? .glass }
        set {
            widgetThemeRaw = newValue.rawValue
            syncToWidget()
            objectWillChange.send()
        }
    }

    private let codexProvider = CodexProvider()
    private let claudeProvider = ClaudeProvider()
    private let antigravityProvider = AntigravityProvider()
    private let copilotProvider = CopilotProvider()
    private let cursorProvider = CursorProvider()
    private let geminiCLIProvider = GeminiCLIProvider()

    private var refreshTimer: Timer?
    private var tickTimer: Timer?

    init() {
        if let saved = UserDefaults.standard.array(forKey: Self.enabledProvidersKey) as? [String] {
            let parsed = Set(saved.compactMap { ProviderID(rawValue: $0) })
            self.enabledProviders = parsed.isEmpty ? Set(ProviderID.allCases.filter(\.isDefaultEnabled)) : parsed
        } else {
            self.enabledProviders = Set(ProviderID.allCases.filter(\.isDefaultEnabled))
        }

        for id in ProviderID.allCases {
            snapshots[id] = .placeholder(for: id)
        }
    }

    var orderedEnabledProviders: [ProviderID] {
        ProviderID.allCases.filter { enabledProviders.contains($0) }
    }

    var orderedSnapshots: [ProviderSnapshot] {
        orderedEnabledProviders.compactMap { snapshots[$0] }
    }

    func isEnabled(_ provider: ProviderID) -> Bool {
        enabledProviders.contains(provider)
    }

    func setEnabled(_ provider: ProviderID, enabled: Bool) {
        if enabled {
            enabledProviders.insert(provider)
        } else {
            // Keep at least 1 provider active so UI never becomes blank
            guard enabledProviders.count > 1 else { return }
            enabledProviders.remove(provider)
        }

        UserDefaults.standard.set(enabledProviders.map(\.rawValue), forKey: Self.enabledProvidersKey)
        syncToWidget()
        objectWillChange.send()

        if enabled {
            Task {
                await refreshSingle(provider)
            }
        }
    }

    func start() {
        Task {
            await refreshAll(force: true)
        }
        rescheduleRefreshTimer()

        tickTimer?.invalidate()
        tickTimer = Timer.scheduledTimer(withTimeInterval: 30, repeats: true) { [weak self] _ in
            Task { @MainActor in
                self?.now = Date()
            }
        }
    }

    func rescheduleRefreshTimer() {
        refreshTimer?.invalidate()
        let interval = TimeInterval(max(1, refreshIntervalMinutes) * 60)
        refreshTimer = Timer.scheduledTimer(withTimeInterval: interval, repeats: true) { [weak self] _ in
            Task { @MainActor in
                await self?.refreshAll(force: false)
            }
        }
    }

    func refreshAll(force: Bool = true) async {
        guard !isRefreshing else { return }
        isRefreshing = true
        now = Date()

        let targets = orderedEnabledProviders
        await withTaskGroup(of: (ProviderID, ProviderSnapshot).self) { group in
            for provider in targets {
                group.addTask { [codexProvider, claudeProvider, antigravityProvider, copilotProvider, cursorProvider, geminiCLIProvider] in
                    let snap: ProviderSnapshot
                    switch provider {
                    case .codex:
                        snap = await codexProvider.fetch()
                    case .claude:
                        snap = await claudeProvider.fetch(force: force)
                    case .antigravity:
                        snap = await antigravityProvider.fetch()
                    case .copilot:
                        snap = await copilotProvider.fetch()
                    case .cursor:
                        snap = await cursorProvider.fetch()
                    case .geminiCLI:
                        snap = await geminiCLIProvider.fetch()
                    }
                    return (provider, snap)
                }
            }

            for await (id, snap) in group {
                snapshots[id] = snap
            }
        }

        now = Date()
        syncToWidget()
        isRefreshing = false
    }

    func refreshSingle(_ provider: ProviderID) async {
        let snap: ProviderSnapshot
        switch provider {
        case .codex:
            snap = await codexProvider.fetch()
        case .claude:
            snap = await claudeProvider.fetch(force: true)
        case .antigravity:
            snap = await antigravityProvider.fetch()
        case .copilot:
            snap = await copilotProvider.fetch()
        case .cursor:
            snap = await cursorProvider.fetch()
        case .geminiCLI:
            snap = await geminiCLIProvider.fetch()
        }
        snapshots[provider] = snap
        now = Date()
        syncToWidget()
    }

    func syncToWidget() {
        SharedQuotaStore.save(
            snapshots: orderedSnapshots,
            metricMode: metricMode,
            language: language,
            widgetTheme: widgetTheme
        )
        WidgetCenter.shared.reloadAllTimelines()
    }

    func menuBarTitle() -> String {
        guard menuBarStyle == .percentages else { return "" }

        let parts: [String] = orderedEnabledProviders.map { provider in
            guard let snap = snapshots[provider], let window = snap.primaryWindow else {
                return "\(provider.shortCode) --"
            }
            let value = metricMode == .remaining
                ? Int(window.effectiveRemainingPercent.rounded())
                : Int(window.effectiveUsedPercent.rounded())
            return "\(provider.shortCode) \(value)%"
        }
        return parts.joined(separator: " · ")
    }

    func displayPercent(for window: QuotaWindow) -> Double {
        metricMode == .remaining ? window.effectiveRemainingPercent : window.effectiveUsedPercent
    }
}
