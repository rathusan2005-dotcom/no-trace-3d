# No Trace: Second Blood — App Governance

> Inherits root workspace constitution (`~/Documents/GitHub/.agents/AGENTS.md`). Sibling reference archive: `~/Documents/GitHub/no-trace` (`v3.0.0` Three.js web demo, frozen).

## Vision
A tactical 2.5D neo-noir diorama stealth game built around leaving zero evidence that an infiltration ever happened (`No Trace`). Inspired by *Hitman* pure-stealth sandboxes & accident kills, *Splinter Cell* light/shadow tension, *Signalis* × *Disco Elysium* diorama framing, and *Door Kickers 2* readability.

## Tech Stack & Architecture
- **Engine:** `Godot 4.8` (`Forward Plus`, 3D, fixed angled orthographic camera, `NavigationAgent3D` / `NavigationRegion3D`, `WorldEnvironment` volumetric fog & glow).
- **Language:** Strictly-typed **GDScript** (`var x: float = 0.0`, typed signals, `Resource` tuning configs). No C# / .NET toolchain overhead.
- **Visual Bar:** Crisp stylized neo-noir 3D diorama matching `docs/references/mission4-diorama-4panel.jpg` — warm sodium-amber vs. cool cyan/slate split toning, volumetric `SpotLight3D` cones, roughness-masked puddle reflections, glowing interior banks, stenciled markings, and crisp dark ink-capped cutaway walls (no forced chunky pixelation).
- **Version Source of Truth:** `GameState.APP_VERSION` in `scripts/autoload/game_state.gd`.

## Core Invariants
1. **Updated `No Trace` Rule:** Bodies hidden in a `Hiding Spot` are permanently invisible. Unhidden combat bodies, blood trails, and shot cameras persist as `Evidence` and break `No Trace` when discovered. **Accident Kills** (`is_accident = true`) are still investigated by guards, but never trigger global alarms or break `No Trace`.
2. **Semantic `InputMap` Actions (Keybinds Deferred):** Every mechanic binds strictly to semantic `InputMap` action names (`interact`, `takedown`, `disguise_swap`, `escort_cmd`, `focus`, `equip_primary`, `equip_heavy`, `equip_utility`, `equip_trap`, `throw_lure`, `toggle_flashlight`, `toggle_blueprint`, etc.). Physical keybinds in `project.godot` are temporary placeholders finalized *after* all mechanics are playable.
3. **Cross-Floor Aiming + Focus Flick:** Standard aiming casts a 3D ray across visible floors (`Enemy`, `Camera`, `AccidentHazard`, `ExplosiveDrum` over floor plane) with a vertical drop-line, firing center-mass by default. While locked onto an enemy and holding `focus`, flicking the mouse up/down toggles between **`HEAD`** (helmet break / instant lethal) and **`KNEES`** (wound / limp / live bait) without dropping horizontal target lock.
4. **Disguise & Enforcer Rule:** Normal guards ignore a matching disguise only when weapon is holstered, standing/walking, not dragging a body, and inside permitted zones. **Enforcers** (white dot overhead) build suspicion at close range even on normal behavior.
5. **Anti-Bloat 3-Tier Scope:** Prove **Tier 1** (one dense greybox-to-dressed vertical slice Compound) before expanding into Tier 2 Alpha or Tier 3 Post-1.0 features.
6. **4-Rule Density Pass:** No barren room larger than `6 × 6m`; cluster props into workspace prefabs; layer non-colliding floor decals/mats; dress walls/ceilings with zero-footprint conduits, fixtures, and boards.

## Docs
- Domain vocabulary: `GLOSSARY.md`
- Mechanics blueprint: `docs/spec-mechanics-systems.md`
- Decisions: `docs/adr/0004-godot-4-remaster-new-repo-and-visual-bar.md`
- Visual references: `docs/references/`

## Changelog & Folio Auto-Sync
- Format every entry in `.agents/CHANGELOG.md` strictly as:
  `### 🕵️ No Trace 2 vX.Y.Z — Title — *YYYY-MM-DD*` or `### 🕵️ No Trace 2 vX.Y.Z BETA N — Title — *YYYY-MM-DD*` (integer `N` only; no trailing tags after the date).
- Whenever a release or beta updates `.agents/CHANGELOG.md`, run `cd ~/Documents/GitHub/folio && npm run publish:journal` so the entry syncs into Folio and deploys to Vercel.
