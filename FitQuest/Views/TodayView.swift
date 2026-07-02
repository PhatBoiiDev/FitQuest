import SwiftUI
import SwiftData

struct TodayView: View {
    @Environment(\.modelContext) private var context
    @Environment(SystemEvents.self) private var events

    /// Opens the custom Routine drawer (owned by `MainShell`).
    var openRoutine: () -> Void = {}

    @Query private var sets: [ExerciseSet]
    @Query private var logs: [DailyLog]
    @Query private var progressList: [UserProgress]

    private var manager: ProgressManager { ProgressManager(context: context) }
    private var progress: UserProgress? { progressList.first }

    /// The active set's objectives (falls back to the first set if the pointer
    /// is stale).
    private var activeSet: ExerciseSet? {
        if let id = progress?.activeSetID, let match = sets.first(where: { $0.id == id }) {
            return match
        }
        return sets.sorted { $0.sortOrder < $1.sortOrder }.first
    }
    private var exercises: [Exercise] { activeSet?.orderedExercises ?? [] }

    /// Toggle an objective, then surface any achievements it unlocked. The
    /// level-up VFX is handled separately by `MainShell` watching the level.
    private func toggle(_ exercise: Exercise) {
        manager.toggle(exercise)
        let unlocked = manager.evaluateAchievements()
        if !unlocked.isEmpty {
            progress?.specialChests += unlocked.count   // a Special chest per achievement
            let totalBonus = unlocked.reduce(0) { $0 + $1.bonusXP }
            let body = unlocked.count == 1
                ? "\(unlocked[0].title) — \(unlocked[0].detail). Reward: +\(unlocked[0].bonusXP) EXP"
                : "Unlocked \(unlocked.count) achievements (+\(totalBonus) EXP): " + unlocked.map(\.title).joined(separator: ", ")
            events.notify(SystemMessage(
                title: "Achievement Unlocked",
                body: body,
                accent: unlocked.count == 1 ? unlocked[0].color : Sys.gold,
                confirmLabel: "Nice"
            ))
        }
        notifyStreakMilestones(manager.evaluateStreakMilestones())
    }

    /// Announces newly-reached one-time streak milestones, System-style.
    private func notifyStreakMilestones(_ milestones: [StreakSystem.Milestone]) {
        guard let top = milestones.max(by: { $0.days < $1.days }) else { return }
        let chests = milestones.reduce(0) { $0 + $1.specialChests }
        let statPoints = milestones.reduce(0) { $0 + $1.statPoints }
        let bonusXP = milestones.reduce(0) { $0 + $1.bonusXP }
        var rewards: [String] = []
        if chests > 0 { rewards.append("+\(chests) Special Chest\(chests == 1 ? "" : "s")") }
        if statPoints > 0 { rewards.append("+\(statPoints) Stat Points") }
        if bonusXP > 0 { rewards.append("+\(bonusXP) EXP") }
        events.notify(SystemMessage(
            title: "Streak Milestone",
            body: "\(top.days)-day streak reached. The System acknowledges your persistence. Rewards: \(rewards.joined(separator: ", ")).",
            confirmLabel: "Claim"
        ))
    }

    private var todayLog: DailyLog? {
        let today = DailyLog.normalize(Date())
        return logs.first { $0.date == today }
    }

    private var completedCount: Int {
        exercises.filter { todayLog?.isCompleted($0.id) ?? false }.count
    }
    private var pointsToday: Int { todayLog?.pointsEarned ?? 0 }
    private var allDone: Bool { !exercises.isEmpty && completedCount == exercises.count }

