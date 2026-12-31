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
