## QSO Studio 1.0.4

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
