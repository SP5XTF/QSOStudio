## QSO Studio 1.1.0

macOS 13+, Maki z Apple Silicon.

### Najważniejsze

**Zawieszanie programu** – gdy dźwięk z radia przestał płynąć, okno mogło stanąć na kilkanaście sekund albo na stałe. Teraz
dźwięk uruchamia się w tle, a program działa dalej. Mniejsze jest też zużycie procesora przy włączonym radiu.

**Ustawienia audio dla każdego radia** – program sam nadpisywał urządzenia audio, gdy radio było wyłączone. Teraz pamięta je
osobno dla każdego radia, razem z głośnościami, redukcją szumu i korektorami, a po włączeniu radia same wracają. **Po
aktualizacji sprawdź raz w *Audio* urządzenia każdego radia**, bo poprzednia wersja mogła zapisać niewłaściwe.

**Nadawanie działa od razu** – nie trzeba już zaznaczać „Odblokuj TX” po każdym uruchomieniu. Kto chce zostawić to
zabezpieczenie, włącza je w *Konfiguracja → Program → Nadawanie → Wymagaj odblokowania nadawania*. Opcja jest wyłączona także po
aktualizacji. **Uwaga:** w FT8 dwuklik na stacji od razu włącza nadawanie. Limit czasu nadawania i STOP działają jak dotąd.

**FT8, tryb Hound** – po *Zatrzymaj* program sam już nie nada raportu, gdy Fox odpowie. Napisze o tym, a raport wyśle
*Włącz TX*.

**Strojenie kliknięciem** – po najechaniu na cyfrę częstotliwości pojawiają się strzałki: kliknięcie w górną połowę cyfry
zwiększa ją o 1, w dolną zmniejsza. Kółko myszy działa jak dotąd.

**POTA / SOTA / WWFF** – kliknięcie w znak otwiera stronę stacji na QRZ.com, jak w DX Clusterze i dzienniku.

**CW w Yaesu** – *Sprawdź radio* odczytuje BK-IN także w innych Yaesu niż FT-710, a w FTX-1 również PC KEYING.
*Popraw ustawienia* je ustawia.

**Mikrofon Maca do radia** – przy włączonym *Nadawaj audio z Maca przez USB* jest gotowy (wyciszony) od połączenia z radiem,
więc macOS pokazuje przez ten czas wskaźnik mikrofonu.

### Instalacja / aktualizacja
Program sam zaproponuje tę wersję (sprawdza GitHuba przy starcie i co 24 h; ręcznie: *QSO Studio → Sprawdź aktualizacje…*).
Można też pobrać `QSO-Studio-1.1.0.dmg` z sekcji *Assets* i przeciągnąć **QSO Studio** do *Aplikacji*,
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

**Program freezes** – when audio from the radio stopped, the window could freeze for several seconds or for good. Audio now
starts in the background and the program keeps working. CPU use with the radio connected is lower too.

**Audio settings for each radio** – the program overwrote the audio devices by itself while a radio was off. Now it remembers
them separately for each radio, together with volumes, noise reduction and equalizers, and they return when the radio is
switched on. **After updating, check each radio's devices once in *Audio***, because the previous version may have saved wrong ones.

**Transmitting works right away** – you no longer have to tick "Enable TX" after every launch. To keep that protection, turn
on *Configuration → Program → Transmit → Require unlocking before transmitting*. The option is off, also after an update.
**Note:** in FT8 a double-click on a station starts transmitting at once. The transmit time limit and STOP work as before.

**FT8 Hound mode** – after *Halt* the program no longer sends the report by itself when the Fox answers. It tells you, and
*Start TX* sends the report.

**Click tuning** – point at a frequency digit to see arrows: a click on the upper half of the digit raises it by 1, on the
lower half lowers it. The mouse wheel works as before.

**POTA / SOTA / WWFF** – a click on a call sign opens the station's QRZ.com page, as in the DX Cluster and the log.

**CW on Yaesu** – *Check radio* now reads BK-IN on Yaesu radios other than the FT-710 too, and PC KEYING on the FTX-1.
*Fix settings* sets them.

**Mac microphone to the radio** – with *Send Mac audio to the radio over USB* on, it is ready (muted) from the moment the
radio connects, so macOS shows the microphone indicator all that time.

### Install / update
The program will offer this version itself (it checks GitHub at launch and every 24 h; manually: *QSO Studio → Check for
updates…*). You can also download `QSO-Studio-1.1.0.dmg` from *Assets* and drag **QSO Studio** to *Applications*,
replacing the old version – your log and settings are kept. The app is not notarized by Apple: on first launch
right-click it → **Open**, or run in Terminal:

```sh
xattr -dr com.apple.quarantine "/Applications/QSO Studio.app"
```

Full changelog: [CHANGELOG.md](https://github.com/SP5XTF/QSOStudio/blob/main/CHANGELOG.md) ·
Documentation: [Wiki](https://github.com/SP5XTF/QSOStudio/wiki) · Reports: [Issues](https://github.com/SP5XTF/QSOStudio/issues)
