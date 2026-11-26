# THE LAST MOVE — PROJECT CLEANUP & STABILIZATION AUDIT

**Audit Date:** 2026-11-26  
**Baseline Commit (Phase 1 Fixes):** `204fec2917930acce29ad5c21c4fc904af9e4e1e` (`Fix National Reserve placement and South Gate guard`)  
**Scope:** Full dependency graph, `res://` / `preload()` / `load()` / `uid://` tracing, dynamic loader inspection, sidecar `.uid`/`.import` verification, and protection of pre-existing uncommitted work.

---

## 1. Audit Summary & Dependency Verification

- **Active Runtime Roots Traced:**
  - `project.godot` (`run/main_scene="res://scene/levels/nexus_city.tscn"`, plus 5 autoloads: `InvestigationManager`, `DeductionManager`, `ObjectiveManager`, `DialogueManager`, `MissionFlow`).
  - `res://scene/levels/nexus_city.tscn` (mounts `NationalReserveBuilding`, `Player`, `NexusCityStreamer`, `StreetLightingController`, and HUD/investigation overlays).
  - `res://scene/levels/blackout_playable.tscn` (mounted lazily by `NationalReserveBuilding` inside Nexus City and retained for standalone mission testing).
- **Files Audited:** 555 total project files outside `.git` and `.godot` (228 non-scratch primary scenes/scripts/assets/resources, plus `.uid`/`.import` sidecars and `scratch/` utilities/captures).
- **BFS Active Reachability:** 198 live non-scratch files directly reachable from `project.godot`, `nexus_city.tscn`, `blackout_playable.tscn`, autoloads, and dynamic chunk/material/audio loaders.
- **Orphaned `.uid` / `.import` Sidecars Before Cleanup:** 0.
- **Broken `res://` References Found:** 0.

---

## 2. File Classification Inventory

### Category 1 — Active (Required by Current Game)
Retained intact:
- **Core Config & Autoloads:** `project.godot`, `icon.svg`, `.editorconfig`, `.gitattributes`, `.gitignore`, `scripts/interactable.gd`, `scripts/player.gd`, `scripts/investigation/*`, `scripts/narrative/dialogue_manager.gd`, `scripts/narrative/objective_manager.gd`, `scripts/narrative/mission_flow.gd` (used for `city_onboarding_shown` session state and autoload compatibility).
- **Playable Levels & Sub-Scenes:** `scene/levels/nexus_city.tscn`, `scene/levels/national_reserve_building.tscn`, `scene/levels/blackout_playable.tscn`, `scene/levels/blackout_environment.tscn`, `scene/player/player.tscn`, `scene/stealth/guard.tscn`, and all 9 HUD/modal scenes under `scene/ui/`.
- **Active Gameplay, Environment, Stealth & UI Scripts:** All scripts under `scripts/environment/`, `scripts/events/`, `scripts/stealth/`, `scripts/ui/`.
- **Nexus City Modules (`scene/nexus_street/`):** All 14 active building scenes/meshes (`building_01_verma` .. `hero_rear_wing`), all 4 street chunk scenes/meshes (`chunk_plaza_base_64`, `chunk_road_bazaar_64`, `chunk_road_ew_64`, `chunk_road_ns_64`), all 7 prop scenes/meshes (`bus_shelter`, `civic_clocktower`, `civic_park_48`, `market_stall`, `park_bench`, `street_lamp`, `urban_tree`), all 47 materials (`.tres`), all 32 textures (`.png`), and the 5 active city scripts (`nexus_city_layout.gd`, `nexus_city_streamer.gd`, `nexus_city_world.gd`, `street_lighting_controller.gd`). *(Note: `mat_curb_black.tres` is protected pre-existing prototype work.)*
- **Data & Audio:** `data/evidence/*.tres` (5), `data/deductions/*.tres` (3), `assets/audio/prototype_voice/*.wav` (9).
- **Associated `.uid` & `.import` Sidecars:** All sidecars backing active assets/scripts are retained.

### Category 2 — Potentially Unused (Retained Pending Explicit User Decision)
- **`scene/levels/city_test_playable.tscn` (Tracked) & `addons/nexus_city/` (Tracked + Modified/Untracked):** Standalone procedural city plugin and test scene from earlier Phases 2/3. Not loaded by `nexus_city.tscn`, but tracked in repository history and contains active pre-existing uncommitted edits. **Retained untouched.**
- **`DEVELOPMENT_LOG.md` (Tracked):** Project development history log. **Retained untouched.**
- **Pre-existing/Active Scripts in `scratch/`:** Validation suites (`test_city_to_reserve_integration.gd`, `test_navigation_system.gd`, `test_nexus_city_world.gd`, `test_grand_south_entrance.gd`, `test_interaction_feedback.gd`, `test_visual_and_interaction_regression.gd`), `capture_continuous_walkthrough.gd`, asset-build scripts (`build_nexus_street_assets.gd`, `build_nexus_city_assets.gd`, `generate_*.py`), and legacy inspection scripts (`2026-11-22`–`2026-11-24`). **Retained.**

