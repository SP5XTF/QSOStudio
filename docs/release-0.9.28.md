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

### English

**Reliable DATA mode** (band change sends frequency first, then mode; Icom retry; radios without DATA detected by
model). **New QO-100 panel**: NB transponder with band plan, LNB/upconverter settings with beacon calibration, CAT
control (split, satellite MAIN/SUB, two radios), built-in BATC WebSDR whose audio can feed FT8, CW, RTTY, PSK and
SSTV (via BlackHole), and QO-100 logging for LoTW. **Update notifications** from this version on. Also: FT8 *Set up
radio* option, Yaesu FTX-1 with automatic SPA-1 detection, double-click repeater pins, 10° satellite footprint,
Icom BK-IN check, scope spot labels fixed, no tab bar in the main window, one-line RST in QSO edit.
Download `QSO-Studio-0.9.28.dmg` below and replace the old app – your log and settings are kept.
