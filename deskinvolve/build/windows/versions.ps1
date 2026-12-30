# Shared by setup.ps1 and build.ps1. Tool versions follow upstream RustDesk 1.5.5
# (.github/workflows/flutter-build.yml and bridge.yml). build.ps1 stops if a commit needs others.
$ErrorActionPreference = 'Stop'
Set-StrictMode -Version 2

$V = @{
    LLVM = '15.0.6'; FLUTTER = '3.24.5'; BRIDGE_FLUTTER = '3.22.3'; RUST = '1.75'
    VCPKG = '9e593bb18ea69cc5095e012465dcd675a822ed0d'
    CARGO_EXPAND = '1.0.95'; BRIDGE = '1.80.1'
}
$VsComponents = @(
    'Microsoft.VisualStudio.Workload.VCTools'
    'Microsoft.VisualStudio.Component.VC.Tools.x86.x64'
    'Microsoft.VisualStudio.Component.VC.CMake.Project'
    'Microsoft.VisualStudio.Component.VC.ATL'
    'Microsoft.VisualStudio.Component.Windows11SDK.26100'
    'Microsoft.VisualStudio.Component.NuGet.BuildTools'
)

function Stop-Here($Text) { Write-Host "`nSTOPPED: $Text" -ForegroundColor Red; exit 1 }
function Say($Text) { Write-Host "`n== $Text" -ForegroundColor Cyan }

# Runs a program, shows and logs its output, and stops if it fails. Quote arguments such as '--' or
# '-p:Name=Value': PowerShell would otherwise drop or split them on the way through this function.
function Run {
    $program = $args[0]
    $rest = @($args | Select-Object -Skip 1)
    # Build tools write normal progress to the error stream; only the exit code counts.
    $ErrorActionPreference = 'Continue'
    $global:LASTEXITCODE = -1 # stays -1 if the program cannot be started at all
    & $program @rest 2>&1 | ForEach-Object { "$_" } | Out-Host
    if ($LASTEXITCODE -ne 0) { throw "$program failed with code $LASTEXITCODE" }
}

# Downloads over HTTPS and refuses the file if its SHA-256 is not the expected one.
function Get-Checked($Url, $File, $Sha256) {
    if (-not (Test-Path $File)) {
        Write-Host "Downloading $Url"
        Run curl.exe --silent --show-error --fail --location --proto '=https' --proto-redir '=https' --retry 3 --output "$File.partial" $Url
        Move-Item "$File.partial" $File
    }
    $actual = (Get-FileHash $File -Algorithm SHA256).Hash
    if ($actual -ne $Sha256) { throw "$File has the wrong SHA-256. Expected $Sha256, got $actual. Delete the file and try again." }
}

# Path of a Visual Studio 2022 (Build Tools or full) that has everything we need, or nothing.
function Find-VisualStudio {
    $vswhere = "${env:ProgramFiles(x86)}\Microsoft Visual Studio\Installer\vswhere.exe"
    if (-not (Test-Path $vswhere)) { return }
    # The workload has another name in the full Visual Studio, so only components are required here.
    $need = $VsComponents | Where-Object { $_ -notmatch 'Workload|NuGet' }
    & $vswhere -products '*' -version '[17.0,18.0)' -latest -requires $need -property installationPath
}

function Find-Git {
    foreach ($p in "$env:ProgramFiles\Git", "$env:LOCALAPPDATA\Programs\Git") {
        if (Test-Path "$p\cmd\git.exe") { return $p }
    }
}

function Find-Python {
    foreach ($p in "$env:LOCALAPPDATA\Programs\Python\Python312", "$env:ProgramFiles\Python312") {
        if (Test-Path "$p\python.exe") { return "$p\python.exe" }
    }
}

