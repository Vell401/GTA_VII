[CmdletBinding()]
param(
    [switch] $Check,
    [switch] $Editor,
    [switch] $Compatibility,
    [switch] $Evening,
    [switch] $Review,
    [switch] $EstateReview,
    [switch] $Architecture,
    [switch] $ArchitectureTour,
    [switch] $Streetscape,
    [switch] $RoadKit,
    [ValidatePattern('^[1-9][0-9]*x[1-9][0-9]*$')]
    [string] $Resolution,
    [string] $GodotPath
)

$ErrorActionPreference = 'Stop'
$project = (Resolve-Path -LiteralPath (Join-Path $PSScriptRoot '..')).Path
if (@($Check, $Editor, $Review, $EstateReview, $Architecture, $ArchitectureTour, $Streetscape, $RoadKit).Where({ $_ }).Count -gt 1) {
    throw 'Choose one of -Check, -Editor, -Review, -EstateReview, -Architecture, -ArchitectureTour, -Streetscape or -RoadKit.'
}

if (-not $GodotPath) {
    $GodotPath = $env:GODOT_PATH
}
if (-not $GodotPath) {
    $localDirectories = @($env:LOCALAPPDATA, (Join-Path $env:USERPROFILE 'AppData/Local')) | Select-Object -Unique
    foreach ($localDirectory in $localDirectories) {
        $packages = Join-Path $localDirectory 'Microsoft/WinGet/Packages'
        if (-not (Test-Path -LiteralPath $packages)) {
            continue
        }
        $GodotPath = Get-ChildItem -LiteralPath $packages -Directory -Filter 'GodotEngine.GodotEngine_*' |
            ForEach-Object { Get-ChildItem -LiteralPath $_.FullName -File -Filter 'Godot_v4*-stable_win64_console.exe' } |
            Sort-Object LastWriteTime -Descending |
            Select-Object -First 1 -ExpandProperty FullName
        if ($GodotPath) {
            break
        }
    }
}
if (-not $GodotPath) {
    $GodotPath = Get-Command godot.exe, godot4.exe, godot.cmd -ErrorAction SilentlyContinue |
        Select-Object -First 1 -ExpandProperty Source
}
if (-not $GodotPath) {
    throw 'Godot 4 executable was not found. Supply its path with -GodotPath.'
}

$logDir = Join-Path $project '.godot'
[void](New-Item -ItemType Directory -Force -Path $logDir)
$logPath = Join-Path $logDir 'city-run.log'

if (-not $Editor) {
    $assetsDir = Join-Path $project 'assets'
    $needsImport = Get-ChildItem -LiteralPath $assetsDir -File -Recurse |
        Where-Object {
            $source = $_
            if ($source.Extension -notin '.jpg', '.png', '.hdr', '.ogg', '.wav', '.mp3', '.glb') {
                return $false
            }
            $importSettings = $source.FullName + '.import'
            if (-not (Test-Path -LiteralPath $importSettings -PathType Leaf)) {
                return $true
            }
            $settings = Get-Content -LiteralPath $importSettings -Raw
            $outputs = [regex]::Matches($settings, '(?m)^path(?:\.[\w.]+)?="res://([^"]+)"\r?$')
            if ($outputs.Count -eq 0) {
                return $true
            }
            foreach ($output in $outputs) {
                $cachedPath = Join-Path $project $output.Groups[1].Value
                $cached = Get-Item -LiteralPath $cachedPath -ErrorAction SilentlyContinue
                if (-not $cached) {
                    return $true
                }
                if ($cached.LastWriteTimeUtc -lt $source.LastWriteTimeUtc) {
                    # Godot keeps the previous cache file when a generator rewrites identical bytes.
                    $digestPath = $cached.FullName -replace '(-[0-9a-f]{32})\..+$', '$1.md5'
                    if ($digestPath -eq $cached.FullName -or -not (Test-Path -LiteralPath $digestPath -PathType Leaf)) {
                        return $true
                    }
                    $digest = [regex]::Match((Get-Content -LiteralPath $digestPath -Raw), 'source_md5="([0-9a-fA-F]{32})"')
                    if (-not $digest.Success -or $digest.Groups[1].Value -ne (Get-FileHash -LiteralPath $source.FullName -Algorithm MD5).Hash) {
                        return $true
                    }
                }
            }
            return $false
        } |
        Select-Object -First 1
    if ($needsImport) {
        $importLog = Join-Path $logDir 'city-import.log'
        & $GodotPath --headless --path $project --log-file $importLog --editor --import
        if ($LASTEXITCODE -ne 0) {
            throw "Godot could not import the city assets. See $importLog."
        }
    }
}

$engineArgs = @('--path', $project, '--log-file', $logPath)
$cityArgs = @()
if ($Architecture) {
    $engineArgs += 'res://scenes/asset_browser.tscn'
    $cityArgs += '--architecture'
}
if ($ArchitectureTour) {
    $engineArgs += 'res://scenes/architecture_district.tscn'
    if ($Resolution) { $cityArgs += "--tour-resolution=$Resolution" }
}
if ($Streetscape) {
    $engineArgs += 'res://scenes/asset_browser.tscn'
    $cityArgs += '--streetscape'
}
if ($RoadKit) {
    $engineArgs += 'res://scenes/road_workshop.tscn'
    if ($Resolution) { $cityArgs += "--workshop-resolution=$Resolution" }
}
if ($Compatibility) {
    $engineArgs += @('--rendering-method', 'gl_compatibility')
}
if ($Editor) {
    $engineArgs += '--editor'
}
if ($Check) {
    $engineArgs += @('--headless', '--quit-after', '360')
    $cityArgs += '--verify-map'
}
if ($Review -or $EstateReview) {
    if (-not $Resolution) { $Resolution = '1440x900' }
    $engineArgs += @('--script', 'res://tools/capture_review.gd', '--quit-after', '6200')
    $reviewDir = 'res://.godot/review'
    if ($EstateReview) {
        $cityArgs += '--estate-only'
        $reviewDir += '-lomas'
    }
    if ($Evening) {
        $reviewDir += '-evening'
    }
    $cityArgs += "--review-dir=$reviewDir"
}
if ($Resolution) {
    $engineArgs += @('--windowed', '--resolution', $Resolution)
}
if ($Evening) {
    $cityArgs += '--evening'
}
if ($cityArgs.Count -gt 0) {
    $engineArgs += @('--') + $cityArgs
}
& $GodotPath @engineArgs
$code = $LASTEXITCODE
if ($Check -and $code -eq 0) {
    $log = Get-Content -LiteralPath $logPath -Raw
    if ($log -notmatch '(?m)^MAP_CHECK ' -or $log -match '(?m)^(SCRIPT ERROR|ERROR):') {
        throw "The map check did not complete cleanly. See $logPath."
    }
}
if (($Review -or $EstateReview) -and $code -eq 0) {
    $log = Get-Content -LiteralPath $logPath -Raw
    if ($log -notmatch '(?m)^ART_REVIEW_COMPLETE ' -or $log -match '(?m)^(SCRIPT ERROR|SHADER ERROR|ERROR):') {
        throw "The visual review could not render cleanly. See $logPath."
    }
}
exit $code
