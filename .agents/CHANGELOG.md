# Changelog

## 🏆 Official Stable Releases
<!-- Consolidated vX.0.0, vX.Y.0, and post-stable vX.Y.Z hotfix entries -->

---

## 🧪 Active Beta & Iterative Updates
<!-- Ongoing vX.Y.0 BETA N entries (archived here after graduation) -->

### 🕵️ No Trace 2 v1.0.0 BETA 1 — Godot 4 Project Scaffold & Core Foundations — *2026-12-29*

Moving *No Trace* from a browser-bound Three.js prototype into **No Trace 2** on Godot 4 unlocks real 3D greyboxing, one-click navigation baking, skeletal Mixamo animations, volumetric lighting, and dense multi-elevation compounds without fighting hand-authored JSON boxes. Starting cleanly in a dedicated sibling repository keeps *No Trace* `v3.0.0` frozen as a shareable web demo while giving the sequel a disciplined, bloat-free architecture anchored to the Mission 4 neo-noir diorama render bar.

- ✨ **Carried-Over Assets & Design Locks**: Imported the normalized SFX/BGM MP3 library (`assets/audio/`), CC0 ambientCG PBR textures (`assets/textures/`), updated `GLOSSARY.md` (with `Accident Kill`, `Disguise`, `Enforcer`, and `Greybox`), [ADR 0004](docs/adr/0004-godot-4-remaster-new-repo-and-visual-bar.md), the mechanics spec, and both Mission 4 diorama reference renders.
- 🎨 **Diorama Starter Scene**: Added `scenes/maps/greybox_vertical_slice.tscn` with a fixed angled orthographic `Camera3D`, ACES Filmic `WorldEnvironment` with volumetric fog and subtle glow, cool moonlight vs. warm sodium-amber and cyan security lighting, and an initial 1F yard + 2F catwalk greybox layout with a wet-puddle marker.
- ⚙️ **Under the Hood**: Configured Godot 4.4 `project.godot` (`Forward Plus`, 7 physics layers, semantic `InputMap` actions with placeholder bindings), `TuningConfig` (`resources/default_tuning.tres` porting proven speed/noise/focus/hit-stop constants), autoloads (`GameState`, `NoiseBus`, `AudioManager`), and strictly-typed core systems (`NoTraceEvaluator`, `AimSolver` with Focus `HEAD`/`KNEES` flick, `FocusController`, and `ImpactFeel`).