    var body: some View {
        ScrollView {
            VStack(spacing: 16) {
                titleBar
                statusStrip
                questPanel
            }
            .padding(.horizontal, 16)
            .padding(.top, 8)
            .padding(.bottom, 24)
        }
        .scrollIndicators(.hidden)
        .onChange(of: completedCount) { old, new in
            if new == exercises.count && old < new && !exercises.isEmpty {
                var earnedNote = ""
                if let log = todayLog, !log.questCompletionAwarded {
                    log.questCompletionAwarded = true
                    progress?.availableStatPoints += UserProgress.statPointsPerQuest
                    progress?.specialChests += 1
                    earnedNote = " +\(UserProgress.statPointsPerQuest) stat points and a Special chest awarded."
                }
                events.notify(SystemMessage(
                    title: "Notification",
                    body: "Daily quest complete. Penalty avoided.\(earnedNote)",
                    accent: Sys.gold,
                    confirmLabel: "Dismiss"
                ))
            }
        }
    }

    // MARK: - Sections

    private var titleBar: some View {
        HStack {
            VStack(alignment: .leading, spacing: 3) {
                Text("DAILY QUEST")
                    .font(Sys.display(24, weight: .black))
                    .tracking(4)
                    .foregroundStyle(Sys.text)
                    .systemGlow(Sys.accent, radius: 8)
                Menu {
                    ForEach(sets.sorted { $0.sortOrder < $1.sortOrder }) { set in
                        Button {
                            Haptic.tap()
                            progress?.activeSetID = set.id
                            try? context.save()
                        } label: {
                            Label(set.name, systemImage: set.id == activeSet?.id ? "checkmark" : "square.stack.3d.up")
                        }
                    }
                } label: {
                    HStack(spacing: 5) {
                        Image(systemName: "square.stack.3d.up.fill").font(.system(size: 9))
                        Text(activeSet?.name.uppercased() ?? "NO SET")
                            .font(Sys.mono(11, weight: .bold))
                            .tracking(1)
                        Image(systemName: "chevron.down").font(.system(size: 8))
                    }
                    .foregroundStyle(Sys.accent)
                    .systemGlow(Sys.accent, radius: 3, intensity: 0.4)
                }
            }
            Spacer()
            Button {
                SoundManager.shared.play(.openMenu)
                openRoutine()
            } label: {
                Image(systemName: "slider.horizontal.3")
            }
            .buttonStyle(.system)
        }
        .hologramFlicker()
    }

    private var statusStrip: some View {
        HStack(spacing: 10) {
            StatReadout(label: "Level", value: "\(progress?.level ?? 1)", systemImage: "trophy.fill")
            StreakReadout(streak: progress?.currentStreak ?? 0,
                          multiplier: manager.questMultiplier())
            StatReadout(label: "Today", value: "\(pointsToday)", systemImage: "bolt.fill")
        }
    }

    private var questPanel: some View {
        SystemPanel(title: "Objectives", style: .prominent) {
            VStack(alignment: .leading, spacing: 14) {
                // Progress meter
                VStack(alignment: .leading, spacing: 6) {
                    HStack {
                        Text("GOAL: COMPLETE DAILY TRAINING")
                            .font(Sys.mono(10, weight: .semibold))
                            .tracking(1)
                            .foregroundStyle(Sys.textDim)
                        Spacer()
                        Text("\(completedCount) / \(exercises.count)")
                            .font(Sys.mono(11, weight: .bold))
                            .foregroundStyle(allDone ? Sys.gold : Sys.accent)
                            .systemGlow(allDone ? Sys.gold : Sys.accent, radius: 5)
                    }
                    SystemProgressBar(
                        value: exercises.isEmpty ? 0 : Double(completedCount) / Double(exercises.count),
                        accent: allDone ? Sys.gold : Sys.accent
                    )
                }

                if exercises.isEmpty {
                    Text("NO OBJECTIVES REGISTERED.\nConfigure your quest to begin.")
                        .font(Sys.mono(12))
                        .foregroundStyle(Sys.textDim)
                        .frame(maxWidth: .infinity, alignment: .center)
                        .padding(.vertical, 20)
                } else {
                    VStack(spacing: 8) {
                        ForEach(Array(exercises.enumerated()), id: \.element.id) { index, exercise in
                            ObjectiveRow(
                                index: index + 1,
                                exercise: exercise,
                                isCompleted: todayLog?.isCompleted(exercise.id) ?? false,
                                onToggle: { toggle(exercise) }
                            )
                        }
                    }

                    penaltyWarning
                }
            }
        }
    }

