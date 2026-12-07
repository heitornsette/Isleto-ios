import Foundation
import GRDB
import XCTest
@testable import IsletoCore

final class WorkoutStoreTests: XCTestCase {
    private var database: DatabaseQueue!
    private var store: WorkoutStore!
    private let calendar = TestTime.calendar

    override func setUpWithError() throws {
        database = try IsletoDatabase.inMemory()
        store = WorkoutStore(database: database)
    }

    private func catalog(_ name: String) throws -> CatalogExercise {
        try XCTUnwrap(ExerciseCatalog.all.first { $0.name == name })
    }

    /// Runs a whole workout: every set done, then finished.
    private func doWorkout(_ id: Int64, at date: Date) throws {
        let workout = try XCTUnwrap(store.workout(id: id))
        for block in workout.blocks {
            for set in block.sets {
                try store.setDone(id: set.id, true, now: date, calendar: calendar)
            }
        }
        XCTAssertTrue(try store.finishWorkout(id: id, now: date.addingTimeInterval(3600), calendar: calendar))
    }

    func testCatalogIDsAreUniqueValidUUIDs() {
        let ids = ExerciseCatalog.all.map(\.uuid)
        XCTAssertEqual(Set(ids).count, ids.count)
        XCTAssertTrue(ids.allSatisfy { UUID(uuidString: $0) != nil })
        XCTAssertEqual(Set(ExerciseCatalog.all.map(\.name)).count, ids.count)
    }

    func testACatalogExerciseIsAddedOnceWithItsFixedUUID() throws {
        let entry = try catalog("Supino reto")
        let first = try store.exerciseID(for: entry)
        let second = try store.exerciseID(for: entry)
        XCTAssertEqual(first, second)
        XCTAssertEqual(try store.exercise(id: first)?.uuid, entry.uuid)
        XCTAssertEqual(try store.exercise(id: first)?.muscle, .chest)
        XCTAssertFalse(try store.catalogNotInLibrary().contains(entry))
    }

    func testRemovingAnExerciseWithHistoryArchivesIt() throws {
        let used = try XCTUnwrap(store.createExercise(name: "Supino", muscle: .chest))
        let unused = try XCTUnwrap(store.createExercise(name: "Remada", muscle: .back))
        let workout = try store.startWorkout(planID: nil, now: TestTime.date(2026, 11, 10, 7), calendar: calendar)
        try store.addExercise(used, toWorkout: workout)
        try doWorkout(workout, at: TestTime.date(2026, 11, 10, 7))

        XCTAssertFalse(try store.removeExercise(id: used))
        XCTAssertTrue(try store.removeExercise(id: unused))
        XCTAssertEqual(try store.exercises().map(\.name), [])
        XCTAssertEqual(try store.exercises(includeArchived: true).map(\.name), ["Supino"])
        XCTAssertEqual(try store.history(calendar: calendar).count, 1, "the history stays")
    }

    func testAPlanKeepsItsExercisesInOrder() throws {
        let plan = try XCTUnwrap(store.createPlan(name: "  Treino A  "))
        let squat = try store.exerciseID(for: catalog("Agachamento livre"))
        let press = try store.exerciseID(for: catalog("Leg press"))
        let first = try store.addExercise(squat, toPlan: plan)
        let second = try store.addExercise(press, toPlan: plan)
        try store.updatePlanExercise(id: first, sets: 4, reps: "8-12", restSeconds: 120)
        try store.reorderPlan(plan, ids: [second, first])

        let saved = try XCTUnwrap(store.plan(id: plan))
        XCTAssertEqual(saved.name, "Treino A")
        XCTAssertEqual(saved.exercises.map(\.name), ["Leg press", "Agachamento livre"])
        XCTAssertEqual(saved.exercises.last?.sets, 4)
        XCTAssertEqual(saved.exercises.last?.reps, "8-12")
        XCTAssertEqual(saved.exercises.last?.restSeconds, 120)
        XCTAssertNil(try store.createPlan(name: "   "))
    }

