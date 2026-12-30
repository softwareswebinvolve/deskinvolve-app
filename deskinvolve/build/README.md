# Building DeskInvolve

DeskInvolve is a modified version of [RustDesk 1.5.5](https://github.com/rustdesk/rustdesk) by Webinvolve. It is not made or supported by the RustDesk developers. The copyright notices of Purslane Tech Pte. Ltd. and the RustDesk contributors stay in place.

How to build the app from this repository (GNU AGPL 3.0, see [LICENCE](../../LICENCE)): Mac disk images for Apple chip (arm64) and Intel (x86_64), and Windows x64 `.exe` and `.msi`.

**Which commit:** "About" in the app links to the exact source it was built from. Use that full 40-character commit below.

**Status:** from this folder we have run `mac/bridge.sh` (its files were identical to the ones we build with) and `mac/verify.sh` (one Apple chip image and one Intel image, `ALL OK`). `mac/release-commit.sh` was compared with the script we use, but not run from here. The Mac tool setup below was done by hand, not by a script, and has not been repeated from this text. We have not checked that a rebuild is byte-for-byte the same as a released file.

On Windows, our original scripts built both apps on Windows 11 from commits `b2d7212` and `4c2fa6cad`. `windows/build.ps1` has since gained `-OneApp` (one app for both roles, from a commit without flavours) and the licence step, and `check_app.py` now asks for the licence file; this version has not been run. The other files in `windows/` differ from the originals only in comments. Nobody has yet followed this README from a clean PC.

## Keys and server

Both keys are **public** keys, compiled into the app:

| Variable | Meaning | Value in the released apps |
|---|---|---|
| `DESKINVOLVE_SERVER_KEY` | public key of the server | `UOiPW3uUBOUZRSGGKR1EFWdkchDFxDhauuYyZliGWlo=` |
| `DESKINVOLVE_UPDATE_KEY` | public key that checks the update file | `PqxzIbLDB9h8E4JFXeYakwhI5bdjSrRWoaWzQM1WdJY=` |

On the Mac, `mac/keys.sh` sets them. On Windows you set them yourself (step 5). No private key is needed. The server name (`connect.webinvolve.com`) and website (`desk.webinvolve.com`) are in the source, `libs/hbb_common/src/brand.rs`.

### Your own server
1. Fork both `deskinvolve-app` and `deskinvolve-common`.
2. In your `deskinvolve-common` fork, change `brand.rs`, commit and push.
3. In your `deskinvolve-app` fork, point `.gitmodules` at your `deskinvolve-common` fork, record the new submodule commit, commit and push. Use this commit below.
4. Use your own two public keys.
5. Mac: build from a clone of your fork, set the two variables before running the scripts, and change `connect.webinvolve.com` in `mac/verify.sh`, which expects our server.
6. Windows: also change `$Repo` in `windows/build.ps1` and the update key in `windows/check_app.py`. Delete `C:\deskinvolve\src` if an earlier build made it.

## Signing

The released files carry no Apple or Microsoft developer signature. The Mac apps have a free ad-hoc signature, so macOS warns when the app is first opened. The Windows files are not signed, and their names end in `-unsigned`.

## Mac

### What you need
We used an Apple chip Mac. It builds the Intel image too; building on an Intel Mac was not tried.

| Tool | Version we used |
|---|---|
| macOS / Xcode | 27.3 (26C62) / 27.3 (27C47), in `/Applications/Xcode.app` |
| Apple Command Line Tools | 16.4 (Apple clang 17.0.0, SDK 15.5); they compile the libraries and hold the libclang for `bridge.sh` |
| Rosetta | for NASM and the Intel libraries; version not recorded |
| rustup / Rust | 1.29.4 / 1.81.0 with `rustfmt` |
| cargo-expand, flutter_rust_bridge_codegen | 1.0.95, 1.80.1 |
| Flutter | 3.44.9 (revision 6b182d2c75, Dart 3.12.2), with one patch (below) |
| vcpkg | commit `9e593bb18ea69cc5095e012465dcd675a822ed0d` |
| NASM (not version 3) | 2.16.03 |
| pkgconf, installed as `pkg-config` | 2.5.1 |
| Ruby / CocoaPods | 4.0.10 (the copy inside Homebrew 7.0.21) / 1.16.2 |
| Python 3, Git | Python 3.14.3 |

A release build stops before a compile step when less than 6 GB is free, and before any other step when less than 4 GB is. The universal build needs about 7 GB free at the start; the tools need more on top.

### Set up once
Clone the `deskinvolve-apps` branch, which holds this folder. Everything else goes to `~/deskinvolve-toolchain`; to change that, set `DESKINVOLVE_TOOLS` (no spaces) before sourcing `mac/env.sh`.

```
git clone -b deskinvolve-apps --recurse-submodules https://github.com/softwareswebinvolve/deskinvolve-app.git
cd deskinvolve-app/deskinvolve/build
BUILD=$PWD
. mac/env.sh
mkdir -p "$DESKINVOLVE_TOOLS/bin" "$DESKINVOLVE_TOOLS/downloads" "$VCPKG_DEFAULT_BINARY_CACHE"
cd "$DESKINVOLVE_TOOLS/downloads"
```

Run the following in the same window.

Not everything stays in the tools folder. `flutter config --no-enable-swift-package-manager`, which the build scripts run, changes your user's global Flutter setting (undo with `flutter config --enable-swift-package-manager`). CocoaPods keeps its cache inside the tools folder because `mac/ruby.sh` sets `CP_HOME_DIR`, but `gem install` also writes its download index to `~/.gem`.

1. **Rust:** `rustup-init` 1.29.4. The checksum is the one its maker publishes at the same address plus `.sha256`.
   ```
   curl -fLO https://static.rust-lang.org/rustup/archive/1.29.4/aarch64-apple-darwin/rustup-init
   echo "217d1f3386b158fa54c14e234bf59b060abfb955d511e2603e94ace0467796f8  rustup-init" | shasum -a 256 -c
   chmod +x rustup-init && ./rustup-init -y --no-modify-path --profile minimal --default-toolchain 1.81 --component rustfmt
   rustup target add aarch64-apple-darwin x86_64-apple-darwin
   cargo install cargo-expand --version 1.0.95 --locked
   cargo install flutter_rust_bridge_codegen --version 1.80.1 --features uuid --locked
   ```
2. **Flutter,** with upstream RustDesk's Mac patch (see `.github/workflows/flutter-build.yml`):
   ```
   curl -fLO https://storage.googleapis.com/flutter_infra_release/releases/stable/macos/flutter_macos_arm64_3.44.9-stable.zip
   echo "9b5849dec51d5f6f9ee55f5e8fb67d07236369e2f5ab4c834a9a81d96f826dc0  flutter_macos_arm64_3.44.9-stable.zip" | shasum -a 256 -c
   unzip -q flutter_macos_arm64_3.44.9-stable.zip -d "$DESKINVOLVE_TOOLS"
   sed -i '' 's/_setFramesEnabledState(false);/\/\/_setFramesEnabledState(false);/g' "$DESKINVOLVE_TOOLS/flutter/packages/flutter/lib/src/scheduler/binding.dart"
   ```
3. **NASM and pkg-config:**
   ```
   curl -fLO https://www.nasm.us/pub/nasm/releasebuilds/2.16.03/macosx/nasm-2.16.03-macosx.zip
   echo "0d29bcd8a5fc617333f4549c7c1f93d1866a4a0915c40359e0a8585bb1a5aa75  nasm-2.16.03-macosx.zip" | shasum -a 256 -c
   unzip -q nasm-2.16.03-macosx.zip && cp nasm-2.16.03/nasm "$DESKINVOLVE_TOOLS/bin/"
   curl -fLO https://distfiles.ariadne.space/pkgconf/pkgconf-2.5.1.tar.xz
   echo "cd05c9589b9f86ecf044c10a2269822bc9eb001eced2582cfffd658b0a50c243  pkgconf-2.5.1.tar.xz" | shasum -a 256 -c
   tar xf pkgconf-2.5.1.tar.xz
   (cd pkgconf-2.5.1 && ./configure --prefix="$DESKINVOLVE_TOOLS/pkgconf" --disable-shared --with-pkg-config-dir="$DESKINVOLVE_TOOLS/pkgconf/lib/pkgconfig" && make -j6 install)
   ln -sf "$DESKINVOLVE_TOOLS/pkgconf/bin/pkgconf" "$DESKINVOLVE_TOOLS/bin/pkg-config"
   ```
   The pkgconf checksum is that of our own download; we did not compare it with a published one.
4. **CocoaPods:**
   ```
   cd "$BUILD"
   . mac/ruby.sh
   gem install --no-document cocoapods -v 1.16.2
   ```
   `gem` takes the newest matching dependencies. We had, among others, cocoapods-core 1.16.2, xcodeproj 1.28.1, activesupport 7.2.4 and ffi 1.17.4.
5. **Libraries,** with the triplets in `mac/triplets`, from a second clone checked out at your commit:
   ```
   git clone https://github.com/microsoft/vcpkg "$VCPKG_ROOT"
   git -C "$VCPKG_ROOT" checkout 9e593bb18ea69cc5095e012465dcd675a822ed0d
   "$VCPKG_ROOT/bootstrap-vcpkg.sh" -disableMetrics
   git clone https://github.com/softwareswebinvolve/deskinvolve-app.git "$DESKINVOLVE_TOOLS/vcpkg-src"
   git -C "$DESKINVOLVE_TOOLS/vcpkg-src" checkout COMMIT
   cd "$DESKINVOLVE_TOOLS/vcpkg-src"
   unset DEVELOPER_DIR
   "$VCPKG_ROOT/vcpkg" install --triplet arm64-osx --host-triplet arm64-osx --overlay-triplets="$BUILD/mac/triplets" --x-install-root="$VCPKG_ROOT/installed"
   "$VCPKG_ROOT/vcpkg" install --triplet x64-osx --host-triplet x64-osx --overlay-triplets="$BUILD/mac/triplets" --x-install-root="$DESKINVOLVE_TOOLS/installed-x64"
   ln -sfn "$DESKINVOLVE_TOOLS/installed-x64/x64-osx" "$VCPKG_ROOT/installed/x64-osx"
   cd "$BUILD"
   ```
   The host triplet matters: `vcpkg.json` asks for FFmpeg only for the host on a Mac, so without `--host-triplet x64-osx` the Intel build has no FFmpeg. If `installed/x64-osx` is already a folder, remove it before the `ln` line. Run it with the Command Line Tools selected (`xcode-select -p`). Versions we got: aom 3.14.1, FFmpeg 7.1.6, libjpeg-turbo 3.2.0, libvpx 1.15.2, libyuv 1857, opus 1.5.2.

### Build
```
mac/bridge.sh COMMIT
mac/release-commit.sh app arm64 COMMIT
mac/verify.sh ~/deskinvolve-toolchain/release/FILE.dmg arm64 COMMIT
```
- `bridge.sh` makes the generated Rust/Flutter bridge files, once per commit. For the Intel image, use `x86_64`. Version 1.0.0 was two apps: use `support` or `team` instead of `app` for its commits.
- `release-universal.sh app COMMIT` makes one image for both chips, `...-universal.dmg`, from the same bridge files. Check it with `verify.sh FILE.dmg universal COMMIT`; without Rosetta the Intel half is not started.
- The release scripts compile one chip at a time in `~/deskinvolve-toolchain/target-release` (`CARGO_TARGET_DIR`), keep its two finished programs in `parts-release` and delete the compile folder before the next chip. After a stop, run the same command again: finished chips are not compiled a second time.
- The image holds `Contents/Resources/THIRD-PARTY-LICENCES.txt`, the licence texts of everything bundled, written by `deskinvolve/licences.py` from the build's own caches. A library without a text stops the build. `licences.py` needs Python 3.11 or newer and stops with that sentence on an older one.
- `release-commit.sh` accepts a commit on `origin/deskinvolve-apps`. For another branch, set `BRANCH`.
- It overwrites `/Users/Shared/deskinvolve-src` and `/Users/Shared/deskinvolve-build`. Run one build at a time.
- `bridge.sh` and the release scripts delete or overwrite a build folder only if it is missing, empty, or one they made themselves (`mac/guard.sh`). A folder left by an older version of these scripts has no marker: delete it yourself once.
- Result: `DeskInvolve-VERSION-COMMIT12-ARCH.dmg` (ARCH: `arm64`, `x86_64` or `universal`) in `~/deskinvolve-toolchain/release` (`OUT` changes it), with its SHA-256 printed.
- `verify.sh` ends with `ALL OK`. It starts the app once, so checking the Intel image on an Apple chip Mac needs Rosetta. It expects the official server name and the official keys, as `windows/check_app.py` does: a build with your own keys fails these two checks. `verify.sh` also fails on a path into a home folder, and ends with `NOT ALL CHECKED` if a check could not be run on your computer.

## Windows

### What you need
- Windows 11, or Windows 10 22H2, on 64-bit Intel or AMD (not ARM, not S mode), with Smart App Control off already (do not switch it off for this; use another computer).
- 8 GB memory or more, 60 GB free on the drive, internet, and permission to install programs.

`setup.ps1` installs, after asking for each: Git 2.56.1, Python 3.12.10, Visual Studio 2022 C++ Build Tools (Microsoft's current 17.x) with Windows SDK 26100, LLVM 15.0.6, Flutter 3.24.5 and 3.22.3, Rust 1.75 (rustup 1.29.4), vcpkg at the commit above, NuGet 6.14.0. Read and accept each licence yourself. Exact values are in `windows/versions.ps1` and `windows/setup.ps1`. It does not change Windows security settings.

### Steps
1. Get the folder; Git is not needed. On the [repository page](https://github.com/softwareswebinvolve/deskinvolve-app) choose the branch `deskinvolve-apps`, then **Code**, **Download ZIP**. Unzip it and copy `deskinvolve\build\windows` to `C:\deskinvolve-tools` (the scripts require this place). Read the scripts. Then, in **Windows PowerShell** (not as administrator), remove the downloaded-file mark:
   ```
   Get-ChildItem C:\deskinvolve-tools | Unblock-File
   ```
2. Check that the scripts parse:
   ```
   foreach ($f in 'versions','setup','build') { $e = $null; [void][Management.Automation.Language.Parser]::ParseFile("C:\deskinvolve-tools\$f.ps1", [ref]$null, [ref]$e); if ($e) { "$f : PROBLEM"; $e } else { "$f : OK" } }
   ```
3. Look only, install nothing:
   ```
   powershell -NoProfile -ExecutionPolicy RemoteSigned -File C:\deskinvolve-tools\setup.ps1 -CheckOnly
   ```
4. Run the same line without `-CheckOnly`. It limits `C:\deskinvolve` and `C:\deskinvolve-tools` to your account. Restart if asked and run it again. It ends with **Ready**.
5. Build:
   ```
   $env:DESKINVOLVE_SERVER_KEY = 'UOiPW3uUBOUZRSGGKR1EFWdkchDFxDhauuYyZliGWlo='
   $env:DESKINVOLVE_UPDATE_KEY = 'PqxzIbLDB9h8E4JFXeYakwhI5bdjSrRWoaWzQM1WdJY='
   powershell -NoProfile -ExecutionPolicy RemoteSigned -File C:\deskinvolve-tools\build.ps1 -Commit COMMIT -OneApp
   ```
   For a commit of version 1.0.0 use `-Flavour support` or `-Flavour team` instead of `-OneApp`. At least 25 GB must be free.

It ends with **Done** and a folder under `C:\deskinvolve\out` holding the `-unsigned.exe`, the `-unsigned.msi`, `SHA256SUMS.txt`, `COMMIT.txt` and `build.log`. On **BUILD FAILED**, read `build.log`.

To remove everything, delete `C:\deskinvolve` and `C:\deskinvolve-tools` and uninstall the programs you no longer need.
