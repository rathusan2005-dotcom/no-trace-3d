# ADR 0004 — Godot 4 Remaster in a Separate Repo, GDScript, and Neo-Noir Diorama Bar

- **Status:** Accepted
- **Date:** 2026-12-29

## Context
*No Trace* `v3.0.0` (Three.js + Vite + TypeScript) successfully proved the core stealth fantasy across 5 missions. However, further growth—dense multi-elevation compounds ("anti-sprint" sandboxes), skeletal animation with cover-lean and peek loops, `NavigationAgent3D` baking, volumetric lighting, per-room light switches, accident kills, and disguises—is now bottlenecked by hand-editing JSON geometry and building engine primitives in Three.js.

## Decision
1. **Separate Repository (`no-trace-2`):** Keep `no-trace` (`v3.0.0` Three.js) frozen as the shareable browser demo/archive. Build the Godot 4 sequel (**No Trace 2**) in a dedicated sibling repository (`~/Documents/GitHub/no-trace-2`), carrying over only audio MP3s, CC0 PBR textures, tuning constants, design docs, and story/lore copy.
2. **Language:** Use **strictly-typed GDScript** (no C# / .NET toolchain overhead) for fast iteration, clean scene signals, and agent-friendly diffs.
3. **Visual Bar:** Target the **Mission 4 neo-noir diorama render aesthetic**—crisp PBR roughness-masked puddles, volumetric floodlight/headlight cones, warm amber vs. cool cyan/slate split toning, glowing interior banks, stenciled typography, and clean ink-capped cutaway walls—dropping forced chunky pixelation as the default.
4. **Domain Rule Update (`No Trace`):** Discovered **Accident Kills** (`is_accident: true`) do **not** break `No Trace` or trigger global alarms; combat bodies, blood trails, and shot cameras remain **Evidence**.
5. **Input Architecture:** Build every mechanic against semantic Godot `InputMap` actions (`interact`, `takedown`, `disguise_swap`, `escort_cmd`, `focus`, etc.) and finalize physical keybinds *after* the full mechanics set is playable.
6. **Aiming & Focus Flick:** Always-on 3D cross-floor raycast aiming with a vertical drop-line snaps center-mass by default (knockout/kill). While locked onto an enemy and holding `focus`, flicking the mouse up/down toggles between **Head** (helmet break / instant lethal) and **Knees** (wound / limp / live bait).

## Consequences
- **Positive:** Clean git history, zero Vite/Godot toolchain collision, visual greyboxing and 1-click nav baking in the Godot editor, and a ruthless 3-tier feature scope (Tier 1 Vertical Slice first).
- **Negative:** Rendering, cutaway, collision, nav, visibility, and UI systems are rewritten idiomatically in Godot 4 rather than translated line-for-line from TypeScript.
