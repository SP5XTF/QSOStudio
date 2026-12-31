## QSO Studio 1.2.0

macOS 13+, Apple Silicon Macs.

### Highlights

This release also contains the changes prepared as 1.1.1, which was not released separately.

**The program quit while starting audio** – in 1.1.0 this happened after switching the radio on, after choosing AirPods as the
input, or when the speakers in a monitor disappeared, sometimes at every launch afterwards. Now the program tries again, and if
macOS still refuses, it shows a message and keeps running. The same protection covers transmitting in FT8/FT4, SSTV, RTTY and PSK,
*Tune* and the voice keyer: the program resumes the audio or releases PTT.

**DSP separate for each radio and for SSB and FM** – noise reduction, NB, ANF, APF, the equalizer and the listening filter switch
together with the radio and the mode, also when you change the mode on the radio. CW, AM and digital modes use the SSB set.

**New listening filters** (*Audio*):
- **SNB** rebuilds the audio under a crackle instead of muting it.
- **Squelch for SSB and AM** mutes the audio until someone speaks.
- **BIN for CW** spreads stations in the headphones from left to right by pitch.
- **NR4** is a new noise reduction level with a strength slider.

**FT-710: WIDTH and SHIFT from the screen** – two sliders below the band buttons control the filter in the radio and show changes
made with its knobs. They help when another station transmits next to yours.

**JS8 (JS8Call): experimental receive** – *Modes → JS8*. The program decodes several speeds at once, assembles messages and lists
heard stations. There is no transmitting yet. Tell us in Issues how it works for you on the air.

**Update check twice a day** – every 12 hours while the program is open, and at every launch as before.

**NB fix** – after a moment of complete silence from the radio, NB could mute the audio permanently.

### After updating
Each radio's current audio settings become its SSB set, and the FM set starts switched off. If the second radio took over the first
one's noise reduction and equalizer in 1.1.0, correct them once in *Audio* – the program remembers them.

### Install / update
The program will offer this version itself (it checks GitHub at launch and regularly after that; manually: *QSO Studio → Check for
updates…*). You can also download `QSO-Studio-1.2.0.dmg` from *Assets* and drag **QSO Studio** to *Applications*,
replacing the old version – your log and settings are kept. The app is not notarized by Apple: on first launch
right-click it → **Open**, or run in Terminal:

```sh
xattr -dr com.apple.quarantine "/Applications/QSO Studio.app"
```

Full changelog: [CHANGELOG.md](https://github.com/SP5XTF/QSOStudio/blob/main/CHANGELOG.md) ·
Documentation: [Wiki](https://github.com/SP5XTF/QSOStudio/wiki) · Reports: [Issues](https://github.com/SP5XTF/QSOStudio/issues)
