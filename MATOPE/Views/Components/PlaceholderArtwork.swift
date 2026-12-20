import SwiftUI

/// Stand-in artwork drawn in code until the real illustration file exists.
///
/// One word, one design: each word names its own motif in JSON
/// (`style.motif`), and colours come from the word's own palette, so no two
/// placeholders share a template. Words without a motif get a composition
/// generated from their ID.
struct PlaceholderArtwork: View {
    let item: Onomatopoeia

    var body: some View {
        let palette = MotifPalette(item: item)
        let motif = Motif(rawValue: item.style?.motif ?? "") ?? .generic
        let seed = StableHash.fnv1a(item.id)
        Canvas { context, size in
            let painter = MotifPainter(context: context, size: size, palette: palette, rng: SeededRandom(seed: seed))
            painter.draw(motif)
        }
        .accessibilityHidden(true)
    }
}

enum Motif: String {
    case sparkle, gloss, thunder, burst, heartbeat, smile, cloud, downpour, hungry, mochi
    case shine, smirk, restless, crisp, flutter, gulp, drizzle, doze, irritated, warm
    case generic
}

struct MotifPalette {
    let background: Color
    let ink: Color
    let soft: Color
    let accent: Color
    let isDark: Bool

    init(item: Onomatopoeia) {
        background = item.background
        ink = item.primaryText
        soft = item.secondaryText
        accent = item.accent
        isDark = item.isDarkBackground
    }

    /// A highlight that reads on this background.
    var glint: Color { isDark ? .white : .white.opacity(0.85) }
}

/// Draws in a unit square (0...1) centred in the canvas.
struct MotifPainter {
    let ctx: GraphicsContext
    let side: CGFloat
    let origin: CGPoint
    let palette: MotifPalette
    let rng: SeededRandom

    init(context: GraphicsContext, size: CGSize, palette: MotifPalette, rng: SeededRandom) {
        self.ctx = context
        self.side = min(size.width, size.height)
        self.origin = CGPoint(x: (size.width - side) / 2, y: (size.height - side) / 2)
        self.palette = palette
        self.rng = rng
    }

    // MARK: Helpers

    func pt(_ x: CGFloat, _ y: CGFloat) -> CGPoint {
        CGPoint(x: origin.x + x * side, y: origin.y + y * side)
    }

    func len(_ v: CGFloat) -> CGFloat { v * side }

    func rect(_ x: CGFloat, _ y: CGFloat, _ w: CGFloat, _ h: CGFloat) -> CGRect {
        CGRect(origin: pt(x, y), size: CGSize(width: len(w), height: len(h)))
    }

    func circle(_ x: CGFloat, _ y: CGFloat, _ r: CGFloat) -> Path {
        Path(ellipseIn: CGRect(x: origin.x + (x - r) * side, y: origin.y + (y - r) * side, width: 2 * r * side, height: 2 * r * side))
    }

    func fill(_ path: Path, _ color: Color) { ctx.fill(path, with: .color(color)) }

    func stroke(_ path: Path, _ color: Color, _ width: CGFloat, round: Bool = true, dash: [CGFloat] = []) {
        let style = StrokeStyle(lineWidth: len(width), lineCap: round ? .round : .butt, lineJoin: .round, dash: dash.map { len($0) })
        ctx.stroke(path, with: .color(color), style: style)
    }

    /// Four-point sparkle ✦ with concave sides.
    func sparklePath(_ x: CGFloat, _ y: CGFloat, _ r: CGFloat, pinch: CGFloat = 0.18) -> Path {
        let c = pt(x, y)
        let radius = len(r)
        let tips = (0..<4).map { i -> CGPoint in
            let a = CGFloat(i) * .pi / 2 - .pi / 2
            return CGPoint(x: c.x + cos(a) * radius, y: c.y + sin(a) * radius)
        }
        var path = Path()
        path.move(to: tips[0])
        for i in 1...4 {
            let a = CGFloat(i) * .pi / 2 - .pi / 2 - .pi / 4
            let control = CGPoint(x: c.x + cos(a) * radius * pinch, y: c.y + sin(a) * radius * pinch)
            path.addQuadCurve(to: tips[i % 4], control: control)
        }
        path.closeSubpath()
        return path
    }

