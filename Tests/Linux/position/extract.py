"""Wycina z Sources/ prawdziwy kod położenia stacji: StationPosition, QRZRecord, parser XML i CallLookup."""
import os, re, sys
sys.path.insert(0, os.path.join(os.path.dirname(os.path.abspath(__file__)), '..', 'logic'))
from extract import SRC, block, strip_imports
dest = sys.argv[1]
def save(name, text): open(os.path.join(dest, name), 'w').write("import Foundation\n" + text)
qrz = open(SRC + 'QRZClient.swift').read()
save('Position.swift', block(open(SRC + 'StationPosition.swift').read(), r'^struct StationPosition'))
save('Geo.swift', strip_imports(open(SRC + 'Geo.swift').read()))
save('Lookup.swift', "import FoundationXML\n" + block(qrz, r'^struct QRZRecord') + "\n"
     + block(qrz, r'^final class QRZXMLParser') + "\n@MainActor\n" + block(qrz, r'^final class CallLookup'))
cty = re.sub(r'^/// Plik cty\.dat programu.*', '', open(SRC + 'CTY.swift').read(), flags=re.M | re.S)
save('CTY.swift', cty + "\n@MainActor\n" + block(open(SRC + 'CTY.swift').read(), r'^enum OperatingLocation'))
