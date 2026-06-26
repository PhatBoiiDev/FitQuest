import SwiftUI
import SwiftData

/// Custom "Daily Routine" menu that slides in from the right edge (no Apple
/// sheet). Manages exercise sets and their objectives; the add/edit editor is a
/// hand-built slide-over, not a presented sheet.
struct RoutineDrawer: View {
    @Binding var isOpen: Bool

    @Environment(\.modelContext) private var context
    @Query private var sets: [ExerciseSet]
    @Query private var progressList: [UserProgress]

    @State private var editingExercise: Exercise?
    @State private var addingExercise = false
    @State private var editMode: EditMode = .inactive
    @State private var showNewSet = false
    @State private var showRename = false
    @State private var setNameField = ""

    private var progress: UserProgress? { progressList.first }
    private var orderedSets: [ExerciseSet] { sets.sorted { $0.sortOrder < $1.sortOrder } }
    private var activeSet: ExerciseSet? {
        if let id = progress?.activeSetID, let m = sets.first(where: { $0.id == id }) { return m }
        return orderedSets.first
    }
    private var exercises: [Exercise] { activeSet?.orderedExercises ?? [] }
    private var editorOpen: Bool { addingExercise || editingExercise != nil }

    var body: some View {
        GeometryReader { geo in
            let panelWidth = min(geo.size.width * 0.88, 430)
            ZStack(alignment: .trailing) {
                if isOpen {
                    Color.black.opacity(0.55)
                        .ignoresSafeArea()
                        .onTapGesture { close() }
                        .transition(.opacity)

                    panel(width: panelWidth)
                        .frame(width: panelWidth)
                        .frame(maxHeight: .infinity)
                        .transition(.move(edge: .trailing))
                }
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
        }
        .ignoresSafeArea(.container, edges: .bottom)
        .animation(.spring(response: 0.42, dampingFraction: 0.86), value: isOpen)
        .alert("New Set", isPresented: $showNewSet) {
            TextField("Set name", text: $setNameField)
            Button("Cancel", role: .cancel) {}
            Button("Create") { createSet() }
        }
        .alert("Rename Set", isPresented: $showRename) {
            TextField("Set name", text: $setNameField)
            Button("Cancel", role: .cancel) {}
            Button("Save") { renameActiveSet() }
        }
    }

    // MARK: - Panel

    private func panel(width: CGFloat) -> some View {
        ZStack {
            VStack(spacing: 0) {
                header
                setsBar
                listSection
            }
            .background(panelBackground)
            .overlay(alignment: .leading) {
                Rectangle().fill(Sys.accent).frame(width: 1.5)
                    .systemGlow(Sys.accent, radius: 6)
            }

            // Hand-built editor slide-over
            if editorOpen {
                ExerciseEditorPanel(
                    exercise: editingExercise,
                    targetSet: activeSet,
                    onClose: { closeEditor() }
                )
                .frame(width: width)
                .background(panelBackground)
                .transition(.move(edge: .trailing))
            }
        }
        .animation(.spring(response: 0.4, dampingFraction: 0.85), value: editorOpen)
    }

    private var panelBackground: some View {
        ZStack {
            Color(red: 0.01, green: 0.02, blue: 0.04)
            SystemGridTexture(spacing: 40).opacity(0.6)
        }
        .ignoresSafeArea()
    }

    private var header: some View {
        HStack(spacing: 10) {
            Rectangle().fill(Sys.accent).frame(width: 3, height: 16).systemGlow(Sys.accent, radius: 4)
            Text("DAILY ROUTINE")
                .font(Sys.mono(14, weight: .bold))
                .tracking(2)
                .foregroundStyle(Sys.text)
                .systemGlow(Sys.accent, radius: 5)
            Spacer()
            Button {
                Haptic.tap()
                withAnimation { editMode = editMode == .active ? .inactive : .active }
            } label: {
                Image(systemName: "arrow.up.arrow.down")
                    .font(.system(size: 14, weight: .bold))
                    .foregroundStyle(editMode == .active ? Sys.accentBright : Sys.textDim)
            }
            Button {
                close()
            } label: {
                Image(systemName: "xmark")
                    .font(.system(size: 15, weight: .bold))
                    .foregroundStyle(Sys.accent)
            }
        }
        .padding(.horizontal, 16)
        .padding(.top, 16)
        .padding(.bottom, 12)
        .overlay(alignment: .bottom) {
            Rectangle().fill(Sys.accent.opacity(0.3)).frame(height: 1)
        }
    }

    private var setsBar: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 8) {
                ForEach(orderedSets) { set in
                    let active = set.id == activeSet?.id
                    Button {
                        SoundManager.shared.play(.tap)
                        Haptic.tap()
                        progress?.activeSetID = set.id
                        try? context.save()
                    } label: {
                        Text(set.name.uppercased())
                            .font(Sys.mono(11, weight: .bold)).tracking(1)
                            .foregroundStyle(active ? Color.black : Sys.textDim)
                            .padding(.horizontal, 13).padding(.vertical, 7)
                            .background {
                                AngularCutRect(cut: 6)
                                    .fill(active ? Sys.accent : Sys.accent.opacity(0.06))
                                    .overlay(AngularCutRect(cut: 6).stroke(Sys.accent.opacity(active ? 1 : 0.35), lineWidth: 1))
                            }
                            .systemGlow(Sys.accent, radius: active ? 5 : 0, intensity: active ? 0.6 : 0)
                    }
                    .buttonStyle(.plain)
                    .contextMenu {
                        Button { setNameField = set.name; progress?.activeSetID = set.id; showRename = true } label: {
                            Label("Rename", systemImage: "pencil")
                        }
                        if orderedSets.count > 1 {
                            Button(role: .destructive) { deleteSet(set) } label: { Label("Delete", systemImage: "trash") }
                        }
                    }
                }
                Button {
                    SoundManager.shared.play(.tap); setNameField = ""; showNewSet = true
                } label: {
                    Image(systemName: "plus")
                        .font(.system(size: 12, weight: .bold))
                        .foregroundStyle(Sys.accent)
                        .padding(.horizontal, 11).padding(.vertical, 7)
                        .background { AngularCutRect(cut: 6).stroke(Sys.accent.opacity(0.5), lineWidth: 1) }
                }
                .buttonStyle(.plain)
            }
            .padding(.horizontal, 16)
            .padding(.vertical, 12)
        }
    }

    private var listSection: some View {
        List {
            ForEach(exercises) { exercise in
                Button {
                    SoundManager.shared.play(.tap); Haptic.tap(); editingExercise = exercise
                } label: { row(exercise) }
                .buttonStyle(.plain)
                .listRowBackground(Color.clear)
                .listRowSeparator(.hidden)
                .listRowInsets(EdgeInsets(top: 4, leading: 14, bottom: 4, trailing: 14))
            }
            .onDelete(perform: delete)
            .onMove(perform: move)

            Button {
                SoundManager.shared.play(.tap); Haptic.tap(); addingExercise = true
            } label: {
                HStack {
                    Image(systemName: "plus.circle.fill")
                    Text("ADD OBJECTIVE").font(Sys.mono(12, weight: .bold)).tracking(1)
                }
                .foregroundStyle(Sys.accent)
                .frame(maxWidth: .infinity)
                .padding(.vertical, 10)
                .background { AngularCutRect(cut: 6).stroke(Sys.accent.opacity(0.4), lineWidth: 1) }
            }
            .buttonStyle(.plain)
            .listRowBackground(Color.clear)
            .listRowSeparator(.hidden)
            .listRowInsets(EdgeInsets(top: 8, leading: 14, bottom: 30, trailing: 14))
        }
        .listStyle(.plain)
        .scrollContentBackground(.hidden)
        .environment(\.editMode, $editMode)
    }

    private func row(_ exercise: Exercise) -> some View {
        HStack(spacing: 12) {
            VStack(alignment: .leading, spacing: 3) {
                Text(exercise.name).font(Sys.mono(14, weight: .medium)).foregroundStyle(Sys.text)
                Text(exercise.reps > 0 ? "\(exercise.category.uppercased()) · \(exercise.reps) REPS" : exercise.category.uppercased())
                    .font(Sys.mono(9)).tracking(1).foregroundStyle(Sys.textDim)
            }
            Spacer()
            Text("+\(exercise.points)")
                .font(Sys.mono(11, weight: .bold)).foregroundStyle(Sys.accent)
                .systemGlow(Sys.accent, radius: 4, intensity: 0.5)
            Image(systemName: "chevron.right").font(.system(size: 10)).foregroundStyle(Sys.textDim)
        }
        .padding(.horizontal, 12).padding(.vertical, 11)
        .background {
            AngularCutRect(cut: 6).fill(Sys.accent.opacity(0.05))
                .overlay(AngularCutRect(cut: 6).stroke(Sys.accent.opacity(0.25), lineWidth: 1))
        }
        .contentShape(Rectangle())
    }

    // MARK: - Actions

    private func close() {
        SoundManager.shared.play(.closeMenu); Haptic.tap()
        withAnimation { isOpen = false }
    }
    private func closeEditor() {
        addingExercise = false
        editingExercise = nil
    }

    private func delete(at offsets: IndexSet) {
        let items = exercises
        for index in offsets { context.delete(items[index]) }
        for (i, ex) in exercises.enumerated() where ex.sortOrder != i { ex.sortOrder = i }
        try? context.save()
    }
    private func move(from source: IndexSet, to destination: Int) {
        var reordered = exercises
        reordered.move(fromOffsets: source, toOffset: destination)
        for (i, ex) in reordered.enumerated() { ex.sortOrder = i }
        try? context.save()
    }
    private func createSet() {
        let name = setNameField.trimmingCharacters(in: .whitespaces); guard !name.isEmpty else { return }
        let newSet = ExerciseSet(name: name, sortOrder: (orderedSets.last?.sortOrder ?? -1) + 1)
        context.insert(newSet); progress?.activeSetID = newSet.id; try? context.save()
        SoundManager.shared.play(.confirm); Haptic.success()
    }
    private func renameActiveSet() {
        let name = setNameField.trimmingCharacters(in: .whitespaces)
        guard !name.isEmpty, let set = activeSet else { return }
        set.name = name; try? context.save()
    }
    private func deleteSet(_ set: ExerciseSet) {
        guard orderedSets.count > 1 else { return }
        let fallback = orderedSets.first { $0.id != set.id }
        context.delete(set); progress?.activeSetID = fallback?.id; try? context.save()
        Haptic.tap()
    }
}

