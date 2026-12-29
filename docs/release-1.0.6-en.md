## QSO Studio 1.0.6

macOS 13+, Apple Silicon Macs.

### Highlights

**One password entry to unlock instead of a dozen** – after an update macOS asked for permission separately for every saved
password. They are now all in a single keychain entry. On the first launch of this version macOS asks about all of them once more
in order to move them – choose **Always Allow** in each window. After later updates it only asks about that one entry. If you go
back to an older version, you need to enter the passwords again.

### Install / update
The program will offer this version itself (it checks GitHub at launch and every 24 h; manually: *QSO Studio → Check for
updates…*). You can also download `QSO-Studio-1.0.6.dmg` from *Assets* and drag **QSO Studio** to *Applications*,
replacing the old version – your log and settings are kept. The app is not notarized by Apple: on first launch
right-click it → **Open**, or run in Terminal:

```sh
xattr -dr com.apple.quarantine "/Applications/QSO Studio.app"
```

Full changelog: [CHANGELOG.md](https://github.com/SP5XTF/QSOStudio/blob/main/CHANGELOG.md) ·
Documentation: [Wiki](https://github.com/SP5XTF/QSOStudio/wiki) · Reports: [Issues](https://github.com/SP5XTF/QSOStudio/issues)
