"""Снимок экрана часов для карточки «автосмена города».

Берёт настоящий SwiftUI-экран из app/ios и рисует его на Mac без симулятора:
фиксирует время, остальная вёрстка — как в приложении. Времена — ДУМК, 27.12.2026.
"""
import os, re, subprocess, tempfile
ROOT = '/Users/Dom/Джадуаль'
ios = f'{ROOT}/app/ios'
model = open(f'{ios}/DauamWatchShared/DauamWatchSnapshot.swift').read()
watch = open(f'{ios}/DauamWatchApp/DauamWatchViews.swift').read()


def cut(src, a, b):
    return src[src.index(a):src.index(b)]


def fixed(src):
    src = re.sub(r'Text\((\w+)\.date, style: \.timer\)', r'Text(fixedCountdown(\1.date))', src)
    return re.sub(r'TimelineView\(\.periodic\(from: \.now, by: \d+\)\) \{ context in', 'Fixed { context in', src)


h = cut(watch, 'private extension Color', 'struct DauamWatchRootView') + cut(watch, 'private struct DauamWatchNextView', 'private struct DauamWatchScheduleView').replace(
    'DauamWatchBackground(snapshot: snapshot)\n', 'Color.clear\n')  # фон один, на весь экран

MAIN = '''
import AppKit
import SwiftUI
nonisolated(unsafe) var clock = Date()
struct Ctx { let date: Date }
struct Fixed<C: View>: View {
  @ViewBuilder let content: (Ctx) -> C
  var body: some View { content(Ctx(date: clock)) }
}
func fixedCountdown(_ d: Date) -> String {
  let s = Int(abs(d.timeIntervalSince(clock)))
  return s >= 3600 ? String(format: "%d:%02d:%02d", s / 3600, s / 60 % 60, s % 60) : String(format: "%d:%02d", s / 60, s % 60)
}
typealias DauamSnapshot = DauamWatchSnapshot
func at(_ t: String) -> Date {
  let p = t.split(separator: ":").map { Int($0)! }
  return Calendar.current.date(from: DateComponents(year: 2026, month: 12, day: 27, hour: p[0], minute: p[1], second: p.count > 2 ? p[2] : 0))!
}
func snap(_ lang: String, _ city: String, _ times: [String]) -> DauamSnapshot {
  let ids = ["fajr", "sunrise", "dhuhr", "asr", "maghrib", "isha"]
  let names = lang == "kz" ? ["Таң", "Күн", "Бесін", "Екінті", "Ақшам", "Құптан"] : ["Фаджр", "Восход", "Зухр", "Аср", "Магриб", "Иша"]
  return .init(schemaVersion: 2, generatedAt: at("00:01").timeIntervalSince1970, language: lang, city: city,
    dateLabel: lang == "kz" ? "27 желтоқсан" : "27 декабря",
    prayers: (0..<6).map { .init(id: ids[$0], title: names[$0], time: times[$0], timestamp: at(times[$0]).timeIntervalSince1970, isTomorrow: false) },
    tasks: [], taskDone: 0, taskTotal: 0, lat: nil, lng: nil)
}
@MainActor func save(_ v: some View, _ name: String, _ scale: CGFloat) {
  let r = ImageRenderer(content: v); r.scale = scale
  let rep = NSBitmapImageRep(cgImage: r.cgImage!)
  try! rep.representation(using: .png, properties: [:])!.write(to: URL(fileURLWithPath: CommandLine.arguments[1] + "/" + name))
}
@main struct Main {
  @MainActor static func main() {
    for (lang, dir) in [("ru", "raw2"), ("kz", "raw2kz")] {
      let b = snap(lang, "Астана", ["06:35", "08:13", "12:20", "14:32", "16:18", "17:56"])
      clock = at("15:49:48")
      // безопасные поля как на часах: сверху строка времени, снизу скругление
      save(DauamWatchNextView(snapshot: b).frame(width: 196, height: 194)
        .padding(.top, 38).padding(.bottom, 16).padding(.horizontal, 6)
        .overlay(alignment: .topTrailing) {
          Text("15:49").font(.system(size: 17, weight: .medium, design: .rounded)).foregroundStyle(.white)
            .padding(.top, 14).padding(.trailing, 26)
        }
        .background(DauamWatchBackground(snapshot: b)), dir + "/travel-watch.png", 4)
    }
  }
}
'''
with tempfile.TemporaryDirectory() as t:
    open(f'{t}/a.swift', 'w').write(model + '\n' + fixed(h) + MAIN)
    subprocess.run(['xcrun', 'swiftc', '-parse-as-library', f'{t}/a.swift', '-o', f'{t}/r'], check=True)
    subprocess.run([f'{t}/r', f'{ROOT}/app/tmp/store'], check=True)
