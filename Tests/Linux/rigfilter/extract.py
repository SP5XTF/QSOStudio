"""Prawdziwe RigController i YaesuDriver z Sources/ do testu z podstawionym FT-710."""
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
rig = open(src + "/RigController.swift").read().replace("import SwiftUI\n", "")
rig, n = re.subn(r"        case \.(yaesuBinary|hamlib|icom|rigctld): return \w+\(profile: profile\)\n", "", rig)
if n != 4: sys.exit("brak: sterowniki w makeDriver")
a = "case .kenwood, .elecraft: return KenwoodDriver(profile: profile)"
if a not in rig: sys.exit("brak: " + a)
rig = rig.replace(a, "default: fatalError()")
open(dest + "/RigController.swift", "w").write(rig)
r = open(src + "/Rig.swift").read()
parts = [r"^enum RigMode\b", r"^enum RigVFO\b", r"^enum RigProtocol\b", r"^struct RigProfile\b", r"^struct RigReading\b",
         r"^enum RigCWKeyer\b", r"^@MainActor\nprotocol RigDriver\b", r"^enum SatLayout\b", r"^enum CTCSS\b", r"^extension RigDriver\b",
         r"^@MainActor\nclass SerialRigDriver\b", r"^@MainActor\nclass SemicolonRigDriver\b", r"^@MainActor\nfinal class YaesuDriver\b"]
open(dest + "/Rig.swift", "w").write("import Foundation\n" + "\n".join(block(r, p) for p in parts) + "\n")
open(dest + "/Meters.swift", "w").write("import Foundation\n" + block(open(src + "/Meters.swift").read(), r"^enum MeterCalibration\b") + "\n")