    func polyline(_ points: [CGPoint]) -> Path {
        var path = Path()
        guard let first = points.first else { return path }
        path.move(to: first)
        for p in points.dropFirst() { path.addLine(to: p) }
        return path
    }

    // MARK: Dispatch

    func draw(_ motif: Motif) {
        switch motif {
        case .sparkle: sparkle()
        case .gloss: gloss()
        case .thunder: thunder()
        case .burst: burst()
        case .heartbeat: heartbeat()
        case .smile: smile()
        case .cloud: cloud()
        case .downpour: downpour()
        case .hungry: hungry()
        case .mochi: mochi()
        case .shine: shine()
        case .smirk: smirk()
        case .restless: restless()
        case .crisp: crisp()
        case .flutter: flutter()
        case .gulp: gulp()
        case .drizzle: drizzle()
        case .doze: doze()
        case .irritated: irritated()
        case .warm: warm()
        case .generic: generic()
        }
    }

    // MARK: Motifs

    /// キラキラ — a constellation of sparkles around one big star.
    func sparkle() {
        var glow = ctx
        glow.addFilter(.blur(radius: len(0.06)))
        glow.fill(circle(0.5, 0.5, 0.22), with: .color(palette.accent.opacity(0.35)))
        fill(sparklePath(0.5, 0.5, 0.3, pinch: 0.14), palette.accent)
        for _ in 0..<14 {
            let x = rng.range(0.08, 0.92), y = rng.range(0.08, 0.92)
            if abs(x - 0.5) < 0.2 && abs(y - 0.5) < 0.2 { continue }
            let r = rng.range(0.018, 0.07)
            fill(sparklePath(x, y, r), rng.chance(0.5) ? palette.ink : palette.soft)
        }
        for _ in 0..<26 {
            fill(circle(rng.range(0.05, 0.95), rng.range(0.05, 0.95), rng.range(0.003, 0.008)), palette.soft.opacity(0.8))
        }
    }

    /// ツルツル — a polished pebble on a mirror floor.
    func gloss() {
        let body = Path(roundedRect: rect(0.18, 0.2, 0.64, 0.5), cornerRadius: len(0.25))
        ctx.fill(body, with: .linearGradient(Gradient(colors: [palette.accent, palette.ink]),
                                             startPoint: pt(0.3, 0.2), endPoint: pt(0.7, 0.7)))
        var highlight = Path()
        highlight.move(to: pt(0.3, 0.33))
        highlight.addQuadCurve(to: pt(0.62, 0.27), control: pt(0.42, 0.24))
        stroke(highlight, palette.glint.opacity(0.9), 0.03)
        fill(circle(0.68, 0.32, 0.018), palette.glint)
        // reflection
        var mirror = ctx
        mirror.opacity = 0.18
        mirror.fill(Path(roundedRect: rect(0.22, 0.74, 0.56, 0.12), cornerRadius: len(0.06)), with: .color(palette.ink))
        for i in 0..<4 {
            let y = 0.8 + CGFloat(i) * 0.04
            stroke(polyline([pt(0.12 + CGFloat(i) * 0.05, y), pt(0.88 - CGFloat(i) * 0.05, y)]), palette.soft.opacity(0.5), 0.004)
        }
    }

    /// ゴロゴロ — heavy clouds, a bolt and a boulder rolling away.
    func thunder() {
        for (x, y, r) in [(0.32, 0.3, 0.16), (0.52, 0.24, 0.2), (0.7, 0.32, 0.14), (0.45, 0.36, 0.15)] as [(CGFloat, CGFloat, CGFloat)] {
            fill(circle(x, y, r), palette.soft)
        }
        let bolt = polyline([pt(0.55, 0.42), pt(0.43, 0.62), pt(0.52, 0.62), pt(0.42, 0.84), pt(0.64, 0.56), pt(0.54, 0.56), pt(0.62, 0.42)])
        var closed = bolt
        closed.closeSubpath()
        fill(closed, palette.accent)
        fill(circle(0.8, 0.82, 0.07), palette.ink)
        for i in 0..<3 {
            let y = 0.78 + CGFloat(i) * 0.04
            stroke(polyline([pt(0.62 - CGFloat(i) * 0.03, y), pt(0.7, y)]), palette.ink.opacity(0.6), 0.008)
        }
    }

