import Foundation

struct GeminiCLIProvider {
    private struct OAuthCreds: Decodable {
        let access_token: String?
        let expiry_date: Double?
    }

    private struct QuotaResponse: Decodable {
        let buckets: [QuotaBucket]?

        struct QuotaBucket: Decodable {
            let modelId: String?
            let remainingFraction: Double?
            let resetTime: String?
        }
    }

    func fetch() async -> ProviderSnapshot {
        let home = FileManager.default.homeDirectoryForCurrentUser.path
        let credsURL = URL(fileURLWithPath: "\(home)/.gemini/oauth_creds.json")

        guard let data = try? Data(contentsOf: credsURL),
              let creds = try? JSONDecoder().decode(OAuthCreds.self, from: data),
              let token = creds.access_token, !token.isEmpty else {
            return ProviderSnapshot(
                provider: .geminiCLI,
                planName: nil,
                windows: [],
                status: .error("فایل oauth_creds.json برای Gemini CLI پیدا نشد"),
                lastUpdated: Date(),
                sourceLabel: "Gemini CLI"
            )
        }

        if let expiry = creds.expiry_date, expiry / 1000 < Date().timeIntervalSince1970 {
            return ProviderSnapshot(
                provider: .geminiCLI,
                planName: nil,
                windows: [],
                status: .error("توکن Gemini CLI منقضی شده است"),
                lastUpdated: Date(),
                sourceLabel: "Gemini CLI"
            )
        }

        guard let url = URL(string: "https://cloudcode-pa.googleapis.com/v1internal:retrieveUserQuota") else {
            return ProviderSnapshot.placeholder(for: .geminiCLI)
        }

        var request = URLRequest(url: url, timeoutInterval: 12)
        request.httpMethod = "POST"
        request.httpBody = Data("{}".utf8)
        request.setValue("Bearer \(token)", forHTTPHeaderField: "Authorization")
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")

        do {
            let (respData, response) = try await URLSession.shared.data(for: request)
            guard let http = response as? HTTPURLResponse, (200...299).contains(http.statusCode) else {
                return ProviderSnapshot(
                    provider: .geminiCLI,
                    planName: nil,
                    windows: [],
                    status: .error("دریافت سهمیه Gemini CLI ناموفق بود"),
                    lastUpdated: Date(),
                    sourceLabel: "Gemini API"
                )
            }

            let decoded = try JSONDecoder().decode(QuotaResponse.self, from: respData)
            var windows: [QuotaWindow] = []
            for bucket in (decoded.buckets ?? []).prefix(4) {
                guard let frac = bucket.remainingFraction else { continue }
                let label = bucket.modelId ?? "Model"
                let resetDate = bucket.resetTime.flatMap { Self.parseISO8601($0) }
                windows.append(QuotaWindow(
                    id: "gem-\(label)",
                    label: label,
                    usedPercent: max(0, min(100, (1.0 - frac) * 100.0)),
                    resetsAt: resetDate,
                    detail: nil
                ))
            }

            if windows.isEmpty {
                return ProviderSnapshot(
                    provider: .geminiCLI,
                    planName: nil,
                    windows: [],
                    status: .error("سهمیه‌ای برای Gemini CLI یافت نشد"),
                    lastUpdated: Date(),
                    sourceLabel: "Gemini API"
                )
            }

            return ProviderSnapshot(
                provider: .geminiCLI,
                planName: "Gemini",
                windows: windows,
                status: .ok,
                lastUpdated: Date(),
                sourceLabel: "Gemini API"
            )
        } catch {
            return ProviderSnapshot(
                provider: .geminiCLI,
                planName: nil,
                windows: [],
                status: .error("خطای اتصال به Gemini CLI"),
                lastUpdated: Date(),
                sourceLabel: "Gemini API"
            )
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
