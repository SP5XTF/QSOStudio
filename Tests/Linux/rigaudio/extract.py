#!/usr/bin/env python3
"""Cały prawdziwy AudioManager (bez importów systemowych) i enumy korektora z Biquad.swift."""
import os, re, sys
src = os.path.join(os.path.dirname(os.path.abspath(__file__)), "../../../Sources/QSOStudio")
dest = sys.argv[1]
for name in ("AudioManager", "AudioRecoveryPolicy", "AudioLane", "RigAudioSettings"):
    text = open(f"{src}/{name}.swift").read()
    text = re.sub(r"^struct AudioLevelBar: View \{\n.*?^\}\n", "", text, flags=re.M | re.S)      # pasek poziomu (SwiftUI)
    open(f"{dest}/{name}.swift", "w").write(re.sub(r"^import (AVFoundation|AppKit|CoreAudio|SwiftUI|Combine)\n", "", text, flags=re.M))
text = open(f"{src}/Biquad.swift").read()
i = text.index("enum EQPreset"); j = text.index("\n}\n", i)
open(f"{dest}/EQPreset.swift", "w").write("import Foundation\n" + text[i:j + 3])
