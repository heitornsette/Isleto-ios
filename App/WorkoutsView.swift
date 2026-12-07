import Charts
import IsletoCore
import SwiftUI

/// Screens reached from the "Treino" tab.
enum WorkoutRoute: Hashable {
    case plan(Int64)
    case finished(Int64)
    case exercise(Int64)
    case library
    case history
}

/// "Treino" tab: the running workout, the week, the plans ("fichas") and the history.
struct WorkoutsView: View {
    @State private var model = WorkoutsModel()
    @State private var path: [WorkoutRoute] = []
    @State private var runningWorkout: Int64?
    @State private var askingPlanName = false
    @State private var newPlanName = ""
    @State private var showingCloud = false
    @State private var deletingPlan: WorkoutPlan?
    @State private var deletingWorkout: WorkoutSummary?
    @Environment(\.scenePhase) private var scenePhase

    /// Finished workouts shown in the tab; all of them are in "Ver todos".
    private static let recentCount = 6

    var body: some View {
        NavigationStack(path: $path) {
            ScrollView {
                VStack(alignment: .leading, spacing: 20) {
                    if let error = model.errorText {
                        Label(error, systemImage: "xmark.octagon.fill")
                            .font(.footnote)
                            .foregroundStyle(.red)
                    }
                    if let active = model.active {
                        activeCard(active)
                    }
                    summaryCard
                    plansSection
                    if !model.muscleLoad.isEmpty {
                        muscleCard
                    }
                    historySection
                }
                .padding(.horizontal, 16)
                .padding(.bottom, 24)
            }
            .navigationTitle("Treino")
            .navigationDestination(for: WorkoutRoute.self) { route in
                destination(route)
            }
            .toolbar {
                ToolbarItem(placement: .topBarLeading) {
                    Menu {
                        Button("Exercícios", systemImage: "list.bullet") { path.append(.library) }
                        Button("Histórico", systemImage: "clock.arrow.circlepath") { path.append(.history) }
                        Button("Nuvem", systemImage: "icloud") { showingCloud = true }
                    } label: {
                        Image(systemName: "ellipsis.circle")
                    }
                }
                ToolbarItem(placement: .topBarTrailing) {
                    Button {
                        askPlanName()
                    } label: {
                        Image(systemName: "plus.circle.fill")
                            .font(.title2)
                    }
                    .accessibilityLabel("Nova ficha")
                }
            }
            .alert("Nova ficha", isPresented: $askingPlanName) {
                TextField("Ex.: Treino A, Peito e tríceps", text: $newPlanName)
                Button("Criar") {
                    if let id = model.createPlan(name: newPlanName) {
                        path.append(.plan(id))
                    }
                }
                Button("Cancelar", role: .cancel) {}
            }
            .confirmationDialog(
                "Apagar a ficha?",
                isPresented: Binding(get: { deletingPlan != nil }, set: { if !$0 { deletingPlan = nil } }),
                titleVisibility: .visible,
                presenting: deletingPlan
            ) { plan in
                Button("Apagar \(plan.name)", role: .destructive) { model.deletePlan(plan.id) }
            } message: { _ in
                Text("Os treinos já feitos com ela continuam no histórico.")
            }
            .confirmationDialog(
                "Apagar este treino?",
                isPresented: Binding(get: { deletingWorkout != nil }, set: { if !$0 { deletingWorkout = nil } }),
                titleVisibility: .visible,
                presenting: deletingWorkout
            ) { workout in
                Button("Apagar", role: .destructive) { model.deleteWorkout(workout.id) }
            } message: { _ in
                Text("Ele sai do histórico neste aparelho e nos outros.")
            }
            .sheet(isPresented: $showingCloud) {
                CloudView()
            }
            .fullScreenCover(item: Binding(
                get: { runningWorkout.map(WorkoutID.init) },
                set: { runningWorkout = $0?.id }
            )) { item in
                ActiveWorkoutView(model: model, workoutID: item.id) { finished in
                    path = [.finished(finished)]
                }
            }
        }
        .task {
            model.reload()
            runDemo()
        }
        .onReceive(NotificationCenter.default.publisher(for: .isletoDataChanged)) { _ in
            model.reload()
        }
        .onChange(of: scenePhase) { _, phase in
            if phase == .active { model.reload() }
        }
    }

