import CoreImage
import ReplayKit
import Vision

/// Receives the phone's screen while PS Remote Play is in front, reads the English
/// subtitle area, translates it and shows the Thai line on the LG TV.
final class SampleHandler: RPBroadcastSampleHandler {
    private let queue = DispatchQueue(label: "thaisub.ocr")
    private let context = CIContext(options: [.cacheIntermediates: false])
    private var stabilizer = Stabilizer()
    private var translator: Translator?
    private var tv: LGTVClient?
    private var busy = false
    private var lastFrame = Date.distantPast
    private let lines = LineQueue()
    private let frameInterval: TimeInterval = 0.3

    override func broadcastStarted(withSetupInfo setupInfo: [String: NSObject]?) {
        guard !Settings.apiKey.isEmpty else { return fail("ยังไม่ได้ใส่ API key ในแอป ThaiSub") }
        guard !Settings.tvHost.isEmpty, Settings.tvKey != nil else { return fail("ยังไม่ได้จับคู่ทีวีในแอป ThaiSub") }
        translator = Translator(apiKey: Settings.apiKey, model: Settings.model)
        tv = LGTVClient(host: Settings.tvHost, key: Settings.tvKey)
        Settings.report(status: "กำลังเชื่อมต่อทีวี…")
        Task {
            do {
                try await tv?.connect(timeout: 15)
                try await tv?.toast("ThaiSub เริ่มทำงาน เปิด PS Remote Play ได้เลย")
                Settings.report(status: "ทำงานอยู่ รอซับจากเกม")
            } catch {
                Settings.report(status: error.localizedDescription)
            }
        }
    }

    private func fail(_ message: String) {
        Settings.report(status: message)
        finishBroadcastWithError(NSError(domain: "ThaiSub", code: 1, userInfo: [NSLocalizedDescriptionKey: message]))
    }

    override func broadcastFinished() {
        tv?.close()
        Settings.report(status: "หยุดแล้ว")
    }

    override func processSampleBuffer(_ sampleBuffer: CMSampleBuffer, with sampleBufferType: RPSampleBufferType) {
        guard sampleBufferType == .video, !busy, Date().timeIntervalSince(lastFrame) >= frameInterval,
              let pixels = CMSampleBufferGetImageBuffer(sampleBuffer) else { return }
        busy = true
        lastFrame = Date()
        var orientation = CGImagePropertyOrientation.up
        if let raw = CMGetAttachment(sampleBuffer, key: RPVideoSampleOrientationKey as CFString, attachmentModeOut: nil) as? NSNumber,
           let o = CGImagePropertyOrientation(rawValue: raw.uint32Value) {
            orientation = o
        }
        // Crop first so OCR stays well inside the extension's small memory limit.
        let image = CIImage(cvPixelBuffer: pixels).oriented(orientation)
        let e = image.extent
        let top = Settings.regionTop, height = Settings.regionHeight
        let crop = CGRect(x: e.minX + e.width * 0.1, y: e.minY + e.height * (1 - top - height),
                          width: e.width * 0.8, height: e.height * height)
        guard let cg = context.createCGImage(image.cropped(to: crop), from: crop) else { busy = false; return }
        queue.async { [weak self] in
            guard let self else { return }
            defer { self.busy = false }
            let text = Self.recognize(cg)
            if let line = self.stabilizer.feed(text) { self.enqueue(line) }
        }
    }

    private static func recognize(_ image: CGImage) -> String {
        let request = VNRecognizeTextRequest()
        request.recognitionLevel = .accurate
        request.recognitionLanguages = ["en-US"]
        request.usesLanguageCorrection = true
        request.minimumTextHeight = 0.08
        try? VNImageRequestHandler(cgImage: image, options: [:]).perform([request])
        let lines = (request.results ?? [])
            .sorted { $0.boundingBox.midY > $1.boundingBox.midY }
            .compactMap { $0.topCandidates(1).first }
            .filter { $0.confidence >= 0.4 }
            .map(\.string)
        return lines.joined(separator: " ")
    }

    /// Keep only the newest line while a translation is in flight, so subtitles stay current.
    private func enqueue(_ line: String) {
        Task {
            if await lines.push(line) { await drain() }
        }
    }

    private func drain() async {
        while let line = await lines.next() {
            Settings.report(english: line)
            guard let thai = await translator?.translate(line) else { continue }
            Settings.report(thai: thai, status: "ทำงานอยู่")
            let message = Settings.showEnglish ? "\(thai)\n(\(line))" : thai
            do {
                if tv?.isConnected != true { try await tv?.connect(timeout: 10) }
                try await tv?.toast(message)
            } catch {
                Settings.report(status: error.localizedDescription)
            }
        }
    }
}

/// Holds at most one waiting line; a newer line replaces an older one that has not started.
actor LineQueue {
    private var pending: String?
    private var running = false

    /// Returns true when the caller should start draining.
    func push(_ line: String) -> Bool {
        pending = line
        if running { return false }
        running = true
        return true
    }

    func next() -> String? {
        defer { pending = nil }
        if pending == nil { running = false }
        return pending
    }
}
