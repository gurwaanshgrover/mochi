import Cocoa
import SwiftUI
import AVFoundation

// MARK: - Models

struct TaskItem: Codable, Identifiable, Equatable {
    var id = UUID()
    var title: String
    var due: Date?
    var done = false
    var created = Date()
    var nagged = false
}

enum Mood: String {
    case happy, focused, sleepy, worried, excited, thirsty

    var line: String {
        switch self {
        case .happy:   return "Mochi is feeling happy"
        case .focused: return "Mochi is in the zone with you"
        case .sleepy:  return "Mochi is dozing… 💤"
        case .worried: return "Mochi is worried: something's overdue"
        case .excited: return "Mochi is thrilled!"
        case .thirsty: return "Mochi is thirsty. Drink some water?"
        }
    }
}

struct DownloadsInfo {
    var count = 0
    var bytes: Int64 = 0
    var old = 0
    var scanned = false
    var error: String?
}

extension Notification.Name {
    static let nookFocusTask = Notification.Name("nookFocusTask")
}

// MARK: - Helpers

func fmtDur(_ secs: TimeInterval) -> String {
    let s = max(0, Int(secs))
    let h = s / 3600, m = (s % 3600) / 60
    if h > 0 { return String(format: "%dh %02dm", h, m) }
    if m > 0 { return "\(m)m" }
    return "\(s)s"
}

func fmtDue(_ d: Date, now: Date) -> String {
    let diff = d.timeIntervalSince(now)
    if diff < 0 { return "overdue \(fmtDur(-diff))" }
    if diff < 3600 { return "in \(fmtDur(diff))" }
    let f = DateFormatter()
    f.dateFormat = Calendar.current.isDate(d, inSameDayAs: now) ? "h:mm a" : "EEE h:mm a"
    return f.string(from: d)
}

extension String {
    var trimmed: String { trimmingCharacters(in: .whitespacesAndNewlines) }
}

extension Color {
    init(hex: UInt32, alpha: Double = 1) {
        self.init(.sRGB,
                  red: Double((hex >> 16) & 0xFF) / 255,
                  green: Double((hex >> 8) & 0xFF) / 255,
                  blue: Double(hex & 0xFF) / 255,
                  opacity: alpha)
    }
}

/// Parses "Call Sam in 30m", "Standup at 10:30", "Gym at 6pm" into a title + due date.
enum TaskParser {
    static func parse(_ raw: String, now: Date = Date()) -> (String, Date?) {
        var text = raw.trimmed
        var due: Date?

        if let (match, groups) = firstMatch(#"\s+in\s+(\d+)\s*(m|min|mins|minutes?|h|hr|hrs|hours?)\b"#, text) {
            let n = Double(groups[0]) ?? 0
            let isHour = groups[1].lowercased().hasPrefix("h")
            due = now.addingTimeInterval(n * (isHour ? 3600 : 60))
            text.removeSubrange(match)
        } else if let (match, groups) = firstMatch(#"\s+at\s+(\d{1,2})(?::(\d{2}))?\s*(am|pm)?\b"#, text) {
            var h = Int(groups[0]) ?? 0
            let m = Int(groups[1]) ?? 0
            let ap = groups[2].lowercased()
            if ap == "pm" && h < 12 { h += 12 }
            if ap == "am" && h == 12 { h = 0 }
            if h < 24, m < 60,
               var d = Calendar.current.date(bySettingHour: h, minute: m, second: 0, of: now) {
                if d < now { d = Calendar.current.date(byAdding: .day, value: 1, to: d) ?? d }
                due = d
                text.removeSubrange(match)
            }
        }
        return (text.trimmed.isEmpty ? raw.trimmed : text.trimmed, due)
    }

    private static func firstMatch(_ pattern: String, _ s: String) -> (Range<String.Index>, [String])? {
        guard let re = try? NSRegularExpression(pattern: pattern, options: .caseInsensitive),
              let m = re.firstMatch(in: s, range: NSRange(s.startIndex..., in: s)),
              let whole = Range(m.range, in: s) else { return nil }
        var groups: [String] = []
        for i in 1..<m.numberOfRanges {
            if let r = Range(m.range(at: i), in: s) { groups.append(String(s[r])) } else { groups.append("") }
        }
        return (whole, groups)
    }
}

// MARK: - Store (persisted state)

final class Store: ObservableObject {
    static let shared = Store()

