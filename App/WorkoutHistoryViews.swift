import Charts
import IsletoCore
import SwiftUI

/// A finished workout: totals, the comparison with the one before, its records, the
/// exercises and sets, notes, repeat and delete.
struct FinishedWorkoutView: View {
    let model: WorkoutsModel
    let workoutID: Int64
    /// Starts a workout with the same exercises.
    let repeatWorkout: () -> Void

    @State private var workout: Workout?
    @State private var records: [WorkoutRecord] = []
    @State private var previous: WorkoutSummary?
    @State private var notes = ""
    @State private var loaded = false
    @State private var confirmingDelete = false
    @State private var renaming = false
    @State private var newName = ""
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        List {
            if let workout {
                Section {
                    totals(workout)
                        .listRowInsets(EdgeInsets(top: 12, leading: 0, bottom: 12, trailing: 0))
                    LabeledContent("Data", value: workout.startedAt.formatted(date: .complete, time: .shortened))
                    if let previous {
                        comparison(workout, previous)
                    }
                }
                if !records.isEmpty {
                    Section("Recordes") {
                        ForEach(records) { record in
                            HStack {
                                Label(record.name, systemImage: "trophy.fill")
                                    .foregroundStyle(.primary)
                                Spacer()
                                VStack(alignment: .trailing, spacing: 2) {
                                    Text(Format.weight(record.weight))
                                        .font(.body.monospacedDigit().weight(.semibold))
                                    Text("antes \(Format.weight(record.before))")
                                        .font(.caption)
                                        .foregroundStyle(.secondary)
                                }
                            }
                        }
                    }
                }
                ForEach(workout.blocks) { block in
                    Section {
                        ForEach(Array(block.sets.enumerated()), id: \.element.id) { index, set in
                            HStack {
                                Text("Série \(index + 1)")
                                    .foregroundStyle(.secondary)
                                Spacer()
                                Text(Format.set(reps: set.reps, weight: set.weight))
                                    .monospacedDigit()
                            }
                        }
                    } header: {
                        NavigationLink(value: WorkoutRoute.exercise(block.exerciseID)) {
                            HStack {
                                Text(block.name)
                                Image(systemName: "chevron.right")
                                    .font(.caption2)
                            }
                        }
                    } footer: {
                        Text(blockSummary(block))
                    }
                }
                Section("Anotações") {
                    TextField("Como foi o treino?", text: $notes, axis: .vertical)
                        .lineLimit(2...6)
                }
                Section {
                    Button("Repetir treino", systemImage: "arrow.clockwise", action: repeatWorkout)
                        .disabled(model.active != nil)
                    Button("Apagar treino", systemImage: "trash", role: .destructive) { confirmingDelete = true }
                } footer: {
                    if model.active != nil {
                        Text("Termine o treino em andamento para iniciar outro.")
                    }
                }
            } else if loaded {
                ContentUnavailableView("Treino não encontrado", systemImage: "questionmark.circle")
            }
        }
        .navigationTitle(workout?.name ?? "Treino")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .primaryAction) {
                Button("Renomear", systemImage: "pencil") {
                    newName = workout?.name ?? ""
                    renaming = true
                }
                .disabled(workout == nil)
            }
        }
        .onAppear { load() }
        .onDisappear {
            if let workout, workout.notes != notes {
                model.updateNotes(workoutID, notes: notes)
            }
        }
        .alert("Renomear treino", isPresented: $renaming) {
            TextField("Nome", text: $newName)
            Button("Salvar") {
                model.renameWorkout(workoutID, name: newName)
                workout = model.workout(id: workoutID)
            }
            Button("Cancelar", role: .cancel) {}
        }
        .confirmationDialog("Apagar este treino?", isPresented: $confirmingDelete, titleVisibility: .visible) {
            Button("Apagar", role: .destructive) {
                workout = nil
                model.deleteWorkout(workoutID)
                dismiss()
            }
        } message: {
            Text("Ele sai do histórico neste aparelho e nos outros.")
        }
    }

    private func load() {
        workout = model.workout(id: workoutID)
        records = model.records(workoutID: workoutID)
        previous = model.previousWorkout(of: workoutID)
        if !loaded {
            notes = workout?.notes ?? ""
            loaded = true
        }
    }

    private func totals(_ workout: Workout) -> some View {
        let duration = (workout.finishedAt ?? workout.startedAt).timeIntervalSince(workout.startedAt)
        return HStack(spacing: 0) {
            WorkoutStat(title: "Duração", value: Format.duration(max(0, duration)))
            Divider().frame(height: 32)
            WorkoutStat(title: "Exercícios", value: "\(workout.blocks.count)")
            Divider().frame(height: 32)
            WorkoutStat(title: "Séries", value: "\(workout.doneSets)")
            Divider().frame(height: 32)
            WorkoutStat(title: "Volume", value: Format.volume(workout.volume))
        }
    }

    /// The volume against the workout of the same plan before this one.
    private func comparison(_ workout: Workout, _ previous: WorkoutSummary) -> some View {
        let change = workout.volume - previous.volume
        var text = Format.volumeChange(change)
        if previous.volume > 0 {
            let percent = Int((abs(change) / previous.volume * 100).rounded())
            text += " (\(percent)%)"
        }
        return LabeledContent("Volume vs. treino anterior") {
            Text(text)
                .font(.body.monospacedDigit().weight(.semibold))
                .foregroundStyle(change >= 0 ? Color.isletoAccent : Color.secondary)
        }
    }

    private func blockSummary(_ block: WorkoutBlock) -> String {
        let volume = block.sets.reduce(0.0) { $0 + $1.volume }
        let best = block.sets.map(\.estimatedMax).max() ?? 0
        guard volume > 0 else { return Format.count(block.sets.reduce(0) { $0 + $1.reps }, "repetição", "repetições") }
        return "Volume \(Format.volume(volume)) · 1RM estimado \(Format.weight(best))"
    }
}

