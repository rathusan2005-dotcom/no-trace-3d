# Roadmap — No Trace 2

## Tier 1 — Vertical Slice / Greybox Core *(Prove First)*
- [x] Scaffold `no-trace-2` repo, carried-over audio/PBR textures, docs, and `project.godot`
- [x] Core typed foundations (`TuningConfig`, `GameState`, `NoiseBus`, `AudioManager`, `NoTraceEvaluator`, `AimSolver`, `FocusController`, `ImpactFeel`)
- [x] Install Godot 4.8 locally and open/verify `greybox_vertical_slice.tscn` + add headless unit tests (`tests/run_unit_tests.gd`)
- [x] Source Mixamo `Swat.fbx` + `Pistol_Handgun Locomotion Pack` + core clips (`12` clips loaded via `MixamoAnimator` w/ X/Z root-motion stripping)
- [x] Add `MixamoRagdoll` (`PhysicalBoneSimulator3D` w/ 11 limb capsules, directional shot impulse, and auto-settle) + `13.5` diorama ortho camera + `PuddleSparkVfx`
- [ ] Build `GreyboxVerticalSlice.tscn` (Rule of Three Routes, multi-elevation 1F/2F, 4-Rule Density Pass)
- [ ] Implement cutaway wall/roof ink-cap shader + fixed angled ortho `Camera3D` + live cross-floor drop-line aiming & Focus `HEAD`/`KNEES` flick
- [ ] Build `Player.tscn` (cover snap, one silent takedown, dual-caliber `9MM`/`.45`, Dynamic Extraction)
- [ ] Build `Guard.tscn` (`Patrol → Suspicious → Investigating → Alert`, `CoverPoint` peek/burst loop, active `±45°` flashlight sweep)
- [ ] Build `RoomLightSwitch.tscn` (per-room blackout + guard investigation)
- [ ] Build `AccidentHazard.tscn`: **Electrocuted Puddle** (blue arcs → x-ray skeleton flash → blackened smoking collapse)
- [ ] Build `DisguisePickup.tscn` + `Enforcer` white-dot suspicion rule
- [ ] Build `TrapGadget.tscn`: **Shock Tripwire** (doorframe silent KO)
- [ ] Mission 4 visual pass using `scenes/clusters/` prefabs, volumetric light cones, puddle roughness masks, and stenciled markings

## Tier 2 — Alpha Expansion *(After Tier 1 Feels Great)*
- [ ] Pre-Mission Planning Board (CAD blueprint overlay, entry point, dead-drop, limited attachments)
- [ ] Scavenged throwables (wrenches, coffee mugs, bricks, bottles) + limited pocket lures
- [ ] Remaining Accident Kills (`Poisoned Breakroom`, `Overhead Drop`) and Trap Gadgets (`Bear Trap / Snare`, `Proximity Mine`)
- [ ] Second takedown style (`Silent Choke` vs. `Instant Blade`)
- [ ] Armored Breachers + Snipers / Overwatch Spotter
- [ ] CCTV Hijack & permanent route tagging
- [ ] Missing-Partner radio callouts
- [ ] Indoor wet/blood bootprints + telegraphed Dynamic Rain Squalls
- [ ] Final keybind ergonomics pass (lock physical `InputMap` defaults)

## Tier 3 — Post-1.0 / Deferred
- [ ] K9 Handler / Guard Dog (separate rig, nav profile, smell-cone AI)
- [ ] Fake Radio Spoofing (beyond `DMS` countdown cancel)
- [ ] Full multi-slot weapon attachment matrix