    /// ワクワク — rays of excitement bursting out, with confetti.
    func burst() {
        let rays = 18
        for i in 0..<rays {
            let a0 = CGFloat(i) / CGFloat(rays) * 2 * .pi
            let a1 = a0 + .pi / CGFloat(rays)
            var ray = Path()
            ray.move(to: pt(0.5, 0.5))
            ray.addLine(to: pt(0.5 + cos(a0) * 0.62, 0.5 + sin(a0) * 0.62))
            ray.addLine(to: pt(0.5 + cos(a1) * 0.62, 0.5 + sin(a1) * 0.62))
            ray.closeSubpath()
            fill(ray, i % 2 == 0 ? palette.accent.opacity(0.9) : palette.soft.opacity(0.35))
        }
        fill(circle(0.5, 0.5, 0.17), palette.ink)
        fill(circle(0.5, 0.5, 0.1), palette.accent)
        for _ in 0..<24 {
            var piece = ctx
            let c = pt(rng.range(0.05, 0.95), rng.range(0.05, 0.95))
            piece.translateBy(x: c.x, y: c.y)
            piece.rotate(by: .degrees(Double(rng.range(0, 180))))
            let w = len(rng.range(0.015, 0.04))
            piece.fill(Path(CGRect(x: -w / 2, y: -w / 4, width: w, height: w / 2)),
                       with: .color(rng.chance(0.5) ? palette.ink : palette.background))
        }
    }

    /// ドキドキ — a heart with pulse rings and a heartbeat line.
    func heartbeat() {
        for i in (1...4).reversed() {
            let r = 0.12 + CGFloat(i) * 0.08
            stroke(circle(0.5, 0.46, r), palette.soft.opacity(0.5 - Double(i) * 0.1), 0.008)
        }
        var heart = Path()
        let c = pt(0.5, 0.46), s = len(0.36)
        heart.move(to: CGPoint(x: c.x, y: c.y + s * 0.42))
        heart.addCurve(to: CGPoint(x: c.x - s * 0.5, y: c.y - s * 0.08),
                       control1: CGPoint(x: c.x - s * 0.2, y: c.y + s * 0.25),
                       control2: CGPoint(x: c.x - s * 0.5, y: c.y + s * 0.15))
        heart.addCurve(to: CGPoint(x: c.x, y: c.y - s * 0.28),
                       control1: CGPoint(x: c.x - s * 0.5, y: c.y - s * 0.42),
                       control2: CGPoint(x: c.x - s * 0.08, y: c.y - s * 0.46))
        heart.addCurve(to: CGPoint(x: c.x + s * 0.5, y: c.y - s * 0.08),
                       control1: CGPoint(x: c.x + s * 0.08, y: c.y - s * 0.46),
                       control2: CGPoint(x: c.x + s * 0.5, y: c.y - s * 0.42))
        heart.addCurve(to: CGPoint(x: c.x, y: c.y + s * 0.42),
                       control1: CGPoint(x: c.x + s * 0.5, y: c.y + s * 0.15),
                       control2: CGPoint(x: c.x + s * 0.2, y: c.y + s * 0.25))
        fill(heart, palette.accent)
        let ecg = polyline([pt(0.04, 0.84), pt(0.34, 0.84), pt(0.4, 0.76), pt(0.45, 0.93), pt(0.52, 0.7), pt(0.57, 0.84), pt(0.96, 0.84)])
        stroke(ecg, palette.ink, 0.012)
    }

