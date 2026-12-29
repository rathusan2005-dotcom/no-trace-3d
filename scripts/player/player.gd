class_name PlayerController
extends CharacterBody3D

## Playable Tier 1 Ghost controller wired to Swat.fbx + MixamoAnimator,
## semantic InputMap actions, cross-floor AimSolver, Focus HEAD/KNEES flick,
## dual-caliber 9MM / .45, ImpactFeel hit-stop, and Electrocuted Puddle test trigger.

signal hud_updated(state: Dictionary)

@export var camera_path: NodePath
@export var aim_visuals_path: NodePath
@export var puddle_target_path: NodePath
@export var puddle_vfx_path: NodePath
@export var puddle_position: Vector3 = Vector3(-1.8, 0.02, 4.0)

var aim_solver: AimSolver = AimSolver.new()
var focus_ctrl: FocusController
var impact_feel: ImpactFeel

var is_crouching: bool = false
var is_heavy_equipped: bool = false
var is_holstered: bool = false
var ammo_9mm: int = 6
var ammo_45: int = 3

var _model_root: Node3D
var _animator: MixamoAnimator
var _camera: OrthoFollowCamera
var _aim_visuals: AimVisuals
var _muzzle_light: OmniLight3D
var _muzzle_timer: float = 0.0
var _takedown_lock_timer: float = 0.0
var _focus_active: bool = false
var _last_aim_result: Dictionary = {}
var _status_toast: String = ""
var _toast_timer: float = 0.0
var _gravity: float = 18.0


func _ready() -> void:
	collision_layer = 1 << 1        # Layer 2: Player
	collision_mask = 1 | (1 << 6)   # Layer 1: World | Layer 7: Cover

	var cfg: TuningConfig = GameState.tuning
	focus_ctrl = FocusController.new(cfg)
	impact_feel = ImpactFeel.new(cfg)
	ammo_9mm = cfg.silenced_9mm_start_ammo
	ammo_45 = cfg.loud_45_start_ammo

	_camera = get_node_or_null(camera_path) as OrthoFollowCamera
	if _camera != null:
		_camera.set_follow_target(self)

	_aim_visuals = get_node_or_null(aim_visuals_path) as AimVisuals

	_model_root = get_node_or_null("SwatModel") as Node3D
	if _model_root != null:
		_apply_ghost_tint(_model_root)
		_animator = MixamoAnimator.new()
		_animator.name = "MixamoAnimator"
		add_child(_animator)
		if _animator.setup(_model_root):
			_animator.play_state("idle_pistol", 0.05)

	_muzzle_light = OmniLight3D.new()
	_muzzle_light.position = Vector3(0.0, 1.32, 0.58)
	_muzzle_light.light_color = Color(1.0, 0.78, 0.36, 1.0)
	_muzzle_light.light_energy = 0.0
	_muzzle_light.omni_range = 6.0
	add_child(_muzzle_light)

	_push_hud()


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventMouseMotion and _focus_active:
		var mm: InputEventMouseMotion = event as InputEventMouseMotion
		aim_solver.apply_focus_flick(mm.relative.y, GameState.tuning.focus_flick_threshold_px)
		return

	if event.is_action_pressed("restart"):
		Engine.time_scale = 1.0
		GameState.reset_infiltration()
		get_tree().reload_current_scene()
	elif event.is_action_pressed("crouch"):
		is_crouching = not is_crouching
	elif event.is_action_pressed("equip_primary"):
		is_heavy_equipped = false
		is_holstered = false
		_show_toast("9MM SILENCED")
	elif event.is_action_pressed("equip_heavy"):
		is_heavy_equipped = true
		is_holstered = false
		_show_toast(".45 HEAVY")
	elif event.is_action_pressed("fire"):
		_try_fire()
	elif event.is_action_pressed("takedown"):
		_try_takedown()
	elif event.is_action_pressed("interact"):
		_try_interact()


