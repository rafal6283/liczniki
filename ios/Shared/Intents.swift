import Foundation
import AppIntents
import WidgetKit

/* Akcje przycisków w widżetach i w Live Activity — działają bez otwierania aplikacji. */

struct IncrementCounterIntent: AppIntent {
    static var title: LocalizedStringResource = "Dodaj do licznika"
    static var openAppWhenRun: Bool = false

    @Parameter(title: "Licznik")
    var counterId: Int

    init() {}
    init(counterId: Int64) { self.counterId = Int(counterId) }

    func perform() async throws -> some IntentResult {
        Repo.increment(Int64(counterId))
        return .result()
    }
}

struct DecrementCounterIntent: AppIntent {
    static var title: LocalizedStringResource = "Cofnij w liczniku"
    static var openAppWhenRun: Bool = false

    @Parameter(title: "Licznik")
    var counterId: Int

    init() {}
    init(counterId: Int64) { self.counterId = Int(counterId) }

    func perform() async throws -> some IntentResult {
        Repo.decrement(Int64(counterId))
        return .result()
    }
}

/// Akcje zdarzeń wykonują się w procesie aplikacji (LiveActivityIntent), więc mogą też
/// założyć lub zaktualizować stoper na ekranie blokady.
struct StartTrackerIntent: LiveActivityIntent {
    static var title: LocalizedStringResource = "Start zdarzenia"

    @Parameter(title: "Zdarzenie")
    var trackerId: Int

    init() {}
    init(trackerId: Int64) { self.trackerId = Int(trackerId) }

    func perform() async throws -> some IntentResult {
        Repo.startSession(Int64(trackerId))
        await LiveActivityManager.syncNow()
        return .result()
    }
}

struct StopTrackerIntent: LiveActivityIntent {
    static var title: LocalizedStringResource = "Stop zdarzenia"

    @Parameter(title: "Zdarzenie")
    var trackerId: Int

    init() {}
    init(trackerId: Int64) { self.trackerId = Int(trackerId) }

    func perform() async throws -> some IntentResult {
        Repo.stopTracker(Int64(trackerId))
        await LiveActivityManager.syncNow()
        return .result()
    }
}

struct PauseTrackerIntent: LiveActivityIntent {
    static var title: LocalizedStringResource = "Pauza zdarzenia"

    @Parameter(title: "Zdarzenie")
    var trackerId: Int

    init() {}
    init(trackerId: Int64) { self.trackerId = Int(trackerId) }

    func perform() async throws -> some IntentResult {
        Repo.pauseTracker(Int64(trackerId))
        await LiveActivityManager.syncNow()
        return .result()
    }
}

struct ResumeTrackerIntent: LiveActivityIntent {
    static var title: LocalizedStringResource = "Wznów zdarzenie"

    @Parameter(title: "Zdarzenie")
    var trackerId: Int

    init() {}
    init(trackerId: Int64) { self.trackerId = Int(trackerId) }

    func perform() async throws -> some IntentResult {
        Repo.resumeTracker(Int64(trackerId))
        await LiveActivityManager.syncNow()
        return .result()
    }
}

/* ---------- licznik jako parametr (widżety, Centrum sterowania, Siri i Skróty) ---------- */

struct CounterEntity: AppEntity {
    let id: Int
    let name: String

    static var typeDisplayRepresentation: TypeDisplayRepresentation = "Licznik"
    static var defaultQuery = CounterQuery()

    var displayRepresentation: DisplayRepresentation { DisplayRepresentation(title: "\(name)") }
}

struct CounterQuery: EntityQuery {
    func entities(for identifiers: [Int]) async throws -> [CounterEntity] {
        Repo.counters().filter { identifiers.contains(Int($0.id)) }.map { CounterEntity(id: Int($0.id), name: $0.name) }
    }

    func suggestedEntities() async throws -> [CounterEntity] {
        Repo.counters().map { CounterEntity(id: Int($0.id), name: $0.name) }
    }

    func defaultResult() async -> CounterEntity? {
        Repo.counters().first.map { CounterEntity(id: Int($0.id), name: $0.name) }
    }
}

/// „Dodaj do licznika” dla Siri, przycisku czynności i aplikacji Skróty – pyta o licznik, jeśli nie podano.
struct AddToCounterIntent: AppIntent {
    static var title: LocalizedStringResource = "Dodaj do licznika"
    static var description = IntentDescription("Dodaje krok do wybranego licznika w Kresce.")
    static var openAppWhenRun: Bool = false

    @Parameter(title: "Licznik")
    var counter: CounterEntity

    init() {}

    func perform() async throws -> some IntentResult & ProvidesDialog {
        let total = Repo.increment(Int64(counter.id))
        return .result(dialog: "\(counter.name): \(Fmt.num(total)) dziś")
    }
}
