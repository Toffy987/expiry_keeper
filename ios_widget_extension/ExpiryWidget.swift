// วิธีใช้: Xcode > File > New > Target > Widget Extension (ชื่อ ExpiryWidget)
// แล้วแทนที่โค้ดในไฟล์ที่ Xcode สร้างด้วยไฟล์นี้
// เปิด App Group "group.com.example.expirykeeper" ทั้งใน Runner และ ExpiryWidget
import WidgetKit
import SwiftUI

struct Entry: TimelineEntry { let date: Date; let lines: [String] }

struct Provider: TimelineProvider {
    func placeholder(in context: Context) -> Entry { Entry(date: .now, lines: ["🟠 D-2  นมสด"]) }
    func getSnapshot(in context: Context, completion: @escaping (Entry) -> Void) { completion(load()) }
    func getTimeline(in context: Context, completion: @escaping (Timeline<Entry>) -> Void) {
        let midnight = Calendar.current.startOfDay(for: .now.addingTimeInterval(86400))
        completion(Timeline(entries: [load()], policy: .after(midnight))) // รีเฟรชทุกเที่ยงคืน
    }
    func load() -> Entry {
        let json = UserDefaults(suiteName: "group.com.example.expirykeeper")?
            .string(forKey: "items_json") ?? "[]"
        let arr = (try? JSONSerialization.jsonObject(with: Data(json.utf8))) as? [[String: Any]] ?? []
        let today = Calendar.current.startOfDay(for: .now)
        let lines = arr.prefix(5).compactMap { o -> String? in
            guard let n = o["n"] as? String, let e = o["e"] as? Double else { return nil }
            let d = Calendar.current.dateComponents([.day], from: today,
                        to: Date(timeIntervalSince1970: e / 1000)).day ?? 0
            let label = d < 0 ? "เลย \(-d) วัน" : (d == 0 ? "หมดวันนี้" : "D-\(d)")
            let dot = d <= 0 ? "🔴" : d <= 3 ? "🟠" : d <= 7 ? "🟡" : "🟢"
            return "\(dot) \(label)  \(n)"
        }
        return Entry(date: .now, lines: lines)
    }
}

struct ExpiryWidgetView: View {
    let entry: Entry
    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            Text("ใกล้หมดอายุ").font(.headline)
            if entry.lines.isEmpty { Text("ไม่มีของเร่งด่วน ✅").font(.caption) }
            ForEach(entry.lines, id: \.self) { Text($0).font(.caption).lineLimit(1) }
            Spacer(minLength: 0)
        }.padding()
    }
}

@main
struct ExpiryWidget: Widget {
    var body: some WidgetConfiguration {
        StaticConfiguration(kind: "ExpiryWidget", provider: Provider()) { ExpiryWidgetView(entry: $0) }
            .configurationDisplayName("ของใกล้หมดอายุ")
            .supportedFamilies([.systemSmall, .systemMedium])
    }
}
