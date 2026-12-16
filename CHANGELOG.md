# Changelog

All notable player-facing changes to **LostAlphaIX** are documented in this file.
Keep entries short, clear, and in English. Add new entries under `## [Unreleased]` as they are verified.

## [Unreleased]

### Added
- Conditional English localization overlay (`gamedata_dce`) for **Lost Alpha DC Extended 1.4008** compatibility.
- Visor glass mask effect support (`casts_visor_effects` and `block_helmet_slot`).
- Expanded Lua stack trace diagnostics on C++ script exceptions.

### Fixed
- Fixed F7 quickload reloading the last manual save instead of the quicksave.
- Fixed weather cycle/section restoration across saves and level transitions, and clamped `fog_density` to `[0, 1]`.
- Fixed minimap bounding rectangle alignment (`bound_rect`) and bunker sun shadow margin.
- Fixed single-item pickup behavior and object ID reuse issues.
- Fixed sleep dialog raw UI textures / OGM playback and loading screen sidepanels & progress bar.
- Fixed options menu UI controls and console commands (`ui_hud_type`, `hud_crosshair_type`, `show_clock`, `g_head_bobbing`, `weapon_hold_zoom`).
- Fixed actor death `GE_DIE` dispatch for the Game Over screen, anomaly pull/blowout re-damage cycle, and `eTaskStateDummy` task state mapping.
- Added safe fallbacks for LA DC Extended 1.4008 (visual zone animations, weapon upgrade addons, actor condition tutorial thresholds).
- Removed experimental SSGI and lamp dynamic shadow passes to restore clean LA DC lighting and stability.
