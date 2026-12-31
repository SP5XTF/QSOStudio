# Architektura QSO Studio

Mapa kodu dla osób i asystentów AI, które zaczynają pracę z projektem. Nazwy plików dotyczą `Sources/QSOStudio/`.

## Start i obiekty wspólne

- `QSOStudioApp.swift`: `AppDelegate` (start i zamknięcie), `AppServices.shared` (wspólne obiekty), okna i menu.
- `AppServices.start()` łączy moduły raz, przy pierwszym pokazaniu okna głównego.
- `MainView.swift`: pasek boczny (`SidebarItem`), pasek radia, formularz, dziennik i panel na dole. Tu jest zgoda
  „Odblokuj TX” (tylko przy włączonym zabezpieczeniu, `TXLock`) i zatrzymanie nadawania po jej cofnięciu.
- Motyw (`AppTheme` w `ThemePalette.swift`, kolory `Theme` w `Theme.swift`) ustawia `NSApplication.appearance`, więc działa we
  wszystkich oknach; widoki nie mają własnego `preferredColorScheme`.
- Panel można otworzyć w osobnym oknie (`PanelWindows.swift`), a układ okien zapisać (`WindowLayouts.swift`).

## Moduły

| Obszar | Pliki |
|---|---|
| Dziennik | `Logbook`, `LogbookViews`, `QSOEntryParts`, `QSOEditView`, `ManualQSOView`, `ADIF`, `LogColumns`, `SavedLogFilters`, `SideLogs` |
| Serwisy i potwierdzenia | `LogServices`, `IntegrationsView`, `QSLConfirmations`, `QSLView`, `QRZClient` |
| Dyplomy, mapa, druk | `Awards`, `AwardsView`, `DXCCStats`, `StatisticsView`, `QSOMapView`, `QSLPrint`, `QSLPrintView` |
| Radio | `Rig` (sterowniki), `RigController`, `RigFilter` i `RigFilterView` (WIDTH i SHIFT w FT-710), `RigSettingsView`, `Hamlib`, `SerialPort`, `PTTLine`, `CATShare`, `Meters` |
| Dźwięk | `AudioManager`, `AudioBridge`, `AudioLane` (wywołania systemu poza wątkiem głównym), moduł `AudioGuard` (wyjątki AVAudioEngine jako błędy), `AudioRecoveryPolicy`, `RigAudioSettings` (ustawienia osobno dla radia i dobór urządzeń po UID), `AudioDevices`, `AudioPanel`, `AudioDenoiser` (łańcuch odsłuchu), `ReceiveFilters` (SNB, BIN, blokada szumów), `ListeningFilters`, `EqualizerView` |
| FT8/FT4 | `FT8Receiver`, `FT8Manager`, `FT8Transmit`, `FT8Highlight`, `FT8View`, moduł C `FTX` |
| JS8 | `JS8Receiver` (cykle), `JS8Decoder` (most do C), `JS8Messages` (składanie wiadomości, stacje), `JS8Manager`, `JS8View`, moduł C `JS8` |
| Inne emisje | `CW…`, `RTTY…`, `PSK…`, `SSTV…` (`SSTVGallery` – podpisy i kolejność, `SSTVGalleryView` – miniaturki, `SSTVOverlay` – układ napisów i miniaturki na nadawanym obrazie, `SSTVOverlayView` – podgląd z przeciąganiem), `VoiceKeyer`, `VoiceKeyerView`, `ModeLogPanel` |
| Zawody | `Contest` (reguły), `ContestManager`, `ContestView`, `ContestCalendar` (terminy), `ContestCalendarView` |
| Spoty i alerty | `DXCluster`, `DXClusterView`, `POTA` (także SOTA i WWFF), `POTAView`, `Bandmap`, `BandmapLayout` (rozmieszczenie spotów w układzie poziomym), `Alerts`, `KSTChat` |
| Skop i widmo | `RFScope`, `FT4222ScopeReader`, `FT710ScopeFrame`, `FT4222Library`, `ScopeRenderer`, `SpectrumModel`, `SpectrumView` |
| Satelity i QO-100 | `Satellites`, `SatelliteOrbit` (SGP4), `SatelliteDoppler`, `SatelliteWorldMap`, `QO100`, `QO100WB` i widoki |
| Propagacja | `Propagation`, `PathPrediction`, `HeardMe`, `PSKReporter` |
| Pozostałe | `Repeaters`, `Rotator`, `SWRSweep`, `StationProfiles`, `CTY`, `Geo`, `Keychain`, `KeychainVault`, `Localization`, `UpdateChecker` |
| Diagnostyka | `AppLog`, `HangWatchdog`, `TesterReport` |

