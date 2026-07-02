import SwiftUI
import SwiftData

/// The "Status" window, styled after Solo Leveling's player status screen.
struct ProgressDashboardView: View {
    @Environment(SystemEvents.self) private var events
    @Environment(\.modelContext) private var context
    @Environment(AuthController.self) private var auth
    @AppStorage("auth.continueOffline") private var continueOffline = false
    @Query private var progressList: [UserProgress]
    @Query private var logs: [DailyLog]
    @Query(sort: \InventoryItem.dateObtained, order: .reverse) private var inventory: [InventoryItem]

    /// The allocatable stats and their storage key paths.
    private let statDefs: [(name: String, keyPath: ReferenceWritableKeyPath<UserProgress, Int>)] = [
        ("Strength", \UserProgress.strength),
        ("Vitality", \UserProgress.vitality),
        ("Agility", \UserProgress.agility),
        ("Intelligence", \UserProgress.intelligence),
        ("Perception", \UserProgress.perception),
    ]

    private var progress: UserProgress? { progressList.first }
    private var level: Int { progress?.level ?? 1 }
    private var playerName: String {
        let n = progress?.playerName ?? ""
        return n.isEmpty ? "Player" : n
    }

    /// Live snapshot so badges always reflect current stats.
    private var snapshot: ProgressSnapshot {
        ProgressSnapshot(
            level: level,
            totalPoints: progress?.totalPoints ?? 0,
            currentStreak: progress?.currentStreak ?? 0,
            longestStreak: progress?.longestStreak ?? 0,
            totalCompletions: logs.reduce(0) { $0 + $1.completedExerciseIDs.count }
        )
    }
    private var unlockedCount: Int { AchievementCatalog.all.filter { $0.isUnlocked(snapshot) }.count }

    /// Hunter-style rank derived from level.
    private var rank: (letter: String, color: Color) {
        let letter: String
        switch level {
        case ..<3:   letter = "E"
        case 3..<5:  letter = "D"
        case 5..<7:  letter = "C"
        case 7..<9:  letter = "B"
        case 9..<12: letter = "A"
        default:     letter = "S"
        }
        return (letter, Sys.accent)
    }

    var body: some View {
        ScrollView {
            VStack(spacing: 16) {
                Text("STATUS")
                    .font(Sys.display(24, weight: .black))
                    .tracking(6)
                    .foregroundStyle(Sys.text)
                    .systemGlow(Sys.accent, radius: 8)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .hologramFlicker()

                identityPanel
                vaultPanel
                statsPanel
                achievementsPanel
                inventoryPanel
                if let user = auth.currentUser {
                    accountPanel(user)
                }
            }
            .padding(.horizontal, 16)
            .padding(.top, 8)
            .padding(.bottom, 24)
        }
        .scrollIndicators(.hidden)
    }

    private var availablePoints: Int { progress?.availableStatPoints ?? 0 }

