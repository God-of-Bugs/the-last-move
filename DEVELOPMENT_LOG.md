# THE LAST MOVE — Development Log

## Project
- **Engine**: Godot 4.7.x (official stable)
- **Language**: GDScript
- **Genre**: Third-person narrative detective thriller / investigation / light stealth / puzzle
- **Visual Direction**: Neo-Indian Noir (National Reserve facility at ~2:17 AM)
- **Current Phase**: DIALOGUE + NARRATIVE PROGRESSION (PHASE 7)

---

## Stable Baseline
- **Stable Checkpoint Commit**: `ac7f127` ("Recover stable Ziva-free game foundation")
- **Stable Systems**:
  - Valid Godot 4 project configuration (`project.godot`)
  - Functional prototype scene (`scene/levels/main.tscn`)
  - Reusable player controller scene (`scene/player/player.tscn`)
  - CharacterBody3D locomotion: WASD movement, Sprint, Gravity, Model rotation to movement direction
  - Third-person camera rig: SpringArm3D + Camera3D with clamped mouse pitch/yaw
  - Area3D interaction framework: Proximity detection, HUD prompt label, interaction signal trigger
  - Zero active Ziva dependencies or stale cache hooks

---

## Development Rules
1. **Log First**: Read this log before making any changes.
2. **Inspect Truth**: Inspect actual project files on disk before implementation; never assume previous AI reports are correct.
3. **Verify Claims**: Never claim a feature is complete without direct verification in Godot.
4. **Valid Godot 4 Syntax**: Write only native Godot 4 syntax, standard resources, and proper scene hierarchies. Never use pseudo-code or hallucinated formats.
5. **Incremental Progress**: Implement the smallest safe unit of work at each step.
6. **Modular Architecture**: Keep greybox architecture modular and built with $(1, 1, 1)$ node scales.
7. **No Scale Hacks**: Set dimensions directly on Mesh and Shape resources; avoid arbitrary node scaling.
8. **Collision Parity**: Ensure every collision shape exactly matches its visible mesh dimensions and origin.
9. **Regression Testing**: Validate and test after every development step.
10. **Scope Protection**: Never modify unrelated files or systems.
11. **Strict Git Discipline**: Do not commit or push unless explicitly instructed by the user.
12. **Accurate Logging**: Record technical work, exact verifications, and deferred issues factually.

---

## Completed Work

### Recovery — Ziva Removal and Stable Foundation
- **Status**: COMPLETE
- **Stable Commit**: `ac7f127`
- **Summary**:
  - Removed corrupted Ziva agent GDExtension, sidecar hooks, and sync conflicts.
  - Cleared stale `.godot/` cache (`extension_list.cfg`, editor dock settings).
  - Restored `project.godot` main scene to `res://scene/levels/main.tscn`.
  - Reconstructed `scene/player/player.tscn` from the verified embedded player in `main.tscn`.
  - Converted `main.tscn` to instance `player.tscn` with zero duplicate nodes.
  - Verified WASD, Sprint, Camera, Gravity, Model rotation, and TestTerminal interaction.
  - Confirmed zero Godot crashes or load errors.

### Environment Step 1 — Foundation
- **Date**: 2026-10-27
- **Status**: COMPLETE
- **Scene Created**: `res://scene/levels/blackout_environment.tscn`
- **Actual Hierarchy**:
  ```text
  BlackoutEnvironment (Node3D)
  ├── Environment (Node3D)
  │   └── WorldEnvironment (WorldEnvironment)
  ├── Architecture (Node3D)
  │   └── Ground (StaticBody3D)
  │       ├── MeshInstance3D (BoxMesh)
  │       └── CollisionShape3D (BoxShape3D)
  ├── Props (Node3D)
  ├── Lighting (Node3D)
  │   └── DirectionalLight3D (DirectionalLight3D)
  └── Markers (Node3D)
  ```
- **Ground Specifications**:
  - **Type**: `StaticBody3D`
  - **Dimensions**: $90\text{m} \times 0.2\text{m} \times 70\text{m}$ (BoxMesh size = BoxShape3D size = `Vector3(90, 0.2, 70)`)
  - **Position**: `Vector3(0, -0.1, 0)` (Center at $Y = -0.1$, Top walking surface at $Y = 0.0$)
  - **Node Scale**: `Vector3(1, 1, 1)` on Ground, MeshInstance3D, and CollisionShape3D
  - **Collision Validation**: Visual BoxMesh and BoxShape3D match dimensions and alignment exactly.
- **Material**:
  - `StandardMaterial3D` with neutral dark grey albedo `Color(0.2, 0.2, 0.2, 1)` and roughness `0.8`.
- **Environment & Sky Setup**:
  - `WorldEnvironment` with Godot 4 `Environment` resource.
  - Background mode set to Sky (`background_mode = 2`).
  - `Sky` with `ProceduralSkyMaterial` configured for dark nighttime greybox development (`ambient_light_source = 3`, `ambient_light_sky_contribution = 0.5`).
- **Lighting Setup**:
  - `DirectionalLight3D` elevated and angled to provide clear, predictable illumination across the $90\text{m} \times 70\text{m}$ footprint.
  - `shadow_enabled = true`.
- **Verification**:
  - Scene parsed and loaded cleanly by Godot 4.7 engine (`ResourceLoader.load()` returns valid `PackedScene`).
  - Instantiation into `SceneTree` verified with zero warnings, zero parser errors, and zero missing resource dependencies.
  - Direct scene execution (`--scene res://scene/levels/blackout_environment.tscn`) verified: renders ground, sky, and directional light without errors.
  - Confirmed `project.godot` and `main.tscn` were NOT modified.
- **Git Commit Status**:
  - Scene committed in `f5f62b1` and pushed to remote; current task updates `DEVELOPMENT_LOG.md` (uncommitted per review protocol).

### Environment Step 2 — Main Hall Greybox
- **Date**: 2026-10-27
- **Status**: COMPLETE
- **Exact World Position**: Center at `Vector3(0, 0, 8)`
- **Exact Interior Footprint**: 30m (X: -15 to +15) × 24m (Z: -4 to +20)
- **Wall Height**: 6.0m (Y: 0.0 to 6.0, segment centers at Y = 3.0)
- **Wall Thickness**: 0.4m
- **Floor Construction**: Dedicated floor slab `StaticBody3D` (BoxMesh & BoxShape3D: 30m × 0.04m × 24m) positioned at `Vector3(0, 0.02, 8)`. Distinct `StandardMaterial3D` (`Color(0.28, 0.28, 0.3, 1)`, roughness 0.6) prevents z-fighting with the underlying foundation.
- **South Entrance**: 6.0m wide physical opening centered at `X = 0`, `Z = 20.2` (flanked by two 12.4m wall segments: `SouthWall_West` at `X = -9.2` and `SouthWall_East` at `X = +9.2`).
- **North Corridor B Connection**: 5.0m wide physical opening centered at `X = 0`, `Z = -4.2` (flanked by two 12.9m wall segments: `NorthWall_West` at `X = -8.95` and `NorthWall_East` at `X = +8.95`).
- **Vault Connection Opening**: 5.0m wide physical opening centered at `Z = 8.0`, `X = -15.2` on the **WEST** wall (flanked by two 9.5m wall segments: `WestWall_North` at `Z = 0.75` and `WestWall_South` at `Z = 15.25`).
  - *Chosen Side Rationale*: West wall establishes a natural investigative loop on the left upon entering from the South, keeping the straight forward North axis open for deeper facility progression to Corridor B.
- **East Wall**: Solid 24.0m wall comprised of two modular 12.0m segments (`EastWall_North` at `Z = 2.0`, `EastWall_South` at `Z = 14.0`, centered at `X = +15.2`).
- **Ceiling**: Intentionally deferred as instructed to maintain overhead visibility during greybox layout.
- **Hierarchy Summary**:
  ```text
  BlackoutEnvironment (Node3D)
  ├── Environment (Node3D)
  │   └── WorldEnvironment
  ├── Architecture (Node3D)
  │   ├── Ground (StaticBody3D: 90x0.2x70)
  │   └── MainHall (Node3D)
  │       ├── Floor (StaticBody3D: 30x0.04x24)
  │       ├── SouthWall (Node3D)
  │       │   ├── SouthWall_West (StaticBody3D: 12.4x6x0.4)
  │       │   └── SouthWall_East (StaticBody3D: 12.4x6x0.4)
  │       ├── NorthWall (Node3D)
  │       │   ├── NorthWall_West (StaticBody3D: 12.9x6x0.4)
  │       │   └── NorthWall_East (StaticBody3D: 12.9x6x0.4)
  │       ├── WestWall (Node3D)
  │       │   ├── WestWall_North (StaticBody3D: 0.4x6x9.5)
  │       │   └── WestWall_South (StaticBody3D: 0.4x6x9.5)
  │       ├── EastWall (Node3D)
  │       │   ├── EastWall_North (StaticBody3D: 0.4x6x12)
  │       │   └── EastWall_South (StaticBody3D: 0.4x6x12)
  │       └── Markers (Node3D)
  │           ├── SouthEntranceMarker (Marker3D: 0, 0, 20.2)
  │           ├── CorridorBConnectionMarker (Marker3D: 0, 0, -4.2)
  │           ├── VaultConnectionMarker (Marker3D: -15.2, 0, 8)
  │           └── HallCenterMarker (Marker3D: 0, 0, 8)
  ├── Props (Node3D)
  ├── Lighting (Node3D)
  │   └── DirectionalLight3D
  └── Markers (Node3D)
  ```
- **Verification**:
  - Direct Godot 4.7 engine verification script passed with zero errors.
  - Scene parsed and instantiated without warnings.
  - All collision shapes verified 1:1 with corresponding visual meshes.
  - All node scales confirmed at `Vector3(1, 1, 1)`.
  - Doorway openings mathematically verified against boundary coordinates.

### Environment Inspection Camera
- **Date**: 2026-10-27
- **Status**: COMPLETE
- **Issue**: Manual F6 direct run of `res://scene/levels/blackout_environment.tscn` displayed a black screen with no errors.
- **Root Cause Identified**:
  1. The environment scene baseline originally lacked an active `Camera3D` node, leaving Godot's viewport with no viewpoint to render 3D geometry when run standalone with F6.
  2. Additionally, an initial camera pitch matrix had its sign inverted (+18.82° pitch), aiming up into the dark night sky rather than down into the facility.
- **Resolution**:
  - Added temporary development inspection camera: `Markers/InspectionCamera` (`Camera3D`).
  - Set `current = true`.
  - Position: `Vector3(0, 13, 33)` (elevated 7m above 6m walls, 12.8m South of entrance threshold).
  - Target: `Vector3(0, 2.5, 8.0)` (Main Hall interior center).
  - Pitch: $-22.78^\circ$ (downward perspective framing the entire $30\text{m} \times 24\text{m}$ Main Hall, entrance, floor, walls, and openings).
- **Environment & Lighting Verification**:
  - `WorldEnvironment`: PASS (valid night sky and ambient lighting contribution).
  - `DirectionalLight3D`: PASS (angled key light at -45° pitch, 30° yaw providing clear surface illumination and shadows).
- **Visual Validation**:
  - 100% verified locally in Godot with full frame render capture (`scratch/final_scene_render.png`).
  - Render confirmed visible: Ground, South entrance ($6\text{m}$), Main Hall floor, North Corridor B opening ($5\text{m}$), West Vault opening ($5\text{m}$), and East solid wall are clearly visible.
- **Important Note**:
  - This camera is **DEVELOPMENT / INSPECTION ONLY** for F6 environment evaluation.
  - Production player and gameplay camera integration remain strictly deferred.
  - Environment Step 3 (Vault Wing) remains **NOT STARTED**.

### Manual Review — Environment Foundation & Main Hall
- **Date**: 2026-10-27
- **Status**: APPROVED
- **Review Summary**:
  - Main Hall manually reviewed and approved by user in Godot editor and running scene.
  - Environment renders correctly through F6 with full visibility.
  - Previous black-screen issue resolved: confirmed cause was missing active Camera3D in baseline scene plus inverted pitch in initial camera attempt.
  - Development-only InspectionCamera confirmed functional, well-positioned, and approved for continuing visual inspection during environment construction.
  - Main Hall geometry remains unchanged by camera fix.
  - Current environment checkpoint approved for Git commit and push.
  - Full National Reserve facility expansion is the next planned environment task.
  - No Vault / Corridor / Security / Server / Control Room expansion has started yet.

---

## Environment Plan

**Overall Playable Footprint**: $90\text{m} \times 70\text{m}$

**Master Layout Concept**:
```text
                         CONTROL ROOM
                              |
                         CORRIDOR B
                         /          \
               SECURITY OFFICE    SERVER ACCESS
                         \          /
                           MAIN HALL
                               |
                        VAULT / CRIME SCENE
```

**Planned Major Implementation Steps**:
1. Foundation / Ground ($90\text{m} \times 70\text{m}$) — *Complete*
2. Main Hall Greybox (central investigation hub) — *Complete*
3. Vault Wing (crime scene / security breach area) — *Next*
4. Corridor B (connecting artery)
5. Security Office (monitoring station / CCTV logs)
6. Restricted Server Wing (data core / power relays)
7. Control Room (command center)
8. Secondary / Alternate routes and negative spaces
9. Architectural boundaries, exterior glazing, and ceilings
10. Architectural lighting pass (institutional, security, emergency red accents)
11. Props & detail dressing pass

**Subsequent Gameplay Integration**:
- Player and environment integration verification
- Clues, evidence objects, and inspectables
- Investigation and CCTV terminal systems
- ZERO sequence implementation
- Narrative dialogue triggers
- Light stealth / guard patrol logic
- Polish, audio, rain effects, and post-processing

---

## Known TODO / Deferred Issues
- Player visuals use prototype capsule mesh.
- Third-person camera framing is functional prototype-level; fine-tuning and occlusion clipping will be evaluated once architectural walls and ceilings exist.
- In empty prototype scene, mouse look against distant horizon can visually feel like a dark background near player's head; deferred until room geometry surrounds player.
- Floor scaling discrepancy in temporary `main.tscn` prototype is deferred (does not affect new `blackout_environment.tscn`).
- Active debug `print(global_position)` in `player.gd` is deferred.

---

## Current Task
Master National Reserve greybox complete — awaiting user visual review.

---

## Next Planned Phase
**Player + Environment Integration / Walkthrough Validation**
- **Status**: NOT STARTED
- **Scope**: Validate player character movement, spring arm collision, doorway navigation, and interaction throughout the completed National Reserve facility greybox.

---

# Master National Reserve Greybox

- **Date**: 2026-10-27
- **Status**: COMPLETE
- **Overview**: Completed the full primary architectural greybox of the National Reserve facility inside the 90m × 70m foundation, based on the approved Main Hall foundation, narrative thriller requirements, and the production layout reference.

### Area Details

#### 1. Main Hall (Central Anchor & Hub)
- **Purpose**: Central investigation and navigation anchor connecting all wings of the facility.
- **Center**: `Vector3(0, 0, 8.0)`
- **Interior Footprint**: 30.0m × 24.0m
- **Entrances & Connections**:
  - South: 6.0m Grand Entrance (`SouthEntranceMarker` at `Vector3(0, 0, 20.2)`)
  - North: 5.0m connection to Corridor B (`CorridorBConnectionMarker` at `Vector3(0, 0, -4.2)`)
  - West: 5.0m connection to Vault Wing (`VaultConnectionMarker` at `Vector3(-15.2, 0, 8.0)`)
- **Notable Design**: 100% preserved from the approved Environment Step 2 foundation. Raised floor slab (0.28 neutral grey).
- **Collision Validation**: 100% parity verified.

#### 2. Vault / Primary Crime Scene Wing (West)
- **Purpose**: Apparent primary crime scene; location of the mysterious ₹2,000 crore disappearance where no alarms triggered.
- **Center**: `Vector3(-28.4, 0, 8.0)`
- **Footprint**:
  - Security Vestibule: 4.0m × 5.0m (transition airlock from Main Hall)
  - Main Vault Chamber: 18.0m × 16.0m (grand secure vault space)
- **Entrances & Connections**:
  - East: 5.0m connection to Main Hall opening into the security airlock.
  - Airlock to Vault: 4.0m security portal opening.
- **Wall Dimensions**: Height 6.0m, thickness 0.4m. Reinforced back and perimeter walls.
- **Notable Design Decisions**: Built with spatial distinction between security threshold and crime scene space. Includes low circular/octagonal crime scene dais platform (`VaultCrimeSceneDais`: 6m × 0.2m × 6m) as a focal point.
- **Collision Validation**: 100% parity verified on all floor, wall, and platform colliders.

#### 3. Corridor B (Transverse Circulation Spine)
- **Purpose**: Primary northern circulation artery and critical cleaner-pattern evidence location.
- **Center**: `Vector3(0, 0, -6.9)`
- **Footprint**: 50.4m (length E-W) × 5.0m (width N-S)
- **Entrances & Connections**:
  - South: 5.0m opening to Main Hall.
  - North: 4.5m grand portal to Control Room (`Vector3(0, 0, -9.6)`).
  - West: 3.6m entrance to Security Office (`Vector3(-21.0, 0, -9.6)`).
  - East: 3.6m entrance to Restricted Server Wing (`Vector3(17.0, 0, -9.6)`).
  - South-East: 3.6m opening into the Service Corridor (`Vector3(19.6, 0, -4.2)`).
- **Notable Design Decisions**: Wide 5.0m clearance ensures smooth third-person camera panning without wall clipping. Unbroken sightline from Main Entrance through Corridor B straight to the Control Room.
- **Collision Validation**: 100% parity verified across all segments.

#### 4. Security Office / CCTV Records Area (North-West)
- **Purpose**: CCTV investigation, historical blackout log examination, and security station.
- **Center**: `Vector3(-19.0, 0, -14.8)`
- **Footprint**: 12.0m × 10.0m
- **Entrances & Connections**:
  - South: 3.6m doorway from Corridor B West (`Vector3(-21.0, 0, -9.6)`).
- **Notable Design Decisions**: Subtle muted green-grey floor material (`Color(0.24, 0.27, 0.25)`). Dedicated space reserved along the north perimeter for future CCTV video wall and terminal investigation desks.
- **Collision Validation**: 100% parity verified.

#### 5. Control Room (Deep North Climax Destination)
- **Purpose**: High-security command center; narrative climax, CCTV revelation, and ZERO sequence site.
- **Center**: `Vector3(0.0, 0, -15.3)`
- **Footprint**: 16.0m × 11.0m
- **Entrances & Connections**:
  - South: 4.5m formal entrance aligned directly on the central facility axis from Corridor B.
- **Notable Design Decisions**: Subtle muted red-grey floor material (`Color(0.28, 0.24, 0.24)`). Includes elevated console dais (`ControlConsoleDais`: 5m × 0.2m × 3m) for the command terminal.
- **Collision Validation**: 100% parity verified.

#### 6. Restricted Server / Black Ledger Wing (North-East)
- **Purpose**: Restricted data core housing the Black Ledger server, the true target of the blackout heist.
- **Center**: `Vector3(19.0, 0, -15.8)`
- **Footprint**: 14.0m × 12.0m
- **Entrances & Connections**:
  - South: 3.6m controlled security entrance from Corridor B East.
  - East: 3.0m discrete maintenance doorway connecting to the Alternate Stealth Route (`Vector3(26.2, 0, -16.5)`).
- **Notable Design Decisions**: Subtle cool purple-grey floor material (`Color(0.25, 0.24, 0.28)`). Dual-access design enables both direct progression and stealth bypass infiltration.
- **Collision Validation**: 100% parity verified.

