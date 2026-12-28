## QSO Studio 1.0.5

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
