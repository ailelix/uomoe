#!/usr/bin/env bash
# 从 assets/images/logo.svg 生成所有平台的应用图标。
# 改了 logo 之后重新运行：./tool/generate_icons.sh
#
# 约定：logo.svg 是 512x512，背景是 id="background" 的 <rect>（单独一行），
#       前景在 <g id="foreground"> 里。
set -euo pipefail
cd "$(dirname "$0")/.."

SRC=assets/images/logo.svg
OUT=assets/icon
TMP=$(mktemp -d)
trap 'rm -rf "$TMP"' EXIT
mkdir -p "$OUT"

grep -q 'id="background"' "$SRC" && grep -q '<g id="foreground">' "$SRC" || {
  echo "logo.svg 缺少 id=\"background\" 或 <g id=\"foreground\">" >&2; exit 1; }

# 完整图标（iOS / Windows / 旧版 Android）
rsvg-convert -w 1024 -h 1024 "$SRC" -o "$OUT/icon.png"

# Android 自适应图标前景：去掉背景，缩到 2/3
# （自适应图标画布 108dp 只露出中间 72dp，这样看起来和完整图标一致）
sed -e '/id="background"/d' \
    -e 's|<g id="foreground">|<g id="foreground" transform="translate(256 256) scale(0.6667) translate(-256 -256)">|' \
    "$SRC" > "$TMP/foreground.svg"
rsvg-convert -w 1024 -h 1024 "$TMP/foreground.svg" -o "$OUT/foreground.png"

# macOS：按 Apple 模板做成 824/1024 的圆角方块，四周留透明边
sed -e 's|<rect id="background"|<rect id="background" x="50" y="50" rx="92.7" ry="92.7"|' \
    -e 's|width="512" height="512" fill=|width="412" height="412" fill=|' \
    -e 's|<g id="foreground">|<g id="foreground" transform="translate(256 256) scale(0.8047) translate(-256 -256)">|' \
    "$SRC" > "$TMP/macos.svg"
rsvg-convert -w 1024 -h 1024 "$TMP/macos.svg" -o "$OUT/icon_macos.png"

dart run flutter_launcher_icons -f flutter_launcher_icons.yaml
