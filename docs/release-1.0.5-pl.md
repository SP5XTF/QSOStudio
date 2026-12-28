## QSO Studio 1.0.5

macOS 13+, Maki z Apple Silicon.

### Najważniejsze

**Koniec zawieszania się przy dużym dzienniku** – program stawał, zwłaszcza w FT8, gdy dziennik wracał od łączności z jedną
stacją do pełnej listy, np. po automatycznym zapisie QSO. Im większy dziennik, tym dłużej to trwało. Teraz tabela tworzy
tylko widoczne wiersze.

**Dziennik pokazuje domyślnie ostatnie 30 dni.** Pełną listę daje *Cały okres* nad tabelą. Szukanie znaku nadal obejmuje cały
dziennik, chyba że sam wybierzesz okres. Gdy z ostatnich 30 dni nic nie ma, widać wszystkie łączności.

Zawieszanie tabeli to inna przyczyna niż zawieszanie mapy naprawione w 1.0.4. Ta wersja zawiera obie poprawki.

Po takiej zmianie lista wraca na początek, a szerokości kolumn zmienione myszą wracają do domyślnych.

**Mapa „Jak mnie słychać” już nie miga** – przy wielu odbiorcach stacje znikały i wracały nawet kilka razy na sekundę.
Teraz na mapie zmieniają się tylko te stacje, które doszły, zniknęły albo mają nowy raport.

### Instalacja / aktualizacja
Program sam zaproponuje tę wersję (sprawdza GitHuba przy starcie i co 24 h; ręcznie: *QSO Studio → Sprawdź aktualizacje…*).
Można też pobrać `QSO-Studio-1.0.5.dmg` z sekcji *Assets* i przeciągnąć **QSO Studio** do *Aplikacji*,
zastępując starą wersję – dziennik i ustawienia zostają. Aplikacja nie jest notaryzowana przez Apple: przy pierwszym
uruchomieniu kliknij ją prawym przyciskiem → **Otwórz** albo wpisz w Terminalu:

```sh
xattr -dr com.apple.quarantine "/Applications/QSO Studio.app"
```

Pełna lista zmian: [CHANGELOG.md](https://github.com/SP5XTF/QSOStudio/blob/main/CHANGELOG.md) ·
Dokumentacja: [Wiki](https://github.com/SP5XTF/QSOStudio/wiki) · Zgłoszenia: [Issues](https://github.com/SP5XTF/QSOStudio/issues)
