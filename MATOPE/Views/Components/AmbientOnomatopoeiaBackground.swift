import SwiftUI
import UIKit

/// Slow drifting onomatopoeia, drawn above a word's background colour and
/// behind the Home UI. Hit testing is off so taps and swipes stay on the artwork.
struct AmbientOnomatopoeiaBackground: View {
    @Environment(AppModel.self) private var model
    @Environment(\.accessibilityReduceMotion) private var systemReduceMotion
    @Environment(\.scenePhase) private var scenePhase

    /// Ink used for the faint type; usually the current word's primary text colour.
    var ink: Color
    /// Background luminance, 0 (black) ... 1 (white), so opacity can stay tasteful
    /// on every word colour.
    var luminance: CGFloat
    /// Extra pause, e.g. while a full-screen cover hides Home.
    var paused: Bool = false

    private var reduceMotion: Bool { systemReduceMotion || model.store.reduceMotion }

    var body: some View {
        let session = model.ambient
        Group {
            if reduceMotion {
                canvas(session: session, time: 0, freeze: true)
            } else {
                TimelineView(.animation(minimumInterval: 1.0 / 24.0,
                                        paused: paused || scenePhase != .active)) { timeline in
                    canvas(session: session,
                           time: timeline.date.timeIntervalSince(session.startedAt),
                           freeze: false)
                }
            }
        }
        .id(session.generation)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }

    private func canvas(session: AmbientOnomatopoeiaSession, time: TimeInterval, freeze: Bool) -> some View {
        let glyphs = session.glyphs
        let mode = session.mode
        let ink = ink
        let luminance = luminance
        return Canvas { context, size in
            guard size.width > 1, size.height > 1 else { return }
            for glyph in glyphs {
                let pose = AmbientFlow.pose(for: glyph, mode: mode, time: freeze ? Double(glyph.phase) * 12 : time,
                                            size: size, freeze: freeze)
                draw(glyph, pose: pose, in: &context, ink: ink, luminance: luminance)
            }
        }
    }

    private func draw(_ glyph: AmbientGlyph, pose: AmbientPose, in context: inout GraphicsContext,
                      ink: Color, luminance: CGFloat) {
        var layer = context
        layer.translateBy(x: pose.point.x, y: pose.point.y)
        layer.rotate(by: .degrees(Double(pose.rotation)))
        layer.opacity = AmbientFlow.opacity(luminance: luminance, weight: glyph.weight)
        if glyph.blur > 0.15 {
            layer.addFilter(.blur(radius: glyph.blur))
        }
        let text = Text(glyph.text)
            .font(.custom(glyph.fontName, fixedSize: glyph.size))
            .foregroundStyle(ink)
        layer.draw(text, at: .zero, anchor: .center)
    }
}

struct AmbientPose {
    var point: CGPoint
    var rotation: CGFloat
}

/// Layout math for each flow mode. Kept separate so the view stays a thin Canvas.
enum AmbientFlow {
    /// Ultra-low contrast: readable as atmosphere, never competing with the word.
    static func opacity(luminance: CGFloat, weight: CGFloat) -> CGFloat {
        let base: CGFloat
        if luminance < 0.22 {
            base = 0.09
        } else if luminance > 0.82 {
            base = 0.08
        } else if luminance > 0.55 {
            base = 0.07
        } else {
            base = 0.10
        }
        return min(0.11, max(0.04, base * weight))
    }

    static func pose(for glyph: AmbientGlyph, mode: AmbientFlowMode, time: TimeInterval,
                     size: CGSize, freeze: Bool) -> AmbientPose {
        let t = CGFloat(time)
        switch mode {
        case .horizontalDrift:
            return horizontal(glyph, t: t, size: size, freeze: freeze)
        case .diagonalCascade:
            return diagonal(glyph, t: t, size: size, angle: 0.42, opposing: false, freeze: freeze)
        case .verticalFloat:
            return vertical(glyph, t: t, size: size, freeze: freeze)
        case .crossedStreams:
            return diagonal(glyph, t: t, size: size, angle: glyph.stream == 0 ? 0.38 : -0.38,
                            opposing: true, freeze: freeze)
        case .orbitSway:
            return orbit(glyph, t: t, size: size, freeze: freeze)
        }
    }