    @ViewBuilder
    private func destination(_ route: WorkoutRoute) -> some View {
        switch route {
        case .plan(let id):
            PlanEditorView(model: model, planID: id, start: { start(planID: id) }, duplicate: { duplicate(id) })
        case .finished(let id):
            FinishedWorkoutView(model: model, workoutID: id) { repeatWorkout(id) }
        case .exercise(let id):
            ExerciseDetailView(model: model, exerciseID: id)
        case .library:
            ExerciseLibraryView(model: model)
        case .history:
            WorkoutHistoryView(model: model) { id in repeatWorkout(id) }
        }
    }

    private func askPlanName() {
        newPlanName = ""
        askingPlanName = true
    }

    private func start(planID: Int64?) {
        if let id = model.start(planID: planID) {
            runningWorkout = id
        }
    }

    private func duplicate(_ planID: Int64) {
        if let copy = model.duplicatePlan(planID) {
            path = [.plan(copy)]
        }
    }

    /// Starts a workout like a finished one and opens it.
    private func repeatWorkout(_ workoutID: Int64) {
        if let id = model.repeatWorkout(workoutID) {
            path = []
            runningWorkout = id
        }
    }

    // MARK: Sections

    private func activeCard(_ workout: Workout) -> some View {
        Button {
            runningWorkout = workout.id
        } label: {
            VStack(spacing: 12) {
                HStack(spacing: 14) {
                    Image(systemName: "figure.strengthtraining.traditional")
                        .font(.title2)
                        .foregroundStyle(.white)
                        .frame(width: 48, height: 48)
                        .background(Color.isletoAccent, in: RoundedRectangle(cornerRadius: 14))
                    VStack(alignment: .leading, spacing: 3) {
                        Text("Treino em andamento")
                            .font(.caption.weight(.semibold))
                            .foregroundStyle(Color.isletoAccent)
                        Text(workout.name)
                            .font(.headline)
                            .foregroundStyle(.primary)
                        HStack(spacing: 4) {
                            Text(workout.startedAt, style: .timer)
                                .monospacedDigit()
                            Text("· \(workout.doneSets)/\(workout.totalSets) séries")
                        }
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                    }
                    Spacer()
                    Image(systemName: "chevron.right")
                        .foregroundStyle(.tertiary)
                }
                ProgressView(value: workout.progress)
                    .tint(Color.isletoAccent)
            }
            .padding(14)
            .background(Color.isletoAccent.opacity(0.12), in: RoundedRectangle(cornerRadius: 20))
        }
        .buttonStyle(.plain)
    }

    /// The current week (Monday to Sunday), the streak of weeks and the last 8 weeks.
    private var summaryCard: some View {
        let today = Day(.now)
        let monday = today.startOfWeek
        return VStack(alignment: .leading, spacing: 12) {
            HStack(alignment: .top) {
                VStack(alignment: .leading, spacing: 2) {
                    Text("Esta semana")
                        .font(.headline)
                    Text(weekText)
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                }
                Spacer()
                if model.stats.streakWeeks > 1 {
                    Label("\(model.stats.streakWeeks) semanas seguidas", systemImage: "flame.fill")
                        .font(.caption.weight(.semibold))
                        .foregroundStyle(Color.isletoFocus)
                        .padding(.horizontal, 10)
                        .padding(.vertical, 5)
                        .background(Color.isletoFocus.opacity(0.14), in: Capsule())
                }
            }
            HStack(spacing: 0) {
                ForEach(0..<7, id: \.self) { index in
                    dayDot(monday.adding(index), today: today)
                }
            }
            if model.stats.total > 0 {
                weeksChart
            }
        }
        .padding(14)
        .background(Color(uiColor: .secondarySystemBackground), in: RoundedRectangle(cornerRadius: 20))
    }

