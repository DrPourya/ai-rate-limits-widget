import AppKit
import Combine
import SwiftUI

@MainActor
final class AppDelegate: NSObject, NSApplicationDelegate {
    private let manager = QuotaManager()
    private var statusItem: NSStatusItem!
    private var popover: NSPopover!
    private var widgetController: DesktopWidgetController!
    private var cancellables = Set<AnyCancellable>()

    func applicationDidFinishLaunching(_ notification: Notification) {
        NSApp.setActivationPolicy(.accessory)

        widgetController = DesktopWidgetController(manager: manager)

        setupStatusItem()
        setupPopover()
        bindUpdates()

        manager.start()
        widgetController.updateVisibility()
    }

    private func setupStatusItem() {
        statusItem = NSStatusBar.system.statusItem(withLength: NSStatusItem.variableLength)
        guard let button = statusItem.button else { return }
        button.image = NSImage(systemSymbolName: "gauge.with.dots.needle.67percent", accessibilityDescription: "AI Rate Limits")
        button.imagePosition = .imageLeading
        button.font = NSFont.monospacedDigitSystemFont(ofSize: 11.5, weight: .medium)
        button.action = #selector(togglePopover(_:))
        button.target = self
        updateMenuBarButton()
    }

    private func setupPopover() {
        popover = NSPopover()
        popover.behavior = .transient
        popover.animates = true
        popover.contentViewController = NSHostingController(
            rootView: MenuBarView(
                manager: manager,
                onToggleDesktopWidget: { [weak self] in
                    self?.widgetController.updateVisibility()
                },
                onChangeWidgetLevel: { [weak self] in
                    self?.widgetController.applyWindowLevel()
                },
                onQuit: {
                    NSApp.terminate(nil)
                }
            )
        )
    }

    private func bindUpdates() {
        manager.objectWillChange
            .receive(on: RunLoop.main)
            .sink { [weak self] _ in
                DispatchQueue.main.async {
                    self?.updateMenuBarButton()
                }
            }
            .store(in: &cancellables)
    }

    private func updateMenuBarButton() {
        guard let button = statusItem?.button else { return }
        let title = manager.menuBarTitle()
        button.title = title.isEmpty ? "" : " \(title)"
    }

    @objc private func togglePopover(_ sender: AnyObject?) {
        guard let button = statusItem.button else { return }
        if popover.isShown {
            popover.performClose(sender)
        } else {
            popover.show(relativeTo: button.bounds, of: button, preferredEdge: .minY)
            NSApp.activate(ignoringOtherApps: true)
        }
    }
}
