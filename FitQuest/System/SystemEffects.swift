import SwiftUI

// MARK: - Glow

extension View {
    /// Layered neon glow used on text, icons, and strokes.
    func systemGlow(_ color: Color = Sys.accent, radius: CGFloat = 8, intensity: Double = 0.9) -> some View {
        self
            .shadow(color: color.opacity(intensity), radius: radius * 0.5)
            .shadow(color: color.opacity(intensity * 0.7), radius: radius)
            .shadow(color: color.opacity(intensity * 0.4), radius: radius * 1.8)
    }
}

// MARK: - Corner brackets

/// The four L-shaped corner brackets that frame Solo Leveling's windows.
struct CornerBrackets: Shape {
    var length: CGFloat = 18
    var inset: CGFloat = 0

    func path(in rect: CGRect) -> Path {
        var p = Path()
        let r = rect.insetBy(dx: inset, dy: inset)
        let l = length
        // Top-left
        p.move(to: CGPoint(x: r.minX, y: r.minY + l)); p.addLine(to: CGPoint(x: r.minX, y: r.minY)); p.addLine(to: CGPoint(x: r.minX + l, y: r.minY))
        // Top-right
        p.move(to: CGPoint(x: r.maxX - l, y: r.minY)); p.addLine(to: CGPoint(x: r.maxX, y: r.minY)); p.addLine(to: CGPoint(x: r.maxX, y: r.minY + l))
        // Bottom-right
        p.move(to: CGPoint(x: r.maxX, y: r.maxY - l)); p.addLine(to: CGPoint(x: r.maxX, y: r.maxY)); p.addLine(to: CGPoint(x: r.maxX - l, y: r.maxY))
        // Bottom-left
        p.move(to: CGPoint(x: r.minX + l, y: r.maxY)); p.addLine(to: CGPoint(x: r.minX, y: r.maxY)); p.addLine(to: CGPoint(x: r.minX, y: r.maxY - l))
        return p
    }
}

// MARK: - Scanlines

/// Faint horizontal CRT scanlines plus a slow descending highlight band.
struct ScanlineOverlay: View {
    var spacing: CGFloat = 4
    var lineOpacity: Double = 0.035

    var body: some View {
        TimelineView(.animation(minimumInterval: 1.0 / 30.0)) { timeline in
            Canvas { ctx, size in
                // Static scanlines
                var y: CGFloat = 0
                while y < size.height {
                    let rect = CGRect(x: 0, y: y, width: size.width, height: 1)
                    ctx.fill(Path(rect), with: .color(.black.opacity(lineOpacity)))
                    y += spacing
                }
                // Moving highlight band
                let t = timeline.date.timeIntervalSinceReferenceDate
                let period = 5.0
                let progress = (t.truncatingRemainder(dividingBy: period)) / period
                let bandY = CGFloat(progress) * (size.height + 120) - 60
                let band = CGRect(x: 0, y: bandY, width: size.width, height: 90)
                ctx.fill(
                    Path(band),
                    with: .linearGradient(
                        Gradient(colors: [.clear, Sys.accent.opacity(0.03), .clear]),
                        startPoint: CGPoint(x: 0, y: bandY),
                        endPoint: CGPoint(x: 0, y: bandY + 90)
                    )
                )
            }
        }
        .allowsHitTesting(false)
        .blendMode(.plusLighter)
    }
}

// MARK: - Flicker

/// Subtle hologram flicker — random brief dips in opacity.
struct FlickerModifier: ViewModifier {
    @State private var opacity: Double = 1
    func body(content: Content) -> some View {
        content
            .opacity(opacity)
            .task {
                while !Task.isCancelled {
                    try? await Task.sleep(nanoseconds: UInt64.random(in: 1_500_000_000...4_500_000_000))
                    withAnimation(.easeInOut(duration: 0.06)) { opacity = 0.78 }
                    try? await Task.sleep(nanoseconds: 60_000_000)
                    withAnimation(.easeInOut(duration: 0.10)) { opacity = 1 }
                }
            }
    }
}

extension View {
    func hologramFlicker() -> some View { modifier(FlickerModifier()) }
}

// MARK: - Haptics

enum Haptic {
    /// Master switch for haptics. Disabled for now (to be fine-tuned later);
    /// flip to `true` to bring vibrations back.
    static var enabled = false

    static func tap() {
        guard enabled else { return }
        #if canImport(UIKit)
        UIImpactFeedbackGenerator(style: .rigid).impactOccurred()
        #endif
    }
    static func heavy() {
        guard enabled else { return }
        #if canImport(UIKit)
        UIImpactFeedbackGenerator(style: .heavy).impactOccurred()
        #endif
    }
    static func success() {
        guard enabled else { return }
        #if canImport(UIKit)
        UINotificationFeedbackGenerator().notificationOccurred(.success)
        #endif
    }
}
