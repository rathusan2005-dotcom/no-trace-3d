class_name GuardController
extends CharacterBody3D

## Full Tier 1 tactical guard AI using Swat.fbx + MixamoAnimator + MixamoRagdoll:
## - Patrol via NavigationAgent3D
## - Dynamic floor vision cone + Hitman-style Disguise & Enforcer suspicion meter
## - Per-room darkness reaction with weapon-mounted SpotLight3D sweeping +/-45 deg
## - Alert cover-seeking (CoverPoint Marker3Ds) + Duck -> Peek/Telegraph -> Burst -> Duck
## - NoiseBus & Evidence discovery (Accident Kills preserve NO TRACE)
## - Dragging & hiding support

enum State {
	PATROL,
	SUSPICIOUS,
	INVESTIGATING,
	ALERT,
	WOUNDED_KNEES,
	ELECTROCUTING,
	DOWNED,
	HIDDEN,
}

enum CombatPhase {
	SEEK_COVER,
	DUCK,
	PEEK,
	BURST,
}

@export var guard_id: String = ""
@export var guard_name: String = "OIS GUARD"
@export var faction: String = "meridian"
@export var is_civilian: bool = false
@export var floor_label: String = "1F"
@export var is_enforcer: bool = false
@export var patrol_points: Array[Vector3] = []
@export var allowed_disguise_tag: String = "technician"
@export var guards_restricted_zone: bool = false
@export var patrol_speed: float = 2.5
@export var investigate_speed: float = 3.2
@export var alert_speed: float = 4.8
@export var sight_range: float = 10.2
@export var sight_half_angle_deg: float = 36.0

var state: State = State.PATROL
var is_accident: bool = false
var is_non_lethal: bool = false
var suspicion: float = 0.0
var is_being_dragged: bool = false

var _model_root: Node3D
var _animator: MixamoAnimator
var _ragdoll: MixamoRagdoll
var _nav_agent: NavigationAgent3D
var _flashlight: SpotLight3D
var _vision_mesh: ImmediateMesh
var _vision_inst: MeshInstance3D
var _vision_mat: Material
var _vision_shader_mat: ShaderMaterial = null
var _vision_fallback_mat: StandardMaterial3D = null
var _ring_mat: StandardMaterial3D
var _laser_mesh: ImmediateMesh
var _laser_inst: MeshInstance3D
var _laser_mat: StandardMaterial3D
var _status_label: Label3D
var _arc_light: OmniLight3D
var _smoke_particles: GPUParticles3D
var _mesh_instances: Array[MeshInstance3D] = []
var _xray_mat: StandardMaterial3D
var _charred_mat: StandardMaterial3D

var _patrol_idx: int = 0
var _wait_timer: float = 0.0
var _investigate_target: Vector3 = Vector3.ZERO
var _investigate_timer: float = 0.0
var _sweep_phase: float = 0.0
var _base_yaw: float = 0.0
var _in_dark_room: bool = false
var _alert_lost_timer: float = 0.0
var _combat_phase: CombatPhase = CombatPhase.SEEK_COVER
var _combat_timer: float = 0.0
var _burst_shots_left: int = 0
var _cover_target: Vector3 = Vector3.ZERO
var _electrocute_timer: float = 0.0
var _evidence_reported: bool = false
var _last_seen_player_pos: Vector3 = Vector3.ZERO
var _player_ref: PlayerController = null
var _gravity: float = 18.0


func _ready() -> void:
	add_to_group("guards")
	collision_layer = 1 << 2  # Layer 3: Guard
	collision_mask = 1 | (1 << 6)  # World | Cover

	_model_root = get_node_or_null("SwatModel") as Node3D
	if _model_root != null:
		_collect_meshes(_model_root, _mesh_instances)
		_apply_guard_tint()
		_animator = MixamoAnimator.new()
		_animator.name = "MixamoAnimator"
		add_child(_animator)
		if _animator.setup(_model_root):
			_animator.play_state("idle_pistol", 0.05)

		_ragdoll = MixamoRagdoll.new()
		_ragdoll.name = "MixamoRagdoll"
		add_child(_ragdoll)
		_ragdoll.setup(_model_root)

	_nav_agent = NavigationAgent3D.new()
	_nav_agent.path_desired_distance = 0.55
	_nav_agent.target_desired_distance = 0.65
	_nav_agent.radius = 0.42
	_nav_agent.avoidance_enabled = false
	add_child(_nav_agent)

	_setup_flashlight()
	_setup_vision_cone()
	_setup_warning_laser()
	_setup_labels_and_fx()

	NoiseBus.noise_emitted.connect(_on_noise_emitted)
	_base_yaw = _model_root.rotation.y if _model_root != null else 0.0

	if patrol_points.size() > 0:
		call_deferred("_start_patrol_waypoint")


func _setup_flashlight() -> void:
	_flashlight = SpotLight3D.new()
	_flashlight.light_color = Color(0.92, 0.96, 1.0, 1.0)
	_flashlight.light_energy = 8.5
	_flashlight.light_volumetric_fog_energy = 2.8
	_flashlight.spot_range = 11.5
	_flashlight.spot_angle = 28.0
	_flashlight.shadow_enabled = false
	_flashlight.visible = true
	_flashlight.position = Vector3(0.0, 1.32, 0.45)
	_flashlight.rotation = Vector3(-0.08, PI, 0.0)
	if _model_root != null:
		_model_root.add_child(_flashlight)
	else:
		add_child(_flashlight)


