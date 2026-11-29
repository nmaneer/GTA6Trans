import Foundation

/// Minimal LG webOS (SSAP) client: pair once, then show toast notifications.
/// The TV draws toasts on top of every input, including the PS5's HDMI input.
final class LGTVClient: NSObject, URLSessionDelegate {
    enum LGError: LocalizedError {
        case noHost, cannotConnect, notAllowed
        var errorDescription: String? {
            switch self {
            case .noHost: return "ยังไม่ได้ใส่ IP ของทีวี"
            case .cannotConnect: return "ต่อทีวีไม่ได้ ตรวจว่าทีวีเปิดอยู่และใช้ Wi-Fi เดียวกัน"
            case .notAllowed: return "ทีวีไม่อนุญาต กด Accept บนทีวีด้วยรีโมทแล้วลองใหม่"
            }
        }
    }

    private let host: String
    private var key: String?
    private var task: URLSessionWebSocketTask?
    private var counter = 0
    private lazy var session = URLSession(configuration: .ephemeral, delegate: self, delegateQueue: nil)

    init(host: String, key: String?) {
        self.host = host
        self.key = key
    }

    var clientKey: String? { key }
    var isConnected: Bool { task?.state == .running }

    // LG TVs serve wss:// with a self-signed certificate. Trust it for this TV's host only.
    func urlSession(_ session: URLSession, didReceive challenge: URLAuthenticationChallenge,
                    completionHandler: @escaping (URLSession.AuthChallengeDisposition, URLCredential?) -> Void) {
        if challenge.protectionSpace.authenticationMethod == NSURLAuthenticationMethodServerTrust,
           challenge.protectionSpace.host == host,
           let trust = challenge.protectionSpace.serverTrust {
            completionHandler(.useCredential, URLCredential(trust: trust))
        } else {
            completionHandler(.performDefaultHandling, nil)
        }
    }

    private func registration(signed: Bool) throws -> Data {
        guard let url = Bundle.main.url(forResource: "lg_registration", withExtension: "json"),
              var msg = try JSONSerialization.jsonObject(with: Data(contentsOf: url)) as? [String: Any],
              var payload = msg["payload"] as? [String: Any],
              var manifest = payload["manifest"] as? [String: Any] else { throw LGError.cannotConnect }
        if !signed {  // newer firmware rejects the signed manifest
            manifest["signatures"] = nil
            var perms = Set(manifest["permissions"] as? [String] ?? [])
            if let s = manifest["signed"] as? [String: Any], let p = s["permissions"] as? [String] { perms.formUnion(p) }
            manifest["signed"] = nil
            manifest["permissions"] = perms.sorted()
        }
        payload["manifest"] = manifest
        if let key { payload["client-key"] = key }
        msg["payload"] = payload
        msg["id"] = "register"
        return try JSONSerialization.data(withJSONObject: msg)
    }

    private func receiveJSON(_ t: URLSessionWebSocketTask) async throws -> [String: Any] {
        let data: Data
        switch try await t.receive() {
        case .string(let s): data = Data(s.utf8)
        case .data(let d): data = d
        @unknown default: data = Data()
        }
        return (try? JSONSerialization.jsonObject(with: data)) as? [String: Any] ?? [:]
    }

    private func register(on t: URLSessionWebSocketTask) async throws -> Bool {
        for signed in [true, false] {
            try await t.send(.string(String(decoding: try registration(signed: signed), as: UTF8.self)))
            while true {
                let msg = try await receiveJSON(t)
                let type = msg["type"] as? String
                if type == "registered" {
                    if let p = msg["payload"] as? [String: Any], let k = p["client-key"] as? String { key = k }
                    return true
                }
                if type == "error" { break }  // try the unsigned manifest
                // {"type":"response","payload":{"pairingType":"PROMPT"}}: waiting for Accept on the TV
            }
        }
        return false
    }

    /// Connect and register. The first time, the TV shows an "allow connection" prompt.
    func connect(timeout: TimeInterval = 60) async throws {
        guard !host.isEmpty else { throw LGError.noHost }
        var lastError: Error = LGError.cannotConnect
        for urlString in ["wss://\(host):3001/", "ws://\(host):3000/"] {
            guard let url = URL(string: urlString) else { continue }
            let t = session.webSocketTask(with: url)
            t.resume()
            do {
                let ok = try await withThrowingTaskGroup(of: Bool.self) { group in
                    group.addTask { try await self.register(on: t) }
                    group.addTask {
                        try await Task.sleep(nanoseconds: UInt64(timeout * 1_000_000_000))
                        throw LGError.cannotConnect
                    }
                    let first = try await group.next() ?? false
                    group.cancelAll()
                    return first
                }
                if ok { task = t; return }
                t.cancel(with: .goingAway, reason: nil)
                throw LGError.notAllowed
            } catch let e as LGError where e == .notAllowed {
                throw e
            } catch {
                t.cancel(with: .goingAway, reason: nil)
                lastError = error
            }
        }
        throw (lastError as? LGError) ?? LGError.cannotConnect
    }

    func toast(_ message: String) async throws {
        guard let task, task.state == .running else { throw LGError.cannotConnect }
        counter += 1
        let body: [String: Any] = [
            "id": "toast_\(counter)", "type": "request",
            "uri": "ssap://system.notifications/createToast",
            "payload": ["message": String(message.prefix(120))],
        ]
        let data = try JSONSerialization.data(withJSONObject: body)
        try await task.send(.string(String(decoding: data, as: UTF8.self)))
    }

    func close() {
        task?.cancel(with: .goingAway, reason: nil)
        task = nil
    }
}
