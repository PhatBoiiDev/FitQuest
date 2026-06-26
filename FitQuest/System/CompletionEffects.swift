import SwiftUI

/// A short radial burst of sparks. Re-runs whenever its `.id()` changes (drive
/// it with a counter that increments on completion).
struct SparkBurst: View {
    var color: Color = Sys.accent
    var count: Int = 10
    var radius: CGFloat = 26

    @State private var go = false

    var body: some View {
        ZStack {
            ForEach(0..<count, id: \.self) { i in
                let angle = Double(i) / Double(count) * 2 * .pi
                Circle()
                    .fill(color)
                    .frame(width: 4, height: 4)
                    .systemGlow(color, radius: 4)
                    .offset(
                        x: go ? cos(angle) * radius : 0,
                        y: go ? sin(angle) * radius : 0
                    )
                    .opacity(go ? 0 : 1)
                    .scaleEffect(go ? 0.3 : 1)
            }
            // central flash ring
            Circle()
                .stroke(color, lineWidth: 2)
                .frame(width: 12, height: 12)
                .scaleEffect(go ? 3 : 0.4)
                .opacity(go ? 0 : 0.9)
                .systemGlow(color, radius: 6)
        }
        .allowsHitTesting(false)
        .onAppear {
            withAnimation(.easeOut(duration: 0.55)) { go = true }
        }
    }
}

/// Text that floats upward and fades out once, on appear.
struct RisingText: View {
    let text: String
    var color: Color = Sys.accentBright

    @State private var rise = false

    var body: some View {
        Text(text)
            .font(Sys.mono(13, weight: .heavy))
            .foregroundStyle(color)
            .systemGlow(color, radius: 8)
            .offset(y: rise ? -34 : 0)
            .opacity(rise ? 0 : 1)
            .scaleEffect(rise ? 1.1 : 0.7)
            .allowsHitTesting(false)
            .onAppear {
                withAnimation(.easeOut(duration: 0.9)) { rise = true }
            }
    }
}