func _physics_process(delta: float) -> void:
	var unscaled_dt: float = delta / maxf(Engine.time_scale, 0.04)

	var impact_state: Dictionary = impact_feel.update(unscaled_dt)
	var sim_scale: float = float(impact_state["sim_scale"])

	var want_focus: bool = Input.is_action_pressed("focus")
	var focus_state: Dictionary = focus_ctrl.update(want_focus, false, unscaled_dt)
	_focus_active = bool(focus_state["active"])
	if not _focus_active:
		aim_solver.clear_focus()

	var target_time_scale: float = sim_scale * (0.38 if _focus_active else 1.0)
	Engine.time_scale = maxf(0.04, target_time_scale)

	if _camera != null:
		_camera.set_focus_blend(float(focus_state["blend"]))

	if _muzzle_timer > 0.0:
		_muzzle_timer -= unscaled_dt
		if _muzzle_timer <= 0.0:
			_muzzle_light.light_energy = 0.0

	if _toast_timer > 0.0:
		_toast_timer -= unscaled_dt
		if _toast_timer <= 0.0:
			_status_toast = ""

	if _takedown_lock_timer > 0.0:
		_takedown_lock_timer -= unscaled_dt

	_update_movement(unscaled_dt)
	_update_aim_and_rotation(unscaled_dt)
	_update_animation()
	_push_hud()


func _exit_tree() -> void:
	Engine.time_scale = 1.0


func _update_movement(dt: float) -> void:
	var input_vec: Vector2 = Input.get_vector("move_left", "move_right", "move_forward", "move_back")
	var move_dir: Vector3 = Vector3.ZERO

	if _camera != null and input_vec.length_squared() > 0.001:
		var cam_basis: Basis = _camera.global_transform.basis
		var forward: Vector3 = -cam_basis.z
		forward.y = 0.0
		forward = forward.normalized()
		var right: Vector3 = cam_basis.x
		right.y = 0.0
		right = right.normalized()
		move_dir = (right * input_vec.x - forward * input_vec.y).normalized()

	var cfg: TuningConfig = GameState.tuning
	var sprinting: bool = Input.is_action_pressed("sprint") and not is_crouching and move_dir.length_squared() > 0.01
	var speed: float = cfg.player_crouch_speed if is_crouching else (cfg.player_sprint_speed if sprinting else cfg.player_walk_speed)
	if _takedown_lock_timer > 0.0:
		speed *= 0.2

	velocity.x = move_dir.x * speed
	velocity.z = move_dir.z * speed
	if not is_on_floor():
		velocity.y -= _gravity * dt
	else:
		velocity.y = 0.0

	move_and_slide()


func _update_aim_and_rotation(dt: float) -> void:
	if _camera == null:
		return

	var mouse_pos: Vector2 = get_viewport().get_mouse_position()
	var res: Dictionary = aim_solver.resolve_aim(
		_camera,
		mouse_pos,
		global_position.y + 0.05,
		get_world_3d().direct_space_state,
		_focus_active
	)

	var aim_point: Vector3 = res["point"]
	var target: Object = res["target"]
	var zone: AimSolver.FocusZone = res["zone"]
	var target_floor_y: float = global_position.y

	if target is TestDummy:
		var dummy: TestDummy = target as TestDummy
		aim_point = dummy.get_zone_world_point(zone)
		target_floor_y = dummy.global_position.y
	elif target is Node3D:
		target_floor_y = (target as Node3D).global_position.y

	res["point"] = aim_point
	_last_aim_result = res
	_camera.set_aim_world_point(aim_point)

	# Smoothly rotate Swat rig (+Z forward) toward the aim point.
	if _model_root != null:
		var to_aim: Vector3 = aim_point - global_position
		to_aim.y = 0.0
		if to_aim.length_squared() > 0.04:
			var desired_yaw: float = atan2(to_aim.x, to_aim.z)
			_model_root.rotation.y = lerp_angle(_model_root.rotation.y, desired_yaw, 1.0 - exp(-18.0 * dt))

	if _aim_visuals != null:
		if is_holstered:
			_aim_visuals.hide_laser()
		else:
			var muzzle_world: Vector3 = global_position + Vector3(0.0, 1.02 if is_crouching else 1.32, 0.0)
			if _model_root != null:
				var fwd: Vector3 = Vector3(sin(_model_root.rotation.y), 0.0, cos(_model_root.rotation.y))
				muzzle_world += fwd * 0.48
			_aim_visuals.update_visuals(
				muzzle_world,
				aim_point,
				bool(res["has_lock"]),
				target_floor_y,
				zone,
				is_heavy_equipped
			)


