## QSO Studio 1.0.4

macOS 13+, Maki z Apple Silicon.

### Najważniejsze

**Koniec zawieszania się w FT8** – program potrafił stanąć na stałe, gdy *Karta stacji* z mapą dostawała nową stację,
np. gdy ktoś odpowiedział na Twoje CQ. Działo się to także wtedy, gdy nikt nie dotykał komputera. Poprawiony jest sposób
ustawiania widoku mapy.

**Szeroki filtr odbioru w Yaesu FT-710** – przy otwarciu panelu FT8 i zmianie pasma w tym panelu program ustawia 3000 Hz.
Dotąd po innym programie (np. Maclink) mogło zostać 500–600 Hz i większości stacji FT8 nie było słychać.

**Ścieżka na mapie do stacji bez lokatora** – konto QRZ bez subskrypcji XML nie podaje lokatora, więc mapa nie rysowała
ścieżki, a odległość i azymut liczyły się do środka kraju.
- Teraz program szuka na mapie miejscowości stacji i rysuje do niej ścieżkę z dopiskiem *przybliżone*.
- Gdy zna tylko kraj, ścieżka jest przerywana, a przy odległości jest napisane, że prowadzi do środka kraju.
- Położenia przybliżonego nie zapisuje w dzienniku.

### Pozostałe zmiany
- **Lista FT8:** przy własnych komunikatach (żółte wiersze) jest odległość do wołanej stacji. Dotąd była do środka
  Twojego kraju, dla każdej stacji taka sama.
- **Mapa łączności FT8:** gdy z innej łączności znany jest dokładny lokator stacji w tym samym kwadracie, mapa używa jego
  zamiast środka kwadratu.
- **Podpowiedzi pod mapą**, czego brakuje i gdzie to ustawić. Dokładne lokatory może uzupełnić bezpłatne konto HamQTH.
- **Profil stacji:** przycisk *Usuń konto* przy QRZ.com.
- **Raport dla testerów** zawiera błędy QRZ i HamQTH, bez loginów i haseł.

### Instalacja / aktualizacja
Program sam zaproponuje tę wersję (sprawdza GitHuba przy starcie i co 24 h; ręcznie: *QSO Studio → Sprawdź aktualizacje…*).
Można też pobrać `QSO-Studio-1.0.4.dmg` z sekcji *Assets* i przeciągnąć **QSO Studio** do *Aplikacji*,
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

**No more freezes in FT8** – the program could stop for good when the *Station card* with the map received a new station,
e.g. when someone answered your CQ, even with nobody at the computer. The way the map view is set has been fixed.

**Wide receive filter on the Yaesu FT-710** – the program sets 3000 Hz when you open the FT8 panel and when you change
band in it. Until now another program (e.g. Maclink) could leave 500–600 Hz, and most FT8 stations could not be heard.

**Path on the map to stations without a locator** – a QRZ account without an XML subscription does not provide the
locator, so the map drew no path, and distance and bearing were calculated to the center of the country.
- The program now looks up the station's town on the map and draws the path to it, marked *approximate*.
- When only the country is known, the path is dashed and a note by the distance says it leads to the country center.
- An approximate position is not saved in the log.

### Other changes
- **FT8 list:** your own messages (yellow rows) show the distance to the station you are calling. Until now it was the
  distance to the center of your own country, the same for every station.
- **Map of FT8 QSOs:** when another QSO has the station's exact locator in the same square, the map uses it instead of
  the center of the square.
- **Hints below the map** say what is missing and where to set it. A free HamQTH account may fill in exact locators.
- **Station profile:** a *Remove account* button next to QRZ.com.
- **The tester report** includes QRZ and HamQTH errors, without logins and passwords.

### Install / update
The program will offer this version itself (it checks GitHub at launch and every 24 h; manually: *QSO Studio → Check for
updates…*). You can also download `QSO-Studio-1.0.4.dmg` from *Assets* and drag **QSO Studio** to *Applications*,
replacing the old version – your log and settings are kept. The app is not notarized by Apple: on first launch
right-click it → **Open**, or run in Terminal:

```sh
xattr -dr com.apple.quarantine "/Applications/QSO Studio.app"
```

Full changelog: [CHANGELOG.md](https://github.com/SP5XTF/QSOStudio/blob/main/CHANGELOG.md) ·
Documentation: [Wiki](https://github.com/SP5XTF/QSOStudio/wiki) · Reports: [Issues](https://github.com/SP5XTF/QSOStudio/issues)
