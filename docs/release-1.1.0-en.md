## QSO Studio 1.1.0

macOS 13+, Apple Silicon Macs.

### Highlights

**Program freezes** – when audio from the radio stopped, the window could freeze for several seconds or for good. Audio now
starts in the background and the program keeps working. CPU use with the radio connected is lower too.

**Audio settings for each radio** – the program overwrote the audio devices by itself while a radio was off. Now it remembers
them separately for each radio, together with volumes, noise reduction and equalizers, and they return when the radio is
switched on. **After updating, check each radio's devices once in *Audio***, because the previous version may have saved wrong ones.

**Transmitting works right away** – you no longer have to tick "Enable TX" after every launch. To keep that protection, turn
on *Configuration → Program → Transmit → Require unlocking before transmitting*. The option is off, also after an update.
**Note:** in FT8 a double-click on a station starts transmitting at once. The transmit time limit and STOP work as before.

**FT8 Hound mode** – after *Halt* the program no longer sends the report by itself when the Fox answers. It tells you, and
*Start TX* sends the report.

**Click tuning** – point at a frequency digit to see arrows: a click on the upper half of the digit raises it by 1, on the
lower half lowers it. The mouse wheel works as before.

**POTA / SOTA / WWFF** – a click on a call sign opens the station's QRZ.com page, as in the DX Cluster and the log.

**CW on Yaesu** – *Check radio* now reads BK-IN on Yaesu radios other than the FT-710 too, and PC KEYING on the FTX-1.
*Fix settings* sets them.

**Mac microphone to the radio** – with *Send Mac audio to the radio over USB* on, it is ready (muted) from the moment the
radio connects, so macOS shows the microphone indicator all that time.

### Install / update
The program will offer this version itself (it checks GitHub at launch and every 24 h; manually: *QSO Studio → Check for
updates…*). You can also download `QSO-Studio-1.1.0.dmg` from *Assets* and drag **QSO Studio** to *Applications*,
replacing the old version – your log and settings are kept. The app is not notarized by Apple: on first launch
right-click it → **Open**, or run in Terminal:

```sh
xattr -dr com.apple.quarantine "/Applications/QSO Studio.app"
```

Full changelog: [CHANGELOG.md](https://github.com/SP5XTF/QSOStudio/blob/main/CHANGELOG.md) ·
Documentation: [Wiki](https://github.com/SP5XTF/QSOStudio/wiki) · Reports: [Issues](https://github.com/SP5XTF/QSOStudio/issues)
