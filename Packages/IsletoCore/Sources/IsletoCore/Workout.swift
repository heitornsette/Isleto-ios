import Foundation

/// Muscle group of an exercise. Stored as the raw value (`exercises.muscle`).
public enum Muscle: String, CaseIterable, Codable, Sendable {
    case chest, back, legs, glutes, calves, shoulders, biceps, triceps, abs, other

    public init(storage: String) {
        self = Muscle(rawValue: storage) ?? .other
    }

    public var label: String {
        switch self {
        case .chest: "Peito"
        case .back: "Costas"
        case .legs: "Pernas"
        case .glutes: "Glúteos"
        case .calves: "Panturrilha"
        case .shoulders: "Ombros"
        case .biceps: "Bíceps"
        case .triceps: "Tríceps"
        case .abs: "Abdômen"
        case .other: "Outros"
        }
    }
}

/// An exercise of the library (`exercises`).
public struct Exercise: Identifiable, Equatable, Sendable {
    public let id: Int64
    public let uuid: String
    public var name: String
    public var muscle: Muscle
    public var notes: String
    public var archived: Bool

    public init(id: Int64, uuid: String, name: String, muscle: Muscle, notes: String = "", archived: Bool = false) {
        self.id = id
        self.uuid = uuid
        self.name = name
        self.muscle = muscle
        self.notes = notes
        self.archived = archived
    }
}

/// An exercise the app offers before it is in the library. Its uuid is fixed, so two
/// devices that add the same one write the same row and the sync joins them.
public struct CatalogExercise: Identifiable, Equatable, Sendable {
    public let uuid: String
    public let name: String
    public let muscle: Muscle

    public var id: String { uuid }

    init(_ uuid: String, _ name: String, _ muscle: Muscle) {
        self.uuid = uuid
        self.name = name
        self.muscle = muscle
    }
}

