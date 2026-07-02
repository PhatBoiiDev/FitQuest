import SwiftUI
import SwiftData

/// The Fuel tab: a System-styled intake log for the selected day — colon-
/// aligned daily totals, the list of foods consumed, and a hand-built LOG FOOD
/// slide-up (no Apple sheet). Chevrons flip to previous days.
struct CalorieTrackerView: View {
    @Environment(\.modelContext) private var context

    @Query(sort: \FoodEntry.timestamp) private var allEntries: [FoodEntry]

    /// Start-of-day being displayed (defaults to today).
    @State private var selectedDay: Date = DailyLog.normalize(Date())
    @State private var addOpen = false

    private var entries: [FoodEntry] { allEntries.filter { $0.day == selectedDay } }
    private var isToday: Bool { selectedDay == DailyLog.normalize(Date()) }

    var body: some View {
        ZStack {
            ScrollView {
                VStack(spacing: 16) {
                    titleBar
                    totalsPanel
                    logPanel
                }
                .padding(.horizontal, 16)
                .padding(.top, 8)
                .padding(.bottom, 24)
            }
            .scrollIndicators(.hidden)

            // Hand-built bottom slide-up for logging food (no stock sheet).
            if addOpen {
                Color.black.opacity(0.55)
                    .ignoresSafeArea()
                    .onTapGesture { closeAdd() }
                    .transition(.opacity)

                FoodEntryEditorPanel(day: selectedDay, onClose: { closeAdd() })
                    .frame(maxHeight: .infinity, alignment: .bottom)
                    .transition(.move(edge: .bottom).combined(with: .opacity))
            }
        }
        .animation(.spring(response: 0.42, dampingFraction: 0.86), value: addOpen)
    }

    private func closeAdd() {
        SoundManager.shared.play(.closeMenu)
        withAnimation { addOpen = false }
    }

    // MARK: - Title / day selector

    private var titleBar: some View {
        HStack {
            VStack(alignment: .leading, spacing: 3) {
                Text("INTAKE")
                    .font(Sys.display(24, weight: .black))
                    .tracking(4)
                    .foregroundStyle(Sys.text)
                    .systemGlow(Sys.accent, radius: 8)
                Text(isToday ? "TODAY // \(Self.dayFormatter.string(from: selectedDay))"
                             : Self.dayFormatter.string(from: selectedDay))
                    .font(Sys.mono(11, weight: .bold))
                    .tracking(1)
                    .foregroundStyle(Sys.accent)
                    .systemGlow(Sys.accent, radius: 3, intensity: 0.4)
            }
            Spacer()
            dayStepButton("chevron.left", enabled: true) { shiftDay(-1) }
            dayStepButton("chevron.right", enabled: !isToday) { shiftDay(1) }
        }
        .hologramFlicker()
    }

    private func dayStepButton(_ icon: String, enabled: Bool, action: @escaping () -> Void) -> some View {
        Button {
            SoundManager.shared.play(.tap)
            action()
        } label: {
            Image(systemName: icon)
                .font(.system(size: 14, weight: .bold))
                .foregroundStyle(enabled ? Sys.accent : Sys.textDim.opacity(0.4))
                .frame(width: 38, height: 34)
                .background {
                    AngularCutRect(cut: 6)
                        .fill(Sys.accent.opacity(enabled ? 0.08 : 0.02))
                        .overlay(AngularCutRect(cut: 6).stroke(Sys.accent.opacity(enabled ? 0.5 : 0.15), lineWidth: 1))
                }
        }
        .buttonStyle(.plain)
        .disabled(!enabled)
    }

    private func shiftDay(_ delta: Int) {
        guard let shifted = Calendar.current.date(byAdding: .day, value: delta, to: selectedDay) else { return }
        let normalized = DailyLog.normalize(shifted)
        selectedDay = min(normalized, DailyLog.normalize(Date()))
    }

    private static let dayFormatter: DateFormatter = {
        let f = DateFormatter()
        f.dateFormat = "yyyy.MM.dd"
        return f
    }()

    // MARK: - Totals

    private var totalCalories: Double { entries.reduce(0) { $0 + $1.calories } }

    private var totalsPanel: some View {
        SystemPanel(title: "Daily Totals", style: .standard) {
            VStack(alignment: .leading, spacing: 8) {
                totalRow("Calories", totalCalories, unit: "KCAL", emphasized: true)
                Rectangle().fill(Sys.accent.opacity(0.18)).frame(height: 1)
                    .padding(.vertical, 2)
                totalRow("Protein", entries.reduce(0) { $0 + $1.protein }, unit: "G")
                totalRow("Carbs",   entries.reduce(0) { $0 + $1.carbs },   unit: "G")
                totalRow("Sugar",   entries.reduce(0) { $0 + $1.sugar },   unit: "G")
                totalRow("Fats",    entries.reduce(0) { $0 + $1.fats },    unit: "G")
                totalRow("Fiber",   entries.reduce(0) { $0 + $1.fiber },   unit: "G")
            }
        }
    }