    func testStartingFromAPlanFillsTheSetsWithLastTime() throws {
        let plan = try XCTUnwrap(store.createPlan(name: "Treino A"))
        let bench = try store.exerciseID(for: catalog("Supino reto"))
        let item = try store.addExercise(bench, toPlan: plan)
        try store.updatePlanExercise(id: item, sets: 3, reps: "8-12", restSeconds: 75)

        // First time: the plan's reps, no weight.
        let first = try store.startWorkout(planID: plan, now: TestTime.date(2026, 11, 10, 7), calendar: calendar)
        var workout = try XCTUnwrap(store.workout(id: first))
        XCTAssertEqual(workout.name, "Treino A")
        XCTAssertEqual(workout.blocks.count, 1)
        XCTAssertEqual(workout.blocks[0].restSeconds, 75)
        XCTAssertEqual(workout.blocks[0].targetReps, "8-12")
        XCTAssertNil(workout.blocks[0].progression, "no last time yet")
        XCTAssertEqual(workout.blocks[0].sets.map(\.reps), [8, 8, 8])
        XCTAssertEqual(workout.blocks[0].sets.map(\.weight), [0, 0, 0])
        XCTAssertNil(workout.blocks[0].record)
        let sets = workout.blocks[0].sets
        try store.updateSet(id: sets[0].id, reps: 10, weight: 40)
        try store.updateSet(id: sets[1].id, reps: 9, weight: 42.5)
        try store.updateSet(id: sets[2].id, reps: 8, weight: 42.5)
        try doWorkout(first, at: TestTime.date(2026, 11, 10, 7))

        // Second time: last time's sets, and they are shown as "previous".
        let second = try store.startWorkout(planID: plan, now: TestTime.date(2026, 11, 12, 7), calendar: calendar)
        workout = try XCTUnwrap(store.workout(id: second))
        XCTAssertEqual(workout.blocks[0].sets.map(\.reps), [10, 9, 8])
        XCTAssertEqual(workout.blocks[0].sets.map(\.weight), [40, 42.5, 42.5])
        XCTAssertEqual(workout.blocks[0].previous, [
            PreviousSet(reps: 10, weight: 40), PreviousSet(reps: 9, weight: 42.5), PreviousSet(reps: 8, weight: 42.5),
        ])
        XCTAssertEqual(workout.blocks[0].record, 42.5)
        XCTAssertEqual(try XCTUnwrap(workout.blocks[0].bestEstimatedMax), 42.5 * (1 + 9.0 / 30), accuracy: 0.001)
        XCTAssertEqual(workout.blocks[0].progression, .addReps)
    }

    func testOnlyOneWorkoutRunsAtATime() throws {
        let first = try store.startWorkout(planID: nil, now: TestTime.date(2026, 11, 10, 7), calendar: calendar)
        let again = try store.startWorkout(planID: nil, now: TestTime.date(2026, 11, 10, 8), calendar: calendar)
        XCTAssertEqual(first, again)
        XCTAssertEqual(try store.activeWorkout()?.id, first)
        XCTAssertEqual(try store.activeWorkout()?.name, "Treino livre")
    }

    func testAddingSetsCopiesTheLastOne() throws {
        let bench = try XCTUnwrap(store.createExercise(name: "Supino", muscle: .chest))
        let workout = try store.startWorkout(planID: nil, now: TestTime.date(2026, 11, 10, 7), calendar: calendar)
        try store.addExercise(bench, toWorkout: workout)
        try store.addExercise(bench, toWorkout: workout) // already there: nothing changes
        var sets = try XCTUnwrap(store.workout(id: workout)?.blocks.first?.sets)
        XCTAssertEqual(sets.count, 3)
        try store.updateSet(id: sets[2].id, reps: 6, weight: 50)
        try store.addSet(workoutID: workout, exerciseID: bench)
        sets = try XCTUnwrap(store.workout(id: workout)?.blocks.first?.sets)
        XCTAssertEqual(sets.map(\.setNumber), [1, 2, 3, 4])
        XCTAssertEqual(sets.last?.reps, 6)
        XCTAssertEqual(sets.last?.weight, 50)
    }

