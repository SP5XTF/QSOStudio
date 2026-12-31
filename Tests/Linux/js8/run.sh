#!/usr/bin/env bash
# Buduje moduł C JS8 z Sources/ i oba testy JS8: run.sh <katalog roboczy>
set -u
HERE="$(cd "$(dirname "$0")" && pwd)"; S="$HERE/../../../Sources"; Q="$S/QSOStudio"; APP="$HERE/../js8app"
W="$1"; mkdir -p "$W/inc" "$W/app"
cp "$HERE/module.modulemap" "$S/JS8/include/js8.h" "$W/inc/"
CC="$(command -v clang || command -v gcc)"
for f in "$S"/JS8/src/*.c "$S"/FTX/src/fft/kiss_fft.c "$S"/FTX/src/fft/kiss_fftr.c; do
  "$CC" -O2 -fPIC -I"$S/JS8/include" -I"$S/JS8/src" -I"$S/FTX/src" -c "$f" -o "$W/$(basename "$f" .c).o" &
done; wait
for f in JS8Manager JS8Receiver; do sed -E '/^import (AppKit|Combine|CoreLocation)$/d' "$Q/$f.swift" > "$W/app/$f.swift"; done
sed '/^import CoreLocation/d' "$Q/Geo.swift" > "$W/app/Geo.swift"
swiftc -O -I "$W/inc" "$Q/JS8Messages.swift" "$Q/JS8Decoder.swift" "$HERE/main.swift" "$W"/*.o -lm -o "$W/t1" 2>&1 | grep -E "error:|warning:" &
swiftc -O -I "$W/inc" "$Q/JS8Messages.swift" "$Q/JS8Decoder.swift" "$W"/app/*.swift "$APP/Shims.swift" "$APP/main.swift" "$W"/*.o -lm -o "$W/t2" 2>&1 | grep -E "error:|warning:" &
wait
RC=0
timeout 120 "$W/t1" "$HERE" & A=$!; timeout 60 "$W/t2" & B=$!
wait $A || RC=1; wait $B || RC=1
exit $RC
