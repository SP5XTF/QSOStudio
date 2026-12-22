## QSO Studio 1.0.1

macOS 13+, Maki z Apple Silicon.

### Najważniejsze

**Strażnik zawieszeń.** Gdy okno programu przestaje odpowiadać na dłużej niż 5 sekund, QSO Studio zapisuje to
w dzienniku programu i robi zrzut tego, co w tej chwili wykonuje (plik `zawieszenie-<czas>.txt` w folderze
dzienników). Po odwieszeniu zapisuje, ile to trwało. Zrzuty trafiają do *Raportu dla testerów* razem z raportami
macOS o wymuszonym zamknięciu programu. Jeśli program Ci się zawiesi: odczekaj ok. 10 sekund, zanim go zamkniesz,
a potem wyślij raport (*Pomoc → Raport dla testerów…*).

**Radio w tle, które od razu się rozłącza** (np. przez `rigctld` / CAT2RIG, gdy radio jest wyłączone): program
ponawia połączenie coraz rzadziej, do raz na 2 minuty, zamiast co 5 sekund, i nie zaśmieca już dziennika CAT
setkami wpisów. Po pierwszej odpowiedzi radia albo po *Połącz* wraca do zwykłych prób.

Dziennik programu zapisuje też kliknięcie stacji w FT8 i zapis łączności – łatwiej ustalić, co poprzedziło problem.

### Jeśli aktualizujesz z 0.9.28 lub starszej
Od 0.9.28 doszły też:
- **spoty SOTA i WWFF** obok POTA, z zapisem numerów w łączności;
- **rotor anteny** (`rotctld` lub rotor podłączony do Maca przez Hamlib), przyciski SP / LP;
- **druk QSL i etykiet** (Avery, Brother DK-11208, karty 14 × 9 cm) z kolejką papierowych QSL;
- **klucznik głosowy** (6 komunikatów, PTT, powtarzanie CQ);
- **czat ON4KST** dla UKF i mikrofal;
- **prognoza propagacji do stacji** (godziny × pasma);
- **QO-100 WB (DATV)** – widmo z Goonhilly i strojenie MiniTioune / WinterHill;
- poziom TX i wskaźnik ALC w CW, RTTY, PSK i SSTV;
- **raport dla testerów**, dziennik programu i dziennik CAT na dysku, z maskowaniem haseł.

### Instalacja / aktualizacja
Program sam zaproponuje tę wersję (sprawdza GitHuba raz na dobę; ręcznie: *QSO Studio → Sprawdź aktualizacje…*).
Można też pobrać `QSO-Studio-1.0.1.dmg` z sekcji *Assets* i przeciągnąć **QSO Studio** do *Aplikacji*,
zastępując starą wersję – dziennik i ustawienia zostają. Aplikacja nie jest notaryzowana przez Apple: przy pierwszym
uruchomieniu kliknij ją prawym przyciskiem → **Otwórz** albo wpisz w Terminalu:

```sh
xattr -dr com.apple.quarantine "/Applications/QSO Studio.app"
```

Pełna lista zmian: [CHANGELOG.md](https://github.com/SP5XTF/QSOStudio/blob/main/CHANGELOG.md) ·
Dokumentacja: [Wiki](https://github.com/SP5XTF/QSOStudio/wiki) · Zgłoszenia: [Issues](https://github.com/SP5XTF/QSOStudio/issues)

---

## English

macOS 13+, Apple Silicon Macs.

### Highlights

**Freeze watchdog.** When the program window stops responding for more than 5 seconds, QSO Studio records it in
the program log and takes a snapshot of what it is doing at that moment (`zawieszenie-<time>.txt` in the log
folder). When it recovers, it records how long the freeze lasted. Snapshots are added to the *Tester report*,
together with macOS reports of force-quitting the program. If the program freezes: wait about 10 seconds before
quitting it, then send a report (*Help → Tester report…*).

**A background radio that disconnects right away** (e.g. through `rigctld` / CAT2RIG while the radio is off): the
program retries less and less often, up to once every 2 minutes, instead of every 5 seconds, and no longer fills
the CAT log with hundreds of entries. After the first reply from the radio, or after *Connect*, it retries normally
again.

The program log also records clicking a station in FT8 and saving a QSO, which makes it easier to see what led up
to a problem.

### If you are updating from 0.9.28 or older
Since 0.9.28 you also get:
- **SOTA and WWFF spots** next to POTA, with the reference saved in the QSO;
- **antenna rotator** (`rotctld` or a rotator connected to the Mac through Hamlib), SP / LP buttons;
- **QSL and label printing** (Avery, Brother DK-11208, 14 × 9 cm cards) with a paper QSL queue;
- **voice keyer** (6 messages, PTT, CQ repeat);
- **ON4KST chat** for VHF and microwaves;
- **per-station propagation prediction** (hours × bands);
- **QO-100 WB (DATV)** – live Goonhilly spectrum and MiniTioune / WinterHill tuning;
- TX level and ALC meter in CW, RTTY, PSK and SSTV;
- **tester report**, program log and CAT log on disk, with password masking.

### Install / update
The program will offer this version itself (it checks GitHub once a day; manually: *QSO Studio → Check for
updates…*). You can also download `QSO-Studio-1.0.1.dmg` from *Assets* and drag **QSO Studio** to *Applications*,
replacing the old version – your log and settings are kept. The app is not notarized by Apple: on first launch
right-click it → **Open**, or run in Terminal:

```sh
xattr -dr com.apple.quarantine "/Applications/QSO Studio.app"
```

Full changelog: [CHANGELOG.md](https://github.com/SP5XTF/QSOStudio/blob/main/CHANGELOG.md) ·
Documentation: [Wiki](https://github.com/SP5XTF/QSOStudio/wiki) · Reports: [Issues](https://github.com/SP5XTF/QSOStudio/issues)
