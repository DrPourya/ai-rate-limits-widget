import AppKit
import Foundation

if CommandLine.arguments.contains("--check") {
    let semaphore = DispatchSemaphore(value: 0)
    Task {
        let codex = await CodexProvider().fetch()
        let claude = await ClaudeProvider().fetch(force: true)
        let agy = await AntigravityProvider().fetch()

        for snap in [codex, claude, agy] {
            print("=== \(snap.provider.displayName) [\(snap.sourceLabel)] status=\(snap.status) ===")
            for w in snap.windows {
                let rem = Int(w.effectiveRemainingPercent.rounded())
                let reset = w.resetCountdown() ?? "-"
                print("  - \(w.label): \(rem)% remaining (resets in \(reset))")
            }
        }
        semaphore.signal()
    }
    semaphore.wait()
    exit(0)
}

MainActor.assumeIsolated {
    let app = NSApplication.shared
    let delegate = AppDelegate()
    app.delegate = delegate
    app.run()
}
