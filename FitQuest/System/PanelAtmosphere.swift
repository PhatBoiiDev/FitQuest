import SwiftUI

// MARK: - Panel style

/// How much ambient "life" a `SystemPanel` renders. Tuned so many panels can
/// be on screen at once (Status screen) without frame hitches:
/// every animated element of a panel — scan band, border shimmer, edge motes —
/// is drawn in ONE shared TimelineView/Canvas pass, so a panel never costs
/// more than a single redraw ticker regardless of style.
enum SystemPanelStyle {
    /// Fully static — border texture only, no animation ticker at all.
    /// For dense contexts (list rows, grids of small panels).
    case quiet
    /// Static texture + the shared animated pass (scan band + a slow energy
    /// shimmer traveling along the border). The default; same ticker count
    /// per panel as before this style existed.
    case standard
    /// Everything in `.standard` plus a few tiny motes drifting up along the
    /// panel's edges. Reserved for hero panels (one or two per screen).
    case prominent
}

// MARK: - Static border texture

/// Faint segmented tick marks along the top and bottom edges — the "machined"
/// detail on Solo Leveling's System windows. Pure static Shape: nearly free.
struct PanelEdgeTicks: Shape {
    var spacing: CGFloat = 26
    var length: CGFloat = 3
    /// Keeps ticks clear of the corner brackets.
    var cornerClear: CGFloat = 24

    func path(in rect: CGRect) -> Path {
        var p = Path()
        var x = rect.minX + cornerClear
        while x <= rect.maxX - cornerClear {
            p.move(to: CGPoint(x: x, y: rect.minY))
            p.addLine(to: CGPoint(x: x, y: rect.minY + length))
            p.move(to: CGPoint(x: x, y: rect.maxY))
            p.addLine(to: CGPoint(x: x, y: rect.maxY - length))
            x += spacing
        }
        return p
    }
}

// MARK: - Live overlay (one Canvas pass per panel)

/// The single animated layer of a `SystemPanel`. Draws, in one Canvas:
///  1. the slow descending scan-highlight band (previously `ScanlineOverlay`),
///  2. a faint energy shimmer that travels along the border path,
///  3. (`.prominent` only) a few tiny motes drifting upward along the edges.
///
/// All geometry inputs (mote positions, speeds, phases) are precomputed in
/// `init` with a deterministic per-panel seed, so there are no per-frame
/// allocations beyond the trimmed border segments, and neighboring panels
/// never animate in sync.
struct PanelLiveOverlay: View {
    var accent: Color
    var showMotes: Bool

    private struct EdgeMote {
        var x: Double        // 0...1 across width, biased toward the side edges
        var phase: Double    // 0...1 cycle offset
        var speed: Double    // rise cycles per second
        var size: Double     // dot radius in points
        var sway: Double     // horizontal sway amplitude in points
        var swayRate: Double // sway angular speed
    }

    private let motes: [EdgeMote]
    private let phase: Double // per-panel time offset so panels don't sync

    private static let moteCount = 6
    private static let shimmerPeriod = 9.0
    private static let bandPeriod = 5.0

    init(accent: Color, showMotes: Bool, seedText: String?) {
        self.accent = accent
        self.showMotes = showMotes
        var rng = SystemRandom(seed: Self.seed(from: seedText ?? "SYSTEM"))
        self.phase = rng.next()
        self.motes = (0..<Self.moteCount).map { _ in
            let side = rng.next()
            return EdgeMote(
                // Hug the left or right edge band of the panel.
                x: side < 0.5 ? 0.03 + side * 0.18 : 0.79 + side * 0.18,
                phase: rng.next(),
                speed: 1.0 / (9.0 + rng.next() * 6.0), // full rise in 9–15 s
                size: 0.7 + rng.next() * 1.0,
                sway: 1.5 + rng.next() * 2.0,
                swayRate: 0.3 + rng.next() * 0.5
            )
        }
    }

    var body: some View {
        TimelineView(.animation(minimumInterval: 1.0 / 30.0)) { timeline in
            Canvas { ctx, size in
                let t = timeline.date.timeIntervalSinceReferenceDate + phase * 60
                drawScanBand(ctx, size: size, t: t)
                drawBorderShimmer(ctx, size: size, t: t)
                if showMotes { drawMotes(ctx, size: size, t: t) }
            }
        }
        .allowsHitTesting(false)
        .blendMode(.plusLighter)
    }

