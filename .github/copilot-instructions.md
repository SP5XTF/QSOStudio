# QSO Studio – instrukcje dla GitHub Copilot

QSO Studio to natywny dziennik krótkofalarski na macOS (Swift / SwiftUI, GPL-3.0), wydzielony z FT710Control.
Obejmuje dziennik, sterowanie wieloma radiostacjami przez CAT, FT8/FT4, JS8, CW, RTTY, PSK, SSTV, spoty, satelity,
QO-100, przemienniki i propagację. Autor: Tomasz SP5XTF.

Odpowiadaj po polsku. Komentarze w kodzie, CHANGELOG i opisy commitów też są po polsku.

## Zasady, których nie wolno złamać

1. **Nadawanie.** Nadawanie z programu działa przy połączonym radiu. Opcja *Wymagaj odblokowania nadawania* (`TXLock`,
   domyślnie wyłączona, decyzja autora) dodaje zgodę „Odblokuj TX”; każda ścieżka nadawania sprawdza `txArmed`.
   Z innych programów przez CAT Share potrzebna jest osobna zgoda „Pozwól na PTT”. PTT włączaj tylko przez `RigController.ptt(_:)`, który pilnuje limitu czasu
   (`txTimeout`). Nadawanie kończy się przy cofnięciu zgody, rozłączeniu radia i zamknięciu programu.
   Nie osłabiaj tych zabezpieczeń.
2. **Hasła i klucze API** są tylko w pęku kluczy (`Keychain`). Nie trafiają do `UserDefaults`, dziennika programu,
   dziennika CAT ani raportu dla testerów. Do dziennika pisz przez `AppLog`, który je maskuje.
3. **Dane użytkownika.** Nowe pola w strukturach `Codable` (`QSO`, `RigProfile` i inne) są opcjonalne, żeby
   starsze pliki się wczytywały. Nieznane pola ADIF zostają w `QSO.extra`.
4. **Numeru wersji nie zmieniaj**, dopóki autor o to nie poprosi. Drobne zmiany trafiają do bieżącej wersji.
5. **Nie taguj i nie publikuj wydań** bez wyraźnej prośby autora.
6. Pisz wprost, czego nie skompilowano na Macu i nie sprawdzono z radiem. Przejście testów na Linuksie nie
   oznacza, że aplikacja się buduje.

## Platforma i budowanie

- Tylko Apple Silicon (arm64), macOS 13 lub nowszy. API z macOS 14+ wymaga `if #available` i wariantu dla 13.
- Swift Package Manager, `swift-tools-version:5.9`. Nie ma projektu Xcode, otwiera się `Package.swift`.
- Kod ma się budować w Xcode 15.4 (workflow DMG) i w najnowszym Xcode (workflow Build).

```sh
swift build                    # macOS: szybkie sprawdzenie kompilacji
./build_app.sh                 # macOS: build/QSO Studio.app (pierwszy raz pobiera i buduje Hamlib)
SKIP_HAMLIB=1 ./build_app.sh   # macOS: bez wbudowanego Hamlib
./build_app.sh --dmg           # macOS: obraz DMG
Tests/Linux/run_tests.sh       # Linux: składnia wszystkich plików i testy logiki
```

`swift test` nie działa i nie ma działać: testy to skrypt w `Tests/Linux`, a nie cel XCTest. Nie dodawaj
workflow z szablonu „Swift”. Znany problem z testem czatu ON4KST w Swift 6 opisuje `docs/PLAN.md`. Na Linuksie nie skompilujesz całego programu, bo używa SwiftUI i AppKit;
wynik kompilacji pokazuje workflow **Build** (zadanie „Build macOS”).

## Układ kodu

- `Sources/QSOStudio/` – program; jeden płaski katalog, widok zwykle w pliku `…View.swift`, logika obok.
- `Sources/JS8/` – dekoder JS8 w C na podstawie JS8Call (GPL-3.0); po zmianie uruchom `Tests/Linux/js8`.
- `Sources/FTX/` – ft8_lib i warstwa `ftxw.c`; `Sources/RNNoise/` i `Sources/SpecBleach/` (NR4) – redukcja szumu. To kod obcy: zmiany
  rób w `ftxw.c`, a nie w plikach biblioteki.
- `Tests/Linux/` – testy; `scripts/`, `build_app.sh` – budowanie; `docs/release-*.md` – opisy wydań.
- Punkt wejścia: `QSOStudioApp.swift`. Obiekty wspólne: `AppServices.shared`. Okno główne: `MainView.swift`.

Mapa modułów i wnioski z dotychczasowych błędów: `docs/ARCHITEKTURA.md`. Otwarte sprawy: `docs/PLAN.md`.
Przeczytaj pierwszy plik przed większą zmianą, a drugi, gdy pytanie dotyczy planów.

## Każda zmiana

1. Kolory przez `Theme` (działają w motywie jasnym i ciemnym): linie i delikatne tła `Theme.ink.opacity(…)`, tła list
   `Theme.well.opacity(…)`, ostrzeżenia `Theme.warn`; bez `Color.white` i `Color.black` w zwykłych panelach. Obszar zawsze
   ciemny (skop, mapa, obraz) ma `.darkSurface()`.
2. Teksty interfejsu przez `L("…")`, z tłumaczeniem angielskim w `EnglishStringsQSOStudio.swift`.
3. Uruchom `Tests/Linux/run_tests.sh`. Do nowej logiki bez interfejsu dodaj test.
4. Dopisz punkt w `CHANGELOG.md`: co się zmieniło dla użytkownika i dlaczego.
5. Jeśli zmienia się działanie programu, podaj też zmianę do wiki po polsku i po angielsku. Wiki jest w osobnym
   repozytorium (`QSOStudio.wiki.git`), więc przygotuj tekst z nazwami stron.
6. Nie zgaduj, gdy błąd zależy od radia. Poproś o *Pomoc → Raport dla testerów…* albo *Radio → Dziennik CAT*.