/// A number with its title under it, for the rows of totals.
struct WorkoutStat: View {
    let title: String
    let value: String

    var body: some View {
        VStack(spacing: 2) {
            Text(value)
                .font(.headline.monospacedDigit())
                .lineLimit(1)
                .minimumScaleFactor(0.7)
            Text(title)
                .font(.caption)
                .foregroundStyle(.secondary)
        }
        .frame(maxWidth: .infinity)
        .accessibilityElement(children: .combine)
    }
}

/// Every finished workout, by month, with search.
struct WorkoutHistoryView: View {
    let model: WorkoutsModel
    /// Starts a workout like the one with this id.
    let repeatWorkout: (Int64) -> Void

    @State private var search = ""
    @State private var deleting: WorkoutSummary?

    private var filtered: [WorkoutSummary] {
        let query = search.trimmingCharacters(in: .whitespaces)
        guard !query.isEmpty else { return model.history }
        return model.history.filter { $0.name.localizedStandardContains(query) }
    }

    var body: some View {
        List {
            ForEach(HistoryMonth.groups(filtered)) { month in
                Section {
                    ForEach(month.items) { item in
                        NavigationLink(value: WorkoutRoute.finished(item.id)) {
                            row(item)
                        }
                        .swipeActions(edge: .trailing, allowsFullSwipe: false) {
                            Button("Apagar", systemImage: "trash") { deleting = item }
                                .tint(.red)
                        }
                        .swipeActions(edge: .leading) {
                            Button("Repetir", systemImage: "arrow.clockwise") { repeatWorkout(item.id) }
                                .tint(Color.isletoAccent)
                                .disabled(model.active != nil)
                        }
                    }
                } header: {
                    HStack {
                        Text(month.title)
                        Spacer()
                        Text(Format.count(month.items.count, "treino", "treinos"))
                    }
                }
            }
        }
        .overlay {
            if model.history.isEmpty {
                ContentUnavailableView(
                    "Nenhum treino ainda", systemImage: "clock.arrow.circlepath",
                    description: Text("Os treinos finalizados aparecem aqui.")
                )
            }
        }
        .searchable(text: $search, prompt: "Buscar treino")
        .navigationTitle("Histórico")
        .navigationBarTitleDisplayMode(.inline)
        .confirmationDialog(
            "Apagar este treino?",
            isPresented: Binding(get: { deleting != nil }, set: { if !$0 { deleting = nil } }),
            titleVisibility: .visible,
            presenting: deleting
        ) { item in
            Button("Apagar", role: .destructive) { model.deleteWorkout(item.id) }
        } message: { _ in
            Text("Ele sai do histórico neste aparelho e nos outros.")
        }
    }