    /// One colon-aligned readout row (fixed-width label so the colons line up,
    /// same convention as the Player status sheet).
    private func totalRow(_ label: String, _ value: Double, unit: String, emphasized: Bool = false) -> some View {
        HStack(spacing: 0) {
            Text(label)
                .font(Sys.mono(12, weight: .semibold))
                .foregroundStyle(Sys.textDim)
                .frame(width: 92, alignment: .leading)
            Text(":")
                .font(Sys.mono(12))
                .foregroundStyle(Sys.textDim)
            Text(" \(Self.fmt(value))")
                .font(Sys.mono(emphasized ? 15 : 13, weight: .bold))
                .foregroundStyle(emphasized ? Sys.accent : Sys.text)
                .systemGlow(emphasized ? Sys.accent : .clear, radius: 4, intensity: 0.5)
            Text(" \(unit)")
                .font(Sys.mono(9, weight: .semibold))
                .tracking(1)
                .foregroundStyle(Sys.textDim)
            Spacer(minLength: 0)
        }
    }

    /// Whole numbers render without a decimal tail; fractional grams keep one.
    static func fmt(_ value: Double) -> String {
        value == value.rounded()
            ? String(Int(value))
            : String(format: "%.1f", value)
    }

    // MARK: - Food log

    private var logPanel: some View {
        SystemPanel(title: "Consumed", style: .prominent) {
            VStack(alignment: .leading, spacing: 8) {
                if entries.isEmpty {
                    Text(isToday
                         ? "NO INTAKE LOGGED.\nRegister your first meal below."
                         : "NO INTAKE LOGGED ON THIS DAY.")
                        .font(Sys.mono(12))
                        .foregroundStyle(Sys.textDim)
                        .multilineTextAlignment(.center)
                        .frame(maxWidth: .infinity, alignment: .center)
                        .padding(.vertical, 20)
                } else {
                    ForEach(entries) { entry in
                        FoodRow(entry: entry) { delete(entry) }
                    }
                }

                Button {
                    SoundManager.shared.play(.openMenu)
                    withAnimation { addOpen = true }
                } label: {
                    HStack {
                        Image(systemName: "plus.circle.fill")
                        Text("LOG FOOD").font(Sys.mono(12, weight: .bold)).tracking(1)
                    }
                    .foregroundStyle(Sys.accent)
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 10)
                    .background { AngularCutRect(cut: 6).stroke(Sys.accent.opacity(0.4), lineWidth: 1) }
                }
                .buttonStyle(.plain)
                .padding(.top, entries.isEmpty ? 0 : 4)
            }
        }
    }

    private func delete(_ entry: FoodEntry) {
        SoundManager.shared.play(.uncomplete)
        withAnimation(.spring(response: 0.3, dampingFraction: 0.8)) {
            context.delete(entry)
        }
        // No synchronous save here — autosave + the scenePhase save cover it.
    }
}

/// One consumed food: name + macro readout line, calories, and a dim delete.
private struct FoodRow: View {
    let entry: FoodEntry
    let onDelete: () -> Void

    var body: some View {
        HStack(spacing: 12) {
            VStack(alignment: .leading, spacing: 3) {
                Text(entry.name)
                    .font(Sys.mono(14, weight: .medium))
                    .foregroundStyle(Sys.text)
                    .lineLimit(1)
                Text(macroLine)
                    .font(Sys.mono(9))
                    .tracking(1)
                    .foregroundStyle(Sys.textDim.opacity(0.8))
                    .lineLimit(1)
            }
            Spacer(minLength: 8)
            Text("\(CalorieTrackerView.fmt(entry.calories)) KCAL")
                .font(Sys.mono(11, weight: .bold))
                .foregroundStyle(Sys.accent)
                .systemGlow(Sys.accent, radius: 4, intensity: 0.5)
            Button(action: onDelete) {
                Image(systemName: "xmark")
                    .font(.system(size: 11, weight: .bold))
                    .foregroundStyle(Sys.textDim.opacity(0.7))
                    .frame(width: 26, height: 26)
                    .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
        }
        .padding(.leading, 12)
        .padding(.trailing, 6)
        .padding(.vertical, 10)
        .background {
            AngularCutRect(cut: 6).fill(Sys.accent.opacity(0.05))
                .overlay(AngularCutRect(cut: 6).stroke(Sys.accent.opacity(0.25), lineWidth: 1))
        }
    }

    private var macroLine: String {
        let f = CalorieTrackerView.fmt
        return "P\(f(entry.protein)) C\(f(entry.carbs)) F\(f(entry.fats)) SU\(f(entry.sugar)) FI\(f(entry.fiber))"
    }
}

/// Hand-built bottom slide-up for registering a food (follows the
/// `ExerciseEditorPanel` field pattern; decimal-pad keyboard for numbers).
private struct FoodEntryEditorPanel: View {
    @Environment(\.modelContext) private var context
    let day: Date
    var onClose: () -> Void

