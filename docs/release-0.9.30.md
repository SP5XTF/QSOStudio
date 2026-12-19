## QSO Studio 0.9.30

macOS 13+, Maki z Apple Silicon.

### Najważniejsze

**Raport dla testerów.** *Pomoc → Raport dla testerów…* tworzy jedną paczkę ZIP do wysłania autorowi. Wpisujesz,
co się stało, a program dołącza resztę:
- dane środowiska: wersja programu, macOS, model Maca, radiostacje i porty, urządzenia audio, stan modułów;
- dziennik programu, dziennik CAT i komunikaty Hamlib;
- raporty awarii macOS dotyczące QSO Studio z ostatnich 7 dni;
- zrzut okna programu.

Przed zapisem widać listę plików w paczce. Dziennik łączności nie jest dołączany.

**Dziennik programu na dysku.** Program zapisuje swoje zdarzenia w `~/Library/Logs/QSO Studio/qsostudio.log`:
połączenie i stan radia, PTT, komunikaty audio, nadawanie FT8/RTTY/PSK/SSTV, DX Cluster, błędy pobierania spotów,
rotor, czat ON4KST, klucznik, QO-100, wysyłkę do serwisów i sprawdzanie aktualizacji. **Dziennik CAT** trafia
teraz do `cat.log` (dotąd tylko ostatnie 200 linii w pamięci). Starsze wpisy znikają same – łącznie kilka MB.

**Hasła nigdy w dziennikach.** Hasła, tokeny i klucze są maskowane (`password=••••`), a każde hasło odczytane
z pęku kluczy program dodatkowo wycina z każdego wpisu.

*Pomoc → Pokaż dzienniki programu* otwiera folder dzienników w Finderze.

### Instalacja / aktualizacja
Program sam zaproponuje tę wersję (sprawdza GitHuba raz na dobę; ręcznie: *QSO Studio → Sprawdź aktualizacje…*).
Można też pobrać `QSO-Studio-0.9.30.dmg` z sekcji *Assets* i przeciągnąć **QSO Studio** do *Aplikacji*,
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

**Tester report.** *Help → Tester report…* creates one ZIP package to send to the author. You describe what
happened, and the program adds the rest:
- environment details: program version, macOS, Mac model, radios and ports, audio devices, module status;
- the program log, the CAT log and Hamlib messages;
- macOS crash reports for QSO Studio from the last 7 days;
- a screenshot of the program window.

The list of files is shown before saving. Your logbook is not included.

**Program log on disk.** The program records its events in `~/Library/Logs/QSO Studio/qsostudio.log`: radio
connection and status, PTT, audio messages, FT8/RTTY/PSK/SSTV transmitting, DX Cluster, spot download errors,
rotator, ON4KST chat, voice keyer, QO-100, log uploads and update checks. The **CAT log** now goes to `cat.log`
(until now only the last 200 lines in memory). Older entries are removed automatically – a few MB in total.

**Passwords never in the logs.** Passwords, tokens and keys are masked (`password=••••`), and every password read
from the keychain is additionally removed from every entry.

*Help → Show program logs* opens the log folder in Finder.

### Install / update
The program will offer this version itself (it checks GitHub once a day; manually: *QSO Studio → Check for
updates…*). You can also download `QSO-Studio-0.9.30.dmg` from *Assets* and drag **QSO Studio** to *Applications*,
replacing the old version – your log and settings are kept. The app is not notarized by Apple: on first launch
right-click it → **Open**, or run in Terminal:

```sh
xattr -dr com.apple.quarantine "/Applications/QSO Studio.app"
```

Full changelog: [CHANGELOG.md](https://github.com/SP5XTF/QSOStudio/blob/main/CHANGELOG.md) ·
Documentation: [Wiki](https://github.com/SP5XTF/QSOStudio/wiki) · Reports: [Issues](https://github.com/SP5XTF/QSOStudio/issues)
