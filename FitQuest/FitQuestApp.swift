import SwiftUI
import SwiftData

@main
struct FitQuestApp: App {
    let container: ModelContainer

    // The auth seam. SupabaseAuthBackend reads credentials from Secrets.plist
    // (see SupabaseConfig); without them, online actions surface .notConfigured
    // and the offline path still works.
    @State private var auth = AuthController(backend: SupabaseAuthBackend())

    // The sync seam. With LocalSyncBackend this is a guaranteed no-op; to go
    // live swap in: SyncController(backend: SupabaseSyncBackend(url: ..., anonKey: ...))
    @State private var sync = SyncController(backend: LocalSyncBackend())
    @Environment(\.scenePhase) private var scenePhase

    init() {
        do {
            container = try ModelContainer(
                for: Exercise.self, ExerciseSet.self, DailyLog.self, UserProgress.self, InventoryItem.self, FoodEntry.self
            )
        } catch {
            fatalError("Failed to create ModelContainer: \(error)")
        }
        SeedData.bootstrap(container.mainContext)
    }

    var body: some Scene {
        WindowGroup {
            AuthGateView()
                .environment(auth)
                .environment(sync)
                .task { await auth.restore() }
                .onOpenURL { url in
                    Task { await auth.handleOpenURL(url) }
                }
                .systemEventHost()
                .preferredColorScheme(.dark)
                .onChange(of: scenePhase) { _, phase in
                    // Cloud sync on foreground/background. No-op unless a real
                    // sync backend is active AND a user is signed in.
                    if phase == .active || phase == .background {
                        sync.syncIfSignedIn(auth, container: container)
                    }
                }
        }
        .modelContainer(container)
    }
}

enum SystemTab: String, CaseIterable, Identifiable {
    case today, intake, status
    var id: String { rawValue }
    var title: String {
        switch self {
        case .today:  return "Quest"
        case .intake: return "Fuel"
        case .status: return "Status"
        }
    }
    var icon: String {
        switch self {
        case .today:  return "checklist"
        case .intake: return "fork.knife"
        case .status: return "chart.bar.doc.horizontal.fill"
        }
    }
}

/// Root scene: the void + ambient particles behind a window that swaps between
/// the Quest and Status screens, with a custom System nav bar.
struct MainShell: View {
    @Environment(SystemEvents.self) private var events
    @Environment(\.modelContext) private var context
    @Environment(\.scenePhase) private var scenePhase
    @Query private var progressList: [UserProgress]

    @State private var tab: SystemTab = .today
    @State private var lastLevel: Int?
    @State private var routineOpen = false
    @AppStorage("didOnboarding_v2") private var hasOnboarded = false

    private var progress: UserProgress? { progressList.first }

    var body: some View {
        ZStack {
            Sys.voidBackground
            SystemGridTexture().ignoresSafeArea()
            ParticleField().ignoresSafeArea()

            VStack(spacing: 0) {
                ZStack {
                    switch tab {
                    case .today:  TodayView(openRoutine: { routineOpen = true })
                    case .intake: CalorieTrackerView()
                    case .status: ProgressDashboardView()
                    }
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity)
                .transition(.asymmetric(
                    insertion: .scale(scale: 0.96).combined(with: .opacity),
                    removal: .scale(scale: 1.02).combined(with: .opacity)
                ))
                .id(tab)

                SystemTabBar(selection: $tab)
            }

            // Custom right-side routine drawer (above the tab bar).
            RoutineDrawer(isOpen: $routineOpen)

            // First-launch onboarding takes over the whole screen.
            if !hasOnboarded {
                OnboardingView { name in
                    let p = SeedData.ensureUserProgress(context)
                    p.playerName = name
                    try? context.save()
                    withAnimation(.easeInOut(duration: 0.4)) { hasOnboarded = true }
                }
                .transition(.opacity)
                .zIndex(50)
            }
        }
        .animation(.spring(response: 0.4, dampingFraction: 0.8), value: tab)
        .onChange(of: progress?.level) { _, newLevel in
            handleLevelChange(newLevel)
        }
        .onAppear {
            lastLevel = progress?.level
            SoundManager.shared.start()
            if hasOnboarded {
                grantDailyChestIfNeeded()
                checkStreakProtection()
                scheduleWelcomeBack()
            }
        }
        .onChange(of: scenePhase) { old, new in
            if new == .active && old == .background && hasOnboarded {
                checkStreakProtection()
                scheduleWelcomeBack()
            }
            // Persist durably when leaving the foreground (we skip per-tap saves
            // for performance and rely on autosave + this).
            if new != .active {
                try? context.save()
            }
        }
    }

