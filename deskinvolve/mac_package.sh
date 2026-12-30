#!/bin/bash
# Turns a built release app into a disk image: licence, free ad-hoc signature, checks.
#   deskinvolve/mac_package.sh <built .app> <output folder>
# Run it from the clean checkout of the commit that the app was built from, with
# DESKINVOLVE_SOURCE_COMMIT and flutter's --dart-define=DESKINVOLVE_COMMIT set to that commit.
# The image is named <app>-<version>-<first 12 characters of the commit>-<arm64, x86_64 or
# universal>.dmg, so an old file cannot be taken for a new one. The version is RELEASE in
# src/our_update.rs. universal means both chips: every program in the app must then hold both.
# The licence texts of everything bundled are collected here (licences.py), from the caches the build
# used (CARGO_HOME, PUB_CACHE, VCPKG_ROOT) and from the flutter folder that holds the built app.
# DESKINVOLVE_FLUTTER_DIR names that folder if the app was moved away from it.
# An ad-hoc signature needs no Apple account. macOS therefore warns when the app is first opened.
set -euo pipefail
[ $# = 2 ] || { echo "usage: $0 <built .app> <output folder>"; exit 2; }
root=$(cd "$(dirname "$0")/.." && pwd)
built=$1
name=$(basename "$built" .app)
version=$(sed -n 's/^pub const RELEASE: &str = "\([0-9]*\.[0-9]*\.[0-9]*\)";$/\1/p' "$root/src/our_update.rs")
[ -n "$version" ] || { echo "no version in src/our_update.rs"; exit 1; }
[ "$(plutil -extract CFBundleShortVersionString raw "$built/Contents/Info.plist")" = "$version" ] ||
  { echo "the app was not built as version $version"; exit 1; }
[ -z "$(git -C "$root" status --porcelain)" ] || { echo "commit first: the name carries the commit"; exit 1; }
commit=$(git -C "$root" rev-parse HEAD)
archs=$(lipo -archs "$built/Contents/MacOS/$name" | tr ' ' '\n' | sort | tr '\n' ' ')
archs=${archs% }
case "$archs" in
  arm64|x86_64) label=$archs ;;
  "arm64 x86_64") label=universal ;;
  *) echo "unexpected architecture: $archs"; exit 1 ;;
esac
# Each part is built on its own, and each half of it too, so an old one could have been left over.
slice=$(mktemp)
for part in Frameworks/liblibrustdesk.dylib Frameworks/App.framework/App MacOS/service; do
  file="$built/Contents/$part"
  for arch in $archs; do
    lipo "$file" -verify_arch "$arch" || { echo "$part is not for $arch: $(lipo -archs "$file")"; exit 1; }
    half=$file
    if [ "$(lipo -archs "$file")" != "$arch" ]; then lipo "$file" -thin "$arch" -output "$slice"; half=$slice; fi
    LC_ALL=C grep -aqF -- "$commit" "$half" || { echo "$part ($arch) was not built from $commit"; rm -f "$slice"; exit 1; }
  done
done
rm -f "$slice"
# Every half of our programs must run on macOS 12.3, and the app must say exactly that.
for part in "MacOS/$name" Frameworks/liblibrustdesk.dylib Frameworks/App.framework/App MacOS/service; do
  for arch in $archs; do
    minos=$(vtool -arch "$arch" -show-build "$built/Contents/$part" 2>/dev/null | awk '$1 == "minos" || $1 == "version" {print $2; exit}')
    [ -n "$minos" ] && [ "$(printf '%s\n12.3\n' "$minos" | sort -V | tail -1)" = 12.3 ] ||
      { echo "$part ($arch) needs macOS ${minos:-unknown}, more than 12.3"; exit 1; }
  done
done
minimum=$(plutil -extract LSMinimumSystemVersion raw "$built/Contents/Info.plist" 2>/dev/null) || minimum=missing
[ "$minimum" = 12.3 ] || { echo "Info.plist says minimum macOS $minimum, not 12.3"; exit 1; }
if [ "$label" = universal ]; then
  while IFS= read -r -d '' file; do
    file -b "$file" | grep -q 'Mach-O' || continue
    for arch in $archs; do
      lipo "$file" -verify_arch "$arch" || { echo "${file#"$built"/} has no $arch half"; exit 1; }
    done
  done < <(find "$built/Contents" -type f -print0)
fi
image="$2/$name-$version-${commit:0:12}-$label.dmg"
stage=$(mktemp -d)
mount="$stage/mounted"
cleanup() {
  [ ! -d "$mount" ] || hdiutil detach -quiet "$mount" || true
  rm -rf "$stage"
}
trap cleanup EXIT

mkdir "$stage/image"
app="$stage/image/$name.app"
ditto "$built" "$app"
cp "$root/LICENCE" "$root/deskinvolve/NOTICE.txt" "$app/Contents/Resources/"
flutter=${DESKINVOLVE_FLUTTER_DIR:-$built/../../../../../..}
python3 "$root/deskinvolve/licences.py" "$built" --flutter-dir "$flutter" \
  --out "$app/Contents/Resources/THIRD-PARTY-LICENCES.txt"
ln -s /Applications "$stage/image/Applications"

# Debug notes name the folders of the computer that built the app. Nothing at run time needs them.
while IFS= read -r -d '' file; do
  if file -b "$file" | grep -q 'Mach-O'; then strip -S "$file"; fi
done < <(find "$app/Contents" -type f -print0)

# Ad-hoc signatures have no team, so library validation would refuse the app's own frameworks.
# The rest of the hardened runtime stays on.
entitlements="$stage/entitlements.plist"
cp "$root/flutter/macos/Runner/Release.entitlements" "$entitlements"
plutil -insert 'com\.apple\.security\.cs\.disable-library-validation' -bool true "$entitlements"
bash "$root/.github/scripts/sign-macos-app.sh" "$app" - "$entitlements"
bash "$root/deskinvolve/check_release.sh" "$app"

mkdir -p "$(dirname "$image")"
rm -f "$image"
hdiutil create -quiet -volname "$name" -srcfolder "$stage/image" -format UDZO -fs HFS+ "$image"

# What people really get.
mkdir "$mount"
hdiutil attach -quiet -nobrowse -readonly -mountpoint "$mount" "$image"
codesign --verify --deep --strict "$mount/$name.app"
for file in LICENCE NOTICE.txt THIRD-PARTY-LICENCES.txt; do test -s "$mount/$name.app/Contents/Resources/$file"; done
echo "architecture: $(lipo -archs "$mount/$name.app/Contents/MacOS/$name")"
shasum -a 256 "$image"
