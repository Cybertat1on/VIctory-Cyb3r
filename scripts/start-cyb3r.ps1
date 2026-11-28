[CmdletBinding()]
param(
    [switch]$Setup,
    [switch]$WarmOnly
)

$ErrorActionPreference = 'Stop'

function Assert-OutsideCheckout([string]$Path, [string]$Label) {
    $checkoutPrefix = $checkout.TrimEnd('\', '/') + [IO.Path]::DirectorySeparatorChar
    $absolutePath = [IO.Path]::GetFullPath($Path)
    if ($absolutePath.Equals($checkout, [StringComparison]::OrdinalIgnoreCase) -or
        $absolutePath.StartsWith($checkoutPrefix, [StringComparison]::OrdinalIgnoreCase)) {
        throw "$Label must be outside the VIctory-Cyb3r checkout."
    }
}

function Resolve-ExternalPath([string]$Path, [string]$Label, [string]$PathType) {
    $Path = $Path.Trim().Trim('"')
    if (!$Path -or !(Test-Path -LiteralPath $Path -PathType $PathType)) {
        throw "Select a valid $Label. Run Cyb3r.cmd setup to change the saved paths."
    }
    $resolved = Resolve-Path -LiteralPath $Path
    if ($resolved.Provider.Name -ne 'FileSystem') { throw "Select a local $Label." }
    Assert-OutsideCheckout $resolved.ProviderPath $Label
    return $resolved.ProviderPath
}

function Resolve-LaunchPaths($Paths) {
    $game = Resolve-ExternalPath $Paths.GameDirectory 'game folder' 'Container'
    if (!(Test-Path -LiteralPath (Join-Path $game 'game_scarlett_master.exe') -PathType Leaf)) {
        throw 'The game folder must contain game_scarlett_master.exe.'
    }

    $tables = Resolve-ExternalPath $Paths.BCPackTables 'BCPack table file' 'Leaf'
    # The format size is defined by TABLES_SIZE in victory-formats/src/bcpack.rs.
    if ((Get-Item -LiteralPath $tables -Force).Length -ne 77982) {
        throw 'The BCPack table file must be 77982 bytes.'
    }

    $streamline = ''
    if (![string]::IsNullOrWhiteSpace($Paths.StreamlineDirectory)) {
        $streamline = Resolve-ExternalPath $Paths.StreamlineDirectory 'NVIDIA Streamline folder' 'Container'
        foreach ($name in 'sl.interposer.dll', 'sl.common.dll', 'sl.dlss.dll', 'nvngx_dlss.dll') {
            if (!(Test-Path -LiteralPath (Join-Path $streamline $name) -PathType Leaf)) {
                throw "The NVIDIA Streamline folder is missing $name."
            }
        }
    }

    return @{
        GameDirectory = $game
        BCPackTables = $tables
        StreamlineDirectory = $streamline
    }
}

function Save-LaunchPaths([hashtable]$Paths) {
    [IO.Directory]::CreateDirectory($settingsDirectory) | Out-Null
    $temporaryPath = Join-Path $settingsDirectory ('launcher.{0}.tmp' -f [guid]::NewGuid().ToString('N'))
    try {
        [IO.File]::WriteAllText($temporaryPath, ($Paths | ConvertTo-Json))
        [IO.File]::Move($temporaryPath, $settingsPath, $true)
    } finally {
        [IO.File]::Delete($temporaryPath)
    }
}

try {
    if ($PSVersionTable.PSVersion.Major -lt 7) { throw 'PowerShell 7 or newer is required.' }
    if ($Setup -and $WarmOnly) { throw 'Choose either setup or shader warm-up.' }
    if (!$env:LOCALAPPDATA -or ![IO.Path]::IsPathFullyQualified($env:LOCALAPPDATA)) {
        throw 'Windows LOCALAPPDATA must identify an absolute settings directory.'
    }

    $checkout = (Resolve-Path -LiteralPath (Join-Path $PSScriptRoot '..')).ProviderPath
    $settingsDirectory = Join-Path $env:LOCALAPPDATA 'VIctory-Cyb3r'
    Assert-OutsideCheckout $settingsDirectory 'Launcher settings directory'
    $settingsPath = Join-Path $settingsDirectory 'launcher.json'
    $binary = Join-Path $checkout 'target/diag/victory.exe'
    $binaryExists = Test-Path -LiteralPath $binary -PathType Leaf
    if ($WarmOnly -and !$binaryExists) { throw 'Run Cyb3r.cmd setup before the offline shader warm-up.' }

    $configure = $Setup -or !(Test-Path -LiteralPath $settingsPath -PathType Leaf)
    if ($configure) {
        $paths = @{
            GameDirectory = Read-Host 'Game folder containing game_scarlett_master.exe'
            BCPackTables = Read-Host 'BCPack table file outside this checkout'
            StreamlineDirectory = Read-Host 'NVIDIA Streamline folder (Enter to skip DLSS)'
        }
    } else {
        try {
            $paths = Get-Content -LiteralPath $settingsPath -Raw | ConvertFrom-Json -AsHashtable
            if ($paths -isnot [System.Collections.IDictionary]) { throw 'Expected a settings object.' }
        } catch {
            throw 'Launcher settings cannot be read. Run Cyb3r.cmd setup to replace them.'
        }
    }
    $launchPaths = Resolve-LaunchPaths $paths

    if (!$binaryExists) {
        $cargo = Get-Command cargo -CommandType Application -ErrorAction SilentlyContinue | Select-Object -First 1
        $rustc = Get-Command rustc -CommandType Application -ErrorAction SilentlyContinue | Select-Object -First 1
        if (!$cargo -or !$rustc) { throw 'Install Rust with rustup, add Cargo to PATH, and install the MSVC C++ build tools.' }

        Push-Location -LiteralPath $checkout
        try {
            $toolchain = Get-Content -LiteralPath 'rust-toolchain.toml' -Raw
            $pinned = [regex]::Match($toolchain, '(?m)^\s*channel\s*=\s*"([^"]+)"').Groups[1].Value
            if (!$pinned) { throw 'Cannot read the pinned Rust version in rust-toolchain.toml.' }
            $compiler = & $rustc.Source --version --verbose | Out-String
            $versionPattern = '(?m)^rustc ' + [regex]::Escape($pinned) + '(\s|$)'
            if ($LASTEXITCODE -ne 0 -or $compiler -notmatch $versionPattern -or
                $compiler -notmatch '(?m)^host: x86_64-pc-windows-msvc\s*$') {
                throw "Use pinned Rust $pinned with the x86_64-pc-windows-msvc toolchain from rustup."
            }
            & $cargo.Source build --locked --profile diag -p victory --features 'diagnostics,blake3/pure'
            $buildCode = $LASTEXITCODE
            if ($buildCode -ne 0) {
                Write-Error "Cargo build failed with exit code $buildCode." -ErrorAction Continue
                exit $buildCode
            }
            if (!(Test-Path -LiteralPath $binary -PathType Leaf)) {
                throw 'Cargo did not put victory.exe in target/diag. Check CARGO_TARGET_DIR and the Cargo configuration.'
            }
        } finally {
            Pop-Location
        }
    }

    if ($configure) {
        Save-LaunchPaths $launchPaths
        Write-Host 'Launcher settings saved.'
    }
    if ($Setup) { exit 0 }

    & (Join-Path $PSScriptRoot 'play-cyb3r.ps1') @launchPaths -Profile stable -WarmOnly:$WarmOnly
    exit $LASTEXITCODE
} catch {
    Write-Error $_.Exception.Message -ErrorAction Continue
    exit 1
}
