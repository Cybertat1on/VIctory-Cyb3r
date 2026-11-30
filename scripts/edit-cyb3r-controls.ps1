#Requires -Version 7.0
[CmdletBinding()]
param(
    [ValidatePattern('^[A-Za-z0-9][A-Za-z0-9_-]{0,63}$')]
    [string]$Profile = 'stable',
    [string]$BindingsPath,
    [string]$DefaultsPath = (Join-Path $PSScriptRoot 'key-bindings.default.cfg'),
    [switch]$ValidateOnly,
    [ValidateSet('auto', 'en', 'ru')][string]$Language = 'auto'
)

$ErrorActionPreference = 'Stop'
if (-not $BindingsPath) {
    $BindingsPath = Join-Path $env:LOCALAPPDATA "VIctory-Cyb3r\profiles\$Profile\key-bindings.cfg"
}
$BindingsPath = [IO.Path]::GetFullPath($BindingsPath)
$DefaultsPath = [IO.Path]::GetFullPath($DefaultsPath)
$Utf8 = [Text.UTF8Encoding]::new($false, $true)

$Russian = $Language -eq 'ru' -or ($Language -eq 'auto' -and $PSUICulture -like 'ru*')

function Local([string]$RussianText, [string]$EnglishText) {
    if ($Russian) { return $RussianText }
    return $EnglishText
}

$GroupNames = @{ common = 'Общие'; foot = 'Пешком'; vehicle = 'Транспорт' }
$Labels = @{
    'common.menu' = 'Пауза'; 'common.confirm' = 'Подтвердить'; 'common.back' = 'Назад'
    'common.view' = 'Сменить вид'; 'common.dpad_up' = 'Крестовина вверх'; 'common.dpad_down' = 'Крестовина вниз'
    'common.dpad_left' = 'Крестовина влево'; 'common.dpad_right' = 'Крестовина вправо'
    'common.look_up' = 'Камера вверх'; 'common.look_down' = 'Камера вниз'; 'common.look_left' = 'Камера влево'
    'common.look_right' = 'Камера вправо'; 'common.drive_toggle' = 'Вручную сменить режим управления'
    'common.vehicle_intent' = 'Сесть / выйти и сменить режим'
    'common.both_sticks' = 'Удерживать для управления двумя стиками'
    'foot.forward' = 'Вперёд'; 'foot.backward' = 'Назад'; 'foot.left' = 'Влево'; 'foot.right' = 'Вправо'
    'foot.sprint' = 'Бег'; 'foot.stealth' = 'Скрытность'; 'foot.character' = 'Смена персонажа'; 'foot.jump' = 'Прыжок'
    'foot.enter_exit' = 'Сесть / выйти'; 'foot.interact' = 'Взаимодействие'; 'foot.weapon_wheel' = 'Колесо оружия'
    'foot.cover' = 'Укрытие'; 'foot.melee' = 'Ближний бой'; 'foot.aim' = 'Прицел'; 'foot.fire' = 'Огонь'
    'foot.look_behind' = 'Посмотреть назад'
    'vehicle.accelerate' = 'Газ'; 'vehicle.brake_reverse' = 'Тормоз / задний ход'; 'vehicle.steer_left' = 'Руль влево'
    'vehicle.steer_right' = 'Руль вправо'; 'vehicle.handbrake' = 'Ручник'; 'vehicle.horn' = 'Сигнал'
    'vehicle.enter_exit' = 'Сесть / выйти'; 'vehicle.weapon_wheel' = 'Колесо оружия'
    'vehicle.look_behind' = 'Посмотреть назад'; 'vehicle.melee' = 'Ближний бой'; 'vehicle.character' = 'Смена персонажа'
    'vehicle.headlights' = 'Фары'; 'vehicle.fire' = 'Огонь'
}

