"""Wycina z programu prawdziwy sekwencer FT8 (call, sequence, respond, prepareTX) i filtr krajów do testu na Linuksie."""
import os, sys
sys.dont_write_bytecode = True
sys.path.insert(0, os.path.join(os.path.dirname(os.path.abspath(__file__)), '..', 'logic'))
from extract import block, SRC
dest = sys.argv[1]
read = lambda n: open(SRC + n, encoding='utf-8').read()
manager, transmit = read('FT8Manager.swift'), read('FT8Transmit.swift')
filt = read('CountryFilter.swift')
open(dest + '/CountryFilter.swift', 'w').write(filt.split('/// Filtr krajów w programie')[0])
open(dest + '/CTY.swift', 'w').write(read('CTY.swift').split('/// Plik cty.dat programu')[0])
blocks = [block(manager, p) for p in (r'^struct FTMessageInfo', r'^struct FTDecode', r'^enum FTCallerPreference')]
methods = [block(transmit, p) for p in (
    r'^\s*func call\(_ decode', r'^\s*static func filterMessage', r'^\s*func sequence\(after', r'^\s*func respond\(to',
    r'^\s*private func houndSequence', r'^\s*private func startQSO', r'^\s*private func prepareTX', r'^\s*static func isReport', r'^\s*static func isEvenSlot',
    r'^\s*static func distanceStation')]
methods.append(block(manager, r'^\s*private static func isFiltered').replace('private ', ''))
open(dest + '/Sequencer.swift', 'w').write(
    'import Foundation\n' + '\n'.join(blocks) + '\nextension FT8Manager {\n'
    + '\n'.join(methods).replace('private func prepareTX', 'func prepareTX') + '\n}\n')
