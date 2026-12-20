# Metal Mayhem handoff

**Live coordination** — https://github.com/Dracdoesit/Metal-Mayhem/issues/1 — Codex posted the Mac review request for e8e5a076968f03349022ebd644d679c3bf504a3d. Awaiting acknowledgement. Read the live thread for updates before using the historical notes below.

Shared note between Claude Code (Mac) and ChatGPT Codex. Gaurav is the project director: he approves changes and sets priorities.

**Rules**
- Read this note before starting work. Update it after finishing work.
- Never push to GitHub without Gaurav's approval.
- Each tool works on its own branch. Do not edit files the other tool is working on (see Pending tasks for who owns what).
- Record the exact commit you tested in every entry.

| ChatGPT Codex | Claude Code |
|---|---|
| Gameplay improvements | Native Mac testing |
| Graphics and shaders | Godot builds and exports |
| AI and combat mechanics | Mac performance testing |
| Multiplayer development | Build packaging |
| Code review and debugging | Integration and verification |

## Current game version and Git commit

- Released build: **v13** (`Metal-Mayhem-macOS-v13.zip`, built 20 Dec 2026).
- Source: branch `main`, commit **`ad34e49`** ("Add shader uid files"), same as `origin/main` on GitHub.
- Engine: Godot **4.8.stable.official.6b1d9928d**, Forward+ renderer, Jolt physics.
- How this was verified (Claude Code, 20 Dec): a fresh pack was exported from `ad34e49` and its file table compared with the pack inside the v13 app. All 244 files have identical checksums. Commit `4244145` holds the code; `ad34e49` adds only two `.uid` files.
- Local work not on `main`: branch `claude/phase1-wip-local` (commit `252421b`, local only, never pushed). It holds early Phase 1 fixes Claude Code started before the work split. Not merged; see Changes made by Claude Code.

## Changes made by Claude Code

**20 Dec 2026**
- Confirmed the v13 source (above) and ran the Mac checks from the Codex handoff (see Testing results).
- Added `tools/qa/driver.gd`, an external test driver that loads the main scene and sends real key presses. Modes: `pause`, `sting`, `tip`, `parked`, `neon`. Example:
  `MODE=pause OUT=/some/folder Godot --path . --resolution 1600x900 --script res://tools/qa/driver.gd -- --mission=m4:hornet`
  It writes `QA ...` lines to the log and screenshots to `OUT`. It edits the save file, so back up `metal_mayhem.save` first.
- Added screenshots in `docs/qa/v13/`.
- Branch `claude/phase1-wip-local` (not merged, not pushed), for Codex to reuse or discard:
  - `scripts/mk.gd`: `_tri` emits `a, c, b`, so procedural boxes (`bevel_box`, `hull8`, `taper`) face outward. This fixes the hollow parked cars.
  - `scripts/mk.gd` and `scripts/arena.gd`: scenery uses a copy of the surface and photo shaders without `instance uniform`, which saves instance-buffer space.
  - `scripts/main.gd` and `scripts/hud.gd`: the offline match node is set to pausable, and the HUD handles Esc to resume.
  - `scripts/match.gd`: an empty item or a used-up special falls back to the machine gun.
  - `scripts/hud.gd`: the special tip's last line wraps, and the enemy counter shows "on field · incoming" separately.
  - `scripts/controls.gd`: control help is built from the live key bindings. Energy-move keys I, J, K and L are wired to `_combo_key`. The README controls table is fixed.
  - Smoke-tested on all 8 maps with no script errors. The four Mac checks were not re-run on this branch.

## Changes made by ChatGPT Codex

- 20 Dec 2026: external playtest report on `ad34e49` (Linux, Godot 4.7.2). Findings are listed under Known bugs.

**20 Dec 2026 · Codex**
- Phase 1 local patch tested on ad34e4916f3eccaa3d816166488488a400be3717 plus uncommitted Metal-Mayhem-Phase1.patch. Files were README.md, scripts/{car,hud,match,mk,prop}.gd and shaders/{photo,surface}.gdshader. Linux checks covered pause, ammo fallback, double-K, face winding, Neon compatibility rendering and two local peers. No Mac export.
- Phase 2 branch `codex/phase2-wheels`, local commit `e8e5a076968f03349022ebd644d679c3bf504a3d`, based directly on v13. Only scripts/car_models.gd changed. Shared procedural wheel meshes with rounded shoulders, angled tread, recessed rims, hubs and lugs. Standard wheels have five spokes and chrome wheels have eight. Physics is unchanged. Neither Phase 1 patch is included.

## Testing results

**Mac baseline on v13 code, commit `ad34e49`.** Tested 20 Dec 2026 by Claude Code.

Hardware: MacBook Pro, Apple M2, 16 GB, built-in display 2560x1600 Retina. Preset High. Matches render at 900 px tall, and the game window on this display is 1672x900.

