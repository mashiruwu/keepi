import SwiftUI

// All artwork is drawn in code with token colours, so it adapts to dark mode,
// increased contrast and any size. Decorative art is hidden from VoiceOver.

// MARK: - Mascot

enum FrogMood {
    case greeting
    case thinking
    case celebrating
    case calm
}

/// Keepi's frog, drawn on a 220×220 board.
struct FrogMascot: View {
    var mood: FrogMood = .calm
    var animated: Bool = true

    var body: some View {
        if animated && !KMotion.reduceMotion {
            TimelineView(.animation(minimumInterval: 1 / 30)) { timeline in
                frog(t: timeline.date.timeIntervalSinceReferenceDate)
            }
        } else {
            frog(t: 1) // eyes open
        }
    }

    private func frog(t: Double) -> some View {
        Canvas { context, size in
            let s = min(size.width, size.height) / 220
            var ctx = context
            ctx.translateBy(x: (size.width - 220 * s) / 2, y: (size.height - 220 * s) / 2)
            ctx.scaleBy(x: s, y: s)

            let bob: CGFloat
            switch mood {
            case .celebrating: bob = -CGFloat(abs(sin(t * 4))) * 14
            default: bob = CGFloat((sin(t * 2.2) + 1) * 3)
            }
            ctx.translateBy(x: 0, y: bob)
            draw(in: &ctx, t: t)
        }
        .accessibilityHidden(true)
    }

