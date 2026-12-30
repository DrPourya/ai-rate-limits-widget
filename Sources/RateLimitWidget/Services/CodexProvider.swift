import Foundation

struct CodexProvider {
    private struct SessionEvent: Decodable {
        let type: String?
        let payload: Payload?

        struct Payload: Decodable {
            let type: String?
            let rate_limits: RateLimits?
        }

        struct RateLimits: Decodable {
            let primary: WindowData?
            let secondary: WindowData?
            let plan_type: String?
        }

        struct WindowData: Decodable {
            let used_percent: Double?
            let window_minutes: Int?
            let resets_at: Double?
            let resets_in_seconds: Double?
        }
    }

    private struct AuthFile: Decodable {
        let tokens: Tokens?
        let access_token: String?

        struct Tokens: Decodable {
            let access_token: String?
            let account_id: String?
        }
    }

    private struct WhamUsageResponse: Decodable {
        let plan_type: String?
        let rate_limit: WhamRateLimit?

        struct WhamRateLimit: Decodable {
            let primary_window: WhamWindow?
            let secondary_window: WhamWindow?
        }

        struct WhamWindow: Decodable {
            let used_percent: Double?
            let limit_window_seconds: Int?
            let reset_at: Double?
            let reset_after_seconds: Double?
        }
    }

    func fetch() async -> ProviderSnapshot {
        // 1) Try live Codex OAuth API first if auth.json exists
        if let liveSnapshot = await fetchFromOAuthAPI() {
            return liveSnapshot
        }

        // 2) Fallback to local ~/.codex/sessions rollout JSONL (fast, offline-safe)
        if let localSnapshot = fetchFromLocalSessions() {
            return localSnapshot
        }

        return ProviderSnapshot(
            provider: .codex,
            planName: nil,
            windows: [],
            status: .error("نشست فعال Codex پیدا نشد"),
            lastUpdated: Date(),
            sourceLabel: "Codex"
        )
    }

    private func fetchFromOAuthAPI() async -> ProviderSnapshot? {
        let home = FileManager.default.homeDirectoryForCurrentUser.path
        let authURL = URL(fileURLWithPath: "\(home)/.codex/auth.json")
        guard let data = try? Data(contentsOf: authURL),
              let auth = try? JSONDecoder().decode(AuthFile.self, from: data) else {
            return nil
        }

        let token = auth.tokens?.access_token ?? auth.access_token
        guard let token, !token.isEmpty else { return nil }

        guard let url = URL(string: "https://chatgpt.com/backend-api/wham/usage") else { return nil }
        var request = URLRequest(url: url, timeoutInterval: 10)
        request.setValue("Bearer \(token)", forHTTPHeaderField: "Authorization")
        request.setValue("application/json", forHTTPHeaderField: "Accept")
        request.setValue("codex-cli", forHTTPHeaderField: "User-Agent")
        if let accountID = auth.tokens?.account_id, !accountID.isEmpty {
            request.setValue(accountID, forHTTPHeaderField: "ChatGPT-Account-Id")
        }

        do {
            let (respData, response) = try await URLSession.shared.data(for: request)
            guard let http = response as? HTTPURLResponse, (200...299).contains(http.statusCode) else {
                return nil
            }
            let decoded = try JSONDecoder().decode(WhamUsageResponse.self, from: respData)
            var windows: [QuotaWindow] = []

            if let primary = decoded.rate_limit?.primary_window, let used = primary.used_percent {
                let resetDate: Date?
                if let epoch = primary.reset_at {
                    resetDate = Date(timeIntervalSince1970: epoch)
                } else if let after = primary.reset_after_seconds {
                    resetDate = Date().addingTimeInterval(after)
                } else {
                    resetDate = nil
                }
                let label = Self.formatWindowLabel(seconds: primary.limit_window_seconds ?? 18000, fallback: "5h Window")
                windows.append(QuotaWindow(
                    id: "codex-primary-5h",
                    label: label,
                    usedPercent: used,
                    resetsAt: resetDate,
                    detail: nil
                ))
            }

            if let secondary = decoded.rate_limit?.secondary_window, let used = secondary.used_percent {
                let resetDate: Date?
                if let epoch = secondary.reset_at {
                    resetDate = Date(timeIntervalSince1970: epoch)
                } else if let after = secondary.reset_after_seconds {
                    resetDate = Date().addingTimeInterval(after)
                } else {
                    resetDate = nil
                }
                let label = Self.formatWindowLabel(seconds: secondary.limit_window_seconds ?? 604800, fallback: "Weekly")
                windows.append(QuotaWindow(
                    id: "codex-secondary-weekly",
                    label: label,
                    usedPercent: used,
                    resetsAt: resetDate,
                    detail: nil
                ))
            }

            guard !windows.isEmpty else { return nil }
            return ProviderSnapshot(
                provider: .codex,
                planName: decoded.plan_type?.capitalized,
                windows: windows,
                status: .ok,
                lastUpdated: Date(),
                sourceLabel: "Codex API"
            )
        } catch {
            return nil
        }
    }

