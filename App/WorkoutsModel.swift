import Foundation
import IsletoCore
import Observation
import UIKit

/// State of the "Treino" tab. Rules live in IsletoCore (WorkoutStore); this keeps what
/// the screens show, and after each change reloads and schedules a cloud sync.
@MainActor
@Observable
final class WorkoutsModel {
    private(set) var plans: [WorkoutPlan] = []
    private(set) var history: [WorkoutSummary] = []
    private(set) var active: Workout?
    private(set) var exercises: [Exercise] = []
    /// Exercises removed from the library that still have history.
    private(set) var archived: [Exercise] = []
    private(set) var catalog: [CatalogExercise] = []
    /// Days ("YYYY-MM-DD") with a finished workout in the last weeks.
    private(set) var workoutDays: Set<String> = []
    /// The last 8 weeks, the streak of weeks and the total.
    private(set) var stats = WorkoutStats.empty
    /// Done sets per muscle group in the last 7 days.
    private(set) var muscleLoad: [MuscleLoad] = []
    private(set) var errorText: String?
    /// A done set beat the exercise's record: shown for a moment.
    var recordMessage: String?

    /// How many finished workouts the tab keeps in memory.
    private static let historyLimit = 300

    func reload() {
        do {
            let store = try SharedData.store().workouts
            let today = Day(.now)
            plans = try store.plans()
            history = try store.history(limit: Self.historyLimit)
            active = try store.activeWorkout()
            let all = try store.exercises(includeArchived: true)
            exercises = all.filter { !$0.archived }
            archived = all.filter(\.archived)
            catalog = try store.catalogNotInLibrary()
            workoutDays = try store.workoutDays(since: today.adding(-27))
            stats = try store.stats(weeks: 8)
            muscleLoad = try store.muscleLoad(since: today.adding(-6))
            errorText = nil
        } catch {
            errorText = error.localizedDescription
        }
    }

    /// Runs a change, then reloads the screens and schedules a sync.
    @discardableResult
    private func change<T>(_ work: (WorkoutStore) throws -> T) -> T? {
        var result: T?
        do {
            result = try work(SharedData.store().workouts)
        } catch {
            errorText = error.localizedDescription
        }
        reload()
        CloudSync.shared.scheduleSync()
        return result
    }

    func plan(id: Int64) -> WorkoutPlan? { plans.first { $0.id == id } }

    func workout(id: Int64) -> Workout? {
        if active?.id == id { return active }
        return try? SharedData.store().workouts.workout(id: id)
    }

    func exerciseHistory(_ exerciseID: Int64) -> ExerciseHistory {
        (try? SharedData.store().workouts.history(exerciseID: exerciseID, limit: 60)) ?? ExerciseHistory(entries: [])
    }

    /// Exercises of a finished workout that beat their record in it.
    func records(workoutID: Int64) -> [WorkoutRecord] {
        (try? SharedData.store().workouts.records(workoutID: workoutID)) ?? []
    }

    /// The finished workout of the same plan before this one.
    func previousWorkout(of workoutID: Int64) -> WorkoutSummary? {
        try? SharedData.store().workouts.previousWorkout(of: workoutID)
    }

    /// Finished workouts in the current week (Monday to Sunday).
    var workoutsThisWeek: Int { stats.thisWeek?.workouts ?? 0 }

    /// The plan to do next, when there are two or more to rotate.
    var suggestedPlanID: Int64? { WorkoutRules.nextPlan(plans) }

    // MARK: Exercises

    func exerciseID(for entry: CatalogExercise) -> Int64? {
        change { try $0.exerciseID(for: entry) }
    }

    func createExercise(name: String, muscle: Muscle) -> Int64? {
        change { try $0.createExercise(name: name, muscle: muscle) } ?? nil
    }

    func updateExercise(_ id: Int64, name: String, muscle: Muscle, notes: String) {
        change { try $0.updateExercise(id: id, name: name, muscle: muscle, notes: notes) }
    }

    /// True if it was deleted, false if archived (it has history).
    func removeExercise(_ id: Int64) -> Bool {
        change { try $0.removeExercise(id: id) } ?? false
    }

    func restoreExercise(_ id: Int64) { change { try $0.restoreExercise(id: id) } }

    func exercise(id: Int64) -> Exercise? {
        if let found = exercises.first(where: { $0.id == id }) { return found }
        return try? SharedData.store().workouts.exercise(id: id)
    }

