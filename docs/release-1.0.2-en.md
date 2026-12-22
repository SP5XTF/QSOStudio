## QSO Studio 1.0.2

macOS 13+, Apple Silicon Macs.

### Highlights

**FT8 / FT4: TX level per radio and band** – as in WSJT-X. An antenna has a different SWR on each band, so each
band needs a different drive level. The *TX level* slider remembers the value for the current radio and band (the
band name is shown next to the slider). After a band or radio change the slider returns to the value last set for
that radio on that band – two HF radios on different antennas keep separate settings. A combination with no saved
value takes the current one.

**Fewer freezes and lower CPU load.** Freeze snapshots from version 1.0.1 showed two causes:
- **Reading passwords from the macOS keychain** could stop the program for 10–20 seconds – right after launch
  (downloading confirmations) and when uploading a QSO after it was saved. Passwords are now read in the background
  at launch and kept in the program. If macOS asks for keychain access, click **Always Allow**.
- **The log table in the main window** was recalculated on every radio reading (several times a second) – with a
  few thousand QSOs the program kept almost a whole CPU core busy. It now refreshes only when the log, the filters
  or the sorting change.

**Icom radios without a tuner (IC-9700, IC-705, IC-905).** The program asked the radio about the tuner every few
seconds and the radio refused – hundreds of "NG (rejected command 1C)" entries in the CAT log. After the first
refusal the program stops asking about the tuner.

### Other changes
- **Freeze watchdog** measures the freeze time correctly also while taking a snapshot.
- **A background radio** that closes the connection right away (e.g. through `rigctld` while the radio is off) is
  retried less and less often, up to once every 2 minutes, without filling the CAT log.
- **Update check** at every program launch and every 24 hours while the program is open (until now at most once
  a day and only at launch).
- **Wiki in English** – the whole documentation is now also available in English ([Wiki → English](https://github.com/SP5XTF/QSOStudio/wiki/English)).
- **Tester report** includes freeze snapshots and macOS reports of force-quitting the program.

### Install / update
The program will offer this version itself (it checks GitHub at launch and every 24 h; manually: *QSO Studio → Check for
updates…*). You can also download `QSO-Studio-1.0.2.dmg` from *Assets* and drag **QSO Studio** to *Applications*,
replacing the old version – your log and settings are kept. The app is not notarized by Apple: on first launch
right-click it → **Open**, or run in Terminal:

```sh
xattr -dr com.apple.quarantine "/Applications/QSO Studio.app"
```

Full changelog: [CHANGELOG.md](https://github.com/SP5XTF/QSOStudio/blob/main/CHANGELOG.md) ·
Documentation: [Wiki](https://github.com/SP5XTF/QSOStudio/wiki) · Reports: [Issues](https://github.com/SP5XTF/QSOStudio/issues)