    private func row(_ item: WorkoutSummary) -> some View {
        VStack(alignment: .leading, spacing: 3) {
            Text(item.name)
                .font(.body.weight(.semibold))
            Text(item.startedAt.formatted(.dateTime.weekday(.abbreviated).day().month(.abbreviated)))
                .font(.subheadline)
                .foregroundStyle(.secondary)
            Text("\(Format.duration(item.duration)) · \(Format.count(item.sets, "série", "séries")) · \(Format.volume(item.volume))")
                .font(.subheadline)
                .foregroundStyle(.secondary)
        }
    }
}

/// What the chart of an exercise shows.
private enum ExerciseMetric: String, CaseIterable, Identifiable {
    case weight
    case estimatedMax
    case volume

    var id: String { rawValue }

    var label: String {
        switch self {
        case .weight: "Carga"
        case .estimatedMax: "1RM est."
        case .volume: "Volume"
        }
    }

    func value(_ entry: ExerciseHistory.Entry) -> Double {
        switch self {
        case .weight: entry.bestWeight
        case .estimatedMax: entry.bestEstimatedMax
        case .volume: entry.volume
        }
    }
}

/// One point of the exercise chart: a workout and the value of the metric in it.
private struct MetricPoint: Identifiable {
    let id: Int64
    let date: Date
    let value: Double
}

/// One exercise: its best marks, a chart of each workout, and every past workout.
struct ExerciseDetailView: View {
    let model: WorkoutsModel
    let exerciseID: Int64

    @State private var history = ExerciseHistory(entries: [])
    @State private var editing = false
    @State private var metric = ExerciseMetric.weight

    private var exercise: Exercise? { model.exercise(id: exerciseID) }

    /// Oldest first. A body weight exercise is charted by its reps.
    private var points: [MetricPoint] {
        history.entries.reversed().map { entry in
            MetricPoint(
                id: entry.workoutID, date: entry.date,
                value: history.isBodyWeight ? Double(entry.bestReps) : metric.value(entry)
            )
        }
    }

