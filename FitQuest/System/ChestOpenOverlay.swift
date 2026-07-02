import SwiftUI

/// Solo Leveling-style reward flow. First a System message — "You have received
/// a reward" with Open / Close — then, on Open, a second message revealing the
/// item and its summary.
struct ChestOpenOverlay: View {
    let reward: ChestReward
    var onFinished: () -> Void

    private enum Phase { case prompt, reveal }
    @State private var phase: Phase = .prompt

    private var tierColor: Color { reward.tier.color }

    var body: some View {
        ZStack {
            Color.black.opacity(0.6).ignoresSafeArea()

            switch phase {
            case .prompt: promptPanel
            case .reveal: revealPanel
            }
        }
    }

    // MARK: - Step 1: "You have received a reward."

    private var promptPanel: some View {
        SystemPanel(title: "Notification") {
            VStack(alignment: .leading, spacing: 20) {
                HStack(alignment: .top, spacing: 12) {
                    Image(systemName: reward.chest.icon)
                        .font(.system(size: 22))
                        .foregroundStyle(reward.chest.color)
                        .systemGlow(reward.chest.color, radius: 8)
                    TypewriterText(text: "You have received 1 reward.", color: Sys.text, accent: Sys.accent)
                }
                HStack(spacing: 12) {
                    Spacer()
                    Button("Open") {
                        SoundManager.shared.play(reward.tier >= .b ? .levelUp : .confirm)
                        withAnimation(.spring(response: 0.4, dampingFraction: 0.8)) { phase = .reveal }
                    }
                    .buttonStyle(.system(filled: true))
                    Button("Close") { onFinished() }
                        .buttonStyle(.system)
                    Spacer()
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
        }
        .frame(maxWidth: 340)
        .padding(28)
        .transition(.scale(scale: 0.92).combined(with: .opacity))
    }

    // MARK: - Step 2: the item + summary

    private var revealPanel: some View {
        SystemPanel(title: "Reward Acquired", accent: tierColor, style: .prominent) {
            VStack(spacing: 14) {
                Text("\(reward.tier.rawValue)-RANK")
                    .font(Sys.mono(12, weight: .bold)).tracking(4)
                    .foregroundStyle(tierColor)
                    .systemGlow(tierColor, radius: 6)

                ZStack {
                    AngularCutRect(cut: 12)
                        .fill(tierColor.opacity(0.12))
                        .overlay(AngularCutRect(cut: 12).stroke(tierColor, lineWidth: 1.5))
                        .frame(width: 96, height: 96)
                        .systemGlow(tierColor, radius: 10)
                    Image(systemName: reward.item?.symbol ?? "questionmark")
                        .font(.system(size: 40))
                        .foregroundStyle(tierColor)
                        .systemGlow(tierColor, radius: 8)
                }

                HStack(spacing: 8) {
                    Text(reward.item?.name ?? "Empty")
                        .font(Sys.display(20, weight: .black))
                        .foregroundStyle(Sys.text)
                    if reward.isNew {
                        Text("NEW")
                            .font(Sys.mono(9, weight: .black)).tracking(1)
                            .foregroundStyle(.black)
                            .padding(.horizontal, 6).padding(.vertical, 2)
                            .background(AngularCutRect(cut: 3).fill(tierColor))
                    }
                }

                // Summary (the item's description; lore comes later).
                Text(reward.item?.description ?? "No items defined yet — add some in items.json.")
                    .font(Sys.mono(12))
                    .foregroundStyle(Sys.textDim)
                    .multilineTextAlignment(.center)
                    .fixedSize(horizontal: false, vertical: true)

                Button("Close") { onFinished() }
                    .buttonStyle(.system(accent: tierColor))
                    .padding(.top, 4)
            }
            .frame(maxWidth: .infinity)
        }
        .frame(maxWidth: 340)
        .padding(28)
        .transition(.scale(scale: 0.92).combined(with: .opacity))
    }
}