    // MARK: Plans

    func createPlan(name: String) -> Int64? {
        change { try $0.createPlan(name: name) } ?? nil
    }

    func duplicatePlan(_ id: Int64) -> Int64? {
        change { try $0.duplicatePlan(id: id) } ?? nil
    }

    func renamePlan(_ id: Int64, name: String) { change { try $0.renamePlan(id: id, name: name) } }
    func updatePlanNotes(_ id: Int64, notes: String) { change { try $0.updatePlanNotes(id: id, notes: notes) } }
    func deletePlan(_ id: Int64) { change { try $0.deletePlan(id: id) } }
    func reorderPlans(ids: [Int64]) { change { try $0.reorderPlans(ids: ids) } }
    func addExercise(_ exerciseID: Int64, toPlan planID: Int64) { change { try $0.addExercise(exerciseID, toPlan: planID) } }
    func removePlanExercise(_ id: Int64) { change { try $0.removePlanExercise(id: id) } }
    func reorderPlan(_ planID: Int64, ids: [Int64]) { change { try $0.reorderPlan(planID, ids: ids) } }

    func updatePlanExercise(_ id: Int64, sets: Int, reps: String, restSeconds: Int) {
        change { try $0.updatePlanExercise(id: id, sets: sets, reps: reps, restSeconds: restSeconds) }
    }

    // MARK: Workout in progress

    func start(planID: Int64?) -> Int64? {
        change { try $0.startWorkout(planID: planID) }
    }

    /// Starts a workout with the exercises of a finished one.
    func repeatWorkout(_ workoutID: Int64) -> Int64? {
        change { try $0.startWorkout(repeating: workoutID) } ?? nil
    }

    func addExercise(_ exerciseID: Int64, toWorkout workoutID: Int64) {
        change { try $0.addExercise(exerciseID, toWorkout: workoutID) }
    }

    func addSet(workoutID: Int64, exerciseID: Int64) { change { try $0.addSet(workoutID: workoutID, exerciseID: exerciseID) } }
    func deleteSet(_ id: Int64) { change { try $0.deleteSet(id: id) } }
    func updateSet(_ id: Int64, reps: Int, weight: Double) { change { try $0.updateSet(id: id, reps: reps, weight: weight) } }

    func removeExercise(_ exerciseID: Int64, fromWorkout workoutID: Int64) {
        change { try $0.removeExercise(exerciseID, fromWorkout: workoutID) }
    }

    /// Moves an exercise of the workout up (-1) or down (+1).
    func moveExercise(_ exerciseID: Int64, inWorkout workoutID: Int64, by offset: Int) {
        change { try $0.moveExercise(exerciseID, inWorkout: workoutID, by: offset) }
    }

    /// Marks a set; a done set starts the rest and may be a new record.
    func setDone(_ set: WorkoutSet, in block: WorkoutBlock, _ done: Bool) {
        let record = change { try $0.setDone(id: set.id, done) } ?? nil
        guard done else {
            if RestTimer.shared.isRunning {
                RestTimer.shared.stop()
            }
            return
        }
        UIImpactFeedbackGenerator(style: .medium).impactOccurred()
        // After the last set of the workout there is nothing to rest for.
        if let active, active.totalSets > 0, active.doneSets == active.totalSets {
            RestTimer.shared.stop()
        } else {
            RestTimer.shared.begin(seconds: block.restSeconds, exercise: block.name)
        }
        guard let record else { return }
        // The set as saved: `set` may be older than what was typed.
        let savedBlock = active?.blocks.first(where: { $0.exerciseID == block.exerciseID })
        let saved = savedBlock?.sets.first(where: { $0.id == set.id }) ?? set
        switch record {
        case .weight:
            recordMessage = "Novo recorde em \(block.name): \(Format.weight(saved.weight))"
        case .estimatedMax:
            recordMessage = "Melhor marca em \(block.name): \(Format.set(reps: saved.reps, weight: saved.weight))"
        case .reps:
            recordMessage = "Novo recorde em \(block.name): \(saved.reps) reps"
        }
    }

    /// False if no set was done: the workout was discarded.
    func finish(_ workoutID: Int64) -> Bool {
        RestTimer.shared.stop()
        return change { try $0.finishWorkout(id: workoutID) } ?? false
    }