if (!$Russian) {
    $GroupNames = @{ common = 'Common'; foot = 'On foot'; vehicle = 'Vehicle' }
    $Labels = @{
        'common.menu' = 'Pause'; 'common.confirm' = 'Confirm'; 'common.back' = 'Back'
        'common.view' = 'Change view'; 'common.dpad_up' = 'D-pad up'; 'common.dpad_down' = 'D-pad down'
        'common.dpad_left' = 'D-pad left'; 'common.dpad_right' = 'D-pad right'
        'common.look_up' = 'Look up'; 'common.look_down' = 'Look down'; 'common.look_left' = 'Look left'
        'common.look_right' = 'Look right'; 'common.drive_toggle' = 'Manually switch control mode'
        'common.vehicle_intent' = 'Enter or exit and switch mode'
        'common.both_sticks' = 'Hold to control both sticks'
        'foot.forward' = 'Forward'; 'foot.backward' = 'Backward'; 'foot.left' = 'Left'; 'foot.right' = 'Right'
        'foot.sprint' = 'Sprint'; 'foot.stealth' = 'Stealth'; 'foot.character' = 'Switch character'; 'foot.jump' = 'Jump'
        'foot.enter_exit' = 'Enter or exit'; 'foot.interact' = 'Interact'; 'foot.weapon_wheel' = 'Weapon wheel'
        'foot.cover' = 'Cover'; 'foot.melee' = 'Melee'; 'foot.aim' = 'Aim'; 'foot.fire' = 'Fire'
        'foot.look_behind' = 'Look behind'
        'vehicle.accelerate' = 'Accelerate'; 'vehicle.brake_reverse' = 'Brake or reverse'; 'vehicle.steer_left' = 'Steer left'
        'vehicle.steer_right' = 'Steer right'; 'vehicle.handbrake' = 'Handbrake'; 'vehicle.horn' = 'Horn'
        'vehicle.enter_exit' = 'Enter or exit'; 'vehicle.weapon_wheel' = 'Weapon wheel'
        'vehicle.look_behind' = 'Look behind'; 'vehicle.melee' = 'Melee'; 'vehicle.character' = 'Switch character'
        'vehicle.headlights' = 'Headlights'; 'vehicle.fire' = 'Fire'
    }
}

function Test-VirtualKey([int]$Key) {
    ($Key -in 1, 2, 4, 5, 6) -or
        ($Key -ge 8 -and $Key -le 254 -and $Key -notin 16, 17, 18, 112, 120)
}

function Read-Bindings([string]$Path, [System.Collections.IDictionary]$Allowed, [bool]$KeepValidLines = $false) {
    $result = [ordered]@{}
    $issues = [Collections.Generic.List[string]]::new()
    $lineNumber = 0
    foreach ($line in [IO.File]::ReadAllLines($Path, $Utf8)) {
        ++$lineNumber
        $line = (($line -split '#', 2)[0]).Trim()
        if (-not $line) { continue }
        try {
            $pair = $line -split '=', 2
            if ($pair.Count -ne 2 -or $pair[0].Trim() -notmatch '^(common|foot|vehicle)\.[a-z][a-z_]*$') {
                throw (Local "Строка $lineNumber в $Path содержит некорректное назначение." "Invalid binding on line $lineNumber in $Path.")
            }
            $id = $pair[0].Trim().ToLowerInvariant()
            if (($Allowed -and -not $Allowed.Contains($id)) -or $result.Contains($id)) {
                throw (Local "Строка $lineNumber в $Path содержит неизвестное или повторное действие $id." "Unknown or duplicate action $id on line $lineNumber in $Path.")
            }
            $keys = [Collections.Generic.List[int]]::new()
            if ($pair[1].Trim()) {
                foreach ($part in ($pair[1] -split ',')) {
                    $key = 0
                    if ($part.Trim() -cnotmatch '^[0-9]+$' -or
                        -not [int]::TryParse($part.Trim(), [ref]$key) -or
                        -not (Test-VirtualKey $key) -or $keys.Contains($key)) {
                        throw (Local "Строка $lineNumber в $Path содержит недопустимую или повторную клавишу. F1 и F9 зарезервированы." "Invalid or duplicate key on line $lineNumber in $Path. F1 and F9 are reserved.")
                    }
                    $keys.Add($key)
                }
            }
            $result[$id] = $keys.ToArray()
        } catch {
            if (-not $KeepValidLines) { throw }
            $issues.Add($_.Exception.Message)
        }
    }
    [pscustomobject]@{ Entries = $result; Issues = $issues.ToArray() }
}