## Przepływ danych

- **Radio:** port szeregowy, sieć albo Hamlib → sterownik (`RigDriver`) → `RigReading` → `RigController` → widoki.
  Strojenie idzie w drugą stronę przez `RigController.tune`, który przy kilku radiostacjach wybiera radio dla pasma.
- **Odbiór dźwięku:** wejście audio → `AudioManager.sampleTap` → dekodery. Filtry i redukcja szumu działają osobno,
  tylko w odsłuchu.
- **Nadawanie:** moduł emisji → sprawdzenie zgody i limitu → `RigController.ptt` → dźwięk do radia → zwolnienie PTT.
  CW używa linii DTR/RTS albo klucza radia.
- **Zapis łączności:** formularz lub moduł emisji → `LogbookStore` → `LogUploader` → serwisy.

## Dane

- `~/Library/Application Support/QSO Studio`: dziennik (`logbook.json`), zawody, osobne logi, bazy i nagrania.
- Ustawienia są w `UserDefaults`, a hasła w pęku kluczy, w jednym wspólnym wpisie (`KeychainVault`).
- Przy pierwszym uruchomieniu program przenosi dane z wcześniejszych nazw: MacLogger i FT710Control. Dlatego
  niektóre pola ADIF mają przedrostek `APP_FT710CONTROL_`. Nie zmieniaj go, bo zapisany stan wysyłki przestanie działać.

## Wnioski z dotychczasowych błędów

| Objaw | Przyczyna | Zasada |
|---|---|---|
| Program stał 10–20 s po starcie i po zapisie QSO | Odczyt pęku kluczy na głównym wątku | Hasła z pamięci `Keychain`, wczytanie w tle, `get` tylko asynchronicznie |
| Kilkanaście pytań o hasło po każdej aktualizacji | Osobny wpis w pęku kluczy na każde hasło i podpis bez certyfikatu | Jeden wspólny wpis; po odmowie lub błędzie odczytu nigdy go nie zapisywać |
| Stałe obciążenie procesora | Tabela dziennika liczona przy każdym odczycie CAT | `EmbeddedLogbook` z `.equatable()` i lista liczona raz na zmianę |
| Pamięć rosła do kilkudziesięciu GB | Osobne zadanie na głównym wątku dla każdej ramki skopu | Skrzynka z najnowszą ramką |
| Awaria dekodera FT8 | Sygnał zaczynający się przed początkiem nagrania | Sprawdzanie zakresów w `ftxw.c` |
| Radio w USB zamiast DATA po zmianie pasma | Tryb wysłany przed częstotliwością | Częstotliwość, tryb i ponowienie trybu |
| DATA wyłączone na stałe | Zapamiętana jedna nieudana próba | Rozpoznawanie po profilu i modelu |
| Satelita lub przemiennik ustawiony w złym radiu | Komendy zawsze do aktywnego radia | Wybór radia według pasma |
| Setki odmów w Dzienniku CAT | Pytanie o funkcję, której radio nie ma | Po odmowie nie pytać ponownie |
| Czat ON4KST nie logował się | „\r\n” to w Swifcie jeden znak | Obsługa końców linii jawnie |
| Skala skopu FT-710 zawsze 50 kHz w FIX i CURSOR | Wartość spoza tabeli po cichu zastąpiona domyślną | Nieznaną wartość z radia pominąć, a nie zgadywać |
| Tabliczki na skopie nie reagowały | Niewidoczny uchwyt nad nimi | Sprawdzać nakładki przy nowych gestach |
| Błąd „extra argument in call” w tabeli | 11 kolumn w `Table` | Najwyżej 10 kolumn |

## Testy

`Tests/Linux/run_tests.sh` wycina prawdziwe fragmenty kodu ze źródeł i kompiluje je z zamiennikami bibliotek Apple.
Zmiana nazwy lub sygnatury testowanej funkcji może wymagać poprawki w `Tests/Linux/logic/extract.py` albo w skrypcie.
Widoków, dźwięku i pracy z radiem te testy nie obejmują.
