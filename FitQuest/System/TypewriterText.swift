import SwiftUI

/// Reveals text character-by-character (the System "printing a message" effect)
/// with a blinking block cursor and cyan glow.
struct TypewriterText: View {
    let text: String
    var font: Font = Sys.mono(15)
    var color: Color = Sys.text
    var accent: Color = Sys.accent
    var charInterval: Double = 0.022
    var startDelay: Double = 0.0
    var showsCursor: Bool = true

    @State private var visibleCount = 0
    @State private var cursorOn = true

    var body: some View {
        HStack(alignment: .bottom, spacing: 1) {
            Text(String(text.prefix(visibleCount)))
                .font(font)
                .foregroundStyle(color)
                .systemGlow(accent, radius: 4, intensity: 0.5)
            if showsCursor && visibleCount < text.count {
                Rectangle()
                    .fill(accent)
                    .frame(width: 8, height: 16)
                    .opacity(cursorOn ? 1 : 0.1)
                    .systemGlow(accent, radius: 5)
            }
        }
        .task(id: text) {
            visibleCount = 0
            if startDelay > 0 { try? await Task.sleep(nanoseconds: UInt64(startDelay * 1e9)) }
            while visibleCount < text.count && !Task.isCancelled {
                try? await Task.sleep(nanoseconds: UInt64(charInterval * 1e9))
                visibleCount += 1
                if visibleCount % 3 == 0 { Haptic.tap() }
            }
        }
        .task {
            while !Task.isCancelled {
                try? await Task.sleep(nanoseconds: 450_000_000)
                cursorOn.toggle()
            }
        }
    }
}