    /// ニコニコ — a plain, beaming face. Nothing else.
    func smile() {
        fill(circle(0.5, 0.5, 0.36), palette.accent)
        for x in [0.38, 0.62] as [CGFloat] {
            var eye = Path()
            eye.move(to: pt(x - 0.06, 0.45))
            eye.addQuadCurve(to: pt(x + 0.06, 0.45), control: pt(x, 0.36))
            stroke(eye, palette.ink, 0.025)
        }
        var mouth = Path()
        mouth.move(to: pt(0.34, 0.58))
        mouth.addQuadCurve(to: pt(0.66, 0.58), control: pt(0.5, 0.78))
        stroke(mouth, palette.ink, 0.025)
        fill(circle(0.3, 0.58, 0.035), palette.soft.opacity(0.7))
        fill(circle(0.7, 0.58, 0.035), palette.soft.opacity(0.7))
    }

    /// ふわふわ — soft, blurred puffs floating.
    func cloud() {
        var soft = ctx
        soft.addFilter(.blur(radius: len(0.025)))
        for _ in 0..<7 {
            let x = rng.range(0.25, 0.75), y = rng.range(0.3, 0.65), r = rng.range(0.1, 0.2)
            soft.fill(circle(x, y, r), with: .color(palette.accent.opacity(0.55)))
        }
        for _ in 0..<5 {
            soft.fill(circle(rng.range(0.1, 0.9), rng.range(0.1, 0.9), rng.range(0.02, 0.05)),
                      with: .color(palette.soft.opacity(0.6)))
        }
        fill(circle(0.5, 0.5, 0.09), palette.glint.opacity(0.7))
    }

    /// ザーザー — dense, slanted, heavy rain.
    func downpour() {
        for _ in 0..<90 {
            let x = rng.range(-0.1, 1.0), y = rng.range(-0.05, 0.85)
            let l = rng.range(0.08, 0.22)
            stroke(polyline([pt(x, y), pt(x + l * 0.35, y + l)]),
                   rng.chance(0.3) ? palette.accent : palette.soft.opacity(0.7), rng.range(0.003, 0.008))
        }
        for i in 0..<3 {
            let w = 0.18 + CGFloat(i) * 0.1
            stroke(Path(ellipseIn: rect(0.5 - w / 2, 0.88 - CGFloat(i) * 0.005, w, w * 0.18)), palette.ink.opacity(0.5 - Double(i) * 0.12), 0.006)
        }
    }

    /// ペコペコ — an empty bowl and a growling, caved-in belly line.
    func hungry() {
        var bowl = Path()
        bowl.move(to: pt(0.2, 0.55))
        bowl.addQuadCurve(to: pt(0.8, 0.55), control: pt(0.5, 1.0))
        bowl.closeSubpath()
        fill(bowl, palette.ink)
        fill(Path(roundedRect: rect(0.4, 0.75, 0.2, 0.05), cornerRadius: len(0.02)), palette.ink)
        stroke(polyline([pt(0.18, 0.55), pt(0.82, 0.55)]), palette.accent, 0.012)
        for i in 0..<3 {
            var wave = Path()
            let y = 0.2 + CGFloat(i) * 0.08
            wave.move(to: pt(0.3, y))
            wave.addCurve(to: pt(0.7, y), control1: pt(0.4, y - 0.05), control2: pt(0.6, y + 0.05))
            stroke(wave, palette.accent.opacity(0.9 - Double(i) * 0.25), 0.012)
        }
        stroke(polyline([pt(0.62, 0.12), pt(0.88, 0.5)]), palette.soft, 0.012)
        stroke(polyline([pt(0.68, 0.1), pt(0.92, 0.47)]), palette.soft, 0.012)
    }

    /// モチモチ — a stretched, pulled, springy blob.
    func mochi() {
        var shape = Path()
        shape.move(to: pt(0.15, 0.55))
        shape.addCurve(to: pt(0.5, 0.42), control1: pt(0.15, 0.3), control2: pt(0.38, 0.3))
        shape.addCurve(to: pt(0.85, 0.55), control1: pt(0.62, 0.3), control2: pt(0.85, 0.3))
        shape.addCurve(to: pt(0.5, 0.66), control1: pt(0.85, 0.78), control2: pt(0.62, 0.78))
        shape.addCurve(to: pt(0.15, 0.55), control1: pt(0.38, 0.78), control2: pt(0.15, 0.78))
        var shadow = ctx
        shadow.addFilter(.blur(radius: len(0.02)))
        shadow.fill(Path(ellipseIn: rect(0.2, 0.74, 0.6, 0.08)), with: .color(palette.ink.opacity(0.2)))
        fill(shape, palette.accent)
        stroke(shape, palette.ink.opacity(0.25), 0.006)
        fill(circle(0.32, 0.47, 0.03), palette.glint.opacity(0.8))
        fill(circle(0.66, 0.47, 0.02), palette.glint.opacity(0.6))
    }

