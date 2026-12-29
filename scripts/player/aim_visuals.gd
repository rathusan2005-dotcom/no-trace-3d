class_name AimVisuals
extends Node3D

## Draws the live cover-aware 3D cross-floor aim laser (clips cleanly at blocking walls
## with a crimson X mark), vertical dashed drop-line for locked targets, and the
## HEAD / KNEES / CENTER diamond reticle.

var _mesh_instance: MeshInstance3D
var _mesh: ImmediateMesh
var _mat_laser: StandardMaterial3D
var _mat_drop: StandardMaterial3D
var _mat_reticle: StandardMaterial3D


func _ready() -> void:
	_mesh = ImmediateMesh.new()
	_mesh_instance = MeshInstance3D.new()
	_mesh_instance.mesh = _mesh
	_mesh_instance.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_mesh_instance)

	_mat_laser = _make_unshaded(Color(0.32, 0.85, 1.0, 0.90))
	_mat_drop = _make_unshaded(Color(0.62, 0.82, 0.95, 0.72))
	_mat_reticle = _make_unshaded(Color(1.0, 0.72, 0.24, 0.98))


func update_visuals(
	muzzle_world: Vector3,
	aim_world: Vector3,
	has_lock: bool,
	target_floor_y: float,
	focus_zone: AimSolver.FocusZone,
	is_heavy: bool,
	is_blocked: bool = false,
	hit_point: Vector3 = Vector3.ZERO
) -> void:
	_mesh.clear_surfaces()

	var end_world: Vector3 = hit_point if is_blocked else aim_world

	var laser_color: Color = Color(1.0, 0.72, 0.22, 0.94) if is_heavy else Color(0.26, 0.84, 1.0, 0.88)
	var reticle_color: Color = Color(1.0, 0.76, 0.26, 1.0)
	if is_blocked:
		laser_color = Color(0.95, 0.28, 0.22, 0.58)
		reticle_color = Color(1.0, 0.26, 0.20, 0.92)
	elif focus_zone == AimSolver.FocusZone.HEAD:
		laser_color = Color(1.0, 0.26, 0.22, 0.98)
		reticle_color = Color(1.0, 0.24, 0.22, 1.0)
	elif focus_zone == AimSolver.FocusZone.KNEES:
		laser_color = Color(0.25, 0.94, 0.82, 0.96)
		reticle_color = Color(0.25, 0.94, 0.82, 1.0)

	_mat_laser.albedo_color = laser_color
	_mat_reticle.albedo_color = reticle_color

	var local_muzzle: Vector3 = to_local(muzzle_world)
	var local_end: Vector3 = to_local(end_world)
	var local_aim: Vector3 = to_local(aim_world)

	# 1. Cover-clipped main aim laser line
	_mesh.surface_begin(Mesh.PRIMITIVE_LINES, _mat_laser)
	_mesh.surface_add_vertex(local_muzzle)
	_mesh.surface_add_vertex(local_end)
	if is_heavy and not is_blocked:
		var side: Vector3 = Vector3(0.0, 0.028, 0.0)
		_mesh.surface_add_vertex(local_muzzle + side)
		_mesh.surface_add_vertex(local_end + side)
		_mesh.surface_add_vertex(local_muzzle - side)
		_mesh.surface_add_vertex(local_end - side)
	_mesh.surface_end()

	# If blocked by a wall/cover/railing, draw a crisp crimson X right on the blocker.
	if is_blocked:
		var xr: float = 0.22
		_mesh.surface_begin(Mesh.PRIMITIVE_LINES, _mat_reticle)
		_mesh.surface_add_vertex(local_end + Vector3(-xr, -xr, 0.0))
		_mesh.surface_add_vertex(local_end + Vector3(xr, xr, 0.0))
		_mesh.surface_add_vertex(local_end + Vector3(-xr, xr, 0.0))
		_mesh.surface_add_vertex(local_end + Vector3(xr, -xr, 0.0))
		_mesh.surface_add_vertex(local_end + Vector3(0.0, -xr, -xr))
		_mesh.surface_add_vertex(local_end + Vector3(0.0, xr, xr))
		_mesh.surface_end()
		return

	if has_lock:
		# 2. Vertical dashed drop-line from locked 3D target point down to target's floor
		var drop_bottom: Vector3 = to_local(Vector3(aim_world.x, target_floor_y, aim_world.z))
		var total_h: float = local_aim.y - drop_bottom.y
		if total_h > 0.08:
			_mesh.surface_begin(Mesh.PRIMITIVE_LINES, _mat_drop)
			var dash: float = 0.16
			var gap: float = 0.11
			var cursor: float = 0.0
			while cursor < total_h:
				var y0: float = local_aim.y - cursor
				var y1: float = maxf(drop_bottom.y, y0 - dash)
				_mesh.surface_add_vertex(Vector3(local_aim.x, y0, local_aim.z))
				_mesh.surface_add_vertex(Vector3(local_aim.x, y1, local_aim.z))
				cursor += dash + gap
			_mesh.surface_end()

		# 3. Crisp 3D corner diamond reticle around the locked zone
		var r: float = 0.24 if focus_zone != AimSolver.FocusZone.CENTER else 0.18
		_mesh.surface_begin(Mesh.PRIMITIVE_LINES, _mat_reticle)
		var pts: Array[Vector3] = [
			local_aim + Vector3(0.0, r, 0.0),
			local_aim + Vector3(r, 0.0, 0.0),
			local_aim + Vector3(0.0, -r, 0.0),
			local_aim + Vector3(-r, 0.0, 0.0),
		]
		for i: int in 4:
			_mesh.surface_add_vertex(pts[i])
			_mesh.surface_add_vertex(pts[(i + 1) % 4])
		var pts_z: Array[Vector3] = [
			local_aim + Vector3(0.0, r, 0.0),
			local_aim + Vector3(0.0, 0.0, r),
			local_aim + Vector3(0.0, -r, 0.0),
			local_aim + Vector3(0.0, 0.0, -r),
		]
		for i: int in 4:
			_mesh.surface_add_vertex(pts_z[i])
			_mesh.surface_add_vertex(pts_z[(i + 1) % 4])
		var fr: float = 0.28
		_mesh.surface_add_vertex(drop_bottom + Vector3(-fr, 0.03, 0.0))
		_mesh.surface_add_vertex(drop_bottom + Vector3(fr, 0.03, 0.0))
		_mesh.surface_add_vertex(drop_bottom + Vector3(0.0, 0.03, -fr))
		_mesh.surface_add_vertex(drop_bottom + Vector3(0.0, 0.03, fr))
		_mesh.surface_end()
	else:
		var gr: float = 0.18
		_mesh.surface_begin(Mesh.PRIMITIVE_LINES, _mat_reticle)
		_mesh.surface_add_vertex(local_end + Vector3(-gr, 0.04, 0.0))
		_mesh.surface_add_vertex(local_end + Vector3(gr, 0.04, 0.0))
		_mesh.surface_add_vertex(local_end + Vector3(0.0, 0.04, -gr))
		_mesh.surface_add_vertex(local_end + Vector3(0.0, 0.04, gr))
		_mesh.surface_end()


func hide_laser() -> void:
	if _mesh != null:
		_mesh.clear_surfaces()


func _make_unshaded(col: Color) -> StandardMaterial3D:
	var mat: StandardMaterial3D = StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.albedo_color = col
	mat.no_depth_test = true
	return mat
