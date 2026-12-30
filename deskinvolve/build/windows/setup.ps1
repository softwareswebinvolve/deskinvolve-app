<#
Prepares a Windows 10/11 x64 laptop for building DeskInvolve. Safe to run again: finished steps are
skipped. It asks before every install. It does not change Windows security settings, create
accounts, open remote access, or accept a licence for you.
Usage: see README.md.   -CheckOnly   only look, install nothing
#>
param([string]$Root = 'C:\deskinvolve', [switch]$CheckOnly)
. "$PSScriptRoot\versions.ps1"
$ProgressPreference = 'SilentlyContinue'
if ($Root -notmatch '^[A-Za-z]:\\[A-Za-z0-9_-]{1,20}$') { Stop-Here 'Use a short folder directly on a drive, such as C:\deskinvolve.' }
$NeedGB = 60

function Ask($What, $Size) {
    if ($CheckOnly) { Write-Host "MISSING: $What ($Size)" -ForegroundColor Yellow; return $false }
    $answer = Read-Host "`nInstall $What ($Size)? Type y and press Enter to agree"
    if ($answer -ne 'y') { Stop-Here "$What is needed. Nothing was installed for this step. Run the script again when ready." }
    return $true
}
function Have($What) { Write-Host "OK: $What" -ForegroundColor Green }

# --- 1. This laptop ---
Say 'Checking this laptop'
$os = Get-CimInstance Win32_OperatingSystem
$build = [int]$os.BuildNumber
Write-Host "$($os.Caption), build $build, processor type $env:PROCESSOR_ARCHITECTURE"
if ($env:PROCESSOR_ARCHITECTURE -ne 'AMD64') { Stop-Here 'This needs a normal 64-bit Intel or AMD laptop, and the 64-bit PowerShell.' }
if ($build -lt 19045) { Stop-Here 'Windows is too old. Update to Windows 10 22H2 or Windows 11 first (Settings, Windows Update).' }
if ($build -lt 22000) { Write-Host 'Note: Windows 10 gets security updates only with Extended Security Updates. Windows 11 is better.' -ForegroundColor Yellow }
$ram = [math]::Round((Get-CimInstance Win32_ComputerSystem).TotalPhysicalMemory / 1GB)
if ($ram -lt 8) { Stop-Here "This laptop has $ram GB of memory. At least 8 GB is needed, 16 GB is better." }
Have "memory $ram GB"

# Smart App Control blocks programs that were just built here. Never switch it off for this.
$sac = Get-ItemProperty 'HKLM:\SYSTEM\CurrentControlSet\Control\CI\Policy' -ErrorAction SilentlyContinue
if ($sac -and $sac.PSObject.Properties['VerifiedAndReputablePolicyState'] -and $sac.VerifiedAndReputablePolicyState -eq 1) {
    Stop-Here 'Smart App Control is on, and it blocks freshly built programs. Please keep it on and use another laptop.'
}
$drive = Get-PSDrive $Root.Substring(0, 1)
$free = [math]::Floor($drive.Free / 1GB)
$used = 0
if (Test-Path $Root) {
    # Measure-Object returns nothing for an empty folder, and strict mode then refuses .Sum.
    $size = Get-ChildItem $Root -Recurse -File -Force -ErrorAction SilentlyContinue | Measure-Object Length -Sum
    if ($size) { $used = [math]::Floor($size.Sum / 1GB) }
}
Write-Host "Free on drive $($drive.Name): $free GB. Already used by our tools: $used GB."
if ($free + $used -lt $NeedGB) { Stop-Here "$NeedGB GB of free space is needed. Please free up $($NeedGB - $free - $used) GB more." }
Have 'free space'

Say 'Protecting our folders'
# Before anything is downloaded: only you, Administrators and SYSTEM may use these two folders.
if ($PSScriptRoot -ne 'C:\deskinvolve-tools') { Stop-Here 'Put this folder at C:\deskinvolve-tools, as in step 1 of README.md.' }
foreach ($folder in $PSScriptRoot, $Root) {
    if (-not $CheckOnly) { Protect-Folder $folder; Have $folder }
    elseif ((Test-Path $folder) -and -not (Get-FolderProblem $folder)) { Have $folder }
    else { Write-Host "TO DO: $folder will be limited to your account" -ForegroundColor Yellow }
}