function New-DefaultBindings {
    $result = [ordered]@{}
    foreach ($id in $Defaults.Keys) { $result[$id] = [int[]]$Defaults[$id].Clone() }
    $result
}

function Save-Bindings([System.Collections.IDictionary]$Bindings) {
    $records = [Collections.Generic.List[string]]::new()
    $records.Add('# VIctory-Cyb3r keyboard and mouse profile')
    $records.Add('# Values are decimal Win32 virtual-key codes. Empty values clear an action.')
    foreach ($id in $Defaults.Keys) {
        $keys = [int[]]$Bindings[$id]
        if (@($keys | Where-Object { -not (Test-VirtualKey $_) }).Count -or
            @($keys | Select-Object -Unique).Count -ne $keys.Count) {
            throw (Local "Некорректное назначение $id." "Invalid binding for $id.")
        }
        $records.Add("$id=$($keys -join ',')")
    }
    $folder = [IO.Path]::GetDirectoryName($BindingsPath)
    [void][IO.Directory]::CreateDirectory($folder)
    $temporary = Join-Path $folder ('.bindings-' + [Guid]::NewGuid().ToString('N') + '.tmp')
    try {
        [IO.File]::WriteAllLines($temporary, $records, $Utf8)
        [IO.File]::Move($temporary, $BindingsPath, $true)
    } finally {
        [IO.File]::Delete($temporary)
    }
}

$Defaults = (Read-Bindings $DefaultsPath $null).Entries
if ($Defaults.Count -eq 0) { throw (Local "Файл исходных назначений пуст ($DefaultsPath)." "The default bindings file is empty ($DefaultsPath).") }
$script:Bindings = New-DefaultBindings
$script:ReadError = $null
if ([IO.File]::Exists($BindingsPath)) {
    try {
        $stored = Read-Bindings $BindingsPath $Defaults (-not $ValidateOnly)
        foreach ($id in $stored.Entries.Keys) { $script:Bindings[$id] = $stored.Entries[$id] }
        if ($stored.Issues.Count -gt 0) { $script:ReadError = $stored.Issues[0] }
    } catch {
        if ($ValidateOnly) { throw }
        $script:ReadError = $_.Exception.Message
    }
}

if ($ValidateOnly) {
    [pscustomobject]@{ Path = $BindingsPath; Defaults = $DefaultsPath; Actions = $Defaults.Count; Bindings = $script:Bindings }
    return
}

if (-not $IsWindows -or [Threading.Thread]::CurrentThread.GetApartmentState() -ne 'STA') {
    throw (Local 'Для редактора запустите PowerShell на Windows с параметром -STA.' 'Run PowerShell with -STA on Windows to open the editor.')
}
Add-Type -AssemblyName System.Windows.Forms
Add-Type -AssemblyName System.Drawing
[System.Windows.Forms.Application]::EnableVisualStyles()
if (-not ('VictoryKeyEditor.Modifiers' -as [type])) {
    Add-Type -TypeDefinition @'
using System.Runtime.InteropServices;
namespace VictoryKeyEditor {
    public static class Modifiers {
        [DllImport("user32.dll")]
        private static extern short GetAsyncKeyState(int key);
        public static bool Down(int key) { return (GetAsyncKeyState(key) & 0x8000) != 0; }
    }
}
'@
}

$KeyNames = @{
    1 = 'ЛКМ'; 2 = 'ПКМ'; 4 = 'Средняя кнопка'; 5 = 'Боковая кнопка 1'; 6 = 'Боковая кнопка 2'
    8 = 'Backspace'; 9 = 'Tab'; 13 = 'Enter'; 27 = 'Esc'; 32 = 'Пробел'
    160 = 'Левый Shift'; 161 = 'Правый Shift'; 162 = 'Левый Ctrl'; 163 = 'Правый Ctrl'
    164 = 'Левый Alt'; 165 = 'Правый Alt'
}

