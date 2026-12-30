import SwiftUI

struct MenuBarView: View {
    @ObservedObject var manager: QuotaManager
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
            .onChange(of: manager.metricModeRaw) { _, _ in
                manager.syncToWidget()
            }

            if manager.orderedSnapshots.count <= 3 {
                VStack(spacing: 9) {
                    ForEach(manager.orderedSnapshots) { snapshot in
                        ProviderCardView(
                            snapshot: snapshot,
                            metricMode: manager.metricMode,
                            now: manager.now
                        )
                    }
                }
            } else {
                ScrollView(.vertical, showsIndicators: true) {
                    VStack(spacing: 9) {
                        ForEach(manager.orderedSnapshots) { snapshot in
                            ProviderCardView(
                                snapshot: snapshot,
                                metricMode: manager.metricMode,
                                now: manager.now
                            )
                        }
                    }
                    .padding(.vertical, 1)
                }
                .frame(height: 440)
            }

            Divider()
                .opacity(0.35)

            footerControls
        }
        .padding(14)
        .frame(width: 344)
    }

    private var headerBar: some View {
        HStack(spacing: 9) {
            ZStack {
                Circle()
                    .fill(
                        LinearGradient(
                            colors: [
                                Color(red: 0.10, green: 0.72, blue: 0.56).opacity(0.32),
                                Color(red: 0.35, green: 0.52, blue: 0.98).opacity(0.32)
                            ],
                            startPoint: .topLeading,
                            endPoint: .bottomTrailing
                        )
                    )
                    .frame(width: 30, height: 30)
                Image(systemName: "gauge.with.dots.needle.67percent")
                    .font(.system(size: 14, weight: .semibold))
                    .foregroundStyle(.primary)
            }

            VStack(alignment: .leading, spacing: 1) {
                Text("AI Rate Limits")
                    .font(.system(size: 13.5, weight: .bold))
                Text("\(manager.orderedEnabledProviders.count) ایجنت فعال")
                    .font(.system(size: 10.5))
                    .foregroundStyle(.secondary)
            }

            Spacer()

            Button {
                Task { await manager.refreshAll(force: true) }
            } label: {
                Group {
                    if manager.isRefreshing {
                        ProgressView()
                            .controlSize(.small)
                    } else {
                        Image(systemName: "arrow.clockwise")
                            .font(.system(size: 12.5, weight: .semibold))
                    }
                }
                .frame(width: 28, height: 28)
                .background(Color.primary.opacity(0.08), in: Circle())
            }
            .buttonStyle(.plain)
            .disabled(manager.isRefreshing)
            .help("بروزرسانی الان")
        }
    }

    private var footerControls: some View {
        HStack(spacing: 10) {
            Menu {
                Section("ایجنت‌های فعال") {
                    ForEach(ProviderID.allCases) { provider in
                        Toggle(isOn: Binding(
                            get: { manager.isEnabled(provider) },
                            set: { manager.setEnabled(provider, enabled: $0) }
                        )) {
                            Label(provider.displayName, systemImage: provider.symbolName)
                        }
                    }
                }
            } label: {
                Label("ایجنت‌ها", systemImage: "square.grid.2x2")
                    .font(.system(size: 11, weight: .medium))
            }
            .menuStyle(.borderlessButton)
            .fixedSize()

            Spacer()

            Menu {
                Picker("نمایش منوبار", selection: $manager.menuBarStyleRaw) {
                    ForEach(MenuBarDisplayStyle.allCases, id: \.rawValue) { style in
                        Text(style.title).tag(style.rawValue)
                    }
                }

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
                    .font(.system(size: 11, weight: .medium))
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
