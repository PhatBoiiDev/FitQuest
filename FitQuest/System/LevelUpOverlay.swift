import SwiftUI

/// Full-screen "LEVEL UP" sequence: dimming, rotating god-rays, expanding
/// shockwave rings, a radial particle burst, and the headline text slamming in.
struct LevelUpOverlay: View {
    let level: Int
    var onFinished: () -> Void

    @State private var dim = 0.0
    @State private var textIn = false
    @State private var ringPhase: [Double] = [0, 0, 0]
    @State private var burst = false

    private struct Spark { let angle: Double; let dist: Double; let size: Double; let delay: Double }
    private let sparks: [Spark] = {
        var rng = SystemRandom(seed: 0xBEEF)
        return (0..<48).map { i in
            Spark(angle: Double(i) / 48 * 6.283 + rng.next() * 0.3,
                  dist: 120 + rng.next() * 220,
                  size: 2 + rng.next() * 4,
                  delay: rng.next() * 0.15)
        }
    }()

    var body: some View {
        GeometryReader { geo in
            let center = CGPoint(x: geo.size.width / 2, y: geo.size.height / 2)
            ZStack {
                // Span generously past the largest screen dimension so the VFX
                // fully covers any iPhone (15 → Pro Max → newer/larger).
                let span = max(geo.size.width, geo.size.height) * 2.0

                RadialGradient(colors: [Sys.deepBlue.opacity(0.5 * dim), .black.opacity(0.82 * dim)],
                               center: .center, startRadius: 10, endRadius: span * 0.55)
                    .ignoresSafeArea()

                godRays.frame(width: span, height: span).position(center)

                // Expanding shockwave rings
                ForEach(ringPhase.indices, id: \.self) { i in
                    Circle()
                        .stroke(Sys.accentBright, lineWidth: 3)
                        .frame(width: 60, height: 60)
                        .scaleEffect(1 + ringPhase[i] * 9)
                        .opacity((1 - ringPhase[i]) * 0.8)
                        .systemGlow(Sys.accent, radius: 12)
                        .position(center)
                }

                // Particle burst
                ForEach(sparks.indices, id: \.self) { i in
                    let s = sparks[i]
                    Circle()
                        .fill(Sys.accentBright)
                        .frame(width: s.size, height: s.size)
                        .systemGlow(Sys.accent, radius: 6)
                        .position(
                            x: center.x + cos(s.angle) * (burst ? s.dist : 0),
                            y: center.y + sin(s.angle) * (burst ? s.dist : 0)
                        )
                        .opacity(burst ? 0 : 1)
                }

                // Headline
                VStack(spacing: 8) {
                    Text("LEVEL UP")
                        .font(Sys.display(48, weight: .black))
                        .tracking(6)
                        .foregroundStyle(Sys.text)
                        .systemGlow(Sys.accent, radius: 18, intensity: 1)
                    Text("LV \(level)")
                        .font(Sys.mono(26, weight: .bold))
                        .tracking(8)
                        .foregroundStyle(Sys.accentBright)
                        .systemGlow(Sys.accent, radius: 12)
                }
                .scaleEffect(textIn ? 1 : 0.4)
                .opacity(textIn ? 1 : 0)
                .position(center)
            }
        }
        .onAppear(perform: run)
        .onTapGesture { dismiss() }
    }

    private var godRays: some View {
        TimelineView(.animation) { timeline in
            let t = timeline.date.timeIntervalSinceReferenceDate
            Canvas { ctx, size in
                let c = CGPoint(x: size.width / 2, y: size.height / 2)
                let len = max(size.width, size.height)   // reach the frame edges on any device
                let rays = 16
                for i in 0..<rays {
                    let a = Double(i) / Double(rays) * 6.283 + t * 0.25
                    var path = Path()
                    let spread = 0.12
                    path.move(to: c)
                    path.addLine(to: CGPoint(x: c.x + cos(a - spread) * len, y: c.y + sin(a - spread) * len))
                    path.addLine(to: CGPoint(x: c.x + cos(a + spread) * len, y: c.y + sin(a + spread) * len))
                    path.closeSubpath()
                    ctx.fill(path, with: .color(Sys.accent.opacity(0.07 * dim)))
                }
            }
        }
        .blendMode(.plusLighter)
        .allowsHitTesting(false)
    }

    private func run() {
        Haptic.success()
        SoundManager.shared.play(.levelUp)
        withAnimation(.easeOut(duration: 0.3)) { dim = 1 }
        withAnimation(.spring(response: 0.45, dampingFraction: 0.5).delay(0.1)) { textIn = true }
        withAnimation(.easeOut(duration: 1.1)) { burst = true }
        for i in ringPhase.indices {
            withAnimation(.easeOut(duration: 1.0).delay(Double(i) * 0.18)) { ringPhase[i] = 1 }
        }
        DispatchQueue.main.asyncAfter(deadline: .now() + 2.6) { dismiss() }
    }

    private func dismiss() {
        withAnimation(.easeIn(duration: 0.3)) { dim = 0; textIn = false }
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.3, execute: onFinished)
    }
}
