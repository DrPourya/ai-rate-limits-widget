import SwiftUI
import WidgetKit

struct QuotaTimelineEntry: TimelineEntry {
    let date: Date
    let snapshots: [ProviderSnapshot]
    let metricMode: DisplayMetricMode
    let lastUpdated: Date?
    let isPlaceholder: Bool

    static let sample: QuotaTimelineEntry = {
        let now = Date()
        return QuotaTimelineEntry(
            date: now,
            snapshots: [
                ProviderSnapshot(
                    provider: .codex,
                    planName: "Plus",
                    windows: [
                        QuotaWindow(id: "codex-primary-5h", label: "5h Window", usedPercent: 32, resetsAt: now.addingTimeInterval(3600 * 3 + 60 * 15), detail: nil),
                        QuotaWindow(id: "codex-secondary-weekly", label: "Weekly", usedPercent: 24, resetsAt: now.addingTimeInterval(86400 * 5), detail: nil)
                    ],
                    status: .ok,
                    lastUpdated: now,
                    sourceLabel: "Codex API"
                ),
                ProviderSnapshot(
                    provider: .claude,
                    planName: "Claude Code",
                    windows: [
                        QuotaWindow(id: "claude-5h", label: "5h Window", usedPercent: 45, resetsAt: now.addingTimeInterval(3600 * 2 + 60 * 40), detail: nil),
                        QuotaWindow(id: "claude-7d", label: "Weekly (All)", usedPercent: 18, resetsAt: now.addingTimeInterval(86400 * 6), detail: nil)
                    ],
                    status: .ok,
                    lastUpdated: now,
                    sourceLabel: "OAuth API"
                ),
                ProviderSnapshot(
                    provider: .antigravity,
                    planName: "Antigravity",
                    windows: [
                        QuotaWindow(id: "agy-gemini-5h", label: "Gemini · 5h", usedPercent: 30, resetsAt: now.addingTimeInterval(3600 * 2 + 60 * 50), detail: "Gemini Models"),
                        QuotaWindow(id: "agy-gemini-weekly", label: "Gemini · Weekly", usedPercent: 39, resetsAt: now.addingTimeInterval(86400 * 6), detail: "Gemini Models"),
                        QuotaWindow(id: "agy-3p-5h", label: "Claude/GPT · 5h", usedPercent: 0, resetsAt: nil, detail: "Claude and GPT models"),
                        QuotaWindow(id: "agy-3p-weekly", label: "Claude/GPT · Weekly", usedPercent: 51, resetsAt: now.addingTimeInterval(86400 * 6), detail: "Claude and GPT models")
                    ],
                    status: .ok,
                    lastUpdated: now,
                    sourceLabel: "agy CLI"
                )
            ],
            metricMode: .remaining,
            lastUpdated: now,
            isPlaceholder: true
        )
    }()
}

struct QuotaTimelineProvider: TimelineProvider {
    func placeholder(in context: Context) -> QuotaTimelineEntry {
        .sample
    }

    func getSnapshot(in context: Context, completion: @escaping (QuotaTimelineEntry) -> Void) {
        if context.isPreview, SharedQuotaStore.load() == nil {
            completion(.sample)
            return
        }
        completion(loadEntry())
    }

    func getTimeline(in context: Context, completion: @escaping (Timeline<QuotaTimelineEntry>) -> Void) {
        let entry = loadEntry()
        // Refresh timeline every 5 minutes so reset countdowns stay accurate
        let nextUpdate = Calendar.current.date(byAdding: .minute, value: 5, to: Date()) ?? Date().addingTimeInterval(300)
        completion(Timeline(entries: [entry], policy: .after(nextUpdate)))
    }

