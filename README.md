# VIctory-Cyb3r

[Русский](README.ru.md)

![VIctory-Cyb3r cover](docs/media/cover.png)

An experimental Windows fork of the VIctory Xbox Series compatibility layer with a local launcher and remappable keyboard and mouse controls.

[Quick start](#quick-start) · [Controls](#change-the-controls) · [Test PC](#benchmark-system)

## Measured progress

**Current lab target — Series X at 2560×1440**, DLSS Quality preset K, frame generation off. The public quick launcher starts in **Series S at 1920×1080**. The first stability milestone is **30 rendered FPS (33.3 ms per frame)**. The longer-term target is **60 FPS**. Heavy scenes remain below both.

| Local Series X test on RTX 5060 Ti | Median rendered FPS | Range across measured windows | Median window P99 |
| --- | ---: | ---: | ---: |
| FoxHound v0.8.2 · Starlet Motel | **17.2** | 16.6–17.9 | 92.95 ms |
| FoxHound v0.8.2 · open water, Gone Fishing | **20.6** | 13.6–22.7 | 115.95 ms |

The motel test used the same save as an earlier Kemerd run at **17.7 FPS**. Different pipeline queues and caches prevent a direct speedup estimate. On the boat, the pipeline queue was empty and **8.09%** of measured frame intervals exceeded 100 ms. The sampled frames showed the water surface and faces without large dark tiles. Underwater rendering, dense traffic and the full campaign still need coverage. [FoxHound source release](https://github.com/readmet3xt-lab/foxhound/releases/tag/v0.8.2)

![Series X 1440p FPS and frame pacing followed by the November 28 Full HD control](docs/media/frame-pacing.png)

- **December 1, Starlet Motel.** At Series X 1440p with DLSS Quality/K and frame generation off, Cyb3r rendered a median **22.5 FPS (44.5 ms)** in 11 comparable windows with an empty pipeline queue. A faster byte-comparison candidate measured **22.05 FPS** in 10 comparable windows after warming. It stayed in the lab. [Byte-scan source](https://github.com/mauri9911/Blacksi-Port/blob/69268c694c2c5dd377d4686085206b8f55d486d5/crates/victory-gpu/src/shadow.rs#L2453-L2462)
- **December 1, open water.** A paired NVIDIA shader experiment changed the intended shader. The sampled shoreline showed no black tiles with either setting. Median window P99 went from **84.75 to 81.3 ms**, while the longest interval went from **127.1 to 380.8 ms**. The change remains experimental. [NVIDIA water patch](https://github.com/trustno1-coder/VIctory-NVIDIA/pull/4496)
- **December 1, GPU constant gathering.** Two matched Broadside runs gained **5.8% and 6.6%** in rendered FPS. In Cyb3r, exact GPU buffer tests passed, then a warmed in-game run alternating the switch measured **22.17 FPS off and 22.08 FPS on**. The Cyb3r implementation is a lab candidate. [Broadside source patch](https://github.com/Kemerd/Broadside-RT/pull/40)
- **November 30, Cyb3r weather shader.** On the RTX 5060 Ti, the previously rejected weather compute pipeline went from **0/1 to 1/1** successful D3D12 creation. The GPU test passed and a normal game launch confirmed that the title bound and created the pipeline. The new shader cache prepared 2,464 recorded pipelines in 165 seconds. This check established compatibility for that shader. A paired FPS measurement is pending. [Upstream shader change](https://github.com/DoubleGhosty/cool_fox/pull/130)
- **November 30, FoxHound 0.8.2 comparison.** Lucia's head and hair appeared in two Washington Beach runs at 1080p, DLSS Quality/K and frame generation off. In late windows with 4,300–4,800 draws and an empty pipeline queue, medians were **21.45 and 20.7 rendered FPS**. Earlier Kemerd samples in the same workload band measured **19.7–19.9 FPS**, a difference of roughly **6%** across the two runtimes with separate caches. The FoxHound results are a reference for further Cyb3r work. [FoxHound source release](https://github.com/readmet3xt-lab/foxhound/releases/tag/v0.8.2)

<details>
<summary>Full HD control and earlier scene measurements</summary>

| Scene | Median rendered FPS | P10 rendered FPS | Median window mean |
| --- | ---: | ---: | ---: |
| Gone Fishing, shoreline | 21.55 | 15.4 | 46.4 ms |
| Company Cars, hotel | 25.95 | 19.4 | 38.6 ms |
| Prologue | 26.3 | 20.2 | 38.0 ms |
| Feng Shui, road after loading | 18.85 | — | 53.05 ms |

P10 is the lower tenth percentile across timing windows. The shoreline and hotel each used 24 windows over 120 seconds with a warmed cache. The prologue used 51 windows over 260 seconds with an empty pipeline queue. Feng Shui is a short smoke test with four road windows and an empty pipeline queue. One menu transition was excluded. These are separate scene measurements.

- **Load time.** The Windows file cache for synchronous archive reads shortened the warmed Feng Shui load from **70.9 to 60.6 seconds (−14.4%)** in a same-save SATA A/B comparison. Both runs had an empty pipeline queue. [Upstream file I/O change](https://github.com/trustno1-coder/VIctory-NVIDIA/pull/941)
- **SATA → NVMe.** One paired Feng Shui run using the same executable, save and cache seed reached the first world sample in 67.34 → 63.19 seconds (−6.2%). Peak queued PSOs differed (155 on SATA, 59 on NVMe). The six later road windows measured medians of 20.45 → 20.75 rendered FPS and 49.0 → 48.3 ms. A repeat with both queues empty is needed to measure the effect on frame rate.
- **Pipeline warm-up.** The initial 23.4-minute warm-up built 5,048 of 5,055 pipelines in the startup library. Queuing the prologue head blend-shape pipeline early made it ready 67.8 seconds before first use in a separate comparison. Faces were visible in the inspected shots. [Upstream face pipeline change](https://github.com/trustno1-coder/VIctory-NVIDIA/pull/703)
- **City route.** A diagnostic walk at Washington Beach measured a 17.0 FPS median over nine five-second samples. A two-minute night drive returned 14.1 FPS median and 12.8 FPS P10. Both runs recorded frames. The Feng Shui smoke test showed visible hair and facial details, with black surfaces still visible on some roadside objects.

</details>

## Quick start

1. Install PowerShell 7, Rust via rustup, and Visual Studio Build Tools. In Build Tools, select **Desktop development with C++**, including MSVC and a Windows SDK. Install Git for Windows if the `git` command is unavailable. [PowerShell](https://learn.microsoft.com/powershell/scripting/install/install-powershell-on-windows) · [Rustup](https://rust-lang.org/tools/install/) · [Build Tools](https://visualstudio.microsoft.com/downloads/#build-tools-for-visual-studio) · [Git](https://git-scm.com/install/windows)
2. Clone the project and open `Cyb3r.cmd`.

   ```powershell
   git clone https://github.com/Cybertat1on/VIctory-Cyb3r.git
   cd VIctory-Cyb3r
   .\Cyb3r.cmd
   ```
3. Choose **Set up and play**. Select your game, BCPack table file, and optional NVIDIA Streamline folder. The launcher builds the client on first use and remembers your choices. Use **Play** for subsequent launches or **Warm shaders, then play** after a rebuild or driver update.

| What setup asks for | What to select |
| --- | --- |
| Game | `game_scarlett_master.exe` from your complete local Xbox Series game files. In text mode, enter the folder containing that executable. |
| BCPack tables | Your authorized local table file, exactly **77,982 bytes**. |
| NVIDIA Streamline | Optional. Select a folder containing `sl.interposer.dll`, `sl.common.dll`, `sl.dlss.dll`, and `nvngx_dlss.dll` to enable DLSS Quality. Choose **Cancel** to skip DLSS. |

The client requires Windows 11 x64, an AVX2-capable processor, and a Direct3D 12 GPU with Shader Model 6.6 and mesh shaders. Rustup reads the pinned Rust 1.98.1 toolchain from the checkout. Keep your game, BCPack tables, and Streamline files outside the checkout. [Pinned toolchain](rust-toolchain.toml) · [Asset policy](docs/asset-policy.md)

| To… | Run |
| --- | --- |
| Open the launch menu | `Cyb3r.cmd` |
| Launch directly with the current cache | `Cyb3r.cmd play` |
| Launch with driving controls for an in-car save | `Cyb3r.cmd drive` |
| Set up paths again after moving files | `Cyb3r.cmd setup en` or `Cyb3r.cmd setup ru` |
| Warm the shader and recorded pipeline cache after setup | `Cyb3r.cmd warm` |
| Warm the cache and launch when it completes | `Cyb3r.cmd warm-play` |
| Rebuild the client after updating the checkout | `Cyb3r.cmd build` |
| Change keyboard or mouse bindings | `Cyb3r-Controls.cmd` |

`warm-play` prebuilds previously used pipelines once at least 1,000 distinct records match the pipeline book. With less history it runs the full warm-up. Use `warm` to process the full book at any time. New scenes can still compile pipelines during play.

Canceling either required file selection keeps the existing settings. For text prompts, run `pwsh -File .\scripts\start-cyb3r.ps1 -Setup`.

Your launcher settings are saved in `%LOCALAPPDATA%\VIctory-Cyb3r\launcher.json`. A fresh profile starts fullscreen at 1920×1080 with the Series S profile, a 30 FPS cap, and frame generation off. It prefers a secondary 1920×1080 display when available. Settings saved in the **F1** menu apply on the next launch.

## Change the controls

1. Open **`Cyb3r-Controls.cmd`**. The editor opens in Russian on a Russian Windows interface and in English otherwise. Run `Cyb3r.cmd controls en` or `Cyb3r.cmd controls ru` to choose a language explicitly.
2. Select an action in **Common**, **On foot**, or **Vehicle**. Use **Replace selected**, **Add key**, or **Add mouse button** to change the binding. **Remove selected** clears a single binding and **Reset action** restores its defaults.
3. Click **Save** and restart the game to apply your changes. Use **Reset profile** and save to restore all defaults.

For example, you can rebind the accelerator in **Vehicle** while keeping **W** for walking in **On foot**. With the default profile, assignments are saved under `%LOCALAPPDATA%\VIctory-Cyb3r\profiles\stable\key-bindings.cfg`. **F1** and **F9** are reserved.

<details>
<summary>Default keyboard and mouse layout</summary>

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

The bindings use the game's standard controller scheme, so the game shows Xbox button prompts. Use **Esc** to pause, **Enter** to confirm, **Backspace** to go back, and the arrow keys to navigate. **C** and **Z** mirror the trigger buttons on foot. During play, click inside the game window or press **F9** to capture the mouse. Press **F9** again to release it.

**F1** opens settings and frees the cursor. Closing settings restores capture if it is enabled and the game window has focus. **Alt+Tab** frees the cursor until you return to the game.

Releasing **F** switches the layout after an enter or exit input. Custom **Enter/exit** bindings switch it too. If the game cancels the action, press **G** to correct the layout. For prompts that use both sticks, hold **Right Ctrl** and use **WASD** for the left stick and **IJKL** for the right.

</details>

## Benchmark system

Test system used for the November 28–30, 2026 measurements.

| Component | Test configuration |
| --- | --- |
| OS | Windows 11 Pro x64 26H2, build 26300.9974 |
| CPU | AMD Ryzen 7 7800X3D, 8 cores / 16 threads |
| Motherboard | ASUS TUF GAMING B650-PLUS Rev 1.xx, BIOS 3057 (2024-10-29) |
| GPU | NVIDIA GeForce RTX 5060 Ti, 16 GB VRAM |
| GPU driver | NVIDIA 621.40, Windows driver 32.0.16.2140 |
| RAM | 32 GB ADATA/XPG, 2×16 GB AX5U6000C3016G-DTLABBK, running at DDR5-4800 |
| SATA test drive | Samsung SSD 860 EVO 1 TB, firmware RVT04B6Q |
| Current game drive | ADATA LEGEND 960 1 TB NVMe, firmware A232W74H |
| Game | Xbox Series 1.0.2.1 |
| Current lab profile | Series X, 1706×960 input to 2560×1440 output, DLSS Quality preset K, frame generation off, NVMe |
| Quick launcher and historical Full HD control | Series S, 1280×720 input to 1920×1080 fullscreen output, DLSS Quality preset K, 30 FPS cap, frame generation off. The November 28 control was on SATA. |
| Upscaling libraries | NVIDIA Streamline 2.14.16.0, DLSS DLL 310.9.16.0 |

The shoreline and hotel reference runs used build `1ae30e1`. The Feng Shui road check used `a745a3d`. The measured DLSS profile uses a GeForce RTX GPU. Other GPUs and RAM capacities still need profiling.

## Advanced launch

<details>
<summary>Build from source and pass launch options</summary>

```powershell
cargo build --locked --profile diag -p victory --features 'diagnostics,blake3/pure'
$game = Read-Host 'Game folder'
$tables = Read-Host 'BCPack table file'
$streamline = Read-Host 'NVIDIA Streamline folder (optional)'
.\scripts\play-cyb3r.ps1 -GameDirectory $game -BCPackTables $tables -StreamlineDirectory $streamline
```

| Option | Effect |
| --- | --- |
| `-Windowed` | Start in a window. |
| `-MouseSensitivity 1.25` | Set mouse look sensitivity. The default is `1.0`. |
| `-NoMouse` | Use the original keyboard layout. |
| `-NoArchiveCache` | Disable the Windows file cache for synchronous reads of local game archives. |
| `-Profile city-test` | Keep saves, bindings, and logs in a separate local profile. |
| `-CacheDirectory` | Use a separate local shader and pipeline cache. |
| `-WarmOnly` | Translate local shaders and compile recorded pipelines, then exit. |

The launcher records pipelines encountered in play. After visiting another scene, exit the game and warm the same cache again. If you used a custom `-CacheDirectory`, pass it again with `-WarmOnly` to `play-cyb3r.ps1`. Warm-up resumes from completed work after an interruption. [Launcher source](scripts/play-cyb3r.ps1)

For an existing checkout, close the game, pull the updates, run `Cyb3r.cmd build`, then choose **Warm shaders, then play**. Game paths, save data and bindings are stored separately from the build.

</details>

## Credits

VIctory-Cyb3r uses public [VIctory-NVIDIA .8](https://github.com/trustno1-coder/VIctory-NVIDIA/tree/64d4931b3dd90305134512b805fc98f04119fb6e), built on [Marvisak/VIctory](https://github.com/Marvisak/VIctory). Changes dated November 28, 2026 add the keyboard and mouse layout, local setup and offline warm-up, external BCPack input and the F1 restart settings from [VIctory-NVIDIA .9](https://github.com/trustno1-coder/VIctory-NVIDIA/releases/tag/v2026.11.27.9). External BCPack work follows [Vice-Tay #366](https://github.com/TaynanGT/Vice-Tay/pull/366). See the [upstream contributor credits](docs/credits.md).

## License

The code is licensed under [GPL-3.0-or-later](LICENSE). VIctory-Cyb3r is an independent project.
