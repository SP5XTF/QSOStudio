## QSO Studio 1.1.1

macOS 13+, Maki z Apple Silicon.

### Najważniejsze

**DSP odsłuchu osobno dla każdego radia i osobno dla SSB i FM** – redukcja szumu, ANF, NB, APF, korektor i filtr odsłuchu
przełączają się razem z radiem i emisją, także gdy emisję zmienisz na radiu. CW, AM i emisje cyfrowe używają zestawu SSB. W
1.1.0 drugie radio mogło przejąć te ustawienia po pierwszym.

**Po aktualizacji:** dotychczasowe ustawienia każdego radia są zestawem SSB, a zestaw FM zaczyna wyłączony. Jeśli drugie radio ma
w SSB nadal ustawienia pierwszego, popraw je raz – program je zapamięta.

**Nowa wersja sprawdzana 2 razy na dobę** – co 12 godzin przy otwartym programie i jak dotąd przy każdym starcie.

### Instalacja / aktualizacja
Program sam zaproponuje tę wersję (sprawdza GitHuba przy starcie i regularnie później; ręcznie: *QSO Studio → Sprawdź aktualizacje…*).
Można też pobrać `QSO-Studio-1.1.1.dmg` z sekcji *Assets* i przeciągnąć **QSO Studio** do *Aplikacji*,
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

**Monitoring DSP separate for each radio and for SSB and FM** – noise reduction, ANF, NB, APF, the equalizer and the listening
filter switch together with the radio and the mode, also when you change the mode on the radio. CW, AM and digital modes use the
SSB set. In 1.1.0 the second radio could take these settings over from the first.

**After updating:** each radio's current settings become its SSB set, and the FM set starts switched off. If the second radio
still has the first one's settings in SSB, correct them once – the program remembers them.

**Update check twice a day** – every 12 hours while the program is open, and at every launch as before.

### Install / update
The program will offer this version itself (it checks GitHub at launch and regularly after that; manually: *QSO Studio → Check for
updates…*). You can also download `QSO-Studio-1.1.1.dmg` from *Assets* and drag **QSO Studio** to *Applications*,
replacing the old version – your log and settings are kept. The app is not notarized by Apple: on first launch
right-click it → **Open**, or run in Terminal:

```sh
xattr -dr com.apple.quarantine "/Applications/QSO Studio.app"
```

Full changelog: [CHANGELOG.md](https://github.com/SP5XTF/QSOStudio/blob/main/CHANGELOG.md) ·
Documentation: [Wiki](https://github.com/SP5XTF/QSOStudio/wiki) · Reports: [Issues](https://github.com/SP5XTF/QSOStudio/issues)