    private func draw(in ctx: inout GraphicsContext, t: Double) {
        let light = KTint.frog
        let shade = KTint.frogShade
        let deep = KTint.frogDeep

        // Shadow on the ground
        ctx.fill(Path(ellipseIn: CGRect(x: 62, y: 198, width: 96, height: 12)), with: .color(.black.opacity(0.08)))

        // Feet
        for x in [70.0, 126.0] {
            ctx.fill(Path(roundedRect: CGRect(x: x, y: 186, width: 30, height: 14), cornerRadius: 7), with: .color(shade))
        }

        // Arms
        let wave = CGFloat(sin(t * 6)) * 8
        switch mood {
        case .celebrating:
            ctx.fill(capsule(from: CGPoint(x: 66, y: 140), to: CGPoint(x: 38, y: 92), width: 16), with: .color(shade))
            ctx.fill(capsule(from: CGPoint(x: 154, y: 140), to: CGPoint(x: 182, y: 92), width: 16), with: .color(shade))
        case .greeting:
            ctx.fill(capsule(from: CGPoint(x: 66, y: 146), to: CGPoint(x: 46, y: 172), width: 16), with: .color(shade))
            ctx.fill(capsule(from: CGPoint(x: 154, y: 140), to: CGPoint(x: 184, y: 106 + wave), width: 16), with: .color(shade))
        case .thinking:
            ctx.fill(capsule(from: CGPoint(x: 66, y: 146), to: CGPoint(x: 46, y: 172), width: 16), with: .color(shade))
            ctx.fill(capsule(from: CGPoint(x: 150, y: 150), to: CGPoint(x: 128, y: 118), width: 16), with: .color(shade))
        case .calm:
            ctx.fill(capsule(from: CGPoint(x: 66, y: 146), to: CGPoint(x: 46, y: 172), width: 16), with: .color(shade))
            ctx.fill(capsule(from: CGPoint(x: 154, y: 146), to: CGPoint(x: 174, y: 172), width: 16), with: .color(shade))
        }

        // Body
        ctx.fill(Path(ellipseIn: CGRect(x: 58, y: 116, width: 104, height: 84)), with: .color(light))
        ctx.fill(Path(ellipseIn: CGRect(x: 80, y: 134, width: 60, height: 50)), with: .color(.white.opacity(0.28)))

        // Head
        ctx.fill(Path(roundedRect: CGRect(x: 40, y: 56, width: 140, height: 82), cornerRadius: 41), with: .color(shade))

        // Eye bumps
        for x in [44.0, 124.0] {
            ctx.fill(Path(ellipseIn: CGRect(x: x, y: 26, width: 52, height: 52)), with: .color(light))
        }

        // Eyes
        let blink = mood == .celebrating ? 1.0 : (Int(t * 10) % 42 == 0 ? 0.15 : 1.0)
        let look: CGSize = mood == .thinking ? CGSize(width: 4, height: -5) : .zero
        for x in [56.0, 136.0] {
            let eye = CGRect(x: x, y: 38, width: 28, height: 28 * blink)
            ctx.fill(Path(ellipseIn: eye.offsetBy(dx: 0, dy: 14 * (1 - blink))), with: .color(.white))
            if blink > 0.5 {
                ctx.fill(Path(ellipseIn: CGRect(x: x + 8 + look.width, y: 46 + look.height, width: 13, height: 13)), with: .color(deep))
            }
        }

        // Mouth
        switch mood {
        case .celebrating, .greeting:
            var mouth = Path()
            mouth.move(to: CGPoint(x: 70, y: 92))
            mouth.addQuadCurve(to: CGPoint(x: 150, y: 92), control: CGPoint(x: 110, y: 92))
            mouth.addQuadCurve(to: CGPoint(x: 70, y: 92), control: CGPoint(x: 110, y: 142))
            ctx.fill(mouth, with: .color(deep))
            ctx.fill(Path(ellipseIn: CGRect(x: 96, y: 110, width: 28, height: 12)), with: .color(Color(UIColor(hex: 0xF47B7B))))
        case .thinking:
            ctx.fill(Path(ellipseIn: CGRect(x: 100, y: 100, width: 20, height: 12)), with: .color(deep))
        case .calm:
            var smile = Path()
            smile.move(to: CGPoint(x: 84, y: 98))
            smile.addQuadCurve(to: CGPoint(x: 136, y: 98), control: CGPoint(x: 110, y: 122))
            ctx.stroke(smile, with: .color(deep), style: StrokeStyle(lineWidth: 7, lineCap: .round))
        }

        // Cheeks
        for x in [52.0, 152.0] {
            ctx.fill(Path(ellipseIn: CGRect(x: x, y: 96, width: 16, height: 10)), with: .color(Color(UIColor(hex: 0xF7A3A3)).opacity(0.7)))
        }

        // Mood extras
        if mood == .celebrating {
            let twinkle = 0.6 + 0.4 * sin(t * 5)
            for (p, r) in [(CGPoint(x: 26, y: 50), 7.0), (CGPoint(x: 196, y: 44), 9.0), (CGPoint(x: 186, y: 150), 6.0)] {
                ctx.fill(sparkle(center: p, radius: r * twinkle), with: .color(Color(UIColor(hex: 0xF5C542))))
            }
        }
        if mood == .thinking {
            ctx.fill(Path(ellipseIn: CGRect(x: 172, y: 30, width: 10, height: 10)), with: .color(KColor.labelTertiary.opacity(0.6)))
            ctx.fill(Path(ellipseIn: CGRect(x: 186, y: 12, width: 16, height: 16)), with: .color(KColor.labelTertiary.opacity(0.5)))
        }
    }

    private func capsule(from a: CGPoint, to b: CGPoint, width: CGFloat) -> Path {
        var p = Path()
        p.move(to: a)
        p.addLine(to: b)
        return p.strokedPath(StrokeStyle(lineWidth: width, lineCap: .round))
    }
}

func sparkle(center c: CGPoint, radius r: CGFloat) -> Path {
    var p = Path()
    p.move(to: CGPoint(x: c.x, y: c.y - r))
    p.addQuadCurve(to: CGPoint(x: c.x + r, y: c.y), control: c)
    p.addQuadCurve(to: CGPoint(x: c.x, y: c.y + r), control: c)
    p.addQuadCurve(to: CGPoint(x: c.x - r, y: c.y), control: c)
    p.addQuadCurve(to: CGPoint(x: c.x, y: c.y - r), control: c)
    return p
}