    private var identityPanel: some View {
        SystemPanel(title: "Player", style: .prominent) {
            VStack(spacing: 14) {
                // Figure + basic info (info spread to match the figure height)
                HStack(alignment: .top, spacing: 16) {
                    HologramFigure()
                        .frame(width: 86, height: 150)

                    VStack(alignment: .leading, spacing: 0) {
                        sheetRow("Name", playerName)
                        Spacer(minLength: 0)
                        sheetRow("Job", "Player")
                        Spacer(minLength: 0)
                        sheetRow("Rank", rank.letter, valueColor: rank.color)
                        Spacer(minLength: 0)
                        sheetRow("Level", "\(level)")
                        Spacer(minLength: 0)
                        sheetRow("Title", level >= 5 ? "The Diligent" : "Novice")
                    }
                    .frame(height: 150)
                    Spacer(minLength: 0)
                }

                Rectangle().fill(Sys.accent.opacity(0.18)).frame(height: 1)

                // Stats (center-aligned, below)
                VStack(spacing: 12) {
                    ForEach(statDefs, id: \.name) { def in
                        statAllocRow(def.name, value: progress?[keyPath: def.keyPath] ?? 0, keyPath: def.keyPath)
                    }
                }
                .frame(maxWidth: .infinity)

                if availablePoints > 0 {
                    HStack(spacing: 6) {
                        Image(systemName: "plus.diamond.fill").font(.system(size: 11))
                        Text("AVAILABLE POINTS: \(availablePoints)")
                            .font(Sys.mono(11, weight: .bold)).tracking(1)
                    }
                    .foregroundStyle(Sys.gold)
                    .systemGlow(Sys.gold, radius: 5, intensity: 0.6)
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 6)
                    .background {
                        AngularCutRect(cut: 6).fill(Sys.gold.opacity(0.08))
                            .overlay(AngularCutRect(cut: 6).stroke(Sys.gold.opacity(0.5), lineWidth: 1))
                    }
                }

                // EXP bar
                VStack(alignment: .leading, spacing: 6) {
                    HStack {
                        Text("EXP")
                            .font(Sys.mono(10, weight: .bold))
                            .tracking(2)
                            .foregroundStyle(Sys.textDim)
                        Spacer()
                        Text("\(progress?.pointsIntoCurrentLevel ?? 0) / \(progress?.pointsForNextLevel ?? UserProgress.pointsPerLevel)")
                            .font(Sys.mono(10, weight: .bold))
                            .foregroundStyle(Sys.accent)
                    }
                    SystemProgressBar(value: progress?.levelProgress ?? 0)
                }
            }
        }
    }

    /// One colon-aligned row of the status sheet (fixed-width label so the
    /// colons line up vertically).
    private func sheetRow(_ label: String, _ value: String,
                          valueColor: Color = Sys.text,
                          trailing: AnyView? = nil) -> some View {
        HStack(spacing: 0) {
            Text(label)
                .font(Sys.mono(12, weight: .semibold))
                .foregroundStyle(Sys.textDim)
                .frame(width: 92, alignment: .leading)
            Text(":")
                .font(Sys.mono(12))
                .foregroundStyle(Sys.textDim)
            Text(" \(value)")
                .font(Sys.mono(13, weight: .bold))
                .foregroundStyle(valueColor)
                .systemGlow(valueColor == Sys.text ? .clear : valueColor, radius: 4, intensity: 0.5)
            Spacer(minLength: 4)
            if let trailing { trailing }
        }
    }

    /// Center-aligned, colon-aligned allocatable stat row with a large + control.
    private func statAllocRow(_ name: String, value: Int,
                              keyPath: ReferenceWritableKeyPath<UserProgress, Int>) -> some View {
        HStack(spacing: 8) {
            Text(name)
                .font(Sys.mono(13, weight: .semibold))
                .foregroundStyle(Sys.textDim)
                .frame(width: 104, alignment: .trailing)
            Text(":")
                .font(Sys.mono(13))
                .foregroundStyle(Sys.textDim)
            Text("\(value)")
                .font(Sys.mono(15, weight: .bold))
                .foregroundStyle(Sys.text)
                .frame(width: 26, alignment: .leading)
            if availablePoints > 0 {
                Button { allocate(keyPath) } label: {
                    Image(systemName: "plus")
                        .font(.system(size: 15, weight: .bold))
                        .foregroundStyle(Sys.gold)
                        .frame(width: 38, height: 30)
                        .background {
                            AngularCutRect(cut: 5).fill(Sys.gold.opacity(0.12))
                                .overlay(AngularCutRect(cut: 5).stroke(Sys.gold.opacity(0.6), lineWidth: 1))
                        }
                }
                .buttonStyle(.plain)
            }
        }
        .frame(minHeight: 30)
    }

    private func allocate(_ keyPath: ReferenceWritableKeyPath<UserProgress, Int>) {
        guard let progress, progress.availableStatPoints > 0 else { return }
        progress[keyPath: keyPath] += 1
        progress.availableStatPoints -= 1
        // Stat milestone: a Special chest every 10 points in a stat.
        if progress[keyPath: keyPath] % 10 == 0 {
            progress.specialChests += 1
        }
        SoundManager.shared.play(.tap)
        // No synchronous save here — SwiftData autosaves; see MainShell's
        // background-save. Keeps the tap from hitching on disk I/O.
    }

    // MARK: - Vault & Inventory

    private func openChest(_ type: ChestType) {
        guard let progress else { return }
        let count = type == .normal ? progress.normalChests : progress.specialChests
        guard count > 0 else { return }
        if type == .normal { progress.normalChests -= 1 } else { progress.specialChests -= 1 }
        let reward = ChestSystem(context: context).open(type)
        events.revealChest(reward)
    }

    private var vaultPanel: some View {
        SystemPanel(title: "Vault") {
            VStack(spacing: 10) {
                chestRow(.normal, count: progress?.normalChests ?? 0)
                chestRow(.special, count: progress?.specialChests ?? 0)
            }
        }
    }

    private func chestRow(_ type: ChestType, count: Int) -> some View {
        HStack(spacing: 12) {
            Image(systemName: type.icon)
                .font(.system(size: 20))
                .foregroundStyle(type.color)
                .systemGlow(type.color, radius: 5, intensity: 0.6)
                .frame(width: 30)
            VStack(alignment: .leading, spacing: 2) {
                Text(type.title.uppercased())
                    .font(Sys.mono(12, weight: .bold)).tracking(1)
                    .foregroundStyle(Sys.text)
                Text("× \(count)")
                    .font(Sys.mono(11)).foregroundStyle(Sys.textDim)
            }
            Spacer()
            Button("Open") { openChest(type) }
                .buttonStyle(.system(accent: type.color, filled: count > 0))
                .disabled(count == 0)
                .opacity(count > 0 ? 1 : 0.4)
        }
    }

    private var inventoryPanel: some View {
        SystemPanel(title: "Inventory") {
            if inventory.isEmpty {
                Text("No items yet.\nOpen chests to collect items.")
                    .font(Sys.mono(12))
                    .foregroundStyle(Sys.textDim)
                    .multilineTextAlignment(.center)
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 18)
            } else {
                LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 10), count: 4), spacing: 14) {
                    ForEach(sortedInventory) { inv in
                        Button { showItemInfo(inv) } label: { ItemCell(entry: inv) }
                            .buttonStyle(.plain)
                    }
                }
            }
        }
    }

    /// Highest tier first, then most recently obtained.
    private var sortedInventory: [InventoryItem] {
        inventory.sorted {
            let a = ItemTier(rawValue: $0.tier) ?? .e
            let b = ItemTier(rawValue: $1.tier) ?? .e
            if a != b { return a > b }
            return $0.dateObtained > $1.dateObtained
        }
    }

    private func showItemInfo(_ entry: InventoryItem) {
        let tier = ItemTier(rawValue: entry.tier) ?? .e
        let name = entry.definition?.name ?? "Unknown Item"
        let desc = entry.definition?.description ?? "This item is no longer in the catalog."
        events.notify(SystemMessage(
            title: name,
            body: "\(tier.rawValue)-RANK · ×\(entry.count)\n\(desc)",
            accent: tier.color,
            confirmLabel: "Close"
        ))
    }

    private var statsPanel: some View {
        SystemPanel(title: "Records") {
            VStack(spacing: 0) {
                statRow("TOTAL EXP", "\(progress?.totalPoints ?? 0)", "bolt.fill", Sys.accent)
                divider
                HStack {
                    StreakFlame(streak: progress?.currentStreak ?? 0, size: 16)
                        .frame(width: 22, height: 22)
                    Text("CURRENT STREAK")
                        .font(Sys.mono(12, weight: .medium))
                        .tracking(1)
                        .foregroundStyle(Sys.textDim)
                    Spacer()
                    Text("\(progress?.currentStreak ?? 0) DAYS")
                        .font(Sys.mono(14, weight: .bold))
                        .foregroundStyle(Sys.text)
                        .systemGlow(Sys.gold, radius: 4, intensity: 0.5)
                }
                .padding(.vertical, 11)
                divider
                statRow("LONGEST STREAK", "\(progress?.longestStreak ?? 0) DAYS", "crown.fill", Sys.gold)
            }
        }
    }

    private var achievementsPanel: some View {
        SystemPanel(title: "Achievements") {
            VStack(alignment: .leading, spacing: 12) {
                HStack {
                    Text("BADGES EARNED")
                        .font(Sys.mono(10, weight: .semibold))
                        .tracking(1)
                        .foregroundStyle(Sys.textDim)
                    Spacer()
                    Text("\(unlockedCount) / \(AchievementCatalog.all.count)")
                        .font(Sys.mono(11, weight: .bold))
                        .foregroundStyle(Sys.gold)
                        .systemGlow(Sys.gold, radius: 5)
                }
                LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 10), count: 4), spacing: 14) {
                    ForEach(AchievementCatalog.all) { achievement in
                        let unlocked = achievement.isUnlocked(snapshot)
                        Button {
                            SoundManager.shared.play(.tap)
                            showAchievementInfo(achievement, unlocked: unlocked)
                        } label: {
                            BadgeCell(achievement: achievement, unlocked: unlocked)
                        }
                        .buttonStyle(.plain)
                    }
                }
            }
        }
    }

    private func showAchievementInfo(_ a: Achievement, unlocked: Bool) {
        let body = unlocked
            ? "UNLOCKED ✓\n\(a.detail).\nReward: +\(a.bonusXP) EXP"
            : "LOCKED\nHow to unlock: \(a.detail).\nReward: +\(a.bonusXP) EXP"
        events.notify(SystemMessage(
            title: a.title,
            body: body,
            accent: unlocked ? a.color : Sys.textDim,
            confirmLabel: "Close"
        ))
    }

    // MARK: - Account

    /// Shown only when signed in: who the session belongs to + SIGN OUT.
    private func accountPanel(_ user: AuthUser) -> some View {
        SystemPanel(title: "Account") {
            HStack(spacing: 12) {
                Image(systemName: "person.crop.circle.fill")
                    .font(.system(size: 20))
                    .foregroundStyle(Sys.accent)
                    .systemGlow(Sys.accent, radius: 5, intensity: 0.6)
                    .frame(width: 30)
                VStack(alignment: .leading, spacing: 2) {
                    Text(user.email ?? user.displayName ?? "Player")
                        .font(Sys.mono(12, weight: .bold))
                        .foregroundStyle(Sys.text)
                        .lineLimit(1)
                        .truncationMode(.middle)
                    Text(user.provider == .google ? "GOOGLE LINK" : "EMAIL LINK")
                        .font(Sys.mono(10)).tracking(1)
                        .foregroundStyle(Sys.textDim)
                }
                Spacer()
                Button("SIGN OUT") {
                    Task {
                        await auth.signOut()
                        continueOffline = false   // return to the login gate
                    }
                }
                .buttonStyle(.system())
            }
        }
    }

    private var divider: some View {
        Rectangle()
            .fill(Sys.accent.opacity(0.15))
            .frame(height: 1)
            .padding(.vertical, 2)
    }

    private func statRow(_ label: String, _ value: String, _ icon: String, _ accent: Color) -> some View {
        HStack {
            Image(systemName: icon)
                .font(.system(size: 13))
                .foregroundStyle(accent)
                .systemGlow(accent, radius: 5)
                .frame(width: 22)
            Text(label)
                .font(Sys.mono(12, weight: .medium))
                .tracking(1)
                .foregroundStyle(Sys.textDim)
            Spacer()
            Text(value)
                .font(Sys.mono(14, weight: .bold))
                .foregroundStyle(Sys.text)
                .systemGlow(accent, radius: 4, intensity: 0.5)
        }
        .padding(.vertical, 11)
    }

}

