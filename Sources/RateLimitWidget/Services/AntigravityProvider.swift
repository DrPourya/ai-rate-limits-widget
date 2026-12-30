import Foundation

struct AntigravityProvider {
    private struct UsageEnvelope: Decodable {
        let status: String?
        let command: CommandPayload?
    }

    private struct CommandPayload: Decodable {
        let name: String?
        let data: UsageData?
    }

    private struct UsageData: Decodable {
        let groups: [ModelGroup]?
    }

    private struct ModelGroup: Decodable {
        let name: String
        let buckets: [Bucket]
    }

    private struct Bucket: Decodable {
        let id: String
        let name: String?
        let window: String?
        let remaining_fraction: Double
        let reset_time: String?
    }

    static func locateBinary() -> String? {
        let home = FileManager.default.homeDirectoryForCurrentUser.path
        let candidates = [
            "\(home)/.gemini/bin/agy",
            "/opt/homebrew/bin/agy",
            "/usr/local/bin/agy",
            "\(home)/.local/bin/agy"
        ]
        for path in candidates {
            if FileManager.default.isExecutableFile(atPath: path) {
                return path
            }
        }
        return nil
    }

    func fetch() async -> ProviderSnapshot {
        guard let binaryPath = Self.locateBinary() else {
            return ProviderSnapshot(
                provider: .antigravity,
                planName: nil,
                windows: [],
                status: .error("فایل agy پیدا نشد"),
                lastUpdated: Date(),
                sourceLabel: "agy CLI"
            )
        }

        do {
            let output = try await runProcess(
                executablePath: binaryPath,
                arguments: ["usage", "--json"],
                timeoutSeconds: 25
            )

            guard let data = output.data(using: .utf8) else {
                throw NSError(domain: "AntigravityProvider", code: 1, userInfo: [NSLocalizedDescriptionKey: "خروجی نامعتبر"])
            }

            let envelope = try JSONDecoder().decode(UsageEnvelope.self, from: data)
            guard let groups = envelope.command?.data?.groups, !groups.isEmpty else {
                throw NSError(domain: "AntigravityProvider", code: 2, userInfo: [NSLocalizedDescriptionKey: "دادهٔ سهمیه خالی است"])
            }

            var windows: [QuotaWindow] = []
            for group in groups {
                let shortGroup: String
                if group.name.localizedCaseInsensitiveContains("gemini") {
                    shortGroup = "Gemini"
                } else if group.name.localizedCaseInsensitiveContains("claude") || group.name.localizedCaseInsensitiveContains("gpt") {
                    shortGroup = "Claude/GPT"
                } else {
                    shortGroup = group.name
                }

                // Sort so 5h comes before weekly within each group
                let sortedBuckets = group.buckets.sorted { lhs, rhs in
                    let lScore = (lhs.window == "5h" || lhs.id.contains("5h")) ? 0 : 1
                    let rScore = (rhs.window == "5h" || rhs.id.contains("5h")) ? 0 : 1
                    return lScore < rScore
                }

                for bucket in sortedBuckets {
                    let windowLabel: String
                    if bucket.window == "5h" || bucket.id.contains("5h") {
                        windowLabel = "5h"
                    } else if bucket.window == "weekly" || bucket.id.contains("weekly") {
                        windowLabel = "Weekly"
                    } else {
                        windowLabel = bucket.window ?? bucket.name ?? bucket.id
                    }

                    let remaining = max(0, min(1, bucket.remaining_fraction)) * 100.0
                    let used = max(0, min(100, 100.0 - remaining))
                    let resetDate = Self.parseISO8601(bucket.reset_time)

                    windows.append(QuotaWindow(
                        id: "agy-\(bucket.id)",
                        label: "\(shortGroup) · \(windowLabel)",
                        usedPercent: used,
                        resetsAt: resetDate,
                        detail: group.name
                    ))
                }
            }

            return ProviderSnapshot(
                provider: .antigravity,
                planName: "Antigravity",
                windows: windows,
                status: .ok,
                lastUpdated: Date(),
                sourceLabel: "agy CLI"
            )
        } catch {
            return ProviderSnapshot(
                provider: .antigravity,
                planName: nil,
                windows: [],
                status: .error(error.localizedDescription),
                lastUpdated: Date(),
                sourceLabel: "agy CLI"
            )
        }
    }

    private func runProcess(executablePath: String, arguments: [String], timeoutSeconds: TimeInterval) async throws -> String {
        try await withCheckedThrowingContinuation { continuation in
            DispatchQueue.global(qos: .utility).async {
                let process = Process()
                process.executableURL = URL(fileURLWithPath: executablePath)
                process.arguments = arguments
                process.currentDirectoryURL = URL(fileURLWithPath: NSTemporaryDirectory())

                var env = ProcessInfo.processInfo.environment
                env["AGY_CLI_DISABLE_AUTO_UPDATE"] = "true"
                process.environment = env
                process.standardInput = FileHandle.nullDevice

                let stdoutPipe = Pipe()
                let stderrPipe = Pipe()
                process.standardOutput = stdoutPipe
                process.standardError = stderrPipe

                do {
                    try process.run()
                } catch {
                    continuation.resume(throwing: error)
                    return
                }

                let deadline = DispatchTime.now() + timeoutSeconds
                let semaphore = DispatchSemaphore(value: 0)
                process.terminationHandler = { _ in
                    semaphore.signal()
                }

                if semaphore.wait(timeout: deadline) == .timedOut {
                    process.terminate()
                    continuation.resume(throwing: NSError(
                        domain: "AntigravityProvider",
                        code: 408,
                        userInfo: [NSLocalizedDescriptionKey: "زمان اجرای agy تمام شد"]
                    ))
                    return
                }

                let stdoutData = stdoutPipe.fileHandleForReading.readDataToEndOfFile()
                let stderrData = stderrPipe.fileHandleForReading.readDataToEndOfFile()
                let stdout = String(data: stdoutData, encoding: .utf8) ?? ""
                let stderr = String(data: stderrData, encoding: .utf8) ?? ""

                if process.terminationStatus != 0 {
                    let message = stderr.trimmingCharacters(in: .whitespacesAndNewlines)
                    continuation.resume(throwing: NSError(
                        domain: "AntigravityProvider",
                        code: Int(process.terminationStatus),
                        userInfo: [NSLocalizedDescriptionKey: message.isEmpty ? "خطای agy (\(process.terminationStatus))" : message]
                    ))
                    return
                }

                continuation.resume(returning: stdout)
            }
        }
    }

    private static func parseISO8601(_ raw: String?) -> Date? {
        guard let raw, !raw.isEmpty, !raw.hasPrefix("1970-01-01") else { return nil }
        let fractional = ISO8601DateFormatter()
        fractional.formatOptions = [.withInternetDateTime, .withFractionalSeconds]
        if let date = fractional.date(from: raw) { return date }

        let standard = ISO8601DateFormatter()
        standard.formatOptions = [.withInternetDateTime]
        return standard.date(from: raw)
    }
}
