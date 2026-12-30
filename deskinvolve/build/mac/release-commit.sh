#!/bin/bash
# usage: release-commit.sh app|support|team arm64|x86_64|universal <full commit>
# app: the one app, from 1.1.0 on. support, team: the two apps of 1.0.0.
# universal: one image for both chips (release-universal.sh is the short way to call that).
# Builds one image from a fresh worktree of exactly that commit, which must be public on origin.
# -> $OUT/<Name>-<version>-<commit 12>-<arch>.dmg (nothing is published)
# Run bridge.sh for the commit first. REPO: your clone (default: the one holding this script).
# One chip at a time, to need little disk: after a chip only its two finished programs are kept
# (in DESKINVOLVE_PARTS_DIR, default $DESKINVOLVE_TOOLS/parts-release) and its compile folder is
# deleted (CARGO_TARGET_DIR, default $DESKINVOLVE_TOOLS/target-release). A second run after a stop
# reuses a finished part only if nothing that went into it has changed: commit, app, flags, features,
# keys, bridge files, libraries, Rust, Xcode and this script.
# Other folders, if another build runs here: CARGO_TARGET_DIR, DESKINVOLVE_PARTS_DIR,
# DESKINVOLVE_SRC_DIR, DESKINVOLVE_BUILD_DIR and DESKINVOLVE_BRIDGE_DIR (the WORK folder that bridge.sh used).
set -eo pipefail; H=$(cd "$(dirname "$0")" && pwd); R=${REPO:-$(cd "$H/../../.." && pwd)}; F=$1; ARCH=$2; C=$3; . "$H/env.sh"; . "$H/ruby.sh"; . "$H/keys.sh"; . "$H/guard.sh"; T=$DESKINVOLVE_TOOLS; OUT=${OUT:-$T/release}
[[ "$C" =~ ^[0-9a-f]{40}$ ]] || { echo "full commit needed"; exit 2; }
case $F in app|support|team) ;; *) echo "app, support or team"; exit 2;; esac
case $ARCH in arm64|x86_64) ARCHS=$ARCH; ONLY=YES;; universal) ARCHS="arm64 x86_64"; ONLY=NO;; *) exit 2;; esac
triple(){ case $1 in arm64) echo aarch64-apple-darwin;; x86_64) echo x86_64-apple-darwin;; esac; }
libs(){ echo "$VCPKG_ROOT/installed/$([ $1 = arm64 ] && echo arm64 || echo x64)-osx/lib"; }
BRANCH=${BRANCH:-deskinvolve-apps}
export CARGO_TARGET_DIR=${CARGO_TARGET_DIR:-$T/target-release}; PARTS=${DESKINVOLVE_PARTS_DIR:-$T/parts-release}
# the compile folder is deleted below: never the one of everyday builds
[ ! "$CARGO_TARGET_DIR" -ef "$T/target" ] || { echo "CARGO_TARGET_DIR is the everyday compile folder; choose another"; exit 2; }
may_overwrite "$CARGO_TARGET_DIR"; may_overwrite "$PARTS"
git -C "$R" fetch -q origin
git -C "$R" merge-base --is-ancestor $C origin/$BRANCH || { echo "$C is not on origin/$BRANCH"; exit 1; }
step "sources"
# Fixed folders on purpose: Flutter writes its folder name into the app. Both are overwritten, but only
# if they are missing, empty or made by these scripts (guard.sh).
SRC=${DESKINVOLVE_SRC_DIR:-/Users/Shared/deskinvolve-src}; export WORK=${DESKINVOLVE_BUILD_DIR:-/Users/Shared/deskinvolve-build}
[ "$SRC" != "$WORK" ] || { echo "the two build folders must differ"; exit 2; }
may_overwrite "$SRC" "$R"; may_overwrite "$WORK"
drop(){ drop_worktree "$R" "$SRC"; }
drop; trap drop EXIT
git -C "$R" worktree add -q --detach "$SRC" $C
own_worktree "$SRC"
SUB=$(git -C "$SRC" rev-parse $C:libs/hbb_common); rm -rf "${SRC:?}/libs/hbb_common"
# The submodule commit must be public too: asked of GitHub without any login or configuration of ours.
COMMON=https://github.com/softwareswebinvolve/deskinvolve-common
anonymous(){ GIT_CONFIG_GLOBAL=/dev/null GIT_CONFIG_NOSYSTEM=1 GIT_TERMINAL_PROMPT=0 GIT_ASKPASS= SSH_ASKPASS= git -C "$R/libs/hbb_common" -c credential.helper= "$@"; }
heads=$(anonymous ls-remote --heads $COMMON) || { echo "cannot ask $COMMON"; exit 1; }
anonymous fetch -q --no-write-fetch-head $COMMON $(echo "$heads" | cut -f2)
public=; for h in $(echo "$heads" | cut -f1); do ! git -C "$R/libs/hbb_common" merge-base --is-ancestor $SUB $h 2>/dev/null || public=$h; done
[ -n "$public" ] || { echo "submodule commit $SUB is not on any branch of $COMMON"; exit 1; }
echo "submodule commit $SUB is public"
git -C "$R/libs/hbb_common" worktree add -q --detach "$SRC/libs/hbb_common" $SUB
clean(){ [ "$(git -C "$SRC" rev-parse HEAD)" = $C ] && [ "$(git -C "$SRC/libs/hbb_common" rev-parse HEAD)" = $SUB ] && [ -z "$(git -C "$SRC" status --porcelain; git -C "$SRC/libs/hbb_common" status --porcelain)" ] || { echo "the sources were changed: $1"; exit 1; }; }
clean start
if grep -q DESKINVOLVE_FLAVOUR "$SRC/libs/hbb_common/build_brand.rs"; then two=1; else two=0; fi
[ $two = $([ $F = app ] && echo 0 || echo 1) ] || { echo "this commit has $([ $two = 1 ] && echo "two apps: support or team" || echo "one app: app")"; exit 1; }
export DESKINVOLVE_SOURCE_COMMIT=$C
export DESKINVOLVE_FLAVOUR=$F DEVELOPER_DIR=${DEVELOPER_DIR:-/Applications/Xcode.app/Contents/Developer} MACOSX_DEPLOYMENT_TARGET=12.3
A="$SRC" bash "$H/sync-from.sh"; W="$WORK"; B=${DESKINVOLVE_BRIDGE_DIR:-$T/work}
for f in flutter/lib/generated_bridge.dart flutter/lib/generated_bridge.freezed.dart flutter/macos/Runner/bridge_generated.h; do cp "$B/$f" "$W/$f"; done; cd "$W"; rm -f .deskinvolve-identity target/debug; rm -rf target/release; mkdir -p target/release
cmp "$B/src/flutter_ffi.rs" "$SRC/src/flutter_ffi.rs" || { echo "generate the bridge again for this commit"; exit 1; }
cp "$B"/src/bridge_generated*.rs "$SRC/src/"
clean "after the bridge files"   # they are git-ignored
python3 deskinvolve/identity.py --root "$W"
sed -i '' 's/osx_minimum_system_version = "[0-9.]*"/osx_minimum_system_version = "12.3"/' Cargo.toml
# no folder names of this computer in the binaries; the first flag is the one of .cargo/config.toml
export CARGO_ENCODED_RUSTFLAGS="$(printf '%s\x1f' -C "link-args=-sectcreate __CGPreLoginApp __cgpreloginapp /dev/null")--remap-path-prefix=$T/=$(printf '\x1f')--remap-path-prefix=$SRC/="
export CFLAGS="-ffile-prefix-map=$T/=" CXXFLAGS="-ffile-prefix-map=$T/="
# every library for every chip before the first long build
for a in $ARCHS; do for l in aom avcodec avformat avutil jpeg opus pkgconf turbojpeg vpx yuv; do
  l="$(libs $a)/lib$l.a"
  [ "$(lipo -archs "$l" 2>/dev/null)" = $a ] || { echo "library missing or for the wrong chip: $l"; exit 1; }
