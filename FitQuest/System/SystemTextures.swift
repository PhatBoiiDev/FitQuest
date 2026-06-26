import SwiftUI

/// A faint sci-fi HUD grid that slowly drifts upward — sits behind the UI to
/// give the void depth without hurting contrast. Very low opacity blue on black.
struct SystemGridTexture: View {
    var spacing: CGFloat = 48
    var color: Color = Sys.accent
    var lineOpacity: Double = 0.05
    var nodeOpacity: Double = 0.10

    var body: some View {
        TimelineView(.animation(minimumInterval: 1.0 / 20.0)) { timeline in
            Canvas { ctx, size in
                let t = timeline.date.timeIntervalSinceReferenceDate
                let drift = CGFloat(t * 6).truncatingRemainder(dividingBy: spacing)

                var linePath = Path()
                // Verticals
                var x: CGFloat = -spacing
                while x <= size.width + spacing {
                    linePath.move(to: CGPoint(x: x, y: 0))
                    linePath.addLine(to: CGPoint(x: x, y: size.height))
                    x += spacing
                }
                // Horizontals (drifting up)
                var y: CGFloat = -spacing + drift
                while y <= size.height + spacing {
                    linePath.move(to: CGPoint(x: 0, y: y))
                    linePath.addLine(to: CGPoint(x: size.width, y: y))
                    y += spacing
                }
                ctx.stroke(linePath, with: .color(color.opacity(lineOpacity)), lineWidth: 0.75)

                // Brighter nodes at a sparse subset of intersections.
                var nodes = Path()
                var gx: CGFloat = 0
                var col = 0
                while gx <= size.width + spacing {
                    var gy: CGFloat = -spacing + drift
                    var row = 0
                    while gy <= size.height + spacing {
                        if (col + row) % 3 == 0 {
                            nodes.addEllipse(in: CGRect(x: gx - 1, y: gy - 1, width: 2, height: 2))
                        }
                        gy += spacing; row += 1
                    }
                    gx += spacing; col += 1
                }
                ctx.fill(nodes, with: .color(color.opacity(nodeOpacity)))
            }
        }
        .allowsHitTesting(false)
        .blendMode(.plusLighter)
    }
}

/// A static dot-matrix texture for panel interiors — the "fabricated surface"
/// look of Solo Leveling's System windows.
struct DotGridTexture: View {
    var spacing: CGFloat = 14
    var color: Color = Sys.accent
    var dotOpacity: Double = 0.06

    var body: some View {
        Canvas { ctx, size in
            var dots = Path()
            var y: CGFloat = spacing / 2
            while y < size.height {
                var x: CGFloat = spacing / 2
                while x < size.width {
                    dots.addEllipse(in: CGRect(x: x - 0.7, y: y - 0.7, width: 1.4, height: 1.4))
                    x += spacing
                }
                y += spacing
            }
            ctx.fill(dots, with: .color(color.opacity(dotOpacity)))
        }
        .allowsHitTesting(false)
        .blendMode(.plusLighter)
    }
}
