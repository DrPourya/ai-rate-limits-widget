import Foundation
import SwiftUI

enum ProviderID: String, CaseIterable, Identifiable, Codable {
    case codex
    case claude
    case antigravity

    var id: String { rawValue }

    var displayName: String {
        switch self {
        case .codex: return "Codex"
        case .claude: return "Claude"
        case .antigravity: return "Antigravity"
        }
    }

    var shortCode: String {
        switch self {
        case .codex: return "CDX"
        case .claude: return "CLD"
        case .antigravity: return "AGY"
        }
    }

    var symbolName: String {
        switch self {
        case .codex: return "terminal.fill"
        case .claude: return "sparkles"
        case .antigravity: return "atom"
        }
    }

    var accentColor: Color {
        switch self {
        case .codex: return Color(red: 0.10, green: 0.72, blue: 0.56)      // Teal / OpenAI green
        case .claude: return Color(red: 0.85, green: 0.47, blue: 0.34)     // Terracotta / Claude orange
        case .antigravity: return Color(red: 0.35, green: 0.52, blue: 0.98) // Gemini Indigo/Blue
        }
    }
}

struct QuotaWindow: Identifiable, Codable, Equatable {
    let id: String
    let label: String
    let usedPercent: Double      // 0...100
    let resetsAt: Date?
    let detail: String?

    var remainingPercent: Double {
        max(0, min(100, 100.0 - usedPercent))
    }

    var clampedUsedPercent: Double {
        max(0, min(100, usedPercent))
    }

    var isExpired: Bool {
        guard let resetsAt else { return false }
        return resetsAt <= Date()
    }

    var effectiveUsedPercent: Double {
        isExpired ? 0 : clampedUsedPercent
    }

    var effectiveRemainingPercent: Double {
        isExpired ? 100 : remainingPercent
    }

    func resetCountdown(now: Date = Date()) -> String? {
        guard let resetsAt else { return nil }
        let seconds = Int(resetsAt.timeIntervalSince(now))
        if seconds <= 0 { return "ریست شد" }

        let days = seconds / 86400
        let hours = (seconds % 86400) / 3600
        let minutes = (seconds % 3600) / 60

        if days > 0 {
            return "\(days)d \(hours)h"
        } else if hours > 0 {
            return "\(hours)h \(minutes)m"
        } else {
            return "\(max(1, minutes))m"
        }
    }
}

enum ProviderStatus: Equatable, Codable {
    case loading
    case ok
    case stale(String)
    case error(String)

    var isError: Bool {
        if case .error = self { return true }
        return false
    }
}

struct ProviderSnapshot: Identifiable, Codable, Equatable {
    let provider: ProviderID
    var planName: String?
    var windows: [QuotaWindow]
    var status: ProviderStatus
    var lastUpdated: Date?
    var sourceLabel: String

    var id: ProviderID { provider }

    /// Primary headline window (prefers 5h window, otherwise lowest remaining)
    var primaryWindow: QuotaWindow? {
        if let fiveHour = windows.first(where: { $0.id.contains("5h") || $0.id.contains("primary") }) {
            return fiveHour
        }
        return windows.min(by: { $0.effectiveRemainingPercent < $1.effectiveRemainingPercent })
    }

    /// Lowest remaining percentage across all windows (for alerting/menu bar summary)
    var lowestRemainingPercent: Double? {
        windows.map(\.effectiveRemainingPercent).min()
    }

    static func placeholder(for provider: ProviderID) -> ProviderSnapshot {
        ProviderSnapshot(
            provider: provider,
            planName: nil,
            windows: [],
            status: .loading,
            lastUpdated: nil,
            sourceLabel: "در حال دریافت..."
        )
    }
}

enum DisplayMetricMode: String, CaseIterable {
    case remaining
    case used

    var title: String {
        switch self {
        case .remaining: return "باقیمانده"
        case .used: return "مصرف‌شده"
        }
    }
}

enum WidgetWindowLevelMode: String, CaseIterable {
    case desktop
    case floating

    var title: String {
        switch self {
        case .desktop: return "روی دسکتاپ"
        case .floating: return "همیشه بالا"
        }
    }
}
