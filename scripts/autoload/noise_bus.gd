extends Node

## Global acoustic bus for footsteps, gunshots, lures, traps, and light-switch cues.

signal noise_emitted(origin: Vector3, radius: float, floor_index: int, source: Node, is_gunshot: bool)


func emit_noise(
	origin: Vector3,
	radius: float,
	floor_index: int = 0,
	source: Node = null,
	is_gunshot: bool = false
) -> void:
	noise_emitted.emit(origin, radius, floor_index, source, is_gunshot)