func _setup_vision_cone() -> void:
	_vision_mesh = ImmediateMesh.new()
	_vision_inst = MeshInstance3D.new()
	_vision_inst.mesh = _vision_mesh
	_vision_inst.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var vision_shader: Shader = null
	if ResourceLoader.exists("res://assets/shaders/vision_cone.gdshader"):
		vision_shader = load("res://assets/shaders/vision_cone.gdshader") as Shader
	if vision_shader != null:
		_vision_shader_mat = ShaderMaterial.new()
		_vision_shader_mat.shader = vision_shader
		_vision_shader_mat.render_priority = 2
		_vision_shader_mat.set_shader_parameter("cone_color", Color(0.37, 0.76, 0.83, 1.0))
		_vision_shader_mat.set_shader_parameter("peak_alpha", 0.28)
		_vision_shader_mat.set_shader_parameter("edge_boost", 0.0)
		_vision_mat = _vision_shader_mat
	else:
		_vision_fallback_mat = StandardMaterial3D.new()
		_vision_fallback_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		_vision_fallback_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		_vision_fallback_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
		_vision_fallback_mat.render_priority = 2
		_vision_fallback_mat.albedo_color = Color(0.37, 0.76, 0.83, 0.28)
		_vision_mat = _vision_fallback_mat
	_ring_mat = StandardMaterial3D.new()
	_ring_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_ring_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_ring_mat.render_priority = 3
	_ring_mat.albedo_color = Color(0.32, 0.88, 1.0, 0.82)
	add_child(_vision_inst)

	# Crisp TorusMesh floor anchor ring under guard's feet (matches Ghost's NT1 readability)
	var foot_ring: MeshInstance3D = MeshInstance3D.new()
	foot_ring.name = "GuardFootRing"
	var torus: TorusMesh = TorusMesh.new()
	torus.inner_radius = 0.42
	torus.outer_radius = 0.50
	torus.rings = 18
	torus.ring_segments = 6
	foot_ring.mesh = torus
	foot_ring.position = Vector3(0.0, 0.055, 0.0)
	foot_ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	foot_ring.material_override = _ring_mat
	add_child(foot_ring)


func _setup_warning_laser() -> void:
	_laser_mesh = ImmediateMesh.new()
	_laser_inst = MeshInstance3D.new()
	_laser_inst.mesh = _laser_mesh
	_laser_inst.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_laser_mat = StandardMaterial3D.new()
	_laser_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_laser_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_laser_mat.albedo_color = Color(1.0, 0.20, 0.16, 0.92)
	add_child(_laser_inst)


func _setup_labels_and_fx() -> void:
	_status_label = Label3D.new()
	_status_label.position = Vector3(0.0, 2.22, 0.0)
	_status_label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	_status_label.font_size = 28
	_status_label.outline_size = 8
	_update_status_badge()
	add_child(_status_label)

	_arc_light = OmniLight3D.new()
	_arc_light.position = Vector3(0.0, 1.0, 0.0)
	_arc_light.light_color = Color(0.28, 0.88, 1.0, 1.0)
	_arc_light.light_energy = 0.0
	_arc_light.omni_range = 6.5
	add_child(_arc_light)

	_xray_mat = StandardMaterial3D.new()
	_xray_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_xray_mat.albedo_color = Color(0.88, 0.98, 1.0, 1.0)
	_xray_mat.emission_enabled = true
	_xray_mat.emission = Color(0.32, 0.92, 1.0, 1.0)
	_xray_mat.emission_energy_multiplier = 3.2

	_charred_mat = StandardMaterial3D.new()
	_charred_mat.albedo_color = Color(0.06, 0.06, 0.07, 1.0)
	_charred_mat.roughness = 0.95
	_charred_mat.metallic = 0.05

	_smoke_particles = _create_smoke_emitter()
	add_child(_smoke_particles)


func _start_patrol_waypoint() -> void:
	if patrol_points.size() > 0 and _nav_agent != null:
		_nav_agent.target_position = patrol_points[_patrol_idx]


func _physics_process(delta: float) -> void:
	if state == State.HIDDEN:
		return

	if _player_ref == null:
		_player_ref = get_tree().get_first_node_in_group("player") as PlayerController

	if state == State.ELECTROCUTING:
		_tick_electrocution(delta)
		return

	if state == State.DOWNED:
		_vision_mesh.clear_surfaces()
		_laser_mesh.clear_surfaces()
		if _ragdoll != null and _ragdoll.is_active:
			var hips_pos: Vector3 = _ragdoll.get_hips_world_position()
			_status_label.global_position = hips_pos + Vector3(0.0, 0.90, 0.0)
			_smoke_particles.global_position = hips_pos + Vector3(0.0, 0.15, 0.0)
		return

	if state == State.WOUNDED_KNEES:
		_vision_mesh.clear_surfaces()
		_laser_mesh.clear_surfaces()
		return

	if not is_on_floor():
		velocity.y -= _gravity * delta
	else:
		velocity.y = 0.0

	_scan_for_player(delta)
	_scan_for_evidence()

	match state:
		State.PATROL:
			_tick_patrol(delta)
		State.SUSPICIOUS:
			_tick_suspicious(delta)
		State.INVESTIGATING:
			_tick_investigate(delta)
		State.ALERT:
			_tick_alert(delta)

	move_and_slide()
	_draw_vision_cone()
	_update_status_badge()