    var body: some View {
        List {
            Section {
                HStack(spacing: 0) {
                    if history.isBodyWeight {
                        WorkoutStat(title: "Recorde", value: history.bestReps.map { "\($0) reps" } ?? "—")
                    } else {
                        WorkoutStat(title: "Recorde", value: history.record.map(Format.weight) ?? "—")
                        Divider().frame(height: 32)
                        WorkoutStat(title: "1RM est.", value: bestEstimatedMaxText)
                    }
                    Divider().frame(height: 32)
                    WorkoutStat(title: "Treinos", value: "\(history.entries.count)")
                    Divider().frame(height: 32)
                    WorkoutStat(title: "Última", value: history.entries.first.map { Format.daysAgo($0.date) } ?? "—")
                }
                .listRowInsets(EdgeInsets(top: 12, leading: 0, bottom: 12, trailing: 0))
            }
            if let exercise, exercise.archived {
                Section {
                    Button("Restaurar exercício", systemImage: "arrow.uturn.backward") {
                        model.restoreExercise(exerciseID)
                    }
                } footer: {
                    Text("Este exercício foi removido da lista. O histórico continua aqui.")
                }
            }
            if history.entries.count >= 2 {
                Section {
                    if !history.isBodyWeight {
                        Picker("Métrica", selection: $metric) {
                            ForEach(ExerciseMetric.allCases) { metric in
                                Text(metric.label).tag(metric)
                            }
                        }
                        .pickerStyle(.segmented)
                    }
                    Chart(points) { point in
                        LineMark(x: .value("Data", point.date), y: .value("Valor", point.value))
                            .foregroundStyle(Color.isletoAccent)
                            .interpolationMethod(.monotone)
                        PointMark(x: .value("Data", point.date), y: .value("Valor", point.value))
                            .foregroundStyle(Color.isletoAccent)
                    }
                    .chartYScale(domain: .automatic(includesZero: false))
                    .frame(height: 180)
                    .padding(.vertical, 8)
                } header: {
                    Text(history.isBodyWeight ? "Repetições por treino" : "Evolução")
                } footer: {
                    Text(trendText)
                }
            }
            if !history.entries.isEmpty, !history.isBodyWeight {
                Section("Melhores marcas") {
                    LabeledContent("Maior carga", value: history.record.map(Format.weight) ?? "—")
                    LabeledContent("1RM estimado", value: bestEstimatedMaxText)
                    LabeledContent("Maior volume num treino", value: history.bestVolume.map(Format.volume) ?? "—")
                    LabeledContent("Mais repetições numa série", value: history.bestReps.map { "\($0)" } ?? "—")
                }
            }
            Section("Histórico") {
                if history.entries.isEmpty {
                    Text("Ainda sem treinos com este exercício.")
                        .foregroundStyle(.secondary)
                }
                ForEach(history.entries) { entry in
                    VStack(alignment: .leading, spacing: 4) {
                        HStack {
                            Text(entry.date.formatted(date: .abbreviated, time: .omitted))
                                .font(.subheadline.weight(.semibold))
                            Spacer()
                            if entry.volume > 0 {
                                Text(Format.volume(entry.volume))
                                    .font(.caption.monospacedDigit())
                                    .foregroundStyle(.secondary)
                            }
                        }
                        Text(entry.sets.map { Format.set(reps: $0.reps, weight: $0.weight) }.joined(separator: "  ·  "))
                            .font(.subheadline)
                            .foregroundStyle(.secondary)
                    }
                }
            }
            if let notes = exercise?.notes, !notes.isEmpty {
                Section("Anotações") {
                    Text(notes)
                }
            }
        }
        .navigationTitle(exercise?.name ?? "Exercício")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .primaryAction) {
                Button("Editar") { editing = true }
                    .disabled(exercise == nil)
            }
        }
        .task { history = model.exerciseHistory(exerciseID) }
        .sheet(isPresented: $editing) {
            if let exercise {
                ExerciseFormView(model: model, exercise: exercise)
            }
        }
    }

    private var bestEstimatedMaxText: String {
        guard let best = history.bestEstimatedMax, best > 0 else { return "—" }
        return Format.weight(best)
    }

    /// The change of the charted value from the first workout to the last.
    private var trendText: String {
        guard let first = points.first, let last = points.last, points.count >= 2 else { return "" }
        let change = last.value - first.value
        let since = first.date.formatted(date: .abbreviated, time: .omitted)
        if change == 0 { return "Igual a \(since)." }
        let sign = change > 0 ? "+" : "−"
        let amount = history.isBodyWeight
            ? Format.count(Int(abs(change)), "repetição", "repetições")
            : (metric == .volume ? Format.volume(abs(change)) : Format.weight(abs(change)))
        return "\(sign)\(amount) desde \(since)."
    }
}

/// Name, muscle group and notes of an exercise; remove (archive if it has history).
private struct ExerciseFormView: View {
    let model: WorkoutsModel
    let exercise: Exercise

