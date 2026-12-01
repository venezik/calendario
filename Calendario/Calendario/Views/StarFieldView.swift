//
//  StarFieldView.swift
//  Calendario
//
//  Created by Yaroslav on 8/10/25.
//

import SwiftUI

/// An animated night sky drawn with Canvas:
///  • most stars hold steady or twinkle softly,
///  • a few "glow" stars slowly swell with a halo and a four-point sparkle, then fade back,
///  • shooting stars streak across the upper sky every few seconds.
///
/// Star positions are generated once and kept in @State, so the sky doesn't
/// jump when the parent re-renders. Shooting stars are derived from the clock
/// (no timers or state), and everything holds still when Reduce Motion is on.
struct StarField: View {
    struct Style {
        var starCount: Int
        /// Share of stars that glow up and down with a halo.
        var glowingShare: Double
        /// Share of the remaining stars that twinkle noticeably.
        var twinklingShare: Double
        /// Average seconds between shooting stars, or nil for none.
        var shootingStarInterval: Double?
        var shootingStarBrightness: Double

        /// Sign-in screens: the full show.
        static let hero = Style(starCount: 110, glowingShare: 0.11, twinklingShare: 0.3,
                                shootingStarInterval: 3.2, shootingStarBrightness: 1)
        /// Behind app content: calmer, so it never competes with the UI.
        static let ambient = Style(starCount: 60, glowingShare: 0.08, twinklingShare: 0.2,
                                   shootingStarInterval: 11, shootingStarBrightness: 0.75)
    }

    var style: Style
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var sky: Sky

    init(style: Style = .hero) {
        self.style = style
        _sky = State(initialValue: Sky(style: style))
    }

    var body: some View {
        TimelineView(.animation(minimumInterval: 1 / 30, paused: reduceMotion)) { timeline in
            Canvas { context, size in
                let time = timeline.date.timeIntervalSinceReferenceDate
                sky.drawStars(in: context, size: size, time: time, animated: !reduceMotion)
                if !reduceMotion, let interval = style.shootingStarInterval {
                    sky.drawShootingStars(in: context, size: size, time: time,
                                          interval: interval, brightness: style.shootingStarBrightness)
                }
            }
        }
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }
}

// MARK: - Sky model and drawing

private struct Sky {
    enum Kind { case steady, twinkle, glow }

    struct Star {
        var x: CGFloat              // 0…1 of the width
        var y: CGFloat              // 0…1 of the height
        var radius: CGFloat
        var brightness: Double
        var tint: Color
        var kind: Kind
        var period: Double          // seconds per pulse
        var phase: Double
    }

    let stars: [Star]
    let seed: UInt64

    init(style: StarField.Style) {
        seed = UInt64.random(in: 1...UInt64.max)
        stars = (0..<style.starCount).map { _ in
            let roll = Double.random(in: 0...1)
            let kind: Kind = roll < style.glowingShare ? .glow
                : roll < style.glowingShare + style.twinklingShare ? .twinkle
                : .steady
            let tintRoll = Double.random(in: 0...1)
            let tint: Color = tintRoll < 0.15 ? Color(red: 0.80, green: 0.87, blue: 1.0)     // cool blue-white
                : tintRoll < 0.28 ? Color(red: 1.0, green: 0.92, blue: 0.80)                 // warm, like the moon
                : .white
            return Star(
                x: .random(in: 0...1),
                y: .random(in: 0...1),
                radius: kind == .glow ? .random(in: 1.1...1.6) : .random(in: 0.5...1.1),
                brightness: kind == .glow ? 1 : .random(in: 0.4...0.95),
                tint: tint,
                kind: kind,
                period: kind == .glow ? .random(in: 3.5...7.5) : .random(in: 1.8...4.5),
                phase: .random(in: 0...(2 * .pi))
            )
        }
    }

    // MARK: Stars

    func drawStars(in context: GraphicsContext, size: CGSize, time: TimeInterval, animated: Bool) {
        for star in stars {
            let center = CGPoint(x: star.x * size.width, y: star.y * size.height)
            // 0…1 wave; when still (Reduce Motion), freeze at a pleasant middle value.
            let wave = animated ? 0.5 + 0.5 * sin(time * 2 * .pi / star.period + star.phase) : 0.55

            switch star.kind {
            case .steady:
                dot(in: context, at: center, radius: star.radius, color: star.tint,
                    opacity: star.brightness * (0.85 + 0.15 * wave))

            case .twinkle:
                dot(in: context, at: center, radius: star.radius, color: star.tint,
                    opacity: star.brightness * (0.25 + 0.75 * wave))

            case .glow:
                // Squaring the wave keeps the star dim most of the time with a slower,
                // softer bloom at the peak: it "glows up" and "glows down".
                let pulse = wave * wave
                halo(in: context, at: center, radius: star.radius * (4 + 7 * pulse),
                     color: star.tint, opacity: 0.12 + 0.38 * pulse)
                if pulse > 0.15 {
                    sparkle(in: context, at: center, length: star.radius * (3 + 11 * pulse),
                            color: star.tint, opacity: 0.75 * pulse)
                }
                dot(in: context, at: center, radius: star.radius * (0.9 + 0.35 * pulse),
                    color: .white, opacity: 0.65 + 0.35 * pulse)
            }
        }
    }

    // MARK: Shooting stars