    func testExercisesKeepTheOrderTheyWereAdded() throws {
        let workout = try store.startWorkout(planID: nil, now: TestTime.date(2026, 11, 10, 7), calendar: calendar)
        for name in ["Remada", "Supino", "Agachamento"] {
            try store.addExercise(XCTUnwrap(store.createExercise(name: name, muscle: .other)), toWorkout: workout)
        }
        XCTAssertEqual(try store.workout(id: workout)?.blocks.map(\.name), ["Remada", "Supino", "Agachamento"])
    }

    func testARecordIsAHeavierSetThanEveryOtherWorkout() throws {
        let bench = try XCTUnwrap(store.createExercise(name: "Supino", muscle: .chest))
        let first = try store.startWorkout(planID: nil, now: TestTime.date(2026, 11, 10, 7), calendar: calendar)
        try store.addExercise(bench, toWorkout: first)
        let firstSets = try XCTUnwrap(store.workout(id: first)?.blocks.first?.sets)
        for set in firstSets {
            try store.updateSet(id: set.id, reps: 10, weight: 40)
            XCTAssertNil(try store.setDone(id: set.id, true, calendar: calendar), "no record the first time")
        }
        XCTAssertTrue(try store.finishWorkout(id: first, now: TestTime.date(2026, 11, 10, 8), calendar: calendar))

        let second = try store.startWorkout(planID: nil, now: TestTime.date(2026, 11, 12, 7), calendar: calendar)
        try store.addExercise(bench, toWorkout: second)
        let sets = try XCTUnwrap(store.workout(id: second)?.blocks.first?.sets)
        XCTAssertNil(try store.setDone(id: sets[0].id, true, calendar: calendar), "same weight is not a record")
        try store.updateSet(id: sets[1].id, reps: 6, weight: 45)
        XCTAssertEqual(try store.setDone(id: sets[1].id, true, calendar: calendar), .weight)
        try store.updateSet(id: sets[2].id, reps: 6, weight: 45)
        XCTAssertNil(try store.setDone(id: sets[2].id, true, calendar: calendar), "the same record twice in a workout counts once")
    }

    /// A workout with one exercise, every set with the same reps and weight, done and finished.
    @discardableResult
    private func workout(of exercise: Int64, reps: Int, weight: Double, at date: Date) throws -> Int64 {
        let id = try store.startWorkout(planID: nil, now: date, calendar: calendar)
        try store.addExercise(exercise, toWorkout: id)
        for set in try XCTUnwrap(store.workout(id: id)?.blocks.first?.sets) {
            try store.updateSet(id: set.id, reps: reps, weight: weight)
        }
        try doWorkout(id, at: date)
        return id
    }

    func testMoreRepsAtTheSameWeightIsARecordOfEstimatedMax() throws {
        let bench = try XCTUnwrap(store.createExercise(name: "Supino", muscle: .chest))
        try workout(of: bench, reps: 10, weight: 40, at: TestTime.date(2026, 11, 10, 7))

        let second = try store.startWorkout(planID: nil, now: TestTime.date(2026, 11, 12, 7), calendar: calendar)
        try store.addExercise(bench, toWorkout: second)
        let block = try XCTUnwrap(store.workout(id: second)?.blocks.first)
        XCTAssertEqual(try XCTUnwrap(block.bestEstimatedMax), 40 * (1 + 10.0 / 30), accuracy: 0.001)
        let sets = block.sets
        try store.updateSet(id: sets[0].id, reps: 12, weight: 40)
        XCTAssertEqual(try store.setDone(id: sets[0].id, true, calendar: calendar), .estimatedMax)
        try store.updateSet(id: sets[1].id, reps: 12, weight: 40)
        XCTAssertNil(try store.setDone(id: sets[1].id, true, calendar: calendar))
        try store.updateSet(id: sets[2].id, reps: 3, weight: 42.5)
        XCTAssertEqual(try store.setDone(id: sets[2].id, true, calendar: calendar), .weight, "heavier, even with a lower estimate")
    }

