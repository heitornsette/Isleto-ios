import IsletoCore
import SwiftUI

/// A plan ("ficha"): its name, notes and exercises, with sets, reps and rest of each.
struct PlanEditorView: View {
    let model: WorkoutsModel
    let planID: Int64
    let start: () -> Void
    /// Makes a copy of the plan and opens it.
    let duplicate: () -> Void

    @State private var name = ""
    @State private var notes = ""
    @State private var picking = false
    @State private var editing: PlanExercise?
    @State private var confirmingDelete = false
    @Environment(\.dismiss) private var dismiss

    private var plan: WorkoutPlan? { model.plan(id: planID) }

    /// "4 exercícios · 12 séries · cerca de 35 min".
    private var summary: String {
        guard let plan, !plan.exercises.isEmpty else { return "" }
        let exercises = Format.count(plan.exercises.count, "exercício", "exercícios")
        let sets = Format.count(plan.totalSets, "série", "séries")
        return "\(exercises) · \(sets) · cerca de \(Format.duration(TimeInterval(plan.estimatedSeconds)))"
    }

    private static let help = "Toque num exercício para mudar séries, repetições e descanso. Arraste para reordenar."

    private func save() {
        guard let plan else { return }
        if plan.name != name {
            model.renamePlan(planID, name: name)
        }
        if plan.notes != notes.trimmingCharacters(in: .whitespacesAndNewlines) {
            model.updatePlanNotes(planID, notes: notes)
        }
    }

    var body: some View {
        List {
            Section {
                TextField("Nome da ficha", text: $name)
                    .font(.headline)
                    .submitLabel(.done)
                    .onSubmit { save() }
                TextField("Anotações (opcional)", text: $notes, axis: .vertical)
                    .lineLimit(1...4)
            } footer: {
                if let last = plan?.lastDone {
                    Text("Feito pela última vez \(Format.daysAgo(last)).")
                }
            }
            Section {
                ForEach(plan?.exercises ?? []) { item in
                    Button {
                        editing = item
                    } label: {
                        HStack {
                            VStack(alignment: .leading, spacing: 3) {
                                Text(item.name)
                                    .font(.body.weight(.semibold))
                                    .foregroundStyle(.primary)
                                Text("\(item.sets) × \(item.reps) · descanso \(Format.rest(item.restSeconds))")
                                    .font(.subheadline)
                                    .foregroundStyle(.secondary)
                            }
                            Spacer()
                            Text(item.muscle.label)
                                .font(.caption)
                                .foregroundStyle(.secondary)
                        }
                    }
                }
                .onDelete { offsets in
                    for index in offsets {
                        if let item = plan?.exercises[index] {
                            model.removePlanExercise(item.id)
                        }
                    }
                }
                .onMove { from, to in
                    guard var ids = plan?.exercises.map(\.id) else { return }
                    ids.move(fromOffsets: from, toOffset: to)
                    model.reorderPlan(planID, ids: ids)
                }
                Button("Adicionar exercício", systemImage: "plus.circle.fill") { picking = true }
            } header: {
                Text("Exercícios")
            } footer: {
                Text(summary.isEmpty ? Self.help : summary + ". " + Self.help)
            }
            Section {
                Button {
                    save()
                    start()
                } label: {
                    Label("Iniciar treino", systemImage: "play.fill")
                        .font(.headline)
                }
                .disabled((plan?.exercises.isEmpty ?? true) || model.active != nil)
                Button("Apagar ficha", systemImage: "trash", role: .destructive) { confirmingDelete = true }
            } footer: {
                if model.active != nil {
                    Text("Termine o treino em andamento para iniciar outro.")
                }
            }
        }
        .navigationTitle(plan?.name ?? "Ficha")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItemGroup(placement: .primaryAction) {
                EditButton()
                Menu {
                    Button("Duplicar ficha", systemImage: "plus.square.on.square") {
                        save()
                        duplicate()
                    }
                    Button("Apagar ficha", systemImage: "trash", role: .destructive) { confirmingDelete = true }
                } label: {
                    Image(systemName: "ellipsis.circle")
                }
                .accessibilityLabel("Mais opções")
            }
        }
        .onAppear {
            name = plan?.name ?? ""
            notes = plan?.notes ?? ""
        }
        .onDisappear { save() }
        .sheet(isPresented: $picking) {
            ExercisePickerView(model: model, excluded: Set(plan?.exercises.map(\.exerciseID) ?? [])) { exerciseID in
                model.addExercise(exerciseID, toPlan: planID)
            }
        }
        .sheet(item: $editing) { item in
            PlanExerciseEditor(item: item) { sets, reps, rest in
                model.updatePlanExercise(item.id, sets: sets, reps: reps, restSeconds: rest)
            }
            .presentationDetents([.medium])
        }
        .confirmationDialog("Apagar a ficha?", isPresented: $confirmingDelete, titleVisibility: .visible) {
            Button("Apagar", role: .destructive) {
                model.deletePlan(planID)
                dismiss()
            }
        } message: {
            Text("Os treinos já feitos com ela continuam no histórico.")
        }
    }
}

