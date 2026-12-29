import Cocoa
import SwiftUI

// MARK: - Building blocks

struct VisualEffectBG: NSViewRepresentable {
    func makeNSView(context: Context) -> NSVisualEffectView {
        let v = NSVisualEffectView()
        v.material = .hudWindow
        v.blendingMode = .behindWindow
        v.state = .active
        return v
    }
    func updateNSView(_ v: NSVisualEffectView, context: Context) {}
}

struct Card<Content: View>: View {
    let title: String
    let icon: String
    let tint: Color
    @ViewBuilder var content: Content

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack(spacing: 6) {
                Image(systemName: icon).foregroundColor(tint)
                Text(title.uppercased())
                    .font(.system(size: 11, weight: .bold, design: .rounded))
                    .foregroundColor(.secondary)
                Spacer()
            }
            content
        }
        .padding(12)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(RoundedRectangle(cornerRadius: 14, style: .continuous).fill(Color.primary.opacity(0.05)))
        .overlay(RoundedRectangle(cornerRadius: 14, style: .continuous).stroke(Color.primary.opacity(0.08)))
    }
}

struct BatteryView: View {
    let fraction: Double
    let color: Color
    var body: some View {
        HStack(spacing: 2) {
            ZStack(alignment: .leading) {
                RoundedRectangle(cornerRadius: 8, style: .continuous)
                    .stroke(Color.primary.opacity(0.35), lineWidth: 2)
                GeometryReader { g in
                    RoundedRectangle(cornerRadius: 5, style: .continuous)
                        .fill(color.gradient)
                        .frame(width: max(0, (g.size.width - 8) * fraction))
                        .padding(4)
                }
            }
            RoundedRectangle(cornerRadius: 2).fill(Color.primary.opacity(0.35)).frame(width: 4, height: 14)
        }
    }
}

struct ThinProgress: View {
    let label: String
    let value: Double
    let tint: Color
    var body: some View {
        HStack(spacing: 8) {
            Text(label).font(.system(size: 11, weight: .medium, design: .rounded))
                .foregroundColor(.secondary).frame(width: 38, alignment: .leading)
            GeometryReader { g in
                ZStack(alignment: .leading) {
                    Capsule().fill(Color.primary.opacity(0.08))
                    Capsule().fill(tint).frame(width: g.size.width * value)
                }
            }
            .frame(height: 6)
            Text("\(Int(value * 100))%").font(.system(size: 11, weight: .semibold, design: .rounded).monospacedDigit())
                .foregroundColor(.secondary).frame(width: 34, alignment: .trailing)
        }
    }
}

struct Stat: View {
    let icon: String
    let value: String
    let label: String
    var tint: Color = .primary
    var body: some View {
        VStack(spacing: 3) {
            Image(systemName: icon).font(.system(size: 13)).foregroundColor(tint)
            Text(value).font(.system(size: 15, weight: .bold, design: .rounded).monospacedDigit())
            Text(label).font(.system(size: 10, weight: .medium)).foregroundColor(.secondary)
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 8)
        .background(RoundedRectangle(cornerRadius: 10, style: .continuous).fill(Color.primary.opacity(0.05)))
    }
}

// MARK: - Widgets

struct DayBatteryCard: View {
    @ObservedObject var store = Store.shared
    @ObservedObject var brain = Brain.shared

    var body: some View {
        let s = DayMath.state(now: brain.now, start: store.workStart, end: store.workEnd)
        Card(title: "Day Battery", icon: "battery.75percent", tint: s.color) {
            HStack(spacing: 14) {
                BatteryView(fraction: s.left, color: s.color).frame(width: 90, height: 40)
                VStack(alignment: .leading, spacing: 2) {
                    Text(s.headline).font(.system(size: 20, weight: .heavy, design: .rounded))
                    Text(s.detail).font(.system(size: 11.5)).foregroundColor(.secondary)
                }
            }
            ThinProgress(label: "Week", value: DayMath.fraction(of: .weekOfYear, now: brain.now), tint: .purple.opacity(0.7))
            ThinProgress(label: "Year", value: DayMath.fraction(of: .year, now: brain.now), tint: .pink.opacity(0.7))
        }
    }
}

struct TaskRow: View {
    let task: TaskItem
    let now: Date
    @State private var hover = false

