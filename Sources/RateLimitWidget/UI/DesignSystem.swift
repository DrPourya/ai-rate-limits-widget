import AppKit
import SwiftUI

struct VisualEffectView: NSViewRepresentable {
    var material: NSVisualEffectView.Material = .hudWindow
    var blendingMode: NSVisualEffectView.BlendingMode = .behindWindow
    var state: NSVisualEffectView.State = .active

    func makeNSView(context: Context) -> NSVisualEffectView {
        let view = NSVisualEffectView()
        view.material = material
        view.blendingMode = blendingMode
        view.state = state
        return view
    }

    func updateNSView(_ nsView: NSVisualEffectView, context: Context) {
        nsView.material = material
        nsView.blendingMode = blendingMode
        nsView.state = state
    }
}

struct LiquidGlassBackground: View {
    var cornerRadius: CGFloat = 18
    var tint: Color = .clear

    var body: some View {
        let shape = RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
        if #available(macOS 26.0, *) {
            shape
                .fill(tint.opacity(0.06))
                .glassEffect(.regular, in: shape)
                .overlay(
                    shape.strokeBorder(
                        LinearGradient(
                            colors: [
                                Color.white.opacity(0.40),
                                Color.white.opacity(0.10),
                                Color.white.opacity(0.22)
                            ],
                            startPoint: .topLeading,
                            endPoint: .bottomTrailing
                        ),
                        lineWidth: 0.75
                    )
                )
        } else {
            ZStack {
                VisualEffectView(material: .popover, blendingMode: .behindWindow, state: .active)
                    .clipShape(shape)
                shape
                    .fill(
                        LinearGradient(
                            colors: [
                                Color.white.opacity(0.12),
                                tint.opacity(0.06),
                                Color.white.opacity(0.03)
                            ],
                            startPoint: .topLeading,
                            endPoint: .bottomTrailing
                        )
                    )
            }
            .overlay(
                shape.strokeBorder(
                    LinearGradient(
                        colors: [
                            Color.white.opacity(0.32),
                            Color.white.opacity(0.08),
                            Color.white.opacity(0.18)
                        ],
                        startPoint: .topLeading,
                        endPoint: .bottomTrailing
                    ),
                    lineWidth: 0.85
                )
            )
        }
    }
}

struct LiquidGlassCardModifier: ViewModifier {
    var cornerRadius: CGFloat = 15
    var accent: Color = .white

    func body(content: Content) -> some View {
        let shape = RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
        if #available(macOS 26.0, *) {
            content
                .background(
                    shape.fill(
                        LinearGradient(
                            colors: [accent.opacity(0.09), Color.white.opacity(0.03)],
                            startPoint: .topLeading,
                            endPoint: .bottomTrailing
                        )
                    )
                )
                .glassEffect(.regular.interactive(), in: shape)
                .overlay(
                    shape.strokeBorder(
                        LinearGradient(
                            colors: [
                                Color.white.opacity(0.36),
                                Color.white.opacity(0.07),
                                accent.opacity(0.22)
                            ],
                            startPoint: .topLeading,
                            endPoint: .bottomTrailing
                        ),
                        lineWidth: 0.75
                    )
                )
        } else {
            content
                .background(
                    shape.fill(.ultraThinMaterial)
                        .overlay(
                            shape.fill(
                                LinearGradient(
                                    colors: [accent.opacity(0.10), Color.white.opacity(0.04)],
                                    startPoint: .topLeading,
                                    endPoint: .bottomTrailing
                                )
                            )
                        )
                )
                .overlay(
                    shape.strokeBorder(
                        LinearGradient(
                            colors: [
                                Color.white.opacity(0.28),
                                Color.white.opacity(0.06),
                                accent.opacity(0.18)
                            ],
                            startPoint: .topLeading,
                            endPoint: .bottomTrailing
                        ),
                        lineWidth: 0.8
                    )
                )
        }
    }
}

extension View {
    func liquidGlassCard(cornerRadius: CGFloat = 15, accent: Color = .white) -> some View {
        modifier(LiquidGlassCardModifier(cornerRadius: cornerRadius, accent: accent))
    }
}

enum QuotaColors {
    static func barColor(remainingPercent: Double, accent: Color) -> Color {
        if remainingPercent < 15 {
            return Color(red: 0.96, green: 0.30, blue: 0.32)
        } else if remainingPercent < 35 {
            return Color(red: 0.98, green: 0.66, blue: 0.20)
        } else {
            return accent
        }
    }
}

struct QuotaBarRow: View {
    let window: QuotaWindow
    let accent: Color
    let metricMode: DisplayMetricMode
    let now: Date
    var compact: Bool = false

    private var displayedPercent: Double {
        metricMode == .remaining ? window.effectiveRemainingPercent : window.effectiveUsedPercent
    }

    private var barColor: Color {
        QuotaColors.barColor(remainingPercent: window.effectiveRemainingPercent, accent: accent)
    }

