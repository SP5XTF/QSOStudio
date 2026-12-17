## QSO Studio 0.9.29

macOS 13+, Apple Silicon Macs.

### Highlights

**SOTA and WWFF spots.** The *POTA / SOTA / WWFF* tab now shows SOTA summit and WWFF area spots from the last hour
next to POTA parks. The programme is colour-tagged next to the reference. Clicking tunes the radio and the reference
is logged with the QSO (`SOTA_REF`, `SIG=WWFF` + `WWFF_REF`). "New" references are counted from your log, and the
spots also appear on the bandmap and in alerts.

**Antenna rotator.** *Configuration → Rotator*: Hamlib `rotctld` over the network, or a rotator connected directly to the
Mac through the built-in Hamlib (Yaesu GS-232A/B, SPID Rot2Prog/MD-01, EasyComm, Hy-Gain DCU-1, Green Heron RT-21,
ERC, M2 RC2800…). **SP / LP** buttons next to the bearing in the entry form and station card, a *Rotator* panel with
a compass rose (click to turn), stop and park.

**QSL and label printing.** *Print QSL* panel: a paper QSL queue (in the log, right-click → *Add to QSL queue
(paper)*), Avery A4 and Letter labels, Brother DK-11208 roll, 14 × 9 cm cards with a background image. Several QSOs
with one station go on one card, printing can start at a chosen label, and after printing *Mark as sent* saves
`QSL_SENT`, `QSLSDATE` and `QSL_SENT_VIA`.

**Voice keyer.** Six messages recorded with the Mac's microphone, transmitted with PTT via CAT (⌥1…⌥6),
repeating CQ with a pause, Stop / Esc, TX level in dB with ALC.

**ON4KST chat** for VHF and microwaves: 50/70 MHz, 144/432 MHz, microwave, EME rooms… Messages with your call are
highlighted with a sound and a notification. The station list shows distance and bearing. Private messages, call
to the log, and turning the antenna towards a station.

**Path propagation prediction** (Propagation): a 24-hour × 80–6 m band grid with the chance of a QSO, the path MUF
and "best now" with signal strength in S-units. Short and long path, mode, power, antenna and noise level. The model
is simplified and approximate; VOACAP Online gives the exact prediction (link in the panel).

**QO-100 WB (DATV).** A new tab in the QO-100 panel: live wideband transponder spectrum from Goonhilly, channel plan,
detected signals with symbol rate, tuning MiniTioune / WinterHill over UDP and DATV QSO logging. The NB part now
shows QO-100 spots from the DX Cluster on the band plan.

### Other changes
- **RTTY, PSK, SSTV**: *TX level* slider in dB and an ALC meter, as in FT8.
- **CW**: transmitter power slider (via CAT) and an ALC meter.
- **Who hears me**: clearer call labels that no longer overlap; more appear as you zoom in.
- **Tests**: 123 logic tests that run without a Mac, plus a GitHub build on every change. They caught, among other
  things, a bug that prevented the ON4KST chat from logging in.

### Install / update
The program will offer this version itself (it checks GitHub once a day; manually: *QSO Studio → Check for
updates…*). You can also download `QSO-Studio-0.9.29.dmg` from *Assets* and drag **QSO Studio** to *Applications*,
replacing the old version – your log and settings are kept. The app is not notarized by Apple: on first launch
right-click it → **Open**, or run in Terminal:

```sh
xattr -dr com.apple.quarantine "/Applications/QSO Studio.app"
```

Full changelog: [CHANGELOG.md](https://github.com/SP5XTF/QSOStudio/blob/main/CHANGELOG.md) ·
Documentation: [Wiki](https://github.com/SP5XTF/QSOStudio/wiki) · Reports: [Issues](https://github.com/SP5XTF/QSOStudio/issues)
