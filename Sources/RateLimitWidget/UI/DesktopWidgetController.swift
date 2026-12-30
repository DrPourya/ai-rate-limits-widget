import AppKit
import SwiftUI

@MainActor
final class DesktopWidgetController: NSObject, NSWindowDelegate {
    private var panel: NSPanel?
    private let manager: QuotaManager

    private let originXKey = "desktopWidgetOriginX"
    private let originYKey = "desktopWidgetOriginY"

    init(manager: QuotaManager) {
        self.manager = manager
        super.init()
    }

    func updateVisibility() {
        if manager.showDesktopWidget {
            show()
        } else {
            hide()
        }
    }

    func show() {
        if panel == nil {
            createPanel()
        }
        applyWindowLevel()
        panel?.orderFront(nil)
    }

    func hide() {
        panel?.orderOut(nil)
    }

    func applyWindowLevel() {
        guard let panel else { return }
        switch manager.widgetLevelMode {
        case .desktop:
            panel.level = NSWindow.Level(rawValue: Int(CGWindowLevelForKey(.desktopIconWindow)) + 1)
            panel.collectionBehavior = [.canJoinAllSpaces, .stationary, .ignoresCycle]
        case .floating:
            panel.level = .floating
            panel.collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary, .ignoresCycle]
        }
    }

    private func createPanel() {
        let contentView = DesktopWidgetView(
            manager: manager,
            onChangeLevel: { [weak self] in
                self?.applyWindowLevel()
            },
            onHide: { [weak self] in
                self?.manager.showDesktopWidget = false
                self?.hide()
            }
        )

        let hostingController = NSHostingController(rootView: contentView)
        hostingController.view.wantsLayer = true
        hostingController.view.layer?.backgroundColor = NSColor.clear.cgColor

        let panel = NSPanel(
            contentRect: NSRect(x: 0, y: 0, width: 316, height: 340),
            styleMask: [.borderless, .nonactivatingPanel],
            backing: .buffered,
            defer: false
        )
        panel.isOpaque = false
        panel.backgroundColor = .clear
        panel.hasShadow = true
        panel.isMovableByWindowBackground = true
        panel.hidesOnDeactivate = false
        panel.contentViewController = hostingController
        panel.delegate = self

        let defaults = UserDefaults.standard
        if defaults.object(forKey: originXKey) != nil,
           defaults.object(forKey: originYKey) != nil {
            let x = defaults.double(forKey: originXKey)
            let y = defaults.double(forKey: originYKey)
            panel.setFrameOrigin(NSPoint(x: x, y: y))
        } else if let screen = NSScreen.main {
            let visible = screen.visibleFrame
            let x = visible.maxX - 340
            let y = visible.maxY - 380
            panel.setFrameOrigin(NSPoint(x: x, y: y))
        }

        self.panel = panel
        applyWindowLevel()
    }

    func windowDidMove(_ notification: Notification) {
        guard let origin = panel?.frame.origin else { return }
        UserDefaults.standard.set(origin.x, forKey: originXKey)
        UserDefaults.standard.set(origin.y, forKey: originYKey)
    }
}
