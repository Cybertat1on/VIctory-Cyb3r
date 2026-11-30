[CmdletBinding()]
param(
    [switch]$Play,
    [switch]$Setup,
    [switch]$WarmOnly,
    [switch]$WarmAndPlay,
    [switch]$Build,
    [switch]$StartDriving,
    [switch]$ChooseFiles,
    [ValidateSet('auto', 'en', 'ru')][string]$Language = 'auto'
)

$ErrorActionPreference = 'Stop'
$Russian = $Language -eq 'ru' -or ($Language -eq 'auto' -and $PSUICulture -like 'ru*')

function Local([string]$RussianText, [string]$EnglishText) {
    if ($Russian) { return $RussianText }
    return $EnglishText
}

function Assert-OutsideCheckout([string]$Path, [string]$Label) {
    $checkoutPrefix = $checkout.TrimEnd('\', '/') + [IO.Path]::DirectorySeparatorChar
    $absolutePath = [IO.Path]::GetFullPath($Path)
    if ($absolutePath.Equals($checkout, [StringComparison]::OrdinalIgnoreCase) -or
        $absolutePath.StartsWith($checkoutPrefix, [StringComparison]::OrdinalIgnoreCase)) {
        throw (Local "Путь должен быть вне каталога исходников VIctory-Cyb3r ($Label)." "$Label must be outside the VIctory-Cyb3r checkout.")
    }
}

function Resolve-ExternalPath([string]$Path, [string]$Label, [string]$PathType) {
    $Path = $Path.Trim().Trim('"')
    if (!$Path -or !(Test-Path -LiteralPath $Path -PathType $PathType)) {
        throw (Local "Проверьте путь ($Label). Запустите Cyb3r.cmd setup, чтобы изменить сохранённые пути." "Select a valid $Label. Run Cyb3r.cmd setup to change the saved paths.")
    }
    $resolved = Resolve-Path -LiteralPath $Path
    if ($resolved.Provider.Name -ne 'FileSystem') { throw (Local "Укажите локальный путь ($Label)." "Select a local $Label.") }
    Assert-OutsideCheckout $resolved.ProviderPath $Label
    return $resolved.ProviderPath
}

function Resolve-LaunchPaths($Paths) {
    $game = Resolve-ExternalPath $Paths.GameDirectory (Local 'папка игры' 'game folder') 'Container'
    if (!(Test-Path -LiteralPath (Join-Path $game 'game_scarlett_master.exe') -PathType Leaf)) {
        throw (Local 'В папке игры должен быть файл game_scarlett_master.exe.' 'The game folder must contain game_scarlett_master.exe.')
    }

    $tables = Resolve-ExternalPath $Paths.BCPackTables (Local 'файл таблиц BCPack' 'BCPack table file') 'Leaf'
    # The format size is defined by TABLES_SIZE in victory-formats/src/bcpack.rs.
    if ((Get-Item -LiteralPath $tables -Force).Length -ne 77982) {
        throw (Local 'Размер файла таблиц BCPack должен составлять 77982 байта.' 'The BCPack table file must be 77982 bytes.')
    }

    $streamline = ''
    if (![string]::IsNullOrWhiteSpace($Paths.StreamlineDirectory)) {
        $streamline = Resolve-ExternalPath $Paths.StreamlineDirectory (Local 'папка NVIDIA Streamline' 'NVIDIA Streamline folder') 'Container'
        foreach ($name in 'sl.interposer.dll', 'sl.common.dll', 'sl.dlss.dll', 'nvngx_dlss.dll') {
            if (!(Test-Path -LiteralPath (Join-Path $streamline $name) -PathType Leaf)) {
                throw (Local "В папке NVIDIA Streamline отсутствует $name." "The NVIDIA Streamline folder is missing $name.")
            }
        }
    }

    return @{
        GameDirectory = $game
        BCPackTables = $tables
        StreamlineDirectory = $streamline
    }
}

function Read-LaunchPathsWithDialogs($Previous) {
    Add-Type -AssemblyName System.Windows.Forms
    $file = [System.Windows.Forms.OpenFileDialog]::new()
    $directory = [System.Windows.Forms.FolderBrowserDialog]::new()
    try {
        $file.Title = Local 'Выберите game_scarlett_master.exe' 'Select game_scarlett_master.exe'
        $file.Filter = 'game_scarlett_master.exe|game_scarlett_master.exe'
        $file.InitialDirectory = [string]$Previous.GameDirectory
        if ($file.ShowDialog() -ne 'OK') { return }
        $game = [IO.Path]::GetDirectoryName($file.FileName)

        $file.Title = Local 'Выберите файл таблиц BCPack' 'Select the BCPack table file'
        $file.Filter = 'BCPack (*.bin)|*.bin|*.*|*.*'
        $file.FileName = [string]$Previous.BCPackTables
        $file.InitialDirectory = $game
        if ($file.ShowDialog() -ne 'OK') { return }
        $tables = $file.FileName

        $directory.Description = Local 'Выберите папку NVIDIA Streamline или нажмите «Отмена», чтобы пропустить DLSS' 'Select the NVIDIA Streamline folder or cancel to skip DLSS'
        $directory.UseDescriptionForTitle = $true
        $directory.SelectedPath = [string]$Previous.StreamlineDirectory
        $streamline = if ($directory.ShowDialog() -eq 'OK') { $directory.SelectedPath } else { '' }
        @{ GameDirectory = $game; BCPackTables = $tables; StreamlineDirectory = $streamline }
    } finally {
        $file.Dispose()
        $directory.Dispose()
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

function Show-LaunchMenu([bool]$Configured, [bool]$Built) {
    $form = [System.Windows.Forms.Form]::new()
    try {
        $form.Text = 'VIctory-Cyb3r'
        $form.StartPosition = 'CenterScreen'
        $form.FormBorderStyle = 'FixedDialog'
        $form.AutoScaleMode = 'Dpi'
        $form.AutoSize = $true
        $form.AutoSizeMode = 'GrowAndShrink'
        $form.MinimizeBox = $false
        $form.MaximizeBox = $false

        $layout = [System.Windows.Forms.FlowLayoutPanel]::new()
        $layout.FlowDirection = 'TopDown'
        $layout.WrapContents = $false
        $layout.AutoSize = $true
        $layout.AutoSizeMode = 'GrowAndShrink'
        $layout.Dock = 'Fill'
        $layout.Padding = [System.Windows.Forms.Padding]::new(16)
        $form.Controls.Add($layout)

        $status = [System.Windows.Forms.Label]::new()
        $status.AutoSize = $true
        $status.Margin = [System.Windows.Forms.Padding]::new(3, 3, 3, 10)
        $status.MaximumSize = [System.Drawing.Size]::new(380, 0)
        if (!$Configured) {
            $status.Text = Local 'При первом запуске выберите файлы игры. Лаунчер запомнит пути.' 'On first launch, select your game files. The launcher remembers the paths.'
        } elseif (!$Built) {
            $status.Text = Local 'Пути сохранены. Первая сборка может занять несколько минут.' 'Paths saved. The first build can take several minutes.'
        } else {
            $status.Text = Local 'Быстрый запуск использует текущую сборку и сохранённый кеш.' 'Quick play uses the current build and existing cache.'
        }
        $layout.Controls.Add($status)

        $choices = [ordered]@{
            Play = if ($Configured) { Local 'Играть' 'Play' } else { Local 'Настроить и играть' 'Set up and play' }
            Drive = Local 'Играть с управлением машиной' 'Play with driving controls'
            WarmAndPlay = Local 'Прогреть шейдеры и играть' 'Warm shaders, then play'
            WarmOnly = Local 'Только прогреть шейдеры' 'Warm shaders only'
            Controls = Local 'Клавиатура и мышь' 'Keyboard and mouse'
            Setup = Local 'Пути к игре и библиотекам' 'Game and library paths'
            Build = Local 'Пересобрать клиент' 'Rebuild client'
            Close = Local 'Закрыть' 'Close'
        }
        foreach ($action in $choices.Keys) {
            $button = [System.Windows.Forms.Button]::new()
            $button.Text = $choices[$action]
            $button.Tag = $action
            $button.AutoSize = $true
            $button.MinimumSize = [System.Drawing.Size]::new(380, 32)
            if ($action -eq 'WarmOnly') { $button.Enabled = $Configured -and $Built }
            $button.add_Click({
                param($sender, $eventArgs)
                $window = $sender.FindForm()
                $window.Tag = $sender.Tag
                $window.Close()
            })
            $layout.Controls.Add($button)
            if ($action -eq 'Play') { $form.AcceptButton = $button }
            if ($action -eq 'Close') { $form.CancelButton = $button }
        }

        [void]$form.ShowDialog()
        if (!$form.Tag) { return 'Close' }
        return [string]$form.Tag
    } finally {
        $form.Dispose()
    }
}

function Build-Client {
    $cargo = Get-Command cargo -CommandType Application -ErrorAction SilentlyContinue | Select-Object -First 1
    $rustc = Get-Command rustc -CommandType Application -ErrorAction SilentlyContinue | Select-Object -First 1
    if (!$cargo -or !$rustc) { throw (Local 'Установите Rust через rustup и инструменты сборки MSVC C++, затем добавьте Cargo в PATH.' 'Install Rust with rustup, add Cargo to PATH, and install the MSVC C++ build tools.') }

    Push-Location -LiteralPath $checkout
    try {
        $toolchain = Get-Content -LiteralPath 'rust-toolchain.toml' -Raw
        $pinned = [regex]::Match($toolchain, '(?m)^\s*channel\s*=\s*"([^"]+)"').Groups[1].Value
        if (!$pinned) { throw (Local 'Не удалось прочитать версию Rust в rust-toolchain.toml.' 'Cannot read the pinned Rust version in rust-toolchain.toml.') }
        $compiler = & $rustc.Source --version --verbose | Out-String
        $versionPattern = '(?m)^rustc ' + [regex]::Escape($pinned) + '(\s|$)'
        if ($LASTEXITCODE -ne 0 -or $compiler -notmatch $versionPattern -or
            $compiler -notmatch '(?m)^host: x86_64-pc-windows-msvc\s*$') {
            throw (Local "Используйте Rust $pinned с набором инструментов x86_64-pc-windows-msvc из rustup." "Use pinned Rust $pinned with the x86_64-pc-windows-msvc toolchain from rustup.")
        }
        & $cargo.Source build --locked --profile diag -p victory --features 'diagnostics,blake3/pure' | Out-Host
        $buildCode = $LASTEXITCODE
        if ($buildCode -ne 0) {
            Write-Error (Local "Сборка Cargo завершилась с кодом $buildCode." "Cargo build failed with exit code $buildCode.") -ErrorAction Continue
            return $buildCode
        }
        if (!(Test-Path -LiteralPath $binary -PathType Leaf)) {
            throw (Local 'Cargo не создал victory.exe в target/diag. Проверьте CARGO_TARGET_DIR и настройки Cargo.' 'Cargo did not put victory.exe in target/diag. Check CARGO_TARGET_DIR and the Cargo configuration.')
        }
        return 0
    } finally {
        Pop-Location
    }
}

function Invoke-LaunchAction([string]$Action, [bool]$Drive) {
    if ($Action -eq 'Build') { return (Build-Client) }

    $binaryExists = Test-Path -LiteralPath $binary -PathType Leaf
    if ($Action -eq 'WarmOnly' -and !$binaryExists) { throw (Local 'Перед прогревом шейдеров запустите Cyb3r.cmd setup.' 'Run Cyb3r.cmd setup before the offline shader warm-up.') }

    $configure = $Action -eq 'Setup' -or !(Test-Path -LiteralPath $settingsPath -PathType Leaf)
    if ($configure) {
        if ($canShowDialogs) {
            $previous = @{}
            if (Test-Path -LiteralPath $settingsPath -PathType Leaf) {
                try { $previous = Get-Content -LiteralPath $settingsPath -Raw | ConvertFrom-Json -AsHashtable }
                catch { $previous = @{} }
            }
            $paths = Read-LaunchPathsWithDialogs $previous
            if (!$paths) { return 0 }
        } else {
            $paths = @{
                GameDirectory = Read-Host (Local 'Папка игры с файлом game_scarlett_master.exe' 'Game folder containing game_scarlett_master.exe')
                BCPackTables = Read-Host (Local 'Файл таблиц BCPack вне каталога исходников' 'BCPack table file outside this checkout')
                StreamlineDirectory = Read-Host (Local 'Папка NVIDIA Streamline (Enter, чтобы пропустить DLSS)' 'NVIDIA Streamline folder (Enter to skip DLSS)')
            }
        }
    } else {
        try {
            $paths = Get-Content -LiteralPath $settingsPath -Raw | ConvertFrom-Json -AsHashtable
            if ($paths -isnot [System.Collections.IDictionary]) { throw 'Expected a settings object.' }
        } catch {
            throw (Local 'Не удалось прочитать настройки. Запустите Cyb3r.cmd setup, чтобы заменить их.' 'Launcher settings cannot be read. Run Cyb3r.cmd setup to replace them.')
        }
    }
    $launchPaths = Resolve-LaunchPaths $paths

    if (!$binaryExists) {
        $buildCode = Build-Client
        if ($buildCode -ne 0) { return $buildCode }
    }

    if ($configure) {
        Save-LaunchPaths $launchPaths
        Write-Host (Local 'Настройки лаунчера сохранены.' 'Launcher settings saved.')
    }
    if ($Action -eq 'Setup') { return 0 }

    $playScript = Join-Path $PSScriptRoot 'play-cyb3r.ps1'
    if ($Action -in 'WarmOnly', 'WarmAndPlay') {
        Write-Host (Local 'Прогрев может занять несколько минут. Готовые результаты сохраняются в кеше.' 'Warm-up can take several minutes. Completed work is saved in the cache.')
        & $playScript @launchPaths -Profile stable -WarmOnly -WarmUsedIfRecorded:($Action -eq 'WarmAndPlay') | Out-Host
        if ($LASTEXITCODE -ne 0 -or $Action -eq 'WarmOnly') { return $LASTEXITCODE }
    }
    & $playScript @launchPaths -Profile stable -StartDriving:$Drive | Out-Host
    return $LASTEXITCODE
}

try {
    if ($PSVersionTable.PSVersion.Major -lt 7) { throw (Local 'Нужен PowerShell версии 7 или новее.' 'PowerShell 7 or newer is required.') }
    $explicitActions = foreach ($action in 'Play', 'Setup', 'WarmOnly', 'WarmAndPlay', 'Build') {
        if ($PSBoundParameters[$action]) { $action }
    }
    if (@($explicitActions).Count -gt 1 -or
        ($StartDriving -and $explicitActions -and $explicitActions -notin 'Play', 'WarmAndPlay')) {
        throw (Local 'Выберите только одно действие лаунчера.' 'Choose only one launcher action.')
    }
    if (!$env:LOCALAPPDATA -or ![IO.Path]::IsPathFullyQualified($env:LOCALAPPDATA)) {
        throw (Local 'Переменная Windows LOCALAPPDATA должна указывать на абсолютный путь.' 'Windows LOCALAPPDATA must identify an absolute settings directory.')
    }

    $checkout = (Resolve-Path -LiteralPath (Join-Path $PSScriptRoot '..')).ProviderPath
    $settingsDirectory = Join-Path $env:LOCALAPPDATA 'VIctory-Cyb3r'
    Assert-OutsideCheckout $settingsDirectory (Local 'папка настроек лаунчера' 'Launcher settings directory')
    $settingsPath = Join-Path $settingsDirectory 'launcher.json'
    $binary = Join-Path $checkout 'target/diag/victory.exe'
    $canShowDialogs = $ChooseFiles -and $IsWindows -and [Environment]::UserInteractive -and
        ![Console]::IsInputRedirected -and ![Console]::IsOutputRedirected -and
        [Threading.Thread]::CurrentThread.GetApartmentState() -eq 'STA'
    if ($explicitActions -or $StartDriving -or !$canShowDialogs) {
        $action = if ($explicitActions) { $explicitActions } else { 'Play' }
        exit (Invoke-LaunchAction $action $StartDriving)
    }

    Add-Type -AssemblyName System.Windows.Forms
    [System.Windows.Forms.Application]::EnableVisualStyles()
    while ($true) {
        $action = Show-LaunchMenu (Test-Path -LiteralPath $settingsPath -PathType Leaf) (Test-Path -LiteralPath $binary -PathType Leaf)
        if ($action -eq 'Close') { exit 0 }
        try {
            if ($action -eq 'Controls') {
                & (Join-Path $PSScriptRoot 'edit-cyb3r-controls.ps1') -Language $Language
                continue
            }
            $code = Invoke-LaunchAction $action ($action -eq 'Drive')
            if ($code -ne 0) {
                throw (Local "Действие завершилось с кодом $code. Подробности в окне PowerShell." "The action exited with code $code. See the PowerShell window for details.")
            }
        } catch {
            [void][System.Windows.Forms.MessageBox]::Show($_.Exception.Message, 'VIctory-Cyb3r', 'OK', 'Error')
        }
    }
} catch {
    Write-Error $_.Exception.Message -ErrorAction Continue
    exit 1
}
