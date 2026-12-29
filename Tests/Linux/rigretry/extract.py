"""Prawdziwe RigController i RigctldDriver z Sources/ do testu na Linuksie. Czas ponawiania skrócony 50 razy."""
import re, sys, os
src = os.path.join(os.path.dirname(os.path.abspath(__file__)), "../../../Sources/QSOStudio")
dest = sys.argv[1]
def block(text, pat):
    m = re.search(pat, text, re.M)
    if not m: sys.exit("brak: " + pat)
    i = text.index("{", m.start()); d = 0; j = i; s = False
    while True:
        c = text[j]
        if c == '"' and text[j - 1] != "\\": s = not s
        elif not s:
            if c == "{": d += 1
            elif c == "}":
                d -= 1
                if d == 0: break
        j += 1
    return text[m.start():j + 1]
def swap(text, a, b):
    if a not in text: sys.exit("brak: " + a)
    return text.replace(a, b)
rig = open(src + "/RigController.swift").read()
rig = swap(rig, "import SwiftUI\n", "")
rig = swap(rig, "nextAttempt = Date().addingTimeInterval(delay)", "nextAttempt = Date().addingTimeInterval(delay * 0.02)")
rig = swap(rig, "nanoseconds: 5_000_000_000", "nanoseconds: 100_000_000")
rig = swap(rig, "static func makeDriver(_ profile: RigProfile) -> RigDriver {",
           "static func makeDriver(_ profile: RigProfile) -> RigDriver {\n        if let make = testDriver { return make(profile) }")
rig = re.sub(r"        case \.(yaesu|yaesuBinary|hamlib|icom): return \w+\(profile: profile\)\n", "", rig)
rig = swap(rig, "case .kenwood, .elecraft: return KenwoodDriver(profile: profile)", "case .yaesu, .yaesuBinary, .hamlib, .icom, .kenwood, .elecraft: fatalError()")
open(dest + "/RigController.swift", "w").write(rig)
r = open(src + "/Rig.swift").read()
parts = [r"^enum RigMode\b", r"^enum RigVFO\b", r"^enum RigProtocol\b", r"^struct RigProfile\b", r"^struct RigReading\b",
         r"^enum RigCWKeyer\b", r"^@MainActor\nprotocol RigDriver\b", r"^enum SatLayout\b", r"^extension RigDriver\b", r"^@MainActor\nfinal class RigctldDriver\b"]
open(dest + "/Rig.swift", "w").write("import Foundation\n" + "\n".join(block(r, p) for p in parts) + "\n")
