import SwiftUI

/// The player's avatar in the Status window: a forward-facing muscular figure —
/// near-black body with blue muscle/outline lines (baked into the asset).
struct HologramFigure: View {
    var body: some View {
        Image("PlayerFigure")
            .resizable()
            .renderingMode(.original)
            .scaledToFit()
            .systemGlow(Sys.accent, radius: 4, intensity: 0.35)
    }
}