if (!$Russian) {
    $KeyNames = @{
        1 = 'Left mouse'; 2 = 'Right mouse'; 4 = 'Middle mouse'; 5 = 'Mouse button 4'; 6 = 'Mouse button 5'
        8 = 'Backspace'; 9 = 'Tab'; 13 = 'Enter'; 27 = 'Esc'; 32 = 'Space'
        160 = 'Left Shift'; 161 = 'Right Shift'; 162 = 'Left Ctrl'; 163 = 'Right Ctrl'
        164 = 'Left Alt'; 165 = 'Right Alt'
    }
}

function Format-Key([int]$Key) {
    if ($KeyNames.ContainsKey($Key)) { return $KeyNames[$Key] }
    $name = [Enum]::GetName([System.Windows.Forms.Keys], $Key)
    if ($name) { return $name }
    "VK $Key"
}

function New-Button([string]$Text) {
    $control = [System.Windows.Forms.Button]::new()
    $control.Text = $Text
    $control.AutoSize = $true
    $control
}

function Get-KeyFromDialog {
    $dialog = [System.Windows.Forms.Form]::new()
    try {
        $dialog.Text = (Local 'Назначить клавишу' 'Assign key')
        $dialog.StartPosition = 'CenterParent'
        $dialog.FormBorderStyle = 'FixedDialog'
        $dialog.MinimizeBox = $false
        $dialog.MaximizeBox = $false
        $dialog.ShowInTaskbar = $false
        $dialog.ClientSize = [System.Drawing.Size]::new(380, 115)
        $hint = [System.Windows.Forms.Label]::new()
        $hint.Text = (Local 'Нажмите клавишу. F1 и F9 зарезервированы.' 'Press a key. F1 and F9 are reserved.')
        $hint.SetBounds(12, 12, 355, 22)
        $capture = [System.Windows.Forms.TextBox]::new()
        $capture.ReadOnly = $true
        $capture.ShortcutsEnabled = $false
        $capture.SetBounds(12, 39, 354, 24)
        $cancel = New-Button (Local 'Отмена' 'Cancel')
        $cancel.SetBounds(280, 76, 86, 24)
        $cancel.DialogResult = 'Cancel'
        $dialog.Controls.AddRange([System.Windows.Forms.Control[]]@($hint, $capture, $cancel))
        $dialog.ActiveControl = $capture
        $capture.add_PreviewKeyDown({ param($sender, $eventArgs) $eventArgs.IsInputKey = $true })
        $capture.add_KeyDown({
            param($sender, $eventArgs)
            $eventArgs.Handled = $true
            $eventArgs.SuppressKeyPress = $true
            $window = $sender.FindForm()
            $key = [int]$eventArgs.KeyCode
            switch ($key) {
                16 { $key = 160 + [int][VictoryKeyEditor.Modifiers]::Down(161) }
                17 { $key = 162 + [int][VictoryKeyEditor.Modifiers]::Down(163) }
                18 { $key = 164 + [int][VictoryKeyEditor.Modifiers]::Down(165) }
            }
            if (Test-VirtualKey $key) {
                $window.Tag = $key
                $window.DialogResult = 'OK'
            } else {
                $sender.Text = (Local 'Эта клавиша недоступна.' 'This key is unavailable.')
            }
        })
        if ($dialog.ShowDialog($Form) -eq 'OK') { return [int]$dialog.Tag }
    } finally {
        $dialog.Dispose()
    }
}

$Form = [System.Windows.Forms.Form]::new()
$Form.Text = (Local 'VIctory-Cyb3r — назначение клавиш' 'VIctory-Cyb3r — key bindings')
$Form.StartPosition = 'CenterScreen'
$Form.AutoScaleMode = 'Dpi'
$Form.ClientSize = [System.Drawing.Size]::new(950, 650)
$Form.MinimumSize = [System.Drawing.Size]::new(780, 490)
$Form.Font = [System.Drawing.Font]::new('Segoe UI', 10)
$script:Dirty = $false