### Category 3 — Confirmed Obsolete (Safe to Remove)
Superseded Phase 1 scene-teleport placeholder files replaced by the physical `NationalReserveBuilding` continuous integration (`204fec2`):
1. `scene/nexus_street/buildings/national_reserve_exterior.tscn` — Disconnected exterior facade pointing to `national_reserve_entrance.gd` and `national_reserve_proximity.gd`. Zero references anywhere in `project.godot`, `nexus_city.tscn`, `nexus_city_streamer.gd`, or standalone tests. Shared mesh `building_civic_hall.res` remains retained for `building_civic_hall.tscn`.
2. `scene/nexus_street/scripts/national_reserve_entrance.gd` + `.uid` — Superseded `Interactable` calling `change_scene_to_file()` into `blackout_playable.tscn`. Unreferenced after `national_reserve_exterior.tscn` removal.
3. `scene/nexus_street/scripts/national_reserve_proximity.gd` + `.uid` — Superseded `Area3D` arrival trigger used only inside `national_reserve_exterior.tscn`.
4. `scratch/capture_nav_visuals.gd` + `.uid` — Superseded one-off nav screenshot script replaced by `scratch/capture_continuous_walkthrough.gd`.

### Category 4 — Temporary / Generated (Safe to Remove)
1. `scratch/__pycache__/` (`2` `.pyc` bytecode cache files).
2. `scratch/staged_list.txt` (temporary file staging list generated during prior git inspection).
3. `scratch/city_captures/` (`75` generated PNG frames, GIF, and `.import` sidecars from `--smoke-test --record-walk`, already archived outside workspace in session artifacts).
4. `scratch/street_captures/` (`73` generated PNG frames, GIF, and `.import` sidecars from prototype smoke captures, already archived outside workspace in session artifacts).

### Category 5 — Protected / Unrelated Pre-Existing Work (Strictly Untouched)
Preserved completely without modification, staging, or deletion:
- Modified tracked files in addon: `addons/nexus_city/core/city_config.gd`, `addons/nexus_city/debug/city_test_playable.gd`, `addons/nexus_city/nodes/city_chunk.gd`, `addons/nexus_city/resources/city_materials.gd`.
- Untracked pre-existing files: `GAME_AUDIT_REPORT.md`, `addons/nexus_city/nodes/hero_street_block.gd` (`+ .uid`), `addons/nexus_city/nodes/modular_building_kit.gd` (`+ .uid`), `scene/levels/nexus_street_prototype.tscn`, `scene/nexus_street/materials/mat_curb_black.tres`, `scene/nexus_street/meshes/street_base.res`, `scene/nexus_street/street/street_base.tscn`, `scene/nexus_street/scripts/nexus_street_prototype.gd` (`+ .uid`), and pre-existing `2026-11-24` Phase 2/3 PNG captures in `scratch/nexus_city_*.png` (`+ .import`).

---

## 3. Expected Impact & Validation Plan

- **Impact:** Removes 5 confirmed-obsolete untracked Phase 1 teleportation files (`national_reserve_exterior.tscn`, `national_reserve_entrance.gd(.uid)`, `national_reserve_proximity.gd(.uid)`), 1 superseded capture script (`capture_nav_visuals.gd(.uid)`), and 151 temporary capture/cache files under `scratch/`, eliminating ~60 MB of stray generated image frames and Godot `.import` overhead without touching any live gameplay asset, autoload, prototype, report, or addon.
- **Validation Plan After Cleanup:**
  1. Re-run `audit_deps.py` to confirm zero broken `res://` references and zero orphaned `.uid`/`.import` sidecars.
  2. Run all 6 headless Godot verification suites (`test_city_to_reserve_integration.gd`, `test_navigation_system.gd`, `test_nexus_city_world.gd`, `test_grand_south_entrance.gd`, `test_interaction_feedback.gd`, `test_visual_and_interaction_regression.gd`) ensuring clean `EXIT=0`, F5 boot, continuous Reserve integration, South Gate guard grounding, clear roads, investigation/vault mechanics, and standalone `blackout_playable.tscn` stability.
  3. Verify `git status --short` confirms all Category 5 protected files remain untouched.
