# Order of the Sinking Star — Native Mac (Apple Silicon) Patch & Installer

Run your legally owned Windows Steam copy of **Order of the Sinking Star** (AppID `499170`) natively on macOS using [DAISY](https://github.com/nullmoth/daisy) — with full 3D graphics, Wwise audio, Steam integration, and MacBook Air cooling optimizations.

> **Important:** This repository contains **zero game files, zero shaders, and zero Valve/Steam files**. You must own the game on Steam and supply your own Windows game folder, with Steam for Mac running.

---

## Requirements

- **macOS 14+** (tested on Apple M4 MacBook Air)
- **A legally owned copy of *Order of the Sinking Star* on Steam** + **Steam for Mac** logged in
- **DAISY v1.2** installed at `/Applications/DAISY.app` ([download from `nullmoth/daisy` releases](https://github.com/nullmoth/daisy/releases))
- **Apple Command Line Tools**:
  ```bash
  xcode-select --install
  ```

---

## Step 1: Get Your Windows Steam Game Folder

Either copy the game folder from a Windows PC (`steamapps/common/Order of the Sinking Star`), **or** download it straight onto your Mac using Steam for Mac's built-in console:

1. Open Steam for Mac, then open the Steam Console by running in Terminal:
   ```bash
   open steam://open/console
   ```
2. Look up the current Windows depot ID for AppID `499170` on SteamDB (or use SteamCMD with `+@sSteamCmdForcePlatformType windows`), and download it into a local folder containing `sinking_star.exe`.

---

## Step 2: Build & Install the Mac App

```bash
git clone https://github.com/zur1801/order-of-the-sinking-star-mac.git
cd order-of-the-sinking-star-mac
./install.sh "/path/to/Order of the Sinking Star"
```

That single command automatically:
1. Backs up your vanilla DAISY files and applies `patches/daisy-v1.2-sinking-star.patch` to `/Applications/DAISY.app`.
2. Backs up any existing save files before rebuilding.
3. Converts `sinking_star.exe` into a native Apple Silicon app at `/Applications/Order of the Sinking Star.app`.
4. Writes `steam_appid.txt` (`499170`), restores your saves, adds cool/quiet FPS defaults to `Info.plist`, and signs the app.

### Optional flags
```bash
# Run at 60 FPS active instead of 45 FPS:
./install.sh --fps 60 "/path/to/Order of the Sinking Star"

# Restore vanilla /Applications/DAISY.app afterward:
./install.sh --revert-daisy
```

---

## Step 3: Play

1. Make sure **Steam for Mac** is open and logged in.
2. Double-click **Order of the Sinking Star** in `/Applications/`.
3. **First run:** DAISY automatically converts DirectX 12 shaders to Metal on demand (`conv12`) and caches them in `~/Library/Application Support/DAISY/Games/Order of the Sinking Star/learn/out/`. Expect brief pauses the first time you see a new area; afterward it stays cached.
4. **MacBook Air tip:** Press `Esc` in-game and select **Very Performance** graphics (disables local shadows, ambient occlusion, bloom, and FXAA while keeping full native resolution sharp). On an M4 MacBook Air, this + the adaptive 45/15 FPS pacer cut total battery power draw from **~22.8 W down to ~7.7 W**.

---

## What the Patch Fixes & Optimizes

Built on top of upstream [`nullmoth/daisy`](https://github.com/nullmoth/daisy) v1.2 (`886245e9`):

- **Steam for Mac compatibility (`steam64.m`):** Fixes `VersionMismatch No SteamUtils010` when macOS's `steamclient.dylib` omits `Steam_IsKnownInterface`.
- **3D rendering & file-handle fixes (`k32.c`, `pro.c`):** Raises macOS's `RLIMIT_NOFILE` limit (fixing black world / `EMFILE`), closes leaked file-mapping descriptors, and implements `ReadFileEx` + APC draining for Wwise audio (`Init.bnk`).
- **Metal / D3D12 optimizations (`d3d12.h`, `d3d11.m`, `d9glue.m`):**
  - Eliminates empty blit encoders on Apple Silicon and per-frame `CAMetalLayer` thrashing.
  - Adds a 1:1 `t.read()` fast path in `present_draw()`.
  - Avoids unnecessary Metal render-pass splits on unbound non-UAV barriers (while respecting Apple Silicon TBDR rules).
  - Supports `DiscardResource` / `BeginRenderPass(DISCARD)` (`MTLLoadActionDontCare`), cached VA lookups, lock-free PSO stride-variant lookup, and per-draw state deduplication.
- **Adaptive puzzle-game frame pacing (`d3d12.h`, `user32.m`, `game.m`, `w64.h`):**
  - Runs at `DAISY_FPS` (default `45`) during active play.
  - Smoothly glides down to `DAISY_IDLE_FPS` (default `15`) after `DAISY_IDLE_MS` (default `2500` ms) of no input, waking in `<1 ms` on any keyboard, mouse, or controller input.
  - Drops to `DAISY_BG_FPS` (`10`) when unfocused and `DAISY_OCC_FPS` (`5`) when minimized/hidden.

All pacing settings can be tuned anytime via `Info.plist` (`LSEnvironment`) or environment variables:
`DAISY_FPS`, `DAISY_IDLE_FPS`, `DAISY_IDLE_MS`, `DAISY_BG_FPS`, `DAISY_OCC_FPS`.

---

## Credits & License

- Powered by [**DAISY**](https://github.com/nullmoth/daisy) (`nullmoth/daisy`, licensed under the [PolyForm Noncommercial License 1.0.0](https://polyformproject.org/licenses/noncommercial/1.0.0)).
- The patch under `patches/` modifies DAISY runtime source files and is therefore distributed under the **PolyForm Noncommercial License 1.0.0** (see [`LICENSE`](LICENSE)).
- *Order of the Sinking Star* is © Thekla, Inc. This project is an unofficial community compatibility patch and is not affiliated with Thekla, Inc. or Valve.
