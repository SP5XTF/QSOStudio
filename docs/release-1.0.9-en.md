## QSO Studio 1.0.9

macOS 13+, Apple Silicon Macs.

### Highlights

**Light, dark or system appearance** – *Configuration → Program → Appearance*. The change applies at once in all windows.
Dark is the default. Configuration, Radios and a few other windows used to follow macOS; now they also use the appearance
chosen in the program. Scopes, waterfalls and maps are dark in every appearance.

**SSTV: thumbnail gallery** – below the received picture you see the saved pictures with the UTC date and time, newest first.
The larger the window, the more thumbnails. A click opens the picture.

**SSTV: editable text** – drag the call sign and text on the picture to send with the mouse on the preview, and set their
color and size below it. The program remembers the layout.

**SSTV: reply with a thumbnail** – *Reply* adds to your picture a thumbnail of the received one, the other station's call
sign and the report. To reply to an older picture, right-click it in the gallery. The button that sends the whole received
picture is now called *Send back*.

### Install / update
The program will offer this version itself (it checks GitHub at launch and every 24 h; manually: *QSO Studio → Check for
updates…*). You can also download `QSO-Studio-1.0.9.dmg` from *Assets* and drag **QSO Studio** to *Applications*,
replacing the old version – your log and settings are kept. The app is not notarized by Apple: on first launch
right-click it → **Open**, or run in Terminal:

```sh
xattr -dr com.apple.quarantine "/Applications/QSO Studio.app"
```

Full changelog: [CHANGELOG.md](https://github.com/SP5XTF/QSOStudio/blob/main/CHANGELOG.md) ·
Documentation: [Wiki](https://github.com/SP5XTF/QSOStudio/wiki) · Reports: [Issues](https://github.com/SP5XTF/QSOStudio/issues)
