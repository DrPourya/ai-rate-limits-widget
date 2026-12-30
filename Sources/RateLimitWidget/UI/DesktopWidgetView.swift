import SwiftUI

struct DesktopWidgetView: View {
    @ObservedObject var manager: QuotaManager
    let onChangeLevel: () -> Void
    let onHide: () -> Void

    @State private var isHovering = false

    var body: some View {
        ZStack {
            VisualEffectView(material: .hudWindow, blendingMode: .behindWindow, state: .active)
                .clipShape(RoundedRectangle(cornerRadius: 20, style: .continuous))

            VStack(spacing: manager.widgetCompactMode ? 8 : 10) {
                topBar

                if manager.widgetCompactMode {
                    compactBody
                } else {
                    detailedBody
                }
            }
            .padding(14)
        }
        .overlay(
            RoundedRectangle(cornerRadius: 20, style: .continuous)
                .strokeBorder(Color.white.opacity(0.18), lineWidth: 1)
        )
        .frame(width: manager.widgetCompactMode ? 276 : 316)
        .fixedSize(horizontal: false, vertical: true)
        .onHover { hovering in
            withAnimation(.easeInOut(duration: 0.15)) {
                isHovering = hovering
            }
        }
        .contextMenu {
            Button("بروزرسانی الان") {
                Task { await manager.refreshAll(force: true) }
            }
            Button(manager.widgetCompactMode ? "نمایش کامل" : "نمایش فشرده") {
                manager.widgetCompactMode.toggle()
            }
            Button(manager.metricMode == .remaining ? "نمایش درصد مصرف‌شده" : "نمایش درصد باقیمانده") {
                manager.metricMode = manager.metricMode == .remaining ? .used : .remaining
            }
            Divider()
            Button(manager.widgetLevelMode == .desktop ? "سنجاق روی پنجره‌ها (Always on Top)" : "سنجاق روی دسکتاپ") {
                manager.widgetLevelMode = manager.widgetLevelMode == .desktop ? .floating : .desktop
                onChangeLevel()
            }
            Divider()
            Button("مخفی کردن ویجت") {
                onHide()
            }
        }
    }

    private var topBar: some View {
        HStack(spacing: 6) {
            Image(systemName: "gauge.with.dots.needle.67percent")
                .font(.system(size: 12, weight: .semibold))
                .foregroundStyle(.secondary)

            Text("AI Quotas")
                .font(.system(size: 12, weight: .bold))
                .foregroundStyle(.primary)

            Text("· \(manager.metricMode.title)")
                .font(.system(size: 10.5, weight: .medium))
                .foregroundStyle(.secondary)

            Spacer()

            HStack(spacing: 6) {
                Button {
                    manager.widgetCompactMode.toggle()
                } label: {
                    Image(systemName: manager.widgetCompactMode ? "rectangle.expand.vertical" : "rectangle.compress.vertical")
                        .font(.system(size: 11))
                }
                .buttonStyle(.borderless)
                .help(manager.widgetCompactMode ? "نمای کامل" : "نمای فشرده")

                Button {
                    manager.widgetLevelMode = manager.widgetLevelMode == .desktop ? .floating : .desktop
                    onChangeLevel()
                } label: {
                    Image(systemName: manager.widgetLevelMode == .floating ? "pin.fill" : "pin")
                        .font(.system(size: 11))
                        .foregroundStyle(manager.widgetLevelMode == .floating ? Color.accentColor : Color.secondary)
                }
                .buttonStyle(.borderless)
                .help(manager.widgetLevelMode == .floating ? "همیشه بالا فعال است" : "روی دسکتاپ")

                Button {
                    Task { await manager.refreshAll(force: true) }
                } label: {
                    if manager.isRefreshing {
                        ProgressView()
                            .controlSize(.mini)
                    } else {
                        Image(systemName: "arrow.clockwise")
                            .font(.system(size: 11))
                    }
                }
                .buttonStyle(.borderless)
                .disabled(manager.isRefreshing)
                .help("بروزرسانی")
            }
            .opacity(isHovering || manager.isRefreshing ? 1 : 0.45)
        }
    }

    private var detailedBody: some View {
        VStack(spacing: 8) {
            ForEach(manager.orderedSnapshots) { snapshot in
                ProviderCardView(
                    snapshot: snapshot,
                    metricMode: manager.metricMode,
                    now: manager.now,
                    compact: true
                )
            }
        }
    }

    private var compactBody: some View {
        VStack(spacing: 8) {
            ForEach(manager.orderedSnapshots) { snapshot in
                HStack(spacing: 8) {
                    Image(systemName: snapshot.provider.symbolName)
                        .font(.system(size: 11, weight: .semibold))
                        .foregroundStyle(snapshot.provider.accentColor)
                        .frame(width: 22, height: 22)
                        .background(snapshot.provider.accentColor.opacity(0.16), in: RoundedRectangle(cornerRadius: 6, style: .continuous))

                    VStack(alignment: .leading, spacing: 3) {
                        HStack {
                            Text(snapshot.provider.displayName)
                                .font(.system(size: 11.5, weight: .semibold))
                            Spacer()
                            if let primary = snapshot.primaryWindow {
                                if let reset = primary.resetCountdown(now: manager.now) {
                                    Text(reset)
                                        .font(.system(size: 9.5))
                                        .monospacedDigit()
                                        .foregroundStyle(.tertiary)
                                }
                                let pct = manager.displayPercent(for: primary)
                                Text("\(Int(pct.rounded()))%")
                                    .font(.system(size: 11.5, weight: .bold, design: .rounded))
                                    .monospacedDigit()
                            } else {
                                Text("--")
                                    .font(.system(size: 11))
                                    .foregroundStyle(.tertiary)
                            }
                        }

                        if let primary = snapshot.primaryWindow {
                            let pct = manager.displayPercent(for: primary)
                            let color = QuotaColors.barColor(
                                remainingPercent: primary.effectiveRemainingPercent,
                                accent: snapshot.provider.accentColor
                            )
                            GeometryReader { geo in
                                ZStack(alignment: .leading) {
                                    Capsule().fill(Color.primary.opacity(0.10))
                                    Capsule()
                                        .fill(color.gradient)
                                        .frame(width: max(4, geo.size.width * CGFloat(max(0, min(1, pct / 100.0)))))
                                }
                            }
                            .frame(height: 5)
                        } else if case .error(let msg) = snapshot.status {
                            Text(msg)
                                .font(.system(size: 9.5))
                                .foregroundStyle(.orange)
                                .lineLimit(1)
                        }
                    }
                }
                .padding(.horizontal, 8)
                .padding(.vertical, 6)
                .background(Color.primary.opacity(0.05), in: RoundedRectangle(cornerRadius: 10, style: .continuous))
            }
        }
    }
}
