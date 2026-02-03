#!/bin/bash
# 创建 macOS .icns 图标文件

ICONSET_PATH="/tmp/AppIcon.iconset"
APPICON_PATH="DisplaySnooze/Assets.xcassets/AppIcon.appiconset"

echo "=== 创建 AppIcon.icns ==="

# 创建 iconset 目录
rm -rf "$ICONSET_PATH"
mkdir -p "$ICONSET_PATH"

# 从 AppIcon.appiconset 复制图标文件到 iconset
# macOS iconset 需要特定的命名格式

# 16x16 (1x) 和 32x32 (2x)
cp "$APPICON_PATH/icon_16x16.png" "$ICONSET_PATH/icon_16x16.png"
cp "$APPICON_PATH/icon_32x32.png" "$ICONSET_PATH/icon_16x16@2x.png"

# 32x32 (1x) 和 64x64 (2x)
cp "$APPICON_PATH/icon_32x32.png" "$ICONSET_PATH/icon_32x32.png"
cp "$APPICON_PATH/icon_64x64.png" "$ICONSET_PATH/icon_32x32@2x.png"

# 128x128 (1x) 和 256x256 (2x)
cp "$APPICON_PATH/icon_128x128.png" "$ICONSET_PATH/icon_128x128.png"
cp "$APPICON_PATH/icon_256x256.png" "$ICONSET_PATH/icon_128x128@2x.png"

# 256x256 (1x) 和 512x512 (2x)
cp "$APPICON_PATH/icon_256x256.png" "$ICONSET_PATH/icon_256x256.png"
cp "$APPICON_PATH/icon_512x512.png" "$ICONSET_PATH/icon_256x256@2x.png"

# 512x512 (1x) 和 1024x1024 (2x)
cp "$APPICON_PATH/icon_512x512.png" "$ICONSET_PATH/icon_512x512.png"
cp "$APPICON_PATH/icon_1024x1024.png" "$ICONSET_PATH/icon_512x512@2x.png"

echo "图标文件已准备好"

# 使用 iconutil 创建 .icns 文件
iconutil -c icns "$ICONSET_PATH" -o "DisplaySnooze/Supporting Files/AppIcon.icns"

echo ""
echo "✓ AppIcon.icns 已创建: DisplaySnooze/Supporting Files/AppIcon.icns"

# 清理
rm -rf "$ICONSET_PATH"
