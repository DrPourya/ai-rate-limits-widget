import SwiftUI

struct MenuBarView: View {
    @ObservedObject var manager: QuotaManager
    let onToggleDesktopWidget: () -> Void
    let onChangeWidgetLevel: () -> Void
    let onQuit: () -> Void

    var body: some View {
        VStack(spacing: 12) {
            headerBar

            Picker("", selection: $manager.metricModeRaw) {
                ForEach(DisplayMetricMode.allCases, id: \.rawValue) { mode in
                    Text(mode.title).tag(mode.rawValue)
                }
            }
            .pickerStyle(.segmented)
            .labelsHidden()

            ScrollView(.vertical, showsIndicators: false) {
                VStack(spacing: 9) {
                    ForEach(manager.orderedSnapshots) { snapshot in
                        ProviderCardView(
                            snapshot: snapshot,
                            metricMode: manager.metricMode,
                            now: manager.now
                        )
                    }
                }
            }
            .frame(maxHeight: 430)

            Divider()
                .opacity(0.5)

            footerControls
        }
        .padding(14)
        .frame(width: 348)
    }

    private var headerBar: some View {
        HStack(spacing: 8) {
            Image(systemName: "gauge.with.dots.needle.67percent")
                .font(.system(size: 15, weight: .semibold))
                .foregroundStyle(.tint)

            VStack(alignment: .leading, spacing: 1) {
                Text("AI Rate Limits")
                    .font(.system(size: 13.5, weight: .bold))
                Text("Codex · Claude · Antigravity")
                    .font(.system(size: 10.5))
                    .foregroundStyle(.secondary)
            }

            Spacer()

            Button {
                manager.showDesktopWidget.toggle()
                onToggleDesktopWidget()
            } label: {
                Image(systemName: manager.showDesktopWidget ? "macwindow.on.rectangle" : "macwindow")
                    .font(.system(size: 13))
                    .foregroundStyle(manager.showDesktopWidget ? Color.accentColor : Color.secondary)
            }
            .buttonStyle(.borderless)
            .help(manager.showDesktopWidget ? "مخفی کردن ویجت دسکتاپ" : "نمایش ویجت دسکتاپ")

            Button {
                Task { await manager.refreshAll(force: true) }
            } label: {
                if manager.isRefreshing {
                    ProgressView()
                        .controlSize(.small)
                } else {
                    Image(systemName: "arrow.clockwise")
                        .font(.system(size: 13, weight: .medium))
                }
            }
            .buttonStyle(.borderless)
            .disabled(manager.isRefreshing)
            .help("بروزرسانی الان")
        }
    }

    private var footerControls: some View {
        VStack(spacing: 8) {
            HStack(spacing: 10) {
                Toggle("درصد در منوبار", isOn: $manager.showMenuBarPercentages)
                    .toggleStyle(.checkbox)
                    .font(.system(size: 11))

                Spacer()

                Menu {
                    Picker("حالت ویجت دسکتاپ", selection: $manager.widgetLevelModeRaw) {
                        ForEach(WidgetWindowLevelMode.allCases, id: \.rawValue) { mode in
                            Text(mode.title).tag(mode.rawValue)
                        }
                    }
                    .onChange(of: manager.widgetLevelModeRaw) { _, _ in
                        onChangeWidgetLevel()
                    }

                    Divider()

                    Toggle("ویجت فشرده", isOn: $manager.widgetCompactMode)

                    Divider()

                    Picker("بازهٔ بروزرسانی", selection: $manager.refreshIntervalMinutes) {
                        Text("هر ۲ دقیقه").tag(2)
                        Text("هر ۳ دقیقه").tag(3)
                        Text("هر ۵ دقیقه").tag(5)
                        Text("هر ۱۰ دقیقه").tag(10)
                    }
                    .onChange(of: manager.refreshIntervalMinutes) { _, _ in
                        manager.rescheduleRefreshTimer()
                    }
                } label: {
                    Label("تنظیمات", systemImage: "slider.horizontal.3")
                        .font(.system(size: 11))
                }
                .menuStyle(.borderlessButton)
                .fixedSize()

                Button("خروج") {
                    onQuit()
                }
                .buttonStyle(.borderless)
                .font(.system(size: 11))
                .foregroundStyle(.secondary)
            }
        }
    }
}