    @State private var name = ""
    @State private var muscle: Muscle = .other
    @State private var notes = ""
    @State private var confirmingRemove = false
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            Form {
                TextField("Nome", text: $name)
                Picker("Grupo muscular", selection: $muscle) {
                    ForEach(Muscle.allCases, id: \.self) { muscle in
                        Text(muscle.label).tag(muscle)
                    }
                }
                Section {
                    TextField("Ajuste do aparelho, pegada…", text: $notes, axis: .vertical)
                        .lineLimit(2...6)
                } header: {
                    Text("Anotações")
                } footer: {
                    Text("Aparecem no exercício durante o treino.")
                }
                Section {
                    Button("Remover exercício", systemImage: "trash", role: .destructive) { confirmingRemove = true }
                } footer: {
                    Text("Um exercício com treinos no histórico é só escondido da lista, e o histórico fica.")
                }
            }
            .navigationTitle("Exercício")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancelar") { dismiss() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Salvar") {
                        model.updateExercise(exercise.id, name: name, muscle: muscle, notes: notes)
                        dismiss()
                    }
                    .disabled(name.trimmingCharacters(in: .whitespaces).isEmpty)
                }
            }
            .confirmationDialog("Remover \(exercise.name)?", isPresented: $confirmingRemove, titleVisibility: .visible) {
                Button("Remover", role: .destructive) {
                    _ = model.removeExercise(exercise.id)
                    dismiss()
                }
            }
        }
        .onAppear {
            name = exercise.name
            muscle = exercise.muscle
            notes = exercise.notes
        }
    }
}

/// Name and muscle group of a new exercise.
struct NewExerciseForm: View {
    /// What was typed in the search, as a start.
    let initialName: String
    let create: (String, Muscle) -> Void

    @State private var name = ""
    @State private var muscle: Muscle = .chest
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            Form {
                TextField("Nome", text: $name)
                Picker("Grupo muscular", selection: $muscle) {
                    ForEach(Muscle.allCases, id: \.self) { muscle in
                        Text(muscle.label).tag(muscle)
                    }
                }
            }
            .navigationTitle("Novo exercício")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancelar") { dismiss() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Criar") {
                        create(name, muscle)
                        dismiss()
                    }
                    .disabled(name.trimmingCharacters(in: .whitespaces).isEmpty)
                }
            }
        }
        .presentationDetents([.medium])
        .onAppear { name = initialName }
    }
}

/// The exercise library, by muscle group, and the exercises removed from it.
struct ExerciseLibraryView: View {
    let model: WorkoutsModel

    @State private var search = ""
    @State private var creating = false

    private var query: String { search.trimmingCharacters(in: .whitespaces) }

    private func matches(_ exercise: Exercise) -> Bool {
        query.isEmpty || exercise.name.localizedStandardContains(query) || exercise.muscle.label.localizedStandardContains(query)
    }

    var body: some View {
        let filtered = model.exercises.filter { matches($0) }
        let archived = model.archived.filter { matches($0) }
        return List {
            if model.exercises.isEmpty {
                Text("Os exercícios que você usa nas fichas e nos treinos aparecem aqui. O catálogo tem \(ExerciseCatalog.all.count) para escolher.")
                    .foregroundStyle(.secondary)
            }
            ForEach(Muscle.allCases, id: \.self) { muscle in
                let group = filtered.filter { $0.muscle == muscle }
                if !group.isEmpty {
                    Section(muscle.label) {
                        ForEach(group) { exercise in
                            NavigationLink(exercise.name, value: WorkoutRoute.exercise(exercise.id))
                        }
                    }
                }
            }
            if !archived.isEmpty {
                Section {
                    ForEach(archived) { exercise in
                        NavigationLink(exercise.name, value: WorkoutRoute.exercise(exercise.id))
                            .foregroundStyle(.secondary)
                                .swipeActions(edge: .trailing) {
                                Button("Restaurar", systemImage: "arrow.uturn.backward") { model.restoreExercise(exercise.id) }
                                    .tint(Color.isletoAccent)
                            }
                    }
                } header: {
                    Text("Removidos")
                } footer: {
                    Text("Deslize para restaurar. O histórico destes exercícios continua guardado.")
                }
            }
        }
        .searchable(text: $search, prompt: "Buscar")
        .navigationTitle("Exercícios")
        .toolbar {
            ToolbarItem(placement: .primaryAction) {
                Button("Novo", systemImage: "plus") { creating = true }
            }
        }
        .sheet(isPresented: $creating) {
            NewExerciseForm(initialName: query) { name, muscle in
                _ = model.createExercise(name: name, muscle: muscle)
            }
        }
    }
}