    func testABodyWeightExerciseHasARecordOfReps() throws {
        let pullUp = try XCTUnwrap(store.createExercise(name: "Barra fixa", muscle: .back))
        try workout(of: pullUp, reps: 8, weight: 0, at: TestTime.date(2026, 11, 10, 7))

        let second = try store.startWorkout(planID: nil, now: TestTime.date(2026, 11, 12, 7), calendar: calendar)
        try store.addExercise(pullUp, toWorkout: second)
        let sets = try XCTUnwrap(store.workout(id: second)?.blocks.first?.sets)
        XCTAssertNil(try store.setDone(id: sets[0].id, true, calendar: calendar), "the same reps")
        try store.updateSet(id: sets[1].id, reps: 10, weight: 0)
        XCTAssertEqual(try store.setDone(id: sets[1].id, true, calendar: calendar), .reps)
        XCTAssertTrue(try store.history(exerciseID: pullUp, calendar: calendar).isBodyWeight)
    }

    func testAFinishedWorkoutListsItsRecordsAndTheWorkoutBefore() throws {
        let plan = try XCTUnwrap(store.createPlan(name: "Treino A"))
        let bench = try store.exerciseID(for: catalog("Supino reto"))
        try store.addExercise(bench, toPlan: plan)
        var ids: [Int64] = []
        for (day, weight) in [(10, 40.0), (12, 45.0), (14, 45.0)] {
            let id = try store.startWorkout(planID: plan, now: TestTime.date(2026, 11, day, 7), calendar: calendar)
            for set in try XCTUnwrap(store.workout(id: id)?.blocks.first?.sets) {
                try store.updateSet(id: set.id, reps: 8, weight: weight)
            }
            try doWorkout(id, at: TestTime.date(2026, 11, day, 7))
            ids.append(id)
        }
        XCTAssertEqual(try store.records(workoutID: ids[0]), [], "the first time is not a record")
        XCTAssertEqual(try store.records(workoutID: ids[1]), [
            WorkoutRecord(exerciseID: bench, name: "Supino reto", weight: 45, before: 40),
        ])
        XCTAssertEqual(try store.records(workoutID: ids[2]), [], "the same weight is not a record")
        XCTAssertNil(try store.previousWorkout(of: ids[0], calendar: calendar))
        XCTAssertEqual(try store.previousWorkout(of: ids[2], calendar: calendar)?.id, ids[1])
        XCTAssertEqual(try store.previousWorkout(of: ids[1], calendar: calendar)?.volume, 3 * 8 * 40)
        XCTAssertEqual(try store.history(calendar: calendar).first?.planID, plan)
    }

    func testAPlanCanBeCopiedWithItsExercisesAndNotes() throws {
        let plan = try XCTUnwrap(store.createPlan(name: "Treino A"))
        let bench = try store.exerciseID(for: catalog("Supino reto"))
        let item = try store.addExercise(bench, toPlan: plan)
        try store.updatePlanExercise(id: item, sets: 4, reps: "6-8", restSeconds: 120)
        try store.updatePlanNotes(id: plan, notes: "  Carga alta  ")

        let copy = try XCTUnwrap(store.duplicatePlan(id: plan))
        let saved = try XCTUnwrap(store.plan(id: copy, calendar: calendar))
        XCTAssertEqual(saved.name, "Treino A (cópia)")
        XCTAssertEqual(saved.notes, "Carga alta")
        XCTAssertEqual(saved.exercises.map(\.name), ["Supino reto"])
        XCTAssertEqual(saved.exercises.first?.sets, 4)
        XCTAssertEqual(saved.exercises.first?.reps, "6-8")
        XCTAssertEqual(saved.exercises.first?.restSeconds, 120)
        XCTAssertEqual(saved.totalSets, 4)
        XCTAssertEqual(saved.estimatedSeconds, 4 * (120 + WorkoutRules.secondsPerSet))
        XCTAssertEqual(try store.plans(calendar: calendar).map(\.id), [plan, copy])
        XCTAssertNil(try store.duplicatePlan(id: 999))

        let long = try XCTUnwrap(store.createPlan(name: String(repeating: "a", count: 40)))
        let longCopy = try XCTUnwrap(store.duplicatePlan(id: long))
        let longName = try XCTUnwrap(store.plan(id: longCopy, calendar: calendar)?.name)
        XCTAssertEqual(longName.count, WorkoutStore.maximumNameLength)
        XCTAssertTrue(longName.hasSuffix("(cópia)"))

        try store.reorderPlans(ids: [copy, plan])
        XCTAssertEqual(try store.plans(calendar: calendar).prefix(2).map(\.id), [copy, plan])
    }

