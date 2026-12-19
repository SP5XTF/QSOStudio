## QSO Studio 0.9.30

macOS 13+, Apple Silicon Macs.

### Highlights

**Tester report.** *Help → Tester report…* creates one ZIP package to send to the author. You describe what
happened, and the program adds the rest:
- environment details: program version, macOS, Mac model, radios and ports, audio devices, module status;
- the program log, the CAT log and Hamlib messages;
- macOS crash reports for QSO Studio from the last 7 days;
- a screenshot of the program window.

The list of files is shown before saving. Your logbook is not included.

**Program log on disk.** The program records its events in `~/Library/Logs/QSO Studio/qsostudio.log`: radio
connection and status, PTT, audio messages, FT8/RTTY/PSK/SSTV transmitting, DX Cluster, spot download errors,
rotator, ON4KST chat, voice keyer, QO-100, log uploads and update checks. The **CAT log** now goes to `cat.log`
(until now only the last 200 lines in memory). Older entries are removed automatically – a few MB in total.

**Passwords never in the logs.** Passwords, tokens and keys are masked (`password=••••`), and every password read
from the keychain is additionally removed from every entry.

*Help → Show program logs* opens the log folder in Finder.

### Install / update
The program will offer this version itself (it checks GitHub once a day; manually: *QSO Studio → Check for
updates…*). You can also download `QSO-Studio-0.9.30.dmg` from *Assets* and drag **QSO Studio** to *Applications*,
replacing the old version – your log and settings are kept. The app is not notarized by Apple: on first launch
right-click it → **Open**, or run in Terminal:

```sh
xattr -dr com.apple.quarantine "/Applications/QSO Studio.app"
```

Full changelog: [CHANGELOG.md](https://github.com/SP5XTF/QSOStudio/blob/main/CHANGELOG.md) ·
Documentation: [Wiki](https://github.com/SP5XTF/QSOStudio/wiki) · Reports: [Issues](https://github.com/SP5XTF/QSOStudio/issues)
