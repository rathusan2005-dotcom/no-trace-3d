# Status — No Trace 2

- **Version:** `v1.0.0 BETA 1` (Godot 4.4, `Forward Plus`, strictly-typed GDScript)
- **Phase:** Initial repository scaffold & core foundations complete; ready for Godot editor verification and Tier 1 Greybox Vertical Slice.
- **Sibling Reference Archive:** `~/Documents/GitHub/no-trace` (`v3.0.0` Three.js web demo, untouched).
- **Carried Over:** Full SFX + BGM MP3 library (`assets/audio/`), 19 CC0 PBR/decal/HDRI texture folders (`assets/textures/`), `GLOSSARY.md`, `docs/adr/0004-*.md`, `docs/spec-mechanics-systems.md`, and Mission 4 diorama references (`docs/references/`).
- **Core Scripts Ready:**
  - Autoloads: `GameState`, `NoiseBus`, `AudioManager`
  - Tuning Resource: `TuningConfig` (`resources/default_tuning.tres`)
  - Systems: `NoTraceEvaluator`, `AimSolver`, `FocusController`, `ImpactFeel`
  - Starter Scene: `scenes/maps/greybox_vertical_slice.tscn`
- **Locked Tier 1 Choices:**
  - **Accident Kill:** **Electrocuted Puddle** (blue electric arcs → x-ray skeleton flash → blackened smoking collapse; `is_accident = true`)
  - **Trap Gadget:** **Shock Tripwire** (doorframe silent KO)
  - **Mixamo Strategy:** Small 6-clip base set up front (`Idle`, `Walk`, `Crouch Walk`, `Aim/Shoot`, `Takedown`, `Collapse`)
  - **Keybinds:** Placeholder semantic `InputMap` actions; finalize ergonomics after mechanics exist
- **Next Step:** Install Godot 4.4 (`brew install --cask godot`), attach GitHub remote, pull 6-clip Mixamo starter rig, and build out the **Tier 1 Greybox Vertical Slice** (`3` routes + 4-Rule Density Pass).
