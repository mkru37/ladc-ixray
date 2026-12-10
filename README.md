# ☢️ Lost Alpha DC 1.4007 — IX-Ray Engine Port (x64)

**A native port of S.T.A.L.K.E.R.: Lost Alpha Developer's Cut (1.4007) to the modern, 64-bit IX-Ray Engine (DirectX 11).**

*High performance (x64, multi-threaded prefetch), native support for `.db*` archives and `all.spawn` v121, authentic LA DC post-processing, and dozens of engine and storyline fixes.*

## 📖 About the Project

**LostAlphaIX** is an open-source project porting **S.T.A.L.K.E.R.: Lost Alpha Developer's Cut 1.4007** onto the modern 64-bit **IX-Ray** engine. Instead of repacking gigabytes of game assets, this port introduces native support for Lost Alpha data formats directly in the C++ engine source code alongside a lightweight *overlay* (configs, shaders, and LuaJIT 2.1 scripts).

> **⚠️ Zero-Assets Policy:** This repository **does not contain** any original copyrighted assets from *Lost Alpha DC* (textures, models, sounds, levels, or original `.db*` archives). A clean, legal installation of **Lost Alpha DC 1.4007** is required to play.

## ✨ Key Features & Improvements

* 🚀 **x64 Architecture & DirectX 11:** Massive framerate (FPS) boost, elimination of the 4 GB RAM limit (no more `Out of Memory` crashes), and modern graphics features (DLSS, GTAO, enhanced shadows and lighting).

* 📦 **Native LA DC Data Loading:** The engine natively mounts `.db*` archives from `gamedata\` and directly parses `all.spawn` (`m_wVersion=121`, `alife_version=8`) as well as the `CStoreHouse` (`0x0006`) save format.

* 🎨 **Authentic Lost Alpha Visuals:** Faithful restoration of the LA DC rendering pipeline (`USE_LA_FILMIC_TONEMAP = 1`, `LostAlphaTechnicolorPass`), original sun flares, terrain detail textures (`textures_associations`), and dedicated quality presets.

* 🧩 **Lua Compatibility Layer (`LostAlphaLuaLayer`):** Over 50 C++ $\rightarrow$ Lua methods exposed for LA DC scripts (including `CMountedTurret` support, PDA downloads & skills, patrols, trading, and a *case-insensitive* `script_engine`).

* 🚗 **Full Vehicle & Inventory Support:** Fixed vehicle entry, trunks, cross-level driving transitions, LA DC inventory slots (2 primary weapon slots + pistol, NVG, anomaly detectors), and resolved NPC doorway deadlocks.

## 🛠️ Installation & Patching Guide

You can run the port in two ways: using the pre-built **Release package** (for players) or by applying the **modular C++ patches** onto the IX-Ray Engine source code (for developers and modders).

### Method A: Quick Installation for Players (Release Package)

1. **Install the Base Game:** Prepare a clean installation of **Lost Alpha DC 1.4007** (e.g., `C:\Games\LostAlphaDC`). Make sure no other mods are installed.

2. **Download the Release:** Grab the latest `LostAlphaIX_<version>.zip` archive from the [Releases](../../releases) tab (contains compiled x64 IX-Ray binaries and the `overlay` files).

3. **Clean Up Old Binaries:** Back up or delete the original `bins` folder inside your Lost Alpha DC directory to avoid conflicts with legacy 32-bit libraries.

4. **Copy Port Files:** Extract the contents of the release archive directly into your **Lost Alpha DC 1.4007** root directory, overwriting files when prompted.

5. **Launch the Game:** Start the game via `xrEngine.exe` inside the new `bins` folder (or use the included shortcut/batch file).

   > *Note: Save files from the original 32-bit version (1.4007) are not compatible — starting a **New Game** is required.*

### Method B: Building from Source & Applying Patches to IX-Ray (For Developers)

If you want to compile the IX-Ray Engine with our Lost Alpha DC patches yourself:

#### Prerequisites

* **Visual Studio 2022** (with *Desktop development with C++*, MSVC v143+)

* **CMake 3.24+** and **Git**

* **Python 3.10+** (for build and packaging scripts)

* A clean copy of **Lost Alpha DC 1.4007**

#### Step 1: Clone the Repositories

Clone this repository and the upstream `ixray-1.6-stcop` engine checked out at the base commit `f2e4912195`:

```bash
git clone https://github.com/mkru37/ladc-ixray.git LostAlphaIX
cd LostAlphaIX

