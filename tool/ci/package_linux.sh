#!/usr/bin/env bash
# Packages a `flutter build linux --release` bundle as a tarball and an AppImage.
#
#   tool/ci/package_linux.sh <version> <arch> <out-dir>
#
# <arch> is x64 or arm64 (Flutter's build directory name). The AppImage does
# not bundle GTK, WebKitGTK or libsecret: like the tarball, it expects them on
# the host (see README).
set -euo pipefail

version=$1
arch=$2
out=$(realpath -m "$3")

case $arch in
  x64) appimage_arch=x86_64 ;;
  arm64) appimage_arch=aarch64 ;;
  *) echo "unknown arch: $arch" >&2; exit 1 ;;
esac

root=$(cd "$(dirname "$0")/../.." && pwd)
bundle="$root/build/linux/$arch/release/bundle"
app_id=uk.felixchen.uomoe
name="uomoe-$version-linux-$arch"
appimagetool_version=1.9.1

[ -x "$bundle/uomoe" ] || { echo "missing bundle: $bundle" >&2; exit 1; }
mkdir -p "$out"
work=$(mktemp -d)
trap 'rm -rf "$work"' EXIT

# Tarball: the bundle plus the desktop entry and icon for manual installs.
mkdir -p "$work/$name"
cp -a "$bundle/." "$work/$name/"
cp "$root/linux/packaging/$app_id.desktop" "$work/$name/"
cp "$root/assets/icon/icon.png" "$work/$name/$app_id.png"
tar -C "$work" -czf "$out/$name.tar.gz" "$name"

# AppImage.
appdir="$work/AppDir"
mkdir -p "$appdir/opt/uomoe" "$appdir/usr/share/applications" \
  "$appdir/usr/share/icons/hicolor/1024x1024/apps"
cp -a "$bundle/." "$appdir/opt/uomoe/"
cp "$root/linux/packaging/$app_id.desktop" "$appdir/$app_id.desktop"
cp "$root/linux/packaging/$app_id.desktop" "$appdir/usr/share/applications/"
cp "$root/assets/icon/icon.png" "$appdir/$app_id.png"
cp "$root/assets/icon/icon.png" "$appdir/usr/share/icons/hicolor/1024x1024/apps/$app_id.png"
cat >"$appdir/AppRun" <<'EOF'
#!/bin/sh
here=$(dirname "$(readlink -f "$0")")
exec "$here/opt/uomoe/uomoe" "$@"
EOF
chmod +x "$appdir/AppRun"

tool="$work/appimagetool"
curl -fsSL --retry 3 -o "$tool" \
  "https://github.com/AppImage/appimagetool/releases/download/$appimagetool_version/appimagetool-$appimage_arch.AppImage"
chmod +x "$tool"
# Extract-and-run avoids needing FUSE on CI runners.
ARCH=$appimage_arch APPIMAGE_EXTRACT_AND_RUN=1 \
  "$tool" --no-appstream "$appdir" "$out/$name.AppImage"

ls -l "$out/$name.tar.gz" "$out/$name.AppImage"
