## QSO Studio 1.0.3

macOS 13+, Maki z Apple Silicon.

### Najważniejsze

**Filtr krajów w FT8 / FT4** – wzorem *Filters → Territory* w WSJT-X. Przycisk *Filtr krajów…* jest nad listą dekodów
i w Konfiguracji w dziale *FT8/FT4*. Kraje wybierasz z listy, a znaki wpisujesz jako początek (`EU1`), zakres
(`UA-UI`, `R0-R9`) albo pojedynczy znak (`=R1ABC`).
- **Auto-sekwencja** pomija te stacje po Twoim CQ i przy *Po QSO odpowiadaj następnemu wołającemu*.
- **Program do nich nie nadaje** także po dwukliku, z GridTracker i po ręcznym wpisaniu znaku. Żeby zrobić taką
  łączność, wyłącz *Filtr włączony* – lista zostaje.
- Na listach dekodów stacje z filtra są ukryte albo przygaszone. Domyślnie nie dają też alertów FT8, DX Cluster i POTA.

**Kalendarz zawodów** – w zakładce *Zawody* przełącznik *Log zawodów / Kalendarz*. Trwające i nadchodzące zawody
z czasem UTC i lokalnym, odliczaniem, linkiem do regulaminu i przyciskiem *Rozpocznij log…*. Działa bez internetu.
*Eksport do Kalendarza…* zapisuje plik .ics z przypomnieniem godzinę wcześniej.

**14 nowych zawodów z punktacją i Cabrillo:** CQ WW RTTY, CQ WPX RTTY, CQ WW 160 m, ARRL RTTY Roundup, SP DX RTTY,
OK/OM DX, LZ DX, SAC, PACC, HA DX, PGA-TEST, Russian DX Contest, CQ-M i RAEM.

**Bandmapa pozioma** – w szerokim, niskim panelu skala biegnie wzdłuż panelu, a spoty stoją pod nią w kolumnach przy
swoich częstotliwościach. *Układ*: *Automatyczny* (domyślnie), *Poziomy* albo *Pionowy*.

### Pozostałe zmiany
- **CQ WW i CQ WPX na RTTY** mają własne reguły. Dotąd były liczone jak CW/SSB, co dawało zły wynik.
- **Pasmo spoza zawodów** (np. 30 m w CQ WW) daje 0 punktów i nie daje mnożnika, a program ostrzega o tym przy
  wpisywaniu. Nie dotyczy *zawodów ogólnych*.
- **Bandmapa:** gdy spoty się nie mieszczą, zostają najnowsze, a w rogu jest liczba pominiętych (np. *+12*).

### Instalacja / aktualizacja
Program sam zaproponuje tę wersję (sprawdza GitHuba przy starcie i co 24 h; ręcznie: *QSO Studio → Sprawdź aktualizacje…*).
Można też pobrać `QSO-Studio-1.0.3.dmg` z sekcji *Assets* i przeciągnąć **QSO Studio** do *Aplikacji*,
zastępując starą wersję – dziennik i ustawienia zostają. Aplikacja nie jest notaryzowana przez Apple: przy pierwszym
uruchomieniu kliknij ją prawym przyciskiem → **Otwórz** albo wpisz w Terminalu:

```sh
xattr -dr com.apple.quarantine "/Applications/QSO Studio.app"
```

Pełna lista zmian: [CHANGELOG.md](https://github.com/SP5XTF/QSOStudio/blob/main/CHANGELOG.md) ·
Dokumentacja: [Wiki](https://github.com/SP5XTF/QSOStudio/wiki) · Zgłoszenia: [Issues](https://github.com/SP5XTF/QSOStudio/issues)
