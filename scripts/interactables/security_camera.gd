class_name SecurityCamera
extends Node3D

## Sweeping compound CCTV camera with projected ground vision cone, smoke/cover LOS
## checks, disguise awareness, terminal disable (preserves No Trace), and shoot-to-cut
## evidence dispatch (dispatches nearest guard without instant global alarm).

enum State {
	ACTIVE,
	SUSPICIOUS,
	ALERT,
	DISABLED,
	SHOT,
}

@export var camera_id: String = "CAM 1"
@export var base_yaw_deg: float = 0.0
@export var sweep_half_angle_deg: float = 30.0
@export var sweep_speed: float = 0.65
@export var sight_range: float = 9.5
@export var cone_half_angle_deg: float = 24.0
@export var ground_y: float = 0.0
@export var is_restricted: bool = true
@export var allowed_disguise_tag: String = "port_security"

var state: State = State.ACTIVE
var is_shot_evidence: bool = false
var evidence_reported: bool = false
var suspicion: float = 0.0

var _sweep_phase: float = 0.0
var _current_local_yaw: float = 0.0
var _flicker_timer: float = 0.0
var _player_ref: Node3D = null

var _head_pivot: Node3D
var _body_meshes: Array[MeshInstance3D] = []
var _led_mat: StandardMaterial3D
var _spark_light: OmniLight3D
var _hitbox: StaticBody3D
var _cone_mesh: ImmediateMesh
var _cone_inst: MeshInstance3D
var _cone_mat: StandardMaterial3D


func _ready() -> void:
	add_to_group("security_cameras")
	_current_local_yaw = deg_to_rad(base_yaw_deg)
	_build_visuals()
	_build_hitbox()
	_build_vision_cone()
	_update_led_visuals()


func _build_visuals() -> void:
	var bracket_mat: StandardMaterial3D = StandardMaterial3D.new()
	bracket_mat.albedo_color = Color(0.11, 0.13, 0.16, 1.0)
	bracket_mat.roughness = 0.55
	bracket_mat.metallic = 0.65

	var arm: MeshInstance3D = MeshInstance3D.new()
	var arm_box: BoxMesh = BoxMesh.new()
	arm_box.size = Vector3(0.16, 0.16, 0.42)
	arm.mesh = arm_box
	arm.position = Vector3(0.0, 0.12, -0.14)
	arm.material_override = bracket_mat
	add_child(arm)
	_body_meshes.append(arm)

	var mount: MeshInstance3D = MeshInstance3D.new()
	var mount_box: BoxMesh = BoxMesh.new()
	mount_box.size = Vector3(0.28, 0.28, 0.10)
	mount.mesh = mount_box
	mount.position = Vector3(0.0, 0.14, -0.34)
	mount.material_override = bracket_mat
	add_child(mount)
	_body_meshes.append(mount)

	_head_pivot = Node3D.new()
	_head_pivot.name = "CameraHeadPivot"
	_head_pivot.rotation.y = _current_local_yaw
	add_child(_head_pivot)

	var housing: MeshInstance3D = MeshInstance3D.new()
	var hbox: BoxMesh = BoxMesh.new()
	hbox.size = Vector3(0.26, 0.20, 0.48)
	housing.mesh = hbox
	housing.position = Vector3(0.0, -0.02, 0.12)
	housing.rotation.x = 0.28
	var hmat: StandardMaterial3D = StandardMaterial3D.new()
	hmat.albedo_color = Color(0.16, 0.20, 0.25, 1.0)
	hmat.roughness = 0.48
	hmat.metallic = 0.52
	housing.material_override = hmat
	_head_pivot.add_child(housing)
	_body_meshes.append(housing)

	var lens_ring: MeshInstance3D = MeshInstance3D.new()
	var lcyl: CylinderMesh = CylinderMesh.new()
	lcyl.top_radius = 0.08
	lcyl.bottom_radius = 0.085
	lcyl.height = 0.12
	lcyl.radial_segments = 12
	lens_ring.mesh = lcyl
	lens_ring.position = Vector3(0.0, -0.09, 0.36)
	lens_ring.rotation.x = PI * 0.5 + 0.28
	lens_ring.material_override = bracket_mat
	_head_pivot.add_child(lens_ring)
	_body_meshes.append(lens_ring)

	var led: MeshInstance3D = MeshInstance3D.new()
	var lsphere: SphereMesh = SphereMesh.new()
	lsphere.radius = 0.055
	lsphere.height = 0.11
	led.mesh = lsphere
	led.position = Vector3(0.0, -0.08, 0.41)
	_led_mat = StandardMaterial3D.new()
	_led_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_led_mat.albedo_color = Color(0.26, 0.90, 1.0, 1.0)
	_led_mat.emission_enabled = true
	_led_mat.emission = Color(0.26, 0.90, 1.0, 1.0)
	_led_mat.emission_energy_multiplier = 2.4
	led.material_override = _led_mat
	_head_pivot.add_child(led)

	_spark_light = OmniLight3D.new()
	_spark_light.position = Vector3(0.0, -0.08, 0.30)
	_spark_light.light_color = Color(0.45, 0.92, 1.0, 1.0)
	_spark_light.light_energy = 0.0
	_spark_light.omni_range = 4.2
	add_child(_spark_light)


