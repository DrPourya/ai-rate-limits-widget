import Foundation

struct CursorProvider {
    private struct UsageSummaryResponse: Decodable {
        let billingCycleEnd: String?
        let membershipType: String?
        let individualUsage: IndividualUsage?

        struct IndividualUsage: Decodable {
            let plan: PlanUsage?
        }

        struct PlanUsage: Decodable {
            let used: Double?
            let limit: Double?
            let totalPercentUsed: Double?
        }
    }

    private static var dbPath: String {
        let home = FileManager.default.homeDirectoryForCurrentUser.path
        return "\(home)/Library/Application Support/Cursor/User/globalStorage/state.vscdb"
    }

    func fetch() async -> ProviderSnapshot {
        guard FileManager.default.fileExists(atPath: Self.dbPath) else {
            return ProviderSnapshot(
                provider: .cursor,
                planName: nil,
                windows: [],
                status: .error("Cursor روی این مک نصب نیست"),
                lastUpdated: Date(),
                sourceLabel: "Cursor"
            )
        }

        guard let token = readAccessToken(), !token.isEmpty else {
            return ProviderSnapshot(
                provider: .cursor,
                planName: nil,
                windows: [],
                status: .error("ابتدا وارد حساب Cursor شوید"),
                lastUpdated: Date(),
                sourceLabel: "Cursor"
            )
        }

        // Convert JWT session token to cookie value when possible
        guard let url = URL(string: "https://cursor.com/api/usage-summary") else {
            return ProviderSnapshot.placeholder(for: .cursor)
        }

        var request = URLRequest(url: url, timeoutInterval: 12)
        request.setValue("Bearer \(token)", forHTTPHeaderField: "Authorization")
        request.setValue("application/json", forHTTPHeaderField: "Accept")

        do {
            let (data, response) = try await URLSession.shared.data(for: request)
            guard let http = response as? HTTPURLResponse, (200...299).contains(http.statusCode) else {
                return ProviderSnapshot(
                    provider: .cursor,
                    planName: nil,
                    windows: [],
                    status: .error("نشست Cursor منقضی شده یا پشتیبانی نمی‌شود"),
                    lastUpdated: Date(),
                    sourceLabel: "Cursor API"
                )
            }

            let decoded = try JSONDecoder().decode(UsageSummaryResponse.self, from: data)
            var windows: [QuotaWindow] = []
            if let plan = decoded.individualUsage?.plan {
                let pctUsed: Double?
                if let p = plan.totalPercentUsed {
                    pctUsed = p
                } else if let u = plan.used, let l = plan.limit, l > 0 {
                    pctUsed = (u / l) * 100.0
                } else {
                    pctUsed = nil
                }

                if let pctUsed {
                    let resetDate = decoded.billingCycleEnd.flatMap { Self.parseISO8601($0) }
                    windows.append(QuotaWindow(
                        id: "cursor-monthly",
                        label: "Monthly Plan",
                        usedPercent: max(0, min(100, pctUsed)),
                        resetsAt: resetDate,
                        detail: nil
                    ))
                }
            }

            if windows.isEmpty {
                return ProviderSnapshot(
                    provider: .cursor,
                    planName: decoded.membershipType?.capitalized,
                    windows: [],
                    status: .error("سهمیهٔ Cursor دریافت نشد"),
                    lastUpdated: Date(),
                    sourceLabel: "Cursor API"
                )
            }

            return ProviderSnapshot(
                provider: .cursor,
                planName: decoded.membershipType?.capitalized,
                windows: windows,
                status: .ok,
                lastUpdated: Date(),
                sourceLabel: "Cursor API"
            )
        } catch {
            return ProviderSnapshot(
                provider: .cursor,
                planName: nil,
                windows: [],
                status: .error("خطای اتصال به Cursor"),
                lastUpdated: Date(),
                sourceLabel: "Cursor API"
            )
        }
    }

    private func readAccessToken() -> String? {
        let process = Process()
        process.executableURL = URL(fileURLWithPath: "/usr/bin/sqlite3")
        process.arguments = [
            "-readonly",
            Self.dbPath,
            "SELECT value FROM ItemTable WHERE key='cursorAuth/accessToken' LIMIT 1;"
        ]
        let pipe = Pipe()
        process.standardOutput = pipe
        process.standardError = FileHandle.nullDevice
        do {
            try process.run()
            process.waitUntilExit()
            let data = pipe.fileHandleForReading.readDataToEndOfFile()
            let raw = String(data: data, encoding: .utf8)?.trimmingCharacters(in: .whitespacesAndNewlines)
            return (raw?.isEmpty == false) ? raw : nil
        } catch {
            return nil
        }
    }

    private static func parseISO8601(_ raw: String) -> Date? {
        let frac = ISO8601DateFormatter()
        frac.formatOptions = [.withInternetDateTime, .withFractionalSeconds]
        if let d = frac.date(from: raw) { return d }
        let std = ISO8601DateFormatter()
        std.formatOptions = [.withInternetDateTime]
        return std.date(from: raw)
    }
}