    /// Greets a returning Player (after first-launch onboarding) on each open.
    private func scheduleWelcomeBack() {
        let name = (progress?.playerName).flatMap { $0.isEmpty ? nil : $0 } ?? "Player"
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.6) {
            events.notify(SystemMessage(
                title: "Notification",
                body: "Welcome back, \(name). Your daily quest awaits.",
                confirmLabel: "Enter"
            ))
        }
    }

    private func handleLevelChange(_ newLevel: Int?) {
        guard let newLevel, let previous = lastLevel else {
            lastLevel = newLevel
            return
        }
        if newLevel > previous {
            events.celebrateLevelUp(to: newLevel)
            if let progress {
                let gained = newLevel - previous
                progress.availableStatPoints += gained * UserProgress.statPointsPerLevel
                progress.specialChests += gained   // a Special chest per level gained
            }
        }
        lastLevel = newLevel
    }

    /// Day-rollover streak guard: if exactly one day was missed and a Chrono
    /// Shard is held, it shatters to preserve the streak (see `StreakSystem`),
    /// announced System-style. Longer gaps break the streak silently.
    private func checkStreakProtection() {
        guard let event = ProgressManager(context: context).evaluateStreakProtection() else { return }
        // Land after the welcome-back line so this note is the one left showing.
        DispatchQueue.main.asyncAfter(deadline: .now() + 1.4) {
            events.notify(SystemMessage(
                title: "Streak Preserved",
                body: "A Chrono Shard shattered to preserve your \(event.preservedStreak)-day streak. Shards remaining: \(event.shardsRemaining).",
                confirmLabel: "Understood"
            ))
        }
    }

    /// Grants one Normal chest on the first open of each calendar day.
    private func grantDailyChestIfNeeded() {
        guard let progress else { return }
        let today = Calendar.current.startOfDay(for: .now)
        if let last = progress.lastDailyChestDate,
           Calendar.current.startOfDay(for: last) >= today { return }
        progress.normalChests += 1
        progress.lastDailyChestDate = today
    }
}

/// Two-slot holographic nav bar.
struct SystemTabBar: View {
    @Binding var selection: SystemTab

    var body: some View {
        HStack(spacing: 10) {
            ForEach(SystemTab.allCases) { item in
                let active = selection == item
                Button {
                    Haptic.tap()
                    SoundManager.shared.play(.tabSwitch)
                    selection = item
                } label: {
                    HStack(spacing: 8) {
                        Image(systemName: item.icon)
                        Text(item.title.uppercased())
                            .font(Sys.mono(12, weight: .bold))
                            .tracking(2)
                            .lineLimit(1)
                            .minimumScaleFactor(0.75)
                    }
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 12)
                    .foregroundStyle(active ? Color(red: 0.02, green: 0.05, blue: 0.1) : Sys.textDim)
                    .background {
                        let shape = AngularCutRect(cut: 8)
                        ZStack {
                            shape.fill(active ? Sys.accent.opacity(0.9) : Sys.accent.opacity(0.06))
                            shape.stroke(Sys.accent.opacity(active ? 1 : 0.4), lineWidth: 1)
                        }
                        .systemGlow(Sys.accent, radius: active ? 10 : 0, intensity: active ? 0.8 : 0)
                    }
                }
                .buttonStyle(.plain)
            }
        }
        .padding(.horizontal, 16)
        .padding(.top, 10)
        .padding(.bottom, 6)
    }
}
