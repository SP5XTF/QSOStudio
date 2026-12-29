## QSO Studio 1.0.8

macOS 13+, Maki z Apple Silicon.

### Najważniejsze

**Radio wraca na odbiór po nadawaniu** – zdarzyło się, że IC-9700 po obrazie SSTV zostało na nadawaniu, aż do wyłączenia
zasilania. Teraz, dopóki radio po zwolnieniu PTT zgłasza nadawanie, program powtarza komendę odbioru, a gdy 10 prób nie
pomoże, pokazuje ostrzeżenie. Dotyczy każdego nadawania z programu i radiostacji, które podają stan nadawania. Zalecana
aktualizacja dla wszystkich, którzy nadają z programu.

**SSTV, RTTY i PSK w FM** – wskaźnik ALC przy suwaku *Poziom TX* jest w FM ukryty, bo nie zależy od poziomu dźwięku. W FM
ustaw poziom według odbiorcy: obraz ma być czysty, a dźwięk nieprzesterowany.

### Instalacja / aktualizacja
Program sam zaproponuje tę wersję (sprawdza GitHuba przy starcie i co 24 h; ręcznie: *QSO Studio → Sprawdź aktualizacje…*).
Można też pobrać `QSO-Studio-1.0.8.dmg` z sekcji *Assets* i przeciągnąć **QSO Studio** do *Aplikacji*,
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

**The radio returns to receive after transmitting** – in one case an IC-9700 stayed on transmit after an SSTV picture until it
was powered off. Now, as long as the radio reports transmitting after PTT is released, the program repeats the receive
command, and if 10 attempts do not help, it shows a warning. This covers every transmission from the program and radios that
report their transmit state. Recommended update for everyone who transmits from the program.

**SSTV, RTTY and PSK in FM** – the ALC meter next to the *TX level* slider is hidden in FM, because it does not depend on the
audio level. In FM set the level by the receiving station: the picture should be clean and the audio undistorted.

### Install / update
The program will offer this version itself (it checks GitHub at launch and every 24 h; manually: *QSO Studio → Check for
updates…*). You can also download `QSO-Studio-1.0.8.dmg` from *Assets* and drag **QSO Studio** to *Applications*,
replacing the old version – your log and settings are kept. The app is not notarized by Apple: on first launch
right-click it → **Open**, or run in Terminal:

```sh
xattr -dr com.apple.quarantine "/Applications/QSO Studio.app"
```

Full changelog: [CHANGELOG.md](https://github.com/SP5XTF/QSOStudio/blob/main/CHANGELOG.md) ·
Documentation: [Wiki](https://github.com/SP5XTF/QSOStudio/wiki) · Reports: [Issues](https://github.com/SP5XTF/QSOStudio/issues)