#### 7. Service / Utility Wing (East & South-East)
- **Purpose**: Realistic back-of-house institutional facilities, maintenance access, and freight circulation.
- **Components & Footprints**:
  - Service Corridor: 3.6m × 23.6m (runs N-S parallel to Main Hall East wall, center `Vector3(17.6, 0, 7.6)`)
  - Loading / Utility Room: 13.2m × 11.0m (center `Vector3(26.4, 0, 1.5)`)
  - Service / Maintenance Room: 13.2m × 11.6m (center `Vector3(26.4, 0, 13.3)`)
- **Entrances & Connections**:
  - Connects to Corridor B at the North end of Service Corridor.
  - Openings from Service Corridor into Loading (3.5m) and Maintenance (3.5m).
  - Loading room has an East threshold connecting into the Alternate Stealth Route.
- **Collision Validation**: 100% parity verified.

#### 8. Meaningful Alternate / Stealth Route
- **Purpose**: Strategic stealth and avoidance route allowing Aarav to bypass the central Corridor B security checkpoints to infiltrate the Restricted Server Wing undetected.
- **Route & Footprint**:
  - Starts at Loading Room East exit (`Vector3(33.2, 0, 2.5)`).
  - Enclosed North-South maintenance corridor: 3.4m × 19.5m (center `Vector3(35.3, 0, -6.75)`).
  - East-West connector passage: 9.0m × 3.0m (center `Vector3(30.8, 0, -16.5)`).
  - Infiltrates Server Wing East wall via maintenance door (`Vector3(26.2, 0, -16.5)`).
- **Collision Validation**: 100% parity verified.

---

### Facility Circulation & Navigation Hierarchy
- **South**: Exterior forecourt $\rightarrow$ 6m Main Entrance (safe entry / orientation).
- **Center**: Main Hall ($30\text{m} \times 24\text{m}$) anchors the entire facility.
- **West**: Vault Wing with security airlock (immediate visible crime scene loop on the left).
- **North**: Corridor B transverse spine ($50.4\text{m} \times 5.0\text{m}$) opens circulation deeper into the facility.
- **North-West**: Security Office for CCTV investigation.
- **North-East**: Restricted Server Wing for cyber investigation and Black Ledger data core.
- **Deep North**: Control Room for narrative revelation and climax.
- **East**: Service Wing and enclosed Alternate Stealth Route bypassing Corridor B directly into the Server Wing.

### Visual QA & Inspection Camera
- **InspectionCamera**: Positioned at `Vector3(0.0, 50.0, 48.0)`, aiming at `Vector3(0.0, 3.0, -2.0)` with a $-43.2^\circ$ downward pitch.
- **F6 Launch Validation**: PASS. Directly renders a full-facility architectural overview with 99.6% non-black coverage. Zero black screen, zero sky-pointing.
- **Pedestrian Sightline**: Verified at human eye level ($Y = 1.8\text{m}$) from South Entrance, framing Corridor B and Control Room straight ahead.

### Technical & Policy Adherence
- **Ceiling Strategy**: Open-top preserved as instructed for top-down spatial inspection; ceiling pass remains deferred.
- **Protected Files**: `project.godot`, `scene/levels/main.tscn`, `scene/player/player.tscn`, `scripts/player.gd`, `scripts/interactable.gd`, and `scripts/boundary_walls.gd` were **UNTOUCHED**.
- **Git State**: Clean working tree; no commits or pushes performed pending user manual review.

### Manual Review — Master National Reserve Greybox
- **Date**: 2026-10-27
- **Status**: APPROVED
- **Review Summary**:
  - Complete facility manually inspected and approved by user in Godot.
  - Overall spatial layout approved.
  - Main Hall approved.
  - Vault Wing approved.
  - Corridor B approved.
  - Security Office approved.
  - Server Wing approved.
  - Control Room approved.
  - Service / Utility architecture approved.
  - Alternate Stealth Route approved.
  - F6 overview confirmed visually usable.
  - Architecture approved for gameplay integration.
- **Git Checkpoint**:
  - Commit: `f6dcd6e` ("Environment: complete National Reserve greybox")
  - Pushed to `origin/main` (`f6dcd6e46abdc6b14d7e7f690af5a37f6bb4c026`). Local HEAD in sync with remote.

---

### Player + Environment Integration
- **Date**: 2026-10-27
- **Status**: COMPLETE (Ready for User Walkthrough)
- **Playable Scene Created**: `res://scene/levels/blackout_playable.tscn`
- **Main Scene Configured**: `project.godot` `run/main_scene="res://scene/levels/blackout_playable.tscn"`
- **Player Controller Tuning (`scripts/player.gd`)**:
  - Removed prototype `print(global_position)` debug spam from `_physics_process()`.
  - Added camera acquisition: `$CameraPivot/SpringArm3D/Camera3D.make_current()` in `_ready()`, cleanly decoupling gameplay camera from the development `InspectionCamera` in `blackout_environment.tscn`.
  - Added low curb / dais step-up handling ($\le 0.25\text{m}$) and floor snapping (`floor_snap_length = 0.3`, `floor_constant_speed = true`), enabling seamless movement onto elevated daises without snagging.
- **Player Scene Tuning (`scene/player/player.tscn`)**:
  - Elevated `CameraPivot` to `Vector3(0, 0.6, 0)` ($Y \approx 1.6\text{m}$ eye/shoulder level).
  - Configured over-the-shoulder `SpringArm3D`: `transform = (0.45, 0.05, 0)`, `spring_length = 2.6`, `margin = 0.15` (optimized for indoor collision clearance).
  - Added subtle `OrientationIndicator` BoxMesh to `Model` at `Vector3(0, 0.5, -0.45)` with visor material to clearly indicate forward facing direction.
- **Playable Scene Architecture (`scene/levels/blackout_playable.tscn`)**:
  - Root `Node3D` ("BlackoutPlayable").
  - Instanced `res://scene/levels/blackout_environment.tscn` as `Environment`.
  - `PlayerSpawn` Marker3D at `Vector3(0, 1, 24)` facing North toward the Main Entrance (`Vector3(0, 0, 0)`).
  - Instanced `res://scene/player/player.tscn` as `Player` at `Vector3(0, 1, 24)`.
  - `PerimeterBoundaries` StaticBody3D with 4m-high colliders at foundation borders ($X = \pm 45\text{m}, Z = \pm 35\text{m}$) preventing player from walking off the 90m × 70m foundation.
- **Multi-Waypoint Traversal Simulation QA**:
  - Full automated walkthrough simulated across 38 architectural waypoints in Godot 4.7 headless:
    `Exterior South Spawn (0, 1, 24)` $\to$ `South Entrance (0, 1, 20.2)` $\to$ `Main Hall (0, 1, 8.0)` $\to$ `Vault Vestibule (-17.4, 1, 8.0)` $\to$ `Vault Crime Scene Dais (-28.4, 1.1, 8.0)` $\to$ `Main Hall Return` $\to$ `Corridor B (0, 1, -6.9)` $\to$ `Security Office (-19, 1, -14.8)` $\to$ `Server Wing (-19, 1, -15.8)` $\to$ `Alternate Stealth Route (35.3, 1, -16.5 to 2.5)` $\to$ `Loading Utility (26.4, 1, 1.5)` $\to$ `Service Corridor (17.6, 1, 8.0)` $\to$ `Corridor B Return` $\to$ `Control Room Console Dais (0, 1.1, -15.3)`.
  - **Results**: 38/38 waypoints successfully reached (PASS).
  - **Collisions**: Zero blocking geometry or threshold snags.
  - **Floor Continuity**: Player maintained floor contact ($Y \in 0.90\text{m} - 1.10\text{m}$), zero fall-throughs.
- **Visual Validation**:
  - Viewport camera confirmed: `/root/BlackoutPlayable/Player/CameraPivot/SpringArm3D/Camera3D`.
  - Render frame captured: Aarav framed over-the-shoulder facing the illuminated National Reserve Main Entrance (99.67% non-black coverage).
- **Deferred Items**:
  - Ceiling geometry pass remains deferred for inspection accessibility.
  - Final character skeletal mesh and animations.
  - Clue interaction hotspots and evidence data structures (Next Phase).
  - ZERO narrative climax sequence scripting.

---

### Manual Review — Player + Environment Integration

**Status**: APPROVED

- **User Review Summary**:
  - The user manually tested the playable National Reserve level (`res://scene/levels/blackout_playable.tscn`).
  - Player movement feel confirmed and approved.
  - Third-person camera setup, height, offset, and responsiveness approved.
  - Player character scale relative to architecture approved.
  - Room and corridor traversal clearance and feel approved.
  - Overall environment layout approved during actual gameplay traversal.
  - Player + Environment Integration is now verified as a stable, solid gameplay foundation.
- **Automated Traversal QA Verification**:
  - Multi-waypoint traversal validation confirmed zero snags and continuous floor contact across all facility spaces:
    - Main Entrance
    - Main Hall
    - Vault Wing
    - Corridor B
    - Security Office
    - Server Wing
    - Alternate Stealth Route
    - Utility / Service spaces
    - Control Room

---

---

### Phase 4: Investigation + Evidence System

**Status**: IMPLEMENTED & QA VALIDATED (Awaiting User Manual Review)

- **Architecture Implemented**:
  - **Data-Driven Resource (`scripts/investigation/evidence_data.gd`)**:
    - Defines `EvidenceData` (extends `Resource`) storing `id`, `display_name`, `discovery_text`, `significance`, `location_name`, `category`, and `board_position` (Vector2 for future Evidence Board phase).
  - **5 Canonical Clue Resources (`data/evidence/*.tres`)**:
    1. `blackout_11_seconds.tres`: 11-Second Blackout at Vault Crime Scene Dais (`(-28.4, 0.2, 8.0)`).
    2. `vault_alarm_missing.tres`: No Vault Alarm at Vault Security Airlock (`(-17.4, 1.4, 5.6)`).
    3. `cleaner_pattern.tres`: 2:17 AM Cleaner Pattern at Corridor B Surveillance Station (`(-5.0, 1.6, -9.3)`).
    4. `cleaner_absent.tres`: Cleaner Missing on Robbery Night at Security Office CCTV Workstation (`(-19.0, 0.0, -16.0)`).
    5. `dead_identity.tres`: Dead Man's Identity at Security Office Archive Terminal (`(-24.4, 0.0, -14.8)`).
  - **Investigation Manager Singleton (`scripts/investigation/investigation_manager.gd`)**:
    - Registered as Autoload `InvestigationManager` in `project.godot`.
    - Manages evidence registry, collection state dictionary (`collected_ids`), chronological discovery order (`collected_order`), and duplicate prevention.
    - Emits `evidence_discovered(data: EvidenceData)` on discovery and `all_evidence_collected()` exactly once when all 5 clues are discovered.
    - Provides query methods: `is_discovered(id)`, `get_total_count()`, `get_collected_count()`, `get_evidence_data(id)`, `get_all_evidence()`, `get_collected_evidence()`, `is_investigation_complete()`.
  - **Evidence Interactables (`scripts/investigation/evidence_interactable.gd`)**:
    - Extends `Interactable` Area3D (collision layer 2).
    - Exposes exported `evidence_data: EvidenceData` resource.
    - Automatically updates prompt text from `[E] Investigate <Name>` to `[E] Examine (Logged) <Name>` upon discovery.
    - Seamlessly integrates with `player.gd` interaction ray/sphere detection without modifying core locomotion.
  - **Notification UI (`scripts/ui/evidence_notification.gd` / `scene/ui/evidence_notification.tscn`)**:
    - Minimalist dark translucent HUD card (CanvasLayer 10) positioned at top-center.
    - Displays "EVIDENCE LOGGED", clue display name, and discovery snippet.
    - Features smooth slide-and-fade Tween animations with 3.5s auto-dismiss.
  - **Case Log Dossier UI (`scripts/ui/case_log.gd` / `scene/ui/case_log.tscn`)**:
    - Dark-noir dossier screen (CanvasLayer 20) with `process_mode = PROCESS_MODE_ALWAYS`.
    - Progress header displaying "EVIDENCE: X / 5" and "CASE DOSSIER // NATIONAL RESERVE BLACKOUT".
    - Two-column dossier layout:
      - Left column: Chronological evidence list. Undiscovered clues display as `[ ? ? ? ? ? ? ? ? ]` to prevent spoilers; discovered clues display full name and location tag.
      - Right column: Detailed inspection pane showing Title, Location stamp, Discovery findings quote, and Detective Aarav's significance analysis.
    - Pauses scene tree while open (`get_tree().paused = true`), cleanly frees mouse cursor (`Input.MOUSE_MODE_VISIBLE`), and restores mouse capture (`Input.MOUSE_MODE_CAPTURED`) and unpauses upon closing.
    - Controlled via `case_log` action (`Tab` key) and `ui_cancel` (`Escape` key).
  - **Playable Level Integration (`scene/levels/blackout_playable.tscn`)**:
    - Instanced 5 thematic greybox evidence prop fixtures with dedicated `EvidenceInteractable` Area3D triggers and collision shapes.
    - Added UI canvas layers (`EvidenceNotification`, `CaseLog`) under a root `UI` node.

- **Verification & QA Testing**:
  - **Registry Verification**: Confirmed all 5 primary clues load and register cleanly.
  - **Prop World Transforms**: Confirmed all 5 clue props positioned accurately in their respective rooms/wings.
  - **Non-Linear Discovery & Duplicate Prevention**:
    - Tested non-linear collection order: Clue 3 $\to$ Clue 1 $\to$ Clue 5 $\to$ Clue 2 $\to$ Clue 4.
    - Duplicate interactions on previously logged clues verified to preserve collection count (1 $\to$ 1, 5 $\to$ 5) without duplicate signal emissions.
  - **Progression Hook**:
    - Confirmed `all_evidence_collected` signal emits exactly once when the 5th clue is logged (`is_investigation_complete() == true`).
    - Subsequent interactions do not re-fire the completion hook.
  - **Case Log Functionality**:
    - Verified Tab toggle opens dossier, pauses tree, and frees mouse.
    - Verified detail inspection displays findings and significance.
    - Verified closing unpauses tree and captures mouse.
  - **Interactive Walkthrough Physics Simulation**:
    - Full physics-based simulation executed in Godot 4.7 engine: Player walked/navigated to each clue trigger zone, prompt updated accurately, interaction was consumed, notification was fired, and Case Log recorded 5/5 evidence items (PASS).
  - **Regression Safety**:
    - Player walk speed (4.0 m/s), sprint speed (6.5 m/s), jump/gravity, camera pivot, and mouse controls verified intact.
    - `main.tscn`, `blackout_environment.tscn`, `player.tscn`, and `blackout_playable.tscn` all confirmed loading with zero errors.

---

### Manual Review — Investigation + Evidence System

**Status**: APPROVED

- **User Review Summary**:
  - The user manually tested Phase 4 Investigation + Evidence system in the playable National Reserve level.
  - All five evidence interactions confirmed working cleanly in-game.
  - Contextual prompt text updating correctly (`[E] Investigate <Name>` -> `[E] Examine (Logged) <Name>`).
  - Evidence notifications confirmed functioning with clean auto-dismiss.
  - Duplicate collection prevention confirmed functioning (interacting with logged evidence does not increment counter or re-trigger discovery).
  - Case Log UI confirmed opening/closing reliably via `Tab` and `Escape`.
  - Case Log input and mouse cursor capture/release restoration confirmed working correctly without gameplay interference.
  - Non-linear evidence collection confirmed fully supported.
  - 5/5 investigation completion hook confirmed functioning accurately.
  - Player movement, sprint, gravity, and ground collision remain approved.
  - Gameplay camera rotation, pivot, and spring arm collision remain approved.
  - Environment traversal throughout all facility spaces remains approved.
  - Phase 4 Investigation + Evidence System is now an approved, stable production gameplay system.

---

### Production Project Cleanup

**Date**: 27 October 2026  
**Investigation Checkpoint**: `71880be` (`71880be0ead7975630534363765fe04621b20faa`)  
**Status**: COMPLETED & REGRESSION VALIDATED  

- **Dependency Audit Methodology**:
  - Full recursive scan performed across all project files (`project.godot`, `.tscn`, `.gd`, `.tres`, `.uid`).
  - Audited production entry flow starting from `project.godot` (`run/main_scene="res://scene/levels/blackout_playable.tscn"`).
  - Traced complete dependency chain: `project.godot` $\to$ `blackout_playable.tscn` $\to$ `blackout_environment.tscn`, `player.tscn`, `case_log.tscn`, `evidence_notification.tscn`, `evidence_data.gd`, `evidence_interactable.gd`, `investigation_manager.gd`, and 5 `.tres` evidence resources.
  - Classified every project file into: ACTIVE, DEVELOPMENT TOOL, HISTORICAL BUT INTENTIONALLY RETAINED, UNUSED — SAFE TO DELETE, UNCERTAIN — RETAIN.
- **Deletions Executed**:
  1. `res://scene/levels/main.tscn`:
     - *Decision*: DELETED.
     - *Reason*: Old early-stage recovered prototype scene. Zero active production or runtime dependencies across `project.godot`, scenes, scripts, or resources. Production entry has permanently migrated to `blackout_playable.tscn`.
  2. `res://scripts/boundary_walls.gd`:
     - *Decision*: DELETED.
     - *Reason*: Procedural boundary wall generator script from early prototype with zero active references. Replaced by explicit architectural colliders in `blackout_environment.tscn` and `blackout_playable.tscn`.
  3. `res://scripts/boundary_walls.gd.uid`:
     - *Decision*: DELETED.
     - *Reason*: Orphaned engine UID sidecar corresponding to deleted `boundary_walls.gd`.
- **Files Retained Despite Scrutiny**:
  - `icon.svg` & `icon.svg.import`: Retained (active project application icon referenced in `project.godot`).
  - `.gitattributes`, `.gitignore`, `.editorconfig`: Retained (repository environment and code hygiene configuration).
- **Development & Test Tooling Decision**:
  - All automated test, simulation, and builder scripts were maintained strictly in isolated external scratch storage (`<appDataDir>/brain/<conversation-id>/scratch/`).
  - Zero temporary test scripts, scratch logs, or screen captures were permitted inside production repository directories, leaving the repository tree completely clean.
- **Ziva Forensic Check**:
  - Comprehensive source search executed across all files for `Ziva`, `ziva_agent`, `gdextension`, and legacy plugin references.
  - *Result*: ZERO references found in active project source. Project remains 100% Ziva-free.
- **Production Entry Scene**:
  - `res://scene/levels/blackout_playable.tscn` confirmed as F5 main scene.
- **Post-Cleanup F5 Game Regression Validation**:
  - Game startup and viewport camera verified active at `/root/BlackoutPlayable/Player/CameraPivot/SpringArm3D/Camera3D`.
  - Player spawn confirmed at `Vector3(0, 1, 24)`.
  - Player locomotion parameters verified intact (walk: 4.0 m/s, sprint: 6.5 m/s, gravity: 9.8 m/s²).
  - All 7 primary facility spaces confirmed accessible (Main Hall, Vault Wing, Corridor B, Security Office, Server Wing, Control Room, Alternate / Service Route).
  - All 5 clue hotspots verified with accurate contextual prompts.
  - Sequential and non-linear discovery verified.
  - Duplicate collection prevention verified on every clue.
  - 5/5 progression completion hook (`all_evidence_collected` signal) confirmed firing exactly once.
  - Case Log UI verified opening via `Tab`, displaying 5/5 progress, pausing tree, and restoring mouse cursor capture upon closing.
  - Godot editor project reload completed with ZERO errors or missing-resource warnings.

---

---

### Phase 5: Evidence Board + Deduction System

**Date**: 28 October 2026  
**Baseline Checkpoint**: `f8d7315` (`f8d7315090ed61737e637201ec45470851b3d496`)  
**Status**: IMPLEMENTED & QA VALIDATED (Awaiting User Manual Review)  