func _tick_patrol(delta: float) -> void:
	_laser_mesh.clear_surfaces()
	if patrol_points.is_empty():
		velocity.x = 0.0
		velocity.z = 0.0
		if _animator != null:
			_animator.play_state("idle_pistol", 0.15)
		return

	if _wait_timer > 0.0:
		_wait_timer -= delta
		velocity.x = 0.0
		velocity.z = 0.0
		if _animator != null:
			_animator.play_state("idle_pistol", 0.15)
		if _wait_timer <= 0.0:
			_patrol_idx = (_patrol_idx + 1) % patrol_points.size()
			_nav_agent.target_position = patrol_points[_patrol_idx]
		return

	if _nav_agent.is_navigation_finished():
		_wait_timer = 1.6
		velocity.x = 0.0
		velocity.z = 0.0
		return

	_move_along_nav(patrol_speed, delta, "walk_pistol")


func _tick_suspicious(delta: float) -> void:
	velocity.x = 0.0
	velocity.z = 0.0
	_laser_mesh.clear_surfaces()
	if _animator != null:
		_animator.play_state("idle_pistol", 0.12)
	_face_point(_last_seen_player_pos, delta, 10.0)
	if suspicion <= 0.05:
		state = State.PATROL


func _tick_investigate(delta: float) -> void:
	_laser_mesh.clear_surfaces()
	if not _nav_agent.is_navigation_finished():
		_move_along_nav(investigate_speed, delta, "walk_pistol")
		_base_yaw = _model_root.rotation.y if _model_root != null else _base_yaw
		return

	# Reached investigation point: sweep left <-> right (+/-45 deg) with flashlight!
	velocity.x = 0.0
	velocity.z = 0.0
	if _animator != null:
		_animator.play_state("idle_pistol", 0.15)
	_investigate_timer += delta
	_sweep_phase += delta * 2.1
	if _model_root != null:
		var target_yaw: float = _base_yaw + sin(_sweep_phase) * deg_to_rad(45.0)
		_model_root.rotation.y = lerp_angle(_model_root.rotation.y, target_yaw, 1.0 - exp(-8.0 * delta))

	if _investigate_timer >= 4.5:
		_investigate_timer = 0.0
		_in_dark_room = false
		_flashlight.light_energy = 8.5
		state = State.PATROL
		_start_patrol_waypoint()


func _tick_alert(delta: float) -> void:
	if _player_ref == null or _player_ref.is_downed:
		_laser_mesh.clear_surfaces()
		velocity.x = 0.0
		velocity.z = 0.0
		return

	var sees_now: bool = _has_los_to_point(_player_ref.global_position + Vector3(0.0, 1.2, 0.0), sight_range * 1.35)
	if sees_now:
		_last_seen_player_pos = _player_ref.global_position
		_alert_lost_timer = 0.0
	else:
		_alert_lost_timer += delta
		if _alert_lost_timer > 9.0:
			_alert_lost_timer = 0.0
			_laser_mesh.clear_surfaces()
			state = State.INVESTIGATING
			_investigate_target = _last_seen_player_pos
			_nav_agent.target_position = _investigate_target
			_investigate_timer = 0.0
			return

	match _combat_phase:
		CombatPhase.SEEK_COVER:
			_laser_mesh.clear_surfaces()
			if _nav_agent.is_navigation_finished():
				_combat_phase = CombatPhase.DUCK
				_combat_timer = 1.15
				velocity.x = 0.0
				velocity.z = 0.0
			else:
				_move_along_nav(alert_speed, delta, "run_pistol")

		CombatPhase.DUCK:
			_laser_mesh.clear_surfaces()
			velocity.x = 0.0
			velocity.z = 0.0
			if _animator != null:
				_animator.play_state("crouch_idle", 0.12)
			_face_point(_last_seen_player_pos, delta, 12.0)
			_combat_timer -= delta
			if _combat_timer <= 0.0:
				_combat_phase = CombatPhase.PEEK
				_combat_timer = 0.55

		CombatPhase.PEEK:
			velocity.x = 0.0
			velocity.z = 0.0
			if _animator != null:
				_animator.play_state("idle_pistol", 0.10)
			_face_point(_last_seen_player_pos, delta, 16.0)
			_draw_warning_laser(_last_seen_player_pos + Vector3(0.0, 1.1, 0.0))
			_combat_timer -= delta
			if _combat_timer <= 0.0:
				_combat_phase = CombatPhase.BURST
				_burst_shots_left = 2
				_combat_timer = 0.05

		CombatPhase.BURST:
			velocity.x = 0.0
			velocity.z = 0.0
			_face_point(_last_seen_player_pos, delta, 16.0)
			_draw_warning_laser(_player_ref.global_position + Vector3(0.0, 1.1, 0.0))
			_combat_timer -= delta
			if _combat_timer <= 0.0:
				_fire_at_player()
				_burst_shots_left -= 1
				if _burst_shots_left > 0:
					_combat_timer = 0.24
				else:
					_combat_phase = CombatPhase.DUCK
					_combat_timer = 1.45


func _fire_at_player() -> void:
	if _player_ref == null or _player_ref.is_downed:
		return
	AudioManager.play_sfx("res://assets/audio/guard_shot_1.mp3", 0.06, 0.5)
	NoiseBus.emit_noise(global_position, 14.0, 0, self, true)
	if _has_los_to_point(_player_ref.global_position + Vector3(0.0, 1.1, 0.0), sight_range * 1.4):
		_player_ref.take_damage(1)