// MARK: - Feeling faces

/// A feeling face drawn in code. `muted` greys it out until chosen.
struct FeelingFace: View {
    let kind: FeelingKind
    var muted = false

    var body: some View {
        Canvas { ctx, size in
            let d = min(size.width, size.height)
            let r = CGRect(x: (size.width - d) / 2, y: (size.height - d) / 2, width: d, height: d)
            ctx.fill(Path(ellipseIn: r), with: .color(muted ? KColor.fillStrong : kind.color))
            let ink = muted ? KColor.labelTertiary : Color(UIColor(hex: 0x1E2522))
            let eyeR = d * 0.075
            for ex in [0.36, 0.64] {
                ctx.fill(Path(ellipseIn: CGRect(x: r.minX + d * ex - eyeR, y: r.minY + d * 0.38 - eyeR, width: eyeR * 2, height: eyeR * 2)), with: .color(ink))
            }
            var mouth = Path()
            let y = r.minY + d * 0.66
            let l = r.minX + d * 0.3, rr = r.minX + d * 0.7, mid = r.midX
            let lw = d * 0.07
            switch kind {
            case .sad:
                mouth.move(to: CGPoint(x: l, y: y + d * 0.06))
                mouth.addQuadCurve(to: CGPoint(x: rr, y: y + d * 0.06), control: CGPoint(x: mid, y: y - d * 0.1))
                ctx.stroke(mouth, with: .color(ink), style: StrokeStyle(lineWidth: lw, lineCap: .round))
            case .uneasy:
                mouth.move(to: CGPoint(x: l, y: y + d * 0.04))
                mouth.addLine(to: CGPoint(x: rr, y: y - d * 0.03))
                ctx.stroke(mouth, with: .color(ink), style: StrokeStyle(lineWidth: lw, lineCap: .round))
            case .okay:
                mouth.move(to: CGPoint(x: l, y: y))
                mouth.addLine(to: CGPoint(x: rr, y: y))
                ctx.stroke(mouth, with: .color(ink), style: StrokeStyle(lineWidth: lw, lineCap: .round))
            case .good:
                mouth.move(to: CGPoint(x: l, y: y - d * 0.04))
                mouth.addQuadCurve(to: CGPoint(x: rr, y: y - d * 0.04), control: CGPoint(x: mid, y: y + d * 0.14))
                ctx.stroke(mouth, with: .color(ink), style: StrokeStyle(lineWidth: lw, lineCap: .round))
            case .great:
                mouth.move(to: CGPoint(x: l, y: y - d * 0.06))
                mouth.addLine(to: CGPoint(x: rr, y: y - d * 0.06))
                mouth.addQuadCurve(to: CGPoint(x: l, y: y - d * 0.06), control: CGPoint(x: mid, y: y + d * 0.26))
                ctx.fill(mouth, with: .color(ink))
            }
        }
        .accessibilityHidden(true)
    }
}

// MARK: - Envelope badge

/// Rounded tile with the envelope's symbol on its stable tint.
struct EnvelopeBadge: View {
    let icon: String
    let id: String
    var size: CGFloat = 40

    var body: some View {
        Image(systemName: EnvelopeIcon.symbol(for: icon))
            .font(.system(size: size * 0.42, weight: .semibold))
            .foregroundStyle(KColor.label.opacity(0.8))
            .frame(width: size, height: size)
            .background(id.isEmpty ? KColor.fill : KTint.forID(id), in: RoundedRectangle(cornerRadius: size * 0.3, style: .continuous))
            .accessibilityHidden(true)
    }
}

// MARK: - Streak flame