/// A single inventory item: tier-colored frame, icon, name, and stack count.
private struct ItemCell: View {
    let entry: InventoryItem

    private var tier: ItemTier { ItemTier(rawValue: entry.tier) ?? .e }
    private var def: Item? { entry.definition }

    var body: some View {
        VStack(spacing: 5) {
            ZStack(alignment: .topTrailing) {
                ZStack {
                    AngularCutRect(cut: 7)
                        .fill(tier.color.opacity(0.14))
                        .overlay(AngularCutRect(cut: 7).stroke(tier.color, lineWidth: 1.2))
                        .frame(width: 52, height: 52)
                        .systemGlow(tier.color, radius: 6, intensity: 0.6)
                    Image(systemName: def?.symbol ?? "cube.fill")
                        .font(.system(size: 21))
                        .foregroundStyle(tier.color)
                        .systemGlow(tier.color, radius: 5)
                }
                if entry.count > 1 {
                    Text("×\(entry.count)")
                        .font(Sys.mono(8, weight: .bold))
                        .foregroundStyle(.black)
                        .padding(.horizontal, 4).padding(.vertical, 1)
                        .background(AngularCutRect(cut: 3).fill(tier.color))
                        .offset(x: 6, y: -4)
                }
            }
            Text(def?.name ?? "Unknown")
                .font(Sys.mono(8, weight: .medium))
                .multilineTextAlignment(.center)
                .foregroundStyle(Sys.text)
                .lineLimit(2)
                .frame(height: 22, alignment: .top)
                .minimumScaleFactor(0.7)
        }
    }
}