    /// Time is split into slots of `interval` seconds; each slot may hold one meteor
    /// whose path and timing come from a hash of the slot number, so the sky needs no state.
    func drawShootingStars(in context: GraphicsContext, size: CGSize, time: TimeInterval,
                           interval: Double, brightness: Double) {
        let current = Int64(floor(time / interval))
        for slot in [current - 1, current] {
            guard random(slot, 0) > 0.22 else { continue }      // leave some slots empty for an irregular rhythm

            let duration = 0.75 + random(slot, 1) * 0.65
            let start = Double(slot) * interval + random(slot, 2) * max(interval - duration, 0)
            let progress = (time - start) / duration
            guard progress >= 0, progress <= 1 else { continue }

            // Mostly shallow diagonal streaks, heading left or right.
            let heading: CGFloat = random(slot, 3) < 0.5 ? 1 : -1
            let angle = (14 + random(slot, 4) * 24) * .pi / 180
            let direction = CGVector(dx: cos(angle) * heading, dy: sin(angle))
            let origin = CGPoint(
                x: size.width * (heading > 0 ? 0.02 + random(slot, 5) * 0.55 : 0.43 + random(slot, 5) * 0.55),
                y: size.height * (0.02 + random(slot, 6) * 0.38)
            )
            let travel = max(size.width, size.height) * (0.28 + random(slot, 7) * 0.22)

            // Fast at first, easing out as it burns up.
            let eased = 1 - pow(1 - progress, 1.7)
            let head = origin + direction * (travel * eased)
            let tailLength = (60 + random(slot, 8) * 90) * min(1, progress * 3.5) * (1 - 0.35 * progress)
            let tail = head - direction * tailLength
            let alpha = pow(sin(.pi * progress), 0.8) * brightness

            var trail = Path()
            trail.move(to: tail)
            trail.addLine(to: head)
            context.stroke(
                trail,
                with: .linearGradient(
                    Gradient(stops: [
                        .init(color: .clear, location: 0),
                        .init(color: Theme.accent.opacity(alpha * 0.45), location: 0.55),
                        .init(color: .white.opacity(alpha), location: 1),
                    ]),
                    startPoint: tail, endPoint: head),
                style: StrokeStyle(lineWidth: 1.6, lineCap: .round)
            )
            halo(in: context, at: head, radius: 7, color: .white, opacity: alpha * 0.7)
            dot(in: context, at: head, radius: 1.3, color: .white, opacity: alpha)
        }
    }

    // MARK: Primitives

    private func dot(in context: GraphicsContext, at center: CGPoint, radius: CGFloat, color: Color, opacity: Double) {
        let rect = CGRect(x: center.x - radius, y: center.y - radius, width: radius * 2, height: radius * 2)
        context.fill(Path(ellipseIn: rect), with: .color(color.opacity(opacity)))
    }

    private func halo(in context: GraphicsContext, at center: CGPoint, radius: CGFloat, color: Color, opacity: Double) {
        let rect = CGRect(x: center.x - radius, y: center.y - radius, width: radius * 2, height: radius * 2)
        context.fill(
            Path(ellipseIn: rect),
            with: .radialGradient(Gradient(colors: [color.opacity(opacity), color.opacity(0)]),
                                  center: center, startRadius: 0, endRadius: radius)
        )
    }

    /// Thin horizontal and vertical rays that fade toward their tips.
    private func sparkle(in context: GraphicsContext, at center: CGPoint, length: CGFloat, color: Color, opacity: Double) {
        for axis in [CGVector(dx: 1, dy: 0), CGVector(dx: 0, dy: 1)] {
            let from = center - axis * length
            let to = center + axis * length
            var ray = Path()
            ray.move(to: from)
            ray.addLine(to: to)
            context.stroke(
                ray,
                with: .linearGradient(
                    Gradient(stops: [
                        .init(color: .clear, location: 0),
                        .init(color: color.opacity(opacity), location: 0.5),
                        .init(color: .clear, location: 1),
                    ]),
                    startPoint: from, endPoint: to),
                lineWidth: 0.8
            )
        }
    }

    /// Deterministic 0..<1 value for a (slot, salt) pair: splitmix64 hashing.
    private func random(_ slot: Int64, _ salt: UInt64) -> Double {
        var z = (UInt64(bitPattern: slot) &* 0x9E37_79B9_7F4A_7C15) ^ (salt &* 0xD1B5_4A32_D192_ED03) ^ seed
        z = (z ^ (z >> 30)) &* 0xBF58_476D_1CE4_E5B9
        z = (z ^ (z >> 27)) &* 0x94D0_49BB_1331_11EB
        z ^= z >> 31
        return Double(z >> 11) / Double(UInt64(1) << 53)
    }
}

private func + (point: CGPoint, vector: CGVector) -> CGPoint {
    CGPoint(x: point.x + vector.dx, y: point.y + vector.dy)
}

private func - (point: CGPoint, vector: CGVector) -> CGPoint {
    CGPoint(x: point.x - vector.dx, y: point.y - vector.dy)
}

private func * (vector: CGVector, scale: CGFloat) -> CGVector {
    CGVector(dx: vector.dx * scale, dy: vector.dy * scale)
}

#Preview("Hero") {
    ZStack {
        Theme.sky.ignoresSafeArea()
        StarField(style: .hero).ignoresSafeArea()
    }
}

#Preview("Ambient") {
    NightBackground()
}
