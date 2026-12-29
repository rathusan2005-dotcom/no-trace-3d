# Status — No Trace: Second Blood

- **Version:** `v1.0.0 BETA 1` (Godot 4.8, `Forward Plus`, strictly-typed GDScript)
- **Phase:** Playable Tier 1 `Player` + `Swat.fbx` Mixamo rig + cross-floor aiming + Focus `HEAD`/`KNEES` flick + 1F/2F `TestDummy` targets & Electrocuted Puddle prototype verified headless in Godot `4.8.stable`.
- **Sibling Reference Archive:** `~/Documents/GitHub/no-trace` (`v3.0.0` Three.js web demo, untouched).
- **Remote:** `https://github.com/rathusan2005-dotcom/no-trace-second-blood` (`origin/main`)
- **Carried Over:** Full SFX + BGM MP3 library (`assets/audio/`), 19 CC0 PBR/decal/HDRI texture folders (`assets/textures/`), `GLOSSARY.md`, `docs/adr/0004-*.md`, `docs/spec-mechanics-systems.md`, and Mission 4 diorama references (`docs/references/`).
- **Core Scripts Ready:**
  - Autoloads: `GameState`, `NoiseBus`, `AudioManager`
  - Tuning Resource: `TuningConfig` (`resources/default_tuning.tres`)
  - Systems: `NoTraceEvaluator`, `AimSolver`, `FocusController`, `ImpactFeel`, `MixamoAnimator` (`12` clips w/ X/Z root-motion stripping), `MixamoRagdoll` (`11` `PhysicalBone3D` capsules w/ cone limits & auto-settle)
  - Playable Tier 1: `Player` (`scenes/player/player.tscn`), `OrthoFollowCamera` (`13.5` ortho / `15.8` focus), `AimVisuals`, `TestDummy` (`1F` + `2F` railing ragdoll drop), `PuddleSparkVfx` (`[E] ZAP PUDDLE`) in `greybox_vertical_slice.tscn`, `MinimalHud`
  - Tests: `tests/run_unit_tests.gd` (headless) + `--quit-after 5` full scene boot check
- **Locked Tier 1 Choices:**
  - **Accident Kill:** **Electrocuted Puddle** (blue electric arcs → x-ray skeleton flash → blackened smoking ragdoll; `is_accident = true`)
  - **Trap Gadget:** **Shock Tripwire** (doorframe silent KO)
  - **Mixamo Strategy:** Small 6-clip base set up front (`Idle`, `Walk`, `Crouch Walk`, `Aim/Shoot`, `Takedown`, `Collapse`)
  - **Keybinds:** Placeholder semantic `InputMap` actions; finalize ergonomics after mechanics exist
- **Next Step:** Playtest `greybox_vertical_slice.tscn` (`Cmd + B` in Godot 4.8) to verify ragdoll tumble off 2F railing, `13.5` diorama camera framing, and sparking puddle zap; retry NB3 Tier 1 layout ref (hit HTTP 503 earlier) or greybox the 3-route compound directly + add live `Guard.tscn` AI (`CoverPoint` peek/burst + flashlight sweep).