    @Published var tasks: [TaskItem] = [] { didSet { saveTasks() } }
    @Published var water: Int { didSet { UserDefaults.standard.set(water, forKey: Store.dayKey("water")) } }
    @Published var workStart: Int { didSet { UserDefaults.standard.set(workStart, forKey: "workStart") } }
    @Published var workEnd: Int { didSet { UserDefaults.standard.set(workEnd, forKey: "workEnd") } }
    @Published var voice: Bool { didSet { UserDefaults.standard.set(voice, forKey: "voice") } }
    let waterGoal = 8

    private var dayStamp: String
    private let fileURL: URL

    init() {
        let d = UserDefaults.standard
        let dir = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask)[0]
            .appendingPathComponent("Nook", isDirectory: true)
        try? FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        fileURL = dir.appendingPathComponent("tasks.json")
        workStart = (d.object(forKey: "workStart") as? Int) ?? 9
        workEnd = (d.object(forKey: "workEnd") as? Int) ?? 18
        voice = d.bool(forKey: "voice")
        dayStamp = Store.today()
        water = d.integer(forKey: Store.dayKey("water"))
        if let data = try? Data(contentsOf: fileURL),
           let t = try? JSONDecoder().decode([TaskItem].self, from: data) {
            tasks = t
        }
    }

    static func today() -> String {
        let f = DateFormatter()
        f.dateFormat = "yyyy-MM-dd"
        return f.string(from: Date())
    }
    static func dayKey(_ k: String) -> String { "\(k)-\(today())" }

    func rollDay() {
        let t = Store.today()
        if t != dayStamp { dayStamp = t; water = 0 }
    }

    private func saveTasks() {
        let enc = JSONEncoder()
        enc.outputFormatting = .prettyPrinted
        if let data = try? enc.encode(tasks) { try? data.write(to: fileURL, options: .atomic) }
    }

    var openTasks: [TaskItem] {
        tasks.filter { !$0.done }.sorted {
            switch ($0.due, $1.due) {
            case let (a?, b?): return a < b
            case (_?, nil): return true
            case (nil, _?): return false
            default: return $0.created < $1.created
            }
        }
    }
    var sortedTasks: [TaskItem] { openTasks + tasks.filter { $0.done } }
    var openCount: Int { tasks.filter { !$0.done }.count }

    func add(_ raw: String) {
        let (title, due) = TaskParser.parse(raw)
        guard !title.isEmpty else { return }
        tasks.append(TaskItem(title: title, due: due))
    }
    func toggle(_ id: UUID) {
        guard let i = tasks.firstIndex(where: { $0.id == id }) else { return }
        tasks[i].done.toggle()
    }
    func delete(_ id: UUID) { tasks.removeAll { $0.id == id } }
    func clearDone() { tasks.removeAll { $0.done } }
    func markNagged(_ id: UUID) {
        if let i = tasks.firstIndex(where: { $0.id == id }) { tasks[i].nagged = true }
    }
}

// MARK: - Brain (Mochi's personality + timers)

final class Brain: ObservableObject {
    static let shared = Brain()
    let store = Store.shared

    @Published var mood: Mood = .happy
    @Published var bubble: String?
    @Published var now = Date()
    @Published var activeSince = Date()
    @Published var idleSeconds: Double = 0
    @Published var lastEyeBreak = Date()
    @Published var lastWater = Date()
    @Published var downloads = DownloadsInfo()

    private var forcedMood: Mood?
    private var forcedUntil = Date.distantPast
    private var hideWork: DispatchWorkItem?
    private var lastChatter = Date()
    private var lastStretchNag = Date()
    private var wrapUpDay = ""
    private var lastDownloadScan = Date.distantPast
    private var timer: Timer?
    private let synth = AVSpeechSynthesizer()

    let eyeInterval: TimeInterval = 20 * 60
    let waterInterval: TimeInterval = 60 * 60

    func start() {
        let t = Timer(timeInterval: 1, repeats: true) { [weak self] _ in self?.tick() }
        RunLoop.main.add(t, forMode: .common)
        timer = t
        tick()
        DispatchQueue.main.asyncAfter(deadline: .now() + 1.2) { [weak self] in self?.greet() }
    }

    // MARK: tick

    func tick() {
        now = Date()
        store.rollDay()
        let anyInput = CGEventType(rawValue: ~0)!
        idleSeconds = CGEventSource.secondsSinceLastEventType(.combinedSessionState, eventType: anyInput)

        // Being away for 5+ minutes counts as a real break.
        if idleSeconds > 300 {
            activeSince = now
            lastEyeBreak = now
        }
        if now.timeIntervalSince(lastDownloadScan) > 300 { scanDownloads() }

        evaluate()
        updateMood()
    }