    func testTheNextPlanIsTheOneAfterThePlanDoneLast() throws {
        let a = try XCTUnwrap(store.createPlan(name: "Treino A"))
        let b = try XCTUnwrap(store.createPlan(name: "Treino B"))
        _ = try XCTUnwrap(store.createPlan(name: "Treino C")) // no exercise: never suggested
        try store.addExercise(store.exerciseID(for: catalog("Supino reto")), toPlan: a)
        try store.addExercise(store.exerciseID(for: catalog("Agachamento livre")), toPlan: b)
        XCTAssertEqual(try WorkoutRules.nextPlan(store.plans(calendar: calendar)), a)
        XCTAssertNil(try store.plan(id: a, calendar: calendar)?.lastDone)

        let first = try store.startWorkout(planID: a, now: TestTime.date(2026, 11, 10, 7), calendar: calendar)
        try doWorkout(first, at: TestTime.date(2026, 11, 10, 7))
        XCTAssertEqual(try store.plan(id: a, calendar: calendar)?.lastDone, TestTime.date(2026, 11, 10, 7))
        XCTAssertEqual(try WorkoutRules.nextPlan(store.plans(calendar: calendar)), b)

        let second = try store.startWorkout(planID: b, now: TestTime.date(2026, 11, 12, 7), calendar: calendar)
        try doWorkout(second, at: TestTime.date(2026, 11, 12, 7))
        XCTAssertEqual(try WorkoutRules.nextPlan(store.plans(calendar: calendar)), a, "after the last one, the first again")
        XCTAssertNil(try WorkoutRules.nextPlan(store.plans(calendar: calendar).filter { $0.id == a }), "one plan: nothing to suggest")
    }

    func testAFinishedWorkoutCanBeRepeated() throws {
        XCTAssertNil(try store.startWorkout(repeating: 999, now: TestTime.date(2026, 11, 9, 7), calendar: calendar))
        let squat = try XCTUnwrap(store.createExercise(name: "Agachamento", muscle: .legs))
        let bench = try XCTUnwrap(store.createExercise(name: "Supino", muscle: .chest))
        let first = try store.startWorkout(planID: nil, now: TestTime.date(2026, 11, 10, 7), calendar: calendar)
        try store.addExercise(squat, toWorkout: first)
        try store.addExercise(bench, toWorkout: first)
        try store.addSet(workoutID: first, exerciseID: bench)
        let blocks = try XCTUnwrap(store.workout(id: first)?.blocks)
        for set in blocks[0].sets.prefix(2) {
            try store.updateSet(id: set.id, reps: 5, weight: 80)
            try store.setDone(id: set.id, true, now: TestTime.date(2026, 11, 10, 7), calendar: calendar)
        }
        for set in blocks[1].sets {
            try store.updateSet(id: set.id, reps: 8, weight: 50)
            try store.setDone(id: set.id, true, now: TestTime.date(2026, 11, 10, 7), calendar: calendar)
        }
        XCTAssertTrue(try store.finishWorkout(id: first, now: TestTime.date(2026, 11, 10, 8), calendar: calendar))

        let again = try XCTUnwrap(store.startWorkout(repeating: first, now: TestTime.date(2026, 11, 12, 7), calendar: calendar))
        XCTAssertNotEqual(again, first)
        let workout = try XCTUnwrap(store.workout(id: again))
        XCTAssertTrue(workout.isActive)
        XCTAssertEqual(workout.name, "Treino livre")
        XCTAssertEqual(workout.blocks.map(\.name), ["Agachamento", "Supino"])
        XCTAssertEqual(workout.blocks.map(\.sets.count), [2, 4], "as many sets as were done")
        XCTAssertEqual(workout.blocks[0].sets.map(\.weight), [80, 80])
        XCTAssertEqual(workout.blocks[1].sets.map(\.reps), [8, 8, 8, 8])
        XCTAssertEqual(workout.doneSets, 0)
        XCTAssertEqual(workout.progress, 0)
    }