# Flutter links each plugin into the build folder. Its symbolic links need administrator rights or
# Developer Mode. A directory junction does the same job without either, so our own copy of Flutter
# falls back to one. Nothing in Windows is changed.
function Enable-Junctions($FlutterDir) {
    $file = "$FlutterDir\packages\flutter_tools\lib\src\flutter_plugins.dart"
    $text = [IO.File]::ReadAllText($file)
    if ($text.Contains("'mklink', '/J'")) { return }
    $crlf = $text.Contains("`r`n"); $text = $text.Replace("`r`n", "`n")
    $old = "    } on FileSystemException catch (e) {`n      handleSymlinkException("
    $new = @"
    } on FileSystemException catch (e) {
      // DeskInvolve: a directory junction does the same job and needs no administrator rights.
      if (globals.platform.isWindows &&
          globals.processManager.runSync(<String>[
            'cmd', '/c', 'mklink', '/J',
            globals.fs.path.normalize(link.path), globals.fs.path.normalize(path),
          ]).exitCode == 0) {
        continue;
      }
      handleSymlinkException(
"@.Replace("`r`n", "`n")
    if ([regex]::Matches($text, [regex]::Escape($old)).Count -ne 1) { throw "$file is not as expected; the junction patch does not fit" }
    $text = $text.Replace($old, $new)
    if ($crlf) { $text = $text.Replace("`n", "`r`n") }
    [IO.File]::WriteAllText($file, $text)
    # Makes Flutter rebuild its own tool with the change.
    foreach ($f in 'snapshot', 'stamp') { Remove-Item "$FlutterDir\bin\cache\flutter_tools.$f" -ErrorAction SilentlyContinue }
}

# Settings for this window only. Nothing is written to the Windows environment.
function Set-ToolPaths($Root) {
    $git = Find-Git
    $env:RUSTUP_HOME = "$Root\rustup"; $env:CARGO_HOME = "$Root\cargo"; $env:PUB_CACHE = "$Root\pub-cache"
    $env:VCPKG_ROOT = "$Root\vcpkg"; $env:VCPKG_DISABLE_METRICS = '1'
    $env:VCPKG_DEFAULT_BINARY_CACHE = "$Root\vcpkg-cache"; $env:VCPKG_DEFAULT_HOST_TRIPLET = 'x64-windows-static'
    $env:LIBCLANG_PATH = "$Root\llvm\bin"; $env:FLUTTER_SUPPRESS_ANALYTICS = 'true'
    $env:Path = "$Root\cargo\bin;$Root\flutter\bin;$Root\llvm\bin;$Root\bin;$git\cmd;$env:Path"
}

# --- Folder protection. A folder directly on C:\ can normally be changed by every user of the
# laptop, and some tools are installed as administrator, so our folders are limited to three identities. ---
function Get-OurSids { @([Security.Principal.WindowsIdentity]::GetCurrent().User.Value, 'S-1-5-32-544', 'S-1-5-18') } # you, Administrators, SYSTEM

# Returns what is wrong with a folder's protection, or nothing.
function Get-FolderProblem($Path) {
    $item = Get-Item -LiteralPath $Path -Force
    if ($item.Attributes -band [IO.FileAttributes]::ReparsePoint) { return 'it is a link to another place' }
    $sid = [Security.Principal.SecurityIdentifier]
    $acl = [IO.Directory]::GetAccessControl($Path)
    $ours = Get-OurSids
    if ($acl.GetOwner($sid).Value -notin $ours) { return 'it belongs to another user' }
    if (-not $acl.AreAccessRulesProtected) { return 'it still takes over permissions from the drive' }
    foreach ($rule in $acl.GetAccessRules($true, $true, $sid)) {
        if ($rule.AccessControlType -eq 'Allow' -and $rule.IdentityReference.Value -notin $ours) { return "$($rule.IdentityReference.Value) also has access" }
    }
}

function Protect-Folder($Path) {
    if (-not (Test-Path -LiteralPath $Path)) { New-Item -ItemType Directory $Path | Out-Null }
    $sid = [Security.Principal.SecurityIdentifier]
    $item = Get-Item -LiteralPath $Path -Force
    if ($item.Attributes -band [IO.FileAttributes]::ReparsePoint) { Stop-Here "$Path is a link to another place." }
    if ([IO.Directory]::GetAccessControl($Path).GetOwner($sid).Value -notin (Get-OurSids)) { Stop-Here "$Path was made by another user of this laptop. Rename or remove it first." }
    # A new, empty permission list: whatever was there before is replaced, not extended.
    $acl = New-Object Security.AccessControl.DirectorySecurity
    $acl.SetAccessRuleProtection($true, $false)
    foreach ($id in Get-OurSids) {
        $acl.AddAccessRule((New-Object Security.AccessControl.FileSystemAccessRule((New-Object $sid $id), 'FullControl', 'ContainerInherit,ObjectInherit', 'None', 'Allow')))
    }
    [IO.Directory]::SetAccessControl($Path, $acl)
    $problem = Get-FolderProblem $Path
    if ($problem) { Stop-Here "$Path could not be protected: $problem." }
}
