#!/usr/bin/env bash
set -euo pipefail

VERSION="${VERSION:-1.0.0}"
UNIVERSAL="${1:-}"
APP_NAME="MacPaint"
APP_BUNDLE="build/${APP_NAME}.app"
DMG_STAGING="build/dmg-staging"
DMG_PATH="build/${APP_NAME}-${VERSION}.dmg"

if [ "${UNIVERSAL}" = "--universal" ]; then
    VERSION="${VERSION}" ./scripts/build_app.sh release --universal
else
    VERSION="${VERSION}" ./scripts/build_app.sh release
fi

echo "Creating ${DMG_PATH}..."
rm -rf "${DMG_STAGING}" "${DMG_PATH}"
mkdir -p "${DMG_STAGING}"

cp -R "${APP_BUNDLE}" "${DMG_STAGING}/"
ln -s /Applications "${DMG_STAGING}/Applications"

hdiutil create \
    -volname "${APP_NAME}" \
    -srcfolder "${DMG_STAGING}" \
    -ov \
    -format UDZO \
    "${DMG_PATH}"

rm -rf "${DMG_STAGING}"
echo "Created installer DMG: ${DMG_PATH}"
