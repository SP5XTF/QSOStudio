#!/usr/bin/env python3
"""Ograniczenia SwiftUI wykrywalne bez Maca: Table ma najwyżej 10 kolumn (TableColumnBuilder),
a jeden blok widoku (ViewBuilder) najwyżej 10 elementów - tu sprawdzamy kolumny tabel."""
import re, sys, os, glob
src = sys.argv[1] if len(sys.argv) > 1 else os.path.join(os.path.dirname(os.path.abspath(__file__)), '..', '..', 'Sources', 'QSOStudio')
bad = 0
for path in sorted(glob.glob(os.path.join(src, '*.swift'))):
    text = open(path, encoding='utf-8').read()
    for m in re.finditer(r'\bTable\(', text):
        i = text.find('{', m.end())
        if i < 0: continue
        # nawias zamykający wywołanie Table( … ) przed klamrą?
        depth, j, cols = 0, i, 0
        while j < len(text):
            c = text[j]
            if c == '{': depth += 1
            elif c == '}':
                depth -= 1
                if depth == 0: break
            elif depth == 1 and text.startswith('TableColumn(', j): cols += 1
            j += 1
        if cols > 10:
            line = text.count('\n', 0, m.start()) + 1
            print(f"  {os.path.basename(path)}:{line}: Table ma {cols} kolumn (SwiftUI: najwyżej 10)")
            bad += 1
print(f"  tabele: {'OK' if not bad else str(bad) + ' z błędem'}")
sys.exit(1 if bad else 0)