    private static func horizontal(_ glyph: AmbientGlyph, t: CGFloat, size: CGSize, freeze: Bool) -> AmbientPose {
        let bands = CGFloat(AmbientFlowMode.horizontalDrift.bandCount)
        let bandHeight = size.height / bands
        let direction: CGFloat = glyph.band.isMultiple(of: 2) ? 1 : -1
        let travel = freeze ? glyph.phase : glyph.phase + direction * glyph.speed * t
        let x = wrap(travel, span: 1.25) * (size.width + 160) - 80
        let sway = freeze ? 0 : CGFloat(sin(Double((t * glyph.swaySpeed) + glyph.phase * 6))) * glyph.swayAmplitude * 0.35
        let y = bandHeight * (CGFloat(glyph.band) + 0.5) + sway
        return AmbientPose(point: CGPoint(x: x, y: y), rotation: glyph.rotation)
    }

    private static func vertical(_ glyph: AmbientGlyph, t: CGFloat, size: CGSize, freeze: Bool) -> AmbientPose {
        let bands = CGFloat(AmbientFlowMode.verticalFloat.bandCount)
        let bandWidth = size.width / bands
        let direction: CGFloat = glyph.band.isMultiple(of: 2) ? -1 : 1
        let travel = freeze ? glyph.phase : glyph.phase + direction * glyph.speed * t
        let y = wrap(travel, span: 1.25) * (size.height + 140) - 70
        let sway = freeze ? 0 : CGFloat(sin(Double((t * glyph.swaySpeed) + glyph.phase * 5))) * glyph.swayAmplitude
        let x = bandWidth * (CGFloat(glyph.band) + 0.5) + sway
        return AmbientPose(point: CGPoint(x: x, y: y), rotation: glyph.rotation)
    }

    private static func diagonal(_ glyph: AmbientGlyph, t: CGFloat, size: CGSize, angle: CGFloat,
                                 opposing: Bool, freeze: Bool) -> AmbientPose {
        let direction: CGFloat = opposing && glyph.stream == 1 ? -1 : 1
        let travel = freeze ? glyph.phase : glyph.phase + direction * glyph.speed * t
        let u = wrap(travel, span: 1.3)
        let lane = (CGFloat(glyph.band) + 0.5) / CGFloat((opposing ? AmbientFlowMode.crossedStreams : .diagonalCascade).bandCount)
        let dx = CGFloat(cos(Double(angle)))
        let dy = CGFloat(sin(Double(angle)))
        let px = -dy
        let py = dx
        let span = hypot(size.width, size.height)
        let along = (u - 0.15) * (span + 180)
        let across = (lane - 0.5) * span * 0.92
        let sway = freeze ? 0 : CGFloat(sin(Double(t * glyph.swaySpeed + glyph.phase * 4))) * glyph.swayAmplitude * 0.4
        let x = size.width * 0.5 + dx * along + px * (across + sway)
        let y = size.height * 0.5 + dy * along + py * (across + sway)
        return AmbientPose(point: CGPoint(x: x, y: y), rotation: glyph.rotation)
    }

    private static func orbit(_ glyph: AmbientGlyph, t: CGFloat, size: CGSize, freeze: Bool) -> AmbientPose {
        let travel = freeze ? glyph.phase : glyph.phase + glyph.speed * t * (glyph.stream == 0 ? 1 : -1)
        let theta = wrap(travel, span: 1) * .pi * 2
        let ring = 0.22 + CGFloat(glyph.band) * 0.16 + glyph.depth * 0.06
        let rx = size.width * ring
        let ry = size.height * (ring * 0.78)
        let cx = size.width * (0.5 + (glyph.stream == 0 ? -0.04 : 0.05))
        let cy = size.height * (0.5 + (glyph.band.isMultiple(of: 2) ? -0.03 : 0.04))
        let sway = freeze ? 0 : CGFloat(sin(Double(t * glyph.swaySpeed))) * glyph.swayAmplitude * 0.25
        return AmbientPose(
            point: CGPoint(x: cx + CGFloat(cos(Double(theta))) * rx + sway,
                           y: cy + CGFloat(sin(Double(theta))) * ry),
            rotation: glyph.rotation + (freeze ? 0 : CGFloat(sin(Double(theta))) * 4)
        )
    }

    private static func wrap(_ value: CGFloat, span: CGFloat) -> CGFloat {
        guard span > 0 else { return 0 }
        let remainder = value.truncatingRemainder(dividingBy: span)
        return remainder < 0 ? remainder + span : remainder
    }
}

extension Onomatopoeia {
    var backgroundLuminance: CGFloat { UIColor(hex: backgroundColor).luminance }
}
