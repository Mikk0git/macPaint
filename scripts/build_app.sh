#!/usr/bin/env bash
set -euo pipefail

CONFIG="${1:-debug}"
UNIVERSAL="${2:-}"
VERSION="${VERSION:-1.0.0}"
APP_NAME="MacPaint"
APP_BUNDLE="build/${APP_NAME}.app"

if [ "${UNIVERSAL}" = "--universal" ]; then
    echo "Building ${APP_NAME} (${CONFIG}, universal arm64 + x86_64)..."
    CLANG_MODULE_CACHE_PATH="${CLANG_MODULE_CACHE_PATH:-/tmp/macpaint-clang-cache}" \
        swift build -c "${CONFIG}" --arch arm64 --arch x86_64 --disable-sandbox --cache-path /tmp/macpaint-spm-cache --scratch-path .build
    BIN_PATH=".build/apple/Products/$(echo "${CONFIG}" | awk '{print toupper(substr($0,1,1)) tolower(substr($0,2))}')/${APP_NAME}"
else
    echo "Building ${APP_NAME} (${CONFIG})..."
    CLANG_MODULE_CACHE_PATH="${CLANG_MODULE_CACHE_PATH:-/tmp/macpaint-clang-cache}" \
        swift build -c "${CONFIG}" --disable-sandbox --cache-path /tmp/macpaint-spm-cache --scratch-path .build
    BIN_PATH=".build/${CONFIG}/${APP_NAME}"
fi

echo "Packaging ${APP_BUNDLE}..."
rm -rf "${APP_BUNDLE}"
mkdir -p "${APP_BUNDLE}/Contents/MacOS"
mkdir -p "${APP_BUNDLE}/Contents/Resources"

cp "${BIN_PATH}" "${APP_BUNDLE}/Contents/MacOS/${APP_NAME}"

# Generate AppIcon.icns if not yet cached in build/
if [ ! -f "build/AppIcon.icns" ]; then
    echo "Generating AppIcon.icns..."
    mkdir -p build/AppIcon.iconset
    CLANG_MODULE_CACHE_PATH="${CLANG_MODULE_CACHE_PATH:-/tmp/macpaint-clang-cache}" \
        swift scripts/generate_icon.swift build/AppIcon_1024.png
    sips -z 16 16     build/AppIcon_1024.png --out build/AppIcon.iconset/icon_16x16.png >/dev/null
    sips -z 32 32     build/AppIcon_1024.png --out build/AppIcon.iconset/icon_16x16@2x.png >/dev/null
    sips -z 32 32     build/AppIcon_1024.png --out build/AppIcon.iconset/icon_32x32.png >/dev/null
    sips -z 64 64     build/AppIcon_1024.png --out build/AppIcon.iconset/icon_32x32@2x.png >/dev/null
    sips -z 128 128   build/AppIcon_1024.png --out build/AppIcon.iconset/icon_128x128.png >/dev/null
    sips -z 256 256   build/AppIcon_1024.png --out build/AppIcon.iconset/icon_128x128@2x.png >/dev/null
    sips -z 256 256   build/AppIcon_1024.png --out build/AppIcon.iconset/icon_256x256.png >/dev/null
    sips -z 512 512   build/AppIcon_1024.png --out build/AppIcon.iconset/icon_256x256@2x.png >/dev/null
    sips -z 512 512   build/AppIcon_1024.png --out build/AppIcon.iconset/icon_512x512.png >/dev/null
    cp build/AppIcon_1024.png build/AppIcon.iconset/icon_512x512@2x.png
    iconutil -c icns build/AppIcon.iconset -o build/AppIcon.icns
    rm -rf build/AppIcon.iconset build/AppIcon_1024.png
fi
cp build/AppIcon.icns "${APP_BUNDLE}/Contents/Resources/AppIcon.icns"

cat > "${APP_BUNDLE}/Contents/Info.plist" << EOF
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0">
<dict>
    <key>CFBundleDevelopmentRegion</key>
    <string>en</string>
    <key>CFBundleExecutable</key>
    <string>MacPaint</string>
    <key>CFBundleIconFile</key>
    <string>AppIcon</string>
    <key>CFBundleIdentifier</key>
    <string>com.macpaint.app</string>
    <key>CFBundleInfoDictionaryVersion</key>
    <string>6.0</string>
    <key>CFBundleName</key>
    <string>MacPaint</string>
    <key>CFBundlePackageType</key>
    <string>APPL</string>
    <key>CFBundleShortVersionString</key>
    <string>${VERSION}</string>
    <key>CFBundleVersion</key>
    <string>1</string>
    <key>LSMinimumSystemVersion</key>
    <string>14.0</string>
    <key>NSHighResolutionCapable</key>
    <true/>
    <key>NSPrincipalClass</key>
    <string>NSApplication</string>
    <key>CFBundleDocumentTypes</key>
    <array>
        <dict>
            <key>CFBundleTypeName</key>
            <string>Image Document</string>
            <key>CFBundleTypeRole</key>
            <string>Editor</string>
            <key>LSHandlerRank</key>
            <string>Alternate</string>
            <key>LSItemContentTypes</key>
            <array>
                <string>public.png</string>
                <string>public.jpeg</string>
                <string>public.heic</string>
                <string>org.webmproject.webp</string>
                <string>com.microsoft.bmp</string>
                <string>com.compuserve.gif</string>
                <string>public.tiff</string>
            </array>
        </dict>
    </array>
</dict>
</plist>
EOF

# Ad-hoc sign so macOS recognizes the bundle integrity cleanly
codesign --force --deep --sign - "${APP_BUNDLE}" >/dev/null 2>&1 || true

echo "Done! Launch with: open ${APP_BUNDLE}"
