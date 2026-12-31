#!/usr/bin/env python3
"""Wycina prawdziwy AudioBridge (bez importów AVFoundation) i sterowanie torami z AudioManager."""
import os, re, sys
src = os.path.join(os.path.dirname(os.path.abspath(__file__)), "../../../Sources/QSOStudio")
dest = sys.argv[1]
bridge = open(f"{src}/AudioBridge.swift").read()
open(f"{dest}/AudioBridge.swift", "w").write(re.sub(r"^import (AVFoundation|CoreAudio|AudioGuard)\n", "", bridge, flags=re.M))
text = open(f"{src}/AudioManager.swift").read()

def block(start):
    i = text.index(start)
    j = text.index("{", text.index(")", i)); depth = 0
    while True:
        depth += {"{": 1, "}": -1}.get(text[j], 0)
        if depth == 0: return text[i:j + 1]
        j += 1

def line(start):
    i = text.index(start)
    return text[i:text.index("\n", i)]

parts = [block(s) for s in (
    "    private func startListeningIfStopped()", "    func selectSpeaker(", "    private func restartAudioPaths()",
    "    func toggleListening()", "    private func startListening()", "    private func startRX(", "    func recoverAudio(",
    "    private func ensureStereo()", "    func updateTXPath(", "    private func startTX()", "    func stopTXPath()", "    func beginTX()", "    func stopAll()")]
parts += [line(s) for s in ("    private let rx = AudioBridge(", "    private let tx = AudioBridge(", "    private let deviceLane",
                            "    private var keyed", "    private var rxStarts = 0", "    private var rxStarting:",
                            "    private var recoveringAudio", "    private var recovery = ", "    private var txStarting",
                            "    private var txArmed")]
code = "\n\n".join(parts).replace("private ", "")
code = code.replace('AudioBridge(label: "qsostudio.audio.rx")', 'AudioBridge(label: "rx", startTimeout: 0.6, retryDelays: [0.02, 0.02, 0.02])')
open(f"{dest}/Manager.swift", "w").write("""import Foundation
@MainActor
final class Manager {
    var radioIn: AudioDeviceID = 1, speakerOut: AudioDeviceID = 2, micIn: AudioDeviceID = 3, radioOut: AudioDeviceID = 4
    var outputs = [AudioDevice(id: 2), AudioDevice(id: 5)]
    var binaural = false
    var txOverUSB = true, listening = false, txReady = false, message: String?
    let levels = Levels(), analyzer = Analyzer()
    var wantedRadioIn: String?, wantedSpeaker: String?, waitingForRadio = false
    func outputUID(_ id: AudioDeviceID) -> String { "" }
    func reportMissingDevice() {}
    func saveSettings() {}
    func ensureMicPermission() async -> Bool { true }
    func useDevices(inputs: [AudioDevice], outputs: [AudioDevice]) {}
""" + code + "\n}\n")