done; done
mkdir -p "$PARTS"; echo "made by the DeskInvolve build scripts" > "$PARTS/$MARK"
FEATURES=flutter,hwcodec,unix-file-copy-paste,screencapturekit
# the libraries of vcpkg that the Rust build links; a new one stops the build below until it is added here
LINKED="aom avcodec avformat avutil opus vpx yuv"
XCODE=$(xcodebuild -version) || { echo "xcodebuild does not answer"; exit 1; }
# everything that goes into the programs, apart from the libraries (added for each chip below)
KEY=$({ echo "$C $SUB $F $FEATURES $CARGO_ENCODED_RUSTFLAGS $CFLAGS $DESKINVOLVE_SERVER_KEY $DESKINVOLVE_UPDATE_KEY $XCODE" && rustc -V && shasum -a 256 < "$H/release-commit.sh" && cat "$B"/src/bridge_generated*.rs; } | shasum -a 256 | cut -d' ' -f1)
for a in $ARCHS; do
  TT=$(triple $a); TARGET=; O=$CARGO_TARGET_DIR/release
  [ $a = arm64 ] || { TARGET="--target $TT"; O=$CARGO_TARGET_DIR/$TT/release; }
  LIBS=$(for l in $LINKED; do shasum -a 256 < "$(libs $a)/lib$l.a"; done | shasum -a 256 | cut -d' ' -f1); STAMP=$CARGO_TARGET_DIR/.inputs-$a
  D=$PARTS/$F-${C:0:12}-$a
  part(){ echo "$KEY $LIBS"; (cd "$D" && shasum -a 256 liblibrustdesk.dylib service); }
  if [ -f "$D/stamp" ] && [ "$(part 2>/dev/null)" = "$(cat "$D/stamp")" ]; then
    echo "== $a: the finished parts of an earlier run are used"
  else
    # Cargo does not notice a new library: a compile folder of other inputs is thrown away.
    if [ -e "$CARGO_TARGET_DIR" ] && [ "$(cat "$STAMP" 2>/dev/null)" != "$KEY $LIBS" ]; then
      may_overwrite "$CARGO_TARGET_DIR"; rm -rf "${CARGO_TARGET_DIR:?}"
    fi
    step "compile $a" 6
    mkdir -p "$CARGO_TARGET_DIR"; echo "made by the DeskInvolve build scripts" > "$CARGO_TARGET_DIR/$MARK"; echo "$KEY $LIBS" > "$STAMP"
    (cd "$SRC"; cargo build --locked --release $TARGET --features $FEATURES 2>&1 | grep -E "^error|Finished" -A6)
    clean "after the Rust build for $a"
    # what was really linked from vcpkg must be in the list above
    for l in $(find "$CARGO_TARGET_DIR" -path '*/build/*' -name output -exec sed -n 's/^cargo::*rustc-link-lib=//p' {} + | sed 's/.*=//' | sort -u); do
      [ ! -f "$(libs $a)/lib$l.a" ] || case " $LINKED " in *" $l "*) ;; *) echo "lib$l.a of vcpkg is linked but not in LINKED of this script"; exit 1;; esac
    done
    rm -rf "${D:?}"; mkdir -p "$D"; cp $O/liblibrustdesk.dylib $O/service "$D/"
    part > "$D/stamp"   # last: only a complete part counts
    echo "== $a: compile folder $(du -sh "$CARGO_TARGET_DIR" | cut -f1), now deleted"
    may_overwrite "$CARGO_TARGET_DIR"; rm -rf "${CARGO_TARGET_DIR:?}"
  fi
  mkdir -p target/release/$a; cp "$D/liblibrustdesk.dylib" "$D/service" target/release/$a/
