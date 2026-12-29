import Cocoa
import SwiftUI

private let ink = Color(hex: 0x3A2A30)

// MARK: - Shapes

struct BlobShape: Shape {
    func path(in r: CGRect) -> Path {
        let w = r.width, h = r.height
        var p = Path()
        p.move(to: CGPoint(x: r.minX + w * 0.5, y: r.minY))
        p.addCurve(to: CGPoint(x: r.maxX, y: r.minY + h * 0.70),
                   control1: CGPoint(x: r.minX + w * 0.90, y: r.minY),
                   control2: CGPoint(x: r.maxX, y: r.minY + h * 0.32))
        p.addCurve(to: CGPoint(x: r.minX + w * 0.5, y: r.maxY),
                   control1: CGPoint(x: r.maxX, y: r.maxY - h * 0.02),
                   control2: CGPoint(x: r.minX + w * 0.82, y: r.maxY))
        p.addCurve(to: CGPoint(x: r.minX, y: r.minY + h * 0.70),
                   control1: CGPoint(x: r.minX + w * 0.18, y: r.maxY),
                   control2: CGPoint(x: r.minX, y: r.maxY - h * 0.02))
        p.addCurve(to: CGPoint(x: r.minX + w * 0.5, y: r.minY),
                   control1: CGPoint(x: r.minX, y: r.minY + h * 0.32),
                   control2: CGPoint(x: r.minX + w * 0.10, y: r.minY))
        p.closeSubpath()
        return p
    }
}

struct ArcUp: Shape {   // ^ shape (happy closed eyes)
    func path(in r: CGRect) -> Path {
        var p = Path()
        p.move(to: CGPoint(x: r.minX, y: r.maxY))
        p.addQuadCurve(to: CGPoint(x: r.maxX, y: r.maxY), control: CGPoint(x: r.midX, y: r.minY - r.height * 0.6))
        return p
    }
}

struct ArcDown: Shape { // smile
    func path(in r: CGRect) -> Path {
        var p = Path()
        p.move(to: CGPoint(x: r.minX, y: r.minY))
        p.addQuadCurve(to: CGPoint(x: r.maxX, y: r.minY), control: CGPoint(x: r.midX, y: r.maxY + r.height * 0.6))
        return p
    }
}

struct Wobble: Shape {  // worried mouth
    func path(in r: CGRect) -> Path {
        var p = Path()
        p.move(to: CGPoint(x: r.minX, y: r.midY))
        p.addQuadCurve(to: CGPoint(x: r.midX, y: r.midY), control: CGPoint(x: r.minX + r.width * 0.25, y: r.minY))
        p.addQuadCurve(to: CGPoint(x: r.maxX, y: r.midY), control: CGPoint(x: r.minX + r.width * 0.75, y: r.maxY))
        return p
    }
}

struct Triangle: Shape {
    func path(in r: CGRect) -> Path {
        var p = Path()
        p.move(to: CGPoint(x: r.minX, y: r.minY))
        p.addLine(to: CGPoint(x: r.maxX, y: r.minY))
        p.addLine(to: CGPoint(x: r.midX, y: r.maxY))
        p.closeSubpath()
        return p
    }
}

// MARK: - Character parts

struct Sprout: View {
    var body: some View {
        ZStack(alignment: .bottom) {
            Capsule().fill(Color(hex: 0x5E9E5A)).frame(width: 2.5, height: 12)
            Ellipse().fill(Color(hex: 0x7FCB76)).frame(width: 15, height: 8)
                .rotationEffect(.degrees(-28)).offset(x: -7, y: -9)
            Ellipse().fill(Color(hex: 0x95D98B)).frame(width: 15, height: 8)
                .rotationEffect(.degrees(28)).offset(x: 7, y: -9)
        }
        .frame(width: 32, height: 22)
    }
}

struct Eye: View {
    let mood: Mood
    let blink: Bool
    let gaze: CGSize

    var body: some View {
        switch mood {
        case .sleepy:
            Capsule().fill(ink).frame(width: 12, height: 2.5)
        case .excited:
            ArcUp().stroke(ink, style: StrokeStyle(lineWidth: 2.6, lineCap: .round)).frame(width: 12, height: 6)
        default:
            let h: CGFloat = blink ? 1.8 : (mood == .focused ? 10 : mood == .worried ? 13 : 15)
            ZStack {
                Ellipse().fill(ink).frame(width: 11, height: h)
                Circle().fill(Color.white).frame(width: 4, height: 4)
                    .offset(x: -2, y: -3)
                    .opacity(blink ? 0 : 1)
            }
            .offset(gaze)
        }
    }
}

