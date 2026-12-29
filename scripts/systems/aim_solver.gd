class_name AimSolver
extends RefCounted

## Orthographic cross-floor aiming solver + Focus-locked HEAD/KNEES flick.
##
## Priority 1: Direct 3D raycast hits an Enemy, Camera, AccidentHazard, or ExplosiveDrum
##             on any visible floor (snaps laser & upper body pitch to target point).
## Priority 2: Fallback to the player's horizontal floor plane (y = player_y).
##
## While locked on an enemy and holding `focus`, flicking mouse up/down toggles
## cleanly between HEAD (helmet break / instant lethal) and KNEES (wound / limp / bait)
## without losing horizontal target lock.

enum FocusZone {
	CENTER,
	HEAD,
	KNEES,
}

const TARGET_COLLISION_MASK: int = (1 << 2) | (1 << 3) | (1 << 4) | (1 << 5)
const RAY_LENGTH: float = 200.0

var locked_target: Node3D = null
var locked_world_point: Vector3 = Vector3.ZERO
var focus_zone: FocusZone = FocusZone.CENTER
var has_priority_lock: bool = false
var _flick_accum_y: float = 0.0


func resolve_aim(
	camera: Camera3D,
	mouse_pos: Vector2,
	player_y: float,
	space_state: PhysicsDirectSpaceState3D,
	focus_active: bool
) -> Dictionary:
	if focus_active and is_instance_valid(locked_target):
		return {
			"target": locked_target,
			"point": locked_world_point,
			"has_lock": true,
			"zone": focus_zone,
		}

	var ray_origin: Vector3 = camera.project_ray_origin(mouse_pos)
	var ray_dir: Vector3 = camera.project_ray_normal(mouse_pos)

	var query: PhysicsRayQueryParameters3D = PhysicsRayQueryParameters3D.create(
		ray_origin,
		ray_origin + ray_dir * RAY_LENGTH,
		TARGET_COLLISION_MASK
	)
	var hit: Dictionary = space_state.intersect_ray(query)
	if not hit.is_empty():
		var collider: Object = hit.get("collider")
		if collider is Node3D:
			locked_target = collider as Node3D
			locked_world_point = hit["position"]
			has_priority_lock = true
			if not focus_active:
				focus_zone = FocusZone.CENTER
				_flick_accum_y = 0.0
			return {
				"target": locked_target,
				"point": locked_world_point,
				"has_lock": true,
				"zone": focus_zone,
			}

	locked_target = null
	has_priority_lock = false
	focus_zone = FocusZone.CENTER
	_flick_accum_y = 0.0

	var plane_point: Vector3 = _intersect_horizontal_plane(ray_origin, ray_dir, player_y)
	locked_world_point = plane_point
	return {
		"target": null,
		"point": plane_point,
		"has_lock": false,
		"zone": FocusZone.CENTER,
	}


func apply_focus_flick(delta_y: float, threshold_px: float) -> FocusZone:
	if not has_priority_lock or not is_instance_valid(locked_target):
		focus_zone = FocusZone.CENTER
		_flick_accum_y = 0.0
		return focus_zone

	_flick_accum_y += delta_y
	if _flick_accum_y <= -threshold_px:
		focus_zone = FocusZone.HEAD
		_flick_accum_y = 0.0
	elif _flick_accum_y >= threshold_px:
		focus_zone = FocusZone.KNEES
		_flick_accum_y = 0.0
	return focus_zone


func clear_focus() -> void:
	focus_zone = FocusZone.CENTER
	_flick_accum_y = 0.0


func _intersect_horizontal_plane(ray_origin: Vector3, ray_dir: Vector3, plane_y: float) -> Vector3:
	if absf(ray_dir.y) < 0.0001:
		return Vector3(ray_origin.x, plane_y, ray_origin.z)
	var t: float = (plane_y - ray_origin.y) / ray_dir.y
	if t < 0.0:
		return Vector3(ray_origin.x, plane_y, ray_origin.z)
	return ray_origin + ray_dir * t