$Layout = [System.Windows.Forms.TableLayoutPanel]::new()
$Layout.Dock = 'Fill'
$Layout.Padding = [System.Windows.Forms.Padding]::new(12)
$Layout.ColumnCount = 1
$Layout.RowCount = 4
[void]$Layout.RowStyles.Add([System.Windows.Forms.RowStyle]::new('Absolute', 42))
[void]$Layout.RowStyles.Add([System.Windows.Forms.RowStyle]::new('Percent', 100))
[void]$Layout.RowStyles.Add([System.Windows.Forms.RowStyle]::new('Absolute', 28))
[void]$Layout.RowStyles.Add([System.Windows.Forms.RowStyle]::new('Absolute', 50))
$Form.Controls.Add($Layout)

$Header = [System.Windows.Forms.Label]::new()
$Header.Text = (Local "Профиль $Profile · изменения вступят в силу после перезапуска игры" "Profile $Profile. Changes apply after restarting the game.")
$Header.Dock = 'Fill'
$Header.TextAlign = 'MiddleLeft'
$Layout.Controls.Add($Header, 0, 0)

$Editor = [System.Windows.Forms.TableLayoutPanel]::new()
$Editor.Dock = 'Fill'
$Editor.ColumnCount = 2
$Editor.RowCount = 1
[void]$Editor.ColumnStyles.Add([System.Windows.Forms.ColumnStyle]::new('Percent', 100))
[void]$Editor.ColumnStyles.Add([System.Windows.Forms.ColumnStyle]::new('Absolute', 222))
$Layout.Controls.Add($Editor, 0, 1)

$Grid = [System.Windows.Forms.DataGridView]::new()
$Grid.Dock = 'Fill'
$Grid.ReadOnly = $true
$Grid.SelectionMode = 'FullRowSelect'
$Grid.MultiSelect = $false
$Grid.AllowUserToAddRows = $false
$Grid.AllowUserToDeleteRows = $false
$Grid.AllowUserToResizeRows = $false
$Grid.RowHeadersVisible = $false
$Grid.AutoSizeColumnsMode = 'Fill'
[void]$Grid.Columns.Add('context', (Local 'Режим' 'Mode'))
[void]$Grid.Columns.Add('action', (Local 'Действие' 'Action'))
[void]$Grid.Columns.Add('keys', (Local 'Клавиши' 'Keys'))
$Grid.Columns[0].FillWeight = 69
$Grid.Columns[1].FillWeight = 174
$Grid.Columns[2].FillWeight = 130
foreach ($column in $Grid.Columns) { $column.SortMode = 'NotSortable' }
$Editor.Controls.Add($Grid, 0, 0)

$Details = [System.Windows.Forms.TableLayoutPanel]::new()
$Details.Padding = [System.Windows.Forms.Padding]::new(8, 0, 0, 0)
$Details.Dock = 'Fill'
$Details.ColumnCount = 1
$Details.RowCount = 7
[void]$Details.RowStyles.Add([System.Windows.Forms.RowStyle]::new('Absolute', 27))
[void]$Details.RowStyles.Add([System.Windows.Forms.RowStyle]::new('Percent', 100))
for ($row = 2; $row -lt 7; $row++) {
    [void]$Details.RowStyles.Add([System.Windows.Forms.RowStyle]::new('Absolute', 40))
}
$Editor.Controls.Add($Details, 1, 0)
$SelectedLabel = [System.Windows.Forms.Label]::new()
$SelectedLabel.Text = (Local 'Клавиши действия' 'Keys for this action')
$SelectedLabel.Dock = 'Fill'
$Details.Controls.Add($SelectedLabel, 0, 0)
$KeyList = [System.Windows.Forms.ListBox]::new()
$KeyList.Dock = 'Fill'
$Details.Controls.Add($KeyList, 0, 1)
$AssignButton = New-Button (Local 'Заменить выбранную' 'Replace selected')
$AddButton = New-Button (Local 'Добавить клавишу' 'Add key')
$MouseButton = New-Button (Local 'Добавить кнопку мыши' 'Add mouse button')
$RemoveButton = New-Button (Local 'Убрать выбранную' 'Remove selected')
$RestoreButton = New-Button (Local 'Сбросить действие' 'Reset action')
$row = 2
foreach ($button in @($AssignButton, $AddButton, $MouseButton, $RemoveButton, $RestoreButton)) {
    $button.Dock = 'Fill'
    $Details.Controls.Add($button, 0, $row)
    ++$row
}

