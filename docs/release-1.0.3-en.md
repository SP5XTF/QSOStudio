## QSO Studio 1.0.3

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