func _tick_electrocution(delta: float) -> void:
	_vision_mesh.clear_surfaces()
	_laser_mesh.clear_surfaces()
	_electrocute_timer += delta
	var strobe: bool = int(_electrocute_timer * 20.0) % 2 == 0
	if _electrocute_timer < 1.35:
		_arc_light.light_energy = 9.5 if strobe else 2.2
		_override_all_meshes(_xray_mat if strobe else null)
	else:
		_arc_light.light_energy = 0.0
		_override_all_meshes(_charred_mat)
		_smoke_particles.emitting = true
		state = State.DOWNED
		is_accident = true
		is_non_lethal = false
		collision_layer = 0
		collision_mask = 0
		if _ragdoll != null:
			_ragdoll.activate(Vector3(0.0, -0.15, 0.2), 0.65, AimSolver.FocusZone.CENTER)
		if is_civilian:
			GameState.evaluator.record_civilian_killed()
			_status_label.text = "COVENANT BROKEN — CIVILIAN!"
			_status_label.modulate = Color(1.0, 0.24, 0.20, 1.0)
		else:
			_status_label.text = "ACCIDENT KILL · NO TRACE OK"
			_status_label.modulate = Color(0.45, 0.95, 0.85, 1.0)


func _scan_for_player(delta: float) -> void:
	if _player_ref == null or _player_ref.is_downed:
		return

	var eff_range: float = 6.8 if _in_dark_room else (6.5 if is_enforcer and not _player_ref.active_disguise.is_empty() else sight_range)
	var player_pos: Vector3 = _player_ref.global_position + Vector3(0.0, 1.05, 0.0)
	var to_player: Vector3 = player_pos - (global_position + Vector3(0.0, 1.3, 0.0))
	var dist: float = to_player.length()
	var can_see: bool = false

	if dist <= eff_range and absf(to_player.y) < 5.0:
		var flat_to: Vector3 = Vector3(to_player.x, 0.0, to_player.z)
		if flat_to.length_squared() > 0.01:
			var fwd: Vector3 = _get_facing_forward()
			var angle_deg: float = rad_to_deg(acos(clampf(fwd.dot(flat_to.normalized()), -1.0, 1.0)))
			if angle_deg <= sight_half_angle_deg:
				can_see = _has_los_to_point(player_pos, eff_range + 1.0)

	if not can_see:
		if state != State.ALERT:
			suspicion = maxf(0.0, suspicion - delta * 0.45)
		return

	var vis: Dictionary = DisguiseRules.evaluate_visibility(
		_player_ref.active_disguise,
		allowed_disguise_tag,
		guards_restricted_zone,
		_player_ref.is_holstered,
		_player_ref.is_crouching,
		Input.is_action_pressed("sprint"),
		_player_ref.is_dragging_body(),
		is_enforcer
	)
	if bool(vis["blends_in"]):
		suspicion = maxf(0.0, suspicion - delta * 0.6)
		return

	_last_seen_player_pos = _player_ref.global_position
	var rate: float = float(vis["suspicion_rate"]) * lerpf(1.35, 0.65, clampf(dist / eff_range, 0.0, 1.0))
	suspicion = clampf(suspicion + rate * delta, 0.0, 1.0)

	if suspicion >= 1.0 and state != State.ALERT:
		enter_alert(_player_ref.global_position, true)
	elif suspicion >= 0.25 and state == State.PATROL:
		state = State.SUSPICIOUS


func _scan_for_evidence() -> void:
	for node: Node in get_tree().get_nodes_in_group("guards"):
		if node == self or not (node is GuardController):
			continue
		var other: GuardController = node as GuardController
		if other.state != State.DOWNED or other._evidence_reported:
			continue
		var body_pos: Vector3 = other.get_hips_world_position()
		var dist: float = global_position.distance_to(body_pos)
		if dist > sight_range * 0.9:
			continue
		var flat: Vector3 = Vector3(body_pos.x - global_position.x, 0.0, body_pos.z - global_position.z)
		if flat.length_squared() > 0.05:
			var angle_deg: float = rad_to_deg(acos(clampf(_get_facing_forward().dot(flat.normalized()), -1.0, 1.0)))
			if angle_deg <= sight_half_angle_deg and _has_los_to_point(body_pos + Vector3(0.0, 0.2, 0.0), sight_range):
				other._evidence_reported = true
				GameState.evaluator.record_body_discovered(other.is_accident)
				if other.is_accident:
					# Investigate industrial mishap calmly — NO global alarm, NO TRACE intact!
					_investigate_target = body_pos
					_nav_agent.target_position = body_pos
					_investigate_timer = 0.0
					if state == State.PATROL:
						state = State.INVESTIGATING
				else:
					_investigate_target = body_pos
					_nav_agent.target_position = body_pos
					_investigate_timer = 0.0
					_flashlight.visible = true
					state = State.INVESTIGATING

	for cam_node: Node in get_tree().get_nodes_in_group("security_cameras"):
		if not (cam_node is SecurityCamera):
			continue
		var cam: SecurityCamera = cam_node as SecurityCamera
		if not cam.is_shot_evidence or cam.evidence_reported:
			continue
		var cam_pos: Vector3 = cam.get_ground_position()
		var cam_dist: float = global_position.distance_to(cam_pos)
		if cam_dist > sight_range * 0.95:
			continue
		var seen_cam: bool = cam_dist <= 2.6
		if not seen_cam:
			var flat_cam: Vector3 = Vector3(cam_pos.x - global_position.x, 0.0, cam_pos.z - global_position.z)
			if flat_cam.length_squared() > 0.05:
				var cam_angle_deg: float = rad_to_deg(acos(clampf(_get_facing_forward().dot(flat_cam.normalized()), -1.0, 1.0)))
				if cam_angle_deg <= sight_half_angle_deg and _has_los_to_point(cam_pos + Vector3(0.0, 1.2, 0.0), sight_range):
					seen_cam = true
		if seen_cam:
			cam.evidence_reported = true
			GameState.evaluator.record_camera_discovered()
			dispatch_investigate(cam_pos)