$dl = "$Root\downloads"
if (-not $CheckOnly) { New-Item -ItemType Directory -Force $dl, "$Root\bin", "$Root\vcpkg-cache" | Out-Null }

# --- 2. Programs with their own installer window. You read and accept each licence there. ---
Say 'Git'
if (Find-Git) { Have 'Git' }
elseif (Ask 'Git 2.56.1' '75 MB download, about 0.4 GB') {
    Get-Checked 'https://github.com/git-for-windows/git/releases/download/v2.56.1.windows.2/Git-2.56.1.2-64-bit.exe' "$dl\git.exe" '4666c08263a3d9e2b2631cc27a4b4b4fac67ce9815470b8fe10219dc09bd8b1f'
    Write-Host 'The Git installer opens now. Keep every suggested choice and press Next until it finishes.'
    Start-Process "$dl\git.exe" -Wait
    if (-not (Find-Git)) { Stop-Here 'Git was not installed.' }
}

Say 'Python'
if (Find-Python) { Have 'Python 3.12' }
elseif (Ask 'Python 3.12.10' '27 MB download, about 0.2 GB') {
    Get-Checked 'https://www.python.org/ftp/python/3.12.10/python-3.12.10-amd64.exe' "$dl\python.exe" '67b5635e80ea51072b87941312d00ec8927c4db9ba18938f7ad2d27b328b95fb'
    Write-Host 'The Python installer opens now. Press "Install Now". No box needs to be ticked.'
    Start-Process "$dl\python.exe" -Wait
    if (-not (Find-Python)) { Stop-Here 'Python was not installed in its usual place.' }
}

Say 'Microsoft C++ Build Tools'
if (Find-VisualStudio) { Have 'Visual Studio 2022 with C++' }
elseif (Ask 'Microsoft Visual Studio 2022 Build Tools with C++' '3 GB download, about 11 GB') {
    Write-Host 'Microsoft licence: https://visualstudio.microsoft.com/license-terms/ . Read there whether your organisation may use the Build Tools.'
    # Microsoft publishes no SHA-256 for this always-current link, so its signature is checked instead.
    $vs = "$dl\vs_BuildTools.exe"
    Run curl.exe --silent --show-error --fail --location --proto '=https' --proto-redir '=https' --retry 3 --output $vs 'https://aka.ms/vs/17/release/vs_BuildTools.exe'
    $sign = Get-AuthenticodeSignature $vs
    if ($sign.Status -ne 'Valid' -or $sign.SignerCertificate.Subject -notmatch 'O=Microsoft Corporation(,|$)') { Stop-Here 'The Microsoft installer is not signed correctly.' }
    Write-Host 'The Microsoft installer opens now. Everything is already ticked: press "Install" and wait, 20 to 60 minutes.'
    $list = @('--wait'); foreach ($c in $VsComponents) { $list += '--add', $c }
    $done = Start-Process $vs -ArgumentList $list -Wait -PassThru
    if ($done.ExitCode -eq 3010) { Stop-Here 'Installed. Windows must restart: save your work, restart, then run this script again.' }
    if (-not (Find-VisualStudio)) { Stop-Here "The Build Tools are not complete (code $($done.ExitCode)). Run this script again." }
}

Say 'LLVM'
if ((Test-Path "$Root\llvm\bin\clang.exe") -and ((& "$Root\llvm\bin\clang.exe" --version | Out-String) -match "version $($V.LLVM)")) { Have "LLVM $($V.LLVM)" }
elseif (Ask "LLVM $($V.LLVM)" '291 MB download, about 2 GB') {
    # LLVM published no hash. This one was computed from the official file on 2026-12-29 and equals
    # the one in Microsoft's winget list. The file is unsigned, so Windows says "Unknown publisher".
    Get-Checked "https://github.com/llvm/llvm-project/releases/download/llvmorg-$($V.LLVM)/LLVM-$($V.LLVM)-win64.exe" "$dl\llvm.exe" '22e2f2c38be4c44db7a1e9da5e67de2a453c5b4be9cf91e139592a63877ac0a2'
    Write-Host "The LLVM installer opens now. Windows shows 'Unknown publisher' for it; its checksum was just verified."
    Write-Host "Choose 'Do not add LLVM to the system PATH' and keep the folder $Root\llvm."
    Start-Process "$dl\llvm.exe" -ArgumentList "/D=$Root\llvm" -Wait
    if (-not (Test-Path "$Root\llvm\bin\clang.exe")) { Stop-Here "LLVM was not installed in $Root\llvm." }
}