public enum ExerciseCatalog {
    /// UUIDs are version 5 of the name (generated once; never change one that shipped).
    public static let all: [CatalogExercise] = [
        .init("18ec393b-079e-5e2c-84c1-c4c6a05a4d2c", "Supino reto", .chest),
        .init("b8f08cea-f34d-5bfa-b7fb-ef937214dabe", "Supino inclinado", .chest),
        .init("2405e696-abc4-5f8a-9a1a-90889999fbff", "Supino declinado", .chest),
        .init("d8fdafb7-38ab-5a89-8303-ab62377bffae", "Supino com halteres", .chest),
        .init("b614f095-f929-5122-a31e-1c07472b26bd", "Crucifixo", .chest),
        .init("5e2b99d3-1226-5e79-8559-c6067a04ddcb", "Crossover", .chest),
        .init("0c855d27-e23a-5fd7-8b11-2eb90f030923", "Voador (peck deck)", .chest),
        .init("55f0585a-6afa-5de8-b3a3-14eebc227a9b", "Flexão de braço", .chest),
        .init("8287844f-6c65-5ee7-a5fa-3d1ae2a4c800", "Puxada frontal", .back),
        .init("b870ac0f-0cbc-541d-8309-20c39233ba58", "Barra fixa", .back),
        .init("2fdb01f0-5f4c-5988-8c07-e8fb4300e39c", "Remada curvada", .back),
        .init("e58dbdc2-55f3-5f19-8054-7b89bad0804b", "Remada baixa", .back),
        .init("755428f9-cbfe-5d9b-a080-1797d3118e07", "Remada unilateral", .back),
        .init("4851967f-5fbe-5e74-ab79-e0b230de814c", "Pulldown", .back),
        .init("8258a001-a2da-59d6-9034-4d44cb21a708", "Levantamento terra", .back),
        .init("cd157da4-2726-5c22-9e16-8027d644d1d1", "Agachamento livre", .legs),
        .init("d35ab642-a75a-57c7-9f8f-938130613aab", "Agachamento no Smith", .legs),
        .init("c55ed538-1a38-5028-bb8e-250e9dfa3789", "Leg press", .legs),
        .init("bad3d38e-daf9-5603-b58d-2fb58818bff2", "Hack", .legs),
        .init("3042ad65-33e3-51c3-be87-f7d98833fa35", "Cadeira extensora", .legs),
        .init("09930205-bbc3-581b-8e9a-047a110856b9", "Mesa flexora", .legs),
        .init("4e203caa-57c9-58fe-af31-9626f98141a1", "Cadeira flexora", .legs),
        .init("f9249805-9d7b-525d-8f93-ddf2caabf1e8", "Stiff", .legs),
        .init("6a44fe57-39fb-5749-b228-57e7e5efa3c1", "Afundo", .legs),
        .init("e2de5b47-323a-5257-8836-7325c4e3532c", "Agachamento búlgaro", .legs),
        .init("226ebf6a-db6f-524b-99cc-e50459cf7de7", "Cadeira abdutora", .legs),
        .init("c14b20c4-c872-5bb1-9d61-37a0171cfacf", "Cadeira adutora", .legs),
        .init("81d792e4-314b-5855-a8ea-defc0672fe24", "Elevação pélvica", .glutes),
        .init("ffc9048f-b2dc-5cbd-9bf7-0b35e5fa0fb2", "Glúteo na polia", .glutes),
        .init("4db20dd0-2ce6-5bff-9afe-fa7bdc7f5dd3", "Panturrilha em pé", .calves),
        .init("226ec833-91d8-591d-b776-26c7b833a0ba", "Panturrilha sentado", .calves),
        .init("75bcaa41-259a-5499-81d4-c0d2b528fe3a", "Desenvolvimento", .shoulders),
        .init("7dfcd916-1460-5442-acce-6ae2ede919f5", "Desenvolvimento com halteres", .shoulders),
        .init("be28b318-cab8-5c23-a42c-42410cdb5f63", "Elevação lateral", .shoulders),
        .init("e115cb03-908a-5896-a9ce-da36d2acc800", "Elevação frontal", .shoulders),
        .init("0a620166-b8db-5611-9114-8c8a27945759", "Crucifixo invertido", .shoulders),
        .init("298f01ac-1d05-5fde-b3a1-e65c0ca31854", "Encolhimento", .shoulders),
        .init("71828e24-5dca-554f-9ee1-565cc1e45f74", "Rosca direta", .biceps),
        .init("05c8af9e-a4dc-5e5d-a152-3af7db8b4595", "Rosca alternada", .biceps),
        .init("4afb46a8-4212-5c42-a724-6b4913f22f65", "Rosca martelo", .biceps),
        .init("9964e9c2-8056-56da-8fbe-543bffe6e442", "Rosca Scott", .biceps),
        .init("071300ac-c048-5ea9-88df-fa172f9469d8", "Rosca na polia", .biceps),
        .init("b5fc8cc1-b053-57f9-a30a-93b4dd9f2791", "Tríceps na polia", .triceps),
        .init("68c5442f-e277-51d3-bee6-7c08cf66b355", "Tríceps corda", .triceps),
        .init("0150c7be-17a8-5acd-ab64-ac5b451e65da", "Tríceps testa", .triceps),
        .init("c0f04382-fde8-5fd3-802a-cf9c99a4fc78", "Tríceps francês", .triceps),
        .init("5b434ce4-af05-5c67-a108-e142fb7fd692", "Mergulho", .triceps),
        .init("aa61372e-8b6b-578e-a01b-c40776794b10", "Abdominal", .abs),
        .init("43f5d1ca-9ba1-58bc-9df2-88f2c95139a9", "Prancha", .abs),
        .init("c9de3714-9acf-5220-9235-403dd6f6bee0", "Elevação de pernas", .abs),
        .init("492453e9-f36f-530d-8173-9e073b86749f", "Abdominal na polia", .abs),
    ]
}

/// An exercise of a workout plan ("ficha").
public struct PlanExercise: Identifiable, Equatable, Sendable {
    public let id: Int64
    public let exerciseID: Int64
    public var name: String
    public var muscle: Muscle
    public var position: Int
    public var sets: Int
    /// Text, like "10" or "8-12".
    public var reps: String
    public var restSeconds: Int
}

/// A workout plan ("ficha"): the exercises of a kind of workout, in order.
public struct WorkoutPlan: Identifiable, Equatable, Sendable {
    public let id: Int64
    public var name: String
    public var notes: String
    public var sortOrder: Int
    public var exercises: [PlanExercise]
    /// Start of the last finished workout made from this plan. Nil if it was never done.
    public var lastDone: Date?

    public var totalSets: Int { exercises.reduce(0) { $0 + $1.sets } }

    /// A guess of how long the plan takes: each set is its rest plus the time under the bar.
    public var estimatedSeconds: Int {
        exercises.reduce(0) { $0 + $1.sets * ($1.restSeconds + WorkoutRules.secondsPerSet) }
    }
}

/// One set of a workout.
public struct WorkoutSet: Identifiable, Equatable, Sendable {
    public let id: Int64
    public let exerciseID: Int64
    public var setNumber: Int
    public var reps: Int
    /// Kilograms.
    public var weight: Double
    public var done: Bool

