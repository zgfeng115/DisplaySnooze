#!/bin/bash
# DisplaySnooze 构建脚本 - 使用固定证书签名，避免重新授权

set -e

APP_NAME="DisplaySnooze"
BUNDLE_ID="com.displaysnooze.app"
BUILD_DIR="$(pwd)/build"
APP_BUNDLE="$BUILD_DIR/${APP_NAME}.app"

echo "=== 构建 DisplaySnooze ==="

# 1. 编译
echo "正在编译..."
swift build -c release --disable-sandbox

BIN_PATH="$(swift build -c release --disable-sandbox --show-bin-path 2>/dev/null)"

# 2. 创建 app bundle
echo "创建 app bundle..."
rm -rf "$APP_BUNDLE"
mkdir -p "$APP_BUNDLE/Contents/MacOS"
mkdir -p "$APP_BUNDLE/Contents/Resources"

cp "${BIN_PATH}/${APP_NAME}" "$APP_BUNDLE/Contents/MacOS/"
chmod +x "$APP_BUNDLE/Contents/MacOS/${APP_NAME}"

sed -e 's/$(EXECUTABLE_NAME)/DisplaySnooze/g' \
    -e 's/$(PRODUCT_NAME)/DisplaySnooze/g' \
    -e 's/$(PRODUCT_BUNDLE_PACKAGE_TYPE)/APPL/g' \
    -e 's/$(DEVELOPMENT_LANGUAGE)/zh_CN/g' \
    DisplaySnooze/Resources/Info.plist > "$APP_BUNDLE/Contents/Info.plist"

# 复制 AppIcon.icns（macOS 标准图标格式）
if [ -f "DisplaySnooze/Supporting Files/AppIcon.icns" ]; then
    echo "复制 AppIcon.icns..."
    cp DisplaySnooze/Supporting\ Files/AppIcon.icns "$APP_BUNDLE/Contents/Resources/"
fi

echo "APPL????" > "$APP_BUNDLE/Contents/PkgInfo"

# 3. 签名 - 尝试使用自签名证书（如果存在）
echo "签名应用..."
CERT_NAME="DS Dev"

# 检查是否有可用的证书
if security find-certificate -c "$CERT_NAME" ~/Library/Keychains/login.keychain-db >/dev/null 2>&1; then
    # 使用自签名证书
    echo "  使用自签名证书: $CERT_NAME"
    codesign --force --deep --sign "$CERT_NAME" "$APP_BUNDLE" --identifier "$BUNDLE_ID" 2>&1 || \
    codesign --force --deep --sign - "$APP_BUNDLE" --identifier "$BUNDLE_ID"
else
    # 使用 adhoc 签名
    echo "  使用 adhoc 签名"
    codesign --force --deep --sign - "$APP_BUNDLE" --identifier "$BUNDLE_ID"
fi

# 4. 验证
codesign -v "$APP_BUNDLE" 2>&1 || echo "警告：签名验证失败"

echo ""
echo "=== 构建完成 ==="
echo "应用位置: $APP_BUNDLE"
echo "Bundle ID: $BUNDLE_ID (固定不变)"
echo ""
echo "安装到 /Applications："
echo "  sudo rm -rf /Applications/${APP_NAME}.app"
echo "  sudo cp -R \"$APP_BUNDLE\" /Applications/"