/// Hand-built objective editor that slides over the drawer (no `.sheet`).
private struct ExerciseEditorPanel: View {
    @Environment(\.modelContext) private var context
    let exercise: Exercise?
    var targetSet: ExerciseSet?
    var onClose: () -> Void

    @State private var name = ""
    @State private var category = "General"
    @State private var points = 10
    @State private var reps = 0

    private var isEditing: Bool { exercise != nil }
    private let categories = ["General", "Strength", "Core", "Cardio", "Mobility"]

    var body: some View {
        VStack(spacing: 0) {
            HStack(spacing: 10) {
                Button {
                    SoundManager.shared.play(.closeMenu); onClose()
                } label: {
                    Image(systemName: "chevron.left").font(.system(size: 15, weight: .bold)).foregroundStyle(Sys.accent)
                }
                Text(isEditing ? "EDIT OBJECTIVE" : "NEW OBJECTIVE")
                    .font(Sys.mono(13, weight: .bold)).tracking(2).foregroundStyle(Sys.text)
                    .systemGlow(Sys.accent, radius: 4)
                Spacer()
            }
            .padding(.horizontal, 16).padding(.top, 16).padding(.bottom, 12)
            .overlay(alignment: .bottom) { Rectangle().fill(Sys.accent.opacity(0.3)).frame(height: 1) }

            ScrollView {
                VStack(alignment: .leading, spacing: 20) {
                    field("NAME") {
                        TextField("", text: $name, prompt: Text("Objective name").foregroundColor(Sys.textDim))
                            .font(Sys.mono(15)).foregroundStyle(Sys.text).tint(Sys.accent)
                    }
                    field("CATEGORY") {
                        Menu {
                            ForEach(categories, id: \.self) { c in Button(c) { category = c } }
                        } label: {
                            HStack {
                                Text(category).font(Sys.mono(15)).foregroundStyle(Sys.text)
                                Spacer()
                                Image(systemName: "chevron.up.chevron.down").font(.system(size: 11)).foregroundStyle(Sys.accent)
                            }
                        }
                    }
                    field("REPS (GOAL)") {
                        HStack {
                            Text(reps == 0 ? "No rep goal" : "\(reps) reps")
                                .font(Sys.mono(15, weight: .bold))
                                .foregroundStyle(reps == 0 ? Sys.textDim : Sys.accent)
                                .systemGlow(reps == 0 ? .clear : Sys.accent, radius: 4, intensity: 0.5)
                            Spacer()
                            Stepper("", value: $reps, in: 0...500, step: 1).labelsHidden().tint(Sys.accent)
                        }
                    }
                    field("REWARD") {
                        HStack {
                            Text("\(points) EXP").font(Sys.mono(15, weight: .bold)).foregroundStyle(Sys.accent)
                                .systemGlow(Sys.accent, radius: 4, intensity: 0.5)
                            Spacer()
                            Stepper("", value: $points, in: 1...100, step: 5).labelsHidden().tint(Sys.accent)
                        }
                    }
                    Button(isEditing ? "Save" : "Register") {
                        SoundManager.shared.play(.confirm); Haptic.success(); save()
                    }
                    .buttonStyle(.system(filled: true))
                    .frame(maxWidth: .infinity)
                    .disabled(name.trimmingCharacters(in: .whitespaces).isEmpty)
                    .opacity(name.trimmingCharacters(in: .whitespaces).isEmpty ? 0.4 : 1)
                }
                .padding(16)
            }
            .scrollIndicators(.hidden)
        }
        .onAppear {
            guard let exercise else { return }
            name = exercise.name; category = exercise.category; points = exercise.points; reps = exercise.reps
        }
    }

    private func field<C: View>(_ label: String, @ViewBuilder content: () -> C) -> some View {
        VStack(alignment: .leading, spacing: 7) {
            Text(label).font(Sys.mono(10, weight: .bold)).tracking(2).foregroundStyle(Sys.textDim)
            content()
                .padding(.horizontal, 12).padding(.vertical, 11)
                .background {
                    AngularCutRect(cut: 6).fill(Sys.accent.opacity(0.05))
                        .overlay(AngularCutRect(cut: 6).stroke(Sys.accent.opacity(0.35), lineWidth: 1))
                }
        }
    }

    private func save() {
        let trimmed = name.trimmingCharacters(in: .whitespaces)
        if let exercise {
            exercise.name = trimmed; exercise.category = category; exercise.points = points; exercise.reps = reps
        } else {
            let set = targetSet ?? SeedData.activeSet(context)
            let ex = Exercise(name: trimmed, category: category, points: points, reps: reps, sortOrder: set?.exercises.count ?? 0)
            ex.set = set
            context.insert(ex)
        }
        try? context.save()
        onClose()
    }
}