    /// ピカピカ — a spotless plate with a diagonal glint.
    func shine() {
        fill(circle(0.5, 0.5, 0.36), palette.soft.opacity(0.35))
        ctx.fill(circle(0.5, 0.5, 0.3), with: .radialGradient(Gradient(colors: [palette.glint, palette.accent]),
                                                              center: pt(0.42, 0.42), startRadius: 0, endRadius: len(0.36)))
        var clip = ctx
        clip.clip(to: circle(0.5, 0.5, 0.3))
        var band = Path()
        band.move(to: pt(0.2, 0.62))
        band.addLine(to: pt(0.62, 0.2))
        band.addLine(to: pt(0.72, 0.28))
        band.addLine(to: pt(0.3, 0.72))
        band.closeSubpath()
        clip.fill(band, with: .color(palette.glint.opacity(0.65)))
        fill(sparklePath(0.8, 0.22, 0.08), palette.ink)
        fill(sparklePath(0.18, 0.8, 0.05), palette.ink)
    }

    /// ニヤニヤ — sly eyes looking sideways, a lopsided grin.
    func smirk() {
        fill(Path(rect(0.12, 0.16, 0.76, 0.68)), palette.accent.opacity(0.9))
        for x in [0.34, 0.62] as [CGFloat] {
            var lid = Path()
            lid.move(to: pt(x - 0.08, 0.4))
            lid.addQuadCurve(to: pt(x + 0.08, 0.4), control: pt(x, 0.46))
            stroke(lid, palette.ink, 0.022)
            fill(circle(x + 0.045, 0.415, 0.018), palette.ink)
        }
        var grin = Path()
        grin.move(to: pt(0.36, 0.62))
        grin.addCurve(to: pt(0.7, 0.54), control1: pt(0.46, 0.68), control2: pt(0.62, 0.68))
        stroke(grin, palette.ink, 0.022)
        fill(circle(0.24, 0.24, 0.025), palette.background)
    }

    /// ソワソワ — jittery marks circling a small figure that can't sit still.
    func restless() {
        fill(circle(0.5, 0.52, 0.08), palette.ink)
        for i in 0..<16 {
            let a = CGFloat(i) / 16 * 2 * .pi + rng.range(-0.1, 0.1)
            let r0 = rng.range(0.16, 0.22), r1 = r0 + rng.range(0.05, 0.12)
            var zig: [CGPoint] = []
            for k in 0...4 {
                let t = CGFloat(k) / 4
                let r = r0 + (r1 - r0) * t
                let wobble: CGFloat = (k % 2 == 0 ? 1 : -1) * 0.015
                zig.append(pt(0.5 + cos(a + wobble * 3) * r, 0.52 + sin(a + wobble * 3) * r))
            }
            stroke(polyline(zig), i % 3 == 0 ? palette.accent : palette.soft, 0.008)
        }
        for _ in 0..<10 {
            fill(circle(rng.range(0.1, 0.9), rng.range(0.1, 0.9), 0.008), palette.accent)
        }
    }

    /// サクサク — layered shards of something crisp, crumbs falling.
    func crisp() {
        for i in 0..<9 {
            let cx = rng.range(0.25, 0.75), cy = rng.range(0.25, 0.6)
            let s = rng.range(0.1, 0.22)
            let tri = polyline([pt(cx, cy - s), pt(cx + s * rng.range(0.6, 1.1), cy + s * 0.6), pt(cx - s * rng.range(0.6, 1.1), cy + s * 0.5)])
            var closed = tri
            closed.closeSubpath()
            fill(closed, [palette.accent, palette.ink, palette.soft][i % 3].opacity(0.85))
        }
        for _ in 0..<22 {
            fill(circle(rng.range(0.25, 0.75), rng.range(0.72, 0.92), rng.range(0.004, 0.012)), palette.ink)
        }
    }

