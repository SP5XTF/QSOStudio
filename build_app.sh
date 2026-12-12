#!/bin/bash
# Buduje samodzielną aplikację „QSO Studio.app” (działa bez Xcode).
# Do kompilacji potrzebny jest kompilator Swift: Xcode albo „Command Line Tools” (xcode-select --install).
#
# Tylko Apple Silicon (arm64) - Maki z procesorem Intel nie są obsługiwane.
#
# Użycie:   ./build_app.sh               -> build/QSO Studio.app
#           ./build_app.sh --install     -> dodatkowo kopiuje do /Applications
#           ./build_app.sh --dmg         -> dodatkowo build/QSO-Studio-<wersja>.dmg (obraz do rozesłania)
#           SKIP_HAMLIB=1 ./build_app.sh -> bez wbudowanego Hamlib (radia z listy działają, „Hamlib wbudowany” - nie)
#
# Podpis: domyślnie ad-hoc (aplikacja działa na tym Macu; na innych - prawy przycisk → Otwórz).
#           SIGN_ID="Developer ID Application: Imię Nazwisko (TEAMID)" ./build_app.sh --dmg
#               -> podpis Developer ID z hardened runtime (wymagany do notaryzacji)
#           NOTARY_PROFILE=qsostudio SIGN_ID="..." ./build_app.sh --dmg
#               -> dodatkowo notaryzacja DMG w Apple i „zszycie” biletu (profil z: xcrun notarytool store-credentials)
set -euo pipefail
cd "$(dirname "$0")"

APP_NAME="QSOStudio"                 # plik wykonywalny (produkt Swift)
DISPLAY_NAME="QSO Studio"
BUNDLE_ID="com.qsostudio.app"
VERSION=$(grep -o 'programVersion = "[^"]*"' Sources/QSOStudio/ADIF.swift | cut -d'"' -f2)
BUILD_NUMBER=$(date +%Y%m%d%H%M)

INSTALL=0
DMG=0
SIGN_ID="${SIGN_ID:--}"
ARCH_FLAGS=(--arch arm64)
for arg in "$@"; do
    case "${arg}" in
        --install) INSTALL=1 ;;
        --universal) echo "QSO Studio budujemy tylko dla Apple Silicon (arm64) - opcja --universal została usunięta." >&2; exit 1 ;;
        --dmg) DMG=1 ;;
        *) echo "Nieznana opcja: ${arg}" >&2; exit 1 ;;
    esac
done

command -v swift >/dev/null 2>&1 || { echo "Brak kompilatora Swift. Zainstaluj Xcode albo: xcode-select --install" >&2; exit 1; }

# Powtórzony klucz w słowniku tłumaczeń kompiluje się, ale wywraca program przy starcie - sprawdzamy wcześniej.
for f in Sources/QSOStudio/EnglishStrings.swift Sources/QSOStudio/EnglishStringsQSOStudio.swift; do
    # LC_ALL=C: porównanie bajtów - w polskim/UTF-8 locale grep w macOS gubił „…” i zgłaszał fałszywe powtórzenia
    dups=$(LC_ALL=C grep -oE '^[[:space:]]*"([^"\\]|\\.)*"[[:space:]]*:' "$f" | LC_ALL=C sed -E 's/^[[:space:]]*//; s/[[:space:]]*:$//' | LC_ALL=C sort | LC_ALL=C uniq -d)
    if [ -n "$dups" ]; then
        echo "BŁĄD: powtórzone klucze w $f:" >&2
        echo "$dups" >&2
        exit 1
    fi
done

# Hamlib (LGPL 2.1) - biblioteka dołączana do aplikacji (sterownik „Hamlib wbudowany”, 300+ radiostacji).
# Pierwsze budowanie pobiera źródła Hamlib i kompiluje je (kilka minut); potem jest w vendor/hamlib.
if [ "${SKIP_HAMLIB:-0}" != "1" ]; then
    bash scripts/build_hamlib.sh || echo "UWAGA: nie udało się zbudować Hamlib - aplikacja będzie bez wbudowanego Hamlib."
fi

echo "==> Kompilacja (Release, wersja ${VERSION})..."
swift build -c release ${ARCH_FLAGS[@]+"${ARCH_FLAGS[@]}"}
BIN_DIR=$(swift build -c release ${ARCH_FLAGS[@]+"${ARCH_FLAGS[@]}"} --show-bin-path)

