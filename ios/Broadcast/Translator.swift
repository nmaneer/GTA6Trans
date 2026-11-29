import Foundation

/// English -> Thai subtitle translation through the Claude Messages API.
actor Translator {
    private let apiKey: String
    private let model: String
    private var history: [(en: String, th: String)] = []
    private var cache: [String: String] = [:]

    static let system = """
    You translate live English video-game subtitles into natural, spoken Thai for a Thai player \
    watching in real time. The game is a modern open-world crime drama set in a fictional \
    Florida-style state, full of street slang, jokes and swearing.

    Rules:
    - Reply with the Thai subtitle only: no quotes, notes, romanisation or English.
    - Keep it short and easy to read in about two seconds; match the speaker's tone. Swearing may stay rude in Thai.
    - If the line starts with a speaker name such as "LUCIA:" keep the name as-is, followed by ": " and the Thai line.
    - Keep names of people, places, brands, cars and weapons in English.
    - The text comes from OCR of a phone screen and may contain small errors or stray interface words; \
    translate the dialogue that was obviously meant. If it is not dialogue at all, reply with exactly: -
    """

    init(apiKey: String, model: String) {
        self.apiKey = apiKey
        self.model = model
    }

    func translate(_ line: String) async -> String? {
        let cacheKey = line.lowercased()
        if let hit = cache[cacheKey] { return hit }

        var prompt = "Subtitle:\n\(line)"
        if !history.isEmpty {
            let ctx = history.map { "EN: \($0.en)\nTH: \($0.th)" }.joined(separator: "\n")
            prompt = "Previous lines, for context only (do not translate them again):\n\(ctx)\n\nTranslate this new subtitle:\n\(line)"
        }
        var body: [String: Any] = [
            "model": model,
            "max_tokens": 2048,
            "system": Self.system,
            "output_config": ["effort": "low"],
            "messages": [["role": "user", "content": prompt]],
        ]
        var request = URLRequest(url: URL(string: "https://api.anthropic.com/v1/messages")!)
        request.httpMethod = "POST"
        request.timeoutInterval = 15
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")
        request.setValue(apiKey, forHTTPHeaderField: "x-api-key")
        request.setValue("2026-10-21", forHTTPHeaderField: "anthropic-version")
        // Crime-game dialogue can trip a safety classifier; let the API retry on its recommended
        // fallback model. Haiku has no server-side fallback, so only send it for other models.
        if !model.contains("haiku") {
            body["fallbacks"] = "default"
            request.setValue("server-side-fallback-2026-07-01", forHTTPHeaderField: "anthropic-beta")
        }
        guard let payload = try? JSONSerialization.data(withJSONObject: body) else { return nil }
        request.httpBody = payload

        do {
            let (data, response) = try await URLSession.shared.data(for: request)
            let code = (response as? HTTPURLResponse)?.statusCode ?? 0
            guard let json = try JSONSerialization.jsonObject(with: data) as? [String: Any] else { return nil }
            guard code == 200 else {
                let message = (json["error"] as? [String: Any])?["message"] as? String ?? "HTTP \(code)"
                Settings.report(status: code == 401 ? "API key ไม่ถูกต้อง" : code == 429 ? "ถูกจำกัดความถี่ รอสักครู่" : "แปลไม่สำเร็จ: \(message)")
                return nil
            }
            if json["stop_reason"] as? String == "refusal" { return nil }
            let blocks = json["content"] as? [[String: Any]] ?? []
            let thai = blocks.filter { $0["type"] as? String == "text" }
                .compactMap { $0["text"] as? String }.joined()
                .trimmingCharacters(in: .whitespacesAndNewlines)
            if thai.isEmpty || thai == "-" { return nil }
            history.append((line, thai))
            if history.count > 6 { history.removeFirst() }
            if cache.count > 300 { cache.removeAll() }
            cache[cacheKey] = thai
            return thai
        } catch {
            Settings.report(status: "ต่ออินเทอร์เน็ตไม่ได้: \(error.localizedDescription)")
            return nil
        }
    }
}