    func testAnExerciseOfTheWorkoutCanBeMoved() throws {
        let workout = try store.startWorkout(planID: nil, now: TestTime.date(2026, 11, 10, 7), calendar: calendar)
        var ids: [Int64] = []
        for name in ["A", "B", "C"] {
            let id = try XCTUnwrap(store.createExercise(name: name, muscle: .other))
            try store.addExercise(id, toWorkout: workout)
            ids.append(id)
        }
        try store.moveExercise(ids[2], inWorkout: workout, by: -1)
        XCTAssertEqual(try store.workout(id: workout)?.blocks.map(\.name), ["A", "C", "B"])
        try store.moveExercise(ids[0], inWorkout: workout, by: -1) // already first
        XCTAssertEqual(try store.workout(id: workout)?.blocks.map(\.name), ["A", "C", "B"])
        try store.moveExercise(ids[0], inWorkout: workout, by: 1)
        XCTAssertEqual(try store.workout(id: workout)?.blocks.map(\.name), ["C", "A", "B"])
        try store.addExercise(XCTUnwrap(store.createExercise(name: "D", muscle: .other)), toWorkout: workout)
        XCTAssertEqual(try store.workout(id: workout)?.blocks.map(\.name), ["C", "A", "B", "D"])
        XCTAssertEqual(try store.workout(id: workout)?.blocks.map(\.sets.count), [3, 3, 3, 3])
    }

    func testAForgottenWorkoutEndsAtItsLastSet() throws {
        let bench = try XCTUnwrap(store.createExercise(name: "Supino", muscle: .chest))
        let workout = try store.startWorkout(planID: nil, now: TestTime.date(2026, 11, 10, 7), calendar: calendar)
        try store.addExercise(bench, toWorkout: workout)
        let sets = try XCTUnwrap(store.workout(id: workout)?.blocks.first?.sets)
        try store.setDone(id: sets[0].id, true, now: TestTime.date(2026, 11, 10, 7, 30), calendar: calendar)
        XCTAssertTrue(try store.finishWorkout(id: workout, now: TestTime.date(2026, 11, 10, 20), calendar: calendar))
        let saved = try XCTUnwrap(store.workout(id: workout, calendar: calendar))
        XCTAssertEqual(saved.startedAt, TestTime.date(2026, 11, 10, 7))
        XCTAssertEqual(saved.finishedAt, TestTime.date(2026, 11, 10, 7, 30))
        XCTAssertEqual(try store.history(calendar: calendar).first?.duration, 30 * 60)
    }

    func testAWorkoutCanBeRenamed() throws {
        let workout = try store.startWorkout(planID: nil, now: TestTime.date(2026, 11, 10, 7), calendar: calendar)
        try store.renameWorkout(id: workout, name: "  Pernas  ")
        XCTAssertEqual(try store.workout(id: workout)?.name, "Pernas")
        try store.renameWorkout(id: workout, name: "   ")
        XCTAssertEqual(try store.workout(id: workout)?.name, "Pernas")
    }

