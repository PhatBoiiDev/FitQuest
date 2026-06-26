import SwiftUI

/// Full-screen System "awakening" sequence: a NOTICE that the user has been
/// accepted as a Player → ACCEPT → enter a player name → into the app.
struct OnboardingView: View {
    var onComplete: (String) -> Void

    private enum Phase { case notice, name }
    @State private var phase: Phase = .notice
    @State private var name = ""
    @State private var titleIn = false

    var body: some View {
        ZStack {
            Sys.voidBackground
            SystemGridTexture().ignoresSafeArea()
            ParticleField(count: 36).ignoresSafeArea()

            VStack(spacing: 26) {
                Text("⟦ SYSTEM ⟧")
                    .font(Sys.mono(15, weight: .bold))
                    .tracking(8)
                    .foregroundStyle(Sys.accent)
                    .systemGlow(Sys.accent, radius: 8)
                    .opacity(titleIn ? 1 : 0)
                    .offset(y: titleIn ? 0 : -12)

                switch phase {
                case .notice: noticeCard
                case .name:   nameCard
                }
            }
            .padding(.horizontal, 24)
        }
        .onAppear {
            withAnimation(.easeOut(duration: 0.6)) { titleIn = true }
            SoundManager.shared.start()
        }
    }

    private var noticeCard: some View {
        SystemPanel(title: "Notice") {
            VStack(alignment: .leading, spacing: 22) {
                HStack(alignment: .top, spacing: 12) {
                    Image(systemName: "exclamationmark.triangle.fill")
                        .font(.system(size: 24))
                        .foregroundStyle(Sys.accent)
                        .systemGlow(Sys.accent, radius: 8)
                    TypewriterText(
                        text: "You have acquired the qualifications to be a Player. Will you accept?",
                        color: Sys.text, accent: Sys.accent
                    )
                }
                HStack {
                    Spacer()
                    Button("Accept") {
                        SoundManager.shared.play(.confirm)
                        Haptic.success()
                        withAnimation(.spring(response: 0.45, dampingFraction: 0.8)) { phase = .name }
                    }
                    .buttonStyle(.system(filled: true))
                    Spacer()
                }
            }
        }
        .transition(.asymmetric(insertion: .opacity, removal: .scale(scale: 0.94).combined(with: .opacity)))
    }

    private var nameCard: some View {
        SystemPanel(title: "Registration") {
            VStack(alignment: .leading, spacing: 18) {
                Text("ENTER PLAYER NAME")
                    .font(Sys.mono(11, weight: .bold))
                    .tracking(2)
                    .foregroundStyle(Sys.textDim)

                TextField("", text: $name, prompt: Text("Player").foregroundColor(Sys.textDim))
                    .font(Sys.mono(18, weight: .bold))
                    .foregroundStyle(Sys.text)
                    .tint(Sys.accent)
                    .submitLabel(.done)
                    .padding(.horizontal, 14)
                    .padding(.vertical, 13)
                    .background {
                        AngularCutRect(cut: 7)
                            .fill(Sys.accent.opacity(0.06))
                            .overlay(AngularCutRect(cut: 7).stroke(Sys.accent.opacity(0.5), lineWidth: 1))
                    }

                Button("Begin") {
                    let trimmed = name.trimmingCharacters(in: .whitespaces)
                    SoundManager.shared.play(.levelUp)
                    Haptic.success()
                    onComplete(trimmed.isEmpty ? "Player" : trimmed)
                }
                .buttonStyle(.system(filled: true))
                .frame(maxWidth: .infinity)
            }
        }
        .transition(.asymmetric(insertion: .move(edge: .trailing).combined(with: .opacity), removal: .opacity))
    }
}

#Preview {
    OnboardingView { _ in }
}