func _build_hitbox() -> void:
	_hitbox = StaticBody3D.new()
	_hitbox.name = "CameraHitbox"
	_hitbox.collision_layer = 1 << 4  # Layer 5: Camera
	_hitbox.collision_mask = 0
	_hitbox.add_to_group("security_cameras")
	_hitbox.set_meta("camera_owner", self)

	var col: CollisionShape3D = CollisionShape3D.new()
	var box: BoxShape3D = BoxShape3D.new()
	box.size = Vector3(0.68, 0.56, 0.68)
	col.shape = box
	col.position = Vector3(0.0, 0.0, 0.08)
	_hitbox.add_child(col)
	add_child(_hitbox)


func _build_vision_cone() -> void:
	_cone_mesh = ImmediateMesh.new()
	_cone_inst = MeshInstance3D.new()
	_cone_inst.name = "CameraVisionCone"
	_cone_inst.mesh = _cone_mesh
	_cone_inst.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

	_cone_mat = StandardMaterial3D.new()
	_cone_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_cone_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_cone_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	_cone_mat.render_priority = 2
	_cone_mat.albedo_color = Color(0.24, 0.86, 1.0, 0.22)
	add_child(_cone_inst)


func _physics_process(delta: float) -> void:
	if state == State.DISABLED:
		return

	if state == State.SHOT:
		_flicker_timer += delta
		var spark_on: bool = fmod(_flicker_timer, 1.6) < 0.09
		if _led_mat != null:
			_led_mat.albedo_color = Color(1.0, 0.52, 0.16, 1.0) if spark_on else Color(0.08, 0.08, 0.09, 1.0)
			_led_mat.emission = Color(1.0, 0.52, 0.16, 1.0) if spark_on else Color(0.0, 0.0, 0.0, 1.0)
			_led_mat.emission_energy_multiplier = 2.0 if spark_on else 0.0
		if _spark_light != null and _spark_light.light_energy < 1.5:
			_spark_light.light_energy = 1.2 if spark_on else 0.0
		return

	if state == State.ACTIVE:
		_sweep_phase += delta * sweep_speed
		_current_local_yaw = deg_to_rad(base_yaw_deg) + sin(_sweep_phase) * deg_to_rad(sweep_half_angle_deg)
	if _head_pivot != null:
		_head_pivot.rotation.y = _current_local_yaw

	_scan_for_player(delta)
	_update_led_visuals()
	_draw_vision_cone()


