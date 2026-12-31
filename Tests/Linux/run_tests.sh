#!/usr/bin/env bash
# Testy logiki QSO Studio na Linuksie (Swift 5.10, bez SwiftUI/AppKit): wycina prawdziwy kod z Sources/
# i kompiluje go z zamiennikami (CoreLocation, Combine, Network). Wymaga: swiftlang, python3,
# libhamlib-utils (rotctld) i libhamlib4. Uruchom: Tests/Linux/run_tests.sh
set -u
HERE="$(cd "$(dirname "$0")" && pwd)"; SRC="$HERE/../../Sources/QSOStudio"; W="$(mktemp -d)"; FAIL=0
step() { echo; echo "== $1"; }

step "Składnia wszystkich plików"
n=0; bad=0; for f in "$SRC"/*.swift; do n=$((n+1)); swiftc -frontend -parse "$f" >/dev/null 2>&1 || { echo "  błąd: $(basename "$f")"; bad=$((bad+1)); }; done
echo "  $n plików, błędów: $bad"; [ $bad -eq 0 ] || FAIL=1

step "Ograniczenia SwiftUI (kolumny tabel)"
python3 "$HERE/check_tables.py" || FAIL=1

step "Logika: prognoza, SOTA/WWFF, QO-100, WB DATV, ON4KST, rotor"
mkdir -p "$W/logic" && python3 "$HERE/logic/extract.py" "$W/logic" >/dev/null && cp "$HERE/logic/Shims.swift" "$HERE/logic/main.swift" "$W/logic/" \
  && swiftc -O "$W/logic"/*.swift -o "$W/logic/t" 2>&1 | grep -E "error" ; "$W/logic/t" || FAIL=1

step "Zawody: kalendarz (terminy 2026-2027), punktacja, Cabrillo"
mkdir -p "$W/contest" && cp "$SRC/Contest.swift" "$SRC/ContestCalendar.swift" "$HERE/contest/Shims.swift" "$HERE/contest/main.swift" "$W/contest/" \
  && sed '/^\/\/\/ Plik cty.dat programu/,$d' "$SRC/CTY.swift" > "$W/contest/CTY.swift" \
  && swiftc -O "$W/contest"/*.swift -o "$W/contest/t" 2>&1 | grep -E "error" ; "$W/contest/t" || FAIL=1

step "Filtr krajów FT8/FT4: reguły i sekwencer"
mkdir -p "$W/filter" && python3 "$HERE/filter/extract.py" "$W/filter" && cp "$HERE/filter/Shims.swift" "$HERE/filter/main.swift" "$W/filter/" \
  && swiftc "$W/filter"/*.swift -o "$W/filter/t" 2>&1 | grep -E "error" ; "$W/filter/t" || FAIL=1

step "JS8: dekoder, składanie wiadomości, odbiór w programie"
"$HERE/js8/run.sh" "$W/js8" || FAIL=1

step "Filtry odsłuchu: SNB, BIN, blokada szumów, NR4"
"$HERE/dsp/run.sh" "$W/dsp" || FAIL=1

step "Bandmapa pozioma: rozmieszczenie spotów"
mkdir -p "$W/bandmap" && cp "$SRC/BandmapLayout.swift" "$HERE/bandmap/main.swift" "$W/bandmap/" \
  && swiftc -O "$W/bandmap"/*.swift -o "$W/bandmap/t" 2>&1 | grep -E "error" ; "$W/bandmap/t" || FAIL=1

step "Motyw jasny i ciemny: wybór i czytelność kolorów"
mkdir -p "$W/theme" && cp "$SRC/ThemePalette.swift" "$HERE/theme/main.swift" "$W/theme/" \
  && swiftc "$W/theme"/*.swift -o "$W/theme/t" 2>&1 | grep -E "error" ; "$W/theme/t" || FAIL=1

step "Galeria SSTV: podpisy i kolejność obrazów"
mkdir -p "$W/gallery" && cp "$SRC/SSTVGallery.swift" "$HERE/gallery/main.swift" "$W/gallery/" \
  && swiftc "$W/gallery"/*.swift -o "$W/gallery/t" 2>&1 | grep -E "error" ; "$W/gallery/t" || FAIL=1

step "Napisy na obrazie SSTV i odpowiedź z miniaturką"
mkdir -p "$W/sstvoverlay" && python3 "$HERE/sstvoverlay/extract.py" "$W/sstvoverlay" && cp "$SRC/SSTVOverlay.swift" "$SRC/SSTVModes.swift" "$SRC/SSTVGallery.swift" "$HERE/sstvoverlay/Shims.swift" "$HERE/sstvoverlay/main.swift" "$W/sstvoverlay/" \
  && swiftc "$W/sstvoverlay"/*.swift -o "$W/sstvoverlay/t" 2>&1 | grep -E "error" ; "$W/sstvoverlay/t" || FAIL=1

step "Skop FT-710: skala w CENTER, CURSOR i FIX"
mkdir -p "$W/scope" && cp "$SRC/FT710ScopeFrame.swift" "$HERE/scope/main.swift" "$W/scope/" \
  && swiftc "$W/scope"/*.swift -o "$W/scope/t" 2>&1 | grep -E "error" ; "$W/scope/t" || FAIL=1

step "Dźwięk do radia: poziom na żywo, przerwy i wznowienie, tryby SSTV"
mkdir -p "$W/txaudio" && python3 "$HERE/txaudio/extract.py" "$W/txaudio" && cp "$SRC/AppLog.swift" "$SRC/TXAudioMonitor.swift" "$HERE/txaudio/Shims.swift" "$HERE/txaudio/main.swift" "$W/txaudio/" \
  && swiftc "$W/txaudio"/*.swift -o "$W/txaudio/t" 2>&1 | grep -E "error" ; timeout 60 "$W/txaudio/t" || FAIL=1

step "Dźwięk z radia: przerwy między próbami i uśpienie Maca"
mkdir -p "$W/audiorecovery" && cp "$SRC/AudioRecoveryPolicy.swift" "$HERE/audiorecovery/main.swift" "$W/audiorecovery/" \
  && swiftc "$W/audiorecovery"/*.swift -o "$W/audiorecovery/t" 2>&1 | grep -E "error" ; "$W/audiorecovery/t" || FAIL=1

step "Dźwięk: uruchamianie poza wątkiem głównym"
mkdir -p "$W/audiostart" && python3 "$HERE/audiostart/extract.py" "$W/audiostart" && cp "$SRC/AppLog.swift" "$SRC/AudioLane.swift" "$SRC/AudioRecoveryPolicy.swift" "$HERE/audiostart/Shims.swift" "$HERE/audiostart/main.swift" "$W/audiostart/" \
  && swiftc "$W/audiostart"/*.swift -o "$W/audiostart/t" 2>&1 | grep -E "error:" ; timeout 60 "$W/audiostart/t" || FAIL=1

step "Ustawienia audio osobno dla każdego radia"
mkdir -p "$W/rigaudio" && python3 "$HERE/rigaudio/extract.py" "$W/rigaudio" && cp "$HERE/rigaudio/Shims.swift" "$HERE/rigaudio/main.swift" "$W/rigaudio/" \
  && swiftc "$W/rigaudio"/*.swift -o "$W/rigaudio/t" 2>&1 | grep -E "error" ; timeout 60 "$W/rigaudio/t" || FAIL=1

step "Tabela dziennika: kiedy budować od nowa"
mkdir -p "$W/logtable" && cp "$SRC/LogTableRebuild.swift" "$HERE/logtable/main.swift" "$W/logtable/" \
  && swiftc "$W/logtable"/*.swift -o "$W/logtable/t" 2>&1 | grep -E "error" ; "$W/logtable/t" || FAIL=1

step "Mapa „Jak mnie słychać”: stała kolejność i podmiana tylko zmian"
mkdir -p "$W/heard" && python3 "$HERE/heard/extract.py" "$W/heard" && cp "$HERE/heard/Shims.swift" "$HERE/heard/main.swift" "$W/heard/" \
  && swiftc "$W/heard"/*.swift -o "$W/heard/t" 2>&1 | grep -E "error" ; "$W/heard/t" || FAIL=1

step "Położenie stacji: lokator, miejscowość, środek kraju"
mkdir -p "$W/position" && python3 "$HERE/position/extract.py" "$W/position" && cp "$HERE/position/Shims.swift" "$HERE/position/main.swift" "$W/position/" \
  && swiftc "$W/position"/*.swift -o "$W/position/t" 2>&1 | grep -E "error" ; "$W/position/t" || FAIL=1

step "Rotor: prawdziwy rotctld i libhamlib (wirtualny rotor)"
mkdir -p "$W/rot" && python3 - "$SRC" "$W/rot" <<'PY'
import re,sys,os
sys.path.insert(0, os.path.join(os.path.dirname(os.path.abspath(sys.argv[0])) if sys.argv[0] else '.', ''))
src,dest=sys.argv[1],sys.argv[2]
def block(text, pat):
    m=re.search(pat,text,re.M); i=text.index('{',m.start()); d=0; j=i; s=False
    while True:
        c=text[j]
        if c=='"' and text[j-1]!='\\': s=not s
        elif not s:
            if c=='{': d+=1
            elif c=='}':
                d-=1
                if d==0: break
        j+=1
    return text[m.start():j+1]
rot=open(src+'/Rotator.swift').read()
code="import Foundation\nimport Glibc\n"+block(rot,r'^protocol RotorBackend')+"\n"+block(rot,r'^final class RotctldBackend')+"\n"+block(rot,r'^final class HamlibRotorBackend')+"\n"
code=code.replace("Darwin.","Glibc.").replace("hints.ai_socktype = SOCK_STREAM","hints.ai_socktype = Int32(SOCK_STREAM.rawValue)").replace("hints.ai_protocol = IPPROTO_TCP","hints.ai_protocol = Int32(IPPROTO_TCP)")
code=re.sub(r"\n\s*var one: Int32 = 1\n\s*setsockopt\(fd, SOL_SOCKET, SO_NOSIGPIPE[^\n]*\n","\n",code)
code=code.replace("Glibc.send(socket, $0.baseAddress, $0.count, 0)","Glibc.send(socket, $0.baseAddress, $0.count, Int32(MSG_NOSIGNAL))")
open(dest+'/Rot.swift','w').write(code)
h=open(src+'/Hamlib.swift').read()
lets="\n".join(l for l in h.split('\n') if re.match(r'\s*let rot\w+: ',l))
syms=[]; lines=h.split('\n')
for i,l in enumerate(lines):
    if re.match(r'\s*rot\w+ = sym\(',l):
        syms.append(l)
        if not l.rstrip().endswith(')'): syms.append(lines[i+1])
lib='''import Foundation
import Glibc
func L(_ key: String, _ args: Any...) -> String {
    var s = key
    for (i, a) in args.enumerated() { s = s.replacingOccurrences(of: "{\\\\(i + 1)}", with: "\\\\(a)") }
    return s
}
final class HamlibLibrary {
    typealias RigPtr = OpaquePointer
    static let shared: HamlibLibrary? = HamlibLibrary()
    let rigError: @convention(c) (Int32) -> UnsafePointer<CChar>?
'''+lets+'''
    init?() {
        guard let h = dlopen("libhamlib.so.4", RTLD_NOW) else { return nil }
        func sym<T>(_ name: String, _ t: T.Type) -> T? { dlsym(h, name).map { unsafeBitCast($0, to: t) } }
        guard let e = sym("rigerror", (@convention(c) (Int32) -> UnsafePointer<CChar>?).self) else { return nil }
        rigError = e
'''+"\n".join(syms)+'''
        if let dbg = sym("rig_set_debug", (@convention(c) (Int32) -> Void).self) { dbg(1) }
        if let loadRot = sym("rot_load_all_backends", (@convention(c) () -> Int32).self) { _ = loadRot() }
    }
}
'''
open(dest+'/Lib.swift','w').write(lib.replace('\\\\(','\\('))
PY
cp "$HERE/rotator/main.swift" "$W/rot/" && swiftc "$W/rot"/*.swift -o "$W/rot/t" 2>&1 | grep -E "error"
( rotctld -m 1 -t 45339 >/dev/null 2>&1 & ); sleep 1; "$W/rot/t" 45339 || FAIL=1; pkill -f "rotctld -m 1 -t 45339"

step "Czat ON4KST: prawdziwa klasa KSTChat i podstawiony serwer"
mkdir -p "$W/kst" && sed -e '/^import Network/d' -e '/^import CoreLocation/d' -e 's/static let port: UInt16 = 23000/static let port: UInt16 = 23999/' "$SRC/KSTChat.swift" > "$W/kst/KSTChat.swift" \
  && sed '/^import CoreLocation/d' "$SRC/Geo.swift" > "$W/kst/Geo.swift" && cp "$SRC/AppLog.swift" "$HERE/kst/Shims.swift" "$HERE/kst/main.swift" "$W/kst/" \
  && swiftc "$W/kst"/*.swift -o "$W/kst/t" 2>&1 | grep -E "error"
( python3 "$HERE/kst/server.py" 23999 >/dev/null 2>&1 & ); sleep 0.5; timeout 90 "$W/kst/t" > "$W/kst/out.txt"; RC=$?; grep "✗" "$W/kst/out.txt"; tail -1 "$W/kst/out.txt"; [ $RC -eq 0 ] || FAIL=1; pkill -f "kst/server.py 23999"

step "Dziennik programu: maskowanie haseł, rotacja, wiele wątków"
mkdir -p "$W/log" && cp "$SRC/AppLog.swift" "$HERE/applog/main.swift" "$W/log/" && swiftc "$W/log"/*.swift -o "$W/log/t" 2>&1 | grep -E "error"; "$W/log/t" || FAIL=1

step "Pęk kluczy: wspólny wpis, przenoszenie, odmowy i przerwania"
mkdir -p "$W/keychain" && cp "$SRC/AppLog.swift" "$SRC/KeychainVault.swift" "$HERE/keychain/main.swift" "$W/keychain/" \
  && swiftc "$W/keychain"/*.swift -o "$W/keychain/t" 2>&1 | grep -E "error" ; "$W/keychain/t" || FAIL=1

step "Strażnik zawieszeń i ponawianie radia w tle"
mkdir -p "$W/hang" && cp "$SRC/AppLog.swift" "$SRC/HangWatchdog.swift" "$HERE/hang/main.swift" "$W/hang/" && python3 - "$SRC/RigController.swift" "$W/hang/Rig.swift" <<'PY'
import re,sys
t=open(sys.argv[1]).read()
m=re.search(r"nonisolated static func standbyRetryDelay[^{]*\{",t); i=m.end()-1; d=0; j=i
while True:
    if t[j]=='{': d+=1
    elif t[j]=='}':
        d-=1
        if d==0: break
    j+=1
open(sys.argv[2],'w').write("import Foundation\nenum RigController {\n    "+t[m.start():j+1].replace("nonisolated ","")+"\n}\n")
PY
swiftc "$W/hang"/*.swift -o "$W/hang/t" 2>&1 | grep -E "error"; "$W/hang/t" || FAIL=1

step "Łączenie z radiem: wyłączone radio, odstępy prób, powrót radia"
mkdir -p "$W/rigretry" && python3 "$HERE/rigretry/extract.py" "$W/rigretry" && cp "$SRC/AppLog.swift" "$SRC/TXLock.swift" "$SRC/RigFilter.swift" "$HERE/rigretry/Shims.swift" "$HERE/rigretry/main.swift" "$W/rigretry/" \
  && { printf 'import Foundation\nimport Glibc\n'; sed -n '/^func L(/,/^}/p;/^\/\/ MARK: Zamiennik Network/,$p' "$HERE/kst/Shims.swift" \
       | sed 's/case setup, ready, failed/case setup, ready, waiting(NWError), failed/;s/@escaping @Sendable (Data/@escaping (Data/'; } > "$W/rigretry/Common.swift" \
  && swiftc "$W/rigretry"/*.swift -o "$W/rigretry/t" 2>&1 | grep -E "error:" ; timeout 60 "$W/rigretry/t" || FAIL=1

step "FT-710: WIDTH i SHIFT (prawdziwy sterownik i RigController, podstawione radio)"
mkdir -p "$W/rigfilter" && python3 "$HERE/rigfilter/extract.py" "$W/rigfilter" && cp "$SRC/AppLog.swift" "$SRC/TXLock.swift" "$SRC/RigFilter.swift" "$HERE/rigfilter/Shims.swift" "$HERE/rigfilter/main.swift" "$W/rigfilter/" \
  && swiftc "$W/rigfilter"/*.swift -o "$W/rigfilter/t" 2>&1 | grep -E "error:" ; timeout 60 "$W/rigfilter/t" || FAIL=1

step "CW: sprawdzenie i poprawienie ustawień radia, zgoda na nadawanie"
mkdir -p "$W/cwkeying" && sed -e '/^import AppKit/d' -e '/^import CoreAudio/d' "$SRC/CWManager.swift" > "$W/cwkeying/CWManager.swift" \
  && cp "$SRC/TXLock.swift" "$HERE/cwkeying/Shims.swift" "$HERE/cwkeying/main.swift" "$W/cwkeying/" \
  && swiftc "$W/cwkeying"/*.swift -o "$W/cwkeying/t" 2>&1 | grep -E "error:" ; timeout 60 "$W/cwkeying/t" || FAIL=1

step "Druk QSL: grupowanie łączności"
mkdir -p "$W/qsl" && python3 - "$SRC" "$W/qsl" <<'PY'
import re,sys
src,dest=sys.argv[1],sys.argv[2]
def block(text, pat):
    m=re.search(pat,text,re.M); i=text.index('{',m.start()); d=0; j=i; s=False
    while True:
        c=text[j]
        if c=='"' and text[j-1]!='\\': s=not s
        elif not s:
            if c=='{': d+=1
            elif c=='}':
                d-=1
                if d==0: break
        j+=1
    return text[m.start():j+1]
q=open(src+'/QSLPrint.swift').read()
items=block(q,r'^\s*func items\(in logbook: LogbookStore\)').replace('func items(in logbook: LogbookStore) -> [Item]','func items(_ all: [QSO]) -> [Item]').replace('candidates(in: logbook)','all')
open(dest+'/Model.swift','w').write('''import Foundation
struct QSO: Identifiable { let id = UUID(); var call: String; var country: String; var start: Date; var extra: [String: String] = [:] }
final class Model {
    var maxPerItem = 4
    var sortByCountry = true
    var excluded: Set<UUID> = []
'''+block(q,r'^\s*struct Item: Identifiable')+"\n"+items+"\n}\n")
PY
cp "$HERE/qsl/main.swift" "$W/qsl/" && swiftc "$W/qsl"/*.swift -o "$W/qsl/t" 2>&1 | grep -E "error"; "$W/qsl/t" || FAIL=1

rm -rf "$W"
echo; [ $FAIL -eq 0 ] && echo "WSZYSTKIE TESTY OK" || echo "SĄ BŁĘDY"
exit $FAIL
