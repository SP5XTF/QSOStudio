## QSO Studio 1.0.9

macOS 13+, Maki z Apple Silicon.

### Najważniejsze

**Motyw jasny, ciemny albo jak w systemie** – *Konfiguracja → Program → Motyw*. Zmiana działa od razu we wszystkich oknach.
Domyślny jest ciemny. Konfiguracja, Radiostacje i kilka innych okien brały dotąd motyw z macOS, a teraz też mają motyw
wybrany w programie. Skopy, wodospady i mapy są ciemne w każdym motywie.

**SSTV: galeria miniaturek** – pod odebranym obrazem widać zapisane obrazy z datą i godziną UTC, od najnowszego. Im większe
okno, tym więcej miniaturek. Kliknięcie otwiera obraz.

**SSTV: edycja napisów** – znak i tekst na nadawanym obrazie przeciągasz myszą na podglądzie, a pod nim ustawiasz kolor
i wielkość. Program pamięta układ.

**SSTV: odpowiedź z miniaturką** – *Odpowiedz* dodaje do Twojego obrazu miniaturkę odebranego, znak korespondenta i raport.
Na starszy obraz odpowiesz z galerii, prawym przyciskiem myszy.

### Instalacja / aktualizacja
Program sam zaproponuje tę wersję (sprawdza GitHuba przy starcie i co 24 h; ręcznie: *QSO Studio → Sprawdź aktualizacje…*).
Można też pobrać `QSO-Studio-1.0.9.dmg` z sekcji *Assets* i przeciągnąć **QSO Studio** do *Aplikacji*,
zastępując starą wersję – dziennik i ustawienia zostają. Aplikacja nie jest notaryzowana przez Apple: przy pierwszym
uruchomieniu kliknij ją prawym przyciskiem → **Otwórz** albo wpisz w Terminalu:

```sh
xattr -dr com.apple.quarantine "/Applications/QSO Studio.app"
```

Pełna lista zmian: [CHANGELOG.md](https://github.com/SP5XTF/QSOStudio/blob/main/CHANGELOG.md) ·
Dokumentacja: [Wiki](https://github.com/SP5XTF/QSOStudio/wiki) · Zgłoszenia: [Issues](https://github.com/SP5XTF/QSOStudio/issues)