    func deleteWorkout(_ workoutID: Int64) {
        if active?.id == workoutID {
            RestTimer.shared.stop()
        }
        change { try $0.deleteWorkout(id: workoutID) }
    }

    func renameWorkout(_ workoutID: Int64, name: String) { change { try $0.renameWorkout(id: workoutID, name: name) } }
    func updateNotes(_ workoutID: Int64, notes: String) { change { try $0.updateNotes(workoutID: workoutID, notes: notes) } }
}

/// The finished workouts of one month, for the history lists.
struct HistoryMonth: Identifiable {
    let id: String
    let title: String
    let items: [WorkoutSummary]

    /// Groups workouts (newest first) by the month they started in.
    static func groups(_ items: [WorkoutSummary], calendar: Calendar = .current) -> [HistoryMonth] {
        var result: [HistoryMonth] = []
        var key = ""
        var title = ""
        var current: [WorkoutSummary] = []
        for item in items {
            let parts = calendar.dateComponents([.year, .month], from: item.startedAt)
            let itemKey = "\(parts.year ?? 0)-\(parts.month ?? 0)"
            if itemKey != key {
                if !current.isEmpty {
                    result.append(HistoryMonth(id: key, title: title, items: current))
                }
                key = itemKey
                title = item.startedAt.formatted(.dateTime.month(.wide).year())
                current = []
            }
            current.append(item)
        }
        if !current.isEmpty {
            result.append(HistoryMonth(id: key, title: title, items: current))
        }
        return result
    }
}

/// Numbers as the workout screens show them (Brazilian format: "42,5 kg").
enum Format {
    private static let locale = Locale(identifier: "pt_BR")

    static func weight(_ kg: Double) -> String {
        "\(number(kg)) kg"
    }

    static func number(_ value: Double) -> String {
        value.formatted(.number.precision(.fractionLength(0...1)).locale(locale))
    }

    /// "1.250 kg" or "12,4 t".
    static func volume(_ kg: Double) -> String {
        kg >= 10_000 ? "\(number(kg / 1000)) t" : "\(kg.formatted(.number.precision(.fractionLength(0)).locale(locale))) kg"
    }

    /// A difference of volume with its sign: "+120 kg", "−80 kg".
    static func volumeChange(_ kg: Double) -> String {
        let sign = kg < 0 ? "−" : "+"
        return sign + volume(abs(kg))
    }

    /// "1 h 05 min" or "42 min".
    static func duration(_ seconds: TimeInterval) -> String {
        let minutes = Int(seconds / 60)
        return minutes >= 60 ? String(format: "%ld h %02ld min", minutes / 60, minutes % 60) : "\(minutes) min"
    }

    /// "10 × 40 kg" (or "10 reps" with no weight).
    static func set(reps: Int, weight: Double) -> String {
        weight > 0 ? "\(reps) × \(Format.weight(weight))" : "\(reps) reps"
    }

    static func rest(_ seconds: Int) -> String {
        seconds >= 60 ? (seconds % 60 == 0 ? "\(seconds / 60) min" : "\(seconds / 60) min \(seconds % 60) s") : "\(seconds) s"
    }

    /// "02/11".
    static func dayMonth(_ day: Day) -> String {
        let parts = day.components
        return String(format: "%02ld/%02ld", parts.day, parts.month)
    }

    /// How long ago a day was: "hoje", "ontem", "há 3 dias", "há 2 semanas".
    static func daysAgo(_ date: Date, now: Date = .now) -> String {
        let days = Day(now).number - Day(date).number
        switch days {
        case ...0: return "hoje"
        case 1: return "ontem"
        case 2...13: return "há \(days) dias"
        case 14...59: return "há \(days / 7) semanas"
        default: return "há \(days / 30) meses"
        }
    }

    /// "1 treino", "3 treinos".
    static func count(_ value: Int, _ one: String, _ many: String) -> String {
        value == 1 ? "1 \(one)" : "\(value) \(many)"
    }

    /// Reads "42,5" or "42.5". Nil if it is not a number.
    static func parseWeight(_ text: String) -> Double? {
        let cleaned = text.trimmingCharacters(in: .whitespaces).replacingOccurrences(of: ",", with: ".")
        if cleaned.isEmpty { return 0 }
        return Double(cleaned).map { max(0, $0) }
    }
}