APP="build/${DISPLAY_NAME}.app"
echo "==> Składanie ${APP}..."
rm -rf "${APP}"
mkdir -p "${APP}/Contents/MacOS" "${APP}/Contents/Resources"
cp "${BIN_DIR}/${APP_NAME}" "${APP}/Contents/MacOS/${APP_NAME}"
cp Design/AppIcon.icns "${APP}/Contents/Resources/AppIcon.icns"
# Ikona dla macOS 26 (Tahoe): format Icon Composer (Design/AppIcon.icon) skompilowany do Assets.car.
# Bez niego Tahoe wkłada starą ikonę .icns do szarej ramki i ją pomniejsza. Wymaga Xcode 26 (actool);
# starsze Xcode - zostaje sama ikona .icns (macOS 13-15 wygląda tak samo).
ICON_NAME_KEY=""
ICON_OUT="build/icon"
rm -rf "${ICON_OUT}"; mkdir -p "${ICON_OUT}"
if [ -d Design/AppIcon.icon ] && xcrun --find actool >/dev/null 2>&1 \
   && xcrun actool Design/AppIcon.icon --compile "${ICON_OUT}" --platform macosx --minimum-deployment-target 13.0 \
        --app-icon AppIcon --output-partial-info-plist "${ICON_OUT}/partial.plist" \
        --output-format human-readable-text --errors >"${ICON_OUT}/actool.log" 2>&1 \
   && [ -f "${ICON_OUT}/Assets.car" ]; then
    cp "${ICON_OUT}/Assets.car" "${APP}/Contents/Resources/Assets.car"
    ICON_NAME_KEY="<key>CFBundleIconName</key><string>AppIcon</string>"
    echo "Ikona: Assets.car (Icon Composer, macOS 26) + AppIcon.icns"
else
    echo "Ikona: tylko AppIcon.icns (do ikony w stylu macOS 26 potrzebny Xcode 26 - szczegóły: ${ICON_OUT}/actool.log)"
fi
# Hamlib: biblioteka w Frameworks (wczytywana przez dlopen), licencja i źródła w Resources/Hamlib
if [ "${SKIP_HAMLIB:-0}" != "1" ] && [ -f vendor/hamlib/lib/libhamlib.4.dylib ]; then
    mkdir -p "${APP}/Contents/Frameworks" "${APP}/Contents/Resources/Hamlib"
    cp vendor/hamlib/lib/libhamlib.4.dylib "${APP}/Contents/Frameworks/"
    cp vendor/hamlib/COPYING.LIB vendor/hamlib/SOURCE.txt "${APP}/Contents/Resources/Hamlib/"
    if [[ "${SIGN_ID}" == "-" ]]; then
        codesign --force --sign - "${APP}/Contents/Frameworks/libhamlib.4.dylib"
    else
        codesign --force --timestamp --options runtime --sign "${SIGN_ID}" "${APP}/Contents/Frameworks/libhamlib.4.dylib"
    fi
    echo "Dołączono Hamlib $(cat vendor/hamlib/VERSION)"
fi
# Biblioteki FTDI (skop RF FT-710 przez układ FT4222) wbudowane w aplikację - użytkownik nie instaluje niczego
# sam (jak w FT710Control). Źródło: biblioteki zainstalowane na Macu, na którym budujesz (domyślnie
# /usr/local/lib; inny katalog: FTDI_LIB_DIR=...). Licencja FTDI: tylko z oryginalnymi układami FTDI
# (FT-710 ma FT4222); pełny tekst licencji trafia obok bibliotek i do DMG. SKIP_FTDI=1 - bez bibliotek.
FTDI_DIR="${FTDI_LIB_DIR:-/usr/local/lib}"
FW="${APP}/Contents/Frameworks"
newest() { ls "${FTDI_DIR}"/"$1".*dylib 2>/dev/null | sort -V | tail -1; }
FT4222_SRC=$(newest libft4222)
FTD2XX_SRC=$(newest libftd2xx)
# warunek zgody FTDI: pełny tekst licencji razem z bibliotekami - bez niego biblioteki NIE są dołączane
FTDI_LICENCE="Design/FTDI/FTDI-Driver-Licence.txt"
if [[ ! -s "${FTDI_LICENCE}" ]]; then
    echo "UWAGA: brak ${FTDI_LICENCE} (pełny tekst licencji FTDI) - biblioteki FTDI NIE zostaną dołączone." >&2
    FT4222_SRC=""
