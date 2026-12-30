import Foundation
import Security

actor ClaudeProvider {
    private struct CredentialsFile: Decodable {
        let claudeAiOauth: OAuthToken?

        struct OAuthToken: Decodable {
            let accessToken: String
            let expiresAt: Double?
        }
    }

    private struct UsageResponse: Decodable {
        let five_hour: UsageBucket?
        let seven_day: UsageBucket?
        let seven_day_sonnet: UsageBucket?
        let seven_day_opus: UsageBucket?
        let extra_usage: ExtraUsage?

        struct UsageBucket: Decodable {
            let utilization: Double?
            let resets_at: String?
        }

        struct ExtraUsage: Decodable {
            let is_enabled: Bool?
            let utilization: Double?
        }
    }

    private struct CachedState: Codable {
        let snapshot: ProviderSnapshot
        let fetchedAt: Date
    }

    private var backoffUntil: Date?
    private var lastFetchAt: Date?
    private var memoryCache: ProviderSnapshot?

    private static var cacheFileURL: URL {
        let base = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask).first!
        let dir = base.appendingPathComponent("RateLimitWidget", isDirectory: true)
        try? FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        return dir.appendingPathComponent("claude_cache.json")
    }

    func fetch(force: Bool = false) async -> ProviderSnapshot {
        let cached = loadCache()

        // Respect 429 backoff
        if let backoffUntil, Date() < backoffUntil, !force {
            if var snap = cached {
                snap.status = .stale("کش‌شده (محدودیت نرخ API)")
                return snap
            }
        }

        // Avoid hitting Anthropic OAuth usage endpoint too frequently (< 90s on auto-refresh)
        if !force, let lastFetchAt, Date().timeIntervalSince(lastFetchAt) < 90, let cached {
            return cached
        }

        guard let token = resolveOAuthToken() else {
            return ProviderSnapshot(
                provider: .claude,
                planName: nil,
                windows: cached?.windows ?? [],
                status: .error("توکن Claude Code پیدا نشد (ورود با claude)"),
                lastUpdated: Date(),
                sourceLabel: "Claude OAuth"
            )
        }

        guard let url = URL(string: "https://api.anthropic.com/api/oauth/usage") else {
            return ProviderSnapshot.placeholder(for: .claude)
        }

        var request = URLRequest(url: url, timeoutInterval: 15)
        request.setValue("Bearer \(token)", forHTTPHeaderField: "Authorization")
        request.setValue("oauth-2025-04-20", forHTTPHeaderField: "anthropic-beta")
        request.setValue("claude-code/2.1.0", forHTTPHeaderField: "User-Agent")
        request.setValue("application/json", forHTTPHeaderField: "Accept")

        let session = makeURLSession()
        do {
            let (data, response) = try await session.data(for: request)
            guard let http = response as? HTTPURLResponse else {
                throw NSError(domain: "ClaudeProvider", code: 0, userInfo: [NSLocalizedDescriptionKey: "پاسخ نامعتبر از سرور"])
            }

            if http.statusCode == 429 {
                let retryAfter = http.value(forHTTPHeaderField: "Retry-After").flatMap(Double.init) ?? 300
                backoffUntil = Date().addingTimeInterval(max(120, retryAfter))
                if var snap = cached {
                    snap.status = .stale("کش‌شده (429)")
                    return snap
                }
                return ProviderSnapshot(
                    provider: .claude,
                    planName: nil,
                    windows: [],
                    status: .error("محدودیت نرخ API کلاد (429)"),
                    lastUpdated: Date(),
                    sourceLabel: "Claude OAuth"
                )
            }

            if http.statusCode == 401 {
                return ProviderSnapshot(
                    provider: .claude,
                    planName: nil,
                    windows: cached?.windows ?? [],
                    status: .error("توکن Claude منقضی شده؛ یک‌بار claude را اجرا کنید"),
                    lastUpdated: Date(),
                    sourceLabel: "Claude OAuth"
                )
            }

            if http.statusCode == 403 {
                return ProviderSnapshot(
                    provider: .claude,
                    planName: nil,
                    windows: cached?.windows ?? [],
                    status: .error("دسترسی API کلاد رد شد (403) — وضعیت پروکسی را بررسی کنید"),
                    lastUpdated: Date(),
                    sourceLabel: "Claude OAuth"
                )
            }

            guard (200...299).contains(http.statusCode) else {
                throw NSError(
                    domain: "ClaudeProvider",
                    code: http.statusCode,
                    userInfo: [NSLocalizedDescriptionKey: "خطای HTTP \(http.statusCode)"]
                )
            }

            let decoded = try JSONDecoder().decode(UsageResponse.self, from: data)
            var windows: [QuotaWindow] = []

            if let fiveHour = decoded.five_hour, let util = fiveHour.utilization {
                windows.append(QuotaWindow(
                    id: "claude-5h",
                    label: "5h Window",
                    usedPercent: util,
                    resetsAt: Self.parseISO8601(fiveHour.resets_at),
                    detail: nil
                ))
            }

            if let sevenDay = decoded.seven_day, let util = sevenDay.utilization {
                windows.append(QuotaWindow(
                    id: "claude-7d",
                    label: "Weekly (All)",
                    usedPercent: util,
                    resetsAt: Self.parseISO8601(sevenDay.resets_at),
                    detail: nil
                ))
            }

            if let sonnet = decoded.seven_day_sonnet, let util = sonnet.utilization {
                windows.append(QuotaWindow(
                    id: "claude-7d-sonnet",
                    label: "Weekly (Sonnet)",
                    usedPercent: util,
                    resetsAt: Self.parseISO8601(sonnet.resets_at),
                    detail: nil
                ))
            }

            if let opus = decoded.seven_day_opus, let util = opus.utilization {
                windows.append(QuotaWindow(
                    id: "claude-7d-opus",
                    label: "Weekly (Opus)",
                    usedPercent: util,
                    resetsAt: Self.parseISO8601(opus.resets_at),
                    detail: nil
                ))
            }

            let snapshot = ProviderSnapshot(
                provider: .claude,
                planName: "Claude Code",
                windows: windows,
                status: .ok,
                lastUpdated: Date(),
                sourceLabel: "OAuth API"
            )

            backoffUntil = nil
            lastFetchAt = Date()
            saveCache(snapshot)
            return snapshot
        } catch {
            if var snap = cached {
                snap.status = .stale("کش‌شده (\(error.localizedDescription))")
                return snap
            }
            return ProviderSnapshot(
                provider: .claude,
                planName: nil,
                windows: [],
                status: .error(error.localizedDescription),
                lastUpdated: Date(),
                sourceLabel: "Claude OAuth"
            )
        }
    }

    private func resolveOAuthToken() -> String? {
        var candidates: [(token: String, expiresAt: Double)] = []

        // 1) macOS Keychain ("Claude Code-credentials")
        if let keychainRaw = readKeychainCredentials(),
           let data = keychainRaw.data(using: .utf8),
           let creds = try? JSONDecoder().decode(CredentialsFile.self, from: data),
           let oauth = creds.claudeAiOauth,
           !oauth.accessToken.isEmpty {
            candidates.append((oauth.accessToken, oauth.expiresAt ?? 0))
        }

        // 2) ~/.claude/.credentials.json
        let home = FileManager.default.homeDirectoryForCurrentUser.path
        let fileURL = URL(fileURLWithPath: "\(home)/.claude/.credentials.json")
        if let data = try? Data(contentsOf: fileURL),
           let creds = try? JSONDecoder().decode(CredentialsFile.self, from: data),
           let oauth = creds.claudeAiOauth,
           !oauth.accessToken.isEmpty {
            candidates.append((oauth.accessToken, oauth.expiresAt ?? 0))
        }

        // Pick the freshest token by expiresAt
        return candidates.max(by: { $0.expiresAt < $1.expiresAt })?.token
    }

    private func makeURLSession() -> URLSession {
        guard let proxy = resolveProxyHostPort() else {
            return .shared
        }
        let config = URLSessionConfiguration.ephemeral
        config.connectionProxyDictionary = [
            "HTTPEnable": 1,
            "HTTPProxy": proxy.host,
            "HTTPPort": proxy.port,
            "HTTPSEnable": 1,
            "HTTPSProxy": proxy.host,
            "HTTPSPort": proxy.port
        ]
        return URLSession(configuration: config)
    }

    private func resolveProxyHostPort() -> (host: String, port: Int)? {
        let env = ProcessInfo.processInfo.environment
        if let raw = env["HTTPS_PROXY"] ?? env["https_proxy"] ?? env["ALL_PROXY"] ?? env["all_proxy"],
           let parsed = parseProxyURL(raw) {
            return parsed
        }

        // Check ~/.claude/proxyguard/wrap if present
        let home = FileManager.default.homeDirectoryForCurrentUser.path
        let wrapPath = "\(home)/.claude/proxyguard/wrap"
        if let content = try? String(contentsOfFile: wrapPath, encoding: .utf8) {
            for line in content.split(separator: "\n") {
                if let range = line.range(of: "HTTPS_PROXY=") {
                    let rest = line[range.upperBound...]
                    let token = rest.split(whereSeparator: { $0 == " " || $0 == ";" || $0 == "\"" || $0 == "'" }).first
                    if let token, let parsed = parseProxyURL(String(token)) {
                        return parsed
                    }
                }
            }
        }
        return nil
    }

    private func parseProxyURL(_ raw: String) -> (host: String, port: Int)? {
        guard let url = URL(string: raw),
              let host = url.host,
              let port = url.port else {
            return nil
        }
        return (host, port)
    }

    private func readKeychainCredentials() -> String? {
        let query: [String: Any] = [
            kSecClass as String: kSecClassGenericPassword,
            kSecAttrService as String: "Claude Code-credentials",
            kSecReturnData as String: true,
            kSecMatchLimit as String: kSecMatchLimitOne
        ]
        var result: AnyObject?
        let status = SecItemCopyMatching(query as CFDictionary, &result)
        guard status == errSecSuccess, let data = result as? Data else {
            return nil
        }
        return String(data: data, encoding: .utf8)
    }

    private func loadCache() -> ProviderSnapshot? {
        if let memoryCache { return memoryCache }
        guard let data = try? Data(contentsOf: Self.cacheFileURL),
              let state = try? JSONDecoder().decode(CachedState.self, from: data) else {
            return nil
        }
        memoryCache = state.snapshot
        return state.snapshot
    }

    private func saveCache(_ snapshot: ProviderSnapshot) {
        memoryCache = snapshot
        let state = CachedState(snapshot: snapshot, fetchedAt: Date())
        if let data = try? JSONEncoder().encode(state) {
            try? data.write(to: Self.cacheFileURL, options: .atomic)
        }
    }

    private static func parseISO8601(_ raw: String?) -> Date? {
        guard let raw, !raw.isEmpty else { return nil }
        let fractional = ISO8601DateFormatter()
        fractional.formatOptions = [.withInternetDateTime, .withFractionalSeconds]
        if let date = fractional.date(from: raw) { return date }

        let standard = ISO8601DateFormatter()
        standard.formatOptions = [.withInternetDateTime]
        return standard.date(from: raw)
    }
}