    private var penaltyWarning: some View {
        HStack(spacing: 8) {
            Image(systemName: "exclamationmark.triangle.fill")
                .font(.system(size: 11))
            Text(allDone
                 ? "QUEST CLEARED. NO PENALTY."
                 : "WARNING: Incomplete quests incur a penalty.")
                .font(Sys.mono(10, weight: .semibold))
                .tracking(0.5)
        }
        .foregroundStyle(allDone ? Sys.gold : Sys.danger)
        .systemGlow(allDone ? Sys.gold : Sys.danger, radius: 4, intensity: 0.5)
        .padding(.top, 2)
    }
}

/// A single quest objective: index tag, name, points, and an animated check.
private struct ObjectiveRow: View {
    let index: Int
    let exercise: Exercise
    let isCompleted: Bool
    let onToggle: () -> Void

    @State private var flash = false
    @State private var burstID = 0

    var body: some View {
        Button {
            onToggle()
            flash = true
            withAnimation(.easeOut(duration: 0.45)) { flash = false }
        } label: {
            HStack(spacing: 12) {
                // Checkbox
                ZStack {
                    AngularCutRect(cut: 4)
                        .stroke(isCompleted ? Sys.accent : Sys.textDim, lineWidth: 1.4)
                        .frame(width: 24, height: 24)
                    if isCompleted {
                        Image(systemName: "checkmark")
                            .font(.system(size: 13, weight: .black))
                            .foregroundStyle(Sys.accentBright)
                            .systemGlow(Sys.accent, radius: 6)
                            .transition(.scale.combined(with: .opacity))
                    }
                }
                .overlay {
                    if burstID > 0 { SparkBurst().id(burstID) }
                }

                VStack(alignment: .leading, spacing: 2) {
                    Text(exercise.name)
                        .font(Sys.mono(14, weight: .medium))
                        .foregroundStyle(isCompleted ? Sys.textDim : Sys.text)
                        .strikethrough(isCompleted, color: Sys.textDim)
                    Text(exercise.reps > 0
                         ? "\(exercise.category.uppercased()) · \(exercise.reps) REPS"
                         : exercise.category.uppercased())
                        .font(Sys.mono(9))
                        .tracking(1)
                        .foregroundStyle(Sys.textDim.opacity(0.7))
                }
                .offset(x: isCompleted ? 4 : 0)

                Spacer()

                Text("+\(exercise.points) EXP")
                    .font(Sys.mono(11, weight: .bold))
                    .foregroundStyle(isCompleted ? Sys.accent : Sys.textDim)
                    .systemGlow(Sys.accent, radius: isCompleted ? 5 : 0, intensity: isCompleted ? 0.7 : 0)
                    .overlay(alignment: .top) {
                        if burstID > 0 { RisingText(text: "+\(exercise.points)").id(burstID) }
                    }
            }
            .padding(.horizontal, 10)
            .padding(.vertical, 10)
            .background {
                AngularCutRect(cut: 6)
                    .fill(Sys.accent.opacity(isCompleted ? 0.10 : 0.03))
                    .overlay(AngularCutRect(cut: 6).stroke(Sys.accent.opacity(isCompleted ? 0.5 : 0.18), lineWidth: 1))
            }
            .overlay {
                // brief bright sweep when toggled
                AngularCutRect(cut: 6)
                    .fill(Sys.accentBright.opacity(flash ? 0.22 : 0))
            }
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .animation(.spring(response: 0.3, dampingFraction: 0.6), value: isCompleted)
        .onChange(of: isCompleted) { _, now in
            if now {
                burstID += 1
                SoundManager.shared.play(.complete)
            } else {
                SoundManager.shared.play(.uncomplete)
            }
        }
    }
}

#Preview {
    ZStack {
        Sys.voidBackground
        TodayView()
    }
    .modelContainer(PreviewData.container)
    .environment(SystemEvents())
}
