import WidgetKit
import SwiftUI
import AppIntents

/* Przycisk w Centrum sterowania i na ekranie blokady (iOS 18): +1 do wybranego licznika bez otwierania aplikacji. */

@available(iOS 18.0, *)
struct SelectControlCounterIntent: ControlConfigurationIntent {
    static var title: LocalizedStringResource = "Licznik"

    @Parameter(title: "Licznik")
    var counter: CounterEntity?

    init() {}
}

@available(iOS 18.0, *)
struct CounterControlValue {
    let id: Int64
    let label: String
}

@available(iOS 18.0, *)
struct CounterControlProvider: AppIntentControlValueProvider {
    func previewValue(configuration: SelectControlCounterIntent) -> CounterControlValue {
        CounterControlValue(id: 0, label: configuration.counter?.name ?? "Kreska")
    }

    func currentValue(configuration: SelectControlCounterIntent) async throws -> CounterControlValue {
        let c = configuration.counter.flatMap { e in Repo.counters().first { Int($0.id) == e.id } } ?? Repo.counters().first
        guard let c else { return CounterControlValue(id: 0, label: "Kreska") }
        let t = Repo.todayTotal(c.id)
        let v = c.goal.map { "\(Fmt.num(t))/\(Fmt.num($0))" } ?? Fmt.num(t)
        return CounterControlValue(id: c.id, label: "\(c.name): \(v)")
    }
}

@available(iOS 18.0, *)
struct CounterControl: ControlWidget {
    var body: some ControlWidgetConfiguration {
        AppIntentControlConfiguration(kind: "CounterControl", provider: CounterControlProvider()) { value in
            ControlWidgetButton(action: IncrementCounterIntent(counterId: value.id)) {
                Label(value.label, systemImage: "plus.circle.fill")
            }
        }
        .displayName("Kreska +1")
        .description("Dodaje do wybranego licznika bez otwierania aplikacji.")
    }
}
