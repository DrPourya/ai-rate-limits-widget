import SwiftUI
import WidgetKit

struct QuotaTimelineEntry: TimelineEntry {
    let date: Date
    let snapshots: [ProviderSnapshot]
    let metricMode: DisplayMetricMode
    let language: AppLanguage
    let theme: WidgetTheme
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
            language: .systemDefault,
            theme: .glass,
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
        let nextUpdate = Calendar.current.date(byAdding: .minute, value: 5, to: Date()) ?? Date().addingTimeInterval(300)
        completion(Timeline(entries: [entry], policy: .after(nextUpdate)))
    }

    private func loadEntry() -> QuotaTimelineEntry {
        guard let payload = SharedQuotaStore.load(), !payload.snapshots.isEmpty else {
            return QuotaTimelineEntry(
                date: Date(),
                snapshots: ProviderID.allCases.filter(\.isDefaultEnabled).map { ProviderSnapshot.placeholder(for: $0) },
                metricMode: .remaining,
                language: .systemDefault,
                theme: .glass,
                lastUpdated: nil,
                isPlaceholder: false
            )
        }

        let byID = Dictionary(uniqueKeysWithValues: payload.snapshots.map { ($0.provider, $0) })
        let ordered = ProviderID.allCases.compactMap { byID[$0] }

        return QuotaTimelineEntry(
            date: Date(),
            snapshots: ordered,
            metricMode: payload.metricMode,
            language: payload.language,
            theme: payload.widgetTheme,
            lastUpdated: payload.updatedAt,
            isPlaceholder: false
        )
    }
}

private enum WidgetBarPalette {
    static func color(remaining: Double, accent: Color) -> Color {
        if remaining < 15 {
            return Color(red: 0.96, green: 0.30, blue: 0.32)
        } else if remaining < 35 {
            return Color(red: 0.98, green: 0.66, blue: 0.20)
        }
        return accent
    }
}

struct CircularGaugeView: View {
    let percent: Double
    let color: Color
    let label: String
    var size: CGFloat = 52
    var lineWidth: CGFloat = 6

    var body: some View {
        let clamped = max(0, min(1, percent / 100.0))
        VStack(spacing: 4) {
            ZStack {
                Circle()
                    .stroke(Color.primary.opacity(0.14), lineWidth: lineWidth)
                Circle()
                    .trim(from: 0, to: CGFloat(clamped))
                    .stroke(color.gradient, style: StrokeStyle(lineWidth: lineWidth, lineCap: .round))
                    .rotationEffect(.degrees(-90))
                Text("\(Int(percent.rounded()))%")
                    .font(.system(size: size * 0.24, weight: .bold, design: .rounded))
                    .monospacedDigit()
            }
            .frame(width: size, height: size)

            Text(label)
                .font(.system(size: 9.5, weight: .semibold))
                .foregroundStyle(.secondary)
                .lineLimit(1)
        }
    }
}

struct RateLimitWidgetEntryView: View {
    @Environment(\.widgetFamily) private var family
    var entry: QuotaTimelineEntry