    func testStatsCountWeeksVolumeAndTheStreak() throws {
        let bench = try XCTUnwrap(store.createExercise(name: "Supino", muscle: .chest))
        let pullUp = try XCTUnwrap(store.createExercise(name: "Barra fixa", muscle: .back))
        XCTAssertEqual(try store.stats(weeks: 4, now: TestTime.date(2026, 11, 18), calendar: calendar).streakWeeks, 0)
        // November 2026: the 2nd, 9th, 16th and 23rd are Mondays.
        try workout(of: bench, reps: 10, weight: 40, at: TestTime.date(2026, 11, 3, 7))
        try workout(of: bench, reps: 10, weight: 40, at: TestTime.date(2026, 11, 10, 7))
        try workout(of: pullUp, reps: 8, weight: 0, at: TestTime.date(2026, 11, 12, 7))

        var stats = try store.stats(weeks: 4, now: TestTime.date(2026, 11, 18), calendar: calendar)
        XCTAssertEqual(stats.weeks.map(\.start.string), ["2026-10-26", "2026-11-02", "2026-11-09", "2026-11-16"])
        XCTAssertEqual(stats.weeks.map(\.workouts), [0, 1, 2, 0])
        XCTAssertEqual(stats.weeks.map(\.volume), [0, 1200, 1200, 0])
        XCTAssertEqual(stats.total, 3)
        XCTAssertEqual(stats.streakWeeks, 2, "this week has none yet: last week's streak still counts")

        try workout(of: bench, reps: 10, weight: 40, at: TestTime.date(2026, 11, 17, 7))
        stats = try store.stats(weeks: 4, now: TestTime.date(2026, 11, 18), calendar: calendar)
        XCTAssertEqual(stats.streakWeeks, 3)
        XCTAssertEqual(stats.thisWeek?.workouts, 1)
        XCTAssertEqual(try store.stats(weeks: 4, now: TestTime.date(2026, 12, 2), calendar: calendar).streakWeeks, 0, "a week was skipped")

        let load = try store.muscleLoad(since: Day(TestTime.date(2026, 11, 10), calendar: calendar))
        XCTAssertEqual(load, [MuscleLoad(muscle: .chest, sets: 6), MuscleLoad(muscle: .back, sets: 3)])
    }

    func testAnArchivedExerciseCanBeRestored() throws {
        let bench = try XCTUnwrap(store.createExercise(name: "Supino", muscle: .chest))
        try workout(of: bench, reps: 10, weight: 40, at: TestTime.date(2026, 11, 10, 7))
        XCTAssertFalse(try store.removeExercise(id: bench))
        XCTAssertEqual(try store.exercises().count, 0)
        try store.restoreExercise(id: bench)
        XCTAssertEqual(try store.exercises().map(\.name), ["Supino"])
    }

    func testRepRangeReadsTheNumbersOfTheText() {
        XCTAssertEqual(WorkoutRules.repRange("8-12"), 8...12)
        XCTAssertEqual(WorkoutRules.repRange("10"), 10...10)
        XCTAssertEqual(WorkoutRules.repRange(" 6 a 8"), 6...8)
        XCTAssertEqual(WorkoutRules.repRange("12-8"), 8...12)
        XCTAssertNil(WorkoutRules.repRange("até a falha"))
    }

    func testEstimatedMaxIsEpley() {
        XCTAssertEqual(WorkoutRules.estimatedMax(reps: 1, weight: 100), 100)
        XCTAssertEqual(WorkoutRules.estimatedMax(reps: 10, weight: 60), 80, accuracy: 0.001)
        XCTAssertEqual(WorkoutRules.estimatedMax(reps: 0, weight: 50), 0)
        XCTAssertEqual(WorkoutRules.estimatedMax(reps: 5, weight: 0), 0)
    }

    func testProgressionAddsWeightAtTheTopOfTheReps() {
        let top = [PreviousSet(reps: 12, weight: 40), PreviousSet(reps: 12, weight: 40)]
        let short = [PreviousSet(reps: 12, weight: 40), PreviousSet(reps: 10, weight: 40)]
        XCTAssertEqual(WorkoutRules.progression(previous: top, targetReps: "8-12"), .addWeight)
        XCTAssertEqual(WorkoutRules.progression(previous: short, targetReps: "8-12"), .addReps)
        XCTAssertNil(WorkoutRules.progression(previous: [], targetReps: "8-12"))
        XCTAssertNil(WorkoutRules.progression(previous: top, targetReps: ""))
        XCTAssertNil(WorkoutRules.progression(previous: [PreviousSet(reps: 12, weight: 0)], targetReps: "8-12"))
    }

