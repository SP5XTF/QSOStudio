#!/bin/bash
# Obraz dysku QSO Studio do rozesłania: aplikacja + skrót do „Aplikacje” (przeciągnij i upuść),
# licencja i krótka instrukcja pierwszego uruchomienia. Wywoływany przez ./build_app.sh --dmg,
# można też osobno:   bash scripts/make_dmg.sh "build/QSO Studio.app" 0.9.26
#
# SIGN_ID        - podpis DMG (Developer ID); bez niego DMG jest niepodpisany (aplikacja ma podpis ad-hoc).
# NOTARY_PROFILE - profil notarytool (xcrun notarytool store-credentials …): notaryzacja i stapler.
set -euo pipefail
cd "$(dirname "$0")/.."

APP="${1:-build/QSO Studio.app}"
VERSION="${2:-$(grep -o 'programVersion = "[^"]*"' Sources/QSOStudio/ADIF.swift | cut -d'"' -f2)}"
VOLUME="QSO Studio ${VERSION}"
DMG="build/QSO-Studio-${VERSION}.dmg"
SIGN_ID="${SIGN_ID:--}"

[ -d "${APP}" ] || { echo "Brak ${APP} - najpierw ./build_app.sh" >&2; exit 1; }
command -v hdiutil >/dev/null 2>&1 || { echo "hdiutil jest tylko w macOS" >&2; exit 1; }

echo "==> Obraz dysku ${DMG}..."
STAGE=$(mktemp -d "${TMPDIR:-/tmp}/qsostudio-dmg.XXXXXX")
trap 'rm -rf "${STAGE}"' EXIT
cp -R "${APP}" "${STAGE}/"
ln -s /Applications "${STAGE}/Aplikacje - Applications"
cp LICENSE "${STAGE}/LICENSE.txt"
# licencja FTDI w obrazie, gdy aplikacja ma wbudowane biblioteki skopu FT-710 (warunek FTDI)
if [ -f "${APP}/Contents/Frameworks/FTDI-Driver-Licence.txt" ]; then
    cp "${APP}/Contents/Frameworks/FTDI-Driver-Licence.txt" "${STAGE}/Licencja FTDI - FTDI Licence.txt"
fi
[ -f THIRD_PARTY_NOTICES.md ] && cp THIRD_PARTY_NOTICES.md "${STAGE}/THIRD_PARTY_NOTICES.txt"
cat > "${STAGE}/Przeczytaj - Read me.txt" <<TXT
QSO Studio ${VERSION}

PL: Przeciągnij „QSO Studio” na „Aplikacje”. Jeśli macOS nie chce otworzyć programu pobranego
z internetu („nie można zweryfikować dewelopera”): kliknij go prawym przyciskiem → Otwórz → Otwórz,
albo w Terminalu:  xattr -dr com.apple.quarantine "/Applications/QSO Studio.app"
Dziennik i ustawienia z FT710Control / MacLoggera przenoszą się same przy pierwszym uruchomieniu.

EN: Drag "QSO Studio" to "Applications". If macOS refuses to open an app downloaded from the internet,
right-click it → Open → Open, or run:  xattr -dr com.apple.quarantine "/Applications/QSO Studio.app"

Licencja / Licence: GPL-3.0 (LICENSE.txt). Hamlib: LGPL 2.1 (QSO Studio.app/Contents/Resources/Hamlib).
Biblioteki FTDI (skop FT-710) / FTDI libraries (FT-710 scope): licencja FTDI / FTDI licence
(„Licencja FTDI - FTDI Licence.txt”) - tylko z oryginalnymi układami FTDI / Genuine FTDI Components only.
TXT
# ikona woluminu (ta sama co aplikacji)
cp Design/AppIcon.icns "${STAGE}/.VolumeIcon.icns"

rm -f "${DMG}"
RW="build/qsostudio-rw.dmg"
rm -f "${RW}"
hdiutil create -quiet -srcfolder "${STAGE}" -volname "${VOLUME}" -fs HFS+ -format UDRW -ov "${RW}"

# układ okna Findera (ikony, rozmiar) - jeśli się nie uda (np. brak zgody na automatyzację Findera), DMG i tak działa
MOUNT_DIR=$(hdiutil attach -readwrite -noverify -noautoopen "${RW}" | awk -F'\t' '/\/Volumes\//{print $NF; exit}')
if [ -n "${MOUNT_DIR}" ]; then
    command -v SetFile >/dev/null 2>&1 && SetFile -a C "${MOUNT_DIR}" || true     # włącz ikonę woluminu
    osascript >/dev/null 2>&1 <<OSA || echo "(układ okna Findera pominięty)"
tell application "Finder"
    tell disk "$(basename "${MOUNT_DIR}")"
        open
        set current view of container window to icon view
        set toolbar visible of container window to false
        set statusbar visible of container window to false
        set the bounds of container window to {200, 120, 840, 540}
        set viewOptions to the icon view options of container window
        set arrangement of viewOptions to not arranged
        set icon size of viewOptions to 112
        set text size of viewOptions to 12
        set position of item "QSO Studio.app" of container window to {160, 150}
        set position of item "Aplikacje - Applications" of container window to {480, 150}
        set position of item "Przeczytaj - Read me.txt" of container window to {110, 320}
        set position of item "LICENSE.txt" of container window to {320, 320}
        try
            set position of item "THIRD_PARTY_NOTICES.txt" of container window to {530, 320}
        end try
        update without registering applications
        delay 1
        close
    end tell
end tell
OSA
    sync
    hdiutil detach -quiet "${MOUNT_DIR}" || hdiutil detach -force -quiet "${MOUNT_DIR}"
fi

hdiutil convert -quiet "${RW}" -format UDZO -imagekey zlib-level=9 -o "${DMG}"
rm -f "${RW}"

if [[ "${SIGN_ID}" != "-" ]]; then
    echo "==> Podpis DMG: ${SIGN_ID}"
    codesign --force --timestamp --sign "${SIGN_ID}" "${DMG}"
    if [ -n "${NOTARY_PROFILE:-}" ]; then
        echo "==> Notaryzacja (kilka minut)..."
        xcrun notarytool submit "${DMG}" --keychain-profile "${NOTARY_PROFILE}" --wait
        xcrun stapler staple "${DMG}"
    fi
fi

hdiutil verify -quiet "${DMG}"
( cd "$(dirname "${DMG}")" && shasum -a 256 "$(basename "${DMG}")" ) | tee "${DMG}.sha256"   # sama nazwa pliku - shasum -c działa w Pobranych
echo "OK: ${DMG} ($(du -h "${DMG}" | cut -f1))"