    public var volume: Double { Double(reps) * weight }
    public var estimatedMax: Double { WorkoutRules.estimatedMax(reps: reps, weight: weight) }
}

/// Why a done set is a record of its exercise.
public enum SetRecord: Equatable, Sendable {
    /// Heavier than every set before.
    case weight
    /// Not heavier, but more reps at the weight: a higher estimated one-rep max.
    case estimatedMax
    /// No weight (body weight): more reps than ever.
    case reps
}

/// What to try in an exercise today, from what was done last time.
public enum Progression: Equatable, Sendable {
    /// Every set reached the top of the plan's reps: add weight.
    case addWeight
    /// Same weight, more reps.
    case addReps
}

/// What a set was the last time: shown next to the set to beat.
public struct PreviousSet: Equatable, Sendable {
    public let reps: Int
    public let weight: Double

    public init(reps: Int, weight: Double) {
        self.reps = reps
        self.weight = weight
    }
}

/// The sets of one exercise in a workout.
public struct WorkoutBlock: Identifiable, Equatable, Sendable {
    public let exerciseID: Int64
    public var name: String
    public var muscle: Muscle
    public var position: Int
    /// Rest after each set: from the plan, else the default.
    public var restSeconds: Int
    public var sets: [WorkoutSet]
    /// Done sets of the last finished workout with this exercise.
    public var previous: [PreviousSet]
    /// Heaviest done set of the other finished workouts. Nil the first time.
    public var record: Double?
    /// Highest estimated one-rep max of the other finished workouts. Nil the first time.
    public var bestEstimatedMax: Double?
    /// The plan's reps text ("8-12"). Empty when the exercise is not from the plan.
    public var targetReps: String
    /// The exercise's own notes (machine setting, grip).
    public var notes: String

    public var id: Int64 { exerciseID }
    public var doneSets: Int { sets.filter(\.done).count }
    public var isComplete: Bool { !sets.isEmpty && sets.allSatisfy(\.done) }
    public var progression: Progression? { WorkoutRules.progression(previous: previous, targetReps: targetReps) }
}

/// A workout session. `finishedAt` is nil while it runs.
public struct Workout: Identifiable, Equatable, Sendable {
    public let id: Int64
    public var planID: Int64?
    public var name: String
    public var startedAt: Date
    public var finishedAt: Date?
    public var notes: String
    public var blocks: [WorkoutBlock]

    public var isActive: Bool { finishedAt == nil }
    public var doneSets: Int { blocks.reduce(0) { $0 + $1.sets.filter(\.done).count } }
    public var totalSets: Int { blocks.reduce(0) { $0 + $1.sets.count } }
    /// Sum of reps x kg of the done sets.
    public var volume: Double {
        blocks.reduce(0) { total, block in total + block.sets.filter(\.done).reduce(0) { $0 + $1.volume } }
    }
    /// Done sets over all sets, 0...1.
    public var progress: Double { totalSets == 0 ? 0 : Double(doneSets) / Double(totalSets) }
}

/// A finished workout, for the history list.
public struct WorkoutSummary: Identifiable, Equatable, Sendable {
    public let id: Int64
    public let planID: Int64?
    public let name: String
    public let startedAt: Date
    public let finishedAt: Date
    public let exercises: Int
    public let sets: Int
    public let volume: Double

    public var duration: TimeInterval { max(0, finishedAt.timeIntervalSince(startedAt)) }
}

/// The history of one exercise, newest first.
public struct ExerciseHistory: Equatable, Sendable {
    public struct Entry: Identifiable, Equatable, Sendable {
        public let workoutID: Int64
        public let date: Date
        public let sets: [PreviousSet]

        public var id: Int64 { workoutID }
        public var bestWeight: Double { sets.map(\.weight).max() ?? 0 }
        /// Sum of reps x kg.
        public var volume: Double { sets.reduce(0) { $0 + Double($1.reps) * $1.weight } }
        public var bestEstimatedMax: Double {
            sets.map { WorkoutRules.estimatedMax(reps: $0.reps, weight: $0.weight) }.max() ?? 0
        }
        public var bestReps: Int { sets.map(\.reps).max() ?? 0 }
    }

    public let entries: [Entry]

    public init(entries: [Entry]) {
        self.entries = entries
    }

    /// Heaviest done set ever.
    public var record: Double? { entries.map(\.bestWeight).max() }
    /// Highest estimated one-rep max ever.
    public var bestEstimatedMax: Double? { entries.map(\.bestEstimatedMax).max() }
    /// Highest volume in one workout.
    public var bestVolume: Double? { entries.map(\.volume).max() }
    /// Most reps in one set.
    public var bestReps: Int? { entries.map(\.bestReps).max() }
    /// True when every set had no weight (a body weight exercise).
    public var isBodyWeight: Bool { !entries.isEmpty && (record ?? 0) == 0 }
}

