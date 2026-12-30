<#
Builds one commit of the public app repository for Windows x64 and writes SHA256SUMS.txt.
The steps follow the windows-x64 job in .github/workflows/deskinvolve-build.yml. Nothing is signed
or uploaded. It needs no administrator rights.

Usage:  build.ps1 -Commit <40 characters> [-Flavour support|team | -OneApp] [-BridgeDir FOLDER]
  -BridgeDir  use ready bridge files instead of generating them. The folder must hold COMMIT.txt
              with the same commit. They must come from Flutter 3.22.3 (upstream's "bridge-artifact").
  -Flavour    builds one of our two apps; without it, the unchanged base
  -OneApp     builds the one app for both roles, from a commit that no longer has flavours
Our own apps need two public keys in DESKINVOLVE_SERVER_KEY and DESKINVOLVE_UPDATE_KEY.
#>
param(
    [Parameter(Mandatory)][ValidatePattern('^[0-9a-f]{40}$')][string]$Commit,
    [ValidateSet('', 'support', 'team')][string]$Flavour = '',
    [switch]$OneApp,
    [string]$BridgeDir = '',
    [ValidatePattern('^[A-Za-z]:\\[A-Za-z0-9_-]{1,20}$')][string]$Root = 'C:\deskinvolve'
)
. "$PSScriptRoot\versions.ps1"
$ProgressPreference = 'SilentlyContinue'
$Repo = 'https://github.com/softwareswebinvolve/deskinvolve-app.git'

# The names set by deskinvolve/identity.py in the app repository.
if ($OneApp -and $Flavour) { Stop-Here 'Use -Flavour or -OneApp, not both.' }
$Own = $OneApp -or [bool]$Flavour
$AppExe = @{ '' = $(if ($OneApp) { 'DeskInvolve.exe' } else { 'rustdesk.exe' }); support = 'DeskInvolveSupport.exe'; team = 'DeskInvolve.exe' }[$Flavour]
if ($Own) {
    foreach ($k in 'DESKINVOLVE_SERVER_KEY', 'DESKINVOLVE_UPDATE_KEY') {
        if (-not [Environment]::GetEnvironmentVariable($k)) { Stop-Here "Set $k first (a public key)." }
    }
}
$env:DESKINVOLVE_FLAVOUR = $Flavour
$env:DESKINVOLVE_SOURCE_COMMIT = $Commit
foreach ($folder in $PSScriptRoot, $Root) {
    if (-not (Test-Path $folder)) { Stop-Here "$folder is missing. Run setup.ps1 first." }
    $problem = Get-FolderProblem $folder
    if ($problem) { Stop-Here "$folder is not protected: $problem. Run setup.ps1 again, with the same Windows account." }
}
$vsPath = Find-VisualStudio
$ready = $vsPath -and (Find-Git) -and (Find-Python)
foreach ($p in 'llvm\bin\clang.exe', 'flutter\ready.txt', 'cargo\bin\cargo.exe', 'vcpkg\vcpkg.exe', 'bin\nuget.exe') { $ready = $ready -and (Test-Path "$Root\$p") }
if (-not $ready) { Stop-Here 'Something is not installed. Run setup.ps1 first.' }
if ((Get-PSDrive $Root.Substring(0, 1)).Free -lt 25GB) { Stop-Here 'Less than 25 GB is free. Please free up space first.' }
Set-ToolPaths $Root
$env:RUSTUP_TOOLCHAIN = "$($V.RUST)-x86_64-pc-windows-msvc"

$src = "$Root\src"
$label = "$($Commit.Substring(0, 12))$(if ($Flavour) { "-$Flavour" })"
$out = "$Root\out\$label-$(Get-Date -Format yyyyMMdd-HHmmss)"
$app = "$out\app"
New-Item -ItemType Directory -Force $out, "$Root\vcpkg-cache" | Out-Null
Start-Transcript "$out\build.log" | Out-Null

try {
    Say 'Source code'
    if (-not (Test-Path "$src\.git")) { Run git clone --no-checkout $Repo $src }
    Set-Location $src
    # Long paths for this copy only; the Windows setting stays as it is.
    Run git config core.longpaths true
    Run git config core.autocrlf false
    # Ask GitHub only for a commit that is not here yet, and forgive short network failures.
    foreach ($try in 1..4) {
        $have = "$(git rev-parse --verify --quiet "$Commit^{commit}")" -eq $Commit
        if ($have) { break }
        if ($try -eq 4) { Run git fetch --quiet origin; break }
        git fetch --quiet origin
        if ($LASTEXITCODE -ne 0) { Start-Sleep 20 }
    }
    Run git checkout --quiet --force --detach $Commit
    Run git submodule sync --recursive
    Run git submodule update --init --recursive --force
    if ((git rev-parse HEAD) -ne $Commit) { throw 'the wrong commit was checked out' }
    # A commit has two flavours or one app. The wrong switch would build something nobody checked.
    if ($Own) {
        $flavoured = [IO.File]::ReadAllText("$src\libs\hbb_common\build_brand.rs").Contains('DESKINVOLVE_FLAVOUR')
        if ($OneApp -and $flavoured) { throw 'this commit still has two flavours; use -Flavour' }
        if ($Flavour -and -not $flavoured) { throw 'this commit has no flavours any more; use -OneApp' }
    }
    # The checkout has put every file back. Remove what an earlier build of the other app left.
    foreach ($old in '.deskinvolve-identity', 'flutter\build') { if (Test-Path $old) { Remove-Item $old -Recurse -Force } }

    $yml = Get-Content .github\workflows\flutter-build.yml -Raw
    $bridgeYml = Get-Content .github\workflows\bridge.yml -Raw
    foreach ($pair in @(
            @($yml, 'SCITER_RUST_VERSION', $V.RUST), @($yml, 'LLVM_VERSION', $V.LLVM), @($yml, 'FLUTTER_VERSION', $V.FLUTTER),
            @($yml, 'VCPKG_COMMIT_ID', $V.VCPKG), @($bridgeYml, 'CARGO_EXPAND_VERSION', $V.CARGO_EXPAND), @($bridgeYml, 'FLUTTER_RUST_BRIDGE_VERSION', $V.BRIDGE))) {
        if ($pair[0] -notmatch "(?m)^  $($pair[1]): `"([^`"]+)`"") { throw "$($pair[1]) not found in this commit" }
        if ($Matches[1] -ne $pair[2]) { throw "this commit needs $($pair[1]) $($Matches[1]), but $($pair[2]) is installed; update versions.ps1 and setup.ps1" }
    }
    if ($yml -notmatch '(?m)^  VERSION: "([^"]+)"') { throw 'VERSION not found' }
    $upstream = $Matches[1]
    # Our own version names the files and is what Windows shows and compares. `--version` stays
    # upstream's, because both sides of a connection use it to agree on features.
    $version = $upstream
    if ($Own) {
        if ([IO.File]::ReadAllText("$src\src\our_update.rs") -notmatch '(?m)^pub const RELEASE: &str = "(\d+\.\d+\.\d+)";') { throw 'RELEASE not found in src\our_update.rs' }
        $version = $Matches[1]
    }

    Say 'Libraries (the first time takes an hour or more)'
    Run "$Root\vcpkg\vcpkg.exe" install --triplet x64-windows-static "--x-install-root=$Root\vcpkg\installed" --clean-buildtrees-after-build --clean-packages-after-build
    # hwcodec keeps a copy of FFmpeg and does not notice a new one.
    Run cargo clean --release -p hwcodec

    Say 'Bridge files'
    $bridgeFiles = 'src\bridge_generated.rs', 'src\bridge_generated.io.rs', 'flutter\lib\generated_bridge.dart', 'flutter\lib\generated_bridge.freezed.dart'
    if ($BridgeDir) {
        if ((Get-Content "$BridgeDir\COMMIT.txt" -Raw).Trim() -ne $Commit) { throw 'the bridge files belong to another commit' }
        foreach ($f in $bridgeFiles) { Copy-Item "$BridgeDir\$f" $f -Force }
    } else {
        if (-not (Test-Path "$Root\flutter-bridge\ready.txt")) { throw 'Flutter for the bridge is missing; run setup.ps1' }
        $keepPath = $env:Path
        Enable-Junctions "$Root\flutter-bridge"
        $env:Path = "$Root\flutter-bridge\bin;$env:Path"
        Run cargo install cargo-expand --version $V.CARGO_EXPAND --locked
        Run cargo install flutter_rust_bridge_codegen --version $V.BRIDGE --features uuid --locked
        # As upstream's bridge.yml: Flutter 3.22.3 needs an older extended_text.
        $spec = "$src\flutter\pubspec.yaml"
        [IO.File]::WriteAllText($spec, [IO.File]::ReadAllText($spec).Replace('extended_text: 14.0.0', 'extended_text: 13.0.0'))
        Run git apply .github/patches/flutter_3.22_bridge_pubspec.lock.diff
        Push-Location flutter; Run flutter.bat pub get --enforce-lockfile; Pop-Location
        Run flutter_rust_bridge_codegen --rust-input ./src/flutter_ffi.rs --dart-output ./flutter/lib/generated_bridge.dart --c-output ./flutter/macos/Runner/bridge_generated.h --llvm-path "$Root\llvm"
        Run git checkout --quiet '--' flutter
        $env:Path = $keepPath
    }
    foreach ($f in $bridgeFiles) { if (-not (Test-Path $f)) { throw "$f was not made" } }

    Say 'Flutter'
    $dl = "$Root\downloads"
    Enable-Junctions "$Root\flutter"
    if (-not (Test-Path "$Root\flutter\patched.txt")) {
        # RustDesk's engine build, https://github.com/flutter/flutter/issues/155685
        Run flutter.bat precache --windows
        Get-Checked 'https://github.com/rustdesk/engine/releases/download/main/windows-x64-release.zip' "$dl\windows-x64-release.zip" 'ec8cabf36ee4ff24c8d98de25b00e70781eb03876265aee84d0fe554a110036e'
        Expand-Archive "$dl\windows-x64-release.zip" "$dl\engine" -Force
        Copy-Item "$dl\engine\*" "$Root\flutter\bin\cache\artifacts\engine\windows-x64-release\" -Recurse -Force
        Run git -C "$Root\flutter" apply "$src\.github\patches\flutter_3.24.4_dropdown_menu_enableFilter.diff"
        Set-Content "$Root\flutter\patched.txt" 'engine and dropdown patch'
    }
    Push-Location flutter; Run flutter.bat pub get --enforce-lockfile; Pop-Location

    Say 'The app (30 minutes or more)'
    $venv = "$Root\python"
    if (-not (Test-Path "$venv\Scripts\python.exe")) { Run (Find-Python) -m venv $venv }
    $python = "$venv\Scripts\python.exe"
    if ($Own) {
        Run $python deskinvolve\identity.py
        # The file properties of the app and of the single-file program come from the first two;
        # the lock file has to agree, because everything is built with --locked.
        foreach ($pair in @(@("$src\flutter\pubspec.yaml", '(?m)^version: [^\r\n+]+', "version: $version"), @("$src\libs\portable\Cargo.toml", '(?m)^version = "[^"]+"', "version = `"$version`""), @("$src\Cargo.lock", '(?m)(?<=^name = "rustdesk-portable-packer"\r?\n)version = "[^"]+"', "version = `"$version`""))) {
            $text = [IO.File]::ReadAllText($pair[0])
            if ([regex]::Matches($text, $pair[1]).Count -ne 1) { throw "version not found in $($pair[0])" }
            [IO.File]::WriteAllText($pair[0], [regex]::Replace($text, $pair[1], $pair[2]))
        }
    }
    # Flutter's package tool crashes when pub.dev does not answer. What is compiled stays, so a second try is cheap.
    try { Run $python build.py --portable --flutter --skip-portable-pack --hwcodec --vram } catch {
        Write-Host "First try: $_. Trying once more."
        Start-Sleep 20
        Run $python build.py --portable --flutter --skip-portable-pack --hwcodec --vram
    }
    $release = "$src\flutter\build\windows\x64\runner\Release"
    if (-not (Test-Path "$release\$AppExe")) { throw "$AppExe was not built" }
    Copy-Item $release $app -Recurse
    # This library holds Microsoft sample code (MS-PL), and our apps never load it: not packaged.
    if ($Own -and (Test-Path "$app\dylib_virtual_display.dll")) { Remove-Item "$app\dylib_virtual_display.dll" -Force }
    # The licence texts of everything bundled, before the folder is checked and packed. It stops the
    # build if a library has no text. It reads only what is here, and the single-file program is
    # compiled later, so its libraries are fetched first.
    if ($Own) {
        Run cargo fetch --locked --target x86_64-pc-windows-msvc
        Run $python deskinvolve\licences.py $app --flutter-dir "$src\flutter" --out "$app\THIRD-PARTY-LICENCES.txt"
    }
    if ($Own) { Run $python "$PSScriptRoot\check_app.py" $app }

    Say "Upstream's drivers and window helper"
    # Virtual display and remote printer: neither of our apps offers them in version one.
    if (-not $Own) {
        Get-Checked 'https://github.com/rustdesk-org/rdev/releases/download/usbmmidd_v2/usbmmidd_v2.zip' "$dl\usbmmidd_v2.zip" '629b51e9944762bae73948171c65d09a79595cf4c771a82ebc003fbba5b24f51'
        Get-Checked 'https://github.com/rustdesk/hbb_common/releases/download/driver/rustdesk_printer_driver_v4-1.4.zip' "$dl\printer_driver.zip" 'c4cf4d3b48c4d9079b243edc43bb1db03b076282bc259c9f49883e9db20fa8b5'
        Get-Checked 'https://github.com/rustdesk/hbb_common/releases/download/driver/printer_driver_adapter.zip' "$dl\printer_adapter.zip" 'e90e5d52c8807b4c6293c78a52479338715e0bf396b1b34802777b8c452e6781'
        $parts = "$out\parts"
        foreach ($z in 'usbmmidd_v2', 'printer_driver', 'printer_adapter') { Expand-Archive "$dl\$z.zip" $parts }
        New-Item -ItemType Directory "$app\usbmmidd_v2", "$app\drivers" | Out-Null
        Get-ChildItem "$parts\usbmmidd_v2" | Where-Object { $_.Name -notin 'Win32', 'deviceinstaller64.exe', 'deviceinstaller.exe', 'usbmmidd.bat' } | Copy-Item -Destination "$app\usbmmidd_v2" -Recurse
        Copy-Item "$parts\rustdesk_printer_driver_v4-1.4" "$app\drivers\RustDeskPrinterDriver" -Recurse
        Copy-Item "$parts\printer_driver_adapter.dll" $app
    }

    $msbuild = "$vsPath\MSBuild\Current\Bin\MSBuild.exe"
    # Only for privacy mode on the controlled computer, which our Support app refuses.
    if (-not $Own) {
        $top = "$Root\topmost"
        if (-not (Test-Path "$top\.git")) { Run git clone https://github.com/rustdesk-org/RustDeskTempTopMostWindow $top }
        Run git -C $top checkout --quiet --force ecd8d6a139eee76845ea66423fb739af450fda90
        # Upstream uses toolset v142 here; v143 saves installing a second compiler.
        Run $msbuild "$top\WindowInjection\WindowInjection.vcxproj" '-p:Configuration=Release' '-p:Platform=x64' '-p:TargetVersion=Windows10' '-p:PlatformToolset=v143'
        Copy-Item "$top\WindowInjection\x64\Release\WindowInjection.dll" $app
    }

    Say 'Does the app start and report its version?'
    $reported = (& "$app\$AppExe" --version | Out-String).Trim()
    if ($LASTEXITCODE -ne 0 -or $reported -cne $upstream) { throw "the app reported '$reported', expected '$upstream'" }
    Write-Host $reported

    Say 'Single-file program'
    $res = Get-ChildItem flutter\build -Recurse -Filter Runner.res | Select-Object -First 1
    if (-not $res) { throw 'Runner.res not found' }
    Copy-Item $res.FullName libs\portable\Runner.res -Force
    $manifest = "$src\res\manifest.xml"
    [IO.File]::WriteAllLines($manifest, [string[]]@([IO.File]::ReadAllLines($manifest) | Where-Object { $_ -notmatch 'dpiAware' }))
    Push-Location libs\portable
    # Upstream asks for any "brotli"; ours is one exact, hash-checked version. Stop if upstream adds more.
    $wanted = @(Get-Content requirements.txt | ForEach-Object { $_.Trim() } | Where-Object { $_ -and $_ -notmatch '^#' })
    if ($wanted.Count -ne 1 -or $wanted[0] -notmatch '^brotli\b') { throw "requirements.txt changed: $wanted" }
    Run $python -m pip install --disable-pip-version-check --isolated --no-deps --only-binary ':all:' --require-hashes -r "$PSScriptRoot\python-requirements.txt"
    Run $python generate.py -f $app -o . -e "$app\$AppExe"
    Pop-Location
    $name = [IO.Path]::GetFileNameWithoutExtension($AppExe)
    Copy-Item target\release\rustdesk-portable-packer.exe "$out\$name-$version-x86_64-$label-unsigned.exe"

    Say 'Installer (msi)'
    Push-Location res\msi
    # The unpatched app is called RustDesk in the installer; ours need their own name and side.
    $named = @()
    if ($Own) { $named = '--app-name', $name, '--manufacturer', 'Webinvolve', '--conn-type', @{ '' = 'both'; support = 'incoming'; team = 'outgoing' }[$Flavour] }
    Run $python preprocess.py --arp @named -v $version -d $app
    Run nuget.exe restore msi.sln
    Run $msbuild msi.sln '-p:Configuration=Release' '-p:Platform=x64' '-p:TargetVersion=Windows10'
    $msi = @(Get-ChildItem Package\bin\*\Release\en-us\Package.msi | Sort-Object LastWriteTime -Descending)
    Pop-Location
    if (-not $msi) { throw 'no msi was made' }
    # The Support app must not register deskinvolve:// links.
    $db = (New-Object -ComObject WindowsInstaller.Installer).OpenDatabase($msi[0].FullName, 0)
    $view = $db.OpenView("SELECT ``Key`` FROM ``Registry`` WHERE ``Name`` = 'URL Protocol'"); $view.Execute()
    $links = $null -ne $view.Fetch(); $view.Close()
    [void][Runtime.InteropServices.Marshal]::ReleaseComObject($view); [void][Runtime.InteropServices.Marshal]::ReleaseComObject($db)
    if ($links -ne ($Flavour -ne 'support')) { throw "link type in the msi: $links, which is wrong for '$Flavour'" }
    Copy-Item $msi[0].FullName "$out\$name-$version-x86_64-$label-unsigned.msi"

    if ($Own) {
        Say 'Do all files carry our version?'
        $db = (New-Object -ComObject WindowsInstaller.Installer).OpenDatabase($msi[0].FullName, 0)
        $view = $db.OpenView("SELECT ``Value`` FROM ``Property`` WHERE ``Property`` = 'ProductVersion'"); $view.Execute()
        $found = @($view.Fetch().StringData(1)); $view.Close()
        [void][Runtime.InteropServices.Marshal]::ReleaseComObject($view); [void][Runtime.InteropServices.Marshal]::ReleaseComObject($db)
        foreach ($file in "$app\$AppExe", "$out\$name-$version-x86_64-$label-unsigned.exe") { $info = (Get-Item $file).VersionInfo; $found += $info.FileVersion, $info.ProductVersion }
        Write-Host ($found -join ', ')
        foreach ($f in $found) { if ("$f" -notmatch "^$([regex]::Escape($version))(\D|$)") { throw "version '$f', expected '$version'" } }

        Say 'Are the finished files clean?'
        # The exe packs the folder checked above, so its own code is left. The msi is unpacked, not installed.
        $env:CHECK_PACKED = '1'
        Run $python "$PSScriptRoot\check_app.py" "$out\$name-$version-x86_64-$label-unsigned.exe"
        $env:CHECK_PACKED = $null
        $unpack = Start-Process msiexec.exe -Wait -PassThru -ArgumentList '/a', "`"$out\$name-$version-x86_64-$label-unsigned.msi`"", '/qn', "TARGETDIR=`"$out\msi-content`""
        if ($unpack.ExitCode -ne 0) { throw "the msi could not be unpacked: $($unpack.ExitCode)" }
        Run $python "$PSScriptRoot\check_app.py" "$out\msi-content"
    }

    Say 'Checksums'
    # Same format as sha256sum: hash, two spaces, name, LF.
    $lines = Get-ChildItem $out -File | Where-Object { $_.Extension -in '.exe', '.msi' } | Sort-Object Name | ForEach-Object { "$((Get-FileHash $_.FullName -Algorithm SHA256).Hash.ToLower())  $($_.Name)" }
    [IO.File]::WriteAllText("$out\SHA256SUMS.txt", (($lines -join "`n") + "`n"))
    [IO.File]::WriteAllText("$out\COMMIT.txt", "$Commit`n")
    $lines | Write-Host
    Say "Done. Files are in $out"
} catch {
    Write-Host "`nBUILD FAILED: $_" -ForegroundColor Red
    Write-Host "The log is in $out\build.log"
    exit 1
} finally {
    Set-Location $PSScriptRoot
    Stop-Transcript | Out-Null
}