struct StreakFlame: View {
    var lit = true
    var body: some View {
        Canvas { ctx, size in
            let w = size.width, h = size.height
            var outer = Path()
            outer.move(to: CGPoint(x: w * 0.5, y: 0))
            outer.addCurve(to: CGPoint(x: w * 0.92, y: h * 0.66), control1: CGPoint(x: w * 0.62, y: h * 0.26), control2: CGPoint(x: w * 0.98, y: h * 0.38))
            outer.addCurve(to: CGPoint(x: w * 0.5, y: h), control1: CGPoint(x: w * 0.9, y: h * 0.88), control2: CGPoint(x: w * 0.72, y: h))
            outer.addCurve(to: CGPoint(x: w * 0.08, y: h * 0.66), control1: CGPoint(x: w * 0.28, y: h), control2: CGPoint(x: w * 0.1, y: h * 0.88))
            outer.addCurve(to: CGPoint(x: w * 0.5, y: 0), control1: CGPoint(x: w * 0.06, y: h * 0.4), control2: CGPoint(x: w * 0.42, y: h * 0.3))
            ctx.fill(outer, with: .color(lit ? KColor.warning : KColor.fillStrong))
            ctx.fill(Path(ellipseIn: CGRect(x: w * 0.3, y: h * 0.5, width: w * 0.4, height: h * 0.44)), with: .color(lit ? Color(UIColor(hex: 0xFFD45C)) : KColor.fill))
        }
        .accessibilityHidden(true)
    }
}

// MARK: - Back cards motif + scene artwork

/// Three stacked "journal pages" in the soft tints, a reusable motif.
struct BackCards: View {
    var body: some View {
        ZStack {
            RoundedRectangle(cornerRadius: 18, style: .continuous).fill(KTint.lavender).rotationEffect(.degrees(-10)).offset(x: -26, y: 6)
            RoundedRectangle(cornerRadius: 18, style: .continuous).fill(KTint.peach).rotationEffect(.degrees(8)).offset(x: 26, y: 4)
            RoundedRectangle(cornerRadius: 18, style: .continuous).fill(KTint.mint)
            VStack(alignment: .leading, spacing: 7) {
                Capsule().fill(KColor.label.opacity(0.22)).frame(width: 46, height: 7)
                Capsule().fill(KColor.label.opacity(0.12)).frame(width: 64, height: 7)
                Capsule().fill(KColor.label.opacity(0.12)).frame(width: 38, height: 7)
            }
        }
        .accessibilityHidden(true)
    }
}

enum SceneArt {
    case emptyJournal
    case allReflected
    case lookBack
    case importFile
    case insightsLocked
    case reminder
}

/// One artwork per state: journal pages + the frog in the right mood.
struct SceneArtwork: View {
    let scene: SceneArt
    var height: CGFloat = 150