done
step "join and Flutter build" 6
# Both chips are joined here, before anything is signed. The libraries of vcpkg are inside each half.
for f in liblibrustdesk.dylib service; do
  if [ $ARCH = universal ]; then lipo -create target/release/arm64/$f target/release/x86_64/$f -output target/release/$f
  else cp target/release/$ARCH/$f target/release/$f; fi
done
cp target/release/liblibrustdesk.dylib target/release/librustdesk.dylib
sed -i '' "s/platform :osx, '.*'/platform :osx, '12.3'/" flutter/macos/Podfile
sed -i '' -E 's/MACOSX_DEPLOYMENT_TARGET = [0-9.]+;/MACOSX_DEPLOYMENT_TARGET = 12.3;/' flutter/macos/Runner.xcodeproj/project.pbxproj
V=$(sed -n 's/^pub const RELEASE: &str = "\([0-9.]*\)";$/\1/p' "$SRC/src/our_update.rs"); [ -n "$V" ]
cd flutter; flutter config --no-enable-swift-package-manager >/dev/null; P=build/macos/Build/Products/Release; rm -rf "${P:?}"/*.app
FLUTTER_XCODE_ARCHS="$ARCHS" FLUTTER_XCODE_ONLY_ACTIVE_ARCH=$ONLY flutter build macos --release --build-name=$V --build-number=1 --dart-define=DESKINVOLVE_COMMIT=$C 2>&1 | tail -4
A=$(ls -d $P/*.app); cp ../target/release/service "$A/Contents/MacOS/"
step "package"
bash "$SRC/deskinvolve/mac_package.sh" "$A" "$OUT" 2>&1 | tail -40; ls -lh "$OUT"
# the image is made: the parts and Flutter's working files are not needed any more
for a in $ARCHS; do rm -rf "${PARTS:?}/$F-${C:0:12}-$a"; done; rm -rf "${W:?}/flutter/build"
echo "== $(date +%H:%M:%S) done ($(free) GB free)"