    private func fetchFromLocalSessions() -> ProviderSnapshot? {
        let home = FileManager.default.homeDirectoryForCurrentUser.path
        let sessionsRoot = URL(fileURLWithPath: "\(home)/.codex/sessions")
        let fm = FileManager.default

        guard fm.fileExists(atPath: sessionsRoot.path) else { return nil }

        guard let enumerator = fm.enumerator(
            at: sessionsRoot,
            includingPropertiesForKeys: [.contentModificationDateKey, .isRegularFileKey],
            options: [.skipsHiddenFiles]
        ) else { return nil }

        var candidates: [(url: URL, modified: Date)] = []
        for case let fileURL as URL in enumerator {
            guard fileURL.pathExtension == "jsonl",
                  fileURL.lastPathComponent.hasPrefix("rollout-") else { continue }
            let values = try? fileURL.resourceValues(forKeys: [.contentModificationDateKey, .isRegularFileKey])
            if values?.isRegularFile == true {
                candidates.append((fileURL, values?.contentModificationDate ?? .distantPast))
            }
        }

        candidates.sort { $0.modified > $1.modified }

        let decoder = JSONDecoder()
        for candidate in candidates.prefix(15) {
            if let snapshot = parseLatestRateLimit(in: candidate.url, modified: candidate.modified, decoder: decoder) {
                return snapshot
            }
        }

        return nil
    }

    private func parseLatestRateLimit(in fileURL: URL, modified: Date, decoder: JSONDecoder) -> ProviderSnapshot? {
        guard let handle = try? FileHandle(forReadingFrom: fileURL) else { return nil }
        defer { try? handle.close() }

        let fileSize = (try? handle.seekToEnd()) ?? 0
        let tailSize: UInt64 = 256 * 1024
        let offset = fileSize > tailSize ? fileSize - tailSize : 0
        try? handle.seek(toOffset: offset)

        guard let chunk = try? handle.readToEnd(),
              let text = String(data: chunk, encoding: .utf8) else {
            return nil
        }

        let lines = text.split(separator: "\n", omittingEmptySubsequences: true)
        for line in lines.reversed() {
            guard line.contains("\"rate_limits\"") else { continue }
            guard let lineData = line.data(using: .utf8),
                  let event = try? decoder.decode(SessionEvent.self, from: lineData),
                  let rl = event.payload?.rate_limits else {
                continue
            }

            var windows: [QuotaWindow] = []
            if let primary = rl.primary, let used = primary.used_percent {
                let resetDate = primary.resets_at.map { Date(timeIntervalSince1970: $0) }
                    ?? primary.resets_in_seconds.map { modified.addingTimeInterval($0) }
                let label = Self.formatWindowLabel(seconds: (primary.window_minutes ?? 300) * 60, fallback: "5h Window")
                windows.append(QuotaWindow(
                    id: "codex-primary-5h",
                    label: label,
                    usedPercent: used,
                    resetsAt: resetDate,
                    detail: nil
                ))
            }

            if let secondary = rl.secondary, let used = secondary.used_percent {
                let resetDate = secondary.resets_at.map { Date(timeIntervalSince1970: $0) }
                    ?? secondary.resets_in_seconds.map { modified.addingTimeInterval($0) }
                let label = Self.formatWindowLabel(seconds: (secondary.window_minutes ?? 10080) * 60, fallback: "Weekly")
                windows.append(QuotaWindow(
                    id: "codex-secondary-weekly",
                    label: label,
                    usedPercent: used,
                    resetsAt: resetDate,
                    detail: nil
                ))
            }

            if !windows.isEmpty {
                return ProviderSnapshot(
                    provider: .codex,
                    planName: rl.plan_type?.capitalized,
                    windows: windows,
                    status: .ok,
                    lastUpdated: Date(),
                    sourceLabel: "Local Session"
                )
            }
        }
        return nil
    }

    private static func formatWindowLabel(seconds: Int, fallback: String) -> String {
        let hours = seconds / 3600
        if hours == 5 { return "5h Window" }
        if hours == 168 { return "Weekly" }
        if hours >= 24 && hours % 24 == 0 { return "\(hours / 24)d Window" }
        if hours > 0 { return "\(hours)h Window" }
        return fallback
    }
}
