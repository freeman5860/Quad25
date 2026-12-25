#!/bin/zsh
set -euo pipefail

ROOT_DIR="$(cd "$(dirname "$0")/.." && pwd)"
APP_NAME="Quad25"
DIST_DIR="${ROOT_DIR}/dist"
APP_BUNDLE="${DIST_DIR}/${APP_NAME}.app"
CONTENTS_DIR="${APP_BUNDLE}/Contents"
MACOS_DIR="${CONTENTS_DIR}/MacOS"
RESOURCES_DIR="${CONTENTS_DIR}/Resources"

SCRATCH_DIR="/tmp/quad25-spm-build"
SPM_CACHE="/tmp/quad25-spm-cache"
CLANG_CACHE="/tmp/quad25-clang-cache"
SWIFT_CACHE="/tmp/quad25-swift-cache"
ICONSET_DIR="/tmp/Quad25AppIcon.iconset"

mkdir -p "${CLANG_CACHE}" "${SWIFT_CACHE}" "${SPM_CACHE}" "${DIST_DIR}"

echo "▶ [1/4] 编译 Release 版 ${APP_NAME}..."
CLANG_MODULE_CACHE_PATH="${CLANG_CACHE}" \
SWIFTPM_MODULECACHE_OVERRIDE="${SWIFT_CACHE}" \
swift build -c release \
  --package-path "${ROOT_DIR}" \
  --scratch-path "${SCRATCH_DIR}" \
  --cache-path "${SPM_CACHE}" \
  --disable-sandbox \
  -Xswiftc -module-cache-path -Xswiftc "${SWIFT_CACHE}"

BIN_DIR="$(CLANG_MODULE_CACHE_PATH="${CLANG_CACHE}" SWIFTPM_MODULECACHE_OVERRIDE="${SWIFT_CACHE}" swift build -c release --package-path "${ROOT_DIR}" --scratch-path "${SCRATCH_DIR}" --cache-path "${SPM_CACHE}" --disable-sandbox --show-bin-path)"
BIN_PATH="${BIN_DIR}/${APP_NAME}"

echo "▶ [2/4] 生成四象限高清 macOS 应用图标..."
rm -rf "${APP_BUNDLE}"
mkdir -p "${MACOS_DIR}" "${RESOURCES_DIR}"

CLANG_MODULE_CACHE_PATH="${CLANG_CACHE}" \
swift -module-cache-path "${SWIFT_CACHE}" "${ROOT_DIR}/scripts/generate_icon.swift" "${RESOURCES_DIR}/AppIcon.icns"

echo "▶ [3/4] 封装 ${APP_NAME}.app Bundle 与 Info.plist..."
cp "${BIN_PATH}" "${MACOS_DIR}/${APP_NAME}"
chmod +x "${MACOS_DIR}/${APP_NAME}"

cat > "${CONTENTS_DIR}/Info.plist" << 'EOF'
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0">
<dict>
    <key>CFBundleDevelopmentRegion</key>
    <string>zh_CN</string>
    <key>CFBundleDisplayName</key>
    <string>Quad25</string>
    <key>CFBundleExecutable</key>
    <string>Quad25</string>
    <key>CFBundleIconFile</key>
    <string>AppIcon</string>
    <key>CFBundleIdentifier</key>
    <string>com.quad25.permanentportfolio</string>
    <key>CFBundleInfoDictionaryVersion</key>
    <string>6.0</string>
    <key>CFBundleName</key>
    <string>Quad25</string>
    <key>CFBundlePackageType</key>
    <string>APPL</string>
    <key>CFBundleShortVersionString</key>
    <string>1.0.0</string>
    <key>CFBundleVersion</key>
    <string>1</string>
    <key>LSMinimumSystemVersion</key>
    <string>14.0</string>
    <key>NSHighResolutionCapable</key>
    <true/>
    <key>NSAppTransportSecurity</key>
    <dict>
        <key>NSAllowsArbitraryLoads</key>
        <true/>
    </dict>
    <key>NSUserNotificationsUsageDescription</key>
    <string>用于当永久投资组合四类资产偏离 25% 并触及 35%/15% 防火墙调整带时向您发送调仓通知提醒。</string>
</dict>
</plist>
EOF

echo "▶ [4/4] 进行本地 Ad-hoc 代码签名（激活 macOS 通知中心与菜单栏权限）..."
codesign --force --deep --sign - "${APP_BUNDLE}"

echo "✅ 打包完成：${APP_BUNDLE}"
