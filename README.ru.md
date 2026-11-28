# VIctory-Cyb3r

[English](README.md)

![Обложка VIctory-Cyb3r](docs/media/cover.png)

VIctory-Cyb3r — сборка из исходников слоя совместимости Xbox Series для Windows на базе VIctory. В ней добавлены раскладка для клавиатуры и мыши и лаунчер с профилем Series S и выводом 1920×1080.

## Требования

- Windows 11 x64 и PowerShell 7.
- Процессор с AVX2 и видеокарта с Direct3D 12, Shader Model 6.6 и поддержкой mesh shaders.
- Rust и Cargo с целью `x86_64-pc-windows-msvc`, MSVC Build Tools и Windows SDK. Версия Rust 1.98.1 закреплена в [rust-toolchain.toml](rust-toolchain.toml).
- Собственная полная локальная копия игры для Xbox Series. Файл `game_scarlett_master.exe` должен лежать в папке игры.
- Локальная копия таблиц BCPack, которую вы вправе использовать. Храните игровые файлы, таблицы и созданный кеш вне репозитория. [Правила хранения файлов](docs/asset-policy.md)

## Быстрый запуск

1. Установи [PowerShell 7](https://learn.microsoft.com/powershell/scripting/install/installing-powershell-on-windows), [Rust через rustup](https://rust-lang.org/tools/install/) и [Visual Studio Build Tools](https://visualstudio.microsoft.com/downloads/#build-tools-for-visual-studio) с компонентом **Разработка классических приложений на C++**.
2. Клонируй репозиторий и открой **`Cyb3r.cmd`**. Укажи папку игры и файл таблиц BCPack. Для DLSS Quality укажи локальную папку DLL из [NVIDIA Streamline SDK](https://github.com/NVIDIA-RTX/Streamline).
3. При первом запуске лаунчер соберёт клиент и откроет игру в Full HD. В следующий раз просто открой **`Cyb3r.cmd`**. Настройки хранятся в `%LOCALAPPDATA%\VIctory-Cyb3r`.

Команда `Cyb3r.cmd setup` меняет пути. Команда `Cyb3r.cmd warm` прогревает кеш без запуска игры. Для пересборки из исходников есть команда ниже.

## Ручной запуск

```powershell
cargo build --locked --profile diag -p victory --features diagnostics
$game = Read-Host 'Папка игры'
$tables = Read-Host 'Файл таблиц BCPack'
$streamline = Read-Host 'Папка NVIDIA Streamline (необязательно)'
.\scripts\play-cyb3r.ps1 -GameDirectory $game -BCPackTables $tables -StreamlineDirectory $streamline
```

Лаунчер выбирает Series S, вывод 1920×1080 и ограничение 30 FPS. Генерация кадров при запуске выключена. Встреченные в игре конвейеры записываются для офлайн-прогрева. [Исходник лаунчера](scripts/play-cyb3r.ps1)

| Параметр | Действие |
| --- | --- |
| `-Windowed` | Запустить игру в окне. |
| `-MouseSensitivity 1.25` | Настроить чувствительность мыши. По умолчанию `1.0`. |
| `-NoMouse` | Использовать исходную раскладку клавиатуры. |
| `-Profile city-test` | Хранить сейвы и логи в отдельном локальном профиле. |
| `-CacheDirectory` | Указать отдельный кеш шейдеров и конвейеров. |
| `-WarmOnly` | Перевести локальные шейдеры, собрать записанные конвейеры и выйти. |

После прерывания прогрев продолжится с сохранённого места. Чтобы добавить конвейеры других уровней, посети их в игре и снова прогрей тот же кеш. Диагностические журналы хранятся в выбранном локальном профиле.

## Управление

Щёлкните внутри игры или нажмите **F9**, чтобы захватить мышь. **F9** освобождает её. **Alt+Tab** временно освобождает курсор, а при возвращении в игру захват восстанавливается, если он включён. В игре отображаются подсказки Xbox, поэтому в таблице указаны соответствующие кнопки.

| Клавиша или кнопка мыши | Действие или кнопка Xbox |
| --- | --- |
| **W A S D** | Движение левым стиком. |
| **Мышь** или **I J K L** | Камера правым стиком. |
| **ЛКМ** или **C** / **ПКМ** или **Z** | Правый триггер (RT) / левый триггер (LT). |
| **СКМ** или **H** / **левый Ctrl** | Нажатие правого стика (R3) / левого стика (L3). |
| **Enter** или **левый Shift** | A. В меню подтверждайте выбор клавишей Enter. |
| **Backspace** или **R** | B. В меню клавиша Backspace возвращает на предыдущий экран. |
| **E**, **F** или **Y** | Y. |
| **Пробел** или **X** | X. В режиме вождения пробел соответствует RB. |
| **Tab** / **Q** | Левый бампер (LB) / правый бампер (RB). |
| **Стрелки** | Крестовина. |
| **Esc** / **M** или **V** | Menu / View. |
| **G** | Включить или выключить режим вождения. В нём **W** — RT, **S** — LT, а **A D** управляют поворотом. При выходе из машины нажмите **G** снова. |

## Производительность

Замеры готовятся.

## Авторы

В основе VIctory-Cyb3r публичные исходники [VIctory-NVIDIA .8](https://github.com/trustno1-coder/VIctory-NVIDIA/tree/64d4931b3dd90305134512b805fc98f04119fb6e), созданные на базе [Marvisak/VIctory](https://github.com/Marvisak/VIctory). Изменения от 28 ноября 2026 года добавляют клавиатуру и мышь, настройку и офлайн-прогрев, загрузку внешних таблиц BCPack и сохранение параметров при перезапуске из F1 по реализации [VIctory-NVIDIA .9](https://github.com/trustno1-coder/VIctory-NVIDIA/releases/tag/v2026.11.27.9). Перенос таблиц основан на [Vice-Tay #366](https://github.com/TaynanGT/Vice-Tay/pull/366). [Авторы и участники исходного проекта](docs/credits.md)

## Лицензия

Исходный код распространяется по лицензии [GPL-3.0-or-later](LICENSE). VIctory-Cyb3r — независимый проект.