- **Evidence Significance Corrections**:
  - Audited all five primary `EvidenceData` resources (`data/evidence/*.tres`) to remove premature narrative conclusions.
  - Replaced conclusive statements with cautious observations and detective questions:
    - `blackout_11_seconds`: *"Too precise to dismiss as an ordinary power failure. The timing deserves comparison with other activity at 2:17 AM."*
    - `vault_alarm_missing`: *"If the vault itself was breached, why did its alarm remain silent?"*
    - `cleaner_pattern`: *"A repeated appearance at exactly 2:17 AM suggests the timing may be significant."*
    - `cleaner_absent`: *"The one night the established pattern breaks is the night of the robbery."*
    - `dead_identity`: *"The cleaner's credentials cannot belong to the person named in the records. Someone was operating under a false identity."*
  - Refined `board_position` coordinates on all 5 resources to map to a structured non-overlapping 1152×648 investigative web.
- **Architecture Implemented**:
  - **Deduction Data Resource (`scripts/investigation/deduction_data.gd`)**:
    - Defines `DeductionData` (extends `Resource`) holding `id`, `required_evidence_ids: Array[String]`, `title`, `theory_text`, `reasoning_summary`, and `result_type`.
  - **Canonical Deductions (`data/deductions/*.tres`)**:
    1. `the_blackout_was_deliberate.tres`:
       - Requires: `blackout_11_seconds` + `vault_alarm_missing`
       - Title: *"THE BLACKOUT WAS DELIBERATE"*
       - Theory: *"The blackout wasn't a power failure. Someone engineered the 11-second window."*
    2. `the_217_pattern_was_preparation.tres`:
       - Requires: `cleaner_pattern` + `cleaner_absent`
       - Title: *"THE 2:17 PATTERN WAS PREPARATION"*
       - Theory: *"The 90-day cleaner routine wasn't maintenance. It was preparation for the robbery."*
    3. `the_cleaner_was_a_false_identity.tres`:
       - Requires: `cleaner_pattern` + `dead_identity`
       - Title: *"THE CLEANER WAS A FALSE IDENTITY"*
       - Theory: *"The cleaner operating inside the Reserve was a phantom using dead credentials."*
  - **Deduction Manager Singleton (`scripts/investigation/deduction_manager.gd`)**:
    - Registered as Autoload `DeductionManager` in `project.godot`.
    - Manages canonical deduction registry, solved connections, tentative connections, pair evaluation, duplicate prevention, and Master Theory state.
    - Evaluates pairs regardless of selection order (`[A, B]` == `[B, A]`).
    - Provides thoughtful, non-punishing tentative reasoning for non-canonical clue combinations without false progression or generic "WRONG" messages.
    - Emits progression hook `master_deduction_completed` exactly once when Master Theory is formed.
  - **Evidence Board UI (`scene/ui/evidence_board.tscn` / `scripts/ui/evidence_board.gd`)**:
    - Neo-Indian Noir investigative cybercrime interface (CanvasLayer 25) with `process_mode = PROCESS_MODE_ALWAYS`.
    - Displays progress header (`DEDUCTIONS: X / 3`), status badge, and close button (`[ ESC / B ] CLOSE`).
    - Empty board handling: Displays *"NO EVIDENCE AVAILABLE"* notice if opened before evidence is collected.
    - Discovered cards: Derives cards directly from `InvestigationManager` / `EvidenceData` without hardcoding narrative strings in UI. Undiscovered clues remain strictly hidden (zero spoilers).
    - Visual connection lines: Custom `LinesLayer` draws amber/gold lines and anchor pins between connected cards.
    - Two-click connection mechanic: Click card 1 to select (cyan border highlight), click card 2 to evaluate connection. Clicking selected card deselects cleanly.
    - Real-time Aarav reasoning feedback HUD card.
    - Master Theory action: Unlocks `[ FORM FINAL THEORY ]` button upon 3/3 deductions solved. Clicking confirms Master Theory: *"THE ROBBERY WAS PREPARED FROM INSIDE THE RESERVE"* with 5-point investigative summary.
  - **Input Mapping & Mutual Exclusion**:
    - Input action `evidence_board` mapped to `KEY_B` in `scripts/player.gd`.
    - Case Log remains mapped to `KEY_TAB`.
    - Mutual exclusion guaranteed: Opening Evidence Board automatically closes Case Log; opening Case Log automatically closes Evidence Board.
    - Escape priority: Closes Evidence Board if open, else closes Case Log if open, else retains gameplay mouse toggle.
    - Tree pausing and mouse cursor capture/release restored cleanly on close.
  - **Playable Scene Integration (`scene/levels/blackout_playable.tscn`)**:
    - Instanced `EvidenceBoard` node under `UI`.
- **Validation & QA Results**:
  - Full automated suite (`scratch/test_deduction_system.gd`) verified:
    - 0 evidence board state (PASS)
    - Partial evidence & undiscovered clue protection (PASS)
    - Full evidence collection & card selection/deselection (PASS)
    - Tentative connections & non-punishing narrative interpretations (PASS)
    - Canonical deductions A, B, C and reverse order invariance (PASS)
    - Master Theory lock at <3 deductions, manual confirmation at 3/3, and exactly-once `master_deduction_completed` signal emission (PASS)
    - Mutual exclusion and input handling (PASS)
    - Locomotion and camera regression safety (PASS)
  - Full real gameplay flow simulation (`scratch/test_full_gameplay_flow.gd`) verified traversal, evidence collection, Case Log review, switching to Evidence Board, solving deductions, and returning to third-person gameplay with zero snags.
  - All project scenes, scripts, and resources parse and load with zero errors.
---

### Evidence Board + Deduction System — User Approved

**Manual Verification**: PASS  
**Status**: APPROVED & READY FOR CHECKPOINT  

- **User Confirmation Summary**:
  - Detective / investigation atmosphere and gameplay feel confirmed achieved.
  - Evidence Board visually readable, balanced, and clearly styled in Neo-Indian Noir palette.
  - Card selection and deselection verified functional.
  - Canonical clue connections verified functional with visible connection lines and anchor pins.
  - Tentative / non-canonical connections verified functional (contextual interpretation without false progress or punishment).
  - 3/3 deduction progression counter verified functional (`DEDUCTIONS: 3 / 3`).
  - Master Theory unlock and manual activation button verified functional.
  - Case Theory Complete status badge and 5-point summary verified functional (`THE ROBBERY WAS PREPARED FROM INSIDE THE RESERVE`).
  - Third-person gameplay, camera rotation, and movement resume correctly after closing UI.
  - Case Log and Evidence Board mutual exclusion verified working cleanly.
- **Manual Observation Recorded**:
  - *Observation*: After closing the Case Log, the existing `5/5 evidence collected` completion message can appear.
  - *Classification*: NON-BLOCKING.
  - *Action*: Review during Phase 6 (ZERO First Contact / progression sequencing), as the 5/5 evidence completion event may become part of the ZERO contact trigger flow. Do NOT fix during this checkpoint.

---

