#!/bin/bash
# DisplaySnooze 自签名证书创建脚本（简化版 - 使用登录 keychain）

set -e

CERT_NAME="DisplaySnooze Code Signing"

echo "=== DisplaySnooze 自签名证书创建 ==="
echo ""

# 检查证书是否已存在
if security find-identity -v -p codesigning 2>/dev/null | grep -q "$CERT_NAME"; then
    echo "✓ 证书 '$CERT_NAME' 已存在"
    echo ""
    security find-identity -v -p codesigning 2>/dev/null | grep "$CERT_NAME"
    echo ""
    echo "可以直接使用 ./build_app.sh 构建应用"
    exit 0
fi

echo "正在创建自签名证书..."
echo ""

# 生成证书和私钥（不加密）
openssl req -x509 -newkey rsa:2048 -keyout /tmp/ds_key.pem -out /tmp/ds_cert.pem -days 3650 -nodes \
    -subj "/C=US/O=DisplaySnooze/CN=DisplaySnooze Code Signing/emailAddress=displaysnooze@local" 2>/dev/null

# 导入到登录 keychain
echo "导入证书到登录 keychain..."
security import /tmp/ds_cert.pem -k ~/Library/Keychains/login.keychain-db -T /usr/bin/codesign 2>/dev/null || \
security import /tmp/ds_cert.pem -k /Library/Keychains/System.keychain -T /usr/bin/codesign
security import /tmp/ds_key.pem -k ~/Library/Keychains/login.keychain-db -T /usr/bin/codesign 2>/dev/null || \
security import /tmp/ds_key.pem -k /Library/Keychains/System.keychain -T /usr/bin/codesign

# 清理临时文件
rm -f /tmp/ds_*.pem

echo ""
echo "=== 证书创建完成 ==="
echo ""
echo "请完成以下步骤以使证书可用于代码签名："
echo ""
echo "1. 打开 '钥匙串访问' 应用"
echo "2. 在左侧选择 '登录' 或 '系统' keychain"
echo "3. 搜索 'DisplaySnooze'"
echo "4. 双击证书"
echo "5. 在 '信任' 部分，将 '代码签名' 设置为 '始终信任'"
echo ""
echo "完成后运行 ./build_app.sh"