/// A single achievement badge: glowing when unlocked, dimmed + locked otherwise.
private struct BadgeCell: View {
    let achievement: Achievement
    let unlocked: Bool

    var body: some View {
        VStack(spacing: 5) {
            ZStack {
                AngularCutRect(cut: 7)
                    .fill((unlocked ? achievement.color : Sys.textDim).opacity(unlocked ? 0.14 : 0.05))
                    .overlay(
                        AngularCutRect(cut: 7)
                            .stroke(unlocked ? achievement.color : Sys.textDim.opacity(0.4), lineWidth: 1.2)
                    )
                    .frame(width: 52, height: 52)
                    .systemGlow(unlocked ? achievement.color : .clear, radius: unlocked ? 7 : 0,
                                intensity: unlocked ? 0.7 : 0)

                Image(systemName: unlocked ? achievement.icon : "lock.fill")
                    .font(.system(size: unlocked ? 21 : 16, weight: .semibold))
                    .foregroundStyle(unlocked ? achievement.color : Sys.textDim.opacity(0.5))
                    .systemGlow(unlocked ? achievement.color : .clear, radius: unlocked ? 6 : 0)
            }
            Text(achievement.title)
                .font(Sys.mono(8, weight: .medium))
                .multilineTextAlignment(.center)
                .foregroundStyle(unlocked ? Sys.text : Sys.textDim.opacity(0.6))
                .lineLimit(2)
                .frame(height: 22, alignment: .top)
                .minimumScaleFactor(0.7)
        }
        .opacity(unlocked ? 1 : 0.7)
    }
}

#Preview {
    ZStack {
        Sys.voidBackground
        ProgressDashboardView()
    }
    .modelContainer(PreviewData.container)
    .environment(SystemEvents())
    .environment(AuthController(backend: LocalAuthBackend()))
}