    @State private var name = ""
    @State private var calories = ""
    @State private var protein = ""
    @State private var carbs = ""
    @State private var sugar = ""
    @State private var fats = ""
    @State private var fiber = ""
    @FocusState private var focusName: Bool

    private var canSave: Bool { !name.trimmingCharacters(in: .whitespaces).isEmpty }

    var body: some View {
        VStack(spacing: 0) {
            header

            VStack(alignment: .leading, spacing: 12) {
                field("NAME") {
                    TextField("", text: $name, prompt: Text("Food name").foregroundColor(Sys.textDim))
                        .font(Sys.mono(15)).foregroundStyle(Sys.text).tint(Sys.accent)
                        .focused($focusName)
                        .submitLabel(.done)
                }

                HStack(spacing: 10) {
                    numField("CALORIES", value: $calories, unit: "KCAL")
                    numField("PROTEIN", value: $protein, unit: "G")
                }
                HStack(spacing: 10) {
                    numField("CARBS", value: $carbs, unit: "G")
                    numField("FATS", value: $fats, unit: "G")
                }
                HStack(spacing: 10) {
                    numField("SUGAR", value: $sugar, unit: "G")
                    numField("FIBER", value: $fiber, unit: "G")
                }

                Button("Register") {
                    SoundManager.shared.play(.confirm)
                    save()
                }
                .buttonStyle(.system(filled: true))
                .frame(maxWidth: .infinity)
                .disabled(!canSave)
                .opacity(canSave ? 1 : 0.4)
            }
            .padding(16)
        }
        .background {
            ZStack {
                Color(red: 0.01, green: 0.02, blue: 0.04)
                SystemGridTexture(spacing: 40).opacity(0.6)
            }
            .ignoresSafeArea()
        }
        .overlay(alignment: .top) {
            Rectangle().fill(Sys.accent).frame(height: 1.5)
                .systemGlow(Sys.accent, radius: 6)
        }
        .onAppear { focusName = true }
    }

    private var header: some View {
        HStack(spacing: 10) {
            Rectangle().fill(Sys.accent).frame(width: 3, height: 14).systemGlow(Sys.accent, radius: 4)
            Text("REGISTER INTAKE")
                .font(Sys.mono(13, weight: .bold)).tracking(2).foregroundStyle(Sys.text)
                .systemGlow(Sys.accent, radius: 4)
            Spacer()
            Button {
                SoundManager.shared.play(.closeMenu)
                onClose()
            } label: {
                Image(systemName: "xmark")
                    .font(.system(size: 15, weight: .bold))
                    .foregroundStyle(Sys.accent)
            }
            .buttonStyle(.plain)
        }
        .padding(.horizontal, 16).padding(.top, 14).padding(.bottom, 10)
        .overlay(alignment: .bottom) { Rectangle().fill(Sys.accent.opacity(0.3)).frame(height: 1) }
    }

    private func field<C: View>(_ label: String, @ViewBuilder content: () -> C) -> some View {
        VStack(alignment: .leading, spacing: 5) {
            Text(label).font(Sys.mono(10, weight: .bold)).tracking(2).foregroundStyle(Sys.textDim)
            content()
                .padding(.horizontal, 12).padding(.vertical, 9)
                .background {
                    AngularCutRect(cut: 6).fill(Sys.accent.opacity(0.05))
                        .overlay(AngularCutRect(cut: 6).stroke(Sys.accent.opacity(0.35), lineWidth: 1))
                }
        }
    }

    private func numField(_ label: String, value: Binding<String>, unit: String) -> some View {
        field(label) {
            HStack(spacing: 6) {
                TextField("", text: value, prompt: Text("0").foregroundColor(Sys.textDim))
                    .keyboardType(.decimalPad)
                    .font(Sys.mono(15, weight: .bold))
                    .foregroundStyle(Sys.text)
                    .tint(Sys.accent)
                Text(unit)
                    .font(Sys.mono(9, weight: .semibold)).tracking(1)
                    .foregroundStyle(Sys.textDim)
            }
        }
    }

    /// Locale-tolerant numeric parse ("1,5" and "1.5" both read as 1.5).
    private func parse(_ text: String) -> Double {
        Double(text.trimmingCharacters(in: .whitespaces).replacingOccurrences(of: ",", with: ".")) ?? 0
    }

    private func save() {
        let trimmed = name.trimmingCharacters(in: .whitespaces)
        guard !trimmed.isEmpty else { return }
        let entry = FoodEntry(
            name: trimmed,
            calories: max(0, parse(calories)),
            fats: max(0, parse(fats)),
            carbs: max(0, parse(carbs)),
            sugar: max(0, parse(sugar)),
            protein: max(0, parse(protein)),
            fiber: max(0, parse(fiber)),
            timestamp: Date(),
            day: day
        )
        context.insert(entry)
        // No synchronous save — autosave + the scenePhase save cover it.
        onClose()
    }
}

#Preview {
    ZStack {
        Sys.voidBackground
        CalorieTrackerView()
    }
    .modelContainer(PreviewData.container)
    .environment(SystemEvents())
}
