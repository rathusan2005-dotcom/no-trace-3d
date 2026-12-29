# Status — No Trace: Second Blood

- **Version:** `v1.0.0 BETA 1` (Godot 4.8, `Forward Plus`, strictly-typed GDScript)
- **Phase:** **Tier 1 Playable Vertical Slice Compound Complete (Greybox)** — all 3 routes, `5` live `GuardController` AI guards (patrol, vision cones, Disguise/Enforcer rules, darkness flashlight sweep, cover-seeking peek/burst), `AccidentPuddle` (zap by `[E]` or shoot cable!), `RoomLightSwitch`, `DisguisePickup`, `ShockTripwire`, `HidingSpot`s, `LureProjectile`, `ObjectiveTerminal_2F`, Dynamic `ExtractionZone`, `CutawayController`, runtime navmesh baking, and `42/42` passing headless tests.
- **Sibling Reference Archive:** `~/Documents/GitHub/no-trace` (`v3.0.0` Three.js web demo, untouched).
- **Remote:** `https://github.com/rathusan2005-dotcom/no-trace-second-blood` (`origin/main`)
- **Carried Over:** Full SFX + BGM MP3 library (`assets/audio/`), 19 CC0 PBR/decal/HDRI texture folders (`assets/textures/`), `GLOSSARY.md`, `docs/adr/0004-*.md`, `docs/spec-mechanics-systems.md`, Mission 4 diorama references, **plus NB3 Tier 1 reference (`docs/references/tier1-vertical-slice-ref.jpg`)**.
- **Core Scripts Ready:**
  - Autoloads: `GameState`, `NoiseBus`, `AudioManager`
  - Tuning Resource: `TuningConfig` (`resources/default_tuning.tres`)
  - Systems: `NoTraceEvaluator`, `AimSolver`, `FocusController`, `ImpactFeel`, `DisguiseRules`, `ExtractionRules`, `CutawayController`, `RuntimeNavBaker`, `MixamoAnimator` (`12` clips), `MixamoRagdoll` (`11` `PhysicalBone3D` capsules)
  - Interactables & Gadgets: `RoomLightSwitch`, `AccidentPuddle`, `DisguisePickup`, `ShockTripwire`, `HidingSpot`, `ObjectiveTerminal`, `ExtractionZone`, `LureProjectile`
  - Live Entities: `Player` (`scenes/player/player.tscn`, `3 HP`, lures, tripwire, disguise tint, drag/hide, flashlight), `Guard` (`scenes/guards/guard.tscn`), `OrthoFollowCamera` (`13.5` ortho / `15.8` focus), `AimVisuals`, `MinimalHud`
  - Tests: `tests/run_unit_tests.gd` (`42/42` passing) + `--quit-after 15` live scene boot check
- **Locked Tier 1 Choices:**
  - **Accident Kill:** **Electrocuted Puddle** (blue electric arcs → x-ray skeleton flash → blackened smoking ragdoll; `is_accident = true`)
  - **Trap Gadget:** **Shock Tripwire** (doorframe silent KO)
  - **Mixamo Strategy:** Small 6-clip base set up front (`Idle`, `Walk`, `Crouch Walk`, `Aim/Shoot`, `Takedown`, `Collapse`)
  - **Keybinds:** Placeholder semantic `InputMap` actions; finalize ergonomics after mechanics exist
- **Next Step:** Playtest all 3 routes in `greybox_vertical_slice.tscn` (`Cmd + B` in Godot 4.8), verify cover/ragdoll/disguise/light-switch/tripwire/extraction feel, then dress the verified compound into the **Mission 4 / NB3 diorama visual pass** (`scenes/clusters/` prefabs, PBR textures, puddle shaders, stenciled markings).
