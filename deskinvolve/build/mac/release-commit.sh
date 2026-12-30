#!/bin/bash
# usage: release-commit.sh support|team arm64|x86_64 <full commit>
# Builds one image from a fresh worktree of exactly that commit, which must be public on origin.
# -> $OUT/<Name>-<version>-<commit 12>-<arch>.dmg (nothing is published)
# Run bridge.sh for the commit first. REPO: your clone (default: the one holding this script).
set -eo pipefail; H=$(cd "$(dirname "$0")" && pwd); R=${REPO:-$(cd "$H/../../.." && pwd)}; F=$1; ARCH=$2; C=$3; . "$H/env.sh"; . "$H/ruby.sh"; . "$H/keys.sh"; T=$DESKINVOLVE_TOOLS; OUT=${OUT:-$T/release}
[[ "$C" =~ ^[0-9a-f]{40}$ ]] || { echo "full commit needed"; exit 2; }
case $ARCH in arm64) TT=aarch64-apple-darwin;; x86_64) TT=x86_64-apple-darwin;; *) exit 2;; esac
BRANCH=${BRANCH:-deskinvolve-apps}
git -C "$R" fetch -q origin
git -C "$R" merge-base --is-ancestor $C origin/$BRANCH || { echo "$C is not on origin/$BRANCH"; exit 1; }
[ $(df -g ~ | tail -1 | awk '{print $4}') -ge 12 ] || { echo "disk below 12 GB"; exit 1; }
# Fixed folders on purpose: Flutter writes its folder name into the app. Both are overwritten.
SRC=/Users/Shared/deskinvolve-src; export WORK=/Users/Shared/deskinvolve-build
drop(){ git -C "$R/libs/hbb_common" worktree remove --force $SRC/libs/hbb_common 2>/dev/null || true; git -C "$R" worktree remove --force --force $SRC 2>/dev/null || true; rm -rf "${SRC:?}"; git -C "$R" worktree prune; git -C "$R/libs/hbb_common" worktree prune; }
drop; trap drop EXIT
git -C "$R" worktree add -q --detach $SRC $C
SUB=$(git -C $SRC rev-parse $C:libs/hbb_common); rm -rf "${SRC:?}/libs/hbb_common"
git -C "$R/libs/hbb_common" cat-file -e $SUB 2>/dev/null || git -C "$R/libs/hbb_common" fetch -q origin
git -C "$R/libs/hbb_common" worktree add -q --detach $SRC/libs/hbb_common $SUB
clean(){ [ "$(git -C $SRC rev-parse HEAD)" = $C ] && [ "$(git -C $SRC/libs/hbb_common rev-parse HEAD)" = $SUB ] && [ -z "$(git -C $SRC status --porcelain; git -C $SRC/libs/hbb_common status --porcelain)" ] || { echo "the sources were changed: $1"; exit 1; }; }
clean start
export DESKINVOLVE_SOURCE_COMMIT=$C
export DESKINVOLVE_FLAVOUR=$F DEVELOPER_DIR=${DEVELOPER_DIR:-/Applications/Xcode.app/Contents/Developer} MACOSX_DEPLOYMENT_TARGET=12.3 CARGO_TARGET_DIR=$T/target
A=$SRC bash "$H/sync-from.sh"; W=$WORK; B=$T/work
for f in flutter/lib/generated_bridge.dart flutter/lib/generated_bridge.freezed.dart flutter/macos/Runner/bridge_generated.h; do cp "$B/$f" $W/$f; done; cd $W; rm -f .deskinvolve-identity target/debug; rm -rf target/release; mkdir -p target/release
cmp "$B/src/flutter_ffi.rs" $SRC/src/flutter_ffi.rs || { echo "generate the bridge again for this commit"; exit 1; }
cp "$B"/src/bridge_generated*.rs $SRC/src/
clean "after the bridge files"   # they are git-ignored
python3 deskinvolve/identity.py --root $W
sed -i '' 's/osx_minimum_system_version = "[0-9.]*"/osx_minimum_system_version = "12.3"/' Cargo.toml
# no folder names of this computer in the binaries; the first flag is the one of .cargo/config.toml
export CARGO_ENCODED_RUSTFLAGS="$(printf '%s\x1f' -C "link-args=-sectcreate __CGPreLoginApp __cgpreloginapp /dev/null")--remap-path-prefix=$T/=$(printf '\x1f')--remap-path-prefix=$SRC/="
export CFLAGS="-ffile-prefix-map=$T/=" CXXFLAGS="-ffile-prefix-map=$T/="
for l in aom avcodec avformat avutil jpeg opus pkgconf turbojpeg vpx yuv; do
  l="$VCPKG_ROOT/installed/$([ $ARCH = arm64 ] && echo arm64 || echo x64)-osx/lib/lib$l.a"
  [ "$(lipo -archs "$l" 2>/dev/null)" = $ARCH ] || { echo "library missing or for the wrong chip: $l"; exit 1; }
done
# hwcodec keeps a copy of FFmpeg and does not notice a new one
FF=$(shasum -a 256 "$VCPKG_ROOT"/installed/$([ $ARCH = arm64 ] && echo arm64 || echo x64)-osx/lib/libav{codec,format,util}.a | shasum -a 256 | cut -d' ' -f1); STAMP=$CARGO_TARGET_DIR/.ffmpeg-$ARCH
[ "$(cat "$STAMP" 2>/dev/null)" = $FF ] || { (cd $SRC; cargo clean --release -p hwcodec $([ $ARCH = arm64 ] || echo --target $TT)); echo $FF > "$STAMP"; }
(cd $SRC; cargo build --locked --release $([ $ARCH = arm64 ] || echo --target $TT) --features flutter,hwcodec,unix-file-copy-paste,screencapturekit 2>&1 | grep -E "^error|Finished" -A6)
clean "after the Rust build"
O=$CARGO_TARGET_DIR/release; [ $ARCH = arm64 ] || O=$CARGO_TARGET_DIR/$TT/release
cp $O/liblibrustdesk.dylib $O/service target/release/; cp target/release/liblibrustdesk.dylib target/release/librustdesk.dylib
sed -i '' "s/platform :osx, '.*'/platform :osx, '12.3'/" flutter/macos/Podfile
sed -i '' -E 's/MACOSX_DEPLOYMENT_TARGET = [0-9.]+;/MACOSX_DEPLOYMENT_TARGET = 12.3;/' flutter/macos/Runner.xcodeproj/project.pbxproj
V=$(sed -n 's/^pub const RELEASE: &str = "\([0-9.]*\)";$/\1/p' $SRC/src/our_update.rs); [ -n "$V" ]
cd flutter; flutter config --no-enable-swift-package-manager >/dev/null; P=build/macos/Build/Products/Release; rm -rf "${P:?}"/*.app
FLUTTER_XCODE_ARCHS=$ARCH FLUTTER_XCODE_ONLY_ACTIVE_ARCH=YES flutter build macos --release --build-name=$V --build-number=1 --dart-define=DESKINVOLVE_COMMIT=$C 2>&1 | tail -4
A=$(ls -d $P/*.app); cp ../target/release/service "$A/Contents/MacOS/"
bash $SRC/deskinvolve/mac_package.sh "$A" "$OUT" 2>&1 | tail -8; ls -lh "$OUT"; df -h ~ | tail -1
