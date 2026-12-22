## QSO Studio 1.0.1

macOS 13+, Apple Silicon Macs.

### Highlights

**Freeze watchdog.** When the program window stops responding for more than 5 seconds, QSO Studio records it in
the program log and takes a snapshot of what it is doing at that moment (`zawieszenie-<time>.txt` in the log
folder). When it recovers, it records how long the freeze lasted. Snapshots are added to the *Tester report*,
together with macOS reports of force-quitting the program. If the program freezes: wait about 10 seconds before
quitting it, then send a report (*Help → Tester report…*).

**A background radio that disconnects right away** (e.g. through `rigctld` / CAT2RIG while the radio is off): the
program retries less and less often, up to once every 2 minutes, instead of every 5 seconds, and no longer fills
the CAT log with hundreds of entries. After the first reply from the radio, or after *Connect*, it retries normally
again.

The program log also records clicking a station in FT8 and saving a QSO, which makes it easier to see what led up
to a problem.

### If you are updating from 0.9.28 or older
Since 0.9.28 you also get:
- **SOTA and WWFF spots** next to POTA, with the reference saved in the QSO;
- **antenna rotator** (`rotctld` or a rotator connected to the Mac through Hamlib), SP / LP buttons;
- **QSL and label printing** (Avery, Brother DK-11208, 14 × 9 cm cards) with a paper QSL queue;
- **voice keyer** (6 messages, PTT, CQ repeat);
- **ON4KST chat** for VHF and microwaves;
- **per-station propagation prediction** (hours × bands);
- **QO-100 WB (DATV)** – live Goonhilly spectrum and MiniTioune / WinterHill tuning;
- TX level and ALC meter in CW, RTTY, PSK and SSTV;
- **tester report**, program log and CAT log on disk, with password masking.

### Install / update
The program will offer this version itself (it checks GitHub once a day; manually: *QSO Studio → Check for
updates…*). You can also download `QSO-Studio-1.0.1.dmg` from *Assets* and drag **QSO Studio** to *Applications*,
replacing the old version – your log and settings are kept. The app is not notarized by Apple: on first launch
right-click it → **Open**, or run in Terminal:

```sh
xattr -dr com.apple.quarantine "/Applications/QSO Studio.app"
```

Full changelog: [CHANGELOG.md](https://github.com/SP5XTF/QSOStudio/blob/main/CHANGELOG.md) ·
Documentation: [Wiki](https://github.com/SP5XTF/QSOStudio/wiki) · Reports: [Issues](https://github.com/SP5XTF/QSOStudio/issues)
