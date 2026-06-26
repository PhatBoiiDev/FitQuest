import SwiftUI

/// Angular holographic button. Brightens and scales down on press. The glow is
/// static (not animated) — animating a shadow's blur radius re-rasterizes every
/// frame and was the source of press lag.
struct SystemButtonStyle: ButtonStyle {
    var accent: Color = Sys.accent
    var filled: Bool = false

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(Sys.mono(13, weight: .bold))
            .tracking(2)
            .foregroundStyle(configuration.isPressed || filled ? Color(red: 0.02, green: 0.05, blue: 0.1) : Sys.text)
            .padding(.horizontal, 18)
            .padding(.vertical, 11)
            .background {
                let shape = AngularCutRect(cut: 7)
                ZStack {
                    shape.fill(filled || configuration.isPressed
                               ? accent.opacity(configuration.isPressed ? 0.95 : 0.85)
                               : accent.opacity(0.10))
                    shape.stroke(accent, lineWidth: 1.2)
                }
                .systemGlow(accent, radius: 6, intensity: filled ? 0.55 : 0.4)
            }
            .scaleEffect(configuration.isPressed ? 0.96 : 1)
            .animation(.easeOut(duration: 0.12), value: configuration.isPressed)
            .onChange(of: configuration.isPressed) { _, pressed in
                if pressed {
                    Haptic.tap()
                    SoundManager.shared.play(.tap)
                }
            }
    }
}

extension ButtonStyle where Self == SystemButtonStyle {
    static var system: SystemButtonStyle { SystemButtonStyle() }
    static func system(accent: Color = Sys.accent, filled: Bool = false) -> SystemButtonStyle {
        SystemButtonStyle(accent: accent, filled: filled)
    }
}

/// Rectangle with two clipped corners (top-left, bottom-right) for that
/// fabricated-panel look.
struct AngularCutRect: Shape {
    var cut: CGFloat = 7
    func path(in rect: CGRect) -> Path {
        var p = Path()
        p.move(to: CGPoint(x: rect.minX + cut, y: rect.minY))
        p.addLine(to: CGPoint(x: rect.maxX, y: rect.minY))
        p.addLine(to: CGPoint(x: rect.maxX, y: rect.maxY - cut))
        p.addLine(to: CGPoint(x: rect.maxX - cut, y: rect.maxY))
        p.addLine(to: CGPoint(x: rect.minX, y: rect.maxY))
        p.addLine(to: CGPoint(x: rect.minX, y: rect.minY + cut))
        p.closeSubpath()
        return p
    }
}
