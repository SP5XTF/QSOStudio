## QSO Studio 0.9.28

macOS 13+, Maki z Apple Silicon.

### Najważniejsze

**Tryb DATA działa pewnie.** Zmiana pasma (FT8, spoty, POTA) wysyła najpierw częstotliwość, a potem tryb – radio
nie wraca już do USB z pamięci pasma. Icom IC-7300 / IC-7300 MK2 i inne: gdy radio nie przejdzie w DATA, program
sam ponawia drugim sposobem. Program nie zapamiętuje już na stałe „radio bez DATA” po jednej nieudanej próbie,
a radia bez DATA (IC-706, IC-718, FT-817/857/897, TS-480…) rozpoznaje po modelu.

**Nowy panel QO-100** (Narzędzia → QO-100) – transponder wąskopasmowy Es'hail-2:
- częstotliwość w satelicie, plan pasma NB (kliknięcie stroi), beacony, FT8, częstotliwość ratunkowa,
- konwertery LNB i upkonwerter z typowymi wartościami, **kalibracja dryfu LNB na beaconie** jednym kliknięciem,
- sterowanie radiem przez CAT: split, tryb satelitarny MAIN/SUB, dwa radia albo sam odbiór,
- **WebSDR BATC (Goonhilly)** w programie – gra także w innych panelach; z BlackHole jego dźwięk trafia do
  FT8, CW, RTTY, PSK i **SSTV** (obrazki z QO-100),
- zapis łączności jako QO-100 z polami dla LoTW (SAT_NAME, PROP_MODE, FREQ 13 cm / FREQ_RX 3 cm).

**Powiadomienia o aktualizacjach.** Od tej wersji program sam sprawdza (raz na dobę), czy na GitHubie jest nowsze
wydanie, i proponuje pobranie DMG. Ręcznie: *QSO Studio → Sprawdź aktualizacje…*.

### Pozostałe zmiany
- **FT8**: opcja *Ustaw radio* – po otwarciu panelu radio przechodzi na częstotliwość FT8/FT4 i w DATA-U; wybór
  stacji od razu pokazuje ją w Karcie stacji.
- **Yaesu FTX-1** jako jeden model – wzmacniacz SPA-1 (Optima) i skrzynka antenowa rozpoznawane samoczynnie;
  także przez wbudowany Hamlib.
- **Przemienniki**: dwuklik na pinezce na mapie ustawia przemiennik w radiu.
- **Satelity**: drugi okrąg zasięgu – satelita co najmniej 10° nad horyzontem.
- **CW**: w Iconach *Sprawdź radio* odczytuje BK-IN, *Popraw ustawienia* go włącza.
- **Skop RF**: tabliczki spotów znów stroją radio.
- **Okno główne**: bez zbędnego paska kart; po starcie górna część nie jest przesunięta.
- **Edycja łączności**: RST w jednym wierszu („+30 / +25”).

### Instalacja / aktualizacja
Pobierz `QSO-Studio-0.9.28.dmg` z sekcji *Assets* i przeciągnij **QSO Studio** do *Aplikacji*, zastępując starą
wersję – dziennik i ustawienia zostają. Aplikacja nie jest notaryzowana przez Apple: przy pierwszym uruchomieniu
kliknij ją prawym przyciskiem → **Otwórz** albo wpisz w Terminalu:

```sh
xattr -dr com.apple.quarantine "/Applications/QSO Studio.app"
```

To ostatnia wersja instalowana ręcznie – kolejne program zaproponuje sam.

Pełna lista zmian: [CHANGELOG.md](https://github.com/SP5XTF/QSOStudio/blob/main/CHANGELOG.md) ·
Dokumentacja: [Wiki](https://github.com/SP5XTF/QSOStudio/wiki) · Zgłoszenia: [Issues](https://github.com/SP5XTF/QSOStudio/issues)

---

## English

macOS 13+, Apple Silicon Macs.

### Highlights

**DATA mode now works reliably.** Band changes (FT8, spots, POTA) send the frequency first and then the mode, so
the radio no longer falls back to USB from its band memory. Icom IC-7300 / IC-7300 MK2 and others: if the radio
does not switch to DATA, the program retries automatically using the second method. The program no longer
permanently remembers "radio without DATA" after a single failed attempt, and radios without DATA (IC-706, IC-718,
FT-817/857/897, TS-480…) are recognised by model.

**New QO-100 panel** (Tools → QO-100) – the Es'hail-2 narrowband transponder:
- frequency in the satellite, NB band plan (click to tune), beacons, FT8, emergency frequency,
- LNB and upconverter settings with common values, **one-click LNB drift calibration on a beacon**,
- radio control via CAT: split, MAIN/SUB satellite mode, two radios or receive only,
- **BATC WebSDR (Goonhilly)** built into the program – keeps playing in other panels; with BlackHole its audio
  feeds FT8, CW, RTTY, PSK and **SSTV** (pictures from QO-100),
- logging as QO-100 with the fields LoTW needs (SAT_NAME, PROP_MODE, FREQ 13 cm / FREQ_RX 3 cm).

**Update notifications.** From this version on, the program checks GitHub once a day for a newer release and
offers to download the DMG. Manually: *QSO Studio → Check for updates…*.

### Other changes
- **FT8**: *Set up radio* option – when the panel opens, the radio goes to the FT8/FT4 frequency and DATA-U;
  selecting a station shows it in the Station card right away.
- **Yaesu FTX-1** as a single model – the SPA-1 amplifier (Optima) and antenna tuner are detected automatically;
  also available through the built-in Hamlib.
- **Repeaters**: double-clicking a pin on the map sets the repeater in the radio.
- **Satellites**: a second footprint circle – satellite at least 10° above the horizon.
- **CW**: on Icom radios *Check radio* reads BK-IN and *Fix settings* turns it on.
- **RF scope**: spot labels tune the radio again.
- **Main window**: no unnecessary tab bar; the top part is no longer shifted after launch.
- **QSO edit**: RST on one line ("+30 / +25").

### Install / update
Download `QSO-Studio-0.9.28.dmg` from *Assets* below and drag **QSO Studio** to *Applications*, replacing the old
version – your log and settings are kept. The app is not notarized by Apple: on first launch right-click it →
**Open**, or run in Terminal:

```sh
xattr -dr com.apple.quarantine "/Applications/QSO Studio.app"
```

This is the last version you need to install manually – the program will offer future updates itself.

Full changelog: [CHANGELOG.md](https://github.com/SP5XTF/QSOStudio/blob/main/CHANGELOG.md) ·
Documentation: [Wiki](https://github.com/SP5XTF/QSOStudio/wiki) · Reports: [Issues](https://github.com/SP5XTF/QSOStudio/issues)