func _scan_for_player(delta: float) -> void:
	if _player_ref == null or not is_instance_valid(_player_ref):
		var tree: SceneTree = get_tree()
		if tree != null:
			_player_ref = tree.get_first_node_in_group("player") as Node3D
	if _player_ref == null or bool(_player_ref.get("is_downed")):
		if state != State.ALERT:
			suspicion = maxf(0.0, suspicion - delta * 0.5)
			if state == State.SUSPICIOUS and suspicion <= 0.05:
				state = State.ACTIVE
		return

	var ground_origin: Vector3 = get_ground_position()
	var player_pos: Vector3 = _player_ref.global_position
	var player_chest: Vector3 = player_pos + Vector3(0.0, 1.05, 0.0)
	var flat_to: Vector3 = Vector3(player_pos.x - ground_origin.x, 0.0, player_pos.z - ground_origin.z)
	var flat_dist: float = flat_to.length()
	var can_see: bool = false

	if flat_dist <= sight_range and absf(player_pos.y - ground_y) < 3.5:
		if flat_dist < 0.15:
			can_see = _has_clear_los(global_position, player_chest)
		else:
			var world_yaw: float = global_rotation.y + _current_local_yaw
			var fwd: Vector3 = Vector3(sin(world_yaw), 0.0, cos(world_yaw))
			var angle_deg: float = rad_to_deg(acos(clampf(fwd.dot(flat_to / flat_dist), -1.0, 1.0)))
			if angle_deg <= cone_half_angle_deg:
				can_see = _has_clear_los(global_position, player_chest)

	if not can_see:
		if state != State.ALERT:
			suspicion = maxf(0.0, suspicion - delta * 0.55)
			if state == State.SUSPICIOUS and suspicion <= 0.05:
				state = State.ACTIVE
		return

	var rate: float = 1.45
	if not is_restricted:
		var is_dragging: bool = _player_ref.has_method("is_dragging_body") and bool(_player_ref.call("is_dragging_body"))
		var vis: Dictionary = DisguiseRules.evaluate_visibility(
			str(_player_ref.get("active_disguise")),
			allowed_disguise_tag,
			false,
			bool(_player_ref.get("is_holstered")),
			bool(_player_ref.get("is_crouching")),
			Input.is_action_pressed("sprint"),
			is_dragging,
			false
		)
		if bool(vis["blends_in"]):
			if state != State.ALERT:
				suspicion = maxf(0.0, suspicion - delta * 0.6)
				if state == State.SUSPICIOUS and suspicion <= 0.05:
					state = State.ACTIVE
			return
		rate = float(vis["suspicion_rate"])

	var scaled_rate: float = rate * lerpf(1.35, 0.72, clampf(flat_dist / maxf(sight_range, 0.1), 0.0, 1.0))
	suspicion = clampf(suspicion + scaled_rate * delta, 0.0, 1.0)

	if suspicion >= 1.0 and state != State.ALERT:
		_trigger_camera_alert(_player_ref.global_position)
	elif suspicion >= 0.20 and state == State.ACTIVE:
		state = State.SUSPICIOUS


func _has_clear_los(from_pos: Vector3, to_pos: Vector3) -> bool:
	var tree: SceneTree = get_tree()
	if tree != null:
		for smoke: Node in tree.get_nodes_in_group("smoke_clouds"):
			if smoke.has_method("blocks_segment") and bool(smoke.call("blocks_segment", from_pos, to_pos)):
				return false

	var world: World3D = get_world_3d()
	if world == null:
		return true
	var q: PhysicsRayQueryParameters3D = PhysicsRayQueryParameters3D.create(
		from_pos,
		to_pos,
		1 | (1 << 6)  # World | Cover
	)
	return world.direct_space_state.intersect_ray(q).is_empty()


func _trigger_camera_alert(player_pos: Vector3) -> void:
	state = State.ALERT
	suspicion = 1.0

	var gs: Node = get_node_or_null("/root/GameState") if is_inside_tree() else null
	if gs != null:
		var ev_val: Variant = gs.get("evaluator")
		if ev_val is NoTraceEvaluator:
			(ev_val as NoTraceEvaluator).record_spotted()

	var audio: Node = get_node_or_null("/root/AudioManager") if is_inside_tree() else null
	if audio != null and audio.has_method("play_sfx"):
		audio.call("play_sfx", "res://assets/audio/radio_static.mp3", 0.04, -3.0)

	var nearest: Node3D = _find_nearest_living_guard(20.0, false)
	if nearest != null and nearest.has_method("enter_alert"):
		nearest.call("enter_alert", player_pos, true)


func apply_shot(_shot_dir: Vector3) -> String:
	if state == State.SHOT:
		return "CAMERA ALREADY DESTROYED"

	state = State.SHOT
	is_shot_evidence = true
	suspicion = 0.0
	_flicker_timer = 0.0

	if _hitbox != null:
		_hitbox.collision_layer = 0
	if _cone_mesh != null:
		_cone_mesh.clear_surfaces()
	if _cone_inst != null:
		_cone_inst.visible = false

	_apply_charred_visuals()

	if _spark_light != null:
		_spark_light.light_color = Color(0.45, 0.92, 1.0, 1.0)
		_spark_light.light_energy = 7.5
		if is_inside_tree():
			var tw: Tween = create_tween()
			tw.tween_property(_spark_light, "light_energy", 0.0, 0.22)

	var audio: Node = get_node_or_null("/root/AudioManager") if is_inside_tree() else null
	if audio != null and audio.has_method("play_sfx"):
		audio.call("play_sfx", "res://assets/audio/emp_zap.mp3", 0.06, 1.5)

	var nearest: Node3D = _find_nearest_living_guard(22.0, true)
	if nearest != null and nearest.has_method("dispatch_investigate"):
		nearest.call("dispatch_investigate", get_ground_position())

	return "CAMERA SHOT — GUARD DISPATCHED (EVIDENCE)"


