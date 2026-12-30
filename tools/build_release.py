#!/usr/bin/env python3
"""
Assemble a self-contained LostAlphaIX release overlay folder (dist\\LostAlphaIX)
that a user can extract directly into a clean S.T.A.L.K.E.R.: Lost Alpha DC 1.4007
installation directory, overwriting existing files.

Contains ONLY:
  - Compiled 64-bit IX-Ray binaries (bins\\, excluding .pdb/.lib/.exp)
  - Open-source IX-Ray DX11/shared shaders, shader lookup textures, FreeType fonts,
    and UI/animation backend configs
  - LostAlphaIX overlay configs, LuaJIT-compatible scripts, and ported DX11 shaders
  - fsgame.ltx (root + bins\\) and Play_LostAlpha_IXRay.bat launcher

Contains ZERO original Lost Alpha DC game assets (.db*, game textures/meshes/sounds/levels).
"""

from __future__ import annotations

import argparse
import hashlib
import shutil
import zipfile
from pathlib import Path

REPO_DIR = Path(__file__).resolve().parent.parent
DEFAULT_IXRAY_DIR = REPO_DIR / "_work" / "engine" / "ixray-1.6-stcop"
OVERLAY_DIR = REPO_DIR / "overlay"
DEFAULT_OUT = REPO_DIR / "dist" / "LostAlphaIX"

INSTALL_README = """Lost Alpha DC 1.4007 - IX-Ray Engine x64 Port (LostAlphaIX)
===========================================================

Installation:
1. Start with a clean installation of S.T.A.L.K.E.R.: Lost Alpha DC 1.4007.
2. Back up or delete the original "bins" folder in your Lost Alpha DC directory
   to avoid conflicts with legacy 32-bit DLLs.
3. Extract ALL files from this archive directly into your Lost Alpha DC 1.4007
   root folder, overwriting existing files when prompted.
4. Launch the game using Play_LostAlpha_IXRay.bat (or bins\\xrEngine.exe -r4).
5. Start a New Game (saves from the original 32-bit engine are not compatible).

Notes:
- This package contains ZERO original Lost Alpha DC assets (.db*, textures,
  models, sounds, levels).
- User data, saves, and logs are stored in appdata_ixray\\.
"""


def copy_tree(src: Path, dst: Path, overwrite: bool = True) -> int:
    if not src.exists():
        return 0
    count = 0
    for item in src.rglob("*"):
        rel = item.relative_to(src)
        target = dst / rel
        if item.is_dir():
            target.mkdir(parents=True, exist_ok=True)
        else:
            target.parent.mkdir(parents=True, exist_ok=True)
            if overwrite or not target.exists():
                shutil.copy2(item, target)
                count += 1
    return count


