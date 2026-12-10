#!/usr/bin/env bash
# Points the binary packages (AUR uomoe-bin and the Nix flake) at a published
# GitHub release.
#
#   tool/packaging/bump_bin_packages.sh <version>
#
# Reads the hashes from the release's SHA256SUMS.txt, so the release must be
# published (not a draft) first. Regenerates .SRCINFO when makepkg is present.
set -euo pipefail

version=${1:?usage: $0 <version>}
version=${version#v}
root=$(cd "$(dirname "$0")/../.." && pwd)
repo=https://github.com/ailelix/uomoe
pkgbuild="$root/packaging/aur/uomoe-bin/PKGBUILD"
nixpkg="$root/nix/package.nix"

sums=$(curl -fsSL "$repo/releases/download/v$version/SHA256SUMS.txt")
hex() {
  local h
  h=$(awk -v f="$1" '$2 == f { print $1 }' <<<"$sums")
  [ -n "$h" ] || { echo "no hash for $1 in SHA256SUMS.txt" >&2; exit 1; }
  echo "$h"
}
sri() { echo "sha256-$(xxd -r -p <<<"$1" | base64 -w0)"; }

x64=$(hex "uomoe-$version-linux-x64.tar.gz")
arm64=$(hex "uomoe-$version-linux-arm64.tar.gz")
license=$(curl -fsSL "$repo/raw/v$version/LICENSE" | sha256sum | cut -d' ' -f1)

sed -i \
  -e "s/^pkgver=.*/pkgver=$version/" \
  -e "s/^pkgrel=.*/pkgrel=1/" \
  -e "s/^sha256sums=.*/sha256sums=('$license')/" \
  -e "s/^sha256sums_x86_64=.*/sha256sums_x86_64=('$x64')/" \
  -e "s/^sha256sums_aarch64=.*/sha256sums_aarch64=('$arm64')/" \
  "$pkgbuild"

sed -i \
  -e "s|^  version = \".*\";|  version = \"$version\";|" \
  -e "s|x86_64-linux = \"sha256-.*\";|x86_64-linux = \"$(sri "$x64")\";|" \
  -e "s|aarch64-linux = \"sha256-.*\";|aarch64-linux = \"$(sri "$arm64")\";|" \
  "$nixpkg"

if command -v makepkg >/dev/null; then
  (cd "$(dirname "$pkgbuild")" && makepkg --printsrcinfo >.SRCINFO)
else
  echo "makepkg not found: regenerate .SRCINFO by hand" >&2
fi

echo "uomoe-bin and nix/package.nix now point at v$version"
