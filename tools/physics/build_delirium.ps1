# Local Windows x64 build for Game. The SDK and generated binaries stay under .godot.
[CmdletBinding()]
param(
    [string] $SourcePath,
    [string] $ZigPath
)

$ErrorActionPreference = 'Stop'
$revision = '2ff3653bf97b6edf44e1572fbdea45a8fd4b871c'
$remote = 'https://github.com/lucsss86/Open-Delirium-PlusPlus.git'
$project = (Resolve-Path -LiteralPath (Join-Path $PSScriptRoot '../..')).Path
$install = Join-Path $project '.godot/luma_delirium'
$target = Join-Path $install 'target'
$release = Join-Path $target 'release'

function Invoke-DeliriumTool([string] $Executable, [string[]] $Arguments) {
    & $Executable @Arguments
    if ($LASTEXITCODE -ne 0) {
        throw "$Executable $($Arguments[0]) failed with exit code $LASTEXITCODE."
    }
}

if ($env:OS -ne 'Windows_NT' -or -not [Environment]::Is64BitOperatingSystem) {
    throw 'The local Delirium build requires Windows x64.'
}
$git = Get-Command git.exe -CommandType Application | Select-Object -First 1 -ExpandProperty Source
$cargo = Get-Command cargo.exe -CommandType Application | Select-Object -First 1 -ExpandProperty Source
if (-not $ZigPath) {
    $ZigPath = Join-Path $install 'compiler/ziglang/zig.exe'
    if (-not (Test-Path -LiteralPath $ZigPath -PathType Leaf)) {
        $ZigPath = Get-Command zig.exe -CommandType Application -ErrorAction SilentlyContinue |
            Select-Object -First 1 -ExpandProperty Source
    }
}
if (-not $ZigPath) {
    throw 'Pass -ZigPath with the path to zig.exe. See docs/game-collisions.md for a local compiler.'
}
$zig = (Resolve-Path -LiteralPath $ZigPath).Path
$zigVersion = Invoke-DeliriumTool $zig @('version')

# Resolve the x64 tools directly so a Developer Command Prompt is unnecessary.
$locator = Join-Path ${env:ProgramFiles(x86)} 'Microsoft Visual Studio/Installer/vswhere.exe'
if (-not (Test-Path -LiteralPath $locator -PathType Leaf)) {
    throw 'Visual Studio Installer (vswhere.exe) was not found. See docs/game-collisions.md.'
}
$visualStudio = Invoke-DeliriumTool $locator @('-latest', '-products', '*',
    '-requires', 'Microsoft.VisualStudio.Component.VC.Tools.x86.x64', '-property', 'installationPath')
if (-not $visualStudio) {
    throw 'Install Visual Studio Build Tools with the C++ x64 toolchain and a Windows SDK.'
}
$msvc = Get-ChildItem -LiteralPath (Join-Path $visualStudio 'VC/Tools/MSVC') -Directory |
    Where-Object { Test-Path -LiteralPath (Join-Path $_.FullName 'bin/Hostx64/x64/link.exe') } |
    Sort-Object { [version]$_.Name } -Descending | Select-Object -First 1
$kits = Get-ItemPropertyValue -Path 'HKLM:\SOFTWARE\Microsoft\Windows Kits\Installed Roots' -Name KitsRoot10
$sdk = Get-ChildItem -LiteralPath (Join-Path $kits 'Lib') -Directory -Filter '10.*' |
    Where-Object {
        (Test-Path -LiteralPath (Join-Path $_.FullName 'ucrt/x64/ucrt.lib')) -and
        (Test-Path -LiteralPath (Join-Path $_.FullName 'um/x64/kernel32.lib'))
    } | Sort-Object { [version]$_.Name } -Descending | Select-Object -First 1
if (-not $msvc -or -not $sdk) {
    throw 'Missing x64 MSVC linker or Windows SDK import libraries.'
}