    private func loadEntry() -> QuotaTimelineEntry {
        guard let payload = SharedQuotaStore.load(), !payload.snapshots.isEmpty else {
            return QuotaTimelineEntry(
                date: Date(),
                snapshots: ProviderID.allCases.map { ProviderSnapshot.placeholder(for: $0) },
                metricMode: .remaining,
                lastUpdated: nil,
                isPlaceholder: false
            )
        }

        // Preserve consistent ordering across all supported providers
        let byID = Dictionary(uniqueKeysWithValues: payload.snapshots.map { ($0.provider, $0) })
        let ordered = ProviderID.allCases.compactMap { byID[$0] }

        return QuotaTimelineEntry(
            date: Date(),
            snapshots: ordered,
            metricMode: payload.metricMode,
            lastUpdated: payload.updatedAt,
            isPlaceholder: false
        )
    }
}

private enum WidgetBarPalette {
    static func color(remaining: Double, accent: Color) -> Color {
        if remaining < 15 {
            return Color(red: 0.95, green: 0.30, blue: 0.30)
        } else if remaining < 35 {
            return Color(red: 0.96, green: 0.65, blue: 0.20)
        }
        return accent
    }
}

struct RateLimitWidgetEntryView: View {
    @Environment(\.widgetFamily) private var family
    var entry: QuotaTimelineEntry

    var body: some View {
        Group {
            switch family {
            case .systemSmall:
                smallView
            case .systemMedium:
                mediumView
            case .systemLarge:
                largeView
            default:
                mediumView
            }
        }
        .containerBackground(.fill.tertiary, for: .widget)
    }

    // MARK: - Small Widget
    private var smallView: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack(spacing: 5) {
                Image(systemName: "gauge.with.dots.needle.67percent")
                    .font(.system(size: 11, weight: .semibold))
                    .foregroundStyle(.secondary)
                Text("AI Limits")
                    .font(.system(size: 11.5, weight: .bold))
                Spacer()
            }

            VStack(spacing: entry.snapshots.count > 3 ? 5 : 7) {
                ForEach(Array(entry.snapshots.prefix(4))) { snapshot in
                    VStack(alignment: .leading, spacing: 2.5) {
                        HStack(spacing: 4) {
                            Image(systemName: snapshot.provider.symbolName)
                                .font(.system(size: 9.5, weight: .semibold))
                                .foregroundStyle(snapshot.provider.accentColor)
                            Text(snapshot.provider.displayName)
                                .font(.system(size: 10.5, weight: .semibold))
                                .lineLimit(1)
                            Spacer(minLength: 2)
                            if let primary = snapshot.primaryWindow {
                                let pct = displayedPercent(primary)
                                Text("\(Int(pct.rounded()))%")
                                    .font(.system(size: 10.5, weight: .bold, design: .rounded))
                                    .monospacedDigit()
                            } else {
                                Text("--")
                                    .font(.system(size: 10))
                                    .foregroundStyle(.tertiary)
                            }
                        }

                        if let primary = snapshot.primaryWindow {
                            miniBar(
                                percent: displayedPercent(primary),
                                color: WidgetBarPalette.color(remaining: primary.effectiveRemainingPercent, accent: snapshot.provider.accentColor),
                                height: 5
                            )
                        } else {
                            miniBar(percent: 0, color: .secondary.opacity(0.3), height: 5)
                        }
                    }
                }
            }

            Spacer(minLength: 0)

