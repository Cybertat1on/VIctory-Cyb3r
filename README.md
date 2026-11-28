# VIctory-Cyb3r

[Русский](README.ru.md)

![VIctory-Cyb3r cover](docs/media/cover.png)

VIctory-Cyb3r is a source-only Windows fork of the VIctory Xbox Series compatibility layer. It adds a keyboard and mouse layout and a launcher for the Series S profile with 1920×1080 output. The port is experimental.

## Requirements

- Windows 11 x64 and PowerShell 7.
- An AVX2-capable CPU and a Direct3D 12 GPU with Shader Model 6.6 and mesh shader support.
- Rust and Cargo with the `x86_64-pc-windows-msvc` target, MSVC Build Tools and a Windows SDK. The checkout pins Rust 1.98.1 in [rust-toolchain.toml](rust-toolchain.toml).
- Your own complete local Xbox Series game files, with `game_scarlett_master.exe` in the game directory.
- A local copy of the BCPack format tables you are authorised to use. Keep the game files, tables and derived cache outside the checkout. [Asset policy](docs/asset-policy.md)

## Quick start

1. Install [PowerShell 7](https://learn.microsoft.com/powershell/scripting/install/installing-powershell-on-windows), [Rust via rustup](https://rust-lang.org/tools/install/) and the [Visual Studio Build Tools](https://visualstudio.microsoft.com/downloads/#build-tools-for-visual-studio) with **Desktop development with C++**.
2. Clone this repository and open **`Cyb3r.cmd`**. Select your game folder and BCPack table file. To enable DLSS Quality, select the local [NVIDIA Streamline SDK](https://github.com/NVIDIA-RTX/Streamline) DLL directory.
3. The launcher builds on first use and opens Full HD. On later runs, open **`Cyb3r.cmd`** again. Settings stay in `%LOCALAPPDATA%\VIctory-Cyb3r`.

Run `Cyb3r.cmd setup` to change the saved paths. Run `Cyb3r.cmd warm` to warm the cache without starting the game. The manual command below rebuilds from source.

## Manual launch

```powershell
cargo build --locked --profile diag -p victory --features 'diagnostics,blake3/pure'
$game = Read-Host 'Game folder'
$tables = Read-Host 'BCPack table file'
$streamline = Read-Host 'NVIDIA Streamline folder (optional)'
.\scripts\play-cyb3r.ps1 -GameDirectory $game -BCPackTables $tables -StreamlineDirectory $streamline
```

A fresh profile starts in Series S with 1920×1080 output, a 30 FPS cap and frame generation disabled. Fullscreen prefers a secondary 1920×1080 display when available. Changes saved in **F1** apply on the next start. The launcher records pipelines encountered in play for offline warm-up. [Launcher source](scripts/play-cyb3r.ps1)

| Option | Effect |
| --- | --- |
| `-Windowed` | Start in a window. |
| `-MouseSensitivity 1.25` | Set mouse look sensitivity. The default is `1.0`. |
| `-NoMouse` | Use the original keyboard layout. |
| `-NoArchiveCache` | Disable the Windows file cache for synchronous reads of local game archives. |
| `-Profile city-test` | Keep saves and logs in a separate local profile. |
| `-CacheDirectory` | Use a separate local shader and pipeline cache. |
| `-WarmOnly` | Translate local shaders and compile recorded pipelines, then exit. |

The warm-up resumes from completed work after an interruption. To add pipelines from other levels, visit those levels and warm the same cache again. Diagnostic logs stay under the selected local profile.

## Controls

Open **`Cyb3r-Controls.cmd`** to change on-foot and vehicle bindings. You can also run `Cyb3r.cmd controls`. Saved changes apply the next time you start the game. The editor can restore the default layout.

The GTA V-style layout uses the game's standard controller scheme. In-game prompts show Xbox buttons. Click inside the game or press **F9** to capture the mouse. **F9** releases it. **Alt+Tab** releases it until the game regains focus.

| Key | On foot | In a vehicle |
| --- | --- | --- |
| **W A S D** | Move | **W** accelerate, **S** brake and reverse, **A D** steer |
| **Mouse** or **I J K L** | Camera | Camera |
| **F** | Enter vehicle | Exit vehicle |
| **Space** | Jump | Handbrake |
| **Left Shift** / **Left Ctrl** | Sprint / stealth | |
| **Left mouse** / **right mouse** | Fire / aim | Fire from vehicle |
| **E** | Interact | Horn |
| **Tab** / **Q** | Weapon wheel / cover | **Tab** weapon wheel |
| **Up arrow** / **V** | Phone / change camera | Phone / change camera |

Use **Esc** to pause, **Enter** to confirm, **Backspace** to go back and the arrow keys to navigate. **C** and **Z** also act as the on-foot triggers and as throttle and brake in a vehicle.

**F** sends the enter or exit command and switches the layout. If a cutscene takes over, entry fails, or a save loads in the driver's seat, press **G** once to select the correct layout.

## Performance

![Rendered FPS and frame time in two benchmark scenes](docs/media/frame-pacing.png)

Measured on a Ryzen 7 7800X3D, GeForce RTX 5060 Ti 16 GB (driver 621.40), 32 GB DDR5-4800, a SATA SSD and Windows 11 Pro. The fullscreen build used the secondary 1920×1080 display, Series S, DLSS Quality at 1280×720 internal resolution, a 30 FPS cap and frame generation disabled.

| Scene | Median rendered FPS | P10 rendered FPS | Median interval-mean frame time |
| --- | ---: | ---: | ---: |
| Gone Fishing, shoreline | 21.55 | 15.4 | 46.4 ms |
| Company Cars, hotel | 25.95 | 19.4 | 38.6 ms |

Each run sampled 24 reporting windows over 120 seconds with a warmed cache. P10 is the 10th percentile across those windows. The first warm-up took 23.4 minutes and built 5,048 of 5,055 pipelines in the startup library.

A separate diagnostic walk reached Washington Beach on foot. Nine five-second samples outside the hotel ranged from 14.4 to 18.8 rendered FPS, with a median of 17.0 and no queued pipelines. A two-minute night drive included traffic, stops and collisions. It reached a median of 14.1 rendered FPS and a P10 of 12.8. The pipeline queue peaked at two. Both tests included frame capture. Downtown routes, police chases and the full campaign are still unverified.

The prologue head blend-shape pipeline is now queued at creation. In an isolated comparison on the same GPU, it was ready 67.8 seconds before the first bind. The control finished 74 ms after the bind. Faces were visible in the inspected frames of both runs. [Upstream change](https://github.com/trustno1-coder/VIctory-NVIDIA/pull/703)

With the normal launcher and warmed cache, the prologue measured 26.3 median rendered FPS and a P10 of 20.2 over 260 seconds. The pipeline queue stayed empty. The slowest reporting window was 12.8 FPS.

The launcher enables the Windows file cache for synchronous reads of game archives. On a Samsung 860 EVO SATA SSD, a warmed A/B test of the same Feng Shui save reached the first world timing sample in **70.9 → 60.6 seconds (14.4% less)** with an empty pipeline queue in both runs. The test measured loading time. [Upstream file I/O work](https://github.com/trustno1-coder/VIctory-NVIDIA/pull/941)

The tested DLSS profile targets GeForce RTX. The launcher can also start without Streamline on a GPU that meets the Direct3D 12 requirements. Performance on other GPUs and systems with less RAM has yet to be measured.

## Credits

VIctory-Cyb3r uses public [VIctory-NVIDIA .8](https://github.com/trustno1-coder/VIctory-NVIDIA/tree/64d4931b3dd90305134512b805fc98f04119fb6e), built on [Marvisak/VIctory](https://github.com/Marvisak/VIctory). Changes dated November 28, 2026 add the keyboard and mouse layout, local setup and offline warm-up, external BCPack input and the F1 restart settings from [VIctory-NVIDIA .9](https://github.com/trustno1-coder/VIctory-NVIDIA/releases/tag/v2026.11.27.9). External BCPack work follows [Vice-Tay #366](https://github.com/TaynanGT/Vice-Tay/pull/366). See the [upstream contributor credits](docs/credits.md).

## License

The code is licensed under [GPL-3.0-or-later](LICENSE). VIctory-Cyb3r is an independent project.
