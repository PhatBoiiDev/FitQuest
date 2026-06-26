import SwiftUI

/// Ambient atmosphere behind the UI: drifting "mana" motes in two depth layers,
/// a few brighter twinkling sparks, and occasional rising energy streaks — the
/// Solo Leveling System "charged air." Pure Canvas for cheap, smooth animation.
struct ParticleField: View {
    var count: Int = 44
    var color: Color = Sys.accent
    var streakCount: Int = 7

    private struct Mote {
        var x: Double          // 0...1
        var baseY: Double      // 0...1
        var speed: Double      // fraction of height per second
        var size: Double
        var drift: Double      // horizontal sway amplitude
        var phase: Double
        var twinkle: Double
        var bright: Bool       // brighter, sharper sparks
    }

    private struct Streak {
        var x: Double
        var baseY: Double
        var speed: Double
        var length: Double     // fraction of height
        var width: Double
        var phase: Double
    }

    private let motes: [Mote]
    private let streaks: [Streak]

    init(count: Int = 44, color: Color = Sys.accent, streakCount: Int = 7) {
        self.count = count
        self.color = color
        self.streakCount = streakCount
        var rng = SystemRandom(seed: 0xA11CE)
        self.motes = (0..<count).map { i in
            Mote(
                x: rng.next(),
                baseY: rng.next(),
                speed: 0.010 + rng.next() * 0.06,
                size: 0.8 + rng.next() * 3.0,
                drift: rng.next() * 0.05,
                phase: rng.next() * 6.283,
                twinkle: 1.0 + rng.next() * 2.4,
                bright: i % 6 == 0
            )
        }
        var rng2 = SystemRandom(seed: 0x5712E)
        self.streaks = (0..<streakCount).map { _ in
            Streak(
                x: rng2.next(),
                baseY: rng2.next(),
                speed: 0.06 + rng2.next() * 0.10,
                length: 0.05 + rng2.next() * 0.10,
                width: 1.0 + rng2.next() * 1.4,
                phase: rng2.next() * 6.283
            )
        }
    }

    var body: some View {
        TimelineView(.animation) { timeline in
            Canvas { ctx, size in
                let t = timeline.date.timeIntervalSinceReferenceDate

                // Rising energy streaks (thin vertical light with a fading tail).
                for s in streaks {
                    let y = (s.baseY - (t * s.speed)).truncatingRemainder(dividingBy: 1)
                    let yy = (y < 0 ? y + 1 : y) * size.height
                    let xx = (s.x + sin(t * 0.4 + s.phase) * 0.02) * size.width
                    let len = s.length * size.height
                    let pulse = 0.35 + 0.45 * (0.5 + 0.5 * sin(t * 1.3 + s.phase))
                    let rect = CGRect(x: xx - s.width / 2, y: yy, width: s.width, height: len)
                    ctx.fill(
                        Path(rect),
                        with: .linearGradient(
                            Gradient(colors: [color.opacity(0), color.opacity(0.55 * pulse), color.opacity(0)]),
                            startPoint: CGPoint(x: xx, y: yy),
                            endPoint: CGPoint(x: xx, y: yy + len)
                        )
                    )
                }

                // Drifting motes + brighter sparks.
                for m in motes {
                    let y = (m.baseY - (t * m.speed)).truncatingRemainder(dividingBy: 1)
                    let yy = (y < 0 ? y + 1 : y) * size.height
                    let xx = (m.x + sin(t * 0.6 + m.phase) * m.drift) * size.width
                    let tw = 0.5 + 0.5 * sin(t * m.twinkle + m.phase)
                    let alpha = (m.bright ? 0.30 + 0.45 * tw : 0.10 + 0.22 * tw)
                    let r = m.size
                    let rect = CGRect(x: xx - r, y: yy - r, width: r * 2, height: r * 2)
                    ctx.fill(Path(ellipseIn: rect), with: .color((m.bright ? Sys.accentBright : color).opacity(alpha)))
                    // soft halo
                    let hr = r * (m.bright ? 4 : 3)
                    ctx.fill(
                        Path(ellipseIn: CGRect(x: xx - hr, y: yy - hr, width: hr * 2, height: hr * 2)),
                        with: .color(color.opacity(alpha * (m.bright ? 0.14 : 0.08)))
                    )
                }
            }
        }
        .allowsHitTesting(false)
        .blendMode(.plusLighter)
    }
}

/// Tiny deterministic RNG so the field looks identical every launch.
struct SystemRandom {
    private var state: UInt64
    init(seed: UInt64) { state = seed == 0 ? 0x9E3779B97F4A7C15 : seed }
    mutating func next() -> Double {
        state ^= state << 13; state ^= state >> 7; state ^= state << 17
        return Double(state % 1_000_000) / 1_000_000.0
    }
}
