[CmdletBinding()]
param(
    [Parameter(Mandatory)][string]$GameDirectory,
    [Parameter(Mandatory)][string]$BCPackTables,
    [string]$StreamlineDirectory = $env:VICTORY_STREAMLINE_DIR,
    [ValidatePattern('^[A-Za-z0-9][A-Za-z0-9_-]{0,39}$')][string]$Profile = 'stable',
    [string]$CacheDirectory,
    [ValidateRange(0.05, 20.0)][double]$MouseSensitivity = 1.0,
    [switch]$Windowed,
    [switch]$NoMouse,
    [switch]$NoArchiveCache,
    [switch]$WarmOnly,
    [switch]$StartDriving,
    [string]$InputFile,
    [switch]$WarmUsedIfRecorded
)

$ErrorActionPreference = 'Stop'
$game = (Resolve-Path -LiteralPath $GameDirectory).ProviderPath
$exe = Join-Path $game 'game_scarlett_master.exe'
if (!(Test-Path -LiteralPath $exe -PathType Leaf)) { throw 'Select the game folder containing game_scarlett_master.exe.' }
$tables = (Resolve-Path -LiteralPath $BCPackTables).ProviderPath
if (!(Test-Path -LiteralPath $tables -PathType Leaf) -or (Get-Item -LiteralPath $tables).Length -ne 77982) {
    throw 'Select your external 77982-byte BCPack tables file.'
}

$dlss = 'off'
if ($StreamlineDirectory) {
    $StreamlineDirectory = (Resolve-Path -LiteralPath $StreamlineDirectory).ProviderPath
    foreach ($file in 'sl.interposer.dll', 'sl.common.dll', 'sl.dlss.dll', 'nvngx_dlss.dll') {
        if (!(Test-Path -LiteralPath (Join-Path $StreamlineDirectory $file) -PathType Leaf)) {
            throw "The NVIDIA Streamline folder is missing $file."
        }
    }
    $dlss = 'quality'
}

$binary = Join-Path $PSScriptRoot '..\target\diag\victory.exe'
if (!(Test-Path -LiteralPath $binary -PathType Leaf)) { throw 'Run Cyb3r.cmd setup to build the client.' }

$local = Join-Path $env:LOCALAPPDATA 'VIctory-Cyb3r'
$data = Join-Path (Join-Path $local 'data') $Profile
$profileHome = Join-Path (Join-Path $local 'profiles') $Profile
$cache = if ($CacheDirectory) {
    $ExecutionContext.SessionState.Path.GetUnresolvedProviderPathFromPSPath($CacheDirectory)
} else {
    Join-Path $local 'cache'
}

$options = @(
    'play', $exe, '--series-s', '--dlss', $dlss, '--no-framegen-ready', '--fps', '30',
    '--set', 'VICTORY_DISPLAY_MODE=1920x1080',
    '--set', 'VICTORY_FULLSCREEN_RES=1920x1080',
    '--set', 'VICTORY_DLSS_PRESET=k',
    '--set', 'VICTORY_PIPELINE_BOOK=1',
    '--set', 'VICTORY_WARMUP_RESTART=0',
    '--set', 'VICTORY_MFG_UNLOCKER=0',
    '--set', ('VICTORY_FILE_BUFFERED=' + [int](!$NoArchiveCache))
)
$options += '--set', ('VICTORY_MOUSE=' + [int](!$NoMouse))
$options += '--set', ('VICTORY_FULLSCREEN=' + [int](!$Windowed))
$options += '--set', ('VICTORY_MOUSE_SENSITIVITY=' + $MouseSensitivity.ToString([Globalization.CultureInfo]::InvariantCulture))
if ($InputFile) {
    $keys = $ExecutionContext.SessionState.Path.GetUnresolvedProviderPathFromPSPath($InputFile)
    $options += '--set', "VICTORY_KEYS_FILE=$keys"
}
if ($StartDriving) { $options += '--set', 'VICTORY_START_DRIVING=1' }
if ($WarmOnly) { $options += '--preload-only' }
if ($WarmUsedIfRecorded) { $options += '--preload-used-if-recorded' }

$paths = @{
    VICTORY_GAME_DIR = $game
    VICTORY_CACHE_DIR = $cache
    VICTORY_DATA_DIR = $data
    VICTORY_HOME = $profileHome
    VICTORY_STREAMLINE_DIR = $StreamlineDirectory
    VICTORY_BCPACK_TABLES = $tables
}
$restore = @{}
try {
    foreach ($name in $paths.Keys) {
        $restore[$name] = [Environment]::GetEnvironmentVariable($name, 'Process')
        [Environment]::SetEnvironmentVariable($name, $paths[$name], 'Process')
    }
    & $binary @options
    $result = $LASTEXITCODE
} finally {
    foreach ($name in $restore.Keys) {
        [Environment]::SetEnvironmentVariable($name, $restore[$name], 'Process')
    }
}
exit $result
