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