func dispatch_investigate(world_pos: Vector3) -> void:
	if state in [State.DOWNED, State.HIDDEN, State.ELECTROCUTING, State.WOUNDED_KNEES, State.ALERT]:
		return
	_investigate_target = world_pos
	if _nav_agent != null:
		_nav_agent.target_position = world_pos
	_investigate_timer = 0.0
	_base_yaw = _model_root.rotation.y if _model_root != null else _base_yaw
	if _flashlight != null:
		_flashlight.visible = true
	state = State.INVESTIGATING


func set_patrol_points(new_pts: Array[Vector3]) -> void:
	patrol_points = new_pts.duplicate()
	_patrol_idx = 0
	_wait_timer = 0.0
	if state == State.PATROL and not patrol_points.is_empty() and _nav_agent != null:
		_nav_agent.target_position = patrol_points[0]


func enter_alert(last_pos: Vector3, propagate: bool = false) -> void:
	if state in [State.DOWNED, State.HIDDEN, State.ELECTROCUTING, State.WOUNDED_KNEES]:
		return
	state = State.ALERT
	suspicion = 1.0
	_last_seen_player_pos = last_pos
	_alert_lost_timer = 0.0
	GameState.evaluator.record_spotted()
	_pick_best_cover_point(last_pos)
	if propagate:
		for g: Node in get_tree().get_nodes_in_group("guards"):
			if g != self and g is GuardController:
				var og: GuardController = g as GuardController
				if og.global_position.distance_to(global_position) < 11.0 and og.state != State.ALERT:
					og.enter_alert(last_pos, false)


func _pick_best_cover_point(threat_pos: Vector3) -> void:
	var best_pt: Vector3 = Vector3.ZERO
	var found: bool = false
	var best_score: float = INF
	var space: PhysicsDirectSpaceState3D = get_world_3d().direct_space_state
	for cp: Node in get_tree().get_nodes_in_group("cover_points"):
		if not (cp is Node3D):
			continue
		var p: Vector3 = (cp as Node3D).global_position
		if absf(p.y - global_position.y) > 2.2:
			continue
		var d: float = p.distance_to(global_position)
		if d > 14.0 or p.distance_to(threat_pos) < 3.0:
			continue
		var q: PhysicsRayQueryParameters3D = PhysicsRayQueryParameters3D.create(
			p + Vector3(0.0, 0.9, 0.0),
			threat_pos + Vector3(0.0, 1.0, 0.0),
			1 | (1 << 6)
		)
		if not space.intersect_ray(q).is_empty():
			if d < best_score:
				best_score = d
				best_pt = p
				found = true

	if found:
		_cover_target = best_pt
		_nav_agent.target_position = _cover_target
		_combat_phase = CombatPhase.SEEK_COVER
	else:
		_combat_phase = CombatPhase.PEEK
		_combat_timer = 0.55


func on_room_lights_cut(room_center: Vector3, room_radius: float, switch_pos: Vector3) -> void:
	if state in [State.DOWNED, State.HIDDEN, State.ELECTROCUTING, State.WOUNDED_KNEES, State.ALERT]:
		return
	if global_position.distance_to(room_center) <= room_radius:
		_in_dark_room = true
		_flashlight.visible = true
		_flashlight.light_energy = 12.0
		_investigate_target = switch_pos
		_nav_agent.target_position = switch_pos
		_investigate_timer = 0.0
		state = State.INVESTIGATING


func _on_noise_emitted(origin: Vector3, radius: float, _floor_index: int, source: Node, is_gunshot: bool) -> void:
	if source == self or state in [State.DOWNED, State.HIDDEN, State.ELECTROCUTING, State.WOUNDED_KNEES, State.ALERT]:
		return
	var dist: float = global_position.distance_to(origin)
	if dist <= radius and (is_gunshot or absf(origin.y - global_position.y) < 3.5):
		_investigate_target = origin
		_nav_agent.target_position = origin
		_investigate_timer = 0.0
		_base_yaw = _model_root.rotation.y if _model_root != null else _base_yaw
		state = State.INVESTIGATING


func is_actively_alert() -> bool:
	return state == State.ALERT


func get_zone_world_point(zone: AimSolver.FocusZone) -> Vector3:
	match zone:
		AimSolver.FocusZone.HEAD:
			return global_position + Vector3(0.0, 1.56, 0.0)
		AimSolver.FocusZone.KNEES:
			return global_position + Vector3(0.0, 0.48, 0.0)
		_:
			var cy: float = 0.72 if state == State.WOUNDED_KNEES else 1.08
			return global_position + Vector3(0.0, cy, 0.0)


func get_hips_world_position() -> Vector3:
	if _ragdoll != null and _ragdoll.is_active:
		return _ragdoll.get_hips_world_position()
	return global_position + Vector3(0.0, 0.96, 0.0)


