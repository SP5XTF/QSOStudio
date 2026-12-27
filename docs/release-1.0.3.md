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

---

## English

macOS 13+, Apple Silicon Macs.

### Highlights

**Country filter in FT8 / FT4** – modelled on *Filters → Territory* in WSJT-X. The *Country filter…* button is above the
band activity list and in Configuration under *FT8/FT4*. Pick countries from the list and enter calls as a beginning
(`EU1`), a range (`UA-UI`, `R0-R9`) or a single call (`=R1ABC`).
- **Auto-sequence** skips these stations after your CQ and when answering the next caller after a QSO.
- **The program does not transmit to them** on a double-click, from GridTracker or when you type the call either.
  To work one, turn off *Filter on* – the list is kept.
- In the decode lists filtered stations are hidden or dimmed. By default they give no FT8, DX Cluster or POTA alerts.

**Contest calendar** – a *Contest log / Calendar* switch in the *Contest* tab. Current and upcoming contests with UTC and
local time, a countdown, a link to the rules and a *Start log…* button. It works without internet.
*Export to Calendar…* saves an .ics file with a reminder one hour before.

**14 new contests with scoring and Cabrillo:** CQ WW RTTY, CQ WPX RTTY, CQ WW 160 m, ARRL RTTY Roundup, SP DX RTTY,
OK/OM DX, LZ DX, SAC, PACC, HA DX, PGA-TEST, Russian DX Contest, CQ-M and RAEM.

**Horizontal bandmap** – in a wide, low panel the scale runs along the panel, with the spots in columns below it at their
frequencies. *Layout*: *Automatic* (default), *Horizontal* or *Vertical*.

### Other changes
- **CQ WW and CQ WPX on RTTY** have their own rules. Until now they were scored as CW/SSB, which gave a wrong result.
- **A band outside the contest** (e.g. 30 m in CQ WW) gives 0 points and no multiplier, and the program warns about it
  while you type. This does not apply to the *general contest*.
- **Bandmap:** when the spots do not fit, the newest stay and the corner shows how many were left out (e.g. *+12*).

### Install / update
The program will offer this version itself (it checks GitHub at launch and every 24 h; manually: *QSO Studio → Check for
updates…*). You can also download `QSO-Studio-1.0.3.dmg` from *Assets* and drag **QSO Studio** to *Applications*,
replacing the old version – your log and settings are kept. The app is not notarized by Apple: on first launch
right-click it → **Open**, or run in Terminal:

```sh
xattr -dr com.apple.quarantine "/Applications/QSO Studio.app"
```

Full changelog: [CHANGELOG.md](https://github.com/SP5XTF/QSOStudio/blob/main/CHANGELOG.md) ·
Documentation: [Wiki](https://github.com/SP5XTF/QSOStudio/wiki) · Reports: [Issues](https://github.com/SP5XTF/QSOStudio/issues)