    private var lang: AppLanguage { entry.language }
    private var isDarkTheme: Bool { entry.theme == .minimalDark || entry.theme == .aurora }
    private var cardFill: Color {
        switch entry.theme {
        case .glass: return Color.primary.opacity(0.05)
        case .rings: return Color.primary.opacity(0.05)
        case .minimalDark: return Color.white.opacity(0.06)
        case .aurora: return Color.white.opacity(0.08)
        }
    }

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
        .foregroundStyle(isDarkTheme ? .white : .primary)
        .environment(\.layoutDirection, lang.layoutDirection)
        .containerBackground(for: .widget) {
            widgetBackground
        }
    }

    @ViewBuilder
    private var widgetBackground: some View {
        switch entry.theme {
        case .glass, .rings:
            Rectangle().fill(.fill.tertiary)
        case .minimalDark:
            LinearGradient(
                colors: [
                    Color(red: 0.08, green: 0.09, blue: 0.11),
                    Color(red: 0.05, green: 0.06, blue: 0.08)
                ],
                startPoint: .topLeading,
                endPoint: .bottomTrailing
            )
        case .aurora:
            LinearGradient(
                colors: [
                    Color(red: 0.08, green: 0.18, blue: 0.22),
                    Color(red: 0.14, green: 0.12, blue: 0.28),
                    Color(red: 0.22, green: 0.12, blue: 0.18)
                ],
                startPoint: .topLeading,
                endPoint: .bottomTrailing
            )
        }
    }

    private var metricLabel: String {
        entry.metricMode == .remaining ? L10n.remaining(lang) : L10n.used(lang)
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

            if entry.theme == .rings {
                LazyVGrid(columns: [GridItem(.flexible()), GridItem(.flexible())], spacing: 8) {
                    ForEach(Array(entry.snapshots.prefix(4))) { snapshot in
                        if let primary = snapshot.primaryWindow {
                            CircularGaugeView(
                                percent: displayedPercent(primary),
                                color: WidgetBarPalette.color(remaining: primary.effectiveRemainingPercent, accent: snapshot.provider.accentColor),
                                label: snapshot.provider.shortCode,
                                size: 42,
                                lineWidth: 5
                            )
                        } else {
                            CircularGaugeView(
                                percent: 0,
                                color: .secondary.opacity(0.4),
                                label: snapshot.provider.shortCode,
                                size: 42,
                                lineWidth: 5
                            )
                        }
                    }
                }
            } else {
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
                                    Text("\(Int(displayedPercent(primary).rounded()))%")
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
            }

            Spacer(minLength: 0)

            HStack {
                Text(metricLabel)
                    .font(.system(size: 8.5, weight: .medium))
                    .foregroundStyle(.secondary.opacity(0.8))
                Spacer()
                if let updated = entry.lastUpdated {
                    Text(updated, style: .time)
                        .font(.system(size: 8.5))
                        .foregroundStyle(.secondary.opacity(0.8))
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
                Text("· \(metricLabel)")
                    .font(.system(size: 10, weight: .medium))
                    .foregroundStyle(.secondary)
                Spacer()
                if let updated = entry.lastUpdated {
                    Text(updated, style: .time)
                        .font(.system(size: 9.5))
                        .foregroundStyle(.secondary.opacity(0.8))
                        .monospacedDigit()
                }
            }

            if entry.theme == .rings {
                HStack(spacing: 12) {
                    ForEach(Array(entry.snapshots.prefix(3))) { snapshot in
                        VStack(spacing: 5) {
                            if let primary = snapshot.primaryWindow {
                                CircularGaugeView(
                                    percent: displayedPercent(primary),
                                    color: WidgetBarPalette.color(remaining: primary.effectiveRemainingPercent, accent: snapshot.provider.accentColor),
                                    label: snapshot.provider.displayName,
                                    size: 62,
                                    lineWidth: 7
                                )
                                if let countdown = primary.resetCountdown(now: entry.date) {
                                    Text("↺ \(countdown)")
                                        .font(.system(size: 8.5))
                                        .foregroundStyle(.secondary)
                                        .monospacedDigit()
                                }
                            } else {
                                CircularGaugeView(
                                    percent: 0,
                                    color: .secondary.opacity(0.35),
                                    label: snapshot.provider.displayName,
                                    size: 62,
                                    lineWidth: 7
                                )
                            }
                        }
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 8)
                        .background(cardFill, in: RoundedRectangle(cornerRadius: 12, style: .continuous))
                    }
                }
            } else {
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
                                ForEach(Array(snapshot.windows.prefix(2))) { window in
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
                                                .foregroundStyle(.secondary.opacity(0.8))
                                                .monospacedDigit()
                                        }
                                    }
                                }
                            }
                            Spacer(minLength: 0)
                        }
                        .padding(8)
                        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
                        .background(cardFill, in: RoundedRectangle(cornerRadius: 10, style: .continuous))
                    }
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
                Text("· \(metricLabel)")
                    .font(.system(size: 11, weight: .medium))
                    .foregroundStyle(.secondary)
                Spacer()
                if let updated = entry.lastUpdated {
                    Text(updated, style: .time)
                        .font(.system(size: 10))
                        .foregroundStyle(.secondary.opacity(0.8))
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
                                .background(snapshot.provider.accentColor.opacity(0.18), in: RoundedRectangle(cornerRadius: 6, style: .continuous))

                            Text(snapshot.provider.displayName)
                                .font(.system(size: 12, weight: .semibold))

                            if let plan = snapshot.planName, !plan.isEmpty, plan.lowercased() != snapshot.provider.displayName.lowercased() {
                                Text(plan)
                                    .font(.system(size: 9, weight: .medium))
                                    .foregroundStyle(.secondary)
                                    .padding(.horizontal, 5)
                                    .padding(.vertical, 1.5)
                                    .background(Color.white.opacity(0.08), in: Capsule())
                            }

                            Spacer()

                            Text(snapshot.sourceLabel)
                                .font(.system(size: 9))
                                .foregroundStyle(.secondary.opacity(0.75))
                        }

                        if snapshot.windows.isEmpty {
                            Text(shortError(snapshot))
                                .font(.system(size: 10))
                                .foregroundStyle(.orange)
                                .lineLimit(2)
                        } else if entry.theme == .rings {
                            HStack(spacing: 12) {
                                ForEach(Array(snapshot.windows.prefix(4))) { window in
                                    CircularGaugeView(
                                        percent: displayedPercent(window),
                                        color: WidgetBarPalette.color(remaining: window.effectiveRemainingPercent, accent: snapshot.provider.accentColor),
                                        label: shortLabel(window),
                                        size: 46,
                                        lineWidth: 5.5
                                    )
                                }
                                Spacer(minLength: 0)
                            }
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
                                                    .foregroundStyle(.secondary.opacity(0.8))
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
                    .background(cardFill, in: RoundedRectangle(cornerRadius: 12, style: .continuous))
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
        case .loading: return L10n.loading(lang)
        case .error(let msg): return msg
        case .stale(let msg): return msg
        case .ok: return L10n.noData(lang)
        }
    }

    private func miniBar(percent: Double, color: Color, height: CGFloat) -> some View {
        GeometryReader { geo in
            let fraction = CGFloat(max(0, min(1, percent / 100.0)))
            ZStack(alignment: .leading) {
                Capsule().fill(Color.primary.opacity(0.14))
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
        .description("Track Codex, Claude, Antigravity, Copilot, Cursor & Gemini CLI quotas on your Desktop and Notification Center.")
        .supportedFamilies([.systemSmall, .systemMedium, .systemLarge])
    }
}

@main
struct RateLimitWidgetBundle: WidgetBundle {
    var body: some Widget {
        AIRateLimitsWidget()
    }
}