$Status = [System.Windows.Forms.Label]::new()
$Status.Dock = 'Fill'
$Status.AutoEllipsis = $true
$Status.TextAlign = 'MiddleLeft'
$Layout.Controls.Add($Status, 0, 2)
$Footer = [System.Windows.Forms.FlowLayoutPanel]::new()
$Footer.Dock = 'Fill'
$Footer.FlowDirection = 'RightToLeft'
$Layout.Controls.Add($Footer, 0, 3)
$CloseButton = New-Button (Local 'Закрыть' 'Close')
$SaveButton = New-Button (Local 'Сохранить' 'Save')
$ResetButton = New-Button (Local 'Сбросить весь профиль' 'Reset profile')
foreach ($button in @($CloseButton, $SaveButton, $ResetButton)) {
    $button.Margin = [System.Windows.Forms.Padding]::new(5, 8, 5, 4)
    $Footer.Controls.Add($button)
}

function Show-Status([string]$Text, [bool]$Warning = $false) {
    $Status.Text = $Text
    $Status.ForeColor = if ($Warning) { [System.Drawing.Color]::DarkRed } else { [System.Drawing.Color]::DimGray }
}

function Format-BindingKeys([int[]]$Keys) {
    if ($Keys.Count -eq 0) { return '—' }
    ($Keys | ForEach-Object { Format-Key $_ }) -join ', '
}

$Rows = @{}
foreach ($id in $Defaults.Keys) {
    $context, $action = $id.Split('.', 2)
    $label = if ($Labels.ContainsKey($id)) { $Labels[$id] } else { $action }
    $index = $Grid.Rows.Add([object[]]@($GroupNames[$context], $label, (Format-BindingKeys $script:Bindings[$id])))
    $Grid.Rows[$index].Tag = $id
    $Rows[$id] = $Grid.Rows[$index]
}

function Get-SelectedAction {
    if ($Grid.CurrentRow) { [string]$Grid.CurrentRow.Tag }
}

function Sync-SelectedKeys {
    $id = Get-SelectedAction
    $KeyList.Items.Clear()
    if ($id) {
        foreach ($key in $script:Bindings[$id]) { [void]$KeyList.Items.Add((Format-Key $key)) }
        if ($KeyList.Items.Count -gt 0) { $KeyList.SelectedIndex = 0 }
    }
}

function Set-ActionKeys([string]$Id, [int[]]$Keys) {
    $script:Bindings[$Id] = $Keys
    $Rows[$Id].Cells[2].Value = Format-BindingKeys $Keys
    $script:Dirty = $true
    Sync-SelectedKeys
    Show-Status (Local 'Изменения ожидают сохранения.' 'Unsaved changes.')
}

