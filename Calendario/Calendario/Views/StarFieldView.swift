//
//  StarFieldView.swift
//  Calendario
//
//  Created by Yaroslav on 8/10/25.
//

import SwiftUI

/// A field of stars drawn with Canvas. Positions are generated once and kept
/// in @State, so the sky stays put when the parent view re-renders
/// (e.g. while typing in the login form). Optionally twinkles.
struct StarField: View {
    var twinkle = false
    @State private var stars: [Star]

    init(starCount: Int = 100, twinkle: Bool = false) {
        self.twinkle = twinkle
        _stars = State(initialValue: (0..<starCount).map { _ in Star.random() })
    }

    var body: some View {
        if twinkle {
            TimelineView(.animation(minimumInterval: 1 / 12)) { timeline in
                canvas(time: timeline.date.timeIntervalSinceReferenceDate)
            }
        } else {
            canvas(time: nil)
        }
    }

    private func canvas(time: TimeInterval?) -> some View {
        Canvas { context, size in
            for star in stars {
                var opacity = star.opacity
                if let time {
                    opacity *= 0.65 + 0.35 * sin(time * star.speed + star.phase)
                }
                let rect = CGRect(x: star.x * size.width, y: star.y * size.height, width: star.size, height: star.size)
                context.fill(Path(ellipseIn: rect), with: .color(.white.opacity(opacity)))
            }
        }
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }

    private struct Star {
        var x: CGFloat
        var y: CGFloat
        var size: CGFloat
        var opacity: Double
        var speed: Double
        var phase: Double

        static func random() -> Star {
            Star(x: .random(in: 0...1),
                 y: .random(in: 0...1),
                 size: .random(in: 1...2.2),
                 opacity: .random(in: 0.45...1),
                 speed: .random(in: 0.8...2.4),
                 phase: .random(in: 0...(2 * .pi)))
        }
    }
}

#Preview {
    ZStack {
        Color.black.ignoresSafeArea()
        StarField(twinkle: true).ignoresSafeArea()
    }
}
