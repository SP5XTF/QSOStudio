#!/usr/bin/env bash
# Prawdziwy tor odsłuchu (AudioDenoiser, ReceiveFilters) z zamiennikiem Accelerate: run.sh <katalog roboczy>
set -u
HERE="$(cd "$(dirname "$0")" && pwd)"; S="$(cd "$HERE/../../../Sources" && pwd)"; Q="$S/QSOStudio"
W="$1"; mkdir -p "$W/inc" "$W/o" "$W/app"
printf 'module SpecBleach { umbrella "%s" export * }\nmodule RNNoise { header "%s" export * }\n' "$S/SpecBleach/include" "$S/RNNoise/include/rnnoise.h" > "$W/inc/module.modulemap"
export CC="$(command -v clang || command -v gcc)" W S
find "$S/SpecBleach" "$S/RNNoise/src" -name '*.c' -print0 | xargs -0 -P "$(nproc)" -I{} sh -c '"$CC" -w -std=gnu17 -O2 -fPIC -DSPECBLEACH_STATIC -DPFFFT_STATIC_DEFINE -I"$S/SpecBleach/include" -I"$S/SpecBleach/src" -I"$S/SpecBleach/pffft" -I"$S/RNNoise/include" -I"$S/RNNoise/src" -c "$1" -o "$W/o/$(basename "$1" .c).o"' _ {} 2>&1 | grep -E "error"
sed '/^import Accelerate/d' "$Q/AudioDenoiser.swift" > "$W/app/AudioDenoiser.swift"
sed '/^import Accelerate/d' "$Q/ReceiveFilters.swift" > "$W/app/ReceiveFilters.swift"
sed '/^import Accelerate/d' "$Q/Biquad.swift" > "$W/app/Biquad.swift"
sed '/^import Accelerate/d;/^import Combine/d;/^\/\/\/ Stan filtra odsłuchu/,$d' "$Q/ListeningFilters.swift" > "$W/app/ListeningFilters.swift"
swiftc -O -I "$W/inc" "$W"/app/*.swift "$HERE/Accelerate.swift" "$HERE/main.swift" "$W"/o/*.o -lm -o "$W/t" 2>&1 | grep -E "error"
timeout 120 "$W/t"