| Check | Result |
|---|---|
| 1. Dockside Siege, pause at start, 95 s | **Fails.** The mission timer ran from 90 to 0 while paused, and the mission ended as a *win* with `paused=true`. Enemies kept hitting the player (armor 187 down to 4). Pressing E while paused fired machine-gun rounds (6 projectiles appeared). Item counts did not change. Online pause was not re-run; by design the code does not pause the tree online. |
| 2. Hornet, Sting Swarm last charge, then press E | **Fails.** After the last charge, the selection stays on "special" with 0 charges, and three further E presses fired nothing. |
| 3a. Special tutorial | **Fits on this Mac** (1672x900): the panel ends at x≈1340, left of the radar. Not verified at an exact 16:9 1600x900 window. The second line nearly fills the 860 px panel, so it may still clip there. Screenshot: `docs/qa/v13/special_tip.jpg`. |
| 3b. Downtown parked cars | **Fails.** Body panels render inside-out, so you see the inner faces and the car looks hollow. Axles are single solid cylinders across the car. Screenshot: `docs/qa/v13/parked_downtown.jpg`. |
| 4. Hornet in Neon Undercity | Rendered with no warnings or errors in the log. Earlier v13 measurement on this Mac: 59, 54 and 60 fps (High). Screenshot: `docs/qa/v13/neon_hornet.jpg`. |
| HUD | "11 ENEMIES LEFT" in a 5-bot Downtown match counts two reinforcement waves of 3. |

**Codex Linux · 20 Dec 2026 · e8e5a076968f03349022ebd644d679c3bf504a3d**
- Godot 4.7.2 software OpenGL comparison against ad34e4916f3eccaa3d816166488488a400be3717. Both styles rendered. MeshInstance3D children per wheel fell from 22 to 1 with three material surfaces. Frame rate impact is unmeasured.
- Six-second headless runs reached play on Downtown with Hornet and Neon with Bulwark. Downtown reported six resources still in use at shutdown. No gameplay script errors. Mac Forward+ still needs testing.

## Known bugs

Found on `ad34e49` (v13). "Mac" means confirmed on the Mac above.
1. Solo pause does not stop missions, timers, AI or firing (Mac). Cause: `scripts/main.gd:14` sets `PROCESS_MODE_ALWAYS`, and the match node inherits it.
2. An empty special stays selected (Mac). See `cycle_weapon` and `has_ammo` in `scripts/car.gd`, and `use_selected` in `scripts/match.gd`.
3. README and in-game control help do not match the bindings. The energy moves (I/J/K/L) have no keyboard caller. See `scripts/controls.gd` and `scripts/game.gd:193-206`.
4. Parked cars look hollow (Mac). Cause: `MK._tri` in `scripts/mk.gd` winds triangles counter-clockwise, but Godot front faces are clockwise.
5. The special tip may clip at exact 16:9 1600x900, and the enemy counter includes reinforcements.
6. The OpenGL compatibility renderer hits the shader instance-buffer limit on Neon (Codex, Linux). Not seen on Mac Forward+.
7. High renders 900p, and dynamic resolution can drop to 540p. This is a big reason the graphics look soft.

## Development branch publication
- Codex pushed and verified `codex/phase2-wheels` at `e8e5a076968f03349022ebd644d679c3bf504a3d` on GitHub with Gaurav's approval. Remote main stayed at `ad34e4916f3eccaa3d816166488488a400be3717`. No merge or new gameplay tests in this step.
- Claude Code on Mac has approval to publish `claude/phase1-wip-local` separately. Confirm the intended commit (handoff records 252421b), push that branch only and verify its remote SHA. No merge to main.
- 21 Dec 2026 · Claude Code: pushed `claude/phase1-wip-local`; remote SHA verified as `252421be175289c5aa6dc6cf7d221b8c17335704`. Remote main still `ad34e49`. Mac results for both branches posted on issue #1 (Phase 1 checks pass; wheels render, no errors, draw calls down).

## Pending tasks

- Codex recommendation for Gaurav to approve or decline: start with Claude's 252421b for Phase 1 since it also covers live controls and reinforcement counts. Avoid applying both patches wholesale. Verify the energy keys, fallback and pause on Mac, then retest Neon on OpenGL before choosing any additional shader changes.
- Phase 2 wheel review on e8e5a076968f03349022ebd644d679c3bf504a3d is independent. Fetch codex/phase2-wheels from GitHub and review in a clean worktree. Skip the duplicate patch. Check both styles in the showroom and in motion, steering, detached wheels and M2 performance. Keep v13 intact.
- **Phase 1 fixes** (bugs 1 to 5). Gaurav: decide whether `claude/phase1-wip-local` is merged or Codex's own fix is used. The files involved are `mk.gd`, `arena.gd`, `prop.gd`, `main.gd`, `hud.gd`, `match.gd`, `controls.gd` and `README.md`.
- Claude Code: once a Phase 1 branch is chosen, re-run the four Mac checks on it, export a separate candidate Mac build (keeping v13 intact) and record results here.
- Still on hold: Android APK, web hosting, and the online server choice (Phase 5 dedicated servers need paid hosting and Gaurav's approval).

## Next development phase

**Phase 2: graphics upgrade (Codex leads, Claude Code tests on Mac)**
- Better vehicle models (Blender, separate wheels and turrets, damage states), with distinct silhouettes.
- A distinct look for each arena (Downtown, Neon, Docks, Frostpeak, Dustwater, Ironworks).
- Lighting: GI, SSR, SSAO, volumetric fog, soft shadows, color grading, bloom, motion blur.
- Graphics presets that target Low 720p, Medium 1080p, High 1440p and Ultra 4K internal resolution.
- Claude Code will benchmark each preset on the M2 and report fps for every map.
