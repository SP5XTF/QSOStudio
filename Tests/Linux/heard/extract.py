"""Wycina z Sources/ prawdziwy kod mapy „Jak mnie słychać”: HeardReport, latestPerReceiver, HeardMapPoints."""
import os, sys
sys.path.insert(0, os.path.join(os.path.dirname(os.path.abspath(__file__)), '..', 'logic'))
from extract import SRC, block, strip_imports
dest = sys.argv[1]
def save(name, text): open(os.path.join(dest, name), 'w').write("import Foundation\n" + text)
heard = open(SRC + 'HeardMe.swift').read()
save('Geo.swift', strip_imports(open(SRC + 'Geo.swift').read()))
save('Points.swift', strip_imports(open(SRC + 'HeardMapPoints.swift').read()))
save('Heard.swift', block(heard, r'^struct HeardReport') + "\nenum HeardMeService {\n"
     + block(heard, r'^\s*static func latestPerReceiver') + "\n}\n")