    var body: some View {
        ZStack {
            Circle().fill(backdrop).frame(width: height * 0.95, height: height * 0.95)
            switch scene {
            case .emptyJournal:
                BackCards().frame(width: height * 0.5, height: height * 0.62).offset(x: -height * 0.28, y: height * 0.05)
                FrogMascot(mood: .greeting).frame(width: height * 0.72, height: height * 0.72).offset(x: height * 0.2, y: height * 0.08)
            case .allReflected:
                FrogMascot(mood: .celebrating).frame(width: height * 0.8, height: height * 0.8)
            case .lookBack:
                HStack(spacing: -10) {
                    FeelingFace(kind: .uneasy).frame(width: height * 0.26, height: height * 0.26)
                    FeelingFace(kind: .great).frame(width: height * 0.3, height: height * 0.3).offset(y: -height * 0.1)
                }
                .offset(x: -height * 0.22, y: -height * 0.12)
                FrogMascot(mood: .thinking).frame(width: height * 0.66, height: height * 0.66).offset(x: height * 0.18, y: height * 0.1)
            case .importFile:
                ZStack(alignment: .bottomTrailing) {
                    RoundedRectangle(cornerRadius: 14, style: .continuous).fill(KColor.surface)
                        .frame(width: height * 0.44, height: height * 0.56)
                        .overlay(VStack(spacing: 6) {
                            ForEach(0..<4, id: \.self) { i in
                                Capsule().fill(KColor.label.opacity(i == 0 ? 0.25 : 0.12)).frame(height: 6)
                            }
                        }.padding(12))
                    Image(systemName: "arrow.down.circle.fill").font(.system(size: height * 0.18)).foregroundStyle(KColor.primary)
                        .background(Circle().fill(KColor.surface)).offset(x: 10, y: 10)
                }
                .offset(x: -height * 0.18)
                FrogMascot(mood: .calm, animated: false).frame(width: height * 0.5, height: height * 0.5).offset(x: height * 0.26, y: height * 0.18)
            case .insightsLocked:
                HStack(alignment: .bottom, spacing: height * 0.05) {
                    ForEach([0.35, 0.6, 0.45, 0.8], id: \.self) { v in
                        RoundedRectangle(cornerRadius: 6).fill(KTint.palette[Int(v * 10) % 4]).frame(width: height * 0.1, height: height * 0.6 * v)
                    }
                }
                .offset(x: -height * 0.16, y: height * 0.06)
                FrogMascot(mood: .thinking, animated: false).frame(width: height * 0.5, height: height * 0.5).offset(x: height * 0.26, y: height * 0.18)
            case .reminder:
                Image(systemName: "bell.fill").font(.system(size: height * 0.22)).foregroundStyle(KColor.warning)
                    .rotationEffect(.degrees(-14)).offset(x: -height * 0.26, y: -height * 0.18)
                FrogMascot(mood: .greeting).frame(width: height * 0.7, height: height * 0.7).offset(x: height * 0.1, y: height * 0.08)
            }
        }
        .frame(height: height)
        .accessibilityHidden(true)
    }

    private var backdrop: Color {
        switch scene {
        case .emptyJournal, .allReflected: return KTint.mint
        case .lookBack: return KTint.lavender
        case .importFile: return KTint.softButter
        case .insightsLocked: return KTint.lavender
        case .reminder: return KTint.peach
        }
    }
}

/// The last seven days as lily pads. Logged days are full pads, and the frog sits on the latest one.
struct PondTrail: View {
    let days: [Bool] // oldest → today, count 7
    var height: CGFloat = 104

    private var frogIndex: Int { days.lastIndex(of: true) ?? 0 }
    private var loggedToday: Bool { days.last == true }

    var body: some View {
        GeometryReader { geo in
            let frog = height * 0.66
            ZStack {
                Canvas { ctx, size in drawPond(in: ctx, size: size) }
                FrogMascot(mood: loggedToday ? .greeting : .calm)
                    .frame(width: frog, height: frog)
                    .position(x: pad(frogIndex, in: geo.size).x, y: pad(frogIndex, in: geo.size).y - frog * 0.4)
            }
        }
        .frame(height: height)
        .background(KTint.water)
        .clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
        .accessibilityHidden(true)
    }

    /// Pads zigzag gently across the water.
    private func pad(_ index: Int, in size: CGSize) -> CGPoint {
        let inset: CGFloat = 32
        let step = (size.width - inset * 2) / CGFloat(max(days.count - 1, 1))
        return CGPoint(x: inset + step * CGFloat(index), y: size.height * (index.isMultiple(of: 2) ? 0.8 : 0.62))
    }