    var body: some View {
        HStack(spacing: 8) {
            Button {
                let wasDone = task.done
                withAnimation(.spring(response: 0.3)) { Store.shared.toggle(task.id) }
                if !wasDone { Brain.shared.celebrate() }
            } label: {
                Image(systemName: task.done ? "checkmark.circle.fill" : "circle")
                    .font(.system(size: 16))
                    .foregroundColor(task.done ? .green : .secondary)
            }
            .buttonStyle(.plain)

            VStack(alignment: .leading, spacing: 1) {
                Text(task.title)
                    .font(.system(size: 13, weight: .medium, design: .rounded))
                    .strikethrough(task.done)
                    .foregroundColor(task.done ? .secondary : .primary)
                    .lineLimit(2)
                if let d = task.due, !task.done {
                    Text(fmtDue(d, now: now))
                        .font(.system(size: 10.5, weight: .semibold))
                        .foregroundColor(d < now ? .red : .orange)
                }
            }
            Spacer()
            if hover {
                Button { withAnimation { Store.shared.delete(task.id) } } label: {
                    Image(systemName: "trash").font(.system(size: 11)).foregroundColor(.secondary)
                }
                .buttonStyle(.plain)
            }
        }
        .padding(.vertical, 3)
        .contentShape(Rectangle())
        .onHover { hover = $0 }
    }
}

struct TasksCard: View {
    @ObservedObject var store = Store.shared
    @ObservedObject var brain = Brain.shared
    @State private var draft = ""
    @FocusState private var focused: Bool

    var body: some View {
        Card(title: "Tasks · \(store.openCount) open", icon: "checklist", tint: .pink) {
            HStack {
                TextField("Add a task. Try “Call Sam in 30m”", text: $draft)
                    .textFieldStyle(.plain)
                    .focused($focused)
                    .onSubmit(add)
                Button(action: add) {
                    Image(systemName: "plus.circle.fill").font(.system(size: 18))
                }
                .buttonStyle(.plain)
                .foregroundColor(.pink)
                .disabled(draft.trimmed.isEmpty)
            }
            .padding(8)
            .background(RoundedRectangle(cornerRadius: 9, style: .continuous).fill(Color.primary.opacity(0.06)))

            if store.tasks.isEmpty {
                Text("Nothing here yet. Mochi is bored 🥱")
                    .font(.system(size: 12)).foregroundColor(.secondary)
            }
            ForEach(store.sortedTasks) { t in
                TaskRow(task: t, now: brain.now)
            }
            if store.tasks.contains(where: { $0.done }) {
                Button("Clear completed") { withAnimation { store.clearDone() } }
                    .buttonStyle(.link).font(.system(size: 11))
            }
        }
        .onReceive(NotificationCenter.default.publisher(for: .nookFocusTask)) { _ in focused = true }
    }

    private func add() {
        let text = draft.trimmed
        guard !text.isEmpty else { return }
        withAnimation(.spring(response: 0.3)) { store.add(text) }
        draft = ""
        if let t = store.tasks.last {
            let when = t.due.map { " I'll remind you \(fmtDue($0, now: Date()))." } ?? ""
            brain.say("Got it! “\(t.title)”.\(when) 📝", for: 5)
        }
    }
}

struct BodyCard: View {
    @ObservedObject var store = Store.shared
    @ObservedObject var brain = Brain.shared

    var body: some View {
        let eyeLeft = brain.eyeInterval - brain.now.timeIntervalSince(brain.lastEyeBreak)
        Card(title: "Body Check", icon: "figure.mind.and.body", tint: .teal) {
            HStack(spacing: 8) {
                Stat(icon: "timer", value: fmtDur(brain.streak), label: "unbroken",
                     tint: brain.streak > 3600 ? .orange : .teal)
                Stat(icon: "eye", value: eyeLeft > 0 ? fmtDur(eyeLeft) : "now", label: "eye break",
                     tint: eyeLeft < 120 ? .orange : .indigo)
                Stat(icon: "drop.fill", value: "\(store.water)/\(store.waterGoal)", label: "water", tint: .blue)
            }
            HStack(spacing: 3) {
                ForEach(0..<store.waterGoal, id: \.self) { i in
                    Image(systemName: i < store.water ? "drop.fill" : "drop")
                        .font(.system(size: 13))
                        .foregroundColor(.blue.opacity(i < store.water ? 0.85 : 0.4))
                }
                Spacer()
                Button { brain.drankWater() } label: { Label("Glass", systemImage: "plus") }
                    .controlSize(.small)
                Button { brain.restedEyes() } label: { Label("Rested", systemImage: "eye") }
                    .controlSize(.small)
            }
            Text("Unbroken = time at the keyboard without a 5‑min break. Mochi nags at 90m.")
                .font(.system(size: 10)).foregroundColor(.secondary)
        }
    }
}

