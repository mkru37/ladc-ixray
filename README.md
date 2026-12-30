# ☢️ Lost Alpha DC 1.4007 — IX-Ray Engine Port (x64)

**A native port of S.T.A.L.K.E.R.: Lost Alpha Developer's Cut (1.4007) to the modern, 64-bit IX-Ray Engine (DirectX 11).**

*High performance (x64, multi-threaded prefetch), native support for `.db*` archives and `all.spawn` v121, authentic LA DC post-processing, and numerous engine fixes.*

## 📖 About the Project

**LostAlphaIX** is an open-source hobby project porting **S.T.A.L.K.E.R.: Lost Alpha Developer's Cut 1.4007** onto the modern 64-bit **IX-Ray** engine. Instead of repacking gigabytes of game assets, this port introduces native support for Lost Alpha data formats directly in the C++ engine source code alongside a lightweight *overlay* (configs, shaders, and modified LuaJIT 2.1 scripts).

The goal is also to support **Lost Alpha DC Extended (1.4008)** — the compiled Release files are designed to work across both **1.4007** and **1.4008**.

> **Note:** This repository contains only the C++ engine patches and the minimal script/config overlay needed for compatibility — you need an existing installation of Lost Alpha DC to play. This is a personal hobby project developed in my free time; updates and fixes happen at my own pace.

## ✨ Key Features & Improvements

* 🚀 **x64 Architecture & DirectX 11:** Massive framerate (FPS) boost, elimination of the 4 GB RAM limit (no more `Out of Memory` crashes), and modern graphics features (DLSS, GTAO, enhanced shadows and lighting).

* 📦 **Native LA DC Data Loading:** The engine natively mounts `.db*` archives from `gamedata\` and directly parses `all.spawn` as well as the LADC save format.

* 🎨 **Authentic Lost Alpha Visuals:** Faithful restoration of the LA DC rendering pipeline, original sun flares, terrain detail textures, and dedicated quality presets.

* 🧩 **Lua Compatibility Layer (`LostAlphaLuaLayer`):** Over 50 C++ Lua methods exposed for LA DC scripts.


## 🛠️ Installation & Patching Guide

You can run the port in two ways: using the pre-built **Release package** (for players) or by applying the **modular C++ patches** onto the IX-Ray Engine source code (for developers and modders).

### Method A: Quick Installation for Players (Release Package)

1. **Prepare the Base Game:** Have a clean installation of **Lost Alpha DC 1.4007** or **DC Extended 1.4008** ready (e.g., `C:\Games\LostAlphaDC`). Make sure no other third-party mods are installed.

2. **Download the Release:** Grab the latest `LostAlphaIX_<version>.zip` archive from the [Releases](../../releases) tab (contains compiled x64 IX-Ray binaries and the `overlay` files).

3. **Clean Up Old Binaries:** Back up or delete the original `bins` folder inside your Lost Alpha DC directory to avoid conflicts with legacy 32-bit libraries.

4. **Copy Port Files:** Extract the contents of the release archive directly into your Lost Alpha DC root directory, overwriting files when prompted.

5. **Launch the Game:** Start the game via `xrEngine.exe` inside the new `bins` folder (or use the included shortcut/batch file).

   > *Note: Save files from the original 32-bit engine are not compatible — starting a **New Game** is required.*

### Method B: Building from Source & Applying Patches to IX-Ray (For Developers)

If you want to compile the IX-Ray Engine with the Lost Alpha DC patches yourself:

#### Prerequisites

* **Visual Studio 2022** (with *Desktop development with C++*, MSVC v143+)
* **CMake 3.24+** and **Git**
* **Python 3.10+** (for build and packaging scripts)
* A clean copy of **Lost Alpha DC 1.4007** (or **DC Extended 1.4008**)

#### Step 1: Clone the Repositories

Clone this repository and the upstream `ixray-1.6-stcop` engine checked out at tag `r1.4` (`dd95d55d3d`):

```bash
git clone https://github.com/mkru37/ladc-ixray.git LostAlphaIX
cd LostAlphaIX

