import SwiftUI

struct ContentView: View {
    @State private var apiKey = Settings.apiKey
    @State private var model = Settings.model
    @State private var tvHost = Settings.tvHost
    @State private var paired = Settings.tvKey != nil
    @State private var regionTop = Settings.regionTop
    @State private var regionHeight = Settings.regionHeight
    @State private var showEnglish = Settings.showEnglish
    @State private var tvMessage = ""
    @State private var pairing = false
    @State private var status = Settings.status
    @State private var lastEnglish = Settings.lastEnglish
    @State private var lastThai = Settings.lastThai

    private let timer = Timer.publish(every: 1, on: .main, in: .common).autoconnect()
    private let models = [("claude-opus-5-5", "Opus 5.5 (แปลดีที่สุด)"), ("claude-haiku-5-5", "Haiku 5.5 (เร็วและถูกกว่ามาก)")]

    var body: some View {
        NavigationStack {
            Form {
                Section("1. Claude API key") {
                    SecureField("sk-ant-...", text: $apiKey)
                        .textInputAutocapitalization(.never).autocorrectionDisabled()
                        .onChange(of: apiKey) { Settings.apiKey = $0 }
                    Picker("รุ่นที่ใช้แปล", selection: $model) {
                        ForEach(models, id: \.0) { Text($0.1).tag($0.0) }
                    }
                    .onChange(of: model) { Settings.model = $0 }
                }

                Section {
                    TextField("IP ของทีวี เช่น 192.168.1.50", text: $tvHost)
                        .keyboardType(.numbersAndPunctuation).autocorrectionDisabled()
                        .onChange(of: tvHost) { Settings.tvHost = $0 }
                    Button(pairing ? "รอกด Accept บนทีวี…" : (paired ? "ส่งข้อความทดสอบขึ้นทีวี" : "จับคู่กับทีวี")) {
                        Task { await connectTV() }
                    }
                    .disabled(pairing || tvHost.isEmpty)
                    if !tvMessage.isEmpty { Text(tvMessage).font(.footnote).foregroundStyle(.secondary) }
                } header: {
                    Text("2. ทีวี LG")
                } footer: {
                    Text("ดู IP ได้ที่ทีวี: Settings → Network → ขั้นสูง ทีวีกับ iPhone ต้องใช้ Wi-Fi เดียวกัน")
                }

                Section {
                    VStack(alignment: .leading) {
                        Text("ขอบบนของซับ: \(Int(regionTop * 100))% จากด้านบนจอ")
                        Slider(value: $regionTop, in: 0.4...0.95).onChange(of: regionTop) { Settings.regionTop = $0 }
                        Text("ความสูง: \(Int(regionHeight * 100))%")
                        Slider(value: $regionHeight, in: 0.05...0.4).onChange(of: regionHeight) { Settings.regionHeight = min($0, 1 - regionTop) }
                    }
                    Toggle("แสดงภาษาอังกฤษด้วย", isOn: $showEnglish).onChange(of: showEnglish) { Settings.showEnglish = $0 }
                } header: {
                    Text("3. ตำแหน่งซับในภาพเกม")
                } footer: {
                    Text("ค่าเริ่มต้นคือแถบล่างของจอ ถ้าอ่านซับไม่ติด ลองขยายความสูง")
                }

                Section {
                    HStack {
                        BroadcastButton().frame(width: 60, height: 60)
                        Text("แตะปุ่มนี้ เลือก ThaiSub แล้วกด Start Broadcast จากนั้นสลับไปเปิด PS Remote Play ค้างไว้ในแนวนอน")
                            .font(.callout)
                    }
                } header: {
                    Text("4. เริ่มทำงาน")
                } footer: {
                    Text("หยุดได้จากแถบสีแดงด้านบนจอ หรือกลับมาแตะปุ่มนี้อีกครั้ง")
                }

                Section("สถานะ") {
                    LabeledContent("สถานะ", value: status.isEmpty ? "ยังไม่เริ่ม" : status)
                    if !lastEnglish.isEmpty { LabeledContent("อ่านได้", value: lastEnglish) }
                    if !lastThai.isEmpty { LabeledContent("แปลเป็น", value: lastThai) }
                }
            }
            .navigationTitle("ThaiSub")
            .onReceive(timer) { _ in
                status = Settings.status; lastEnglish = Settings.lastEnglish; lastThai = Settings.lastThai
            }
        }
    }

    private func connectTV() async {
        pairing = true
        tvMessage = paired ? "" : "ดูที่หน้าจอทีวี แล้วกด Accept ด้วยรีโมท"
        defer { pairing = false }
        let client = LGTVClient(host: Settings.tvHost, key: Settings.tvKey)
        do {
            try await client.connect()
            Settings.tvKey = client.clientKey
            paired = true
            try await client.toast("ThaiSub เชื่อมต่อแล้ว ✓ ซับไทยจะขึ้นตรงนี้")
            tvMessage = "เชื่อมต่อสำเร็จ ดูข้อความที่มุมจอทีวี"
            try? await Task.sleep(nanoseconds: 500_000_000)
        } catch {
            tvMessage = error.localizedDescription
        }
        client.close()
    }
}
