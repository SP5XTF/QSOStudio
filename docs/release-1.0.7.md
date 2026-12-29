## QSO Studio 1.0.7

macOS 13+, Maki z Apple Silicon.

### Najważniejsze

**SSTV: poziom TX na żywo i koniec z nośną bez obrazu** – suwak *Poziom TX* działa teraz w trakcie nadawania, także w RTTY
i PSK. Gdy macOS przerwie dźwięk do radia, program wznawia go albo kończy nadawanie z komunikatem, zamiast trzymać PTT.

**SSTV na 2 m i 70 cm** – przyciski tych pasm ustawiają DATA-FM (DATA-U można wybrać pod nimi). Gdy radio nie jest w trybie
DATA, panel ostrzega i ma przycisk zmiany trybu. Jeśli w IC-9700 wychodzi sama nośna, sprawdź w radiu, czy *DATA MOD* jest
ustawione na USB.

**Skop FT-710 ze skalą taką jak w radiu** – w trybach FIX i CURSOR skala miała zawsze 50 kHz, a we wszystkich trybach
sygnały rozjeżdżały się im dalej od środka. Kliknięcie w sygnał stroi teraz na właściwą częstotliwość.

**FT8: łączone odpowiedzi „RR73; …”** – RR73 dla nas kończy łączność i zapisuje ją także bez trybu *Hound*, a raport dla
drugiej stacji nie trafia już do naszego dziennika.

**Program uruchomiony przy wyłączonym radiu** – kolejne próby połączenia są coraz rzadsze (od 5 do 120 s), a „Połączono”
pojawia się dopiero po odpowiedzi radia.

### Instalacja / aktualizacja
Program sam zaproponuje tę wersję (sprawdza GitHuba przy starcie i co 24 h; ręcznie: *QSO Studio → Sprawdź aktualizacje…*).
Można też pobrać `QSO-Studio-1.0.7.dmg` z sekcji *Assets* i przeciągnąć **QSO Studio** do *Aplikacji*,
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

**SSTV: live TX level and no more carrier without a picture** – the *TX level* slider now works while transmitting, also in
RTTY and PSK. When macOS interrupts the audio to the radio, the program resumes it or ends the transmission with a message
instead of holding PTT.

**SSTV on 2 m and 70 cm** – the buttons for these bands set DATA-FM (DATA-U can be selected below them). When the radio is not
in a DATA mode, the panel warns you and has a button to change the mode. If an IC-9700 sends only a carrier, check that
*DATA MOD* in the radio is set to USB.

**FT-710 scope with the same scale as the radio** – in FIX and CURSOR modes the scale was always 50 kHz, and in all modes
signals drifted further off the farther they were from the centre. Clicking a signal now tunes to the right frequency.

**FT8: combined replies “RR73; …”** – an RR73 addressed to you completes and logs the contact also without *Hound* mode, and
the report meant for the other station no longer ends up in your log.

**Starting the program with the radio switched off** – connection attempts are spaced further and further apart (5 to 120 s),
and “Connected” appears only after the radio answers.

### Install / update
The program will offer this version itself (it checks GitHub at launch and every 24 h; manually: *QSO Studio → Check for
updates…*). You can also download `QSO-Studio-1.0.7.dmg` from *Assets* and drag **QSO Studio** to *Applications*,
replacing the old version – your log and settings are kept. The app is not notarized by Apple: on first launch
right-click it → **Open**, or run in Terminal:

```sh
xattr -dr com.apple.quarantine "/Applications/QSO Studio.app"
```

Full changelog: [CHANGELOG.md](https://github.com/SP5XTF/QSOStudio/blob/main/CHANGELOG.md) ·
Documentation: [Wiki](https://github.com/SP5XTF/QSOStudio/wiki) · Reports: [Issues](https://github.com/SP5XTF/QSOStudio/issues)
