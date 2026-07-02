import SwiftUI

/// A holographic System window: translucent fill, glowing double border, corner
/// brackets, internal scanlines, and an optional header bar. Opens with a
/// scale + flare animation (the "window materializing" beat).
struct SystemPanel<Content: View>: View {
    var title: String?
    var accent: Color = Sys.accent
    var animateOpen: Bool = true
    /// Ambient-life level (see `SystemPanelStyle`). `.standard` keeps the
    /// panel at exactly one animated Canvas pass; `.prominent` adds edge
    /// motes to that same pass; `.quiet` drops animation entirely.
    var style: SystemPanelStyle = .standard
    @ViewBuilder var content: () -> Content

    @State private var appeared = false
    @State private var flare = 0.0

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            if let title { header(title) }
            content()
                .padding(14)
        }
        .background {
            ZStack {
                Sys.panelFill
                DotGridTexture().clipShape(RoundedRectangle(cornerRadius: 4))
            }
        }
        .overlay(liveLayer)
        .overlay(borderTexture)
        .overlay(border)
        .overlay(CornerBrackets(length: 16).stroke(accent, lineWidth: 2).systemGlow(accent, radius: 6))
        .overlay(flareLine)
        .clipShape(RoundedRectangle(cornerRadius: 4))
        .compositingGroup()
        .scaleEffect(appeared || !animateOpen ? 1 : 0.94)
        .opacity(appeared || !animateOpen ? 1 : 0)
        .onAppear {
            guard animateOpen else { return }
            withAnimation(.spring(response: 0.42, dampingFraction: 0.72)) { appeared = true }
            withAnimation(.easeOut(duration: 0.55)) { flare = 1 }
        }
    }

    private func header(_ title: String) -> some View {
        HStack(spacing: 8) {
            Rectangle().fill(accent).frame(width: 3, height: 14).systemGlow(accent, radius: 4)
            Text(title.uppercased())
                .font(Sys.mono(13, weight: .bold))
                .tracking(3)
                .foregroundStyle(Sys.text)
                .systemGlow(accent, radius: 5)
            Spacer()
            Image(systemName: "circle.grid.cross.fill")
                .font(.system(size: 9))
                .foregroundStyle(accent.opacity(0.7))
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 10)
        .overlay(alignment: .bottom) {
            accent.opacity(0.3)
                .frame(height: 1)
        }
    }

    private var border: some View {
        RoundedRectangle(cornerRadius: 4)
            .stroke(accent.opacity(0.85), lineWidth: 1)
            .systemGlow(accent, radius: 4, intensity: 0.5)
    }

    /// The single animated pass: scan band + border shimmer (+ edge motes
    /// when `.prominent`). `.quiet` panels render no animation at all.
    @ViewBuilder private var liveLayer: some View {
        if style != .quiet {
            PanelLiveOverlay(accent: accent,
                             showMotes: style == .prominent,
                             seedText: title)
                .clipShape(RoundedRectangle(cornerRadius: 4))
                .allowsHitTesting(false)
        }
    }

    /// Static border texture: a whisper-faint inner hairline inset plus
    /// segmented tick marks along the top/bottom edges. Costs ~nothing.
    private var borderTexture: some View {
        ZStack {
            RoundedRectangle(cornerRadius: 3)
                .inset(by: 3.5)
                .stroke(accent.opacity(0.10), lineWidth: 0.5)
            PanelEdgeTicks()
                .stroke(accent.opacity(0.22), lineWidth: 1)
        }
        .allowsHitTesting(false)
    }

    /// A bright horizontal line that flashes across as the window opens.
    private var flareLine: some View {
        GeometryReader { geo in
            Rectangle()
                .fill(LinearGradient(colors: [.clear, Sys.accentBright, .clear],
                                     startPoint: .leading, endPoint: .trailing))
                .frame(height: 2)
                .systemGlow(Sys.accentBright, radius: 10)
                .offset(y: flare * geo.size.height)
                .opacity(flare < 1 && flare > 0 ? 0.9 : 0)
        }
        .allowsHitTesting(false)
    }
}