    // MARK: Scan band

    /// Slow descending highlight band (same look as the old ScanlineOverlay;
    /// the old black hairlines were invisible under .plusLighter and are gone).
    private func drawScanBand(_ ctx: GraphicsContext, size: CGSize, t: Double) {
        let progress = (t.truncatingRemainder(dividingBy: Self.bandPeriod)) / Self.bandPeriod
        let bandY = CGFloat(progress) * (size.height + 120) - 60
        let band = CGRect(x: 0, y: bandY, width: size.width, height: 90)
        ctx.fill(
            Path(band),
            with: .linearGradient(
                Gradient(colors: [.clear, accent.opacity(0.03), .clear]),
                startPoint: CGPoint(x: 0, y: bandY),
                endPoint: CGPoint(x: 0, y: bandY + 90)
            )
        )
    }

    // MARK: Border shimmer

    /// A dim pulse of energy that travels the border perimeter with a fading
    /// tail — the border reads as "live", not just drawn.
    private func drawBorderShimmer(_ ctx: GraphicsContext, size: CGSize, t: Double) {
        let rect = CGRect(origin: .zero, size: size).insetBy(dx: 0.75, dy: 0.75)
        guard rect.width > 8, rect.height > 8 else { return }
        let border = Path(roundedRect: rect, cornerRadius: 4)
        let head = (t / Self.shimmerPeriod).truncatingRemainder(dividingBy: 1)
        // Head + two tail segments of decreasing opacity.
        strokeWrapped(ctx, border, from: head - 0.020, to: head, opacity: 0.30)
        strokeWrapped(ctx, border, from: head - 0.060, to: head - 0.020, opacity: 0.13)
        strokeWrapped(ctx, border, from: head - 0.120, to: head - 0.060, opacity: 0.05)
    }

    /// Strokes a trimmed sub-range of `path`, wrapping around 1 → 0.
    private func strokeWrapped(_ ctx: GraphicsContext, _ path: Path,
                               from: Double, to: Double, opacity: Double) {
        var f = from.truncatingRemainder(dividingBy: 1); if f < 0 { f += 1 }
        var e = to.truncatingRemainder(dividingBy: 1); if e < 0 { e += 1 }
        let color = accent.opacity(opacity)
        if f <= e {
            ctx.stroke(path.trimmedPath(from: f, to: e), with: .color(color), lineWidth: 1)
        } else {
            ctx.stroke(path.trimmedPath(from: f, to: 1), with: .color(color), lineWidth: 1)
            ctx.stroke(path.trimmedPath(from: 0, to: e), with: .color(color), lineWidth: 1)
        }
    }

    // MARK: Edge motes

    /// Sparse, tiny motes drifting upward along the panel edges — the "living
    /// hologram" dust of the anime's System windows. Fade in near the bottom,
    /// out before the top, so the panel clip never pops them.
    private func drawMotes(_ ctx: GraphicsContext, size: CGSize, t: Double) {
        for m in motes {
            let p = (m.phase + t * m.speed).truncatingRemainder(dividingBy: 1)
            let envelope = sin(.pi * p)
            let alpha = 0.40 * envelope
            guard alpha > 0.02 else { continue }
            let yy = size.height * (1 - p)
            let xx = m.x * size.width + sin(t * m.swayRate + m.phase * 6.283) * m.sway
            let r = m.size
            ctx.fill(
                Path(ellipseIn: CGRect(x: xx - r, y: yy - r, width: r * 2, height: r * 2)),
                with: .color(accent.opacity(alpha))
            )
            // Soft halo.
            let hr = r * 3
            ctx.fill(
                Path(ellipseIn: CGRect(x: xx - hr, y: yy - hr, width: hr * 2, height: hr * 2)),
                with: .color(accent.opacity(alpha * 0.10))
            )
        }
    }

    // MARK: Seed

    /// Stable FNV-1a hash (String.hashValue is randomized per launch).
    private static func seed(from text: String) -> UInt64 {
        var h: UInt64 = 0xcbf29ce484222325
        for b in text.utf8 { h = (h ^ UInt64(b)) &* 0x100000001b3 }
        return h == 0 ? 0x51 : h
    }
}
