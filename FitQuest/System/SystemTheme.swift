import SwiftUI

/// Visual language for the "Solo Leveling" System interface: cold holographic
/// cyan-blue, deep void backgrounds, and glowing terminal-style type.
enum Sys {

    // MARK: - Colors

    /// The single accent blue. Every blue in the app is this exact hue +
    /// saturation; emphasis comes only from opacity/glow, never a different blue.
    static let accent = Color(red: 0.10, green: 0.78, blue: 1.00)      // #1AC7FF
    /// Kept as an alias of `accent` (same hue/saturation) — no separate bright blue.
    static let accentBright = accent

    /// The single accent purple — Solo Leveling "monarch/mana" arcane violet.
    /// Same rule as `accent`: exactly ONE purple in the whole app; emphasis
    /// comes only from opacity/glow, never a different purple.
    ///
    /// WHAT IS PURPLE TODAY (the full list — each is a one-line revert):
    ///   • A- and S-rank item tier color        → ItemTier.color   (Models/Item.swift)
    ///   • Special chest icon/accents            → ChestType.color  (Support/ChestSystem.swift)
    /// Everything else (chrome, panels, buttons, tab bar, stats, normal chest,
    /// E–B tiers) stays `accent` blue.
    static let arcane = Color(red: 0.65, green: 0.30, blue: 1.00)      // #A64DFF
    /// Deep electric blue for fills and shadows.
    static let deepBlue = Color(red: 0.02, green: 0.20, blue: 0.42)
    // Temporarily aliased to the accent blue (palette is blue/black only for now);
    // these get real hues later, alongside purple.
    static let danger = accent
    static let gold = accent
    /// Primary readable text — faintly cyan-tinted white.
    static let text = Color(red: 0.86, green: 0.96, blue: 1.00)
    /// Dimmed secondary text.
    static let textDim = Color(red: 0.55, green: 0.72, blue: 0.86)

    // MARK: - Backgrounds

    /// The void behind everything: true black with only a faint blue breath at
    /// the very top, so blue reads as a sharp accent — not a wash.
    static var voidBackground: some View {
        ZStack {
            Color.black.ignoresSafeArea()
            RadialGradient(
                colors: [
                    Color(red: 0.04, green: 0.11, blue: 0.22).opacity(0.45),
                    Color.black.opacity(0.0)
                ],
                center: .top,
                startRadius: 0,
                endRadius: 460
            )
            .ignoresSafeArea()
        }
    }

    /// Near-black fill used inside panels — opaque enough to read as solid black,
    /// with just a whisper of blue so the panel reads above the void.
    static let panelFill = LinearGradient(
        colors: [
            Color(red: 0.03, green: 0.05, blue: 0.09),
            Color(red: 0.01, green: 0.02, blue: 0.04)
        ],
        startPoint: .top,
        endPoint: .bottom
    )

    // MARK: - Fonts (terminal / system-readout feel)

    static func mono(_ size: CGFloat, weight: Font.Weight = .regular) -> Font {
        .system(size: size, weight: weight, design: .monospaced)
    }

    static func display(_ size: CGFloat, weight: Font.Weight = .heavy) -> Font {
        .system(size: size, weight: weight, design: .rounded)
    }
}