def build_release(
    out_dir: Path,
    ixray_dir: Path = DEFAULT_IXRAY_DIR,
    config: str = "RelWithDebInfo",
    include_pdb: bool = False,
    zip_path: Path | None = None,
) -> int:
    if out_dir.exists():
        shutil.rmtree(out_dir)
    out_dir.mkdir(parents=True, exist_ok=True)

    # 1. Compiled IX-Ray x64 binaries -> bins/
    bin_src = ixray_dir / "build" / "x64" / "Engine-Windows" / "bin" / config
    if not bin_src.exists():
        bin_src = ixray_dir / "build" / "bin" / config
    if not bin_src.exists():
        raise FileNotFoundError(f"IX-Ray binaries not found at {bin_src}")

    allowed_ext = {".exe", ".dll", ".txt", ".ini"}
    if include_pdb:
        allowed_ext.add(".pdb")
    excluded_names = {"xrcompress.exe", "xrcompress.pdb"}

    bin_dst = out_dir / "bins"
    bin_dst.mkdir(parents=True, exist_ok=True)
    bin_count = 0
    for f in sorted(bin_src.iterdir()):
        if (
            f.is_file()
            and f.suffix.lower() in allowed_ext
            and f.name.lower() not in excluded_names
        ):
            shutil.copy2(f, bin_dst / f.name)
            bin_count += 1

    # 2. IX-Ray open-source runtime base files (shaders, shader textures, fonts, backend configs)
    ix_gd = ixray_dir / "gamedata"
    base_count = 0
    for sub in ("d3d11", "r1", "r2", "shared"):
        base_count += copy_tree(ix_gd / "shaders" / sub, out_dir / "gamedata" / "shaders" / sub)
    base_count += copy_tree(ix_gd / "fonts", out_dir / "gamedata" / "fonts")
    base_count += copy_tree(ix_gd / "configs" / "ixray_settings", out_dir / "gamedata" / "config" / "ixray_settings")
    base_count += copy_tree(ix_gd / "configs" / "animations", out_dir / "gamedata" / "config" / "animations")
    base_count += copy_tree(ix_gd / "configs" / "ui" / "backend", out_dir / "gamedata" / "config" / "ui" / "backend")
    base_count += copy_tree(ix_gd / "textures" / "shaders", out_dir / "gamedata" / "textures" / "shaders")
    quest_mark_src = ix_gd / "textures" / "ui" / "quest_item.svg"
    if quest_mark_src.exists():
        quest_mark_dst = out_dir / "gamedata" / "textures" / "ui" / "quest_item.svg"
        quest_mark_dst.parent.mkdir(parents=True, exist_ok=True)
        shutil.copy2(quest_mark_src, quest_mark_dst)
        base_count += 1
    grenade_mark_src = ixray_dir / "gamedata_soc" / "textures" / "ui" / "ui_hud_grenade_mark.dds"
    if grenade_mark_src.exists():
        grenade_mark_dst = out_dir / "gamedata" / "textures" / "ui" / "ui_hud_grenade_mark.dds"
        grenade_mark_dst.parent.mkdir(parents=True, exist_ok=True)
        shutil.copy2(grenade_mark_src, grenade_mark_dst)
        base_count += 1

    # 3. LostAlphaIX Overlay files (always win on top)
    ov_count = copy_tree(OVERLAY_DIR, out_dir, overwrite=True)

    # Also copy fsgame.ltx into bins/ so launching bins\xrEngine.exe directly works identically
    fsgame_src = OVERLAY_DIR / "fsgame.ltx"
    if fsgame_src.exists():
        shutil.copy2(fsgame_src, bin_dst / "fsgame.ltx")

    # 4. Launcher batch file and quick install instructions in root
    launcher = out_dir / "Play_LostAlpha_IXRay.bat"
    launcher.write_text(
        '@echo off\r\n'
        'cd /d "%~dp0"\r\n'
        'start "" "%~dp0bins\\xrEngine.exe" -r4 %*\r\n',
        encoding="utf-8",
    )
    (out_dir / "INSTALL_README.txt").write_text(INSTALL_README.replace("\n", "\r\n"), encoding="utf-8")

    total_bytes = sum(p.stat().st_size for p in out_dir.rglob("*") if p.is_file())
    print(f"[OK] Built release package at: {out_dir}")
    print(f"     bins/:           {bin_count} files (+ fsgame.ltx)")
    print(f"     IX-Ray runtime:  {base_count} files")
    print(f"     LA IX overlay:   {ov_count} files")
    print(f"     Launcher:        {launcher.name}")
    print(f"     Total size:      {total_bytes / (1024 * 1024):.1f} MB")

    if zip_path is not None:
        zip_path.parent.mkdir(parents=True, exist_ok=True)
        if zip_path.exists():
            zip_path.unlink()
        with zipfile.ZipFile(zip_path, "w", compression=zipfile.ZIP_DEFLATED, compresslevel=9) as zf:
            for item in sorted(out_dir.rglob("*")):
                if item.is_file():
                    zf.write(item, item.relative_to(out_dir).as_posix())
        sha256 = hashlib.sha256(zip_path.read_bytes()).hexdigest()
        sha_path = zip_path.with_suffix(zip_path.suffix + ".sha256")
        sha_path.write_text(f"{sha256}  {zip_path.name}\n", encoding="utf-8")
        print(f"[OK] Created archive: {zip_path} ({zip_path.stat().st_size / (1024 * 1024):.1f} MB)")
        print(f"     SHA256:          {sha256}")

    return 0


def main() -> int:
    parser = argparse.ArgumentParser(description="Build LostAlphaIX Windows x64 release package")
    parser.add_argument("--out", type=Path, default=DEFAULT_OUT, help="Output folder path")
    parser.add_argument("--ixray-dir", type=Path, default=DEFAULT_IXRAY_DIR, help="Path to patched ixray-1.6-stcop repo")
    parser.add_argument("--config", default="RelWithDebInfo", help="IX-Ray build config")
    parser.add_argument("--include-pdb", action="store_true", help="Include .pdb debug symbols")
    parser.add_argument("--zip", dest="zip_path", type=Path, default=None, help="Optional output .zip archive path")
    args = parser.parse_args()
    return build_release(
        out_dir=args.out,
        ixray_dir=args.ixray_dir,
        config=args.config,
        include_pdb=args.include_pdb,
        zip_path=args.zip_path,
    )


if __name__ == "__main__":
    raise SystemExit(main())