    /// ヒラヒラ — petals drifting down along a gentle curve.
    func flutter() {
        for i in 0..<9 {
            let t = CGFloat(i) / 8
            let x = 0.2 + t * 0.6 + sin(t * 6) * 0.12
            let y = 0.1 + t * 0.8
            var petal = ctx
            let c = pt(x, y)
            petal.translateBy(x: c.x, y: c.y)
            petal.rotate(by: .degrees(Double(t * 300 + rng.range(-20, 20))))
            let w = len(0.09 - t * 0.03), h = w * 0.55
            petal.fill(Path(ellipseIn: CGRect(x: -w / 2, y: -h / 2, width: w, height: h)),
                       with: .color(i % 2 == 0 ? palette.accent : palette.ink.opacity(0.8)))
        }
        var trail = Path()
        trail.move(to: pt(0.2, 0.1))
        trail.addCurve(to: pt(0.8, 0.9), control1: pt(0.6, 0.3), control2: pt(0.3, 0.6))
        stroke(trail, palette.soft.opacity(0.5), 0.004, dash: [0.01, 0.02])
    }

    /// ゴクゴク — a tall glass being gulped, bubbles rising.
    func gulp() {
        var glass = Path()
        glass.move(to: pt(0.3, 0.15))
        glass.addLine(to: pt(0.36, 0.88))
        glass.addLine(to: pt(0.64, 0.88))
        glass.addLine(to: pt(0.7, 0.15))
        var liquid = Path()
        liquid.move(to: pt(0.325, 0.42))
        liquid.addQuadCurve(to: pt(0.675, 0.42), control: pt(0.5, 0.38))
        liquid.addLine(to: pt(0.64, 0.88))
        liquid.addLine(to: pt(0.36, 0.88))
        liquid.closeSubpath()
        fill(liquid, palette.accent)
        stroke(glass, palette.ink, 0.014)
        for _ in 0..<9 {
            stroke(circle(rng.range(0.4, 0.6), rng.range(0.48, 0.84), rng.range(0.008, 0.02)), palette.glint.opacity(0.8), 0.004)
        }
        for i in 0..<3 {
            let y = 0.1 - CGFloat(i) * 0.03
            fill(circle(0.5 + CGFloat(i - 1) * 0.08, y + 0.02, 0.012), palette.accent)
        }
    }

    /// しとしと — sparse, quiet rain and slow ripples.
    func drizzle() {
        for _ in 0..<16 {
            let x = rng.range(0.1, 0.9), y = rng.range(0.05, 0.6)
            stroke(polyline([pt(x, y), pt(x, y + 0.08)]), palette.ink.opacity(0.55), 0.004, dash: [0.008, 0.012])
        }
        for (x, w) in [(0.34, 0.22), (0.66, 0.16), (0.5, 0.34)] as [(CGFloat, CGFloat)] {
            stroke(Path(ellipseIn: rect(x - w / 2, 0.78, w, w * 0.2)), palette.accent.opacity(0.7), 0.004)
            stroke(Path(ellipseIn: rect(x - w / 4, 0.78 + w * 0.05, w / 2, w * 0.1)), palette.accent.opacity(0.5), 0.003)
        }
    }

    /// ウトウト — a crescent moon and heavy, closing eyelids.
    func doze() {
        fill(circle(0.62, 0.36, 0.2), palette.accent)
        fill(circle(0.7, 0.3, 0.18), palette.background)
        for (i, y) in ([0.66, 0.74, 0.82] as [CGFloat]).enumerated() {
            var lid = Path()
            let w = 0.14 - CGFloat(i) * 0.03
            lid.move(to: pt(0.3 - w, y))
            lid.addQuadCurve(to: pt(0.3 + w, y), control: pt(0.3, y + 0.05))
            stroke(lid, palette.ink.opacity(1 - Double(i) * 0.3), 0.014)
        }
        for _ in 0..<12 {
            fill(circle(rng.range(0.05, 0.95), rng.range(0.05, 0.55), 0.005), palette.soft)
        }
    }

