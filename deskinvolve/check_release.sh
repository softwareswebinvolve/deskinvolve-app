#!/bin/bash
# Checks built release files: deskinvolve/check_release.sh <file or .app> ...
# Fails if something that only tests may contain, or upstream's servers, is inside.
set -euo pipefail
[ $# -gt 0 ] || { echo "usage: $0 <file or .app> ..."; exit 2; }
bad=0
# The text that res/vcpkg/ffmpeg/portfile.cmake puts into the library.
port="$(dirname "$0")/../res/vcpkg/ffmpeg/vcpkg.json"
version() { sed -n "s/^  \"$1\": \"\{0,1\}\([0-9.]*\)\"\{0,1\},\$/\1/p" "$port"; }
ffmpeg="(DeskInvolve FFmpeg $(version version)-$(version port-version))"
for target in "$@"; do
  [ -e "$target" ] || { echo "missing: $target"; exit 2; }
  while IFS= read -r -d '' file; do
    for text in \
      DESKINVOLVE_LOCAL_WEBSITE_PORT \
      DESKINVOLVE-DUMMY \
      OeVuKk5nlHiXp+APNn0Y3pC1Iwpwn44JGqrQCsWqmBw= \
      stun.antisip.com stun.cloudflare.com stun.l.google.com stun.nextcloud.com \
      nip.io \
      api.rustdesk.com admin.rustdesk.com rs-ny.rustdesk.com; do
      if LC_ALL=C grep -aqF -- "$text" "$file"; then echo "FOUND $text in $file"; bad=1; fi
    done
    # The builder's home folder can carry a person's name.
    if [ -n "${HOME:-}" ] && LC_ALL=C grep -aqF -- "$HOME/" "$file"; then
      echo "FOUND the home folder of this computer in $file"; bad=1
    fi
  done < <(find "$target" -type f -print0)
  # A Mac app may load libraries only from itself or from macOS.
  if [[ "$target" == *.app ]]; then
    for file in LICENCE NOTICE.txt THIRD-PARTY-LICENCES.txt; do
      [ -s "$target/Contents/Resources/$file" ] || { echo "MISSING $file in $target"; bad=1; }
    done
    # Without this text and right, macOS gives the app no microphone.
    if plutil -extract NSMicrophoneUsageDescription raw -o - "$target/Contents/Info.plist" >/dev/null 2>&1 ||
      codesign -d --entitlements - "$target" 2>/dev/null | grep -qaF device.audio-input; then
      echo "MICROPHONE right in $target"; bad=1
    fi
    # Support opens no links; the connecting app only its own.
    links=$(plutil -extract CFBundleURLTypes json -o - "$target/Contents/Info.plist" 2>/dev/null || true)
    case "$(basename "$target")" in
      *Support.app) [[ "$links" != *CFBundleURLSchemes* ]] || { echo "LINK TYPE in $target"; bad=1; } ;;
      *) [[ "$links" == *'"deskinvolve"'* && "$links" != *rustdesk* ]] ||
           { echo "WRONG LINK TYPE in $target"; bad=1; } ;;
    esac
  fi
  # A cached build of the hwcodec crate would keep an older library, perhaps for one chip only.
  if [[ "$target" == *.app ]]; then
    lib="$target/Contents/Frameworks/liblibrustdesk.dylib"
    archs=$(lipo -archs "$lib")
    for arch in $archs; do
      half="$lib"
      if [ "$arch" != "$archs" ]; then
        half=$(mktemp); lipo "$lib" -thin "$arch" -output "$half"
      fi
      if ! LC_ALL=C grep -aqF "$ffmpeg" "$half"; then
        echo "OLD FFmpeg ($arch) in $target, not \"$ffmpeg\": run cargo clean -p hwcodec and build again"
        bad=1
      fi
      [ "$half" = "$lib" ] || rm -f "$half"
    done
  fi
  if [[ "$target" == *.app ]] && command -v otool >/dev/null; then
    while IFS= read -r -d '' file; do
      foreign=$(otool -L "$file" 2>/dev/null | awk '/^\t/ {print $1}' |
        grep -vE '^(@rpath|@executable_path|@loader_path|/usr/lib|/System/Library)/' || true)
      if [ -n "$foreign" ]; then echo "FOREIGN library in $file: $foreign"; bad=1; fi
    done < <(find "$target/Contents/MacOS" "$target/Contents/Frameworks" -type f -print0)
  fi
done
[ $bad = 0 ] && echo "release files are clean"
exit $bad