struct Mouth: View {
    let mood: Mood
    var body: some View {
        switch mood {
        case .sleepy:
            Ellipse().stroke(ink, lineWidth: 2).frame(width: 6, height: 5)
        case .worried:
            Wobble().stroke(ink, style: StrokeStyle(lineWidth: 2, lineCap: .round)).frame(width: 14, height: 5)
        case .excited:
            ZStack {
                ArcDown().fill(ink).frame(width: 16, height: 7)
                Ellipse().fill(Color(hex: 0xFF6F91)).frame(width: 7, height: 4).offset(y: 4)
            }
            .clipShape(Rectangle().offset(y: 0))
        case .thirsty:
            Ellipse().fill(ink).frame(width: 7, height: 6)
        case .focused:
            Capsule().fill(ink).frame(width: 9, height: 2.2)
        case .happy:
            ArcDown().stroke(ink, style: StrokeStyle(lineWidth: 2.2, lineCap: .round)).frame(width: 14, height: 6)
        }
    }
}

// MARK: - Mochi

struct MochiCharacter: View {
    let mood: Mood
    let t: Double
    let gaze: CGSize

    var palette: [Color] {
        switch mood {
        case .happy:   return [Color(hex: 0xFFE7D6), Color(hex: 0xFFB4A2)]
        case .focused: return [Color(hex: 0xDDF7E7), Color(hex: 0x95D8B3)]
        case .sleepy:  return [Color(hex: 0xEAE2F8), Color(hex: 0xB6A3E0)]
        case .worried: return [Color(hex: 0xFFF3CC), Color(hex: 0xFFC285)]
        case .excited: return [Color(hex: 0xFFDCEA), Color(hex: 0xFF8DB7)]
        case .thirsty: return [Color(hex: 0xE0F2FF), Color(hex: 0x98C8F0)]
        }
    }

    var body: some View {
        let speed: Double = mood == .excited ? 9 : mood == .sleepy ? 1.4 : 2.8
        let s = sin(t * speed)
        let hop = mood == .excited ? abs(sin(t * speed * 0.5)) * 12 : 0
        let blink = t.truncatingRemainder(dividingBy: 4.3) < 0.13
        let wiggle = mood == .worried ? sin(t * 16) * 2.2 : 0

        ZStack(alignment: .bottom) {
            // ground shadow (doesn't hop)
            Ellipse().fill(Color.black.opacity(0.16 - hop * 0.006))
                .frame(width: 78 - hop * 1.5, height: 10).blur(radius: 2.5)

            ZStack {
                Sprout()
                    .rotationEffect(.degrees(sin(t * 2.1) * 9), anchor: .bottom)
                    .offset(y: -44)

                BlobShape()
                    .fill(LinearGradient(colors: palette, startPoint: .top, endPoint: .bottom))
                    .overlay(BlobShape().stroke(Color.white.opacity(0.55), lineWidth: 1))
                    .frame(width: 104, height: 86)
                    .shadow(color: palette[1].opacity(0.6), radius: 6, y: 3)
                    .offset(y: 7)

                Ellipse().fill(Color.white.opacity(0.6))
                    .frame(width: 24, height: 10)
                    .rotationEffect(.degrees(-22))
                    .offset(x: -26, y: -16)

                HStack(spacing: 26) {
                    Eye(mood: mood, blink: blink, gaze: gaze)
                    Eye(mood: mood, blink: blink, gaze: gaze)
                }
                .frame(height: 16)
                .offset(y: 4)

                HStack(spacing: 52) {
                    Ellipse().fill(Color(hex: 0xFF8FA3).opacity(0.55)).frame(width: 14, height: 8)
                    Ellipse().fill(Color(hex: 0xFF8FA3).opacity(0.55)).frame(width: 14, height: 8)
                }
                .offset(y: 16)

                Mouth(mood: mood).offset(y: 21)

                extras
            }
            .frame(width: 112, height: 104)
            .scaleEffect(x: 1 + s * 0.035, y: 1 - s * 0.035, anchor: .bottom)
            .rotationEffect(.degrees(wiggle), anchor: .bottom)
            .offset(y: -4 - hop)
        }
        .frame(width: 120, height: 116)
    }

