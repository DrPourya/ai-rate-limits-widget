import Combine
import Foundation
import SwiftUI
import WidgetKit

@MainActor
final class QuotaManager: ObservableObject {
    @Published var snapshots: [ProviderID: ProviderSnapshot] = [
        .codex: .placeholder(for: .codex),
        .claude: .placeholder(for: .claude),
        .antigravity: .placeholder(for: .antigravity)
    ]

    @Published var isRefreshing: Bool = false
    @Published var now: Date = Date()

    @AppStorage("displayMetricMode") var metricModeRaw: String = DisplayMetricMode.remaining.rawValue
    @AppStorage("refreshIntervalMinutes") var refreshIntervalMinutes: Int = 3
    @AppStorage("showMenuBarPercentages") var showMenuBarPercentages: Bool = true
    @AppStorage("showDesktopWidget") var showDesktopWidget: Bool = false
    @AppStorage("widgetLevelMode") var widgetLevelModeRaw: String = WidgetWindowLevelMode.desktop.rawValue
    @AppStorage("widgetCompactMode") var widgetCompactMode: Bool = false

    var metricMode: DisplayMetricMode {
        get { DisplayMetricMode(rawValue: metricModeRaw) ?? .remaining }
        set {
            metricModeRaw = newValue.rawValue
            syncToWidget()
            objectWillChange.send()
        }
    }

    var widgetLevelMode: WidgetWindowLevelMode {
        get { WidgetWindowLevelMode(rawValue: widgetLevelModeRaw) ?? .desktop }
        set {
            widgetLevelModeRaw = newValue.rawValue
            objectWillChange.send()
        }
    }

    private let codexProvider = CodexProvider()
    private let claudeProvider = ClaudeProvider()
    private let antigravityProvider = AntigravityProvider()

    private var refreshTimer: Timer?
    private var tickTimer: Timer?

    var orderedSnapshots: [ProviderSnapshot] {
        ProviderID.allCases.compactMap { snapshots[$0] }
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

        async let codexResult = codexProvider.fetch()
        async let claudeResult = claudeProvider.fetch(force: force)
        async let agyResult = antigravityProvider.fetch()

        let (codex, claude, agy) = await (codexResult, claudeResult, agyResult)

        snapshots[.codex] = codex
        snapshots[.claude] = claude
        snapshots[.antigravity] = agy
        now = Date()
        syncToWidget()
        isRefreshing = false
    }

    func syncToWidget() {
        SharedQuotaStore.save(snapshots: orderedSnapshots, metricMode: metricMode)
        WidgetCenter.shared.reloadAllTimelines()
    }

    func menuBarTitle() -> String {
        guard showMenuBarPercentages else { return "" }

        let parts: [String] = ProviderID.allCases.map { provider in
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