/// An exercise whose heaviest set in a workout beat every workout before it.
public struct WorkoutRecord: Identifiable, Equatable, Sendable {
    public let exerciseID: Int64
    public let name: String
    public let weight: Double
    /// Heaviest set before that workout.
    public let before: Double

    public var id: Int64 { exerciseID }
}

/// One week (Monday to Sunday) of finished workouts.
public struct WorkoutWeek: Identifiable, Equatable, Sendable {
    public let start: Day
    public let workouts: Int
    public let volume: Double

    public var id: Int { start.number }
}

/// Numbers of the "Treino" tab's summary.
public struct WorkoutStats: Equatable, Sendable {
    /// The last weeks, oldest first; the last one is the current week.
    public let weeks: [WorkoutWeek]
    /// Weeks in a row with a workout.
    public let streakWeeks: Int
    /// Finished workouts, ever.
    public let total: Int

    public static let empty = WorkoutStats(weeks: [], streakWeeks: 0, total: 0)

    public var thisWeek: WorkoutWeek? { weeks.last }
}

/// Done sets of a muscle group in a period.
public struct MuscleLoad: Identifiable, Equatable, Sendable {
    public let muscle: Muscle
    public let sets: Int

    public var id: String { muscle.rawValue }
}

public enum WorkoutRules {
    /// Seconds a set takes, without the rest: for the plan's estimated duration.
    public static let secondsPerSet = 40

    /// First number of a reps text ("8-12" -> 8). 10 when there is none.
    public static func targetReps(_ text: String) -> Int {
        let digits = text.drop { !$0.isNumber }.prefix { $0.isNumber }
        return Int(digits).map { max(0, $0) } ?? 10
    }

    /// The reps a text asks for: "8-12" and "8 a 12" -> 8...12, "10" -> 10...10. Nil when
    /// it has no number ("até a falha").
    public static func repRange(_ text: String) -> ClosedRange<Int>? {
        var numbers: [Int] = []
        var current = ""
        for character in text {
            if character.isASCII, character.isNumber {
                current.append(character)
            } else if !current.isEmpty {
                numbers.append(Int(current) ?? 0)
                current = ""
            }
        }
        if !current.isEmpty {
            numbers.append(Int(current) ?? 0)
        }
        guard let first = numbers.first else { return nil }
        let second = numbers.count > 1 ? numbers[1] : first
        return min(first, second)...max(first, second)
    }

    /// One-rep max estimated from a set (Epley): weight x (1 + reps / 30). One rep is the
    /// weight itself. 0 with no weight or no reps.
    public static func estimatedMax(reps: Int, weight: Double) -> Double {
        guard weight > 0, reps > 0 else { return 0 }
        return reps == 1 ? weight : weight * (1 + Double(reps) / 30)
    }

    /// Double progression: when every set of last time reached the top of the plan's reps,
    /// add weight; else add reps. Nil without a plan target, without a last time, or for
    /// sets with no weight.
    public static func progression(previous: [PreviousSet], targetReps: String) -> Progression? {
        guard !previous.isEmpty, let range = repRange(targetReps) else { return nil }
        guard previous.allSatisfy({ $0.weight > 0 }) else { return nil }
        return previous.allSatisfy { $0.reps >= range.upperBound } ? .addWeight : .addReps
    }

    /// The plan to do next: the one after the plan done last, in the list's order (the first
    /// when none was done). Plans with no exercise do not count. Nil with fewer than two.
    public static func nextPlan(_ plans: [WorkoutPlan]) -> Int64? {
        let usable = plans.filter { !$0.exercises.isEmpty }
        guard usable.count > 1 else { return nil }
        var last: Int?
        var lastDate = Date.distantPast
        for (index, plan) in usable.enumerated() {
            if let date = plan.lastDone, date > lastDate {
                last = index
                lastDate = date
            }
        }
        guard let last else { return usable[0].id }
        return usable[(last + 1) % usable.count].id
    }

    /// Weeks in a row with a workout, ending this week. While this week has none yet, the
    /// streak of last week still counts.
    public static func weekStreak(days: Set<Day>, today: Day) -> Int {
        let weeks = Set(days.map { $0.startOfWeek.number })
        var week = today.startOfWeek.number
        if !weeks.contains(week) {
            week -= 7
        }
        var count = 0
        while weeks.contains(week) {
            count += 1
            week -= 7
        }
        return count
    }
}