function Add-ActionKey([int]$Key, [bool]$Replace) {
    $id = Get-SelectedAction
    if (-not $id) { return }
    $keys = [Collections.Generic.List[int]]::new([int[]]$script:Bindings[$id])
    $index = $KeyList.SelectedIndex
    if ($keys.Contains($Key)) {
        if ($Replace -and $index -ge 0 -and $keys[$index] -eq $Key) { return }
        Show-Status (Local 'Эта клавиша уже назначена данному действию.' 'This key is already assigned to the action.') $true
        return
    }
    if ($Replace -and $index -ge 0) {
        $keys[$index] = $Key
    } else {
        $keys.Add($Key)
    }
    Set-ActionKeys $id $keys.ToArray()
    $context = $id.Split('.')[0]
    foreach ($other in $Defaults.Keys) {
        $otherContext = $other.Split('.')[0]
        if ($other -ne $id -and ($context -eq 'common' -or $otherContext -eq 'common' -or $otherContext -eq $context) -and
            $script:Bindings[$other] -contains $Key) {
            Show-Status (Local "Клавиша также назначена действию «$($Rows[$other].Cells[1].Value)»." "This key is also assigned to $($Rows[$other].Cells[1].Value).") $true
            break
        }
    }
}

$Grid.add_SelectionChanged({ Sync-SelectedKeys })
$AssignButton.add_Click({ $key = Get-KeyFromDialog; if ($null -ne $key) { Add-ActionKey $key $true } })
$AddButton.add_Click({ $key = Get-KeyFromDialog; if ($null -ne $key) { Add-ActionKey $key $false } })
$MouseMenu = [System.Windows.Forms.ContextMenuStrip]::new()
foreach ($key in 1, 2, 4, 5, 6) {
    $item = $MouseMenu.Items.Add((Format-Key $key))
    $item.Tag = $key
    $item.add_Click({ param($sender, $eventArgs) Add-ActionKey ([int]$sender.Tag) $false })
}
$MouseButton.add_Click({ $MouseMenu.Show($MouseButton, [System.Drawing.Point]::new(0, $MouseButton.Height)) })
$RemoveButton.add_Click({
    $id = Get-SelectedAction
    if ($id -and $KeyList.SelectedIndex -ge 0) {
        $keys = [Collections.Generic.List[int]]::new([int[]]$script:Bindings[$id])
        $keys.RemoveAt($KeyList.SelectedIndex)
        Set-ActionKeys $id $keys.ToArray()
    }
})
$RestoreButton.add_Click({
    $id = Get-SelectedAction
    if ($id) { Set-ActionKeys $id ([int[]]$Defaults[$id].Clone()) }
})
$ResetButton.add_Click({
    $script:Bindings = New-DefaultBindings
    foreach ($id in $Defaults.Keys) { $Rows[$id].Cells[2].Value = Format-BindingKeys $script:Bindings[$id] }
    Sync-SelectedKeys
    $script:Dirty = $true
    Show-Status (Local 'Исходные назначения восстановлены в редакторе. Нажмите «Сохранить».' 'Defaults restored in the editor. Select Save to apply them.')
})
$SaveButton.add_Click({
    if ($script:ReadError -and [System.Windows.Forms.MessageBox]::Show($Form,
        (Local 'Текущий файл содержит ошибки. Заменить его показанными назначениями?' 'The current file contains errors. Replace it with the displayed bindings?'),
        (Local 'Замена профиля' 'Replace profile'), 'YesNo', 'Warning') -ne 'Yes') { return }
    try {
        Save-Bindings $script:Bindings
        $script:Dirty = $false
        $script:ReadError = $null
        Show-Status (Local "Сохранено в $BindingsPath" "Saved to $BindingsPath")
    } catch {
        Show-Status $_.Exception.Message $true
    }
})
$CloseButton.add_Click({ $Form.Close() })
$Form.add_FormClosing({
    param($sender, $eventArgs)
    if ($script:Dirty -and [System.Windows.Forms.MessageBox]::Show($Form,
        (Local 'Закрыть редактор без сохранения изменений?' 'Close the editor without saving your changes?'), (Local 'Несохранённые изменения' 'Unsaved changes'), 'YesNo', 'Question') -ne 'Yes') {
        $eventArgs.Cancel = $true
    }
})

Sync-SelectedKeys
if ($script:ReadError) { Show-Status $script:ReadError $true } else { Show-Status $BindingsPath }
try {
    [void]$Form.ShowDialog()
} finally {
    $MouseMenu.Dispose()
    $Form.Dispose()
}
