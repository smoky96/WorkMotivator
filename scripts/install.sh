#!/usr/bin/env bash
set -euo pipefail

ZIP_URL="https://github.com/smoky96/WorkMotivator/releases/latest/download/WorkMotivator-1.0.1.zip"
TMP_DIR="$(mktemp -d)"
INSTALL_PATH="/Applications/WorkMotivator.app"

cleanup() {
  rm -rf "$TMP_DIR"
}
trap cleanup EXIT

echo "1) 正在下载 WorkMotivator..."
curl -fL --progress-bar "$ZIP_URL" -o "$TMP_DIR/WorkMotivator.zip"

echo "2) 正在解压..."
ditto -x -k "$TMP_DIR/WorkMotivator.zip" "$TMP_DIR/extracted"

if [[ ! -d "$TMP_DIR/extracted/WorkMotivator.app" ]]; then
  echo "错误：压缩包内未找到 WorkMotivator.app" >&2
  exit 1
fi

echo "3) 正在安装到 $INSTALL_PATH..."
pkill -x WorkMotivator 2>/dev/null || true
sleep 0.3
rm -rf "$INSTALL_PATH"
ditto "$TMP_DIR/extracted/WorkMotivator.app" "$INSTALL_PATH"
xattr -dr com.apple.quarantine "$INSTALL_PATH" 2>/dev/null || true
codesign --verify --deep --strict "$INSTALL_PATH"

echo "4) 正在启动上班鼓励器..."
open "$INSTALL_PATH"
echo "安装完成！请查看屏幕右上角菜单栏。"