/// Sets, reps and rest of one exercise of a plan.
private struct PlanExerciseEditor: View {
    let item: PlanExercise
    let save: (Int, String, Int) -> Void

    @State private var sets = 3
    @State private var reps = "10"
    @State private var rest = WorkoutStore.defaultRestSeconds
    @Environment(\.dismiss) private var dismiss

    /// The usual rests, plus the current one when it is not one of them.
    private static func restChoices(including current: Int) -> [Int] {
        let usual = [45, 60, 90, 120, 180]
        return usual.contains(current) ? usual : (usual + [current]).sorted()
    }

    var body: some View {
        NavigationStack {
            Form {
                Stepper("Séries: \(sets)", value: $sets, in: 1...20)
                HStack {
                    Text("Repetições")
                    Spacer()
                    TextField("10", text: $reps)
                        .multilineTextAlignment(.trailing)
                        .frame(width: 100)
                }
                Stepper("Descanso: \(Format.rest(rest))", value: $rest, in: 0...600, step: 15)
                Picker("Descanso", selection: $rest) {
                    ForEach(Self.restChoices(including: rest), id: \.self) { seconds in
                        Text(Format.rest(seconds)).tag(seconds)
                    }
                }
                .pickerStyle(.segmented)
                .accessibilityLabel("Descansos comuns")
            }
            .navigationTitle(item.name)
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancelar") { dismiss() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Salvar") {
                        save(sets, reps, rest)
                        dismiss()
                    }
                }
            }
        }
        .onAppear {
            sets = item.sets
            reps = item.reps
            rest = item.restSeconds
        }
    }
}

/// Picks an exercise from the library or the catalog, or creates one.
struct ExercisePickerView: View {
    let model: WorkoutsModel
    /// Already in the plan or workout: not offered.
    let excluded: Set<Int64>
    let pick: (Int64) -> Void

    @State private var search = ""
    @State private var creating = false
    @Environment(\.dismiss) private var dismiss

    private enum Choice: Identifiable {
        case library(Exercise)
        case catalog(CatalogExercise)

        var id: String {
            switch self {
            case .library(let exercise): "l\(exercise.id)"
            case .catalog(let entry): "c\(entry.uuid)"
            }
        }

        var name: String {
            switch self {
            case .library(let exercise): exercise.name
            case .catalog(let entry): entry.name
            }
        }

        var muscle: Muscle {
            switch self {
            case .library(let exercise): exercise.muscle
            case .catalog(let entry): entry.muscle
            }
        }
    }

    private var choices: [Choice] {
        let library = model.exercises.filter { !excluded.contains($0.id) }.map(Choice.library)
        let catalog = model.catalog.map(Choice.catalog)
        let all = (library + catalog).sorted { $0.name.localizedCaseInsensitiveCompare($1.name) == .orderedAscending }
        let query = search.trimmingCharacters(in: .whitespaces)
        guard !query.isEmpty else { return all }
        return all.filter { $0.name.localizedStandardContains(query) || $0.muscle.label.localizedStandardContains(query) }
    }

    var body: some View {
        NavigationStack {
            List {
                Section {
                    Button("Criar exercício", systemImage: "plus") { creating = true }
                }
                ForEach(Muscle.allCases, id: \.self) { muscle in
                    let group = choices.filter { $0.muscle == muscle }
                    if !group.isEmpty {
                        Section(muscle.label) {
                            ForEach(group) { choice in
                                Button {
                                    choose(choice)
                                } label: {
                                    Text(choice.name)
                                        .foregroundStyle(.primary)
                                }
                            }
                        }
                    }
                }
            }
            .searchable(text: $search, prompt: "Buscar exercício")
            .navigationTitle("Exercício")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Fechar") { dismiss() }
                }
            }
            .sheet(isPresented: $creating) {
                NewExerciseForm(initialName: search.trimmingCharacters(in: .whitespaces)) { name, muscle in
                    if let id = model.createExercise(name: name, muscle: muscle) {
                        pick(id)
                        dismiss()
                    }
                }
            }
        }
    }

    private func choose(_ choice: Choice) {
        switch choice {
        case .library(let exercise):
            pick(exercise.id)
        case .catalog(let entry):
            guard let id = model.exerciseID(for: entry) else { return }
            pick(id)
        }
        dismiss()
    }
}
