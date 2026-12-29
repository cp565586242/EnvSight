#!/bin/bash
# 构建 EnvSight.app（SwiftPM release 构建 + 手工组装 .app bundle + ad-hoc 签名，无需 Xcode）
set -euo pipefail
cd "$(dirname "$0")"

APP_NAME="EnvSight"
BUILD_DIR="build"
APP_BUNDLE="$BUILD_DIR/$APP_NAME.app"

echo "==> 构建 release 可执行文件..."
swift build -c release --product "$APP_NAME"

BIN_DIR="$(swift build -c release --show-bin-path)"
BIN_PATH="$BIN_DIR/$APP_NAME"
if [ ! -x "$BIN_PATH" ]; then
    echo "错误：未找到可执行文件 $BIN_PATH"
    exit 1
fi

echo "==> 组装 $APP_BUNDLE ..."
rm -rf "$APP_BUNDLE"
mkdir -p "$APP_BUNDLE/Contents/MacOS" "$APP_BUNDLE/Contents/Resources"

cp "$BIN_PATH" "$APP_BUNDLE/Contents/MacOS/$APP_NAME"
chmod +x "$APP_BUNDLE/Contents/MacOS/$APP_NAME"

cp Resources/Info.plist "$APP_BUNDLE/Contents/Info.plist"
if [ -f Resources/AppIcon.icns ]; then
    cp Resources/AppIcon.icns "$APP_BUNDLE/Contents/Resources/AppIcon.icns"
else
    echo "提示：未找到 Resources/AppIcon.icns（可运行 Tools/make_icon.swift 生成）"
fi

# 本地 ad-hoc 签名，保证 Bundle ID 与权限稳定
if ! codesign --force --sign - --timestamp=none "$APP_BUNDLE" >/dev/null 2>&1; then
    echo "错误：ad-hoc 签名失败"
    exit 1
fi
codesign --verify --strict "$APP_BUNDLE"

echo "==> 构建完成: $APP_BUNDLE"
echo "    运行：./run.sh 或 open $APP_BUNDLE"