func apply_shot(zone: AimSolver.FocusZone, is_heavy: bool, shot_dir: Vector3 = Vector3.FORWARD) -> String:
	if state in [State.DOWNED, State.HIDDEN, State.ELECTROCUTING]:
		return "DOWN"
	if zone == AimSolver.FocusZone.KNEES and not is_heavy and state != State.WOUNDED_KNEES:
		state = State.WOUNDED_KNEES
		velocity = Vector3.ZERO
		_flashlight.visible = false
		if _animator != null:
			_animator.play_state("kneel_pistol", 0.12)
		_status_label.text = "WOUNDED (KNEES)"
		_status_label.modulate = Color(0.32, 0.95, 0.85, 1.0)
		return "WOUNDED"

	state = State.DOWNED
	is_accident = false
	is_non_lethal = false
	collision_layer = 0
	collision_mask = 0
	_flashlight.visible = false
	var kick: float = 4.6 if is_heavy else 1.6
	if _ragdoll != null:
		_ragdoll.activate(shot_dir, kick, zone)
	if is_civilian:
		GameState.evaluator.record_civilian_killed()
		_status_label.text = "COVENANT BROKEN — CIVILIAN!"
		_status_label.modulate = Color(1.0, 0.24, 0.20, 1.0)
	else:
		_status_label.text = "HEADSHOT" if zone == AimSolver.FocusZone.HEAD else (".45 KILL" if is_heavy else "DOWNED")
		_status_label.modulate = Color(1.0, 0.38, 0.28, 1.0)
	return "KILL"


func apply_takedown(from_dir: Vector3 = Vector3.FORWARD) -> bool:
	if state in [State.DOWNED, State.HIDDEN, State.ELECTROCUTING]:
		return false
	state = State.DOWNED
	is_accident = false
	is_non_lethal = true
	collision_layer = 0
	collision_mask = 0
	_flashlight.visible = false
	if _ragdoll != null:
		_ragdoll.activate(from_dir, 0.65, AimSolver.FocusZone.CENTER)
	_status_label.text = "NON-LETHAL CHOKE — HIDE" if is_civilian else "SILENT TAKEDOWN"
	_status_label.modulate = Color(0.55, 0.92, 1.0, 1.0)
	return true


func apply_tripwire_shock() -> bool:
	if state in [State.DOWNED, State.HIDDEN, State.ELECTROCUTING]:
		return false
	state = State.DOWNED
	is_accident = false
	is_non_lethal = true
	collision_layer = 0
	collision_mask = 0
	_flashlight.visible = false
	if _ragdoll != null:
		_ragdoll.activate(Vector3(0.0, -0.15, 0.2), 0.65, AimSolver.FocusZone.CENTER)
	if is_civilian:
		_status_label.text = "NON-LETHAL CHOKE — HIDE"
		_status_label.modulate = Color(0.55, 0.92, 1.0, 1.0)
	else:
		_status_label.text = "SHOCK TRIPWIRE KO"
		_status_label.modulate = Color(0.32, 0.95, 1.0, 1.0)
	return true


func trigger_electrocution() -> bool:
	if state in [State.DOWNED, State.HIDDEN, State.ELECTROCUTING]:
		return false
	state = State.ELECTROCUTING
	_electrocute_timer = 0.0
	_flashlight.visible = false
	_status_label.text = "⚡ ELECTROCUTING..."
	_status_label.modulate = Color(0.35, 0.92, 1.0, 1.0)
	if _animator != null:
		_animator.play_state("electrocuted", 0.06, 1.35, true)
	return true


func set_dragged(dragging: bool, anchor_pos: Vector3) -> void:
	is_being_dragged = dragging
	if dragging and state == State.DOWNED:
		global_position = global_position.lerp(anchor_pos, 0.35)


func mark_hidden() -> void:
	state = State.HIDDEN
	is_being_dragged = false
	_evidence_reported = true
	visible = false


func _move_along_nav(speed: float, delta: float, anim_name: String) -> void:
	var next_pos: Vector3 = _nav_agent.get_next_path_position()
	var dir: Vector3 = next_pos - global_position
	dir.y = 0.0
	if dir.length_squared() > 0.02:
		dir = dir.normalized()
		velocity.x = dir.x * speed
		velocity.z = dir.z * speed
		_face_point(next_pos, delta, 9.0)
		if _animator != null:
			_animator.play_state(anim_name, 0.14)
	else:
		velocity.x = 0.0
		velocity.z = 0.0


func _face_point(target_pos: Vector3, delta: float, turn_speed: float) -> void:
	if _model_root == null:
		return
	var d: Vector3 = target_pos - global_position
	d.y = 0.0
	if d.length_squared() > 0.01:
		var yaw: float = atan2(d.x, d.z)
		_model_root.rotation.y = lerp_angle(_model_root.rotation.y, yaw, 1.0 - exp(-turn_speed * delta))


func _get_facing_forward() -> Vector3:
	if _model_root == null:
		return Vector3.FORWARD
	return Vector3(sin(_model_root.rotation.y), 0.0, cos(_model_root.rotation.y))


func _has_los_to_point(target_pos: Vector3, max_dist: float) -> bool:
	var origin: Vector3 = global_position + Vector3(0.0, 1.35, 0.0)
	if origin.distance_to(target_pos) > max_dist:
		return false
	var q: PhysicsRayQueryParameters3D = PhysicsRayQueryParameters3D.create(origin, target_pos, 1 | (1 << 6))
	if not get_world_3d().direct_space_state.intersect_ray(q).is_empty():
		return false
	for smoke: Node in get_tree().get_nodes_in_group("smoke_clouds"):
		if smoke.has_method("blocks_segment") and bool(smoke.call("blocks_segment", origin, target_pos)):
			return false
	return true