    private var weekText: String {
        let count = Format.count(model.workoutsThisWeek, "treino", "treinos")
        let volume = model.stats.thisWeek?.volume ?? 0
        return volume > 0 ? "\(count) · \(Format.volume(volume))" : count
    }

    private func dayDot(_ day: Day, today: Day) -> some View {
        let trained = model.workoutDays.contains(day.string)
        let isToday = day == today
        return VStack(spacing: 6) {
            Text(day.shortWeekdayLabel)
                .font(.caption2.weight(.semibold))
                .foregroundStyle(isToday ? Color.isletoAccent : Color.secondary)
            Circle()
                .fill(trained ? Color.isletoAccent : Color(uiColor: .tertiarySystemFill))
                .frame(width: 30, height: 30)
                .overlay {
                    if trained {
                        Image(systemName: "checkmark")
                            .font(.caption.weight(.bold))
                            .foregroundStyle(.white)
                    }
                }
                .overlay {
                    if isToday {
                        Circle().stroke(Color.isletoAccent, lineWidth: 2)
                    }
                }
                .opacity(day > today ? 0.45 : 1)
        }
        .frame(maxWidth: .infinity)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("\(Format.dayMonth(day)): \(trained ? "treino feito" : "sem treino")")
    }

    /// Finished workouts per week, the current week highlighted.
    private var weeksChart: some View {
        let current = model.stats.thisWeek?.id
        return VStack(alignment: .leading, spacing: 6) {
            Text("Treinos por semana")
                .font(.caption.weight(.semibold))
                .foregroundStyle(.secondary)
            Chart(model.stats.weeks) { week in
                BarMark(
                    x: .value("Semana", Format.dayMonth(week.start)),
                    y: .value("Treinos", week.workouts)
                )
                .foregroundStyle(week.id == current ? Color.isletoAccent : Color.isletoAccent.opacity(0.4))
                .cornerRadius(4)
            }
            .chartYAxis(.hidden)
            .frame(height: 84)
        }
    }