    var body: some View {
        VStack(alignment: .leading, spacing: compact ? 3 : 4) {
            HStack(spacing: 6) {
                Text(window.label)
                    .font(.system(size: compact ? 11 : 11.5, weight: .medium))
                    .foregroundStyle(.secondary)
                    .lineLimit(1)

                Spacer(minLength: 4)

                if let countdown = window.resetCountdown(now: now) {
                    HStack(spacing: 2) {
                        Image(systemName: "clock")
                            .font(.system(size: 8.5))
                        Text(countdown)
                            .font(.system(size: 9.5, weight: .medium))
                            .monospacedDigit()
                    }
                    .foregroundStyle(.secondary)
                    .padding(.horizontal, 6)
                    .padding(.vertical, 1.5)
                    .background(Color.white.opacity(0.09), in: Capsule())
                }

                Text("\(Int(displayedPercent.rounded()))%")
                    .font(.system(size: compact ? 11.5 : 12.5, weight: .bold, design: .rounded))
                    .monospacedDigit()
                    .foregroundStyle(window.effectiveRemainingPercent < 20 ? barColor : .primary)
                    .frame(minWidth: 34, alignment: .trailing)
            }

            GeometryReader { geo in
                ZStack(alignment: .leading) {
                    Capsule()
                        .fill(Color.primary.opacity(0.11))
                    Capsule()
                        .fill(
                            LinearGradient(
                                colors: [barColor.opacity(0.92), barColor],
                                startPoint: .leading,
                                endPoint: .trailing
                            )
                        )
                        .frame(width: max(displayedPercent > 0 ? 5 : 0, geo.size.width * CGFloat(max(0, min(1, displayedPercent / 100.0)))))
                        .shadow(color: barColor.opacity(0.38), radius: 4, x: 0, y: 0)
                        .animation(.easeOut(duration: 0.35), value: displayedPercent)
                }
            }
            .frame(height: compact ? 5.5 : 6.5)
        }
    }
}

struct ProviderCardView: View {
    let snapshot: ProviderSnapshot
    let metricMode: DisplayMetricMode
    let now: Date
    var compact: Bool = false

    var body: some View {
        VStack(alignment: .leading, spacing: compact ? 7 : 9) {
            HStack(spacing: 8) {
                Image(systemName: snapshot.provider.symbolName)
                    .font(.system(size: 11.5, weight: .semibold))
                    .foregroundStyle(snapshot.provider.accentColor)
                    .frame(width: 24, height: 24)
                    .background(
                        snapshot.provider.accentColor.opacity(0.18),
                        in: RoundedRectangle(cornerRadius: 7, style: .continuous)
                    )
                    .overlay(
                        RoundedRectangle(cornerRadius: 7, style: .continuous)
                            .strokeBorder(snapshot.provider.accentColor.opacity(0.32), lineWidth: 0.6)
                    )

                Text(snapshot.provider.displayName)
                    .font(.system(size: 13.5, weight: .semibold))

                if let plan = snapshot.planName, !plan.isEmpty, plan.lowercased() != snapshot.provider.displayName.lowercased() {
                    Text(plan)
                        .font(.system(size: 9.5, weight: .medium))
                        .foregroundStyle(.secondary)
                        .padding(.horizontal, 6)
                        .padding(.vertical, 2)
                        .background(Color.white.opacity(0.09), in: Capsule())
                }

                Spacer()

                statusBadge
            }

            if snapshot.windows.isEmpty {
                switch snapshot.status {
                case .loading:
                    HStack(spacing: 6) {
                        ProgressView()
                            .controlSize(.small)
                        Text("در حال دریافت سهمیه...")
                            .font(.system(size: 11))
                            .foregroundStyle(.secondary)
                    }
                    .padding(.vertical, 4)
                case .error(let msg):
                    Text(msg)
                        .font(.system(size: 11))
                        .foregroundStyle(.orange)
                        .lineLimit(2)
                        .padding(.vertical, 2)
                default:
                    Text("داده‌ای موجود نیست")
                        .font(.system(size: 11))
                        .foregroundStyle(.secondary)
                }
            } else {
                VStack(spacing: compact ? 6 : 8) {
                    let visibleWindows = compact ? Array(snapshot.windows.prefix(2)) : snapshot.windows
                    ForEach(visibleWindows) { window in
                        QuotaBarRow(
                            window: window,
                            accent: snapshot.provider.accentColor,
                            metricMode: metricMode,
                            now: now,
                            compact: compact
                        )
                    }
                }
            }
        }
        .padding(compact ? 11 : 13)
        .liquidGlassCard(cornerRadius: 15, accent: snapshot.provider.accentColor)
    }

    @ViewBuilder
    private var statusBadge: some View {
        switch snapshot.status {
        case .ok:
            Text(snapshot.sourceLabel)
                .font(.system(size: 9.5, weight: .medium))
                .foregroundStyle(.tertiary)
        case .loading:
            ProgressView()
                .controlSize(.mini)
        case .stale(let reason):
            Text(reason)
                .font(.system(size: 9.5, weight: .medium))
                .foregroundStyle(.orange)
                .lineLimit(1)
        case .error:
            Image(systemName: "exclamationmark.triangle.fill")
                .font(.system(size: 11))
                .foregroundStyle(.orange)
        }
    }
}
