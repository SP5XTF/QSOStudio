"""Wycina z SSTVManager.swift obraz do nadania, napisy i odpowiedź; bez zapisu plików, okna wyboru i nadawania."""
import os, re, sys

src = os.path.join(os.path.dirname(os.path.abspath(__file__)), "../../../Sources/QSOStudio")
text = open(os.path.join(src, "SSTVManager.swift"), encoding="utf-8").read()


def cut(text, start, end):
    i = text.index(start)
    return text[:i] + text[text.index(end, i):]


text = cut(text, "    func saveCurrent()", "    // MARK: - Obraz do nadania")
text = cut(text, "    func chooseImage()", "    // MARK: - Odpowiedź")
text = cut(text, "    func transmit(armed: Bool)", "    func stopTX()")
text = re.sub(r"^import (AppKit|AVFoundation|ImageIO|UniformTypeIdentifiers)\n", "", text, flags=re.M)
# testy podstawiają obrazy wprost
text = text.replace("private var txSource", "var txSource").replace("private(set) var rxImage", "var rxImage")
text = text.replace("private(set) var receiving", "var receiving").replace("private var txFrame", "var txFrame")
text = text.replace("            if autoSave { save(image, mode: mode) }\n", "")
text = text.replace("        loadGallery()\n        if txSource == nil { useTestPattern() }\n", "")
colors = open(os.path.join(src, "SSTVOverlayView.swift"), encoding="utf-8").read()
colors = colors[colors.index("extension SSTVOverlayStyle {"):]
dest = sys.argv[1]
open(os.path.join(dest, "Manager.swift"), "w", encoding="utf-8").write(text)
open(os.path.join(dest, "Colors.swift"), "w", encoding="utf-8").write("import Foundation\n" + colors)