    private var plansSection: some View {
        let suggested = model.active == nil ? model.suggestedPlanID : nil
        return VStack(alignment: .leading, spacing: 10) {
            Text("Fichas")
                .font(.title3.weight(.bold))
            if model.plans.isEmpty {
                VStack(alignment: .leading, spacing: 6) {
                    Text("Nenhuma ficha ainda")
                        .font(.headline)
                    Text("Monte uma ficha (Treino A, B, C…) com os exercícios, as séries e o descanso, ou comece um treino livre.")
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                    Button("Criar ficha", systemImage: "plus") {
                        askPlanName()
                    }
                    .buttonStyle(.borderedProminent)
                    .tint(Color.isletoAccent)
                    .padding(.top, 4)
                }
                .padding(14)
                .frame(maxWidth: .infinity, alignment: .leading)
                .background(Color(uiColor: .secondarySystemBackground), in: RoundedRectangle(cornerRadius: 20))
            }
            ForEach(model.plans) { plan in
                PlanCard(plan: plan, suggested: plan.id == suggested, disabled: model.active != nil) {
                    start(planID: plan.id)
                }
                .contentShape(RoundedRectangle(cornerRadius: 20))
                .onTapGesture { path.append(.plan(plan.id)) }
                .contextMenu {
                    Button("Editar", systemImage: "pencil") { path.append(.plan(plan.id)) }
                    Button("Duplicar", systemImage: "plus.square.on.square") { duplicate(plan.id) }
                    Button("Apagar", systemImage: "trash", role: .destructive) { deletingPlan = plan }
                }
            }
            Button {
                start(planID: nil)
            } label: {
                Label("Treino livre", systemImage: "bolt.fill")
                    .font(.headline)
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 12)
            }
            .buttonStyle(.bordered)
            .tint(Color.isletoAccent)
            .disabled(model.active != nil)
        }
    }

    /// Done sets per muscle group in the last 7 days.
    private var muscleCard: some View {
        let top = Double(max(model.muscleLoad.first?.sets ?? 1, 1))
        return VStack(alignment: .leading, spacing: 10) {
            HStack(alignment: .firstTextBaseline) {
                Text("Séries por grupo")
                    .font(.headline)
                Spacer()
                Text("últimos 7 dias")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
            ForEach(model.muscleLoad) { item in
                HStack(spacing: 10) {
                    Text(item.muscle.label)
                        .font(.subheadline)
                        .lineLimit(1)
                        .minimumScaleFactor(0.8)
                        .frame(width: 96, alignment: .leading)
                    ProgressView(value: min(Double(item.sets), top), total: top)
                        .tint(Color.isletoAccent)
                    Text("\(item.sets)")
                        .font(.subheadline.monospacedDigit().weight(.semibold))
                        .frame(width: 30, alignment: .trailing)
                }
                .accessibilityElement(children: .ignore)
                .accessibilityLabel("\(item.muscle.label): \(item.sets) séries")
            }
        }
        .padding(14)
        .background(Color(uiColor: .secondarySystemBackground), in: RoundedRectangle(cornerRadius: 20))
    }

    private var historySection: some View {
        let recent = Array(model.history.prefix(Self.recentCount))
        return VStack(alignment: .leading, spacing: 10) {
            HStack(alignment: .firstTextBaseline) {
                Text("Histórico")
                    .font(.title3.weight(.bold))
                Spacer()
                if model.history.count > recent.count {
                    Button("Ver todos") { path.append(.history) }
                        .font(.subheadline.weight(.semibold))
                }
            }
            if model.history.isEmpty {
                Text("Os treinos finalizados aparecem aqui.")
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
            }
            ForEach(HistoryMonth.groups(recent)) { month in
                Text(month.title.uppercased())
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(.secondary)
                    .padding(.top, 2)
                ForEach(month.items) { item in
                    Button {
                        path.append(.finished(item.id))
                    } label: {
                        HistoryRow(item: item)
                    }
                    .buttonStyle(.plain)
                    .contextMenu {
                        Button("Repetir treino", systemImage: "arrow.clockwise") { repeatWorkout(item.id) }
                            .disabled(model.active != nil)
                        Button("Apagar", systemImage: "trash", role: .destructive) { deletingWorkout = item }
                    }
                }
            }
        }
    }

    // MARK: CI screenshots

    private func runDemo() {
        let arguments = ProcessInfo.processInfo.arguments
        if arguments.contains("--demo-workout") {
            // A workout in progress: two sets done, so the rest countdown shows.
            if model.active == nil, let plan = model.plans.first, let id = model.start(planID: plan.id),
               let block = model.workout(id: id)?.blocks.first {
                for set in block.sets.prefix(2) {
                    model.setDone(set, in: block, true)
                }
            }
            runningWorkout = model.active?.id
        }
        if arguments.contains("--demo-plan"), let plan = model.plans.first {
            path.append(.plan(plan.id))
        }
        if arguments.contains("--demo-exercise"), let first = model.history.first,
           let workout = model.workout(id: first.id), let block = workout.blocks.first {
            path.append(.exercise(block.exerciseID))
        }
        if arguments.contains("--demo-finished"), let first = model.history.first {
            path.append(.finished(first.id))
        }
    }
}

/// Identifiable wrapper for `fullScreenCover(item:)`.
struct WorkoutID: Identifiable {
    let id: Int64
}

private struct PlanCard: View {
    let plan: WorkoutPlan
    /// The plan to do next: marked.
    let suggested: Bool
    let disabled: Bool
    let start: () -> Void