func _draw_vision_cone() -> void:
	_vision_mesh.clear_surfaces()
	var range_d: float = 6.8 if _in_dark_room else sight_range
	var other_floor: bool = _is_other_floor()
	var alpha_mult: float = 0.32 if other_floor else 1.0

	var cone_col: Color = Color(0.37, 0.76, 0.83, 1.0)
	var peak_a: float = 0.28 * alpha_mult
	if state == State.ALERT:
		cone_col = Color(1.0, 0.20, 0.22, 1.0)
		peak_a = 0.50 * alpha_mult
	elif state == State.SUSPICIOUS or state == State.INVESTIGATING:
		cone_col = Color(1.0, 0.68, 0.22, 1.0)
		peak_a = 0.40 * alpha_mult
	var edge_boost: float = 0.25 if state == State.ALERT else 0.0

	if _vision_shader_mat != null:
		_vision_shader_mat.set_shader_parameter("cone_color", cone_col)
		_vision_shader_mat.set_shader_parameter("peak_alpha", peak_a)
		_vision_shader_mat.set_shader_parameter("edge_boost", edge_boost)
	elif _vision_fallback_mat != null:
		_vision_fallback_mat.albedo_color = Color(cone_col.r, cone_col.g, cone_col.b, peak_a)

	if state == State.ALERT:
		_ring_mat.albedo_color = Color(1.0, 0.24, 0.20, 0.92)
	elif state == State.SUSPICIOUS or state == State.INVESTIGATING:
		_ring_mat.albedo_color = Color(1.0, 0.76, 0.24, 0.88)
	elif is_enforcer:
		_ring_mat.albedo_color = Color(1.0, 1.0, 1.0, 0.85)
	else:
		_ring_mat.albedo_color = Color(0.28, 0.86, 1.0, 0.72 * alpha_mult)

	var fwd: Vector3 = _get_facing_forward()
	var base_ang: float = atan2(fwd.x, fwd.z)
	var half_rad: float = deg_to_rad(sight_half_angle_deg)
	var steps: int = 26
	var ray_origin: Vector3 = global_position + Vector3(0.0, 0.92, 0.0)
	var ray_mask: int = 1 | (1 << 6)

	var world: World3D = get_world_3d()
	var space: PhysicsDirectSpaceState3D = world.direct_space_state if world != null else null

	var smoke_centers: Array[Vector3] = []
	var smoke_radii: Array[float] = []
	var tree: SceneTree = get_tree()
	if tree != null:
		for smoke: Node in tree.get_nodes_in_group("smoke_clouds"):
			if smoke is SmokeCanister:
				var sc: SmokeCanister = smoke as SmokeCanister
				if sc.is_deployed and sc.cloud_radius > 0.0:
					var spos: Vector3 = sc.global_position if sc.is_inside_tree() else sc.position
					smoke_centers.append(spos + Vector3(0.0, 1.1, 0.0))
					smoke_radii.append(sc.cloud_radius)
			elif smoke is Node3D:
				var s3d: Node3D = smoke as Node3D
				var r_val: Variant = s3d.get("cloud_radius")
				var r: float = float(r_val) if r_val != null else 3.4
				if r > 0.0:
					smoke_centers.append(s3d.global_position + Vector3(0.0, 1.1, 0.0))
					smoke_radii.append(r)

	var sample_angles: Array[float] = []
	var sample_dists: Array[float] = []
	var sample_afs: Array[float] = []
	for i: int in (steps + 1):
		var frac: float = float(i) / float(steps)
		var af: float = lerpf(-1.0, 1.0, frac)
		var a_i: float = base_ang + lerpf(-half_rad, half_rad, frac)
		var dir: Vector3 = Vector3(sin(a_i), 0.0, cos(a_i))
		var hit_dist: float = range_d
		if space != null:
			var q: PhysicsRayQueryParameters3D = PhysicsRayQueryParameters3D.create(
				ray_origin,
				ray_origin + dir * range_d,
				ray_mask
			)
			var hit: Dictionary = space.intersect_ray(q)
			if not hit.is_empty():
				var hit_pos: Vector3 = hit["position"] as Vector3
				hit_dist = maxf(0.25, ray_origin.distance_to(hit_pos) - 0.08)
		for si: int in smoke_centers.size():
			hit_dist = _clip_ray_against_smoke(ray_origin, dir, hit_dist, smoke_centers[si], smoke_radii[si])
		sample_angles.append(a_i)
		sample_dists.append(hit_dist)
		sample_afs.append(af)

	var apex: Vector3 = Vector3(0.0, 0.06, 0.0)
	var denom_range: float = maxf(range_d, 0.1)

	_vision_mesh.surface_begin(Mesh.PRIMITIVE_TRIANGLES, _vision_mat)
	for i: int in steps:
		var a0: float = sample_angles[i]
		var a1: float = sample_angles[i + 1]
		var d0: float = sample_dists[i]
		var d1: float = sample_dists[i + 1]
		var af0: float = sample_afs[i]
		var af1: float = sample_afs[i + 1]
		var p0: Vector3 = Vector3(sin(a0) * d0, 0.06, cos(a0) * d0)
		var p1: Vector3 = Vector3(sin(a1) * d1, 0.06, cos(a1) * d1)
		_vision_mesh.surface_set_uv(Vector2(0.0, (af0 + af1) * 0.5))
		_vision_mesh.surface_add_vertex(apex)
		_vision_mesh.surface_set_uv(Vector2(d0 / denom_range, af0))
		_vision_mesh.surface_add_vertex(p0)
		_vision_mesh.surface_set_uv(Vector2(d1 / denom_range, af1))
		_vision_mesh.surface_add_vertex(p1)
	_vision_mesh.surface_end()