git clone https://github.com/ixray-team/ixray-1.6-stcop.git _work/engine/ixray-1.6-stcop
git -C _work/engine/ixray-1.6-stcop checkout f2e4912195
```

#### Step 2: Apply Modular C++ Patches

All engine modifications are organized into logical modules inside `patches/` and listed in `patches/series`:

```bash
cd _work/engine/ixray-1.6-stcop
git apply --whitespace=nowarn ../../../patches/01-core-vfs-mode.patch
git apply --whitespace=nowarn ../../../patches/02-alife-spawn-v121.patch
git apply --whitespace=nowarn ../../../patches/03-lua-compat-layer.patch
git apply --whitespace=nowarn ../../../patches/04-gameplay-entities.patch
git apply --whitespace=nowarn ../../../patches/05-ui-legacy-la.patch
git apply --whitespace=nowarn ../../../patches/06-render-and-prefetch.patch
# Apply all remaining patches listed in patches/series in order
```

*(Alternatively, in Git Bash / MSYS2 / Linux you can loop through `patches/series`:)*

```bash
while IFS= read -r patch; do
  [[ -z "$patch" || "$patch" =~ ^# ]] && continue
  git -C _work/engine/ixray-1.6-stcop apply "../../../patches/$patch"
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

The ready-to-use package will be generated in `dist/LostAlphaIX/`. Copy its contents into your clean **Lost Alpha DC 1.4007** directory.

## 🗂️ C++ Patch Architecture (`patches/`)

Engine modifications are maintained as a clean, modular patch series:

| Patch Module | Scope of Changes in IX-Ray Engine |
| :--- | :--- |
| `01-core-vfs-mode.patch` | `EnableLostAlphaMode` flag, mounting `.db*` archives in `gamedata\`, XML parser, and `.sav` handling. |
| `02-alife-spawn-v121.patch` | Binary `all.spawn` v121 support (`UPDATE_Read`), `CStoreHouse` (`0x0006`), object factory, and XML supplies. |
| `03-lua-compat-layer.patch` | `LostAlphaLuaLayer` (50+ API methods), *case-insensitive* LuaJIT, `alife():create(sid)`, `.ReturnReverse` in dialogs. |
| `04-gameplay-entities.patch` | LA DC slot system (0/1-based, NVG, boneless helmets), detectors, artefacts, PKM turrets, vehicle physics & trunks. |
| `05-ui-legacy-la.patch` | `*_3_16.xml` UI fallbacks, `<dragdrop_*>` inventory grids, `weapon_rank`, scope textures, and save list UI. |
| `06-render-and-prefetch.patch` | Loading `textures_associations/specifications.ltx`, DX11 environment rendering, model and particle prefetching. |

## 📊 Project Status (Phase 5: Storyline Playtesting)

Core engine, renderer, and script integration (Phases 0–4) are complete. The project is currently in **Phase 5 (Storyline Playtesting & QA Loop)**.

* ✅ **Verified & Fixed (30+ QA issues):** Working optical scopes, Agroprom Underground (Karlik, Ratcatcher), Dark Valley (SwampBeast, vehicles), Dead City (helicopter & cell escape), Lab X-16/X-18 computers and PDA downloads, night vision goggles, save/load/keybinding menus, cross-level vehicle transitions, and NPC doorway collision handling.

* 🔄 **In Progress:** Playtesting late-game storyline quests through Freeplay, along with minor UI polish in the Options menu.

## 🤝 Credits & Acknowledgments

* [**IX-Ray Team**](https://github.com/ixray-team/ixray-1.6-stcop) — for developing the modern 64-bit engine for the S.T.A.L.K.E.R. series.

* **Dezowave** — for creating *S.T.A.L.K.E.R.: Lost Alpha Developer's Cut*.