struct DownloadsCard: View {
    @ObservedObject var brain = Brain.shared

    var body: some View {
        let d = brain.downloads
        let pile = min(Double(d.old) / 100, 1)
        Card(title: "Downloads Pile", icon: "tray.full", tint: .brown) {
            if let err = d.error {
                Text(err).font(.system(size: 12)).foregroundColor(.secondary)
            } else if !d.scanned {
                Text("Scanning…").font(.system(size: 12)).foregroundColor(.secondary)
            } else {
                HStack(alignment: .firstTextBaseline, spacing: 6) {
                    Text("\(d.count)").font(.system(size: 22, weight: .heavy, design: .rounded))
                    Text("items · \(ByteCountFormatter.string(fromByteCount: d.bytes, countStyle: .file))")
                        .font(.system(size: 12)).foregroundColor(.secondary)
                    Spacer()
                }
                ThinProgress(label: "Stale", value: pile, tint: pile > 0.6 ? .red : pile > 0.3 ? .orange : .green)
                Text(d.old == 0 ? "Squeaky clean ✨" : "\(d.old) item\(d.old == 1 ? "" : "s") untouched for 30+ days.")
                    .font(.system(size: 11)).foregroundColor(.secondary)
            }
            HStack {
                Button("Open Downloads") {
                    NSWorkspace.shared.open(FileManager.default.urls(for: .downloadsDirectory, in: .userDomainMask)[0])
                }
                .controlSize(.small)
                Button("Rescan") { brain.scanDownloads() }.controlSize(.small)
            }
        }
    }
}

struct SettingsCard: View {
    @ObservedObject var store = Store.shared

    var body: some View {
        Card(title: "Settings", icon: "gearshape", tint: .gray) {
            HStack {
                Text("Work hours").font(.system(size: 12))
                Spacer()
                Stepper("\(store.workStart):00", value: $store.workStart, in: 0...max(0, store.workEnd - 1))
                    .font(.system(size: 12, design: .rounded).monospacedDigit())
                Text("–")
                Stepper("\(store.workEnd):00", value: $store.workEnd, in: (store.workStart + 1)...24)
                    .font(.system(size: 12, design: .rounded).monospacedDigit())
            }
            Toggle("Mochi talks out loud", isOn: $store.voice).font(.system(size: 12))
            HStack {
                Button("Hide Mochi") { AppDelegate.shared.setMochiVisible(false) }.controlSize(.small)
                Spacer()
                Button("Quit Nook") { NSApp.terminate(nil) }.controlSize(.small)
            }
        }
    }
}

// MARK: - Dashboard

struct Dashboard: View {
    @ObservedObject var brain = Brain.shared

    var body: some View {
        VStack(spacing: 0) {
            HStack(spacing: 10) {
                MochiCharacter(mood: brain.mood, t: 0, gaze: .zero)
                    .scaleEffect(0.38)
                    .frame(width: 46, height: 46)
                VStack(alignment: .leading, spacing: 1) {
                    Text("Nook").font(.system(size: 22, weight: .heavy, design: .rounded))
                    Text(brain.mood.line).font(.system(size: 11)).foregroundColor(.secondary)
                }
                Spacer()
                Text(brain.now, style: .time)
                    .font(.system(size: 13, weight: .semibold, design: .rounded))
                    .foregroundColor(.secondary)
            }
            .padding(.horizontal, 16)
            .padding(.top, 30)
            .padding(.bottom, 8)

            ScrollView {
                VStack(spacing: 10) {
                    TasksCard()
                    DayBatteryCard()
                    BodyCard()
                    DownloadsCard()
                    SettingsCard()
                }
                .padding(.horizontal, 14)
                .padding(.bottom, 14)
            }
        }
        .frame(minWidth: 360, minHeight: 500)
        .background(VisualEffectBG().ignoresSafeArea())
    }
}
