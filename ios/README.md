# ThaiSub สำหรับ iPhone / iPad

แอปอ่านซับอังกฤษจากหน้าจอ iPhone ขณะเปิด **PS Remote Play** แปลเป็นไทยด้วย Claude แล้วส่งขึ้น**ทีวี LG**
เป็นป๊อปอัปผ่าน Wi-Fi ไม่ต้องใช้ PC ระหว่างเล่น

```
PS5 ──HDMI──> ทีวี LG (เล่นด้วยจอย PS5 ตามปกติ)      ◄── Wi-Fi: ป๊อปอัปซับไทย ──┐
 └─ Wi-Fi ─> iPhone: PS Remote Play (เปิดค้างไว้) → ThaiSub อ่านซับ → Claude แปล ──┘
```

> สถานะ: โค้ดคอมไพล์ผ่านระบบ build อัตโนมัติ แต่**ยังไม่เคยทดสอบบนเครื่องจริง** คาดว่าต้องปรับอีกหลังลองครั้งแรก

## ต้องมี

- iPhone หรือ iPad ที่เป็น iOS 16 ขึ้นไป และแอป PS Remote Play
- **เครื่อง Mac ที่มี Xcode 15 ขึ้นไป** สำหรับติดตั้งแอปลงเครื่อง (Apple ไม่ให้ติดตั้งแอปเองจาก Windows โดยตรง)
- Apple ID (แบบฟรีใช้ได้ แต่แอปจะหมดอายุทุก 7 วัน ต้องกดติดตั้งใหม่จาก Xcode; บัญชีนักพัฒนา $99/ปี อยู่ได้ 1 ปี)
- Claude API key จาก https://console.anthropic.com
- ทีวี LG (webOS) ที่เปิด **LG Connect Apps** และอยู่ Wi-Fi เดียวกับ iPhone

## ติดตั้ง (บน Mac)

```bash
brew install xcodegen
git clone https://github.com/nmaneer/GTA6Trans.git && cd GTA6Trans/ios
```

1. เปิด `project.yml` แก้บรรทัด `BUNDLE_PREFIX: com.gta6trans` เป็นชื่อของคุณเอง เช่น `com.somchai` (ต้องไม่ซ้ำกับคนอื่น)
2. รัน `xcodegen generate` แล้วเปิด `ThaiSub.xcodeproj`
3. ใน Xcode เลือก target **ThaiSub** → Signing & Capabilities → เลือก Team เป็น Apple ID ของคุณ ทำซ้ำกับ target **Broadcast**
4. เสียบ iPhone เลือกเป็นปลายทาง แล้วกด Run
5. ครั้งแรกบน iPhone: Settings → General → VPN & Device Management → กด Trust นักพัฒนา

## ใช้งาน

1. เปิดแอป ThaiSub ใส่ **API key** และเลือกรุ่นที่ใช้แปล
2. ใส่ **IP ของทีวี** กด "จับคู่กับทีวี" แล้วกด **Accept** บนทีวีด้วยรีโมท (iPhone จะถามสิทธิ์เครือข่ายภายใน ให้กดอนุญาต)
3. แตะปุ่มวงกลมในข้อ 4 ของแอป → เลือก ThaiSub → **Start Broadcast**
4. สลับไปเปิด **PS Remote Play** ในแนวนอน เปิดค้างไว้ แล้วเล่นบนทีวีตามปกติ (เปิดซับอังกฤษในเกมด้วย)
5. หยุด: แตะแถบสีแดงด้านบนจอ iPhone

กลับมาที่แอป ThaiSub จะเห็นว่าอ่านได้ว่าอะไรและแปลเป็นอะไร ใช้ดูว่าติดตรงขั้นไหน

## สิ่งที่ยังไม่รู้จนกว่าจะลองจริง

- PS Remote Play อาจกันการจับภาพหน้าจอ ถ้าเป็นแบบนั้นแอปจะอ่านได้แต่จอดำ
- ตอนเปิด Remote Play ทีวีที่ต่อ PS5 อาจไม่แสดงภาพเกมพร้อมกัน
- iOS จำกัดหน่วยความจำของส่วนที่อ่านหน้าจอไว้ราว 50 MB ถ้าเกินระบบจะปิดการ broadcast เอง
- จอ iPhone ต้องเปิดค้างและ Remote Play ต้องอยู่หน้าสุดตลอดที่เล่น ควรเสียบชาร์จไว้
- ป๊อปอัปของทีวี LG ปรับตำแหน่ง ขนาด และเวลาแสดงไม่ได้

API key เก็บไว้ในพื้นที่ข้อมูลของแอปบนเครื่อง ไม่ได้ส่งไปที่อื่นนอกจาก api.anthropic.com