    /// イライラ — tangled, angular scribbles with sharp spikes.
    func irritated() {
        var points: [CGPoint] = []
        var x: CGFloat = 0.5, y: CGFloat = 0.5
        for _ in 0..<48 {
            x = min(0.88, max(0.12, x + rng.range(-0.22, 0.22)))
            y = min(0.88, max(0.12, y + rng.range(-0.22, 0.22)))
            points.append(pt(x, y))
        }
        stroke(polyline(points), palette.ink.opacity(0.75), 0.006)
        for _ in 0..<5 {
            let cx = rng.range(0.2, 0.8), cy = rng.range(0.2, 0.8)
            let spike = polyline([pt(cx - 0.06, cy + 0.04), pt(cx - 0.02, cy - 0.05), pt(cx + 0.01, cy + 0.03), pt(cx + 0.05, cy - 0.06)])
            stroke(spike, palette.accent, 0.016, round: false)
        }
        // anger mark
        for k in 0..<4 {
            var c = ctx
            let p = pt(0.78, 0.2)
            c.translateBy(x: p.x, y: p.y)
            c.rotate(by: .degrees(Double(k) * 90))
            var arc = Path()
            arc.move(to: CGPoint(x: len(0.02), y: -len(0.06)))
            arc.addQuadCurve(to: CGPoint(x: len(0.06), y: -len(0.02)), control: CGPoint(x: len(0.02), y: -len(0.02)))
            c.stroke(arc, with: .color(palette.accent), style: StrokeStyle(lineWidth: len(0.016), lineCap: .round))
        }
    }

    /// ポカポカ — a low sun wrapped in warm halos and heat haze.
    func warm() {
        for i in (1...5).reversed() {
            fill(circle(0.5, 0.48, 0.18 + CGFloat(i) * 0.06), palette.accent.opacity(0.08 + Double(5 - i) * 0.03))
        }
        ctx.fill(circle(0.5, 0.48, 0.18), with: .radialGradient(Gradient(colors: [palette.glint, palette.accent]),
                                                                center: pt(0.46, 0.44), startRadius: 0, endRadius: len(0.2)))
        for i in 0..<3 {
            var haze = Path()
            let y = 0.8 + CGFloat(i) * 0.05
            haze.move(to: pt(0.2, y))
            haze.addCurve(to: pt(0.8, y), control1: pt(0.4, y - 0.04), control2: pt(0.6, y + 0.04))
            stroke(haze, palette.ink.opacity(0.4), 0.006)
        }
    }

    /// For words without a motif yet: a composition built from the word's ID,
    /// so each word still looks like itself.
    func generic() {
        switch rng.int(4) {
        case 0:
            for i in 0..<6 {
                let r = 0.38 - CGFloat(i) * 0.06
                fill(circle(0.5 + rng.range(-0.04, 0.04), 0.5 + rng.range(-0.04, 0.04), r),
                     i % 2 == 0 ? palette.accent : palette.background)
            }
        case 1:
            let n = 7
            for i in 0..<n {
                for j in 0..<n {
                    let r = rng.range(0.008, 0.03)
                    fill(circle(0.14 + CGFloat(i) * 0.12, 0.14 + CGFloat(j) * 0.12, r),
                         rng.chance(0.2) ? palette.accent : palette.ink)
                }
            }
        case 2:
            for i in 0..<8 {
                let h = rng.range(0.15, 0.7)
                fill(Path(rect(0.12 + CGFloat(i) * 0.095, 0.85 - h, 0.06, h)), i % 3 == 0 ? palette.accent : palette.ink)
            }
        default:
            for _ in 0..<5 {
                var arc = Path()
                let c = pt(rng.range(0.2, 0.8), rng.range(0.2, 0.8))
                arc.addArc(center: c, radius: len(rng.range(0.1, 0.35)),
                           startAngle: .degrees(Double(rng.range(0, 360))),
                           endAngle: .degrees(Double(rng.range(0, 360))), clockwise: false)
                stroke(arc, rng.chance(0.5) ? palette.accent : palette.ink, rng.range(0.01, 0.04))
            }
        }
    }
}