    private func drawPond(in ctx: GraphicsContext, size: CGSize) {
        for (x, y, w) in [(0.1, 0.2, 40.0), (0.42, 0.3, 54.0), (0.7, 0.16, 34.0), (0.3, 0.95, 46.0), (0.62, 0.93, 38.0)] {
            var line = Path()
            line.move(to: CGPoint(x: size.width * x, y: size.height * y))
            line.addLine(to: CGPoint(x: size.width * x + w, y: size.height * y))
            ctx.stroke(line, with: .color(KTint.ripple.opacity(0.7)), style: StrokeStyle(lineWidth: 3, lineCap: .round))
        }
        for (index, on) in days.enumerated() {
            let c = pad(index, in: size)
            let w: CGFloat = index == days.count - 1 ? 46 : 36, h = w * 0.42
            // A lily pad: an ellipse with a small notch.
            var leaf = Path()
            leaf.move(to: .zero)
            leaf.addArc(center: .zero, radius: 1, startAngle: .degrees(-38), endAngle: .degrees(-74), clockwise: false)
            leaf.closeSubpath()
            leaf = leaf.applying(CGAffineTransform(translationX: c.x, y: c.y).scaledBy(x: w / 2, y: h / 2))
            if on {
                ctx.fill(leaf.offsetBy(dx: 0, dy: 3), with: .color(KTint.frogShade))
                ctx.fill(leaf, with: .color(KTint.frog))
            } else {
                ctx.fill(leaf, with: .color(KTint.ripple.opacity(0.45)))
                ctx.stroke(leaf, with: .color(KTint.frogShade.opacity(0.55)), style: StrokeStyle(lineWidth: 1.5, dash: [4, 3]))
            }
        }
    }
}

/// A paper receipt: straight top, torn zigzag bottom.
struct ReceiptShape: Shape {
    var tooth: CGFloat = 7

    func path(in r: CGRect) -> Path {
        let corner = KRadius.card, base = r.maxY - tooth
        let count = max(1, Int((r.width / (tooth * 2)).rounded())), step = r.width / CGFloat(count)
        var p = Path()
        p.move(to: CGPoint(x: r.minX, y: base))
        p.addLine(to: CGPoint(x: r.minX, y: r.minY + corner))
        p.addQuadCurve(to: CGPoint(x: r.minX + corner, y: r.minY), control: CGPoint(x: r.minX, y: r.minY))
        p.addLine(to: CGPoint(x: r.maxX - corner, y: r.minY))
        p.addQuadCurve(to: CGPoint(x: r.maxX, y: r.minY + corner), control: CGPoint(x: r.maxX, y: r.minY))
        p.addLine(to: CGPoint(x: r.maxX, y: base))
        for i in 0..<count {
            let x = r.maxX - step * CGFloat(i)
            p.addLine(to: CGPoint(x: x - step / 2, y: r.maxY))
            p.addLine(to: CGPoint(x: x - step, y: base))
        }
        p.closeSubpath()
        return p
    }
}

/// The open-flap crease at the top of an envelope.
struct EnvelopeFlap: Shape {
    func path(in r: CGRect) -> Path {
        var p = Path()
        p.move(to: r.origin)
        p.addLine(to: CGPoint(x: r.midX - 8, y: r.maxY - 4))
        p.addQuadCurve(to: CGPoint(x: r.midX + 8, y: r.maxY - 4), control: CGPoint(x: r.midX, y: r.maxY + 2))
        p.addLine(to: CGPoint(x: r.maxX, y: r.minY))
        p.closeSubpath()
        return p
    }
}

/// Speech bubble with its tail on the left, for things the frog says.
struct SpeechBubble: Shape {
    func path(in r: CGRect) -> Path {
        let body = CGRect(x: r.minX + 10, y: r.minY, width: r.width - 10, height: r.height)
        var p = Path(roundedRect: body, cornerRadius: KRadius.card, style: .continuous)
        var tail = Path()
        tail.move(to: CGPoint(x: body.minX + 1, y: r.midY - 9))
        tail.addLine(to: CGPoint(x: r.minX, y: r.midY + 2))
        tail.addLine(to: CGPoint(x: body.minX + 1, y: r.midY + 9))
        tail.closeSubpath()
        p.addPath(tail)
        return p
    }
}
