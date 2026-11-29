import Foundation

/// Decides when on-screen text is a new, complete subtitle line (port of gta6sub/stabilizer.py).
struct Stabilizer {
    var stableFrames = 2
    var threshold = 0.85
    private var candidate = ""
    private var count = 0
    private var lastEmitted = ""

    static func similarity(_ a: String, _ b: String) -> Double {
        let x = Array(a.lowercased()), y = Array(b.lowercased())
        if x.isEmpty || y.isEmpty { return 0 }
        var prev = Array(0...y.count), cur = [Int](repeating: 0, count: y.count + 1)
        for i in 1...x.count {
            cur[0] = i
            for j in 1...y.count {
                cur[j] = min(prev[j] + 1, cur[j - 1] + 1, prev[j - 1] + (x[i - 1] == y[j - 1] ? 0 : 1))
            }
            swap(&prev, &cur)
        }
        return 1 - Double(prev[y.count]) / Double(max(x.count, y.count))
    }

    mutating func feed(_ raw: String) -> String? {
        let text = raw.trimmingCharacters(in: .whitespacesAndNewlines)
        if text.count < 3 {
            candidate = ""; count = 0
            if text.isEmpty { lastEmitted = "" }
            return nil
        }
        if Self.similarity(text, candidate) >= threshold {
            count += 1
            if text.count > candidate.count { candidate = text }
        } else {
            candidate = text; count = 1
        }
        if count < stableFrames { return nil }
        if Self.similarity(candidate, lastEmitted) >= threshold { return nil }
        lastEmitted = candidate
        return candidate
    }
}