# --- 3. Tools that live only in our folder ---
if (-not $CheckOnly) { Set-ToolPaths $Root }

foreach ($f in @(
        @{ Dir = 'flutter'; Version = $V.FLUTTER; Sha = 'b8a7485acd3c6fb23a76b7ac09f89e8d93d62fbff7147c6f5f8c5686d949eeac' },
        @{ Dir = 'flutter-bridge'; Version = $V.BRIDGE_FLUTTER; Sha = 'fd7e3e4f4484a8608866bdb12d82051d34f525f80710e87ecae84f5104fc264d' })) {
    Say "Flutter $($f.Version)"
    if (Test-Path "$Root\$($f.Dir)\ready.txt") { Have "Flutter $($f.Version)"; continue }
    if (-not (Ask "Flutter $($f.Version)" '1.1 GB download, about 3.5 GB')) { continue }
    if (Test-Path "$Root\$($f.Dir)") { Stop-Here "$Root\$($f.Dir) is only half unpacked. Delete that folder and run this script again." }
    $zip = "$dl\flutter-$($f.Version).zip"
    Get-Checked "https://storage.googleapis.com/flutter_infra_release/releases/stable/windows/flutter_windows_$($f.Version)-stable.zip" $zip $f.Sha
    Write-Host 'Unpacking, this takes several minutes.'
    New-Item -ItemType Directory -Force "$Root\$($f.Dir)" | Out-Null
    Run tar.exe -xf $zip -C "$Root\$($f.Dir)" --strip-components 1
    Run "$Root\$($f.Dir)\bin\flutter.bat" --version
    Set-Content "$Root\$($f.Dir)\ready.txt" $f.Version
}

Say "Rust $($V.RUST)"
if ((Test-Path "$Root\cargo\bin\rustup.exe") -and (Test-Path "$Root\rustup\toolchains\$($V.RUST)-x86_64-pc-windows-msvc\bin\cargo.exe")) { Have "Rust $($V.RUST)" }
elseif (Ask "Rust $($V.RUST)" '0.3 GB download, about 1.5 GB') {
    Get-Checked 'https://static.rust-lang.org/rustup/archive/1.29.4/x86_64-pc-windows-msvc/rustup-init.exe' "$dl\rustup-init.exe" '0dc87b5146cae6cc2f7dd73ba0c44d5937cdbb50b3937d6a5bb3b9a8f303876b'
    Run "$dl\rustup-init.exe" -y --no-modify-path --profile minimal --default-toolchain "$($V.RUST)-x86_64-pc-windows-msvc" --component rustfmt
}

Say 'vcpkg'
if (Test-Path "$Root\vcpkg\vcpkg.exe") { Have 'vcpkg' }
elseif (Ask 'vcpkg (Microsoft library builder)' '0.5 GB now, up to 10 GB during the first build') {
    if (-not (Test-Path "$Root\vcpkg\.git")) { Run git clone https://github.com/microsoft/vcpkg "$Root\vcpkg" }
    Run git -C "$Root\vcpkg" checkout --quiet $V.VCPKG
    Run "$Root\vcpkg\bootstrap-vcpkg.bat" -disableMetrics
}

Say 'NuGet'
if (Test-Path "$Root\bin\nuget.exe") { Have 'NuGet' }
elseif (Ask 'NuGet 6.14.0' '9 MB') {
    # Hash computed from the official file on 2026-12-29; the Microsoft signature is checked as well.
    Get-Checked 'https://dist.nuget.org/win-x86-commandline/v6.14.0/nuget.exe' "$dl\nuget.exe" '92dbed160ddee0f64b901e907439e021211b428e57c089ecc12fc38dcc4bd9a5'
    if ((Get-AuthenticodeSignature "$dl\nuget.exe").Status -ne 'Valid') { Stop-Here 'nuget.exe is not signed correctly.' }
    Copy-Item "$dl\nuget.exe" "$Root\bin\nuget.exe"
}

if ($CheckOnly) { Say 'Check finished. Nothing was installed.' }
else { Say 'Ready. The laptop can now build DeskInvolve: see step 5 in README.md.' }
