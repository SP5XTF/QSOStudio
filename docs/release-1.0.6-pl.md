## QSO Studio 1.0.6

macOS 13+, Maki z Apple Silicon.

### Najważniejsze

**Jedno hasło do odblokowania zamiast kilkunastu** – po aktualizacji macOS pytał o zgodę osobno dla każdego zapisanego hasła.
Teraz wszystkie są w jednym wpisie pęku kluczy. Przy pierwszym uruchomieniu tej wersji macOS zapyta jeszcze raz o wszystkie,
żeby je przenieść – w każdym oknie wybierz **Zawsze pozwalaj**. Przy kolejnych aktualizacjach pytanie dotyczy już tylko jednego
wpisu. Po powrocie do starszej wersji hasła trzeba wpisać ponownie.

### Instalacja / aktualizacja
Program sam zaproponuje tę wersję (sprawdza GitHuba przy starcie i co 24 h; ręcznie: *QSO Studio → Sprawdź aktualizacje…*).
Można też pobrać `QSO-Studio-1.0.6.dmg` z sekcji *Assets* i przeciągnąć **QSO Studio** do *Aplikacji*,
zastępując starą wersję – dziennik i ustawienia zostają. Aplikacja nie jest notaryzowana przez Apple: przy pierwszym
uruchomieniu kliknij ją prawym przyciskiem → **Otwórz** albo wpisz w Terminalu:

```sh
xattr -dr com.apple.quarantine "/Applications/QSO Studio.app"
```

Pełna lista zmian: [CHANGELOG.md](https://github.com/SP5XTF/QSOStudio/blob/main/CHANGELOG.md) ·
Dokumentacja: [Wiki](https://github.com/SP5XTF/QSOStudio/wiki) · Zgłoszenia: [Issues](https://github.com/SP5XTF/QSOStudio/issues)
