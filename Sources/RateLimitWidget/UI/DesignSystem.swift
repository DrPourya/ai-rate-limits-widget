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

enum QuotaColors {
    static func barColor(remainingPercent: Double, accent: Color) -> Color {
        if remainingPercent < 15 {
            return Color(red: 0.95, green: 0.30, blue: 0.30)
        } else if remainingPercent < 35 {
            return Color(red: 0.96, green: 0.65, blue: 0.20)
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
                            .font(.system(size: 9))
                        Text(countdown)
                            .font(.system(size: 10, weight: .regular))
                            .monospacedDigit()
                    }
                    .foregroundStyle(.tertiary)
                    .padding(.horizontal, 5)
                    .padding(.vertical, 1.5)
                    .background(Color.primary.opacity(0.06), in: Capsule())
                }

                Text("\(Int(displayedPercent.rounded()))%")
                    .font(.system(size: compact ? 11.5 : 12, weight: .semibold, design: .rounded))
                    .monospacedDigit()
                    .foregroundStyle(window.effectiveRemainingPercent < 20 ? barColor : .primary)
                    .frame(minWidth: 34, alignment: .trailing)
            }

            GeometryReader { geo in
                ZStack(alignment: .leading) {
                    Capsule()
                        .fill(Color.primary.opacity(0.10))
                    Capsule()
                        .fill(barColor.gradient)
                        .frame(width: max(4, geo.size.width * CGFloat(max(0, min(1, displayedPercent / 100.0)))))
                        .animation(.easeOut(duration: 0.35), value: displayedPercent)
                }
            }
            .frame(height: compact ? 5 : 6)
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
            HStack(spacing: 7) {
                Image(systemName: snapshot.provider.symbolName)
                    .font(.system(size: 11, weight: .semibold))
                    .foregroundStyle(snapshot.provider.accentColor)
                    .frame(width: 22, height: 22)
                    .background(snapshot.provider.accentColor.opacity(0.15), in: RoundedRectangle(cornerRadius: 6, style: .continuous))

                Text(snapshot.provider.displayName)
                    .font(.system(size: 13, weight: .semibold))

                if let plan = snapshot.planName, !plan.isEmpty, plan.lowercased() != snapshot.provider.displayName.lowercased() {
                    Text(plan)
                        .font(.system(size: 10, weight: .medium))
                        .foregroundStyle(.secondary)
                        .padding(.horizontal, 6)
                        .padding(.vertical, 2)
                        .background(Color.primary.opacity(0.07), in: Capsule())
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
                        .foregroundStyle(.red.opacity(0.85))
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
        .padding(compact ? 10 : 12)
        .background(Color.primary.opacity(0.05), in: RoundedRectangle(cornerRadius: 12, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 12, style: .continuous)
                .strokeBorder(Color.primary.opacity(0.08), lineWidth: 0.75)
        )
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
