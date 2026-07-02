import SwiftUI

/// A living flame that flickers and throws embers, growing hotter as the streak
/// climbs: cold ember → orange → gold → blue inferno.
struct StreakFlame: View {
    let streak: Int
    var size: CGFloat = 26

    /// Visual tier 0...5 from the streak length. Shared with the streak EXP
    /// multiplier (see `StreakSystem`) so the flame levels up when the
    /// multiplier does.
    private var tier: Int { StreakSystem.tier(for: streak) }

    private var colors: [Color] {
        // Uniform blue; only the alpha (a brightness cue, not hue/saturation)
        // differs for an unlit streak.
        tier == 0
            ? [Sys.accent.opacity(0.35), Sys.accent.opacity(0.2)]
            : [Sys.accent, Sys.accent]
    }

    private var glowColor: Color { tier == 0 ? .clear : Sys.accent }

    var body: some View {
        TimelineView(.animation) { timeline in
            let t = timeline.date.timeIntervalSinceReferenceDate
            // Layered flicker so it never looks like a simple pulse.
            let flick = sin(t * 9) * 0.05 + sin(t * 14 + 1.7) * 0.035 + sin(t * 21) * 0.02
            let sway = sin(t * 6.5) * 3 + sin(t * 11) * 1.5

            ZStack {
                if tier > 0 { embers(t: t) }

                Image(systemName: "flame.fill")
                    .font(.system(size: size))
                    .foregroundStyle(
                        LinearGradient(colors: colors, startPoint: .bottom, endPoint: .top)
                    )
                    .scaleEffect(x: 1 + flick * 0.6, y: 1 + flick, anchor: .bottom)
                    .rotationEffect(.degrees(sway * 0.4), anchor: .bottom)
                    .systemGlow(glowColor, radius: CGFloat(tier) * 2.2 + 2,
                                intensity: tier == 0 ? 0 : 0.8)
            }
            .frame(width: size * 1.4, height: size * 1.5)
        }
    }

    /// Small embers rising and fading above the flame; more with higher tiers.
    private func embers(t: Double) -> some View {
        Canvas { ctx, csize in
            let n = tier * 2
            for i in 0..<n {
                let seed = Double(i) * 1.37
                let cycle = (t * (0.7 + seed.truncatingRemainder(dividingBy: 0.4)) + seed)
                    .truncatingRemainder(dividingBy: 1)
                let y = csize.height * (1 - cycle)
                let x = csize.width / 2 + sin(t * 3 + seed) * (csize.width * 0.18)
                let alpha = (1 - cycle) * 0.8
                let r = 1.4 + cycle * 1.2
                ctx.fill(
                    Path(ellipseIn: CGRect(x: x - r, y: y - r, width: r * 2, height: r * 2)),
                    with: .color((colors.first ?? Sys.gold).opacity(alpha))
                )
            }
        }
    }
}

/// Status readout whose icon is the live `StreakFlame`. Optionally shows the
/// streak EXP multiplier in effect for today's quest (dimmed while ×1).
struct StreakReadout: View {
    let streak: Int
    var multiplier: Double? = nil

    var body: some View {
        VStack(spacing: 2) {
            StreakFlame(streak: streak, size: 22)
                .frame(height: 28)
            Text("STREAK")
                .font(Sys.mono(9, weight: .semibold))
                .tracking(1.5)
                .foregroundStyle(Sys.textDim)
            Text("\(streak)")
                .font(Sys.mono(20, weight: .bold))
                .foregroundStyle(Sys.text)
                .systemGlow(streak > 0 ? Sys.gold : .clear, radius: 6)
                .minimumScaleFactor(0.6)
                .lineLimit(1)
            if let multiplier {
                Text("\(StreakSystem.multiplierLabel(multiplier)) EXP")
                    .font(Sys.mono(9, weight: .semibold))
                    .tracking(0.5)
                    .foregroundStyle(Sys.accent.opacity(multiplier > 1 ? 0.9 : 0.4))
                    .systemGlow(Sys.accent, radius: multiplier > 1 ? 3 : 0,
                                intensity: multiplier > 1 ? 0.5 : 0)
            }
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 8)
        .background {
            AngularCutRect(cut: 6)
                .fill(Sys.gold.opacity(streak > 0 ? 0.06 : 0.03))
                .overlay(AngularCutRect(cut: 6).stroke(Sys.gold.opacity(0.45), lineWidth: 1))
        }
    }
}
