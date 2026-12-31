# Testy logiki na Linuksie

Pełny build QSO Studio wymaga macOS (SwiftUI, AppKit). Te testy sprawdzają logikę bez Maca:
skrypt wycina prawdziwy kod z `Sources/QSOStudio` i kompiluje go Swiftem 5.10 z prostymi
zamiennikami (CoreLocation, Combine, Network).

    sudo apt-get install swiftlang libhamlib-utils libhamlib4   # Ubuntu 25.04+ / Debian 13
    Tests/Linux/run_tests.sh

| Zestaw | Co sprawdza |
|---|---|
| Składnia | `swiftc -parse` wszystkich plików |
| Logika (78) | prognoza propagacji, spoty SOTA/WWFF, numery z dziennika, spoty QO-100, wykrywanie sygnałów WB DATV, rozbiór linii ON4KST, kąty rotora |
| Rotor (14) | `RotctldBackend` z prawdziwym `rotctld -m 1` i `HamlibRotorBackend` z prawdziwą `libhamlib` (wirtualny rotor, błędy portu i modelu) |
| ON4KST (19) | cała klasa `KSTChat` z podstawionym serwerem (`kst/server.py`): logowanie, pokój, `/set qra`, `/sh us`, wiadomości, wzmianki, błędne hasło |
| Strażnik zawieszeń (9) | `HangWatchdog`: wykrycie, jeden wpis na zawieszenie, wpis po odwieszeniu; odstępy prób radia w tle |
| Łączenie z radiem (42) | prawdziwe `RigController` i `RigctldDriver`, sterownik podstawiony i serwer TCP: odstępy prób, jeden wpis w dzienniku, „połączone” dopiero po odczycie, *Połącz* / *Rozłącz*, port szeregowy, kilka radiostacji |
| WIDTH i SHIFT w FT-710 (31) | prawdziwe `RigController`, `YaesuDriver` i `RigFilter` z podstawionym radiem: tabela szerokości, komendy SH i IS, gałki na radiu, przeciąganie suwaka, zmiana trybu, filtr 3000 Hz dla FT8, nadawanie, odmowy |
| Zawody (277) | terminy kalendarza 2026-2027, plik .ics, punktacja i mnożniki nowych zawodów, Cabrillo |
| Bandmapa (19) | układ poziomy: kolumny spotów nie nachodzą na siebie, nic nie ginie, zostają najnowsze spoty |
| Motyw (82) | `ThemePalette`: zapisany wybór motywu, kontrast napisów na tłach w obu motywach, przyciemnianie kolorów pasm |
| Galeria SSTV (8) | podpis miniaturki z nazwy pliku, pliki o innych nazwach, kolejność od najnowszego |
| Napisy na obrazie SSTV (49) | prawdziwy `SSTVManager` z podstawionym rysowaniem: położenie, kolor i wielkość napisów, zapis układu, odpowiedź z miniaturką, znak z dziennika |
| Filtr krajów i sekwencer FT8 (53) | reguły `CountryFilterRules`, prawdziwy sekwencer FT8 (`call`, `sequence`, `respond`, `prepareTX`), komunikaty łączone „… RR73; …”, tryb Hound (po *Zatrzymaj* program sam nie nadaje) i stacja, do której liczona jest odległość na listach |
| JS8 (779 + 27) | dekoder C i składanie wiadomości: ramki i tony z oryginalnego kodera JS8Call, nagranie z pasma, sygnały w szumie, zgubione ramki, suma kontrolna; prawdziwe `JS8Receiver` i `JS8Manager` z dźwiękiem w czasie rzeczywistym (ok. 20 s) |
| Filtry odsłuchu (39) | prawdziwy `AudioDenoiser` z `ReceiveFilters` i libspecbleach, `Accelerate` z zamiennika: SNB i NB na trzaskach, BIN, blokada szumów na szumie, głosie i nośnej, NR4, wszystkie filtry naraz, 48 / 44,1 / 16 kHz |
| Położenie stacji (27) | prawdziwy `CallLookup` z podstawionym QRZ i mapami: lokator, miejscowość, środek kraju, zmiana znaku w trakcie szukania |
| Skop FT-710 (45) | `FT710ScopeFrame`: span i granice okna w CENTER, CURSOR i FIX, szerokość linii, zmiana trybu, nadawanie, błędne ramki |
| Dźwięk do radia (33) | prawdziwy `TXAudioPlayer` na podstawionym silniku audio: poziom na żywo, wznowienie, brak urządzenia, STOP; tryby i pamięć częstotliwości SSTV |
| Ponowne uruchamianie dźwięku (10) | `AudioRecoveryPolicy`: przerwa zależna od czasu próby, brak prób przy uśpionym Macu, próba po wybudzeniu |
| Uruchamianie dźwięku (42) | prawdziwy `AudioBridge` i sterowanie z `AudioManager` na podstawionym silniku: start, który nie wraca, spóźniony start, zatrzymanie i zmiana urządzeń w trakcie, nic na wątku głównym, odtwarzanie stereo dla BIN, odczyt odrzucony przez macOS i zmiana formatu |
| Ustawienia audio radia (57) | cały `AudioManager` na podstawionych urządzeniach: przełączanie dwóch radiostacji, DSP i filtr osobno, zestawy SSB i FM, radio bez zapisu, wyłączone radio, zmienione numery urządzeń, monitor po uśpieniu, WebSDR, restart programu |
| Tabela dziennika (15) | kiedy budować tabelę od nowa zamiast dodawać tysiące wierszy; domyślny okres 30 dni i szukanie |
| Mapa „Jak mnie słychać” (20) | stała kolejność odbiorców przy równych czasach; na mapie podmieniane są tylko zmienione stacje |
| Pęk kluczy (80) | prawdziwy `KeychainVault` i podstawiony pęk: przenoszenie, odmowy, przerwanie po każdym kroku, błędy zapisu, wiele wątków |
| Ustawienia CW i zabezpieczenie TX (31) | prawdziwy `CWManager` z podstawionym radiem: odczyt i naprawa BK-IN i PC KEYING (FT-710, FTX-1, inne Yaesu), brak odpowiedzi, nadawanie od razu, a przy włączonym zabezpieczeniu blokada bez „Odblokuj TX” (`TXLock`) |
| Druk QSL (12) | grupowanie łączności na kartach i etykietach |

Nie są tu testowane widoki SwiftUI, rysowanie PDF (AppKit) ani dźwięk klucznika (AVFoundation).
