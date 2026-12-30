import AppKit
import Combine
import SwiftUI

@MainActor
final class AppDelegate: NSObject, NSApplicationDelegate, NSPopoverDelegate {
    private let manager = QuotaManager()
    private var statusItem: NSStatusItem!
    private var popover: NSPopover!
    private var cancellables = Set<AnyCancellable>()
    private var globalClickMonitor: Any?

    func applicationDidFinishLaunching(_ notification: Notification) {
        NSApp.setActivationPolicy(.accessory)

        setupStatusItem()
        setupPopover()
        bindUpdates()

        manager.start()
    }

    private func setupStatusItem() {
        statusItem = NSStatusBar.system.statusItem(withLength: NSStatusItem.variableLength)
        guard let button = statusItem.button else { return }
        button.image = NSImage(systemSymbolName: "gauge.with.dots.needle.67percent", accessibilityDescription: "AI Rate Limits")
        button.imagePosition = .imageOnly
        button.font = NSFont.monospacedDigitSystemFont(ofSize: 11.5, weight: .medium)
        button.action = #selector(togglePopover(_:))
        button.target = self
        updateMenuBarButton()
    }

    private func setupPopover() {
        popover = NSPopover()
        popover.behavior = .transient
        popover.animates = true
        popover.delegate = self

        let hosting = NSHostingController(
            rootView: MenuBarView(
                manager: manager,
                onQuit: {
                    NSApp.terminate(nil)
                }
            )
        )
        hosting.sizingOptions = .preferredContentSize
        popover.contentViewController = hosting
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
        button.imagePosition = title.isEmpty ? .imageOnly : .imageLeading
    }

    @objc private func togglePopover(_ sender: AnyObject?) {
        guard let button = statusItem.button else { return }
        if popover.isShown {
            closePopover(sender)
        } else {
            popover.show(relativeTo: button.bounds, of: button, preferredEdge: .minY)
            popover.contentViewController?.view.window?.makeKey()
            startMonitoringOutsideClicks()
        }
    }

    private func closePopover(_ sender: Any? = nil) {
        popover.performClose(sender)
        stopMonitoringOutsideClicks()
    }

    func popoverDidClose(_ notification: Notification) {
        stopMonitoringOutsideClicks()
    }

    private func startMonitoringOutsideClicks() {
        stopMonitoringOutsideClicks()
        globalClickMonitor = NSEvent.addGlobalMonitorForEvents(matching: [.leftMouseDown, .rightMouseDown]) { [weak self] _ in
            Task { @MainActor in
                guard let self, self.popover.isShown else { return }
                self.closePopover(nil)
            }
        }
    }

    private func stopMonitoringOutsideClicks() {
        if let monitor = globalClickMonitor {
            NSEvent.removeMonitor(monitor)
            globalClickMonitor = nil
        }
    }
}