    @ViewBuilder var extras: some View {
        switch mood {
        case .sleepy:
            Text("z Z")
                .font(.system(size: 13, weight: .heavy, design: .rounded))
                .foregroundColor(Color(hex: 0x8A79C9))
                .opacity(0.5 + 0.5 * sin(t * 1.5))
                .offset(x: 46, y: -38 - CGFloat(sin(t * 1.5) * 3))
        case .worried:
            Image(systemName: "drop.fill")
                .font(.system(size: 11))
                .foregroundColor(Color(hex: 0x6EB7FF))
                .offset(x: 40, y: -20 + CGFloat((t * 8).truncatingRemainder(dividingBy: 8)))
        case .excited:
            Image(systemName: "sparkles").font(.system(size: 15, weight: .bold))
                .foregroundColor(.yellow).offset(x: -52, y: -30)
                .scaleEffect(0.8 + 0.3 * abs(sin(t * 5)))
            Image(systemName: "sparkle").font(.system(size: 11, weight: .bold))
                .foregroundColor(.orange).offset(x: 52, y: -36)
                .scaleEffect(0.8 + 0.3 * abs(cos(t * 5)))
        case .thirsty:
            Image(systemName: "drop.fill")
                .font(.system(size: 14))
                .foregroundColor(Color(hex: 0x4FA3F7))
                .offset(x: 46, y: -36 + CGFloat(sin(t * 3) * 3))
        case .focused:
            Image(systemName: "bolt.fill")
                .font(.system(size: 11))
                .foregroundColor(Color(hex: 0x3FAE7A))
                .offset(x: 46, y: -34)
                .opacity(0.6 + 0.4 * sin(t * 2))
        case .happy:
            EmptyView()
        }
    }
}

// MARK: - Speech bubble

struct SpeechBubble: View {
    let text: String
    var body: some View {
        VStack(spacing: 0) {
            Text(text)
                .font(.system(size: 12.5, weight: .medium, design: .rounded))
                .foregroundColor(ink)
                .multilineTextAlignment(.center)
                .lineLimit(5)
                .fixedSize(horizontal: false, vertical: true)
                .padding(.horizontal, 12)
                .padding(.vertical, 8)
                .background(RoundedRectangle(cornerRadius: 14, style: .continuous).fill(Color.white))
            Triangle().fill(Color.white).frame(width: 14, height: 8)
        }
        .frame(maxWidth: 236)
        .shadow(color: .black.opacity(0.2), radius: 6, y: 3)
    }
}

// MARK: - Floating desktop widget

struct MochiWidget: View {
    @ObservedObject var brain = Brain.shared
    @State private var dragOrigin: NSPoint?
    @State private var dragMouse: NSPoint = .zero

    var body: some View {
        VStack(spacing: 0) {
            ZStack(alignment: .bottom) {
                if let b = brain.bubble {
                    SpeechBubble(text: b)
                        .onTapGesture { brain.dismissBubble() }
                        .transition(.scale(scale: 0.5, anchor: .bottom).combined(with: .opacity))
                }
            }
            .frame(width: 250, height: 100, alignment: .bottom)

            TimelineView(.periodic(from: .now, by: 1.0 / 15)) { ctx in
                MochiCharacter(mood: brain.mood,
                               t: ctx.date.timeIntervalSinceReferenceDate,
                               gaze: gazeOffset())
            }
            .frame(width: 120, height: 116)
            .contentShape(Rectangle())
            .gesture(drag)
            .contextMenu {
                Button("Open Nook") { AppDelegate.shared.toggleDashboard() }
                Button("What's next, Mochi?") { if let l = brain.chatter() { brain.say(l) } }
                Divider()
                Button("Hide Mochi") { AppDelegate.shared.setMochiVisible(false) }
                Button("Quit Nook") { NSApp.terminate(nil) }
            }
        }
        .frame(width: 250, height: 216)
    }

    private var drag: some Gesture {
        DragGesture(minimumDistance: 0, coordinateSpace: .global)
            .onChanged { _ in
                guard let win = AppDelegate.shared.mochiWindow else { return }
                let m = NSEvent.mouseLocation
                if dragOrigin == nil { dragOrigin = win.frame.origin; dragMouse = m }
                if let o = dragOrigin {
                    win.setFrameOrigin(NSPoint(x: o.x + m.x - dragMouse.x, y: o.y + m.y - dragMouse.y))
                }
            }
            .onEnded { _ in
                let m = NSEvent.mouseLocation
                let moved = hypot(m.x - dragMouse.x, m.y - dragMouse.y)
                dragOrigin = nil
                if moved < 4 {
                    AppDelegate.shared.toggleDashboard()
                } else {
                    AppDelegate.shared.saveMochiPosition()
                }
            }
    }

    private func gazeOffset() -> CGSize {
        guard let w = AppDelegate.shared?.mochiWindow else { return .zero }
        let m = NSEvent.mouseLocation
        let f = w.frame
        let dx = m.x - f.midX, dy = m.y - (f.minY + 60)
        let d = max(hypot(dx, dy), 1)
        let mag = min(d / 160, 1) * 3.5
        return CGSize(width: dx / d * mag, height: -dy / d * mag)
    }
}
