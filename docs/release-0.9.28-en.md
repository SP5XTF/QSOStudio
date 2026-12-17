## QSO Studio 0.9.28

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