[void](New-Item -ItemType Directory -Force -Path $install)
$inputs = @('.cargo', 'crates', 'vendor', 'Delirium-Sandbox/bridge', 'SDK/arena-data')
if (-not $SourcePath) {
    $SourcePath = Join-Path $install 'source'
    if (-not (Test-Path -LiteralPath $SourcePath)) {
        Invoke-DeliriumTool $git @('clone', '--filter=blob:none', '--no-checkout', '--depth', '1', $remote, $SourcePath)
        Invoke-DeliriumTool $git (@('-C', $SourcePath, 'sparse-checkout', 'set', '--cone') + $inputs)
        if ((Invoke-DeliriumTool $git @('-C', $SourcePath, 'rev-parse', 'HEAD')) -ne $revision) {
            Invoke-DeliriumTool $git @('-C', $SourcePath, 'fetch', '--depth', '1', '--filter=blob:none', 'origin', $revision)
        }
        Invoke-DeliriumTool $git @('-C', $SourcePath, 'checkout', '--detach', $revision)
    }
}
$source = (Resolve-Path -LiteralPath $SourcePath).Path
if ((Invoke-DeliriumTool $git @('-C', $source, 'rev-parse', 'HEAD')) -ne $revision) {
    throw "Pass -SourcePath pointing to Open Delirium++ at $revision."
}
$changes = Invoke-DeliriumTool $git (@('-C', $source, 'status', '--porcelain', '--', 'Cargo.toml', 'Cargo.lock') + $inputs)
if ($changes) {
    throw "Modified SDK inputs at $source. Supply an unmodified checkout with -SourcePath."
}
foreach ($file in '.cargo/config.toml', 'crates/delirium-sdk/Cargo.toml', 'Delirium-Sandbox/bridge/bridge.c') {
    if (-not (Test-Path -LiteralPath (Join-Path $source $file) -PathType Leaf)) {
        throw "Missing $file at $source. Check the sparse checkout paths."
    }
}

Write-Output "Open Delirium++ $revision, Zig $zigVersion, MSVC $($msvc.Name), SDK $($sdk.Name)"
$previousFlags = $env:CARGO_ENCODED_RUSTFLAGS
Push-Location -LiteralPath $source
try {
    # Override the upstream x86-64-v3 preset for this build only. The optional
    # module should also load on x64 machines without AVX2 and FMA.
    $env:CARGO_ENCODED_RUSTFLAGS = '-Ctarget-cpu=x86-64'
    Invoke-DeliriumTool $cargo @('build', '--locked', '--release', '--message-format', 'short', '--target-dir', $target,
        '-p', 'delirium-sdk', '--features', 'hybrid', '-j', '4')
    $objects = @()
    foreach ($file in 'bridge.c', 'windows_loader.c', 'windows_chkstk.s') {
        $object = Join-Path $release "$file.obj"
        Invoke-DeliriumTool $zig @('cc', '-target', 'x86_64-windows-msvc', '-O2', '-ffreestanding',
            '-fno-stack-protector', '-fno-builtin', '-Wno-ignored-attributes',
            '-c', "Delirium-Sandbox/bridge/$file", '-o', $object)
        $objects += $object
    }
    $linker = Join-Path $msvc.FullName 'bin/Hostx64/x64/link.exe'
    $bridge = Join-Path $release 'delirium_studio.dll'
    Invoke-DeliriumTool $linker (@('/nologo', '/dll', '/noentry', '/machine:x64',
        '/export:delirium_studio_init', '/nodefaultlib', "/out:$bridge") + $objects + @(
        (Join-Path $release 'delirium_physics.dll.lib'),
        (Join-Path $sdk.FullName 'ucrt/x64/ucrt.lib'),
        (Join-Path $sdk.FullName 'um/x64/kernel32.lib'),
        (Join-Path $msvc.FullName 'lib/x64/vcruntime.lib')))
} finally {
    $env:CARGO_ENCODED_RUSTFLAGS = $previousFlags
    Pop-Location
}

try {
    foreach ($file in 'delirium_physics.dll', 'delirium_studio.dll') {
        Copy-Item -LiteralPath (Join-Path $release $file) -Destination $install -Force
    }
} catch [System.IO.IOException] {
    throw "Close Godot instances using Delirium and retry the build. $($_.Exception.Message)"
}
@'
[configuration]
entry_symbol = "delirium_studio_init"
compatibility_minimum = "4.5"

[libraries]
windows.x86_64 = "res://.godot/luma_delirium/delirium_studio.dll"

[dependencies]
windows.x86_64 = {"res://.godot/luma_delirium/delirium_physics.dll": ""}
'@ | Set-Content -LiteralPath (Join-Path $install 'delirium_studio.gdextension') -Encoding Ascii
Write-Output "Built DeliriumRuntime in $install"
