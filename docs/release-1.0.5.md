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

---

## English

macOS 13+, Apple Silicon Macs.

### Highlights

**No more freezes with a large log** – the program stopped, especially in FT8, when the log went back from QSOs with one
station to the full list, e.g. after a QSO was saved automatically. The larger the log, the longer it took. The table now
creates only the visible rows.

**The log shows the last 30 days by default.** Choose *Whole period* above the table for the full list. Searching for a call
still covers the whole log unless you choose a period yourself. If there is nothing from the last 30 days, all QSOs are shown.

The table freeze has a different cause from the map freeze fixed in 1.0.4. This version contains both fixes.

After such a change the list returns to the top, and column widths changed with the mouse return to the defaults.

**The “Who hears me” map no longer flickers** – with many receivers, the stations disappeared and came back up to several
times a second. Now only stations that are new, gone or have a new report change on the map.

### Install / update
The program will offer this version itself (it checks GitHub at launch and every 24 h; manually: *QSO Studio → Check for
updates…*). You can also download `QSO-Studio-1.0.5.dmg` from *Assets* and drag **QSO Studio** to *Applications*,
replacing the old version – your log and settings are kept. The app is not notarized by Apple: on first launch
right-click it → **Open**, or run in Terminal:

```sh
xattr -dr com.apple.quarantine "/Applications/QSO Studio.app"
```

Full changelog: [CHANGELOG.md](https://github.com/SP5XTF/QSOStudio/blob/main/CHANGELOG.md) ·
Documentation: [Wiki](https://github.com/SP5XTF/QSOStudio/wiki) · Reports: [Issues](https://github.com/SP5XTF/QSOStudio/issues)