    func testFinishingDropsUndoneSetsAndAnEmptyWorkoutIsDiscarded() throws {
        let bench = try XCTUnwrap(store.createExercise(name: "Supino", muscle: .chest))
        let workout = try store.startWorkout(planID: nil, now: TestTime.date(2026, 11, 10, 7), calendar: calendar)
        try store.addExercise(bench, toWorkout: workout)
        let sets = try XCTUnwrap(store.workout(id: workout)?.blocks.first?.sets)
        try store.updateSet(id: sets[0].id, reps: 10, weight: 40)
        try store.setDone(id: sets[0].id, true, calendar: calendar)
        XCTAssertTrue(try store.finishWorkout(id: workout, now: TestTime.date(2026, 11, 10, 8), calendar: calendar))

        let summary = try XCTUnwrap(store.history(calendar: calendar).first)
        XCTAssertEqual(summary.sets, 1)
        XCTAssertEqual(summary.exercises, 1)
        XCTAssertEqual(summary.volume, 400)
        XCTAssertEqual(summary.duration, 3600)
        XCTAssertNil(try store.activeWorkout())

        let empty = try store.startWorkout(planID: nil, now: TestTime.date(2026, 11, 11, 7), calendar: calendar)
        try store.addExercise(bench, toWorkout: empty)
        XCTAssertFalse(try store.finishWorkout(id: empty, calendar: calendar))
        XCTAssertNil(try store.workout(id: empty))
        XCTAssertEqual(try store.history(calendar: calendar).count, 1)
    }

    func testDeletingAPlanKeepsItsWorkouts() throws {
        let plan = try XCTUnwrap(store.createPlan(name: "Treino A"))
        let bench = try store.exerciseID(for: catalog("Supino reto"))
        try store.addExercise(bench, toPlan: plan)
        let workout = try store.startWorkout(planID: plan, now: TestTime.date(2026, 11, 10, 7), calendar: calendar)
        try doWorkout(workout, at: TestTime.date(2026, 11, 10, 7))
        try store.deletePlan(id: plan)
        XCTAssertEqual(try store.plans(), [])
        XCTAssertEqual(try store.history(calendar: calendar).map(\.name), ["Treino A"])
        XCTAssertNil(try store.workout(id: workout)?.planID)
    }

    func testExerciseHistoryIsNewestFirst() throws {
        let bench = try XCTUnwrap(store.createExercise(name: "Supino", muscle: .chest))
        for (day, weight) in [(10, 40.0), (12, 45.0)] {
            let workout = try store.startWorkout(planID: nil, now: TestTime.date(2026, 11, day, 7), calendar: calendar)
            try store.addExercise(bench, toWorkout: workout)
            for set in try XCTUnwrap(store.workout(id: workout)?.blocks.first?.sets) {
                try store.updateSet(id: set.id, reps: 8, weight: weight)
            }
            try doWorkout(workout, at: TestTime.date(2026, 11, day, 7))
        }
        let history = try store.history(exerciseID: bench, calendar: calendar)
        XCTAssertEqual(history.entries.map(\.bestWeight), [45, 40])
        XCTAssertEqual(history.entries.first?.sets.count, 3)
        XCTAssertEqual(history.record, 45)
        XCTAssertEqual(try store.workoutDays(since: Day(TestTime.date(2026, 11, 1), calendar: calendar)), ["2026-11-10", "2026-11-12"])
    }

    func testTargetRepsReadsTheFirstNumber() {
        XCTAssertEqual(WorkoutRules.targetReps("8-12"), 8)
        XCTAssertEqual(WorkoutRules.targetReps("15"), 15)
        XCTAssertEqual(WorkoutRules.targetReps("até a falha"), 10)
        XCTAssertEqual(WorkoutRules.targetReps(" 6 a 8"), 6)
    }

    func testLocalTimeReadsWhatItWrites() {
        let date = TestTime.date(2026, 11, 19, 7, 30)
        XCTAssertEqual(LocalTime.date(LocalTime.timestamp(date, calendar: calendar), calendar: calendar), date)
        XCTAssertEqual(LocalTime.date("2026-11-19", calendar: calendar), TestTime.date(2026, 11, 19, 0))
        XCTAssertNil(LocalTime.date("ontem", calendar: calendar))
    }
}
