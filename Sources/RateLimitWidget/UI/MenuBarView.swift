import SwiftUI

struct MenuBarView: View {
    @ObservedObject var manager: QuotaManager
    let onQuit: () -> Void

    private var lang: AppLanguage { manager.language }

    var body: some View {
        VStack(spacing: 12) {
            headerBar

            Picker("", selection: $manager.metricModeRaw) {
                Text(L10n.remaining(lang)).tag(DisplayMetricMode.remaining.rawValue)
                Text(L10n.used(lang)).tag(DisplayMetricMode.used.rawValue)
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
                            language: lang,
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
                                language: lang,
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
        .environment(\.layoutDirection, lang.layoutDirection)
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
                Text(L10n.activeAgents(manager.orderedEnabledProviders.count, lang))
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
            .help(L10n.refreshNow(lang))
        }
    }

    private var footerControls: some View {
        HStack(spacing: 10) {
            Menu {
                Section(L10n.agents(lang)) {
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
                Label(L10n.agents(lang), systemImage: "square.grid.2x2")
                    .font(.system(size: 11, weight: .medium))
            }
            .menuStyle(.borderlessButton)
            .fixedSize()

            Spacer()

            Menu {
                Picker(L10n.widgetStyle(lang), selection: $manager.widgetThemeRaw) {
                    ForEach(WidgetTheme.allCases) { theme in
                        Text(theme.title(in: lang)).tag(theme.rawValue)
                    }
                }
                .onChange(of: manager.widgetThemeRaw) { _, _ in
                    manager.syncToWidget()
                }

                Divider()

                Picker(L10n.menuBarDisplay(lang), selection: $manager.menuBarStyleRaw) {
                    Text(L10n.iconOnly(lang)).tag(MenuBarDisplayStyle.iconOnly.rawValue)
                    Text(L10n.iconAndPercent(lang)).tag(MenuBarDisplayStyle.percentages.rawValue)
                }

                Divider()

                Picker(L10n.language(lang), selection: $manager.languageRaw) {
                    ForEach(AppLanguage.allCases) { language in
                        Text(language.nativeName).tag(language.rawValue)
                    }
                }
                .onChange(of: manager.languageRaw) { _, _ in
                    manager.syncToWidget()
                }

                Divider()

                Picker(L10n.refreshInterval(lang), selection: $manager.refreshIntervalMinutes) {
                    Text(L10n.everyMinutes(2, lang)).tag(2)
                    Text(L10n.everyMinutes(3, lang)).tag(3)
                    Text(L10n.everyMinutes(5, lang)).tag(5)
                    Text(L10n.everyMinutes(10, lang)).tag(10)
                }
                .onChange(of: manager.refreshIntervalMinutes) { _, _ in
                    manager.rescheduleRefreshTimer()
                }
            } label: {
                Label(L10n.settings(lang), systemImage: "slider.horizontal.3")
                    .font(.system(size: 11, weight: .medium))
            }
            .menuStyle(.borderlessButton)
            .fixedSize()

            Button(L10n.quit(lang)) {
                onQuit()
            }
            .buttonStyle(.borderless)
            .font(.system(size: 11))
            .foregroundStyle(.secondary)
        }
    }
}
