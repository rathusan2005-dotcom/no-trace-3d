class_name TuningConfig
extends Resource

## Proven stealth feel constants carried over from No Trace v3.0.0.
## Edit values on res://resources/default_tuning.tres in the Godot Inspector.

@export_group("Movement")
@export var player_walk_speed: float = 6.1
@export var player_crouch_speed: float = 3.2
@export var player_sprint_speed: float = 8.4

@export_group("Loadout & Noise")
@export var silenced_9mm_start_ammo: int = 6
@export var silenced_9mm_noise_radius: float = 4.2
@export var loud_45_start_ammo: int = 3
@export var loud_45_noise_radius: float = 16.0
@export var guard_drop_pickup_radius: float = 0.95
@export var guard_drop_grace_sec: float = 0.35
@export var dms_countdown_sec: float = 18.0

@export_group("Focus")
@export var focus_duration_calm_sec: float = 5.5
@export var focus_combat_drain_mult: float = 1.85
@export var focus_regen_delay_sec: float = 0.75
@export var focus_regen_duration_sec: float = 4.2
@export var focus_depleted_recovery: float = 0.22
@export var focus_flick_threshold_px: float = 28.0

@export_group("Impact Feel")
@export var hitstop_takedown_sec: float = 0.05
@export var hitstop_9mm_sec: float = 0.08
@export var hitstop_45_sec: float = 0.10
@export var sin_city_cooldown_sec: float = 0.36
