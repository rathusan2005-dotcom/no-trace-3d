# No Trace

A 2.5D tactical stealth game set in tight, modern guarded compounds, built around leaving zero evidence that an infiltration ever happened.

## Language

**Compound**:
A bounded, medium-sized modern location containing exterior yards, perimeter fencing, and one to two multi-floor buildings or warehouses.
_Avoid_: Level, arena, map, stage

**Infiltration**:
A single run through a Compound from entry to extraction.
_Avoid_: Match, session, mission attempt

**Primary Objective**:
A mandatory task inside a Compound (such as securing intel, neutralizing a target, or disabling a system) required before extraction opens.
_Avoid_: Quest, mission goal

**No Trace**:
The highest Infiltration rating: never spotted, no alarms triggered, and no disabled cameras, blood trails, or unhidden combat bodies discovered. Discovered **Accident Kills** do **not** break `No Trace`.
_Avoid_: Ghost, perfect stealth, silent assassin

**Unseen**:
An Infiltration rating where the player was never directly spotted, though guards discovered a combat body, blood trail, broken camera, or disturbance.
_Avoid_: Partial stealth, soft alert

**Compromised**:
An Infiltration rating where a guard or camera directly detected the player and triggered active search or combat.
_Avoid_: Loud, busted, failed

**Escalation State**:
A guard's current awareness phase (`Patrol`, `Suspicious`, `Investigating`, `Alert`) driven by direct sight, sound, or discovered evidence.
_Avoid_: Aggro level, wanted level, threat tier

**Evidence**:
Any persistent sign of an infiltration left behind in a Compound—such as an unhidden combat body, a blood trail, or a shot security camera—that raises a guard's Escalation State and breaks `No Trace` when discovered. Excludes **Accident Kills**.
_Avoid_: Clue, trace item

**Accident Kill**:
An engineered fatality (such as an electrocuted puddle, poisoned station, or overhead drop) that reads as an industrial mishap; guards still investigate the body, but it never triggers a global alarm or breaks `No Trace`.
_Avoid_: Environmental kill, sneaky kill

**Disguise**:
A zone-scoped uniform taken from an eligible downed NPC that lets the player blend past normal guards while holstered, standing/walking, not dragging a body, and inside permitted areas.
_Avoid_: Costume, outfit, stealth suit

**Enforcer**:
A designated high-alert NPC (marked with a white dot overhead) who can see through a matching **Disguise** and build suspicion at close range even when the player behaves normally.
_Avoid_: Spotter, detector guard

**Greybox**:
An untextured blockout of a Compound built with final floor heights, doorway widths, cover heights, patrol loops, and sightlines to verify layout and pacing before art and prop dressing.
_Avoid_: Draft map, placeholder level

**Hiding Spot**:
A concealed container or alcove (such as a dumpster, locker, dark container recess, or car trunk) where a neutralized body becomes permanently invisible to guards and cameras.
_Avoid_: Stash, storage box, closet

**Security Terminal**:
A control station inside a Compound's security room that silently disables linked cameras (and optionally unlocks restricted doors) without creating Evidence.
_Avoid_: Computer, hack panel, control box

**Lure**:
A thrown distraction (such as a coin or bolt) that creates a localized sound ring to draw nearby guards away from their patrol route.
_Avoid_: Decoy, bait item