            HStack {
                Text(entry.metricMode == .remaining ? "باقیمانده" : "مصرف‌شده")
                    .font(.system(size: 8.5, weight: .medium))
                    .foregroundStyle(.tertiary)
                Spacer()
                if let updated = entry.lastUpdated {
                    Text(updated, style: .time)
                        .font(.system(size: 8.5))
                        .foregroundStyle(.tertiary)
                        .monospacedDigit()
                }
            }
        }
        .padding(2)
    }

    // MARK: - Medium Widget
    private var mediumView: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack(spacing: 6) {
                Image(systemName: "gauge.with.dots.needle.67percent")
                    .font(.system(size: 11.5, weight: .semibold))
                    .foregroundStyle(.secondary)
                Text("AI Rate Limits")
                    .font(.system(size: 12, weight: .bold))
                Text("· \(entry.metricMode.title)")
                    .font(.system(size: 10, weight: .medium))
                    .foregroundStyle(.secondary)
                Spacer()
                if let updated = entry.lastUpdated {
                    Text(updated, style: .time)
                        .font(.system(size: 9.5))
                        .foregroundStyle(.tertiary)
                        .monospacedDigit()
                }
            }

            HStack(spacing: 8) {
                ForEach(Array(entry.snapshots.prefix(3))) { snapshot in
                    VStack(alignment: .leading, spacing: 6) {
                        HStack(spacing: 4) {
                            Image(systemName: snapshot.provider.symbolName)
                                .font(.system(size: 9.5, weight: .semibold))
                                .foregroundStyle(snapshot.provider.accentColor)
                            Text(snapshot.provider.shortCode)
                                .font(.system(size: 10.5, weight: .bold))
                            Spacer()
                        }

                        if snapshot.windows.isEmpty {
                            Spacer(minLength: 0)
                            Text(shortError(snapshot))
                                .font(.system(size: 9))
                                .foregroundStyle(.secondary)
                                .lineLimit(2)
                            Spacer(minLength: 0)
                        } else {
                            let rows = Array(snapshot.windows.prefix(2))
                            ForEach(rows) { window in
                                VStack(alignment: .leading, spacing: 2) {
                                    HStack(spacing: 2) {
                                        Text(shortLabel(window))
                                            .font(.system(size: 9, weight: .medium))
                                            .foregroundStyle(.secondary)
                                            .lineLimit(1)
                                        Spacer(minLength: 2)
                                        Text("\(Int(displayedPercent(window).rounded()))%")
                                            .font(.system(size: 10, weight: .bold, design: .rounded))
                                            .monospacedDigit()
                                    }
                                    miniBar(
                                        percent: displayedPercent(window),
                                        color: WidgetBarPalette.color(remaining: window.effectiveRemainingPercent, accent: snapshot.provider.accentColor),
                                        height: 5
                                    )
                                    if let countdown = window.resetCountdown(now: entry.date) {
                                        Text("↺ \(countdown)")
                                            .font(.system(size: 8))
                                            .foregroundStyle(.tertiary)
                                            .monospacedDigit()
                                    }
                                }
                            }
                        }
                        Spacer(minLength: 0)
                    }
                    .padding(8)
                    .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
                    .background(Color.primary.opacity(0.05), in: RoundedRectangle(cornerRadius: 10, style: .continuous))
                }
            }
        }
        .padding(2)
    }

    // MARK: - Large Widget
    private var largeView: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack(spacing: 6) {
                Image(systemName: "gauge.with.dots.needle.67percent")
                    .font(.system(size: 13, weight: .semibold))
                    .foregroundStyle(.secondary)
                Text("AI Rate Limits")
                    .font(.system(size: 13.5, weight: .bold))
                Text("· \(entry.metricMode.title)")
                    .font(.system(size: 11, weight: .medium))
                    .foregroundStyle(.secondary)
                Spacer()
                if let updated = entry.lastUpdated {
                    Text(updated, style: .time)
                        .font(.system(size: 10))
                        .foregroundStyle(.tertiary)
                        .monospacedDigit()
                }
            }

            VStack(spacing: entry.snapshots.count > 3 ? 6 : 8) {
                ForEach(Array(entry.snapshots.prefix(6))) { snapshot in
                    VStack(alignment: .leading, spacing: 6) {
                        HStack(spacing: 6) {
                            Image(systemName: snapshot.provider.symbolName)
                                .font(.system(size: 10.5, weight: .semibold))
                                .foregroundStyle(snapshot.provider.accentColor)
                                .frame(width: 20, height: 20)
                                .background(snapshot.provider.accentColor.opacity(0.16), in: RoundedRectangle(cornerRadius: 6, style: .continuous))

                            Text(snapshot.provider.displayName)
                                .font(.system(size: 12, weight: .semibold))

                            if let plan = snapshot.planName, !plan.isEmpty, plan.lowercased() != snapshot.provider.displayName.lowercased() {
                                Text(plan)
                                    .font(.system(size: 9, weight: .medium))
                                    .foregroundStyle(.secondary)
                                    .padding(.horizontal, 5)
                                    .padding(.vertical, 1.5)
                                    .background(Color.primary.opacity(0.06), in: Capsule())
                            }

                            Spacer()

                            Text(snapshot.sourceLabel)
                                .font(.system(size: 9))
                                .foregroundStyle(.tertiary)
                        }

                        if snapshot.windows.isEmpty {
                            Text(shortError(snapshot))
                                .font(.system(size: 10))
                                .foregroundStyle(.orange)
                                .lineLimit(2)
                        } else {
                            VStack(spacing: 5) {
                                ForEach(Array(snapshot.windows.prefix(4))) { window in
                                    VStack(alignment: .leading, spacing: 2) {
                                        HStack(spacing: 4) {
                                            Text(window.label)
                                                .font(.system(size: 10, weight: .medium))
                                                .foregroundStyle(.secondary)
                                            Spacer()
                                            if let countdown = window.resetCountdown(now: entry.date) {
                                                Text("↺ \(countdown)")
                                                    .font(.system(size: 9))
                                                    .foregroundStyle(.tertiary)
                                                    .monospacedDigit()
                                            }
                                            Text("\(Int(displayedPercent(window).rounded()))%")
                                                .font(.system(size: 10.5, weight: .bold, design: .rounded))
                                                .monospacedDigit()
                                                .frame(minWidth: 32, alignment: .trailing)
                                        }
                                        miniBar(
                                            percent: displayedPercent(window),
                                            color: WidgetBarPalette.color(remaining: window.effectiveRemainingPercent, accent: snapshot.provider.accentColor),
                                            height: 5
                                        )
                                    }
                                }
                            }
                        }
                    }
                    .padding(10)
                    .background(Color.primary.opacity(0.05), in: RoundedRectangle(cornerRadius: 12, style: .continuous))
                }
            }

            Spacer(minLength: 0)
        }
        .padding(2)
    }

    // MARK: - Helpers
    private func displayedPercent(_ window: QuotaWindow) -> Double {
        entry.metricMode == .remaining ? window.effectiveRemainingPercent : window.effectiveUsedPercent
    }

    private func shortLabel(_ window: QuotaWindow) -> String {
        if window.label.localizedCaseInsensitiveContains("5h") { return "5h" }
        if window.label.localizedCaseInsensitiveContains("weekly") { return "Week" }
        return window.label
    }

    private func shortError(_ snapshot: ProviderSnapshot) -> String {
        switch snapshot.status {
        case .loading: return "باز کردن اپ..."
        case .error(let msg): return msg
        case .stale(let msg): return msg
        case .ok: return "بدون داده"
        }
    }

    private func miniBar(percent: Double, color: Color, height: CGFloat) -> some View {
        GeometryReader { geo in
            let fraction = CGFloat(max(0, min(1, percent / 100.0)))
            ZStack(alignment: .leading) {
                Capsule().fill(Color.primary.opacity(0.11))
                Capsule()
                    .fill(color.gradient)
                    .frame(width: max(percent > 0 ? 4 : 0, geo.size.width * fraction))
            }
        }
        .frame(height: height)
    }
}

struct AIRateLimitsWidget: Widget {
    let kind: String = "AIRateLimitsWidget"

    var body: some WidgetConfiguration {
        StaticConfiguration(kind: kind, provider: QuotaTimelineProvider()) { entry in
            RateLimitWidgetEntryView(entry: entry)
        }
        .configurationDisplayName("AI Rate Limits")
        .description("میزان ریت‌لیمیت و سهمیهٔ Codex، Claude و Antigravity را یکجا روی دسکتاپ یا مرکز اعلان ببینید.")
        .supportedFamilies([.systemSmall, .systemMedium, .systemLarge])
    }
}

@main
struct RateLimitWidgetBundle: WidgetBundle {
    var body: some Widget {
        AIRateLimitsWidget()
    }
}
