import AppIntents

/// Siri, przycisk czynności i aplikacja Skróty: „Dodaj do licznika w Kresce”.
struct KreskaShortcuts: AppShortcutsProvider {
    static var appShortcuts: [AppShortcut] {
        AppShortcut(
            intent: AddToCounterIntent(),
            phrases: [
                "Dodaj do licznika w \(.applicationName)",
                "Dodaj w \(.applicationName)",
                "Kliknij w \(.applicationName)",
            ],
            shortTitle: "Dodaj do licznika",
            systemImageName: "plus.circle"
        )
    }
}
