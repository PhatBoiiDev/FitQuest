import SwiftUI
import Observation

struct SystemMessage: Identifiable, Equatable {
    let id = UUID()
    var title: String = "Notification"
    var body: String
    var accent: Color = Sys.accent
    var confirmLabel: String = "Confirm"
}

/// Drives the System's modal beats — pop-up notifications and the level-up
/// sequence. Injected into the environment; any view can fire an event.
@Observable
final class SystemEvents {
    var message: SystemMessage?
    var levelUpTo: Int?
    var chestReward: ChestReward?

    func notify(_ message: SystemMessage) {
        Haptic.heavy()
        SoundManager.shared.play(.notify)
        self.message = message
    }

    func celebrateLevelUp(to level: Int) {
        levelUpTo = level
    }

    func revealChest(_ reward: ChestReward) {
        SoundManager.shared.play(.notify)
        chestReward = reward
    }
}

// MARK: - The notification window

struct SystemNotificationView: View {
    let message: SystemMessage
    var onConfirm: () -> Void

    var body: some View {
        ZStack {
            Color.black.opacity(0.55).ignoresSafeArea()
                .transition(.opacity)

            SystemPanel(title: message.title, accent: message.accent) {
                VStack(alignment: .leading, spacing: 18) {
                    HStack(alignment: .top, spacing: 12) {
                        Image(systemName: "exclamationmark.triangle.fill")
                            .font(.system(size: 22))
                            .foregroundStyle(message.accent)
                            .systemGlow(message.accent, radius: 8)
                        TypewriterText(text: message.body, color: Sys.text, accent: message.accent)
                    }
                    HStack {
                        Spacer()
                        Button(message.confirmLabel) {
                            Haptic.tap()
                            onConfirm()
                        }
                        .buttonStyle(.system(accent: message.accent))
                        Spacer()
                    }
                }
                .frame(maxWidth: .infinity, alignment: .leading)
            }
            .frame(maxWidth: 340)
            .padding(28)
        }
    }
}

// MARK: - Host

private struct SystemEventHost: ViewModifier {
    @State private var events = SystemEvents()

    func body(content: Content) -> some View {
        content
            .environment(events)
            .overlay {
                if let message = events.message {
                    SystemNotificationView(message: message) {
                        withAnimation(.easeIn(duration: 0.2)) { events.message = nil }
                    }
                    .transition(.scale(scale: 0.92).combined(with: .opacity))
                    .zIndex(10)
                }
            }
            .overlay {
                if let level = events.levelUpTo {
                    LevelUpOverlay(level: level) { events.levelUpTo = nil }
                        .zIndex(20)
                }
            }
            .overlay {
                if let reward = events.chestReward {
                    ChestOpenOverlay(reward: reward) { events.chestReward = nil }
                        .zIndex(30)
                }
            }
            .animation(.spring(response: 0.4, dampingFraction: 0.78), value: events.message)
    }
}

extension View {
    /// Installs the System event layer (notifications + level-up VFX) and makes
    /// `SystemEvents` available via `@Environment`.
    func systemEventHost() -> some View { modifier(SystemEventHost()) }
}
