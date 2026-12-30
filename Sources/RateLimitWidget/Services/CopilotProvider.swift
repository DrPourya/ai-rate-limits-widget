import Foundation

struct CopilotProvider {
    private struct CopilotUserResponse: Decodable {
        let copilot_plan: String?
        let quota_reset_date_utc: String?
        let quota_reset_date: String?
        let quota_snapshots: QuotaSnapshots?

        struct QuotaSnapshots: Decodable {
            let chat: SnapshotBucket?
            let completions: SnapshotBucket?
            let premium_interactions: SnapshotBucket?
        }

        struct SnapshotBucket: Decodable {
            let percent_remaining: Double?
            let remaining: Double?
            let entitlement: Double?
            let has_quota: Bool?
            let unlimited: Bool?
        }
    }

    static func locateGH() -> String? {
        let candidates = [
            "/opt/homebrew/bin/gh",
            "/usr/local/bin/gh",
            "/usr/bin/gh"
        ]
        return candidates.first { FileManager.default.isExecutableFile(atPath: $0) }
    }

    func fetch() async -> ProviderSnapshot {
        guard let ghPath = Self.locateGH() else {
            return ProviderSnapshot(
                provider: .copilot,
                planName: nil,
                windows: [],
                status: .error("ابزار gh پیدا نشد"),
                lastUpdated: Date(),
                sourceLabel: "GitHub CLI"
            )
        }

        do {
            let output = try await runGH(executablePath: ghPath, arguments: ["api", "/copilot_internal/user"])
            guard let data = output.data(using: .utf8) else {
                throw NSError(domain: "CopilotProvider", code: 1, userInfo: [NSLocalizedDescriptionKey: "پاسخ نامعتبر"])
            }
            let decoded = try JSONDecoder().decode(CopilotUserResponse.self, from: data)
            let resetDate = Self.parseResetDate(decoded.quota_reset_date_utc ?? decoded.quota_reset_date)

            var windows: [QuotaWindow] = []
            if let chat = decoded.quota_snapshots?.chat, chat.has_quota != false, chat.unlimited != true,
               let rem = chat.percent_remaining {
                windows.append(QuotaWindow(
                    id: "copilot-chat",
                    label: "Chat",
                    usedPercent: max(0, min(100, 100 - rem)),
                    resetsAt: resetDate,
                    detail: nil
                ))
            }
            if let comp = decoded.quota_snapshots?.completions, comp.has_quota != false, comp.unlimited != true,
               let rem = comp.percent_remaining {
                windows.append(QuotaWindow(
                    id: "copilot-completions",
                    label: "Completions",
                    usedPercent: max(0, min(100, 100 - rem)),
                    resetsAt: resetDate,
                    detail: nil
                ))
            }
            if let prem = decoded.quota_snapshots?.premium_interactions, prem.has_quota == true, prem.unlimited != true,
               let rem = prem.percent_remaining {
                windows.append(QuotaWindow(
                    id: "copilot-premium",
                    label: "Premium",
                    usedPercent: max(0, min(100, 100 - rem)),
                    resetsAt: resetDate,
                    detail: nil
                ))
            }

            if windows.isEmpty {
                return ProviderSnapshot(
                    provider: .copilot,
                    planName: decoded.copilot_plan?.capitalized,
                    windows: [],
                    status: .error("سهمیهٔ محدود یافت نشد"),
                    lastUpdated: Date(),
                    sourceLabel: "gh API"
                )
            }

            return ProviderSnapshot(
                provider: .copilot,
                planName: decoded.copilot_plan?.capitalized,
                windows: windows,
                status: .ok,
                lastUpdated: Date(),
                sourceLabel: "gh API"
            )
        } catch {
            return ProviderSnapshot(
                provider: .copilot,
                planName: nil,
                windows: [],
                status: .error("نیاز به ورود با gh auth login"),
                lastUpdated: Date(),
                sourceLabel: "gh API"
            )
        }
    }

    private func runGH(executablePath: String, arguments: [String]) async throws -> String {
        try await withCheckedThrowingContinuation { continuation in
            DispatchQueue.global(qos: .utility).async {
                let process = Process()
                process.executableURL = URL(fileURLWithPath: executablePath)
                process.arguments = arguments
                process.standardInput = FileHandle.nullDevice

                let stdout = Pipe()
                let stderr = Pipe()
                process.standardOutput = stdout
                process.standardError = stderr

                do {
                    try process.run()
                } catch {
                    continuation.resume(throwing: error)
                    return
                }

                let sem = DispatchSemaphore(value: 0)
                process.terminationHandler = { _ in sem.signal() }
                if sem.wait(timeout: .now() + 15) == .timedOut {
                    process.terminate()
                    continuation.resume(throwing: NSError(domain: "CopilotProvider", code: 408))
                    return
                }

                let data = stdout.fileHandleForReading.readDataToEndOfFile()
                if process.terminationStatus != 0 {
                    continuation.resume(throwing: NSError(domain: "CopilotProvider", code: Int(process.terminationStatus)))
                    return
                }
                continuation.resume(returning: String(data: data, encoding: .utf8) ?? "")
            }
        }
    }

    private static func parseResetDate(_ raw: String?) -> Date? {
        guard let raw, !raw.isEmpty else { return nil }
        let frac = ISO8601DateFormatter()
        frac.formatOptions = [.withInternetDateTime, .withFractionalSeconds]
        if let d = frac.date(from: raw) { return d }
        let std = ISO8601DateFormatter()
        std.formatOptions = [.withInternetDateTime]
        if let d = std.date(from: raw) { return d }
        let dayOnly = DateFormatter()
        dayOnly.dateFormat = "yyyy-MM-dd"
        dayOnly.timeZone = TimeZone(secondsFromGMT: 0)
        return dayOnly.date(from: raw)
    }
}