    var streak: TimeInterval { now.timeIntervalSince(activeSince) }

    private func evaluate() {
        // 1. Due tasks always take priority.
        if let t = store.openTasks.first(where: { !$0.nagged && ($0.due ?? .distantFuture) <= now }) {
            store.markNagged(t.id)
            say("⏰ “\(t.title)” is due now!", mood: .worried, for: 14)
            return
        }
        guard bubble == nil, idleSeconds < 60 else { return }

        // 2. 20-20-20 eye rule.
        if now.timeIntervalSince(lastEyeBreak) >= eyeInterval {
            lastEyeBreak = now
            say("👀 Eye break! Look at something 20 feet away for 20 seconds.", for: 20)
            return
        }
        // 3. Water.
        if now.timeIntervalSince(lastWater) >= waterInterval {
            lastWater = now
            say("💧 Sip some water? You're at \(store.water)/\(store.waterGoal) glasses today.", mood: .thirsty, for: 12)
            return
        }
        // 4. Long unbroken streak.
        if streak >= 90 * 60, now.timeIntervalSince(lastStretchNag) >= 30 * 60 {
            lastStretchNag = now
            say("🧘 \(fmtDur(streak)) without a break. Stand up and stretch with me!", for: 12)
            return
        }
        // 5. Wrap-up reminder 30 min before the day ends.
        let today = Store.today()
        if wrapUpDay != today,
           let end = Calendar.current.date(bySettingHour: store.workEnd, minute: 0, second: 0, of: now) {
            let left = end.timeIntervalSince(now)
            if left > 0 && left <= 30 * 60 {
                wrapUpDay = today
                let n = store.openCount
                say(n == 0 ? "🌇 30 minutes left and your list is clear. Legend." :
                             "🌇 30 min left in your day. \(n) task\(n == 1 ? "" : "s") still open. Pick one to close?", for: 14)
                return
            }
        }
        // 6. Idle chatter every ~25 min.
        if now.timeIntervalSince(lastChatter) >= 25 * 60 {
            lastChatter = now
            if let line = chatter() { say(line) }
        }
    }

    private func updateMood() {
        let new: Mood
        let hour = Calendar.current.component(.hour, from: now)
        if forcedUntil > now, let f = forcedMood {
            new = f
        } else if store.openTasks.contains(where: { ($0.due ?? .distantFuture) < now }) {
            new = .worried
        } else if idleSeconds > 300 || hour < store.workStart - 1 || hour >= store.workEnd + 2 {
            new = .sleepy
        } else if now.timeIntervalSince(lastWater) > 50 * 60 {
            new = .thirsty
        } else if streak > 45 * 60 {
            new = .focused
        } else {
            new = .happy
        }
        if new != mood { withAnimation(.easeInOut(duration: 0.4)) { mood = new } }
    }

    // MARK: speech

    func say(_ text: String, mood m: Mood? = nil, for secs: Double = 9) {
        withAnimation(.spring(response: 0.35, dampingFraction: 0.7)) { bubble = text }
        if let m { forcedMood = m; forcedUntil = Date().addingTimeInterval(min(secs, 6)); updateMood() }
        if store.voice { speak(text) }
        hideWork?.cancel()
        let w = DispatchWorkItem { [weak self] in
            withAnimation(.easeOut(duration: 0.25)) { self?.bubble = nil }
        }
        hideWork = w
        DispatchQueue.main.asyncAfter(deadline: .now() + secs, execute: w)
    }

    func dismissBubble() {
        hideWork?.cancel()
        withAnimation(.easeOut(duration: 0.2)) { bubble = nil }
    }

    private func speak(_ text: String) {
        let clean = String(String.UnicodeScalarView(text.unicodeScalars.filter {
            !($0.properties.isEmojiPresentation || ($0.properties.isEmoji && $0.value > 0x238C))
        }))
        synth.stopSpeaking(at: .immediate)
        let u = AVSpeechUtterance(string: clean)
        u.pitchMultiplier = 1.35
        u.rate = 0.5
        synth.speak(u)
    }

    func greet() {
        let hour = Calendar.current.component(.hour, from: now)
        let hi = hour < 12 ? "Good morning" : hour < 17 ? "Good afternoon" : "Good evening"
        let open = store.openTasks
        if let first = open.first {
            say("\(hi)! I'm Mochi 🍡 You have \(open.count) task\(open.count == 1 ? "" : "s"). First up: “\(first.title)”.", for: 10)
        } else {
            say("\(hi)! I'm Mochi 🍡 Click me to add today's tasks.", for: 10)
        }
    }

