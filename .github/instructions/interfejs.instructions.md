---
description: "Widoki SwiftUI, okna i tłumaczenia"
applyTo: "Sources/QSOStudio/*View*.swift,Sources/QSOStudio/*Panel*.swift,Sources/QSOStudio/*Gauge.swift,Sources/QSOStudio/*Card.swift,Sources/QSOStudio/*Parts.swift,Sources/QSOStudio/WindowLayouts.swift,Sources/QSOStudio/HeardMe.swift,Sources/QSOStudio/EnglishStrings*.swift"
---

# Interfejs

## Tłumaczenia
- Kluczem jest polski tekst: `L("Połącz")`, a z wartościami `L("Pasmo {1} poza zakresem radia", band)`.
- Nowe tłumaczenia dodawaj do `EnglishStringsQSOStudio.swift`. Klucz musi zgadzać się co do znaku.
- Powtórzony klucz w słowniku kompiluje się, ale wywraca program przy starcie. Przed dodaniem sprawdź, czy
  klucza nie ma już w tym samym pliku. `build_app.sh` też to sprawdza.

## Ograniczenia SwiftUI
- `Table` ma najwyżej 10 kolumn (pilnuje tego `Tests/Linux/check_tables.py`).
- Plik, który używa `Timer.publish(…).autoconnect()`, musi mieć `import Combine`.
- Używaj wariantów API dla macOS, nie iOS (np. w MapKit).

## Wydajność
- Okno główne odświeża się kilka razy na sekundę przy odczytach z radia. Ciężkie listy oddzielaj od tego stanu
  widokiem `Equatable` z `.equatable()` (wzór: `EmbeddedLogbook` w `MainView.swift`) i licz raz na zmianę danych
  (wzór: `LogbookStore.revision`).
- Dziennik może mieć wiele tysięcy łączności. Nie filtruj i nie sortuj go w `body`.
- Dane z każdą ramką (skop, widmo, mierniki) trzymaj w osobnym obiekcie, żeby nie przerysowywać całego panelu.

## Układ
- Panel musi działać w wąskim oknie i w osobnym oknie: zawijaj wiersze albo przewijaj, nie ściskaj napisów.
- Sprawdź jasny i ciemny wygląd. Używaj kolorów systemowych albo `Theme`, a nie bieli z przezroczystością.
- Niewidoczne uchwyty i nakładki nie mogą zasłaniać elementów klikalnych.