git clone https://github.com/ixray-team/ixray-1.6-stcop.git _work/engine/ixray-1.6-stcop
git -C _work/engine/ixray-1.6-stcop checkout dd95d55d3d
```

#### Step 2: Apply Modular C++ Patches

Apply all patches listed in `patches/series` in order inside `_work/engine/ixray-1.6-stcop`:

```bash
while IFS= read -r patch; do
  [[ -z "$patch" || "$patch" =~ ^# ]] && continue
  git -C _work/engine/ixray-1.6-stcop apply --whitespace=nowarn "../../../patches/$patch"
done < patches/series
```

#### Step 3: Compile the Engine (x64 RelWithDebInfo)

Generate the CMake project and build the binaries:

```bash
cmake -S _work/engine/ixray-1.6-stcop -B _work/engine/ixray-1.6-stcop/build/x64/Engine-Windows -A x64
cmake --build _work/engine/ixray-1.6-stcop/build/x64/Engine-Windows --config RelWithDebInfo --parallel
```

#### Step 4: Assemble the Release Package (Overlay + Binaries)

Run the packaging script in `tools/` to bundle the compiled `.exe`/`.dll` binaries together with the `overlay/` directory (scripts, configs, shaders):

```bash
python tools/build_release.py
```

The ready-to-use package will be generated in `dist/LostAlphaIX/`. Copy its contents into your Lost Alpha DC directory.

## 🗂️ C++ Patch Architecture (`patches/`)

Engine modifications are maintained as **7 disjoint, domain-grouped `.patch` files** applied on top of IX-Ray `r1.4` (`dd95d55d3d`) and tracked via `patches/series`. Each modified C++ file belongs to exactly one patch, preventing merge/apply conflicts:

* **`01-core-and-engine.patch`** (`xrCore`, `xrPlay`, `xrEngine`) — `EnableLostAlphaMode`, `.db*` VFS mounting, VEH exception traceback, input & QoL improvements, weather/environment restoration, `GameMtlLib`.
* **`02-render-and-rhi.patch`** (`xrRender`, `xrRHI`) — LA DC lighting & sun shadows, `specifications.ltx` terrain detail textures, `ModelPool`, `dxEnvironmentRender`, DX11 adjustments.
* **`03-server-and-alife.patch`** (`xrServerEntities`, `alife_*`, `saved_game_wrapper*`) — Binary `all.spawn` (`m_wVersion=121`) and `CStoreHouse` (`0x0006`) save format parsing, XML supplies.
* **`04-lua-and-scripts.patch`** (`xrScripts`, `LostAlphaLuaLayer`, `*script*`, `PhraseScript`) — Over 50 LA DC Lua API exports, `.ReturnReverse` precondition support, case-insensitive script loading.
* **`05-ui-and-hud.patch`** (`xrUI`, `xrGame/ui`, `HUDCrosshair`, `HUDTarget`) — Legacy `*_3_16.xml` UI fallback, `UIActorMenuBase` slots, upgrade UI, options menu, HUD, and minimap alignment.
* **`06-physics-and-vehicles.patch`** (`xrPhysics`, `Car*`, `ActorVehicle`, `ParticlesPlayer`) — Vehicle controls, trunk UI, `ph_car` scripted movement, level transitions, and explosion safety guards.
* **`07-gameplay.patch`** (`xrGame`) — Actor, inventory/slots, weapons/ballistics, armor/NVG/visor effects, detectors, anomalies, AI/space restrictions, tasks, and console commands.

## 📊 Project Status & Playtesting

* **LA DC 1.4007 — Milestone: *Playable from A to Z* ✅**
  The entire main storyline of **Lost Alpha DC 1.4007** has been playtested and completed from start to finish — all the way through the ending cutscenes and transition into **freeplay**.
* **LA DC Extended 1.4008 — Work in Progress 🚧**
  Playable with safe engine fallbacks, though still being stabilized compared to 1.4007 (e.g., upgrade UI edge cases).

Since I am currently the sole playtester, any help with testing, bug reports, logs, and save files is greatly appreciated! 

👉 **Join the project Discord:** https://discord.gg/gPeA7KVve

## 🤝 Credits & Acknowledgments

* [**IX-Ray Team**](https://github.com/ixray-team/ixray-1.6-stcop) — for developing the modern 64-bit engine for the S.T.A.L.K.E.R. series.
* **Dezowave** — for creating *S.T.A.L.K.E.R.: Lost Alpha Developer's Cut*.