func _clip_ray_against_smoke(origin: Vector3, dir: Vector3, max_dist: float, center: Vector3, radius: float) -> float:
	var oc: Vector3 = origin - center
	var b: float = oc.dot(dir)
	var c: float = oc.length_squared() - radius * radius
	if c <= 0.0:
		return minf(max_dist, 0.35)
	if b >= 0.0:
		return max_dist
	var disc: float = b * b - c
	if disc < 0.0:
		return max_dist
	var t_entry: float = -b - sqrt(disc)
	if t_entry < 0.0:
		return max_dist
	return minf(max_dist, maxf(0.35, t_entry))


func _is_other_floor() -> bool:
	if _player_ref == null:
		return false
	return absf(global_position.y - _player_ref.global_position.y) > 1.8


func _draw_warning_laser(target_world: Vector3) -> void:
	_laser_mesh.clear_surfaces()
	var local_start: Vector3 = Vector3(0.0, 1.32, 0.0) + _get_facing_forward() * 0.45
	var local_end: Vector3 = to_local(target_world)
	_laser_mesh.surface_begin(Mesh.PRIMITIVE_LINES, _laser_mat)
	_laser_mesh.surface_add_vertex(local_start)
	_laser_mesh.surface_add_vertex(local_end)
	_laser_mesh.surface_end()


func _update_status_badge() -> void:
	var floor_prefix: String = "[%s] " % floor_label if _is_other_floor() else ""
	if state == State.ALERT:
		_status_label.text = "%s!" % floor_prefix
		_status_label.modulate = Color(1.0, 0.24, 0.20, 1.0)
	elif state == State.SUSPICIOUS or state == State.INVESTIGATING:
		_status_label.text = "%s?" % floor_prefix
		_status_label.modulate = Color(1.0, 0.78, 0.24, 1.0)
	elif is_enforcer:
		_status_label.text = "%s●" % floor_prefix
		_status_label.modulate = Color(1.0, 1.0, 1.0, 0.98)
	elif _is_other_floor():
		_status_label.text = floor_label
		_status_label.modulate = Color(0.52, 0.76, 0.92, 0.75)
	else:
		_status_label.text = ""


func _collect_meshes(n: Node, out: Array[MeshInstance3D]) -> void:
	if n is MeshInstance3D:
		out.append(n as MeshInstance3D)
	for c: Node in n.get_children():
		_collect_meshes(c, out)


func _apply_guard_tint() -> void:
	var body_mat: StandardMaterial3D = StandardMaterial3D.new()
	body_mat.roughness = 0.58
	body_mat.metallic = 0.22
	body_mat.rim_enabled = true
	body_mat.rim = 0.85
	body_mat.rim_tint = 0.35
	body_mat.emission_enabled = true
	body_mat.emission_energy_multiplier = 0.45

	var visor_mat: StandardMaterial3D = StandardMaterial3D.new()
	visor_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED

	if faction == "port_authority":
		body_mat.albedo_color = Color(0.20, 0.30, 0.44, 1.0)
		body_mat.emission = Color(0.08, 0.14, 0.24, 1.0)
		visor_mat.albedo_color = Color(2.4, 1.8, 0.6, 1.0) if is_enforcer else Color(0.90, 0.96, 1.0, 1.0)
	else:
		body_mat.albedo_color = Color(0.16, 0.17, 0.20, 1.0)
		body_mat.emission = Color(0.20, 0.08, 0.08, 1.0) if is_enforcer else Color(0.10, 0.11, 0.14, 1.0)
		visor_mat.albedo_color = Color(2.6, 2.5, 2.4, 1.0) if is_enforcer else Color(2.9, 0.34, 0.28, 1.0)

	for m: MeshInstance3D in _mesh_instances:
		if m.name == "Soldier_body":
			m.set_surface_override_material(0, body_mat)
		elif m.name == "Soldier_head":
			m.set_surface_override_material(0, body_mat)
			if m.get_surface_override_material_count() > 1:
				m.set_surface_override_material(1, visor_mat)


func _override_all_meshes(mat: Material) -> void:
	if mat == null:
		_apply_guard_tint()
		return
	for m: MeshInstance3D in _mesh_instances:
		for si: int in m.get_surface_override_material_count():
			m.set_surface_override_material(si, mat)


func _create_smoke_emitter() -> GPUParticles3D:
	var p: GPUParticles3D = GPUParticles3D.new()
	p.position = Vector3(0.0, 0.28, 0.25)
	p.emitting = false
	p.amount = 18
	p.lifetime = 1.8
	var pmat: ParticleProcessMaterial = ParticleProcessMaterial.new()
	pmat.direction = Vector3(0.0, 1.0, 0.0)
	pmat.spread = 22.0
	pmat.initial_velocity_min = 0.35
	pmat.initial_velocity_max = 0.85
	pmat.gravity = Vector3(0.0, 0.2, 0.0)
	pmat.scale_min = 0.14
	pmat.scale_max = 0.38
	p.process_material = pmat

	var sphere: SphereMesh = SphereMesh.new()
	sphere.radius = 0.18
	sphere.height = 0.36
	var smat: StandardMaterial3D = StandardMaterial3D.new()
	smat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	smat.albedo_color = Color(0.16, 0.17, 0.19, 0.42)
	smat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	sphere.material = smat
	p.draw_pass_1 = sphere
	return p