func _update_animation() -> void:
	if _animator == null or _takedown_lock_timer > 0.0:
		return

	var horiz_speed: float = Vector2(velocity.x, velocity.z).length()
	var moving: bool = horiz_speed > 0.25

	if is_crouching:
		_animator.play_state("crouch_walk" if moving else "crouch_idle", 0.14)
		return

	if not moving:
		_animator.play_state("idle_holstered" if is_holstered else "idle_pistol", 0.14)
		return

	var sprinting: bool = Input.is_action_pressed("sprint")
	if sprinting:
		_animator.play_state("run_pistol", 0.10, 1.15)
		return

	# Pick forward / backward / strafe clip relative to facing direction.
	if _model_root != null:
		var fwd: Vector3 = Vector3(sin(_model_root.rotation.y), 0.0, cos(_model_root.rotation.y))
		var right: Vector3 = Vector3(fwd.z, 0.0, -fwd.x)
		var vel_dir: Vector3 = Vector3(velocity.x, 0.0, velocity.z).normalized()
		var f_dot: float = vel_dir.dot(fwd)
		var r_dot: float = absf(vel_dir.dot(right))
		if r_dot > 0.72:
			_animator.play_state("strafe_pistol", 0.12)
		elif f_dot < -0.35:
			_animator.play_state("walk_back_pistol", 0.12)
		else:
			_animator.play_state("walk_pistol", 0.12)
	else:
		_animator.play_state("walk_pistol", 0.12)


func _try_fire() -> void:
	if is_holstered:
		is_holstered = false
		_show_toast("WEAPON DRAWN")
		return

	if is_heavy_equipped:
		if ammo_45 <= 0:
			AudioManager.play_sfx("res://assets/audio/dry_fire.mp3")
			_show_toast(".45 EMPTY")
			return
		ammo_45 -= 1
		AudioManager.play_sfx("res://assets/audio/guard_shot_1.mp3", 0.05, 1.5)
		NoiseBus.emit_noise(global_position, GameState.tuning.loud_45_noise_radius, 0, self, true)
		_muzzle_light.light_energy = 8.0
		_muzzle_timer = 0.06
		if _camera != null:
			_camera.add_trauma(0.55)
	else:
		if ammo_9mm <= 0:
			AudioManager.play_sfx("res://assets/audio/dry_fire.mp3")
			_show_toast("9MM EMPTY")
			return
		ammo_9mm -= 1
		AudioManager.play_sfx("res://assets/audio/silenced_pistol_1.mp3", 0.05, 0.0)
		NoiseBus.emit_noise(global_position, GameState.tuning.silenced_9mm_noise_radius, 0, self, true)
		_muzzle_light.light_energy = 3.2
		_muzzle_timer = 0.045
		if _camera != null:
			_camera.add_trauma(0.24)

	var target: Object = _last_aim_result.get("target")
	var zone: AimSolver.FocusZone = _last_aim_result.get("zone", AimSolver.FocusZone.CENTER)
	var aim_point: Vector3 = _last_aim_result.get("point", global_position + Vector3.FORWARD)
	var muzzle_world: Vector3 = global_position + Vector3(0.0, 1.02 if is_crouching else 1.32, 0.0)
	var shot_dir: Vector3 = (aim_point - muzzle_world).normalized()
	if shot_dir.length_squared() < 0.001:
		shot_dir = Vector3.FORWARD
	if target is TestDummy:
		var dummy: TestDummy = target as TestDummy
		var outcome: String = dummy.apply_shot(zone, is_heavy_equipped, shot_dir)
		if outcome == "KILL":
			impact_feel.trigger_gun_kill(is_heavy_equipped)
			_show_toast("HEADSHOT" if zone == AimSolver.FocusZone.HEAD else ("45 KILL" if is_heavy_equipped else "SILENCED KILL"))
		elif outcome == "WOUNDED":
			_show_toast("KNEE SHOT — WOUNDED")


func _try_takedown() -> void:
	var best_dummy: TestDummy = _find_nearest_dummy(2.6)
	if best_dummy == null:
		_show_toast("NO TARGET IN RANGE")
		return
	var fwd: Vector3 = Vector3.FORWARD
	if _model_root != null:
		fwd = Vector3(sin(_model_root.rotation.y), 0.0, cos(_model_root.rotation.y))
	if best_dummy.apply_takedown(fwd):
		_takedown_lock_timer = 0.9
		if _animator != null:
			_animator.play_state("takedown", 0.06, 2.2, true)
		AudioManager.play_sfx("res://assets/audio/takedown.mp3")
		impact_feel.trigger_takedown()
		if _camera != null:
			_camera.add_trauma(0.22)
		_show_toast("SILENT TAKEDOWN")


