extends Node3D

## Real 90-frame headless physics verification for MixamoRagdoll:
## Proves shot guards drop cleanly onto y=0 floor, stay grounded, and never fly/float.

var _frames: int = 0
var _guard_9mm: GuardController
var _guard_45: GuardController
var _spawn_9mm: Vector3 = Vector3(-2.5, 0.0, 0.0)
var _spawn_45: Vector3 = Vector3(2.5, 0.0, 0.0)
var _fired: bool = false


func _ready() -> void:
	# Flat solid floor at y = 0 (layer 1: World)
	var floor_body: StaticBody3D = StaticBody3D.new()
	floor_body.collision_layer = 1
	floor_body.collision_mask = 0
	var col: CollisionShape3D = CollisionShape3D.new()
	var box: BoxShape3D = BoxShape3D.new()
	box.size = Vector3(40.0, 1.0, 40.0)
	col.shape = box
	col.position = Vector3(0.0, -0.5, 0.0)
	floor_body.add_child(col)
	add_child(floor_body)

	var guard_ps: PackedScene = load("res://scenes/guards/guard.tscn") as PackedScene
	_guard_9mm = guard_ps.instantiate() as GuardController
	_guard_9mm.position = _spawn_9mm
	add_child(_guard_9mm)

	_guard_45 = guard_ps.instantiate() as GuardController
	_guard_45.position = _spawn_45
	add_child(_guard_45)


func _physics_process(_delta: float) -> void:
	_frames += 1
	if _frames == 3 and not _fired:
		_fired = true
		_guard_9mm.apply_shot(AimSolver.FocusZone.CENTER, false, Vector3.FORWARD)
		_guard_45.apply_shot(AimSolver.FocusZone.CENTER, true, Vector3.FORWARD)

	if _frames in [15, 45, 90]:
		var h9: Vector3 = _guard_9mm.get_hips_world_position()
		var h45: Vector3 = _guard_45.get_hips_world_position()
		print("Frame %2d | 9MM hips=%s | .45 hips=%s" % [_frames, str(h9), str(h45)])

	if _frames >= 95:
		var ok: bool = true
		for entry: Array in [
			["9MM", _guard_9mm.get_hips_world_position(), _spawn_9mm],
			[".45", _guard_45.get_hips_world_position(), _spawn_45],
		]:
			var label: String = str(entry[0])
			var hips: Vector3 = entry[1]
			var spawn: Vector3 = entry[2]
			var drift: float = Vector2(hips.x - spawn.x, hips.z - spawn.z).length()
			print("FINAL %-3s | hips.y=%.3f | horiz_drift=%.3fm" % [label, hips.y, drift])
			if hips.y < -0.25 or hips.y > 0.75:
				print("FAIL: %s hips.y=%.3f out of grounded range [-0.25, 0.75]" % [label, hips.y])
				ok = false
			if drift > 2.8:
				print("FAIL: %s horiz_drift=%.3fm > 2.8m" % [label, drift])
				ok = false
		print("RAGDOLL PHYSICS CHECK: %s" % ("PASS" if ok else "FAIL"))
		get_tree().quit(0 if ok else 1)
