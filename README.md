# No Trace: Second Blood

2.5D tactical neo-noir diorama stealth game built in **Godot 4.8** (`Forward Plus`, fixed angled orthographic camera, strictly-typed GDScript).

Sibling archive: `../no-trace` (`v3.0.0` Three.js web demo, frozen).

## Getting Started

1. **Install Godot 4.4 (Standard, non-.NET):**
   ```bash
   brew install --cask godot
   ```
   *(Or download Godot 4.4 Standard from https://godotengine.org/download/macos/.)*
2. **Open the project:** Launch Godot → **Import** → select `project.godot`.
3. **Run the starter scene:** Press `F5` to launch `scenes/maps/greybox_vertical_slice.tscn`.

## Project Layout

```text
no-trace-2/
├── project.godot
├── GLOSSARY.md
├── docs/
│   ├── spec-mechanics-systems.md
│   ├── adr/0004-godot-4-remaster-new-repo-and-visual-bar.md
│   └── references/                  # Mission 4 diorama north-star renders
├── assets/
│   ├── audio/                       # Carried-over SFX + BGM stems (MP3)
│   ├── textures/                    # Carried-over CC0 ambientCG PBR textures
│   ├── models/                      # Mixamo rigs & modular props
│   └── shaders/                     # Cutaway ink-cap, puddle roughness, vol-light cones
├── resources/
│   └── default_tuning.tres          # Carried-over speed, noise, focus, hit-stop tuning
├── scenes/
│   ├── player/                      # Player.tscn (upcoming)
│   ├── guards/                      # Guard.tscn, DMSOfficer.tscn, CoverPoint.tscn
│   ├── interactables/               # Light switches, breakers, traps, accidents, disguises
│   ├── clusters/                    # 4-Rule Density Pass workspace prefabs
│   └── maps/greybox_vertical_slice.tscn
├── scripts/
│   ├── autoload/                    # GameState, NoiseBus, AudioManager
│   ├── resources/                   # TuningConfig
│   └── systems/                     # NoTraceEvaluator, AimSolver, FocusController, ImpactFeel
└── tests/                           # GUT (Godot Unit Test) headless suites
```

## Mixamo 6-Clip Starter Checklist (Tier 1)

Pull a single clean base humanoid rig from Mixamo (**without skin** for extra clips, **with skin** for the base rig) into `assets/models/`:

1. `Idle` (looping)
2. `Walk` (in-place, looping)
3. `Crouch Walk` (in-place, looping)
4. `Aim / Shoot` (pistol aiming & firing pose)
5. `Takedown` (fast silent rear takedown)
6. `Collapse` (knockout / drop to ground)

*Layer specialized clips (`Cover Lean`, `Limp`, `Kneel Surrender`, `Drag Body`) later as each mechanic lands.*

## Controls Note

All input bindings in `project.godot` use semantic `InputMap` action names (`interact`, `takedown`, `disguise_swap`, `escort_cmd`, `focus`, `equip_primary`, `equip_heavy`, `equip_utility`, `equip_trap`, etc.). Physical keys are **placeholders** and will be tuned after the core mechanics set is playable.