func _try_interact() -> void:
	var puddle_dummy: TestDummy = get_node_or_null(puddle_target_path) as TestDummy
	if puddle_dummy != null and puddle_dummy.state == TestDummy.State.STANDING:
		var dist: float = global_position.distance_to(puddle_position)
		if dist < 9.5:
			if puddle_dummy.trigger_electrocution():
				var puddle_vfx: PuddleSparkVfx = get_node_or_null(puddle_vfx_path) as PuddleSparkVfx
				if puddle_vfx != null:
					puddle_vfx.mark_used()
				_show_toast("⚡ PUDDLE ELECTROCUTED (ACCIDENT)")
				if _camera != null:
					_camera.add_trauma(0.32)
				return
	is_holstered = not is_holstered
	_show_toast("HOLSTERED" if is_holstered else "WEAPON DRAWN")


func _find_nearest_dummy(max_dist: float) -> TestDummy:
	var best: TestDummy = null
	var best_d: float = max_dist
	for node: Node in get_tree().get_nodes_in_group("guards"):
		if node is TestDummy:
			var d: TestDummy = node as TestDummy
			if d.state == TestDummy.State.DOWNED or d.state == TestDummy.State.ELECTROCUTING:
				continue
			var dist: float = global_position.distance_to(d.global_position)
			if dist < best_d:
				best_d = dist
				best = d
	return best


func _show_toast(msg: String) -> void:
	_status_toast = msg
	_toast_timer = 1.6


func _push_hud() -> void:
	var target: Object = _last_aim_result.get("target")
	var lock_text: String = ""
	if target is TestDummy:
		var dummy: TestDummy = target as TestDummy
		var zone: AimSolver.FocusZone = _last_aim_result.get("zone", AimSolver.FocusZone.CENTER)
		var zone_name: String = "CENTER"
		if zone == AimSolver.FocusZone.HEAD:
			zone_name = "HEAD"
		elif zone == AimSolver.FocusZone.KNEES:
			zone_name = "KNEES"
		lock_text = "LOCK: %s · %s" % [dummy.floor_label, zone_name]

	hud_updated.emit({
		"rating": GameState.evaluator.rating_label(),
		"weapon": "HOLSTERED" if is_holstered else (".45 HEAVY" if is_heavy_equipped else "9MM SILENCED"),
		"ammo": ammo_45 if is_heavy_equipped else ammo_9mm,
		"focus": focus_ctrl.concentration,
		"focus_active": _focus_active,
		"lock_text": lock_text,
		"toast": _status_toast,
		"crouching": is_crouching,
	})


func _apply_ghost_tint(root: Node) -> void:
	var meshes: Array[MeshInstance3D] = []
	_collect_meshes(root, meshes)

	var charcoal_mat: StandardMaterial3D = StandardMaterial3D.new()
	charcoal_mat.albedo_color = Color(0.11, 0.13, 0.16, 1.0)
	charcoal_mat.roughness = 0.62
	charcoal_mat.metallic = 0.25
	charcoal_mat.rim_enabled = true
	charcoal_mat.rim = 0.65
	charcoal_mat.rim_tint = 0.25
	charcoal_mat.emission_enabled = true
	charcoal_mat.emission = Color(0.03, 0.12, 0.18, 1.0)
	charcoal_mat.emission_energy_multiplier = 0.35

	var cyan_visor: StandardMaterial3D = StandardMaterial3D.new()
	cyan_visor.albedo_color = Color(0.24, 0.85, 1.0, 1.0)
	cyan_visor.emission_enabled = true
	cyan_visor.emission = Color(0.24, 0.88, 1.0, 1.0)
	cyan_visor.emission_energy_multiplier = 1.9

	for m: MeshInstance3D in meshes:
		if m.name == "Soldier_body":
			m.set_surface_override_material(0, charcoal_mat)
		elif m.name == "Soldier_head":
			m.set_surface_override_material(0, charcoal_mat)
			if m.get_surface_override_material_count() > 1:
				m.set_surface_override_material(1, cyan_visor)


func _collect_meshes(n: Node, out: Array[MeshInstance3D]) -> void:
	if n is MeshInstance3D:
		out.append(n as MeshInstance3D)
	for c: Node in n.get_children():
		_collect_meshes(c, out)
