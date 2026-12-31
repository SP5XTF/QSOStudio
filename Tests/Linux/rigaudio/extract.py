#!/usr/bin/env python3
"""Cały prawdziwy AudioManager (bez importów systemowych) i enumy korektora z Biquad.swift."""
import os, re, sys
src = os.path.join(os.path.dirname(os.path.abspath(__file__)), "../../../Sources/QSOStudio")
dest = sys.argv[1]
for name in ("AudioManager", "AudioRecoveryPolicy", "AudioLane", "RigAudioSettings"):
    text = open(f"{src}/{name}.swift").read()
    text = re.sub(r"^struct AudioLevelBar: View \{\n.*?^\}\n", "", text, flags=re.M | re.S)      # pasek poziomu (SwiftUI)
    if name == "AudioManager": text += "\nextension AudioManager { var denoiserConfig: AudioDenoiser.Config? { rx.denoiser.config } }\n"
    text = text.replace("private let rx =", "let rx =")
    open(f"{dest}/{name}.swift", "w").write(re.sub(r"^import (AVFoundation|AppKit|CoreAudio|SwiftUI|Combine)\n", "", text, flags=re.M))
text = open(f"{src}/ListeningFilters.swift").read()
i = text.index("@MainActor\nfinal class ListeningFilterState"); j = text.index("\n}\n", i)
open(f"{dest}/ListeningFilterState.swift", "w").write("import Foundation\nenum ListeningFilters { static let maxNotches = 8 }\n" + text[i:j + 3])
text = open(f"{src}/Biquad.swift").read()
i = text.index("enum EQPreset"); j = text.index("\n}\n", i)
open(f"{dest}/EQPreset.swift", "w").write("import Foundation\n" + text[i:j + 3])