func disable_via_terminal() -> void:
	if state == State.SHOT:
		return
	state = State.DISABLED
	is_shot_evidence = false
	suspicion = 0.0
	if _hitbox != null:
		_hitbox.collision_layer = 0
	if _cone_mesh != null:
		_cone_mesh.clear_surfaces()
	if _cone_inst != null:
		_cone_inst.visible = false
	_update_led_visuals()


func get_ground_position() -> Vector3:
	var p: Vector3 = global_position if is_inside_tree() else position
	return Vector3(p.x, ground_y, p.z)


func _find_nearest_living_guard(max_dist: float, non_alert_only: bool) -> Node3D:
	if not is_inside_tree():
		return null
	var tree: SceneTree = get_tree()
	if tree == null:
		return null
	var origin: Vector3 = get_ground_position()
	var best_guard: Node3D = null
	var best_dist: float = max_dist

	for node: Node in tree.get_nodes_in_group("guards"):
		if not (node is Node3D) or not node.has_method("enter_alert"):
			continue
		var g: Node3D = node as Node3D
		var st_val: Variant = g.get("state")
		if st_val != null and int(st_val) >= 4:
			continue
		if non_alert_only and g.has_method("is_actively_alert") and bool(g.call("is_actively_alert")):
			continue
		var d: float = g.global_position.distance_to(origin)
		if d <= best_dist:
			best_dist = d
			best_guard = g

	return best_guard


func _apply_charred_visuals() -> void:
	var charred: StandardMaterial3D = StandardMaterial3D.new()
	charred.albedo_color = Color(0.06, 0.06, 0.07, 1.0)
	charred.roughness = 0.96
	charred.metallic = 0.08
	for m: MeshInstance3D in _body_meshes:
		m.material_override = charred
	if _head_pivot != null:
		_head_pivot.rotation.x = 0.62


func _update_led_visuals() -> void:
	if _led_mat == null:
		return
	match state:
		State.ACTIVE:
			_led_mat.albedo_color = Color(0.26, 0.90, 1.0, 1.0)
			_led_mat.emission = Color(0.26, 0.90, 1.0, 1.0)
			_led_mat.emission_energy_multiplier = 2.4
		State.SUSPICIOUS:
			_led_mat.albedo_color = Color(1.0, 0.76, 0.22, 1.0)
			_led_mat.emission = Color(1.0, 0.74, 0.20, 1.0)
			_led_mat.emission_energy_multiplier = 2.8
		State.ALERT:
			_led_mat.albedo_color = Color(1.0, 0.22, 0.18, 1.0)
			_led_mat.emission = Color(1.0, 0.20, 0.16, 1.0)
			_led_mat.emission_energy_multiplier = 3.4
		_:
			_led_mat.albedo_color = Color(0.06, 0.07, 0.08, 1.0)
			_led_mat.emission = Color(0.0, 0.0, 0.0, 1.0)
			_led_mat.emission_energy_multiplier = 0.0


func _draw_vision_cone() -> void:
	if _cone_mesh == null or _cone_inst == null or not _cone_inst.visible:
		return
	_cone_mesh.clear_surfaces()

	var col: Color = Color(0.24, 0.86, 1.0, 0.22)
	if state == State.ALERT:
		col = Color(1.0, 0.22, 0.18, 0.34)
	elif state == State.SUSPICIOUS:
		col = Color(1.0, 0.74, 0.22, 0.30)
	_cone_mat.albedo_color = col

	var local_ground_y: float = (ground_y + 0.06) - global_position.y
	var apex: Vector3 = Vector3(0.0, local_ground_y, 0.0)
	var half_rad: float = deg_to_rad(cone_half_angle_deg)
	var steps: int = 16

	_cone_mesh.surface_begin(Mesh.PRIMITIVE_TRIANGLES, _cone_mat)
	for i: int in steps:
		var a0: float = _current_local_yaw - half_rad + (2.0 * half_rad) * (float(i) / float(steps))
		var a1: float = _current_local_yaw - half_rad + (2.0 * half_rad) * (float(i + 1) / float(steps))
		var p0: Vector3 = apex + Vector3(sin(a0) * sight_range, 0.0, cos(a0) * sight_range)
		var p1: Vector3 = apex + Vector3(sin(a1) * sight_range, 0.0, cos(a1) * sight_range)
		_cone_mesh.surface_add_vertex(apex)
		_cone_mesh.surface_add_vertex(p0)
		_cone_mesh.surface_add_vertex(p1)
	_cone_mesh.surface_end()