fi
[[ "${SKIP_FTDI:-0}" == "1" ]] && FT4222_SRC=""
if [[ -n "${FT4222_SRC}" && -n "${FTD2XX_SRC}" ]]; then
    echo "==> Biblioteki FTDI do aplikacji: $(basename "$(readlink -f "${FT4222_SRC}")"), $(basename "$(readlink -f "${FTD2XX_SRC}")")"
    mkdir -p "${FW}"
    cp -L "${FT4222_SRC}" "${FW}/libft4222.dylib"
    cp -L "${FTD2XX_SRC}" "${FW}/libftd2xx.dylib"
    chmod u+w "${FW}/libft4222.dylib" "${FW}/libftd2xx.dylib"
    install_name_tool -id @rpath/libft4222.dylib "${FW}/libft4222.dylib" 2>/dev/null
    install_name_tool -id @rpath/libftd2xx.dylib "${FW}/libftd2xx.dylib" 2>/dev/null
    # libft4222 wskazuje libftd2xx pełną ścieżką (np. /usr/local/lib/...) - na kopię obok siebie w aplikacji
    OLD_D2XX=$(otool -L "${FW}/libft4222.dylib" | awk '/libftd2xx/ {print $1; exit}')
    if [[ -n "${OLD_D2XX}" ]]; then
        install_name_tool -change "${OLD_D2XX}" @loader_path/libftd2xx.dylib "${FW}/libft4222.dylib" 2>/dev/null
    fi
    cp "${FTDI_LICENCE}" "${FW}/FTDI-Driver-Licence.txt"          # licencja obok sterownika (warunek FTDI)
    xattr -cr "${FW}"
    if [[ "${SIGN_ID}" == "-" ]]; then
        codesign --force --sign - "${FW}/libftd2xx.dylib" "${FW}/libft4222.dylib"
    else
        codesign --force --timestamp --options runtime --sign "${SIGN_ID}" "${FW}/libftd2xx.dylib" "${FW}/libft4222.dylib"
    fi
    echo "    zależność libft4222 -> $(otool -L "${FW}/libft4222.dylib" | awk '/libftd2xx/ {print $1; exit}')"
else
    echo "UWAGA: brak bibliotek FTDI w ${FTDI_DIR} - aplikacja BEZ nich (skop FT-710 wymaga wtedy instalacji przez użytkownika)" >&2
fi
for lang in en pl; do
    mkdir -p "${APP}/Contents/Resources/${lang}.lproj"
    printf '/* QSO Studio */\n' > "${APP}/Contents/Resources/${lang}.lproj/InfoPlist.strings"
done

cat > "${APP}/Contents/Info.plist" <<PLIST
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0">
<dict>
    <key>CFBundleDevelopmentRegion</key><string>en</string>
    <key>CFBundleLocalizations</key><array><string>en</string><string>pl</string></array>
    <key>CFBundleExecutable</key><string>${APP_NAME}</string>
    <key>CFBundleIdentifier</key><string>${BUNDLE_ID}</string>
    <key>CFBundleName</key><string>${DISPLAY_NAME}</string>
    <key>CFBundleDisplayName</key><string>${DISPLAY_NAME}</string>
    <key>CFBundleIconFile</key><string>AppIcon</string>
    ${ICON_NAME_KEY}
    <key>CFBundlePackageType</key><string>APPL</string>
    <key>CFBundleShortVersionString</key><string>${VERSION%%-*}</string>
    <key>CFBundleVersion</key><string>${BUILD_NUMBER}</string>
    <key>LSMinimumSystemVersion</key><string>13.0</string>
    <key>LSArchitecturePriority</key><array><string>arm64</string></array>
    <key>LSApplicationCategoryType</key><string>public.app-category.utilities</string>
    <key>NSPrincipalClass</key><string>NSApplication</string>
    <key>NSHighResolutionCapable</key><true/>
    <key>NSMicrophoneUsageDescription</key>
    <string>QSO Studio odczytuje dźwięk z radia (USB) do odsłuchu, widma, FT8, CW, RTTY, PSK i SSTV oraz nadaje dźwięk przez USB.</string>
    <key>NSLocalNetworkUsageDescription</key>
    <string>QSO Studio łączy się z Hamlib rigctld i odbiera łączności z WSJT-X / JTDX w sieci lokalnej.</string>
</dict>
</plist>
PLIST

if [[ "${SIGN_ID}" == "-" ]]; then
    echo "==> Podpisywanie (ad-hoc)..."
    codesign --force --deep --sign - "${APP}"
else
    # Hardened runtime: mikrofon (dźwięk z radia przez USB) musi być w uprawnieniach, inaczej macOS go zablokuje.
    echo "==> Podpisywanie: ${SIGN_ID} (hardened runtime)..."
    ENTITLEMENTS="build/QSOStudio.entitlements"
    cat > "${ENTITLEMENTS}" <<ENT
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0">
<dict>
    <key>com.apple.security.device.audio-input</key><true/>
</dict>
</plist>
ENT
    codesign --force --timestamp --options runtime --entitlements "${ENTITLEMENTS}" --sign "${SIGN_ID}" "${APP}"
fi
codesign --verify --deep --strict "${APP}"

if [[ "${DMG}" == "1" ]]; then
    SIGN_ID="${SIGN_ID}" NOTARY_PROFILE="${NOTARY_PROFILE:-}" bash scripts/make_dmg.sh "${APP}" "${VERSION}"
fi

if [[ "${INSTALL}" == "1" ]]; then
    rm -rf "/Applications/${DISPLAY_NAME}.app"
    cp -R "${APP}" "/Applications/${DISPLAY_NAME}.app"
    echo "OK: /Applications/${DISPLAY_NAME}.app"
else
    echo "OK: ${APP}   (instalacja: ./build_app.sh --install)"
fi
if [[ "${DMG}" != "1" ]]; then
    echo "Obraz DMG do rozesłania: ./build_app.sh --dmg   (albo ./build_dmg.sh)"
fi