    private var muscles: String {
        var seen: [Muscle] = []
        for item in plan.exercises where !seen.contains(item.muscle) {
            seen.append(item.muscle)
        }
        return seen.map(\.label).joined(separator: " · ")
    }

    private var summary: String {
        guard !plan.exercises.isEmpty else { return "Sem exercícios" }
        let exercises = Format.count(plan.exercises.count, "exercício", "exercícios")
        let sets = Format.count(plan.totalSets, "série", "séries")
        return "\(exercises) · \(sets) · ~\(Format.duration(TimeInterval(plan.estimatedSeconds)))"
    }

    private var lastDone: String {
        plan.lastDone.map { "Feito \(Format.daysAgo($0))" } ?? "Ainda não feito"
    }

    var body: some View {
        HStack(spacing: 14) {
            VStack(alignment: .leading, spacing: 4) {
                HStack(spacing: 8) {
                    Text(plan.name)
                        .font(.headline)
                        .lineLimit(1)
                    if suggested {
                        Text("PRÓXIMO")
                            .font(.caption2.weight(.bold))
                            .foregroundStyle(.white)
                            .padding(.horizontal, 7)
                            .padding(.vertical, 3)
                            .background(Color.isletoAccent, in: Capsule())
                    }
                }
                Text(summary)
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
                    .lineLimit(1)
                    .minimumScaleFactor(0.85)
                if !muscles.isEmpty {
                    Text(muscles)
                        .font(.caption)
                        .foregroundStyle(.secondary)
                        .lineLimit(1)
                }
                Text(lastDone)
                    .font(.caption)
                    .foregroundStyle(.tertiary)
            }
            Spacer()
            Button(action: start) {
                Image(systemName: "play.fill")
                    .font(.headline)
                    .foregroundStyle(.white)
                    .frame(width: 44, height: 44)
                    .background(disabled || plan.exercises.isEmpty ? Color.gray : Color.isletoAccent, in: Circle())
            }
            .buttonStyle(.plain)
            .disabled(disabled || plan.exercises.isEmpty)
            .accessibilityLabel("Iniciar \(plan.name)")
        }
        .padding(14)
        .background(Color(uiColor: .secondarySystemBackground), in: RoundedRectangle(cornerRadius: 20))
        .overlay {
            if suggested {
                RoundedRectangle(cornerRadius: 20)
                    .stroke(Color.isletoAccent.opacity(0.6), lineWidth: 1.5)
            }
        }
    }
}

struct HistoryRow: View {
    let item: WorkoutSummary

    var body: some View {
        HStack(spacing: 12) {
            VStack(spacing: 0) {
                Text(item.startedAt.formatted(.dateTime.day()))
                    .font(.title3.weight(.bold))
                Text(item.startedAt.formatted(.dateTime.weekday(.abbreviated)).uppercased())
                    .font(.caption2.weight(.semibold))
                    .foregroundStyle(.secondary)
            }
            .frame(width: 44)
            VStack(alignment: .leading, spacing: 3) {
                Text(item.name)
                    .font(.headline)
                    .lineLimit(1)
                Text("\(Format.duration(item.duration)) · \(Format.count(item.sets, "série", "séries")) · \(Format.volume(item.volume))")
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
                    .lineLimit(1)
                    .minimumScaleFactor(0.85)
            }
            Spacer()
            Image(systemName: "chevron.right")
                .foregroundStyle(.tertiary)
        }
        .padding(12)
        .background(Color(uiColor: .secondarySystemBackground), in: RoundedRectangle(cornerRadius: 16))
    }
}

extension Day {
    /// "S", "T", "Q"… for the week strip (Monday = 1).
    var shortWeekdayLabel: String {
        ["S", "T", "Q", "Q", "S", "S", "D"][(weekday - 1 + 7) % 7]
    }
}
