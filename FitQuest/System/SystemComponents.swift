import SwiftUI

/// Thin segmented progress bar with a glowing fill and a leading-edge glint.
struct SystemProgressBar: View {
    var value: Double          // 0...1
    var accent: Color = Sys.accent
    var height: CGFloat = 8

    var body: some View {
        GeometryReader { geo in
            let w = max(0, min(1, value)) * geo.size.width
            ZStack(alignment: .leading) {
                Rectangle()
                    .fill(accent.opacity(0.10))
                    .overlay(Rectangle().stroke(accent.opacity(0.35), lineWidth: 1))
                Rectangle()
                    .fill(LinearGradient(colors: [accent.opacity(0.7), Sys.accentBright],
                                         startPoint: .leading, endPoint: .trailing))
                    .frame(width: w)
                    .systemGlow(accent, radius: 6)
                if w > 2 {
                    Rectangle()
                        .fill(Sys.accentBright)
                        .frame(width: 2)
                        .systemGlow(Sys.accentBright, radius: 6)
                        .offset(x: w - 2)
                }
            }
        }
        .frame(height: height)
        .animation(.easeOut(duration: 0.5), value: value)
    }
}

/// A labeled System readout (e.g. "LV / 4"), with an icon and glow.
struct StatReadout: View {
    var label: String
    var value: String
    var systemImage: String
    var accent: Color = Sys.accent

    var body: some View {
        VStack(spacing: 4) {
            HStack(spacing: 5) {
                Image(systemName: systemImage)
                    .font(.system(size: 11))
                Text(label.uppercased())
                    .font(Sys.mono(9, weight: .semibold))
                    .tracking(1.5)
            }
            .foregroundStyle(Sys.textDim)

            Text(value)
                .font(Sys.mono(20, weight: .bold))
                .foregroundStyle(Sys.text)
                .systemGlow(accent, radius: 6)
                .minimumScaleFactor(0.6)
                .lineLimit(1)
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 10)
        .background {
            AngularCutRect(cut: 6)
                .fill(accent.opacity(0.06))
                .overlay(AngularCutRect(cut: 6).stroke(accent.opacity(0.45), lineWidth: 1))
        }
    }
}