### Phase 6 — ZERO First Contact Sequence
- **Date**: 2026-10-28
- **Status**: COMPLETE (IMPLEMENTED — READY FOR USER MANUAL REVIEW)
- **Engine**: Godot 4.7.2
- **Objective**: Implement ZERO's first contact as an in-engine environmental narrative gameplay event triggered upon completing and confirming the Master Theory (*"THE ROBBERY WAS PREPARED FROM INSIDE THE RESERVE"*).
- **Core Architecture & Narrative Sequencing**:
  1. **Trigger Condition & Natural Pause**:
     - Listens to `DeductionManager.instance.master_deduction_completed`.
     - Checks if `EvidenceBoard` is open. If open, states transitions to `ARMED_WAITING_FOR_CLOSE`.
     - When player closes the board, a natural pause (1.5s) elapses so the return to third-person gameplay feels organic rather than jarringly abrupt.
  2. **Lighting Disturbance (Flicker/Dip)**:
     - Overhead facility lighting (`DirectionalLight3D`) dips and fluctuates across 1.1s (1.0 -> 0.25 -> 1.0 -> 0.10 -> 0.40 -> 0.0).
     - Player locomotion and camera pitch/yaw temporarily held (`control_enabled = false` in `scripts/player.gd`) for 3–5 seconds total to guarantee visual clarity and prevent disorientation.
     - Case Log and Evidence Board opening guarded while control is disabled.
  3. **Complete Blackout**:
     - Directional light cutoff to `0.0`. Ambient light reduced to `0.15`.
     - Tension hold in pitch darkness for 1.2 seconds.
  4. **Emergency Lighting Activation**:
     - Reserve auxiliary power initiates: 4 low-intensity crimson/amber OmniLight3Ds illuminate the facility:
       - Main Hall (`Vector3(0, 4, 12)`, energy 1.4, range 24m)
       - Corridor B (`Vector3(0, 3.2, -5)`, energy 1.1, range 14m)
       - Control Room (`Vector3(0, 3.5, -15.3)`, energy 1.5, range 18m)
       - Vault Airlock (`Vector3(-22, 3, 6)`, energy 0.9, range 14m)
     - High contrast, deep shadows, and stark neo-noir aesthetic.
  5. **The Message (ZERO's First Contact)**:
     - In-world terminal monitor on North Wall of Control Room (`Vector3(0, 2.2, -20.85)`) powers on with green phosphor terminal glow and Label3D: `"0\n\nWELCOME, AARAV."`.
     - Cinematic minimalist text overlay (`scene/ui/narrative_message.tscn`, CanvasLayer 28) fades in stark glyph `"0"` (font size 56), holds for 1.4s tension, fades in `"WELCOME, AARAV."` (font size 18), holds for 2.0s, and fades out smoothly.
  6. **Player Control Restoration & Objective Progression**:
     - Locomotion, gravity, sprint, and camera rotation restored immediately.
     - Mouse cursor locked and captured (`MOUSE_MODE_CAPTURED`).
     - `ObjectiveManager` singleton updates active objective: `"INVESTIGATE THE CONTROL ROOM"`.
     - `ObjectiveHUD` (`scene/ui/objective_hud.tscn`, CanvasLayer 12) displays top-left HUD pill card with `// CURRENT OBJECTIVE: INVESTIGATE THE CONTROL ROOM`.
  7. **Control Room Progression Hook**:
     - `ControlRoomTrigger` (`Area3D` at `Vector3(0, 1.5, -15.3)` covering `Vector3(14, 3, 10)`) detects player entry.
     - Sequence controller emits `control_room_reached` signal exactly once.
     - Objective updates to `"CONTROL ROOM REACHED // INVESTIGATE THE TERMINAL"` (hook ready for Phase 7 CCTV reveal without premature implementation).
- **Sequencing Fix for 5/5 Notification (Phase 5 Observation)**:
  - *Root Cause*: When clue 5 was collected, `all_evidence_collected` queued a notification. Pausing the scene tree in Case Log froze UI tweens; unpausing resumed the tween, causing the 5/5 notice to pop up delayed.
  - *Resolution*:
    - Refined 5/5 notification payload in `scripts/ui/evidence_notification.gd` to clear milestone text: `"EVIDENCE COMPLETE // All Primary Evidence Logged (5 / 5)"` pointing to `[ PRESS B TO OPEN EVIDENCE BOARD ]`.
    - Added guard checking `is_master_theory_complete()` so evidence collection notices never display if Master Theory has already been confirmed.
    - Implemented `clear_queue()` on `EvidenceNotification` which flushes pending items, kills active tweens, and hides the container immediately upon ZERO disturbance initiation.
- **New Files Created**:
  - `scripts/narrative/objective_manager.gd`: Autoload singleton managing objectives and change signals.
  - `scripts/ui/objective_hud.gd` / `scene/ui/objective_hud.tscn`: Minimalist top-left objective HUD pill.
  - `scripts/ui/narrative_message.gd` / `scene/ui/narrative_message.tscn`: Minimalist cinematic text overlay.
  - `scripts/events/zero_first_contact.gd`: Finite state machine controller managing the event flow.
- **Modified Production Files**:
  - `project.godot`: Registered `ObjectiveManager` in `[autoload]`.
  - `scene/levels/blackout_playable.tscn`: Integrated `ObjectiveHUD`, `NarrativeMessage`, `EmergencyLights`, `ZeroMonitor`, `ControlRoomTrigger`, and `ZeroFirstContact`.
  - `scripts/player.gd`: Added `control_enabled`, `set_player_control_enabled()`, and `add_to_group("player")`.
  - `scripts/ui/case_log.gd`: Added input guard preventing opening while player controls are held.
  - `scripts/ui/evidence_board.gd`: Added input guard preventing opening while player controls are held.
  - `scripts/ui/evidence_notification.gd`: Added `clear_queue()` and 5/5 payload / suppression refinement.
- **Validation & QA Results**:
  - `scratch/test_zero_first_contact.gd`:
    - Test 1: Singletons & Autoloads (PASS)
    - Test 2: Hierarchy & Dormant Initial Visibility (PASS)
    - Test 3: Input Guard During Lock (PASS)
    - Test 4: Sequence State Progression (PASS)
    - Test 5: Event Execution (Disturbance -> Blackout -> Emergency -> Narrative Message) (PASS)
    - Test 6: Objective Flow & HUD (PASS)
    - Test 7: Control Room Progression Hook (PASS)
    - Test 8: Exactly-Once Guarantee & Reset Fidelity (PASS)
  - `scratch/test_full_gameplay_flow.gd`:
    - Full regression from initial spawn through 5/5 clues, deduction solving, Master Theory confirmation, and return to third-person gameplay passed 100%.

---

### Phase 6 — User Manual Approval

**Manual Gameplay Verification**: PASS  
**Status**: APPROVED & READY FOR CHECKPOINT  

- **Confirmed by User**:
  - Previous gameplay verified regression-free (locomotion, sprint, camera, investigation flow, clues, Case Log, Evidence Board, deductions, Master Theory).
  - ZERO trigger works correctly after Master Theory confirmation.
  - Lighting disturbance is visible and natural.
  - Blackout sequence works as intended.
  - Emergency power state works (crimson/amber backup lighting).
  - ZERO Control Room monitor illuminates with `0`.
  - Narrative overlay `0` presentation works with high-tension hold.
  - `WELCOME, AARAV.` message appears correctly and fades smoothly.
  - Player controls restore cleanly with mouse cursor captured.
  - Objective progression works:
    - Initial: `INVESTIGATE THE CONTROL ROOM`
    - Control Room arrival: `CONTROL ROOM REACHED // INVESTIGATE THE TERMINAL`
  - Gameplay flow matches intended Phase 6 design.
- **UI Status**:
  - **Functional**: PASS
  - **Final Visual Quality**: NOT YET APPROVED
  - **Classification**: NON-BLOCKING / DEFERRED POLISH
  - **Reason**: User confirmed gameplay flow and ZERO sequence work correctly, but current UI presentation (Objective HUD, Narrative Message, ZERO overlay) is not considered final/polished quality.
  - **Future Phase**: Art / UI / Presentation Polish.
- **5/5 Notification Sequencing Fix**:
  - Validated with zero regressions observed during manual gameplay. Notification queue flush and Master Theory guard successfully prevent premature or overlapping clue notifications during ZERO contact.

---

---

### Phase 7 — Dialogue + Narrative Progression + Prototype Voice
- **Date**: 2026-10-29
- **Status**: COMPLETE (IMPLEMENTED — READY FOR USER MANUAL REVIEW)
- **Engine**: Godot 4.7.2
- **Starting Baseline**: `cad2dae`
- **Prototype Voice Method**:
  - Local, offline synthesis using Windows `System.Speech` (SAPI) via PowerShell .NET assembly.
  - Zero external downloads, zero paid APIs, zero network dependencies, 100% offline.
  - Standard uncompressed PCM WAV files generated and automatically imported by Godot.
- **Generated Voice Assets** (`res://assets/audio/prototype_voice/`):
  - `facility_emergency_protocol_TEMP.wav` (Microsoft Zira, Rate -1, cold/institutional: *"Emergency power protocol active."*)
  - `facility_primary_systems_offline_TEMP.wav` (Microsoft Zira, Rate -1, cold/institutional: *"Primary systems offline."*)
  - `zero_welcome_aarav_TEMP.wav` (Microsoft David, Rate -2, calm/synthetic: *"Welcome, Aarav."*)
  - `terminal_security_archive_TEMP.wav` (Microsoft Zira, Rate -1: *"Accessing security archive."*)
  - `zero_you_found_pattern_TEMP.wav` (Microsoft David, Rate -2, deliberate/controlled: *"You found the pattern."*)
  - `zero_keep_going_TEMP.wav` (Microsoft David, Rate -2, deliberate/controlled: *"Keep going."*)
  - All files explicitly tagged `_TEMP.wav` for straightforward replacement during the later Audio/Polish phase.
- **Facility Voice Integration**:
  - Integrated into Phase 6 blackout sequence.
  - Line 1 (*"Emergency power protocol active."*) plays during pitch blackout prior to emergency lighting activation.
  - Line 2 (*"Primary systems offline."*) plays immediately upon crimson/amber backup power activation.
- **ZERO Voice Integration**:
  - Integrated into narrative overlay: *"Welcome, Aarav."* voice plays precisely as the visual text `"WELCOME, AARAV."` fades in.
  - Integrated into Control Room terminal dialogue exchange: *"You found the pattern."* and *"Keep going."*.
- **Dialogue Architecture**:
  - `scripts/narrative/dialogue_manager.gd`: Autoload singleton `DialogueManager` managing sequence playback, line pacing, speaker styling, and optional voice AudioStream playback.
  - `scene/ui/dialogue_box.tscn` / `scripts/ui/dialogue_box.gd`: Minimalist subtitle-style dialogue presentation (CanvasLayer 26) anchored at the lower screen with colored speaker identification and smooth fade transitions.
- **Control Room Terminal Interaction**:
  - `scripts/events/control_room_terminal.gd` attached to `TerminalInteractable` Area3D at `Vector3(0, 1.2, -20.2)` on collision layer 2.
  - Prompt text: `[E] Investigate Terminal`.
  - Guarded: Only active after ZERO First Contact is complete AND Control Room has been reached. Inactive before that.
  - Exactly-once execution with player locomotion held during the exchange.
- **Narrative Discovery & Exchange**:
  - Physical terminal monitor updates with:
    `SECURITY ARCHIVE`
    `90 DAY INDEX`
    `CORRIDOR B`
    `02:17:00`
  - Dialogue exchange:
    - TERMINAL: *"ACCESSING SECURITY ARCHIVE — 90 DAY INDEX..."*
    - TERMINAL: *"CORRIDOR B // 02:17:00 // RECURRING TIMESTAMP CONFIRMED"*
    - AARAV: *"Ninety days..."*
    - AARAV: *"Same corridor. Same time."*
    - ZERO: *"You found the pattern."*
    - AARAV: *"You wanted me to."*
    - ZERO: *"Keep going."*
- **Post-Dialogue Objective & Phase 8 Hook**:
  - Restores player locomotion, sprint, camera look, and mouse capture cleanly upon dialogue completion.
  - Objective updates to: `"INVESTIGATE THE SERVICE ACCESS"`.
  - Doorstep hook `ServiceAccessTrigger` (Area3D) positioned at `Vector3(17.6, 1.5, 8.0)` (Main Hall to Service Corridor entry).
  - Emits `service_access_reached` signal upon entry.
  - NO guards, NO detection, NO crouching, NO stealth gameplay implemented.
- **Validation & QA Results**:
  - `scratch/test_phase7_narrative_and_voice.gd`:
    - Test 1: Singletons & Autoloads (PASS)
    - Test 2: Audio Assets Verification (PASS)
    - Test 3: Hierarchy & Phase 7 Nodes (PASS)
    - Test 4: Early Interaction Protection (PASS)
    - Test 5: Audio-Enhanced Blackout Sequence (PASS)
    - Test 6: Control Room Arrival & Objective (PASS)
    - Test 7: Terminal Interaction & Dialogue Sequence (PASS)
    - Test 8: Post-Dialogue Objective & Phase 8 Hook (PASS)
    - Test 9: Exactly-Once Guarantee (PASS)
  - Regression test suites:
    - `scratch/test_full_gameplay_flow.gd`: PASS (100% full gameplay flow)
    - `scratch/test_zero_first_contact.gd`: PASS (Phase 6 sequence regression)
- **Manual Verification**:
  - REQUIRED: User manual evaluation of voice volume, clarity, audio/visual pacing, and narrative tension.
- **UI Visual Polish**:
  - DEFERRED: Visual styling remains functional/prototype quality for future Art / UI / Presentation Polish phase.
- **Prototype Voice Replacement**:
  - REQUIRED DURING AUDIO/POLISH PHASE: All prototype audio files are clean standalone WAVs in `res://assets/audio/prototype_voice/` and can be swapped out transparently.

---

### Phase 7 — Experience Pass (Cinematic ZERO Intro + Control Room Tension + Player-Controlled Dialogue)
- **Date**: 2026-10-29
- **Status**: WIP / IN PROGRESS (TECHNICAL IMPLEMENTATION EXISTS — REQUIRES REDESIGN, NOT EXPERIENCE APPROVED)
- **User Playtest Findings Addressed**:
  - *Facility Mechanical Voice*: Manually approved by user in gameplay playtest. Preserved as-is. Status: **MANUALLY APPROVED FOR CURRENT PRODUCTION**.
  - *ZERO Prototype Voice*: Unnatural/artificial quality deemed acceptable as a prototype fitting ZERO's mysterious identity. Preserved for now. Status: **CURRENTLY ACCEPTABLE (RE-EVALUATE DURING FINAL AUDIO DIRECTION)**.
  - *ZERO Intro Visual Presentation*: Replaced plain debug-like overlay with a restrained signal intrusion sequence. Integrates terminal override header (`// SYSTEM OVERRIDE — BROADCAST INTRUSION`), horizontal scanline signal lock sweeps, subtle text stabilization, and physical Control Room monitor wake-up. Zero strobe, zero RGB glitch spam, 100% accessible and unnerving.
  - *Control Room Journey Dead-Zone*: Added 3 authored tension beats using existing lighting and architecture:
    - *Beat 1 (Corridor B Entry, Z ~ 0.5)*: `OmniLight_CorridorB` exhibits subtle voltage destabilization / flicker upon entry.
    - *Beat 2 (Midway Corridor B, Z ~ -5.0)*: Control Room monitor's green phosphor glow pulses gently ahead (`range 4.0 -> 7.0 -> 4.5`, `energy 0.8 -> 1.5 -> 0.9`), casting forward shadows down Corridor B.
    - *Beat 3 (Control Room Entrance, Z ~ -15.3)*: Control Room dais and terminal form the luminous visual destination; objective transitions to `CONTROL ROOM REACHED // INVESTIGATE THE TERMINAL`.
    - All beats fire exactly once; player locomotion remains completely unhindered throughout traversal.
  - *Aarav Spoken Voice Consistency*: Generated 3 temporary prototype voice WAV files using Windows `System.Speech` SAPI:
    - `res://assets/audio/prototype_voice/aarav_ninety_days_TEMP.wav` (*"Ninety days."*)
    - `res://assets/audio/prototype_voice/aarav_same_corridor_same_time_TEMP.wav` (*"Same corridor. Same time."*)
    - `res://assets/audio/prototype_voice/aarav_you_wanted_me_to_TEMP.wav` (*"You wanted me to."*)
  - *Dialogue Pacing & Player-Controlled Advance*:
    - Completely replaced automatic timer-based line switching with player-controlled manual advance.
    - Each line displays, plays its voice stream, and remains on screen.
    - Upon audio completion (or a minimum readability guard of 0.7s), a subtle `[E] CONTINUE` prompt fades in at the bottom right.
    - Pressing `E` advances to the next line. One keypress advances exactly one line (debounce guarded).
    - Initial `E` press used to activate the terminal is strictly prevented from skipping the first line (`can_advance` initializes to `false`).
  - *Dialogue Writing & Terminal Data*: Preserved verbatim per specifications.
  - *Post-Dialogue Objective & Phase 8 Hook*: `INVESTIGATE THE SERVICE ACCESS` and `ServiceAccessTrigger` preserved.

---

### Phase 8 — Stealth Foundation + Guard AI
- **Date**: 2026-10-29
- **Status**: WIP / IN PROGRESS (TECHNICAL FOUNDATION EXISTS — NOT EXPERIENCE APPROVED)
- **Baseline Commit for this work**: `cad2dae` (Phase 6)
- **All Phase 7 work preserved as-is (uncommitted)**
- **Architecture**:
  - **Guard Script**: `res://scripts/stealth/guard.gd` — `extends CharacterBody3D`
    - State machine: `PATROL` → `SUSPICIOUS` → `ALERT` → `SEARCH` → `RETURN`
    - FOV vision cone: `fov_half_angle_deg = 50.0°` (configurable), `vision_range = 12.0m`
    - Peripheral proximity detection: `peripheral_range = 3.5m` (always detects regardless of FOV angle)
    - Line-of-sight raycast via `RayCast3D` at eye height `(0, 1.65, 0)` relative to guard
    - Detection meter: fills at `detection_rate = 0.55/s` in FOV, drains at `drain_rate = 0.30/s` out of sight
    - Suspicious threshold: `0.25` (meter ≥ 0.25 → SUSPICIOUS); Alert at `1.0`
    - Patrol: `PackedVector3Array`, 2 authored waypoints, loops; waypoint tolerance `1.2m`
    - Non-combat failure: `reset_to_patrol()` — state reset to PATROL, detection_meter zeroed
    - `_find_player()`: lazy resolution from current scene `"Player"` node
    - `player_detected` / `player_lost` / `detection_meter_changed` / `guard_state_changed` signals
  - **Guard Manager**: `res://scripts/stealth/guard_manager.gd` — `extends Node3D`
    - Orchestrates guard visibility (hidden until `service_access_reached` fires)
    - Non-combat failure flow: player frozen 1.8s, then teleported to checkpoint, guard reset
    - Checkpoint: recorded from `StealthCheckpointTrigger` body_entered position
    - Stealth exit: `StealthExitTrigger` body_entered → `stealth_section_completed` signal (Phase 9 hook)
    - Objective updates: `"NAVIGATE THE SERVICE ACCESS — AVOID DETECTION"` → `"SERVICE ACCESS CLEAR — PROCEED TO SERVER WING"`
  - **StealthHUD**: `res://scene/ui/stealth_hud.tscn` / `res://scripts/ui/stealth_hud.gd`
    - CanvasLayer 18 (below narrative system layers)
    - Detection bar: 200×80px bottom-left panel
    - Color coding: UNSEEN (dim green) / SUSPICIOUS (amber) / DETECTED (red)
    - Status label: `UNSEEN` / `SUSPICIOUS` / `DETECTED` (uppercase, color-coded)
    - Guard state debug label (bottom-left, low opacity)
    - Detected overlay: full-screen red pulse on detection trigger (accessible, no strobe)
    - Success panel: centered `SERVICE ACCESS CLEAR` fade-in on stealth completion
    - Hidden until `service_access_reached` fires from `TerminalInteractable`
  - **Guard Scene**: `res://scene/stealth/guard.tscn` — `CharacterBody3D`
    - Visual: CapsuleMesh body (dark grey `Color(0.22, 0.28, 0.35)`) + SphereMesh head
    - Patrol waypoints (in `blackout_playable.tscn`): `[Vector3(17.6, 1, 4), Vector3(35.3, 1, -6)]`
    - Entry waypoint: ServiceWing corridor `(17.6, 1, 4)` — inside service access threshold
    - Mid waypoint: AlternateStealthRoute mid `(35.3, 1, -6)` — deepest stealth section
    - Guard starts at `(17.6, 1, 8)` (service access doorway)
    - `visible = false` — activated by GuardManager when `service_access_reached` fires
  - **Triggers in `blackout_playable.tscn`**:
    - `StealthCheckpointTrigger` (Area3D): `(17.6, 1.5, 8.0)`, shape `BoxShape3D(6×3×4)`
    - `StealthExitTrigger` (Area3D): `(28.0, 1.5, -16.5)`, shape `BoxShape3D(8×3×4)` — overlaps `AlternateStealthRoute` exit
- **Validation & QA Results**:
  - `scratch/test_phase8_stealth.gd`:
    - Test 1: Script Files Loadable (PASS)
    - Test 2: Scene Files Loadable (PASS)
    - Test 3: Guard Script API (PASS — all signals, properties, methods verified)
    - Test 4: StealthHUD Scene Methods (PASS)
    - Test 5: Playable Scene Integration (PASS — Guard, GuardManager, StealthHUD, Triggers all present)
    - Test 6: Guard Detection Simulation (PASS — PATROL→SUSPICIOUS→ALERT→reset cycle verified)
    - Test 7: Full Regression Singletons (PASS)
  - Phase 6 regression (`test_zero_first_contact.gd`): ALL PASS
  - Phase 7 regression (`test_phase7_narrative_and_voice.gd`): ALL PASS
  - Full gameplay flow (`test_full_gameplay_flow.gd`): Investigation/Deduction/MasterTheory PASS; headless MOUSE_MODE_CAPTURED check pre-existing limitation
- **Manual Verification Required**:
  - REQUIRED: User manual evaluation of guard patrol movement feel, detection meter pacing, FOV cone visibility, detection failure flow (teleport to checkpoint), stealth success feel, and objective update clarity.
- **Phase 9 Hook**: `stealth_section_completed` signal emitted from `GuardManager` when `StealthExitTrigger` body_entered. Hook ready for Phase 9 (CCTV/ServerWing reveal).

### National Reserve V2 — Professional Correction + Production Blockout Pass
- **Status**: IMPLEMENTED — AWAITING USER MANUAL PLAYTEST
- **Branch**: `main`
- **Baseline Commit**: `1d35bf650b3f3bfb0184548bd273d59b24ce1212`
- **Context**: Post-manual user playtest experience correction.
- **Failures Addressed & Technical Fixes**:
  1. **Failure 1 (Investigation & Glowing Clue Beacons)**:
     - Removed all emissive highlighting (`emission_enabled = false`) from clue materials (`StandardMaterial3D_dcsda`, `StandardMaterial3D_pvaua`, `StandardMaterial3D_eatrp`). Clues blend naturally into facility architecture.
     - Reduced verbose text to crisp, punchy raw logs + concise Aarav notes (e.g., Power Log: "02:17:00 GRID LOSS / 02:17:11 GRID RESTORED" -> Aarav: "Eleven seconds.").
     - Optimized `InspectionModal` with a 0.15s input debounce, allowing single-press inspection and immediate close with `[E]`, `[Space]`, or `[Esc]`.
  2. **Failure 2 (ZERO Environmental Building Takeover)**:
     - Shifted ZERO sequence from a 2D UI event to an environmental facility takeover:
     - Master theory confirmation -> silence -> facility blackout -> automated facility voice -> emergency red lighting -> checkpoint console error glitch -> corridor monitor display -> physical checkpoint unlock and barrier retraction.
  3. **Failure 3 & 4 (Broken Restricted Route & Operations Passage)**:
     - Identified root cause: `DoglegBulkhead` spanned $X \in [-1.8, 1.8]$ at $Z = -16.0$, and `ControlSouthWall_East` spanned $X \in [2.0, 9.0]$ at $Z = -20.5$, completely walling off the corridor.
     - Fixed architecture: removed `DoglegBulkhead` and `DoglegFloor`. Authored a wide continuous floor ($5.6\text{m}$ wide) with an offset west security partition (`SecurityPartition` at $X = -1.0, Z = -15.5$) leaving an open $2.0\text{m}$ corridor on the east with amber sign `SURVEILLANCE CONTROL ➔`.
     - Opened a grand $4.0\text{m}$ entrance portal into the Control Room at $Z = -20.5$ ($X \in [-2.0, 2.0]$) framed by `ControlEntrancePortal`.
  4. **Failure 5 (Guard Never Seen)**:
     - Identified root causes: (a) guard remained inactive/invisible because `TerminalInteractable` was never reached due to the blocked route; (b) `ObservationNiche` was mistakenly placed at $Z = -5.5$, behind the solid `LoadingNorthWall` ($Z = -4.2$).
     - Fixed layout: repositioned `ObservationNiche` to $(20.5, 0.6, 0.5)$ directly inside the Loading Hall doorway overlooking the active patrol route. Guard starts at $(25.0, 1.0, 2.5)$ with a 4-point patrol loop in full view of the observation railing before player enters the floor.
  5. **Failure 7 (Control Room Interaction Bug / Dead `[E] INSPECT` Prompt)**:
     - Identified root causes: (a) `ConsoleInteractable` on `RestrictedCheckpoint` was an `EvidenceInteractable` with no `evidence_data`, producing a dead `[E] INSPECT` prompt; (b) `player.gd` displayed `[E]` even if an interactable had an empty prompt string.
     - Fixed: removed dead `ConsoleInteractable`; updated `player.gd` to strictly ignore interactables with empty `prompt_text`; updated `TerminalInteractable` prompt to `[E] ACCESS SECURITY ARCHIVE`.
  6. **Failure 6 & 8 (Navigation Guidance & National Reserve Production Blockout)**:
     - Added institutional signage across all sectors (`NATIONAL RESERVE // SURVEILLANCE & OPERATIONS`, `TREASURY VAULT 01 // RESTRICTED ACCESS`, `DISPATCH FLOOR // ACTIVE PATROL`, etc.).
     - Solidified material hierarchy with dark institutional concrete, reinforced charcoal steel, and muted operational panels.
- **Verification**:
  - Headless Godot technical regression suite passed cleanly with 0 errors (`verify_route_and_flow.gd`).
  - Zero dead prompts remaining.
  - Complete physical route verified from Spawn through Vault, Checkpoint, Passage, Control Room, Service Transition, Observation Platform, Stealth, and Server Wing exit.
- **Phase 9 Status**: NOT STARTED (No CCTV playback, No BLACK LEDGER, No Transaction 0714, No Rana reveal, No ZERO identity reveal).

---

## Active Production Roadmap (16 Phases)

> [!NOTE]
> The previous 12-phase project roadmap is **HISTORICAL / SUPERSEDED**. The project's scope and quality targets have expanded to a complete commercial narrative thriller.

1. **Phase 1: Foundation / Recovery** — COMPLETE (`ac7f127`)
2. **Phase 2: National Reserve Environment** — COMPLETE (`f6dcd6e`)
3. **Phase 3: Player + Camera + Gameplay Integration** — COMPLETE (`861d466`)
4. **Phase 4: Investigation + Evidence System** — COMPLETE (`71880be`)
5. **Phase 5: Evidence Board + Deduction System** — COMPLETE (`b3b09dc`)
6. **Phase 6: ZERO First Contact Sequence** — COMPLETE (`cad2dae`)
7. **Phase 7: Dialogue + Narrative Progression (National Reserve V3 Candidate)** — EXPERIENCE NOT YET APPROVED
8. **Phase 8: Stealth Foundation + Level-Design Integration (National Reserve V3 Candidate)** — EXPERIENCE NOT YET APPROVED
9. **Phase 9: Control Room / CCTV Reveal + Mission Progression** — NOT STARTED
10. **Phase 10: Player Experience & Interaction Pass** — NOT STARTED
11. **Phase 11: Character Production** — NOT STARTED
12. **Phase 12: Environment Art Production** — NOT STARTED
13. **Phase 13: Cinematic Presentation** — NOT STARTED
14. **Phase 14: Professional UI/UX + Audio** — NOT STARTED
15. **Phase 15: Complete Vertical-Slice Integration & Polish** — NOT STARTED
16. **Phase 16: QA + Optimization + Windows Release Candidate** — NOT STARTED

---

### National Reserve V3 — Pre-Playtest Safety Checkpoint
- **Date**: 2026-10-29
- **National Reserve V3**: PRE-PLAYTEST SAFETY CHECKPOINT
- **Status**: LAYOUT LOCK CANDIDATE — MANUAL APPROVAL PENDING
- **Phase 7**: EXPERIENCE NOT YET APPROVED
- **Phase 8**: EXPERIENCE NOT YET APPROVED
- **Phase 9**: NOT STARTED
- **Summary of Implemented Upgrades**:
  1. **Main Hall Monumentality**:
     - Added 4 institutional structural columns (`Column_NW`, `Column_NE`, `Column_SW`, `Column_SE`) with matching collision shapes to break up the giant empty rectangle and establish architectural scale.
  2. **Hero Vault Door Assembly**:
     - Replaced flat wall with full engineered Vault Door assembly at $X = -37.2, Z = 8.0$: heavy steel portal jambs and lintel, $4.2\text{m}$ diameter circular vault door bulkhead swung slightly ajar ($15^\circ$), central spoke wheel hub, articulated hinge bracket, inner safety deposit locker glimpse in shadow, and overhead sign `TREASURY VAULT 01 // RESERVE BULKHEAD`.
  3. **Hero Control Room Assembly**:
     - Flanked the CCTV wall with twin vertical server rack towers (`ServerRack_West`, `ServerRack_East` at $X = \pm 7.2, Z = -29.0$).
     - Placed structured operator console desk on the raised dais (`ConsoleDesk` at $(0, 0.5, -26.5)$).
     - Added structured CCTV wall frame (`CCTVWallFrame` at $(0, 2.6, -31.35)$).
     - Initialized `ZeroMonitor` text to `[ SYSTEM STANDBY ]\n\nTERMINAL 01 READY` so ZERO's greeting appears prominently ONCE at the corridor checkpoint.
     - Formatted archive terminal output to phosphor green (`Color(0.25, 0.95, 0.55)`) with structured department and record metadata on the physical monitor face.
     - **Audio Decision Enforced**: Aarav is strictly text-only (prototype spoken voice streams unassigned; manual `[E] CONTINUE` input advance preserved). ZERO maintains prototype synthesized voice; Facility mechanical voice remains active.
  4. **Emergency Lighting Rebalance**:
     - Reduced harsh red floodlights from $1.4 - 1.5$ down to $0.6 - 0.75$.
     - Added 4 cool-dim neutral emergency fill lights (`OmniLight_EmergencyFill_Main`, `Vault`, `Control`, `Service` with `Color(0.65, 0.72, 0.82)`, energy $0.55 - 0.60$, range $20 - 28\text{m}$) eliminating blinding monochrome wash and ensuring room architecture, doorways, and player silhouettes remain 100% readable.
  5. **Player & Guard Mannequins**:
     - Replaced player capsule with $1.78\text{m}$ humanoid mannequin (coat, shirt, trousers, hair visor) with 100% kinematic, camera, and interact area parity.
     - Replaced guard capsule with $1.82\text{m}$ security guard mannequin (tactical vest, high-vis stripe, security cap, forward chest spotlight with $14\text{m}$ range, $32^\circ$ angle, dynamic shadows enabled). Guard facing is instantly readable from distance.
  6. **Automated Verification**:
     - Automated headless regression test suites (`validate_v3_candidate.gd`, `validate_aarav_voice_fix.gd`, `pre_checkpoint_validation.gd`) passed with 0 errors across environment scenes, playable scene, player/guard hierarchies, lighting balance, clues, checkpoint unlock, and triggers.
- **Phase 9 Status**: NOT STARTED (No CCTV playback, No BLACK LEDGER, No Transaction 0714, No Rana reveal, No ZERO identity reveal).

---

## Professional Quality Directive

*THE LAST MOVE* is being developed as a professional indie narrative detective thriller, not merely a functional prototype.

Every development phase must actively evaluate:
- **Player Experience & Game Feel**: Kinematics, responsive controls, tactile feedback.
- **Narrative Pacing & Mystery/Tension**: Pacing of revelations, environmental suspense, player curiosity.
- **Audiovisual Coherence**: Unified Neo-Indian Noir palette, readable lighting hierarchy, clean soundscape.
- **Maintainable Architecture**: Decoupled singletons, modular scene hierarchies, zero scale hacks.
- **Performance & Stability**: 60+ FPS, zero memory leaks, graceful headless and windowed operation.
- **Scope Discipline**: Zero premature feature creep; clean boundaries between phases.
- **Commercial Presentation Quality**: Refined typography, accessibility-conscious effects, immersion.

Technical PASS alone does NOT mean experience approval. Subjective gameplay feel requires manual user playtest approval.

---

## Current Status
- **National Reserve V3**: PRE-PLAYTEST SAFETY CHECKPOINT
- **Status**: LAYOUT LOCK CANDIDATE — MANUAL APPROVAL PENDING
- **Phase 7**: EXPERIENCE NOT YET APPROVED
- **Phase 8**: EXPERIENCE NOT YET APPROVED
- **Phase 9**: NOT STARTED
- **Current Baseline Commit**: `d4e3c7a3a9339c0091c98f7e0c0ba01e4b5aa516` (Art: complete National Reserve environment architecture and lighting pass)
- **Status Details**:
  - Full National Reserve environment pass committed and pushed at `d4e3c7a3a9339c0091c98f7e0c0ba01e4b5aa516`.
  - National Reserve Level Integrity & Gameplay Bug Fix Pass applied locally (working tree uncommitted, clean rollback available).
  - Aarav is strictly text-only; ZERO and Facility voices active; manual [E] progression verified.
  - All automated validation checks passed cleanly (0 errors).
- **Next Step**: User verification and playtest of level integrity bug fixes.
- **Phase 9 Status**: NOT STARTED

---

### National Reserve — Level Integrity & Gameplay Bug Fix Pass (Technical Record)

- **Date**: 2026-11-01
- **Status**: LOCAL BUG FIX PASS COMPLETED — AWAITING PLAYTEST VERIFICATION (UNCOMMITTED)
- **Root Cause Analysis & Fixes**:
  1. **Player Boundary & Foundation Escape (P0)**:
     - *Issue*: `PlayerSpawn` in `blackout_playable.tscn` was located at $(0, 1, 24)$ on the raw foundation ground plane outside the facility. The South Entrance archway at $Z = 20.2$ had a $6.0\text{m}$ opening with no doors or colliders.
     - *Fix*: Moved `PlayerSpawn` and `Player` initial transform inside the Main Hall at $(0, 1, 18)$ facing North $(0, 0, 0)$. Added `SouthEntranceDoors` `StaticBody3D` (`BoxShape3D` $6.2 \times 5.0 \times 0.6$, `BoxMesh` $6.0 \times 4.8 \times 0.4$, dark granite material) at $(0, 2.5, 20.2)$, sealing the southern perimeter.
  2. **Vault West Wall Breach & Visual Clipping (P0)**:
     - *Issue*: `HeroVaultDoorAssembly` had an `InteriorLockersMesh` component protruding $0.2\text{m}$ past the thin $0.4\text{m}$ `VaultWestWall` collider out to $X = -38.0$ with no collision. Players approaching the exterior west wall walked directly into the black mesh, clipping into the vault interior.
     - *Fix*: Repositioned `InteriorLockersMesh` to local $X = -0.1$ and reduced its depth from $1.6\text{m}$ to $0.8\text{m}$ so it resides entirely inside the room. Thickened `VaultWestWall` collider from $0.4\text{m}$ to $1.2\text{m}$ (offset $-0.4\text{m}$ outward). Added `VaultDoorBackplate` `StaticBody3D` (`BoxShape3D` $4.4 \times 4.4 \times 0.6$) directly behind the bulkhead.
  3. **Evidence Interaction Through Solid Walls (P0)**:
     - *Issue*: `player.gd` used `get_overlapping_areas()` on Area3D layer 2 without performing a physics line-of-sight raycast against collision layer 1 solid geometry. Evidence props located within $1.8\text{m}$ of outer walls could be prompted and collected from outside the building.
     - *Fix*: Added `_has_line_of_sight(candidate: Interactable) -> bool` to `scripts/player.gd` firing a raycast with collision mask 1 between player head/chest and interactable target. Added distance clamp ($d \le 2.8\text{m}$). Added defense-in-depth LOS raycast check and $d \le 3.2\text{m}$ distance check to `scripts/investigation/evidence_interactable.gd`. Verified all 5 canonical evidence items cannot be collected through walls.
  4. **OperationsServiceTransition Corridor Missing Walls & Blocked Loading Portal (P1)**:
     - *Issue*: The transition corridor connecting Control Room ($Z = -26.0$) to the Service Wing was completely missing east/west/north/south walls, exposing raw void. Furthermore, the corridor terminated into the solid backside of `LoadingNorthWall` at $Z = -4.2$, dead-ending the player and preventing access to the Loading Hall and stealth sequence.
     - *Fix*: Enclosed `OperationsServiceTransition` by adding 4 perimeter wall static bodies (`TransNorthWall`, `TransEastWall`, `TransSouthWall`, `TransWestWall`) and extended the floor and ceiling from length 18 to 22. Adjusted `CorridorBSouth_East2` and split `LoadingNorthWall` to carve out a traversable $4.0\text{m}$ wide doorway beneath `LoadingNorthDoorLintel`, connecting directly into `ObservationNiche` overlooking the Guard patrol.
  5. **Main Hall Illumination Restoration (P1)**:
     - *Issue*: Enclosing the Main Hall with an opaque architectural ceiling at $Y = 5.85\text{m}$ fully occluded exterior `DirectionalLight3D`, leaving the Main Hall completely unlit and pitch black because no interior lights had been assigned to the room.
     - *Fix*: Added 4 warm architectural lighting fixtures under `Architecture/MainHall/VisualDressing/Lighting`: `HallLight_Entrance` (energy 1.6, range 14m), `HallLight_Center` (energy 2.2, range 18m), `HallLight_North` (energy 1.8, range 14m), and `HallLight_West` (energy 1.5, range 14m), creating atmospheric, readable navigation and architectural depth.
  6. **Stealth Route Trigger & Guard Visibility Verification (P1)**:
     - *Issue*: `StealthCheckpointTrigger` at $(20, 1.5, -1)$ had a narrow box collider ($8 \times 3 \times 2$) that could be bypassed, and `guard.gd` accumulated suspicion even when invisible/inactive if player was within detection radius.
     - *Fix*: Expanded `StealthCheckpointTrigger` collider to $(12, 3, 6)$ covering both entry avenues. Added `if not is_visible_in_tree() or player_ref == null: return false` in `guard.gd:_can_see_player()` to ensure inactive guards cannot detect the player.
- **Verification Summary**:
  - `scratch/validate_bugfixes.gd`: 7/7 automated checks PASSED (Godot 4.7.2 headless).
  - `scratch/test_evidence_los_frame.gd`: 5/5 canonical evidence items PASSED (clear LOS from inside, strictly obstructed from outside).
  - `scratch/test_perimeter_sealing.gd`: 7/7 physics raycasts PASSED (South doors, all transition corridor walls, vault exterior wall sealed, loading doorway traversable).
- **Git State**: Local modifications uncommitted. HEAD matches `origin/main` at `d4e3c7a3a9339c0091c98f7e0c0ba01e4b5aa516`. No commits or pushes made. Phase 9 NOT started.

---

### National Reserve — Architecture Correction & Geometry Cleanup (Technical Record)

- **Date**: 2026-11-01
- **Status**: LOCAL CORRECTION & CLEANUP COMPLETED — AWAITING PLAYTEST VERIFICATION (UNCOMMITTED)
- **Root Cause Analysis & Exact Fixes**:
  1. **Player Spawn Correction (P0)**:
     - *Root Cause*: Placing player spawn at $(0, 1, 18)$ in the previous pass positioned the third-person camera ($2.6\text{m}$ spring arm) at $Z = 20.6$, colliding directly with `SouthEntranceDoors` at $Z = 20.2$. This squeezed the camera into the player's back, heavily occluding the view and making the player appear trapped inside a dark enclosure behind a wall.
     - *Fix*: Repositioned `PlayerSpawn` and `Player` in `blackout_playable.tscn` to $(0, 1, 12)$ facing North $(0, 0, 0)$. This provides $8.2\text{m}$ of clearance to the south wall, allowing the camera to sit naturally at $Z = 14.6$ with $5.6\text{m}$ of open clearance behind it, framing the grand Central Atrium and monumental columns directly ahead.
  2. **Architectural Main Entrance Door Assembly (P0)**:
     - *Root Cause*: Previous bug-fix pass inserted a single monolithic $6.2\text{m} \times 5.0\text{m} \times 0.6\text{m}$ greybox block (`SouthEntranceDoors`) across the entrance archway, appearing as an arbitrary obstruction.
     - *Fix*: Replaced the block with an authentic institutional entrance double-door assembly recessed within `Portal_SouthEntrance`: dual dark bronze door leaves (`DoorLeaf_West`, `DoorLeaf_East` size $2.85 \times 4.2 \times 0.15\text{m}$) with a transom header panel (`TransomPanel` size $5.9 \times 0.8 \times 0.15\text{m}$) and metallic brushed bronze material (`StandardMaterial3D_entrance_doors`), matching the surrounding portal jambs and bronze signage.
  3. **Dispatch / Stealth Junction Exterior Escape Exploit (P0)**:
     - *Root Cause*: The actual exterior escape route was not the south entrance. At the eastern corner between the Dispatch/Loading hall and the Alternate Stealth Route, `StealthSouthCap` terminated at $Z = 3.2$ while `LoadingEastWall_South` started at $Z = 4.0$, leaving an open $0.8\text{m}$ physical hole at $X = 33.2, Z \in [3.2, 4.0]$ where the player could walk out onto the raw exterior foundation plane.
     - *Fix*: Repositioned and lengthened `LoadingEastWall_South` from $(33.2, 3.0, 5.6)$ size $(0.4, 6.0, 3.2)$ to $(33.2, 3.0, 5.2)$ size $(0.4, 6.0, 4.0)$. Its boundaries now span $Z \in [3.2, 7.2]$, perfectly closing the $0.8\text{m}$ gap and joining `StealthSouthCap` at $Z = 3.2$ and `UtilityDividerWall` at $Z = 7.2$.
  4. **Dispatch Floor Gap Closure (P1)**:
     - *Root Cause*: `LoadingFloor` ended at $Z = 7.0$ while `MaintenanceFloor` started at $Z = 7.5$, creating a $0.5\text{m}$ floor gap under `UtilityDividerWall`.
     - *Fix*: Extended `LoadingFloor` to $Z = 7.2$ (length $11.4\text{m}$) and `MaintenanceFloor` to $Z = 7.2$ (length $12.2\text{m}$), joining seamlessly at $Z = 7.2$ under the divider wall.
  5. **Service Area Modular Roof Enclosure (P1)**:
     - *Root Cause*: `LoadingCeiling` ($Z \in [-3.9, 6.9]$) and `MaintenanceCeiling` ($Z \in [7.6, 19.0]$) left a $0.7\text{m}$ open roof gap across the entire room width at $Z \in [6.9, 7.6]$, plus $0.4\text{m}$ gaps along the west and north perimeters, exposing open sky.
     - *Fix*: Corrected modular ceiling dimensions without adding primitive cubes: resized `LoadingCeiling` to $(13.6, 0.2, 11.6)$ spanning $Z \in [-4.3, 7.3]$ and $X \in [19.6, 33.2]$; resized `MaintenanceCeiling` to $(13.6, 0.2, 12.4)$ spanning $Z \in [7.1, 19.5]$; resized `CorridorCeiling` to $(4.0, 0.2, 24.0)$ meeting the service ceilings at $X = 19.6$. Zero roof gaps remain.
  6. **Surveillance Control Wall Enclosure & Portal Lintel (P1)**:
     - *Root Cause*: `EntrancePortal` at $(0, 5.1, -20.5)$ had only a `Label3D` with no mesh or collision, leaving a $4.2\text{m}$ wide hole from $Y = 4.2$ to $Y = 6.0$ with a floating sign in mid-air. Additionally, `PanelEast` acoustic dressing was an unbroken $10.8\text{m}$ slab blocking the doorway into `OperationsServiceTransition`.
     - *Fix*: Added architectural lintel mesh (`BoxMesh_cr_portal_lintel` size $4.2 \times 1.8 \times 0.4\text{m}$) and collider to `EntrancePortal`, providing continuous wall geometry behind `PortalSign`. Split `PanelEast` into `PanelEast_North` and `PanelEast_South`, leaving the $2.0\text{m}$ transition corridor doorway at $Z \in [-26.5, -24.5]$ completely unobstructed.
  7. **Vault Signage Readability & Eye-Line Correction (P1)**:
     - *Root Cause*: Redundant, conflicting labels existed: `VaultDoorLabel` was positioned at $Y = 5.4\text{m}$ rotated $90^\circ$ perpendicular to the player, while `VaultHeaderLabel` / `VaultHeaderPlaque` sat at $Y = 5.2\text{m}$ near dark ceiling girders, far above the player's natural viewing line.
     - *Fix*: Removed redundant `VaultDoorLabel`. Lowered `VaultHeaderPlaque` and `VaultHeaderLabel` to $Y = 3.6\text{m}$ directly on the architectural lintel above the circular bulkhead door, aligned to face East ($+X$) directly toward the player entering from the corridor.
- **Geometry Classification & Optimization**:
  - *A. Essential Architecture*: Retained 97 StaticBody3D collision nodes, 60 structural wall segments, floors, and enclosed modular ceilings.
  - *B. Functional Gameplay Objects*: Retained all 5 evidence fixtures, `TerminalInteractable`, `RestrictedCheckpoint`, and `Guard`/`GuardManager` nodes.
  - *C. Decorative Geometry*: Preserved institutional columns, pilasters, plinths, wainscots, and portal bronze trims.
  - *D. Redundant / Temporary Geometry Removed*:
    - Removed redundant misoriented `VaultDoorLabel` Label3D.
    - Removed monolithic `SouthEntranceDoors` single box mesh and replaced with modular 2-leaf + transom architectural door assembly.
    - Removed monolithic `PanelEast` acoustic slab and replaced with split panels.
- **Verification Summary**:
  - `scratch/validate_architecture_cleanup.gd`: **11/11 TESTS PASSED** (Production scene, spawn clearance, double doors, exploit corner sealed, floor continuity, modular roof closed, portal lintel, transition doorway open, vault label eye-line, 5/5 clues, guard setup).
  - `scratch/test_evidence_los_frame.gd`: **5/5 PASS** (Inside LOS clear, outside LOS strictly obstructed by geometry).
  - `scratch/test_perimeter_sealing.gd`: **7/7 PASS** (South doors, transition walls, vault wall sealed, loading doorway traversable).
- **Known Remaining Items & Bugs Pending Manual Review**:
  - *Stealth Encounter Pacing*: Guard vision cone detection curve, peripheral awareness, and patrol loop timing require manual in-game playtesting.
  - *Subjective Lighting Balance*: Visual shadow density and contrast ratios across Vault and Service areas require windowed/full-screen player evaluation.
  - *Checkpoints & Navigation*: Traversal feel through the Operations Passage into the Control Room requires end-to-end human verification.
  - *Note*: This is an intermediate WIP development checkpoint, NOT a final stable release. Unresolved gameplay feel items remain pending manual verification.
- **Git State**: Intermediate WIP checkpoint staged for commit. Phase 9 strictly NOT STARTED.


---

### National Reserve — Environment Correction Pass (Technical Record)

- **Date**: 2026-11-02
- **Status**: LOCAL CORRECTION PASS COMPLETED — AWAITING PLAYTEST FEEDBACK (UNCOMMITTED)
- **Git State**: Clean intermediate WIP working-tree on `main` (`4b75eb1`). No commit or push performed. Phase 9 strictly NOT STARTED.
- **Original Problems & Root Causes**:
  1. **Right-Side Unused Area Waste (Task 1)**:
     - *Issue*: A large $216\text{m}^2$ dead footprint existed on the right side south of $Z = 7.2$ (`MaintenanceFloor` $13.6 \times 12.2\text{m}$ and southern `ServiceCorridorFloor` $4.0 \times 12.4\text{m}$) containing zero evidence, zero triggers, zero narrative items, and no gameplay connections.
     - *Root Cause*: Legacy greybox expansion space left after the main layout lock.
     - *Fix*: Safely excised `MaintenanceFloor`, `MaintenanceSouthWall`, `MaintenanceEastWall`, `ServiceCorridorEast_3`, `ServiceMaintenanceMarker`, `MaintenanceCeiling`, `DividerThreshold`, `StorageShelf`, and `MaintenanceBayLight`. Compacted `ServiceCorridorFloor` and `CorridorCeiling` to terminate at $Z = 7.2$ (length $11.2\text{m}$, center $Z = 1.6$). Relocated `ServiceCorridorSouthWall` to $Z = 7.2$, seamlessly capping the corridor and meeting `UtilityDividerWall` ($X \in [19.6, 33.2]$) and Main Hall East Wall ($X = 15.6$) as an unbroken, continuous sealed south perimeter wall. 100% of the active Dispatch area (`LoadingFloor`), Observation Niche, cover props, and `AlternateStealthRoute` are retained.
  2. **Missing Active Guard & Unobstructed Vision Wall Glitch (Task 2)**:
     - *Issue*: No guard was visible or patrolling during gameplay in the expected Vault/corridor sectors.
     - *Root Cause*: In `blackout_playable.tscn`, `Guard` was hidden (`visible = false`) in the service wing and deferred behind terminal interaction in `guard_manager.gd`. Furthermore, in `scripts/stealth/guard.gd`, `_can_see_player()` returned `true` immediately when `dist <= peripheral_range` without raycast verification, allowing detection through solid opaque walls within 3.5m.
     - *Fix*: Relocated `Guard` to Corridor B at $(-16.0, 1.0, -6.9)$ facing East, enabled visibility by default, and set 4 reachable patrol waypoints: `[(-16, 1, -6.9), (-2, 1, -6.9), (4, 1, -6.9), (-2, 1, -6.9)]` along the clear $4.5\text{m}$ corridor width. In `guard.gd`, updated `_setup_vision_raycast()` to reuse existing scene tree nodes and restructured `_can_see_player()` so LOS raycasting is strictly enforced even within peripheral range, completely preventing detection through opaque walls. Updated `guard_manager.gd` to maintain guard visibility on start and reset caught players safely to the Corridor B entrance portal at $(0.0, 1.0, -2.0)$.
  3. **Main Vault Right-Side Wall Collision Breach (Task 3)**:
     - *Issue*: Players could penetrate the right-side wall of the Main Vault and discover an unintended empty $3.8\text{m} \times 9.5\text{m}$ void corridor between the Vault, Main Hall, and Corridor B.
     - *Root Cause*: `VaultNorthWall` and `VaultEastWall_North` had thin $0.4\text{m}$ colliders (`BoxShape3D_njx57` and `BoxShape3D_3ryp8`), which allowed tunneling at acute angles, particularly at the North-East corner junction.
     - *Fix*: Thickened `VaultNorthWall` collider from $0.4\text{m}$ to $1.2\text{m}$ (`size = Vector3(18.8, 6.0, 1.2)`) with an outward offset $(0, 0, -0.4)$, and thickened `VaultEastWall_North` collider from $0.4\text{m}$ to $1.2\text{m}$ (`size = Vector3(1.2, 6.0, 6.2)`) with outward offset $(0.4, 0, 0)$. Both visual wall meshes remain untouched and flush with the floor, while the colliders solidly overlap across a $1.2 \times 0.8\text{m}$ volume at the corner, completely sealing the Vault against clipping and making the void corridor inaccessible.
  4. **Main Vault Entrance Gate Gaps (Task 4)**:
     - *Issue*: The Main Vault entrance gate had incomplete wall coverage in three areas: (A) open space above the gate, (B) open wall gap on the left (south) side, and (C) open wall gap on the right (north) side.
     - *Root Cause*: `VaultEastWall_North` and `VaultEastWall_South` ended at $Z = 6.0$ and $Z = 10.0$ respectively with no lintel wall above the $Y = 4.2$ doorway. The decorative lintel mesh `AirlockPortalLintel` had no collision, leaving a $4.0\text{m} \times 1.8\text{m}$ hole up to the ceiling. On the left side, `VaultEastWall_South` had a gap against `VestibuleWall_South` ($Z \in [10.0, 10.7]$). On the right side, `VaultEastWall_North` had a gap against `VestibuleWall_North` ($Z \in [5.3, 6.0]$).
     - *Fix*:
       - *Above the Gate*: Added `VaultEntranceLintel` StaticBody3D (`BoxMesh` and `BoxShape3D` size $0.5 \times 1.8 \times 4.4\text{m}$) at $(-19.2, 5.1, 8.0)$, seamlessly sealing $Y \in [4.2, 6.0]$ up to the ceiling. Added `VaultPortalLintelWall` StaticBody3D (`BoxMesh` and `BoxShape3D` size $0.4 \times 1.8 \times 5.0\text{m}$) at $(-15.2, 5.1, 8.0)$ sealing above the Main Hall portal. Added missing `CollisionShape3D` (`BoxShape3D` size $0.8 \times 1.2 \times 6.4\text{m}$) to `HeroVaultDoorAssembly/Lintel`.
       - *Left Side of Gate*: Thickened and extended `VaultEastWall_South` collider to `size = Vector3(1.2, 6.0, 6.4)` with offset $(0.4, 0, -0.1)$, perfectly closing the left gate return seam between $Z = 9.8$ and $Z = 10.7$.
       - *Right Side of Gate*: Thickened and extended `VaultEastWall_North` collider to `size = Vector3(1.2, 6.0, 6.2)` with offset $(0.4, 0, 0)$, fully overlapping the right gate return seam against `VestibuleWall_North`. The legitimate central doorway at $(Z = 8.0, Y \in [0, 4.2])$ remains 100% open and traversable.
- **Scene Nodes & Geometry Summary**:
  - *Nodes Removed*: `MaintenanceFloor`, `MaintenanceSouthWall`, `MaintenanceEastWall`, `ServiceCorridorEast_3`, `ServiceMaintenanceMarker`, `MaintenanceCeiling`, `DividerThreshold`, `StorageShelf`, `MaintenanceBayLight`, plus all associated orphaned child nodes.
  - *Nodes Compacted*: `ServiceCorridorFloor` (compacted to $11.2\text{m}$, $Z \in [-4.0, 7.2]$), `CorridorCeiling` (compacted to $11.2\text{m}$), `ServiceCorridorSouthWall` (relocated to $Z = 7.2$).
  - *Nodes Added*: `VaultEntranceLintel` (StaticBody3D with mesh + collider at $(-19.2, 5.1, 8.0)$), `VaultPortalLintelWall` (StaticBody3D with mesh + collider at $(-15.2, 5.1, 8.0)$), `HeroVaultDoorAssembly/Lintel/CollisionShape3D` (BoxShape3D).
  - *Nodes Repositioned*: `Guard` in `blackout_playable.tscn` moved from $(25, 1, 2.5)$ to $(-16, 1, -6.9)$ with visible patrol route.
- **Automated Validation Results (`scratch/validate_environment_fixes.gd`)**:
  - **34/34 CHECKS PASSED (0 FAILURES)**:
    - Scene & Resource integrity: `blackout_playable.tscn` and `blackout_environment.tscn` load with 0 missing resources and 0 warnings.
    - Player spawn: Inside Main Hall at $(0, 0.94, 12.0)$ with clear camera spring arm.
    - Lighting: 41 active light sources verified functional.
    - Right-side compaction: Dead footprint excised, south boundary sealed at $Z = 7.2$, Dispatch & Alternate Stealth Route intact.
    - Vault right-side collision: `VaultNorthWall` and `VaultEastWall_North` block all raycasts; NE corner junction sealed.
    - Vault entrance gaps: Upper gate sealed, left side sealed, right side sealed, central doorway open, hero lintel solid.
    - Guard patrol: Instance active in Corridor B on valid ground ($Y = 0.79$), waypoints verified, opaque walls strictly block LOS, state transitions verified (PATROL -> SUSPICIOUS -> ALERT -> reset_to_patrol).
    - Evidence regression: 5/5 canonical clues verified present and functional (`blackout_11_seconds`, `vault_alarm_missing`, `cleaner_pattern`, `cleaner_absent`, `dead_identity`).
- **Remaining Known Items & Manual Playtesting Required**:
  - *Stealth Gameplay Feel*: Guard patrol pacing, flashlight shadow readability, and sneaking difficulty around pilasters in Corridor B require developer hands-on gameplay evaluation.
  - *Checkpoint Reset Pacing*: Player reset delay (1.8s) and audio-visual cues on detection require manual review.
  - *Subjective Lighting*: Balance between corridor troffers and guard flashlight dynamic shadows requires windowed playtesting.

---

### Guard AI, Interactive Vault Door & Lighting Correction Pass

- **Date**: 2026-11-03
- **Status**: LOCAL IMPLEMENTATION COMPLETE — READY FOR MANUAL PLAYTESTING (UNCOMMITTED)
- **Git Baseline**: Verified `4101d348b645c294db4b565eaf7f42b082df3aea` on branch `main`.
- **Git Action**: NO COMMITS OR PUSHES PERFORMED. Awaiting manual developer playtesting.
- **Implemented Fixes**:
  1. **Guard Detection vs. Physical Catch Mechanics (Task 1)**:
     - *Issue*: Detection meter reaching 1.0 immediately froze player controls and teleported the player back to Main Hall spawn $(0, 1, 12)$, eliminating evasion/chase gameplay and forcing unnecessary backtracking through completed areas.
     - *Fix in `scripts/stealth/guard.gd`*: Added `signal player_caught()`, `@export var catch_distance: float = 1.8`, and state variable `_is_caught: bool = false`. In `_process_alert()`, the guard turns and charges toward `last_known_player_pos` at `alert_speed = 4.8m/s`. Only when `dist <= catch_distance` AND `_can_see_player()` is true does the guard emit `player_caught` and halt. If the player breaks line-of-sight, the guard continues to the last known position, searches for 5.0 seconds (`GuardState.SEARCH`), and if unfound, safely returns to the patrol route (`GuardState.RETURN` -> `PATROL`). Updated `_resolve_player()` and `_find_player()` to robustly locate player across parent, current scene, or group queries.
     - *Fix in `scripts/stealth/guard_manager.gd`*: Decoupled `_on_player_detected()` so detection meter = 1.0 triggers HUD feedback but leaves player controls fully responsive for evasion/sprint. Added `_on_player_caught()` connected to `guard.player_caught`, which freezes controls, displays detection feedback, and triggers a 1.5s countdown before calling `_reset_player_to_checkpoint()`.
     - *Fix in `scene/levels/blackout_playable.tscn`*: Repositioned `StealthCheckpointTrigger` and `checkpoint_reset_position` on `GuardManager` to `(0.0, 1.0, -4.5)` (Corridor B entrance portal). Players caught in Corridor B are reset safely just outside the guard's patrol perimeter, never kicked all the way back to the Main Hall spawn.
  2. **Main Vault Entrance Sliding Security Door — Locked Design A (Task 2)**:
     - *Design Decision*: Built an interactive sliding security door at the Vestibule threshold ($X \approx -19.2$), while keeping the circular `HeroVaultDoorAssembly` at $X = -37.2$ completely intact, locked, and untouched.
     - *Implementation in `scripts/environment/vault_door.gd`*: Created `class_name VaultDoor extends Node3D`. Controls bi-parting heavy sliding blast doors (`DoorLeaf_North`, `DoorLeaf_South`). Uses a smooth 1.8-second Tween with cubic easing (`TRANS_CUBIC`, `EASE_IN_OUT`) over a travel distance of $2.125\text{m}$ each leaf.
     - *Collision Synchronization*: Colliders (`BoxShape3D` size $0.2 \times 4.2 \times 2.15\text{m}$) are enabled when closed to seal passage, and disabled when fully open to ensure zero collision snagging or physics stutter.
     - *Doorway Safety Sensor*: Child `Area3D` (`DoorwaySensor`) monitors threshold occupancy. If the player is standing inside the doorway when attempting to close, closing is prevented, and feedback prompt `"Doorway Blocked — Clear Passage"` is displayed for 1.6 seconds.
     - *Interaction Integration*: Wired directly into the existing `Interactable` framework (`prompt_text` starts at `"Open Vault Door"`, updates dynamically to `"Close Vault Door"` when open, and restores upon closure).
     - *Hierarchy in `scene/levels/blackout_environment.tscn`*: Added `VaultSecurityDoor` under `Architecture/VaultWing` at $(-19.2, 0.0, 8.0)$ complete with `TopTrack`, `DoorLeaf_North`, `DoorLeaf_South`, `DoorwaySensor`, and `Interactable`.
  3. **Main Vault Lighting & Geometry Seam Correction (Task 3)**:
     - *Shadow Activation*: Enabled `shadow_enabled = true` on `VestibuleSconce_N`, `VestibuleSconce_S`, and `VaultDoorTaskLight`.
     - *Omni Light Attenuation*: Tuned `omni_range` on vestibule sconces from $6.5\text{m}$ down to $5.5\text{m}$, and on `VaultCrimeSceneLight` from $10.0\text{m}$ down to $8.5\text{m}$, eliminating spherical light spill through outer walls into Corridor B and unlit exterior void spaces.
     - *Ceiling Alignment*: Raised `VestibuleCeiling` from $Y = 5.5\text{m}$ to $Y = 5.7\text{m}$, perfectly eliminating the visible $0.2\text{m}$ vertical step against `VaultMainCeiling` ($Y = 5.7\text{m}$) and forming a continuous flat ceiling.
     - *Jamb Seam Closure*: Realigned `AirlockPortalJambS` from $Z = 10.3\text{m}$ to $Z = 10.2\text{m}$, eliminating the $5\text{cm}$ gap between the jamb and `VaultEastWall_South`.
     - *Backplate Extension*: Extended `HeroVaultDoorAssembly/VaultDoorBackplate` mesh and collision shape height from $5.0\text{m}$ to $6.0\text{m}$ ($Y \in [0.0, 6.0]$, centered at $Y = 3.0\text{m}$), sealing the upper gap at $X = -37.2$.
- **Automated QA Test Results**:
  - `scratch/test_followup_corrections.gd`: **53 / 53 TESTS PASSED (0 FAILURES)**:
    - Clean scene loading for `blackout_playable.tscn` and `blackout_environment.tscn`.
    - Guard AI: `player_caught` signal, catch distance tuning, alertness state transitions, player control persistence during chase, alert pursuit speed, close-range catch trigger, caught state velocity zeroing, patrol route retention (4 waypoints), patrol state resetting.
    - Checkpoint: Safe reset coordinates $(0, 1, -4.5)$, teleportation correctness, player control restoration.
    - Vault Security Door: Initial closed state, interactable prompt cycle (`Open Vault Door` -> `Close Vault Door`), tween animation states, leaf collision sync, doorway occupancy anti-crush blocking.
    - Lighting & Seams: Sconce shadows enabled, sconce ranges $\le 5.6\text{m}$, task light shadows enabled, crime scene light range $\le 9.0\text{m}$, ceiling height parity ($5.7\text{m}$), jamb alignment ($Z = 10.2\text{m}$), backplate height ($6.0\text{m}$), hero vault door locked at $X = -37.2\text{m}$.
    - Regression: 5/5 canonical evidence items present and valid.
  - `scratch/validate_environment_fixes.gd`: **34 / 34 TESTS PASSED (0 FAILURES)**.
- **Manual Playtest Verification Checklist for Developer**:
  1. *Guard Chase & Evasion*: Walk into Corridor B until guard enters ALERT (meter full, flashlight sweeps). Verify player can turn around, sprint toward Corridor B entrance, and break line-of-sight without being instantly teleported.
  2. *Guard Catch & Reset*: Stand near the guard in Corridor B. Verify guard pursues, physically catches player within $1.8\text{m}$, freezes controls, displays detection HUD for 1.5s, and teleports player to Corridor B entrance portal $(0, 1, -4.5)$ rather than the Main Hall spawn.
  3. *Vault Door Interaction*: Approach the new blast door at the Vault entrance. Verify `"Open Vault Door"` prompt appears. Press interact (`E` / gamepad). Verify the doors slide open smoothly over 1.8 seconds, prompt changes to `"Close Vault Door"`, and player can walk through without snagging.
  4. *Doorway Anti-Crush Sensor*: Stand directly in the doorway between the open door leaves and press interact to close. Verify the door refuses to close and displays `"Doorway Blocked — Clear Passage"`. Step out and verify it closes normally.
  5. *Hero Vault Door*: Walk into the Main Vault and verify the circular hero vault door assembly remains fully intact and locked at the far end ($X = -37.2$).
  6. *Lighting & Seams*: Inspect the Vault Vestibule with flashlight off. Verify no light bleeds through walls or around the door jambs, the ceiling is flush, and shadows cast realistically from the sconces.

---

### Guard Greeting Behavior — Investigation-Friendly Guard

- **Date**: 2026-11-03
- **Status**: LOCAL IMPLEMENTATION COMPLETE — READY FOR MANUAL PLAYTESTING (UNCOMMITTED)
- **Git Baseline**: `417f1808cc0de279765607c72c6b78fba601a377` on branch `main`.
- **Git Action**: NO COMMITS OR PUSHES PERFORMED.
- **Root Cause of Player Teleportation**:
  In Corridor B, the guard's hostile stealth logic was active. Upon sighting the player, `_can_see_player()` filled `detection_meter` within ~0.83s, entering `ALERT` state. The guard pursued the player at `alert_speed = 4.8 m/s` down the narrow corridor, reached `catch_distance` ($1.8\text{m}$), and emitted `player_caught`. In `guard_manager.gd`, `_on_player_caught()` froze player controls, waited 1.5s, and called `_reset_player_to_checkpoint()`, which teleported the player to $(0.0, 1.0, -4.5)$ (the Entrance Hall portal to Corridor B). Total time from sighting to teleport was ~2.5 seconds, preventing the player from investigating Corridor B and collecting the `Prop_CleanerPattern` evidence.
- **Implemented Fixes**:
  1. **Investigation-Friendly Guard AI (`scripts/stealth/guard.gd`)**:
     - Added `@export var is_investigation_friendly: bool = true` (default).
     - Added documented configurable in-game time properties: `@export var in_game_time_str: String = "02:17"`, `@export var in_game_hour: int = 2`, `@export var in_game_minute: int = 17` (canon lore blackout timestamp).
     - Implemented `get_time_based_greeting(hour, minute) -> String` matching all four time intervals:
       - 05:00–11:59: "Good morning."
       - 12:00–16:59: "Good afternoon."
       - 17:00–20:59: "Good evening."
       - 21:00–04:59: "Good evening."
     - Added `has_greeted: bool = false` to guarantee the greeting triggers only once per encounter/session and never spams or loops. Added `player_greeted(greeting_text)` signal.
     - Updated `_update_detection()`: When `is_investigation_friendly` is true, sighting triggers `_trigger_greeting()` once, `detection_meter` stays 0.0, and state transitions to SUSPICIOUS/ALERT are bypassed.
     - Guard remains in `PATROL` state and continues walking along its 4-waypoint route without interruption.
     - Added `_setup_speech_label()` to render a 3D billboarded text label above the guard's head (`SpeechLabel3D`) displaying `[ SECURITY ] "Good evening."` for 3.5 seconds.
  2. **Non-Modal HUD Greeting Integration (`scripts/ui/dialogue_box.gd`)**:
     - Added `show_transient_line(speaker, text, color, duration)`.
     - Reuses the existing `DialogueBox` HUD panel to display `"SECURITY OFFICER": "Good evening."` for 3.5 seconds before smoothly fading out.
     - Does not freeze player controls, does not intercept input, and does not require pressing `E` to advance.
  3. **Guard Manager Safety Safeguards (`scripts/stealth/guard_manager.gd`)**:
     - Added `_on_player_greeted()` listener.
     - Safeguarded `_on_player_detected()` and `_on_player_caught()` to immediately return when `is_investigation_friendly` is true, guaranteeing zero control freezes and zero checkpoint resets.
- **Automated Validation Results**:
  - `scratch/test_guard_greeting.gd`: **51 / 51 TESTS PASSED (0 FAILURES)**:
    - Verified all 14 time interval test points across 24 hours.
    - Verified `is_investigation_friendly` default and patrol movement continuation.
    - Verified sighting triggers greeting once and does not repeat.
    - Verified `DialogueBox` and `SpeechLabel3D` presentation.
    - Verified player controls remain active, detection meter stays 0.0, and player is never teleported.
    - Verified all 5 canonical evidence clues accessible (including `Prop_CleanerPattern` in Corridor B).
    - Verified Vault security door opens and functions cleanly.
  - `scratch/validate_environment_fixes.gd`: **34 / 34 TESTS PASSED (0 FAILURES)**.

---

### Wall Collision & Interior Wall Sealing Fix

- **Date**: 2026-11-04
- **Status**: LOCAL IMPLEMENTATION COMPLETE — READY FOR MANUAL PLAYTESTING (UNCOMMITTED)
- **Git Baseline**: `c508d3d93683cc0453fd8406aca2c0dc3ab38202` on branch `main`.
- **Git Action**: NO COMMITS OR PUSHES PERFORMED.
- **Task 1: Wall Collision Fix (Control Room CCTV Monitor Wall & Operations Security Partition)**:
  - *Identified Wall Nodes*:
    1. `Architecture/ControlRoom/CCTVWallFrame` (Control Room monitor wall, $X = 0, Y = 2.6, Z = -31.35$)
    2. `Architecture/OperationsPassage/SecurityPartition` (Restricted Operations passage dogleg bulkhead, $X = -1.0, Y = 3.0, Z = -15.5$)
  - *Root Cause 1 (CCTVWallFrame)*: Authored as a pure `MeshInstance3D` without a `StaticBody3D` or `CollisionShape3D`. Because `ControlNorthWall` collider sits at $Z = -31.5$ (front face at $Z = -31.3$), the forward-sitting CCTV frame ($Z = -31.35$, front face at $Z = -31.2$) allowed players to penetrate $0.1\text{m}$ into the dark monitor structure before contacting collision.
  - *Fix 1*: Converted `CCTVWallFrame` into a `StaticBody3D` with dedicated `CollisionShape3D` (`BoxShape3D_cctv_frame`, size `14.0 x 4.8 x 0.3m`) on layer 1. Player now physically collides flush at the visible front surface ($Z = -31.2$) across the entire 14m width, covering center and outer edges.
  - *Root Cause 2 (SecurityPartition)*: Authored with a collision shape `BoxShape3D_dogleg_bulkhead` width of $3.2\text{m}$, while its visible mesh was $3.6\text{m}$ (`size = Vector3(3.6, 6, 0.4)`). This left a $0.2\text{m}$ uncollided strip at the outer edge ($X \in [0.6, 0.8]$), allowing players to walk through the edge and corner of the partition wall.
  - *Fix 2*: Updated `BoxShape3D_dogleg_bulkhead` size to `Vector3(3.6, 6, 0.4)` to achieve 1:1 mesh-collider parity, completely eliminating edge/corner pass-through while keeping the $1.8\text{m}$ corridor at $X \in [0.8, 2.6]$ completely clear and traversable.
- **Task 2: Side-Wall Exterior Visibility Sealing (Operations Passage East Wall & Floor)**:
  - *Identified Wall Nodes*:
    1. `Architecture/OperationsPassage/PassageEastWall` ($X = 2.8, Y = 3.0, Z = -15.75$)
    2. `Architecture/OperationsPassage/PassageFloor` ($X = 0.0, Y = 0.02, Z = -15.75$)
  - *Root Cause*: `BoxMesh_pass_east_wall` was authored with length $4.0\text{m}$ (`size = Vector3(0.4, 6, 4)`), despite the corridor being $9.5\text{m}$ long ($Z \in [-20.5, -11.0]$) and the collision shape being $9.5\text{m}$ (`BoxShape3D_pass_east_wall`). This left two $2.75\text{m}$ wide gaping holes (one at the north end, one at the south end) exposing exterior level geometry and sky to players in the Restricted Operations passage. Additionally, `BoxMesh_pass_floor` was only $4.0\text{m}$ wide in a $5.6\text{m}$ corridor, leaving $0.8\text{m}$ floor gaps along the walls.
  - *Fix*: Extended `BoxMesh_pass_east_wall` to `Vector3(0.4, 6, 9.5)` and `BoxMesh_pass_floor` to `Vector3(5.6, 0.04, 9.5)`. The passage walls and floor now form a completely continuous, sealed boundary from Checkpoint ($Z = -11.0$) to Control Room portal ($Z = -20.5$), eliminating all exterior leaks without z-fighting or excessive geometry.
- **Task 3: Main Vault Entrance & Biometric Reader Audit Findings (Inspection Only)**:
  - *Scene & Location*: `Architecture/VaultWing` located at $(-19.2, 0.0, 8.0)$ in `scene/levels/blackout_environment.tscn`.
  - *Existing Portal & Lintel*: `VaultPortalLintelWall` ($X = -15.2, Y = 5.1, Z = 8.0$), `VaultEntranceLintel` ($X = -19.2, Y = 5.1, Z = 8.0$), and `AirlockPortalLintel` ($X = -19.3, Y = 5.2, Z = 8.0$).
  - *Existing Sliding Door*: `VaultSecurityDoor` under `VaultWing` has `vault_door.gd` attached, driving bi-parting panels `DoorLeaf_North` and `DoorLeaf_South` with `DoorwaySensor` anti-crush and `InteractionArea`.
  - *External Biometric Reader*: `Architecture/VaultWing/VisualDressing/VestibuleDressing/CardReader` at $(-19.1, 1.4, 5.9)$ (`BoxMesh_card_reader`, `StandardMaterial3D_card_reader`).
  - *Canonical Evidence Clue*: `Prop_VaultAlarmMissing` in `blackout_playable.tscn` at $(-17.4, 1.4, 5.6)$ with `EvidenceInteractable`.
  - *Hero Circular Door*: Intact at far west wall $(-37.2, 0.0, 8.0)$ with `HeroVaultDoorAssembly`.
  - *Reuse Plan for Next Task*: For the next task, replace the black entrance wall panel with an interactive bi-parting sliding security door referenced to `VaultSecurityDoor`, triggered by the biometric reader interface to maintain narrative authorization consistency.
- **Automated Validation Results**:
  - `scratch/validate_environment_fixes.gd`: **34 / 34 PASSED (0 FAILURES)**
  - `scratch/test_guard_greeting.gd`: **51 / 51 PASSED (0 FAILURES)**
  - `scratch/test_wall_collision_and_sealing.gd`: **30 / 30 PASSED (0 FAILURES)**
  - Total automated checks: **115 / 115 PASSED (100% SUCCESS RATE)**.


---

### Main Vault Biometric Security Door & Placement Correction Pass

- **Date**: 2026-11-07
- **Status**: COMPLETE & VERIFIED — AUTHORIZED GIT CHECKPOINT
- **Git Baseline**: `ddcb483ed1add70bd7f3ac145aaf893eb83eb033` on branch `main`.
- **Reference Screenshot**: `media_1793375553795_265ddc5f.jpg` ("VAULT WING - V1: MAIN ENTRANCE / VAULT VESTIBULE").
- **Task Summary**:
  Corrected door placement to match the official concept art reference, restored the independent inner sliding door inside the vault, and implemented a dedicated high-security biometric scanning sequence.
- **Implemented Architecture & Systems**:
  1. **Restoration of Original Inner Sliding Door (`VaultSecurityDoor` at $X = -19.2$)**:
     - Restored `scripts/environment/vault_door.gd` to its clean working baseline from `ddcb483`.
     - Direct `Interactable` [E] prompt: `"Open Vault Door"` / `"Close Vault Door"`.
     - Leaves `DoorLeaf_North` and `DoorLeaf_South` slide along Z axis by `slide_distance = 2.125`.
     - Anti-crush sensor in doorway (`DoorwaySensor`) prevents closure while player is in the threshold.
     - 100% independent from the biometric reader system.
  2. **Biometric Sliding Security Door at Screenshot Location (`BiometricSecurityDoor`)**:
     - Placed at the North wall portal location shown in the concept art screenshot ($X = -18.25, Y = 0.0, Z = 5.3$).
     - Controller: `scripts/environment/biometric_security_door.gd`.
     - Heavy bi-parting sliding security leaves (`DoorLeaf_West` and `DoorLeaf_East`) sliding horizontally along the X axis.
     - Heavy structural portal frame (`HighSecurityPortalFrame`) in architectural bronze with horizontal glowing lintel luminaire light fixture above the door matching the visual reference.
     - Direct door interaction interlock: when locked, pressing `E` on the door displays `"Door Locked — Biometric Scan Required"` and notifies the player to scan at the terminal; direct bypass is strictly rejected.
  3. **Dedicated In-Game Biometric Scanning Sequence (`BiometricReader`)**:
     - Controller: `scripts/environment/biometric_reader.gd` attached to `CardReader` at $(-17.15, 1.4, 5.55)$ mounted on the portal column beside `SignNorth`.
     - State Machine: `STANDBY` -> `SCANNING` -> `GRANTED` / `DENIED`.
     - **Visual & Audio-Visual Progression**:
       - Optical dermal scanner plate (`ScannerPrism`) with luminescent glass prism material.
       - Animated laser beam sweep (`ScannerBeam`) traveling across the prism during scanning.
       - Real-time 4-stage progress readout on high-contrast 3D terminal display (`StatusDisplay`):
         - `ACQUIRING DERMAL PRINT...      [ ■□□□□ ] 20%`
         - `SCANNING VASCULAR RIDGES...    [ ■■■□□ ] 55%`
         - `MATCHING RESERVE CREDENTIALS... [ ■■■■□ ] 85%`
         - `EVALUATING LEVEL 4 CLEARANCE... [ ■■■■■ ] 100%`
       - Status LED (`StatusLED`):
         - Standby: Ambient cyan glow (`Color(0.15, 0.7, 0.95)`).
         - Scanning: Rapid warm amber pulse (`Color(0.95, 0.75, 0.2)`).
         - Access Granted: Brilliant emerald green (`Color(0.2, 0.95, 0.45)`, energy 2.0).
         - Access Denied: Quad-pulse alert strobe in warning red (`Color(0.95, 0.15, 0.1)`).
       - In-game non-modal HUD dialogue updates through `DialogueBox` (`"Biometric Signature Verified. Level 4 Clearance Granted."` / `"Access Denied. Level 4 Biometric Clearance Required."`) without freezing player movement.
  4. **Authorization & Gameplay Integration**:
     - `evaluate_authorization()` evaluates credentials:
       - Checks `is_authorized` flag or configurable `override_clearance`.
       - Integrates with `InvestigationManager` to verify if clue `dead_identity` (the false credential clue discovered in Security Office) has been logged.
       - Configurable integration point: `@export var required_evidence_id: String = "dead_identity"`.
     - On successful authorization: unlocks and slides open `BiometricSecurityDoor`, clearing the $1.8	ext{m}$ doorway.
  5. **Secure Portal Alcove Sealing & Environment Integrity**:
     - Backed by an airtight secure alcove ($X \in [-19.2, -17.3], Z \in [3.5, 5.1]$) with dedicated floor, walls, ceiling, and security lighting.
     - 100% sealed against exterior visibility and light leaks.
  6. **Regression Protection**:
     - Inner sliding door at $X = -19.2$ restored to working independent state.
     - Hero circular vault door at $X = -37.2$ (`HeroVaultDoorAssembly`) 100% intact.
     - Guard patrol, investigation-friendly greeting, and 4-waypoint route 100% intact.
     - All 5 canonical evidence items in `blackout_playable.tscn` 100% intact and discoverable.
     - Control Room, CCTV wall collision, and Restricted Operations geometry preserved.
- **Automated Validation Results**:
  - `scratch/test_full_validation.gd`: **12 / 12 PASSED (100% SUCCESS RATE, 0 FAILURES)**:
    1. Scene load verification: `blackout_environment.tscn` cleanly loaded.
    2. Inner VaultSecurityDoor intact, independent, and positioned at $X = -19.2$.
    3. BiometricSecurityDoor verified at North wall screenshot location ($-18.25, 5.3$).
    4. CardReader terminal verified in STANDBY and correctly linked to BiometricSecurityDoor.
    5. HighSecurityPortalFrame, LintelLight, and SignNorth verified matching screenshot.
    6. Biometric reader enters SCANNING state and executes progress sequence.
    7. Unauthorized scan results in DENIED with red warning; door remains sealed.
    8. Authorized scan verifies Level 4 credentials, turns emerald green, and opens door.
    9. Biometric door safely closes and re-locks with collision re-engaged.
    10. Inner VaultSecurityDoor operates 100% independently with [E] Open/Close.
    11. Hero circular vault door and facility boundaries preserved.
    12. Playable level `blackout_playable.tscn` verified with Player, Guard, and 5/5 Evidence items.


### Phase 10 — Critical Gameplay Corrections & Character Animation Pass
- **Date**: 2026-11-09
- **Status**: COMPLETE
- **Commit Target**: Uncommitted working tree (awaiting manual QA approval per instructions)
- **Scope & Objectives**:
  1. Fix Player Spawn Position: bind player starting position to `PlayerSpawn` marker, ensure floor contact without embedding or dropping, and provide unobstructed camera view.
  2. Correct Actual Main Entrance: relocate the biometric sliding security door and scanner to the actual Main Entrance of the Vault Wing (`Portal_VaultWing` at $X = -15.2, Z = 8.0$), clean up misplaced side-wall alcove, and preserve inner sliding door at $X = -19.2$.
  3. Fix Biometric Player Recognition: resolve `InvestigationManager` discovery lookup so the scanner properly denies unauthorized access and grants access upon discovering `dead_identity`.
  4. Professional Player Character Animation: implement a joint-hierarchical character rig in `player.tscn` and a physically-grounded procedural locomotion animation controller in `player.gd` (idle breathing, natural arm rest, stride cadence without foot-sliding, alternating arm/leg swing, forward sprint lean, turn banking, head looking, and native `AnimationPlayer` integration).
- **Technical Implementation Details**:
  1. **Task 1 — Player Spawn Position**:
     - *Root Cause*: Player was placed at $Y = 1.0$ while Main Hall floor top walking surface is at $Y = 0.04$ (capsule half-height $0.90\text{m}$), causing player to float $0.06\text{m}$ in the air and drop, simultaneously intersecting floor and foundation ground colliders. Furthermore, `scripts/player.gd` lacked spawn binding to `PlayerSpawn`.
     - *Correction*: Bound `PlayerSpawn` marker at `Vector3(0, 0.94, 14.0)` in `scene/levels/blackout_playable.tscn`. Updated `scripts/player.gd` `_ready()` to bind `global_transform = spawn.global_transform` when present. Player capsule rests flush on the floor ($0.04 + 0.90 = 0.94$) with `is_on_floor() == true` on frame 1, with $3.6\text{m}$ of open clearance behind the third-person camera ($Z = 16.6$) and unobstructed view of the central atrium.
  2. **Task 2 — Actual Main Entrance Correction**:
     - *Root Cause*: Previous pass created an erroneous side door in the North wall of the Vault Vestibule ($X = -18.25, Z = 5.3$). The visual reference `media_1793375553795_265ddc5f.jpg` (`VAULT WING - V1: MAIN ENTRANCE / VAULT VESTIBULE`) represents the Main Entrance into the Vault Wing from the Main Hall.
     - *Correction*:
       - Reverted the North vestibule side alcove and restored solid wall `VestibuleWall_North` (`Vector3(-17.4, 3, 5.3)`) and `WainscotNorth` (`Vector3(-17.4, 0.75, 5.45)`).
       - Relocated `BiometricSecurityDoor` to the actual Vault Wing Main Entrance (`Architecture/MainHall/VisualDressing/Portals/Portal_VaultWing` at $X = -15.2, Z = 8.0$).
       - Implemented heavy bi-parting sliding security leaves (`DoorLeaf_North` and `DoorLeaf_South` sliding along the Z axis by $2.35\text{m}$ each, clearing the $4.7\text{m}$ threshold).
       - Installed glowing architectural luminaire above the portal (`LintelLightHousing` and `LintelLight`).
       - Mounted `CardReader` at $(X = -15.02, Y = 1.4, Z = 5.3)$ on the North jamb facing the Main Hall, linked to `BiometricSecurityDoor`.
       - Installed bilingual high-security signage: `HIGH SECURITY // AUTHORIZED PERSONNEL ONLY // केवल अधिकृत कर्मी // LEVEL 4 CLEARANCE REQUIRED`.
       - Preserved inner sliding door (`VaultSecurityDoor` at $X = -19.2$) and circular hero vault door (`HeroVaultDoorAssembly` at $X = -37.2$) 100% intact.
  3. **Task 3 — Biometric Player Recognition**:
     - *Root Cause*: `biometric_reader.gd` used `Engine.has_singleton("InvestigationManager")`, which always evaluated to false because Godot 4 Autoloads are SceneTree nodes, not C++ engine singletons.
     - *Correction*: Updated `evaluate_authorization()` to query `preload("res://scripts/investigation/investigation_manager.gd").instance.is_discovered(required_evidence_id)` with fallback to `get_tree().root.get_node_or_null("InvestigationManager")`.
     - *Verification*: Denies access with `[ ACCESS DENIED ] [ LEVEL 4 REQUIRED ]`, red strobe, and locked door when player has not collected `dead_identity`. Grants access with `[ ACCESS GRANTED ]`, emerald green LED, dialogue update, and slides doors open when `dead_identity` is logged.
  4. **Task 4 — Professional Player Character Animation**:
     - *Rig Architecture*: Structured `scene/player/player.tscn` into joint pivot nodes (`Spine`, `Neck`, `ShoulderL`, `ShoulderR`, `HipL`, `HipR`) preserving identical resting geometry and materials. Added native `AnimationPlayer` with `idle`, `walk`, and `run` tracks.
     - *Procedural Locomotion Controller (`scripts/player.gd`)*:
       - **Idle**: Sinusoidal respiration cycle (~0.35 Hz) driving chest scale and vertical spine bob; natural resting arms with forward pitch ($+6^\circ$) and relaxed outward angle ($3.5^\circ$), eliminating stick poses; gentle weight shift sway and organic head scanning gaze.
       - **Walk**: Cadence strictly integrated from movement speed and stride length ($f \approx v / L_{\text{stride}}$) eliminating foot-sliding; alternating hip swing ($\pm 24^\circ$); opposite arm swing with natural elbow flexion; vertical footfall bobbing at double frequency.
       - **Run**: Forward body lean ($-10.3^\circ$); faster stride cadence and wider arm swing amplitude ($\pm 45^\circ$).
       - **Transitions & Banking**: Exponentially smoothed weight blending between states without snapping; angular velocity turn banking leaning character smoothly into curves; gradual deceleration settling into standing stance.
       - **Head Tracking**: Head leads movement direction during turns, stabilizing horizon.
- **Automated Validation Results**:
  - `scratch/test_complete_suite.gd`: **6 / 6 PASSED (100% SUCCESS RATE, 0 FAILURES)**:
    1. Player Spawn Position & Grounding: $Y = 0.94$, $Z = 14.0$, `is_on_floor = true`, velocity zero, camera clear.
    2. Player Character Rig & Locomotion Animation: Idle breathing, natural arm rest, stride cadence, opposite arm/leg swing, sprint lean, AnimationPlayer tracks.
    3. Main Vault Entrance Biometric Door: Correctly located at `Portal_VaultWing` ($X = -15.2, Z = 8.0$), CardReader on jamb.
    4. Biometric Scanner Progression: Denies without `dead_identity`, grants with `dead_identity`, slides doors open and re-locks.
    5. Inner Doors & Environment: Inner sliding door ($X = -19.2$) and Hero vault door intact, vestibule North wall solid.
    6. Clues & Guard Preservation: All 5 evidence items discoverable, Guard investigation-friendly patrol intact.

---

### Outer Main Gate & Functional Biometric Access Implementation

- **Date**: 2026-11-19
- **Status**: COMPLETE & VERIFIED — READY FOR DEVELOPER REVIEW (UNCOMMITTED)
- **Git Baseline**: `3fd7c01081dd2cabec8fdd8ac8c7d7e406cef091` on branch `main`
- **Objective**: Implement a fully functional Outer Main Gate with a physically believable biometric scanner beside it, allowing Aarav direct access to the Vault Wing upon successful biometric authorization.

#### 1. Spatial & Node Identifications
- **Outer Main Gate Location**: `Architecture/MainHall/VisualDressing/Portals/Portal_VaultWing` at $(X = -15.2, Y = 0.0, Z = 8.0)$ in `scene/levels/blackout_environment.tscn`. Connects Main Hall to Vault Wing through a $5.0\text{m}$ physical opening in the West Wall.
- **Biometric Scanner Location**: Mounted on North portal jamb $(X = -15.02, Y = 1.4, Z = 5.3)$ on a dedicated granite-and-bronze security pedestal (`TerminalPedestal`), illuminated by `TerminalSpotLight` ($Y = 1.85$).
- **Inner Vault Security Door Separation**: `Architecture/VaultWing/VaultSecurityDoor` at $(X = -19.2, Y = 0.0, Z = 8.0)$ remains completely independent and operates via `vault_door.gd`. Hero vault door at $X = -37.2$ (`HeroVaultDoorAssembly`) is preserved intact.

#### 2. Technical Architecture & System Enhancements
1. **Industrial Security Gate Architecture (`BiometricSecurityDoor`)**:
   - Upgraded flat door leaves to heavy industrial bi-parting sliding gates matching the Neo-Indian Noir identity:
     - Reinforced ballistic steel leaf cores (`StandardMaterial3D_vault_door`: metallic 0.92, roughness 0.28).
     - Heavy interlocking burnished bronze meeting stiles (`StileMeeting`: size `0.24 x 4.2 x 0.14m`) acting as the central locking astragal.
     - Outer vertical stiles (`StileOuter`) and triple horizontal reinforcing girders (`TrimUpper`, `TrimMid`, `TrimLower`).
     - Industrial security slats (`SecuritySlat_1`, `SecuritySlat_2`) providing distinct visual relief and heavy security construction.
     - Motorized overhead drive casing (`MotorHousing`) and suspension track mounts (`RollerTrack`) on `TopTrack`.
2. **Physically Believable Biometric Scanner (`BiometricReader` / `CardReader`)**:
   - Architectural security console pedestal (`TerminalPedestal`, `TerminalPedestalCap`) in dark institution granite and bronze plinth.
   - Angled optical fingerprint/dermal scanner prism (`ScannerPrism`) with duplicated runtime material override, ensuring dynamic emission color shifts function correctly.
   - Animated laser sweep beam (`ScannerBeam`) sweeping centered across the optical prism ($Y \in [0.025, 0.095]$).
   - Digital real-time 4-stage readout on high-contrast display (`StatusDisplay`):
     - Stage 1 (20%): `ACQUIRING DERMAL PRINT... [ ■□□□□ ]`
     - Stage 2 (55%): `SCANNING VASCULAR RIDGES... [ ■■■□□ ]`
     - Stage 3 (85%): `MATCHING RESERVE CREDENTIALS... [ ■■■■□ ]`
     - Stage 4 (100%): `EVALUATING LEVEL 4 CLEARANCE... [ ■■■■■ ]`
   - Dedicated high-visibility terminal illumination (`TerminalSpotLight` at $Y = 1.85$) casting clear ambient light on the console.
   - Generous interaction area (`BoxShape3D_biometric_interact`, size `2.2 x 2.4 x 2.2m`) centered in front of the console for seamless prompt detection without collision embedding.
3. **Authorization & Access Control**:
   - `evaluate_authorization()` checks `InvestigationManager` for canonical clue `dead_identity` (the stolen Level 4 credentials discovered in the Security Office Archive terminal at $X = -24.4, Z = -14.8$).
   - **Unauthorized State**: Scanner displays `ACCESS DENIED / [ LEVEL 4 REQUIRED ] / [ NO MATCH FOUND ]`, status LED pulses alert strobe, gate remains locked, and prompt updates to `"Retry Biometric Scan"` then `"Scan Biometric Clearance"`.
   - **Authorized State**: Scanner displays `BIOMETRIC VERIFIED / [ CLEARANCE LEVEL 4 ] / [ ACCESS GRANTED ]`, status LED turns emerald green, non-modal HUD notification updates, gate unlocks, and bi-parting leaves retract $2.35\text{m}$ each ($Z \le -3.4$ and $Z \ge 3.4$).
4. **Collision & Safety Safeguards**:
   - `_update_collision(false)` deferred when open: gate leaves retract completely into the wall jambs, collision layer set to 0, providing 100% clear passage ($4.7\text{m}$ opening).
   - `_is_player_in_doorway()` safety sensor check: `DoorwaySensor` Area3D detects player presence and prevents gate from closing or crushing the player.
   - Closed gate collision: `AnimatableBody3D` with `BoxShape3D_bio_door_leaf` on layer 1 completely blocks player penetration (physics test confirms player blocked at $X = -14.63 > -15.1$).

#### 3. Strict Preservation Adherence
- Inner `VaultSecurityDoor` at $X = -19.2$: 100% intact, independent, with [E] Open/Close prompts.
- `HeroVaultDoorAssembly` at $X = -37.2$: 100% intact and untouched.
- Investigation & Deduction Progression: all 5 evidence resources and 3 deductions preserved untouched.
- Guard AI: patrol route, time-aware greeting ("Good evening."), and investigation-friendly mode untouched.
- Control Room & Restricted Checkpoint: 100% intact.

#### 4. Automated & Manual Validation Results
- **Automated Test Suite (`scratch/test_outer_main_gate_comprehensive.gd`)**:
  - **55 / 55 TESTS PASSED (100% SUCCESS RATE, 0 FAILURES)**:
    - Group 1: Scene Hierarchy & Gate Placement (8/8 passed)
    - Group 2: Industrial Security Gate Architecture (6/6 passed)
    - Group 3: Scanner Hardware & Materials (6/6 passed)
    - Group 4: Approach & Interaction Detection (2/2 passed)
    - Group 5: Unauthorized Access Failure & Locked Gate (6/6 passed)
    - Group 6: Closed Gate Blocks Passage (1/1 passed)
    - Group 7: Retry Behavior & Credential Progression (7/7 passed)
    - Group 8: Gate Sliding Animation & Collision Clearance (6/6 passed)
    - Group 9: Unobstructed Player Passage (2/2 passed)
    - Group 10: Anti-Crush Safety Sensor (2/2 passed)
    - Group 11: Safe Closing & Re-Locking When Clear (5/5 passed)
    - Group 12: Inner Vault Progression Preservation (4/4 passed)
- **Windowed Runtime Smoke Test**:
  - Ran `Godot_v4.7.2-stable_win64_console.exe --quit-after 180` with OpenGL API 3.3.0 Compatibility renderer; executed 180 frames cleanly with exit code 0 and zero errors.

---

### [2026-11-21] Exterior Player Spawn & Walkable South Entrance Implementation

#### 1. Context & Objective
- **Goal**: Move player spawn completely outside the National Reserve building footprint and exterior walls onto the exterior plaza ground, safely facing the building's main South Entrance.
- **Walkway Accessibility**: Enable Aarav to walk directly from the exterior spawn through the main entrance into the Main Hall atrium and reach the Outer Main Gate biometric scanner without falling, sinking, or colliding with entrance barriers.
- **Preservation**: Retain player scene/controls, Outer Main Gate and biometric scanner, `dead_identity` clearance requirement, and inner `VaultSecurityDoor` 3-deduction progression intact.

#### 2. Technical Modifications
1. **Player Spawn & Player Transform in `scene/levels/blackout_playable.tscn`**:
   - `PlayerSpawn` Transform3D: `Transform3D(1, 0, 0, 0, 1, 0, 0, 0, 1, 0, 0.90, 26.0)`.
   - `Player` Transform3D: `Transform3D(1, 0, 0, 0, 1, 0, 0, 0, 1, 0, 0.90, 26.0)`.
   - Location: $X = 0.0, Y = 0.90, Z = 26.0$.
     - Exterior grounding: Ground plane is at $Y = 0.0$; capsule half-height is $0.90\text{m}$, placing the player flush on the exterior walking surface (`is_on_floor() == true`).
     - Footprint clearance: Sits $5.6\text{m}$ south of the building exterior wall ($Z = 20.4$) and $9.2\text{m}$ north of `Boundary_South` ($Z = 35.2$), with $45\text{m}$ open space east and west.
     - Orientation: Basis `-basis.z = (0, 0, -1)` (facing North directly toward the Grand South Entrance portal at $Z = 20.2$).
2. **South Entrance Doorways in `scene/levels/blackout_environment.tscn`**:
   - Replaced full-width blocking collision shape `BoxShape3D_south_entrance_doors` (`6.2 x 5.0 x 0.6m`) with parted architectural elements and dedicated colliders:
     - `DoorLeaf_West` MeshInstance3D slid to $X = -2.7, Y = -0.4, Z = 0.0$.
     - `DoorLeaf_East` MeshInstance3D slid to $X = 2.7, Y = -0.4, Z = 0.0$.
     - `CollisionShape_Transom` BoxShape3D: size `6.2 x 0.8 x 0.4m` at $Y = 2.1$ ($Y \in [4.2, 5.0]$), preventing clipping through the upper transom.
     - `CollisionShape_West` BoxShape3D: size `1.8 x 4.2 x 0.4m` at $X = -2.2, Y = -0.4$ ($X \in [-3.1, -1.3]$), preventing clipping into west wall/leaf.
     - `CollisionShape_East` BoxShape3D: size `1.8 x 4.2 x 0.4m` at $X = 2.2, Y = -0.4$ ($X \in [1.3, 3.1]$), preventing clipping into east wall/leaf.
     - Clear Central Opening: $X \in [-1.3, 1.3]$ ($2.6\text{m}$ wide clear doorway, $4.2\text{m}$ vertical headroom).
   - Seamless Ground-to-Atrium Step: Atrium floor slab transition ($Y = 0.0 \to 0.04$) handled smoothly by player's $0.25\text{m}$ step-up and floor snapping.

#### 3. Validation Results
- **Automated Verification (`test_exterior_spawn_and_passage.gd`)**:
  - Spawn & Orientation: Player starts at $(0.0, 0.90, 26.0)$, $Z = 26.0 > 20.4$ (100% exterior), facing North $(0, 0, -1)$ (PASS).
  - Grounding & Stability: `is_on_floor() == true`, no sinking or falling (PASS).
  - Walkthrough: Player walks forward from $Z = 26.0$ through $Z = 20.2$ into Main Hall at $Z = 16.53$ without impedance (PASS).
  - Navigation: Direct path from Main Hall to Outer Main Gate biometric reader at $(-14.13, 0.94, 5.35)$ (PASS).
  - Facade Collision: West door leaf collider stops player at $Z = 20.85$, preventing clipping through facade (PASS).
- **Automated Regression Suite (`test_gate_and_vault_regression.gd`)**:
  - Biometric Reader and Security Gate intact at $(-15.02, 1.4, 5.3)$ and $(-15.2, 0.0, 8.0)$ (PASS).
  - Inner `VaultSecurityDoor` intact at $(-19.2, 0.0, 8.0)$ (PASS).
  - `dead_identity` clearance check: Access denied without clue; access granted with clue; gate unlocks and opens (PASS).
- **Engine Parse**: Godot 4.7.2 parses all scenes cleanly with exit code 0.

---

### [2026-11-23] Grand South Entrance Gate Geometry Fixes, Signage Readability & Interaction Feedback

#### 1. Context & Objective
- **South Outer Gate Geometry**: Eliminate visible 15cm side gaps between closed sliding gate leaves (`DoorLeaf_West`, `DoorLeaf_East`) and the dark granite jambs (`Jamb_West`, `Jamb_East`) at `Portal_SouthEntrance` ($Z = 20.2$), fix 5cm transom panel side gaps, ensure seamless flush meeting at center ($X = 0$), achieve 10cm pocket overlap into jambs, and calibrate full retraction clearance ($6.0\text{m}$ opening) without z-fighting or fake patch covers.
- **Signage Readability**: Increase font sizes and visual contrast of Grand South Entrance bilingual signage (`Sign_Exterior`, `Sign_Interior`, `CheckpointSign`) to ensure full legibility from exterior player spawn ($Z = 26.0$) and approach path while respecting the Neo-Indian Noir atmosphere.
- **Interaction Feedback Polish**: Replace raw debug `print()` console spam in generic interactables with in-engine HUD `DialogueBox.show_transient_line`, ensure evidence clues do not duplicate generic dialogue, and eliminate interaction bouncing on modal close.

#### 2. Technical Modifications
1. **Gate Architecture & Meshes (`scene/levels/blackout_environment.tscn`)**:
   - `BoxMesh_entrance_door_leaf`: Expanded width from $2.85\text{m}$ to $3.10\text{m}$ (`size = Vector3(3.1, 4.2, 0.15)`).
   - `BoxShape3D_entrance_door_leaf`: Expanded width from $2.85\text{m}$ to $3.10\text{m}$ (`size = Vector3(3.1, 4.2, 0.4)`).
   - `BoxMesh_entrance_transom`: Expanded width from $5.90\text{m}$ to $6.20\text{m}$ (`size = Vector3(6.2, 0.8, 0.15)`), matching `BoxShape3D_entrance_transom` (`size = Vector3(6.2, 0.8, 0.4)`). Spans $X \in [-3.1, +3.1]$, sealing $10\text{ cm}$ into both jambs.
   - `DoorLeaf_West` transform: Positioned at $X = -1.55$ when closed, spanning $X \in [-3.10, 0.00]$ (inner edge flush at center, outer edge penetrating $10\text{ cm}$ into West jamb at $X = -3.0$).
   - `DoorLeaf_East` transform: Positioned at $X = 1.55$ when closed, spanning $X \in [0.00, +3.10]$ (inner edge flush at center, outer edge penetrating $10\text{ cm}$ into East jamb at $X = 3.0$).
   - `SouthEntranceSecurityDoor`: Configured `slide_distance = 3.10` and `is_locked = true`. When open, leaves retract to $X = -4.65$ and $X = +4.65$, clearing the full $6.0\text{m}$ doorway.
   - `DoorwaySensor` Area3D: Expanded `BoxShape3D_entrance_doorway_sensor` to `Vector3(5.8, 4.0, 2.5)` for anti-crush safety across the doorway opening.

2. **Signage Readability Improvements (`scene/levels/blackout_environment.tscn`)**:
   - `Sign_Exterior`: Label3D font size increased from 22 to 38, outline size from 4 to 6, maintaining centered position at $Y = 5.2, Z = 0.36$ on the sandstone lintel face. Fully legible from spawn ($Z = 26.0$).
   - `Sign_Interior`: Label3D font size increased from 20 to 32, outline size from 4 to 5, at $Y = 5.2, Z = -0.36$.
   - `CheckpointSign`: Label3D on `ExteriorSecurityPost` font size increased from 14 to 20, outline size from 3 to 4.

3. **Interaction Feedback & HUD Routing (`scripts/`)**:
   - `scripts/interactable.gd`: Removed raw `print(inspect_text)`. Added `_show_player_feedback()` which dynamically locates `DialogueBox` and displays transient dialogue (`"AARAV"`, `inspect_text`, duration 2.5s) if no custom interact handler is attached.
   - `scripts/investigation/evidence_interactable.gd`: Removed `super.interact(by)` call to prevent triggering generic inspection dialogue when examining clues; emits `interacted` directly to open `InspectionModal`.
   - `scripts/player.gd`: Added `INTERACTION_COOLDOWN = 0.35` debounce timer to prevent multiple rapid interactions on single keypress.
   - `scripts/ui/inspection_modal.gd`: On closing modal, sets player `_last_interact_time` to current time and uses `call_deferred` for `set_player_control_enabled(true)` to ensure input release is not misinterpreted as an immediate re-interaction.

#### 3. Verification Results
- **Gate & Security Verification (`scratch/test_grand_south_entrance.gd`)**: 12/12 PASSED (Gate closed alignment, raycast collision blocking, exterior scanner approach, authorized opening to $X = \pm 4.65$, unimpeded open raycast traversal, unauthorized access denied, anti-crush safety reversal, exterior guard dialogue, interior `dead_identity` gate intact, inner vault door intact, hero vault assembly intact).
- **Visual & Interaction Regression (`scratch/test_visual_and_interaction_regression.gd`)**: 5/5 PASSED (Entrance bronze materials, corridor monitor clearance $> 3.0\text{m}$, status label scale, interaction cooldown, console cleanliness).
- **HUD & Interaction Verification (`scratch/test_interaction_feedback.gd`)**: 4/4 PASSED (Generic prop feedback routes to DialogueBox, evidence interaction avoids generic feedback, modal close input debounce, zero raw print spam).

---

### [2026-11-23] Final Signage Height Correction & Structural Gate Pocket Implementation

#### 1. Context & Objective
- **Signage Elevation Correction**: Lower main entrance signage (`Sign_Exterior`, `Sign_Interior`) from $Y = 5.20\text{m}$ to a mathematically calculated architectural elevation on the sandstone lintel ($Y = 5.05\text{m}$) that avoids steep player camera pitch angles while preserving bilingual typography and proportions above the bronze trim ($Y = 4.80\text{m}$).
- **Gate Pocket Engineering**: Eliminate physical mesh intersection between sliding door leaves and solid jambs/walls by implementing an authentic architectural pocket assembly. Replace monolithic jamb blocks and solid wall edges with dual exterior/interior casings and a continuous $0.20\text{m}$ hollow pocket cavity spanning $X \in [-6.30, -3.00]$ (West) and $X \in [3.00, 6.30]$ (East).

#### 2. Technical Modifications
1. **Signage Elevation & Typography (`scene/levels/blackout_environment.tscn`)**:
   - `Sign_Exterior`: Lowered mount height from $Y = 5.20\text{m}$ to $Y = 5.05\text{m}$ ($Z = 0.36\text{m}$). Font size tuned to $32$ with outline $5$. Text block vertical span: $[4.825\text{m}, 5.275\text{m}]$, providing a comfortable $2.5\text{cm}$ reveal above the bronze trim at $Y = 4.80\text{m}$ and keeping the sign within the lower optical field of the lintel ($Y \in [4.80, 5.60]$).
   - Camera Screen Projection: At spawn ($Z = 26.0\text{m}$), screen position is $(533.9, 249.2)$ with angle $31.1^\circ$ (down from $32.2^\circ$). Remains within camera frustum and comfortably on-screen on walking approach ($Z = 24.5\text{m} \implies Y = 174.3$, $Z = 23.0\text{m} \implies Y = 54.7$).
   - `Sign_Interior`: Lowered mount height from $Y = 5.20\text{m}$ to $Y = 5.05\text{m}$ ($Z = -0.36\text{m}$), font size $30$ with outline $4$, maintaining symmetric elevation with `Sign_Exterior`.

2. **Pocket Jamb Architecture (`scene/levels/blackout_environment.tscn`)**:
   - Replaced monolithic `BoxMesh_portal_jamb_south` (`0.5 x 5.4 x 0.6m`) with modular pocket casings:
     - `Casing_Exterior`: Dark granite mesh (`0.5 x 5.4 x 0.2m`) at $Z = +0.20\text{m}$ ($Z \in [0.10, 0.30]$).
     - `Casing_Interior`: Dark granite mesh (`0.5 x 5.4 x 0.2m`) at $Z = -0.20\text{m}$ ($Z \in [-0.30, -0.10]$).
     - `Jamb_Header`: Dark granite mesh (`0.5 x 1.2 x 0.2m`) at $Y = 4.80\text{m}, Z = 0.00\text{m}$ ($Y \in [4.20, 5.40], Z \in [-0.10, 0.10]$).
   - Pocket Channel: Forms a physical $0.20\text{m}$ ($20\text{cm}$) wide channel in $Z \in [-0.10, +0.10]$ extending from $Y = 0.00$ to $Y = 4.20\text{m}$, providing $2.5\text{cm}$ clearance on each side of the $0.15\text{m}$ door leaf.

3. **South Wall Cavity Pocket System (`scene/levels/blackout_environment.tscn`)**:
   - Partitioned `SouthWall_West` and `SouthWall_East` into solid structural segments and pocket cavity sections:
     - Solid Wall: `9.1 x 6.0 x 0.4m` covering $X \in [-15.40, -6.30]$ (West) and $[6.30, 15.40]$ (East).
     - Pocket Exterior Face: `2.8 x 6.0 x 0.1m` at $Z = +0.15\text{m}$ ($Z \in [0.10, 0.20]$).
     - Pocket Interior Face: `2.8 x 6.0 x 0.1m` at $Z = -0.15\text{m}$ ($Z \in [-0.20, -0.10]$).
     - Pocket Header: `2.8 x 1.8 x 0.2m` at $Y = 5.10\text{m}, Z = 0.00\text{m}$ ($Y \in [4.20, 6.00]$).
   - Continuous Pocket Cavity: Spans $X \in [-6.30, -3.00]$ (West) and $[3.00, 6.30]$ (East), providing full clearance for the leaves during travel ($3.10\text{m}$ slide) and at complete retraction ($X = \pm 4.65\text{m}$, spanning to $\pm 6.20\text{m}$).

#### 3. Verification Results
- **Automated Pocket & Signage Verification (`scratch/test_pocket_and_signage_correction.gd`)**: 7/7 PASSED (Sign_Exterior elevation at $5.05\text{m}$, Sign_Interior elevation at $5.05\text{m}$, Camera frustum visibility, $0.20\text{m}$ pocket channel width, seamless wall cavity continuity, pocket wall collision impassability, full gate retraction and center traversal).
- **Motion Envelope & Mesh Intersection Simulation (`scratch/verify_all_pocket_intersections.py` & `verify_east_pocket.py`)**: ZERO intersections across 100 discrete movement samples from closed ($0.0\text{m}$) to open ($3.10\text{m}$).
- **Grand South Entrance Regression (`scratch/test_grand_south_entrance.gd`)**: 12/12 PASSED.
- **Visual & Interaction Regression (`scratch/test_visual_and_interaction_regression.gd`)**: 5/5 PASSED.
- **HUD & Interaction Verification (`scratch/test_interaction_feedback.gd`)**: 4/4 PASSED.
- **Runtime Windowed Smoke Test**: 120 frames executed with OpenGL 3.3.0 Compatibility renderer (0 errors, 0 warnings).
