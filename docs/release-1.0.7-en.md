## QSO Studio 1.0.7

macOS 13+, Apple Silicon Macs.

### Highlights

**SSTV: live TX level and no more carrier without a picture** – the *TX level* slider now works while transmitting, also in
RTTY and PSK. When macOS interrupts the audio to the radio, the program resumes it or ends the transmission with a message
instead of holding PTT.

**SSTV on 2 m and 70 cm** – the buttons for these bands set DATA-FM (DATA-U can be selected below them). When the radio is not
in a DATA mode, the panel warns you and has a button to change the mode. If an IC-9700 sends only a carrier, check that
*DATA MOD* in the radio is set to USB.

**FT-710 scope with the same scale as the radio** – in FIX and CURSOR modes the scale was always 50 kHz, and in all modes
signals drifted further off the farther they were from the centre. Clicking a signal now tunes to the right frequency.

**FT8: combined replies “RR73; …”** – an RR73 addressed to you completes and logs the contact also without *Hound* mode, and
the report meant for the other station no longer ends up in your log.

**Starting the program with the radio switched off** – connection attempts are spaced further and further apart (5 to 120 s),
and “Connected” appears only after the radio answers.

### Install / update
The program will offer this version itself (it checks GitHub at launch and every 24 h; manually: *QSO Studio → Check for
updates…*). You can also download `QSO-Studio-1.0.7.dmg` from *Assets* and drag **QSO Studio** to *Applications*,
replacing the old version – your log and settings are kept. The app is not notarized by Apple: on first launch
right-click it → **Open**, or run in Terminal:

```sh
xattr -dr com.apple.quarantine "/Applications/QSO Studio.app"
```

Full changelog: [CHANGELOG.md](https://github.com/SP5XTF/QSOStudio/blob/main/CHANGELOG.md) ·
Documentation: [Wiki](https://github.com/SP5XTF/QSOStudio/wiki) · Reports: [Issues](https://github.com/SP5XTF/QSOStudio/issues)
