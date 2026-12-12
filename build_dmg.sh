#!/bin/bash
# Skrót: buduje „QSO Studio.app” i obraz build/QSO-Studio-<wersja>.dmg (to samo co ./build_app.sh --dmg).
# Dodatkowe opcje przechodzą dalej, np.:  ./build_dmg.sh --install
# Podpis Developer ID i notaryzacja:  SIGN_ID="Developer ID Application: … (TEAMID)" NOTARY_PROFILE=… ./build_dmg.sh
set -euo pipefail
cd "$(dirname "$0")"
exec ./build_app.sh --dmg "$@"
