#!/usr/bin/env python3
"""Wycina prawdziwy TXAudioPlayer (bez importów AVFoundation) i ModeBandPlan / ModeBandMemory."""
import os, re, sys
src = os.path.join(os.path.dirname(os.path.abspath(__file__)), "../../../Sources/QSOStudio")
dest = sys.argv[1]
player = open(f"{src}/TXAudioPlayer.swift").read()
open(f"{dest}/TXAudioPlayer.swift", "w").write(re.sub(r"^import (AVFoundation|CoreAudio|AudioGuard)\n", "", player, flags=re.M))
bands = open(f"{src}/BandButtons.swift").read()
end = bands.index("/// Przyciski pasm w panelu strojenia")
open(f"{dest}/Bands.swift", "w").write(bands[:end].replace("import SwiftUI", "import Foundation"))
rig = open(f"{src}/Rig.swift").read()
start = rig.index("enum RigMode:")
open(f"{dest}/RigMode.swift", "w").write("import Foundation\n" + rig[start:rig.index("/// VFO radia.")])
