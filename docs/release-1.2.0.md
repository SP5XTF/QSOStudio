## QSO Studio 1.2.0

macOS 13+, Maki z Apple Silicon.

### Najważniejsze

To wydanie zawiera też zmiany przygotowane jako 1.1.1, która nie wyszła osobno.

**Program zamykał się przy uruchamianiu dźwięku** – w 1.1.0 działo się tak po włączeniu radia, po wybraniu AirPods jako wejścia
albo gdy zniknęły głośniki w monitorze, czasem potem przy każdym starcie. Teraz program ponawia próbę, a gdy macOS nadal
odmawia, pokazuje komunikat i działa dalej. To samo zabezpieczenie jest w nadawaniu FT8/FT4, SSTV, RTTY i PSK, przy *Tune* i w
kluczniku głosowym: program wznawia dźwięk albo zwalnia PTT.

**DSP osobno dla każdego radia oraz dla SSB i FM** – redukcja szumu, NB, ANF, APF, korektor i filtr odsłuchu przełączają się
razem z radiem i emisją, także gdy emisję zmienisz na radiu. CW, AM i emisje cyfrowe używają zestawu SSB.

**Nowe filtry odsłuchu** (*Audio*):
- **SNB** odtwarza dźwięk w miejscu trzasku, zamiast go wyciszać.
- **Blokada szumów dla SSB i AM** wycisza odsłuch, dopóki nikt nie mówi.
- **BIN dla CW** rozkłada stacje w słuchawkach od lewej do prawej według tonu.
- **NR4** to nowy poziom redukcji szumu z suwakiem siły.

**FT-710: WIDTH i SHIFT z ekranu** – dwa suwaki pod przyciskami pasm sterują filtrem w radiu i pokazują zmiany zrobione gałkami.
Pomagają, gdy obok nadaje inna stacja.

**JS8 (JS8Call): odbiór testowy** – *Emisje → JS8*. Program dekoduje kilka prędkości naraz, składa wiadomości i pokazuje słyszane
stacje. Nadawania jeszcze nie ma. Napisz w Issues, jak działa u Ciebie na paśmie.

**Nowa wersja sprawdzana 2 razy na dobę** – co 12 godzin przy otwartym programie i jak dotąd przy każdym starcie.

**Poprawka NB** – po chwili zupełnej ciszy z radia NB mógł wyciszyć odsłuch na stałe.

### Po aktualizacji
Dotychczasowe ustawienia audio każdego radia stają się zestawem SSB, a zestaw FM zaczyna wyłączony. Jeśli drugie radio przejęło w
1.1.0 redukcję szumu i korektor pierwszego, popraw je raz w *Audio* – program je zapamięta.

### Instalacja / aktualizacja
Program sam zaproponuje tę wersję (sprawdza GitHuba przy starcie i regularnie później; ręcznie: *QSO Studio → Sprawdź aktualizacje…*).
Można też pobrać `QSO-Studio-1.2.0.dmg` z sekcji *Assets* i przeciągnąć **QSO Studio** do *Aplikacji*,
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

This release also contains the changes prepared as 1.1.1, which was not released separately.

**The program quit while starting audio** – in 1.1.0 this happened after switching the radio on, after choosing AirPods as the
input, or when the speakers in a monitor disappeared, sometimes at every launch afterwards. Now the program tries again, and if
macOS still refuses, it shows a message and keeps running. The same protection covers transmitting in FT8/FT4, SSTV, RTTY and PSK,
*Tune* and the voice keyer: the program resumes the audio or releases PTT.

**DSP separate for each radio and for SSB and FM** – noise reduction, NB, ANF, APF, the equalizer and the listening filter switch
together with the radio and the mode, also when you change the mode on the radio. CW, AM and digital modes use the SSB set.

**New listening filters** (*Audio*):
- **SNB** rebuilds the audio under a crackle instead of muting it.
- **Squelch for SSB and AM** mutes the audio until someone speaks.
- **BIN for CW** spreads stations in the headphones from left to right by pitch.
- **NR4** is a new noise reduction level with a strength slider.

**FT-710: WIDTH and SHIFT from the screen** – two sliders below the band buttons control the filter in the radio and show changes
made with its knobs. They help when another station transmits next to yours.

**JS8 (JS8Call): experimental receive** – *Modes → JS8*. The program decodes several speeds at once, assembles messages and lists
heard stations. There is no transmitting yet. Tell us in Issues how it works for you on the air.

**Update check twice a day** – every 12 hours while the program is open, and at every launch as before.

**NB fix** – after a moment of complete silence from the radio, NB could mute the audio permanently.

### After updating
Each radio's current audio settings become its SSB set, and the FM set starts switched off. If the second radio took over the first
one's noise reduction and equalizer in 1.1.0, correct them once in *Audio* – the program remembers them.

### Install / update
The program will offer this version itself (it checks GitHub at launch and regularly after that; manually: *QSO Studio → Check for
updates…*). You can also download `QSO-Studio-1.2.0.dmg` from *Assets* and drag **QSO Studio** to *Applications*,
replacing the old version – your log and settings are kept. The app is not notarized by Apple: on first launch
right-click it → **Open**, or run in Terminal:

```sh
xattr -dr com.apple.quarantine "/Applications/QSO Studio.app"
```

Full changelog: [CHANGELOG.md](https://github.com/SP5XTF/QSOStudio/blob/main/CHANGELOG.md) ·
Documentation: [Wiki](https://github.com/SP5XTF/QSOStudio/wiki) · Reports: [Issues](https://github.com/SP5XTF/QSOStudio/issues)