    func chatter() -> String? {
        let open = store.openTasks
        var lines: [String] = []
        if let next = open.first {
            let when = next.due.map { " (\(fmtDue($0, now: now)))" } ?? ""
            lines.append("Next up: “\(next.title)”\(when)")
        }
        if open.count >= 5 { lines.append("\(open.count) tasks open… maybe just pick one? 🍡") }
        if downloads.old > 40 { lines.append("Psst: \(downloads.old) things in Downloads are over a month old 👀") }
        if open.isEmpty {
            lines.append(["Nothing on the list. Inbox zero vibes ✨",
                          "I'm just vibing here 🌱",
                          "Got anything for me to remember? Click me!"].randomElement()!)
        }
        let day = DayMath.state(now: now, start: store.workStart, end: store.workEnd)
        if day.inProgress { lines.append("Day battery at \(Int(day.left * 100))% 🔋") }
        return lines.randomElement()
    }

    func celebrate() {
        let n = store.openCount
        let msg = n == 0
            ? ["ALL DONE!! You're unstoppable 🎉", "List cleared! Mochi is so proud 🥹"].randomElement()!
            : ["Yay! \(n) to go 💪", "Nice one! ✨ \(n) left", "Boom. Done. 🎉 \(n) more"].randomElement()!
        say(msg, mood: .excited, for: 5)
    }

    func drankWater() {
        if store.water < 20 { store.water += 1 }
        lastWater = Date()
        if store.water == store.waterGoal { say("💧 Water goal hit! Hydrated legend.", mood: .excited, for: 5) }
        updateMood()
    }

    func restedEyes() {
        lastEyeBreak = Date()
        say("😌 Ahh, fresh eyes.", mood: .happy, for: 3)
    }

    // MARK: downloads

    func scanDownloads() {
        lastDownloadScan = Date()
        DispatchQueue.global(qos: .utility).async {
            var info = DownloadsInfo()
            let url = FileManager.default.urls(for: .downloadsDirectory, in: .userDomainMask)[0]
            let keys: [URLResourceKey] = [.fileSizeKey, .contentModificationDateKey]
            do {
                let items = try FileManager.default.contentsOfDirectory(
                    at: url, includingPropertiesForKeys: keys, options: [.skipsHiddenFiles])
                let cutoff = Date().addingTimeInterval(-30 * 86400)
                for i in items {
                    let v = try? i.resourceValues(forKeys: Set(keys))
                    info.count += 1
                    info.bytes += Int64(v?.fileSize ?? 0)
                    if let m = v?.contentModificationDate, m < cutoff { info.old += 1 }
                }
                info.scanned = true
            } catch {
                info.error = "Mochi can't peek at Downloads (permission needed)."
            }
            DispatchQueue.main.async { self.downloads = info }
        }
    }
}

// MARK: - Day math

struct DayState {
    var left: Double
    var headline: String
    var detail: String
    var color: Color
    var inProgress: Bool
}

enum DayMath {
    static func state(now: Date, start: Int, end: Int) -> DayState {
        let cal = Calendar.current
        let s = cal.date(bySettingHour: start, minute: 0, second: 0, of: now) ?? now
        let e = end >= 24
            ? cal.date(byAdding: .day, value: 1, to: cal.startOfDay(for: now)) ?? now
            : cal.date(bySettingHour: end, minute: 0, second: 0, of: now) ?? now
        if now < s {
            return DayState(left: 1, headline: "Charging ⚡", detail: "Workday starts in \(fmtDur(s.timeIntervalSince(now)))",
                            color: .green, inProgress: false)
        }
        if now >= e {
            return DayState(left: 0, headline: "Empty 🌙", detail: "Workday's over. Go recharge.",
                            color: .gray, inProgress: false)
        }
        let total = e.timeIntervalSince(s), rem = e.timeIntervalSince(now)
        let f = rem / total
        let blocks = Int(rem / (50 * 60))
        let color: Color = f > 0.5 ? .green : f > 0.2 ? .orange : .red
        return DayState(left: f, headline: "\(Int(f * 100))% left",
                        detail: "\(fmtDur(rem)) to go · ≈\(blocks) focus block\(blocks == 1 ? "" : "s")",
                        color: color, inProgress: true)
    }

    static func fraction(of comp: Calendar.Component, now: Date) -> Double {
        guard let iv = Calendar.current.dateInterval(of: comp, for: now) else { return 0 }
        return now.timeIntervalSince(iv.start) / iv.duration
    }
}
