class_name PlayerController
extends CharacterBody3D

## Playable Tier 1 Ghost controller wired to Swat.fbx + MixamoAnimator,
## semantic InputMap actions, cross-floor AimSolver, Focus HEAD/KNEES flick,
## dual-caliber 9MM / .45, ImpactFeel hit-stop, Fragile HP (3), Disguise tint swap,
## Pocket Lures ([Q]), Shock Tripwire ([4]), Body Drag/Hide ([E]), Personal Flashlight ([L]),
## and smart Context Interact prompts.

signal hud_updated(state: Dictionary)

@export var camera_path: NodePath
@export var aim_visuals_path: NodePath
@export var starting_lures: int = 2
@export var starting_smoke: int = 2
@export var starting_tripwires: int = 1

var aim_solver: AimSolver = AimSolver.new()
var focus_ctrl: FocusController
var impact_feel: ImpactFeel

var max_hp: int = 3
var hp: int = 3
var is_downed: bool = false
var is_crouching: bool = false
var is_heavy_equipped: bool = false
var is_holstered: bool = false
var active_disguise: String = ""
var ammo_9mm: int = 6
var ammo_45: int = 3
var lures_left: int = 2
var smoke_left: int = 2
var tripwires_left: int = 1
var trap_mode: bool = false
var flashlight_on: bool = false

var _model_root: Node3D
var _animator: MixamoAnimator
var _camera: OrthoFollowCamera
var _aim_visuals: AimVisuals
var _muzzle_light: OmniLight3D
var _flashlight: SpotLight3D
var _muzzle_timer: float = 0.0
var _takedown_lock_timer: float = 0.0
var _focus_active: bool = false
var _sin_city_strength: float = 0.0
var in_cover: bool = false
var cover_normal: Vector3 = Vector3.ZERO
var _last_aim_result: Dictionary = {}
var _shot_blocked: bool = false
var _shot_hit_point: Vector3 = Vector3.ZERO
var _status_toast: String = ""
var _toast_timer: float = 0.0
var _dragged_guard: GuardController = null
var _gravity: float = 18.0


func _ready() -> void:
	add_to_group("player")
	collision_layer = 1 << 1        # Layer 2: Player
	collision_mask = 1 | (1 << 6)   # Layer 1: World | Layer 7: Cover

	var cfg: TuningConfig = GameState.tuning
	focus_ctrl = FocusController.new(cfg)
	impact_feel = ImpactFeel.new(cfg)
	ammo_9mm = cfg.silenced_9mm_start_ammo
	ammo_45 = cfg.loud_45_start_ammo
	lures_left = starting_lures
	smoke_left = starting_smoke
	tripwires_left = starting_tripwires

	_camera = get_node_or_null(camera_path) as OrthoFollowCamera
	if _camera != null:
		_camera.set_follow_target(self)

	_aim_visuals = get_node_or_null(aim_visuals_path) as AimVisuals

	_model_root = get_node_or_null("SwatModel") as Node3D
	if _model_root != null:
		_apply_outfit_tint()
		_animator = MixamoAnimator.new()
		_animator.name = "MixamoAnimator"
		add_child(_animator)
		if _animator.setup(_model_root):
			_animator.play_state("idle_pistol", 0.05)

		_flashlight = SpotLight3D.new()
		_flashlight.light_color = Color(0.92, 0.96, 1.0, 1.0)
		_flashlight.light_energy = 7.0
		_flashlight.light_volumetric_fog_energy = 2.0
		_flashlight.spot_range = 14.0
		_flashlight.spot_angle = 28.0
		_flashlight.position = Vector3(0.0, 1.32, 0.45)
		_flashlight.rotation = Vector3(-0.08, PI, 0.0)
		_flashlight.visible = false
		_model_root.add_child(_flashlight)

	_muzzle_light = OmniLight3D.new()
	_muzzle_light.position = Vector3(0.0, 1.32, 0.58)
	_muzzle_light.light_color = Color(1.0, 0.78, 0.36, 1.0)
	_muzzle_light.light_energy = 0.0
	_muzzle_light.omni_range = 6.0
	add_child(_muzzle_light)

	# Crisp subtle cyan ground ring under Ghost so silhouette pops in dark Prussian shadows (NT1 parity)
	var ring: MeshInstance3D = MeshInstance3D.new()
	var torus: TorusMesh = TorusMesh.new()
	torus.inner_radius = 0.43
	torus.outer_radius = 0.50
	torus.rings = 20
	torus.ring_segments = 6
	ring.mesh = torus
	ring.position = Vector3(0.0, 0.05, 0.0)
	ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var rmat: StandardMaterial3D = StandardMaterial3D.new()
	rmat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	rmat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	rmat.albedo_color = Color(0.28, 0.90, 1.0, 0.85)
	ring.material_override = rmat
	add_child(ring)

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
		return

	if is_downed or GameState.infiltration_complete:
		return

	if event.is_action_pressed("crouch"):
		is_crouching = not is_crouching
	elif event.is_action_pressed("equip_primary"):
		trap_mode = false
		if not is_heavy_equipped and not is_holstered:
			is_holstered = true
			_show_toast("HOLSTERED")
		else:
			is_heavy_equipped = false
			is_holstered = false
			_show_toast("9MM SILENCED")
	elif event.is_action_pressed("equip_heavy"):
		trap_mode = false
		if is_heavy_equipped and not is_holstered:
			is_holstered = true
			_show_toast("HOLSTERED")
		else:
			is_heavy_equipped = true
			is_holstered = false
			_show_toast(".45 HEAVY")
	elif event.is_action_pressed("equip_utility"):
		_throw_smoke()
	elif event.is_action_pressed("equip_trap"):
		if tripwires_left <= 0:
			_show_toast("NO TRIPWIRES LEFT")
		elif trap_mode:
			_place_tripwire()
		else:
			trap_mode = true
			_show_toast("TRIPWIRE READY — LMB OR [4] TO PLACE")
	elif event.is_action_pressed("toggle_flashlight"):
		flashlight_on = not flashlight_on
		if _flashlight != null:
			_flashlight.visible = flashlight_on
		_show_toast("FLASHLIGHT ON" if flashlight_on else "FLASHLIGHT OFF")
	elif event.is_action_pressed("throw_lure"):
		_throw_lure()
	elif event.is_action_pressed("disguise_swap"):
		_try_disguise_swap()
	elif event.is_action_pressed("fire"):
		if trap_mode:
			_place_tripwire()
		else:
			_try_fire()
	elif event.is_action_pressed("takedown"):
		_try_takedown()
	elif event.is_action_pressed("interact"):
		_try_interact()


func _physics_process(delta: float) -> void:
	var unscaled_dt: float = delta / maxf(Engine.time_scale, 0.04)

	if not is_downed and not GameState.infiltration_complete:
		GameState.elapsed_sec += unscaled_dt

	var impact_state: Dictionary = impact_feel.update(unscaled_dt)
	var sim_scale: float = float(impact_state["sim_scale"])
	_sin_city_strength = float(impact_state["sin_city"])

	var want_focus: bool = Input.is_action_pressed("focus") and not is_downed and not GameState.infiltration_complete
	var focus_state: Dictionary = focus_ctrl.update(want_focus, _any_guard_alert(), unscaled_dt)
	_focus_active = bool(focus_state["active"])
	if not _focus_active:
		aim_solver.clear_focus()

	var target_time_scale: float = sim_scale * (0.38 if _focus_active else 1.0)
	Engine.time_scale = maxf(0.04, target_time_scale)

	if _camera != null:
		_camera.set_focus_blend(float(focus_state["blend"]))
		_camera.set_sin_city(_sin_city_strength)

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

	if not is_downed and not GameState.infiltration_complete:
		_update_movement(unscaled_dt)
		_update_cover_snap()
		_update_dragged_body()
		_update_aim_and_rotation(unscaled_dt)
		_update_animation()

	_push_hud()


func _exit_tree() -> void:
	Engine.time_scale = 1.0


func take_damage(amount: int) -> void:
	if is_downed or GameState.infiltration_complete:
		return
	hp = maxi(0, hp - amount)
	if _camera != null:
		_camera.add_trauma(0.55)
	_show_toast("HIT! (%d/%d HP)" % [hp, max_hp])
	if hp <= 0:
		is_downed = true
		_dragged_guard = null
		if _animator != null:
			_animator.play_state("dying", 0.08, 1.1, true)
		_show_toast("DOWNED — PRESS [R] TO RESTART")


func is_dragging_body() -> bool:
	return _dragged_guard != null and is_instance_valid(_dragged_guard)


func hide_dragged_body() -> bool:
	if not is_dragging_body():
		return false
	_dragged_guard.mark_hidden()
	_dragged_guard = null
	return true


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
	var sprinting: bool = Input.is_action_pressed("sprint") and not is_crouching and not is_dragging_body() and move_dir.length_squared() > 0.01
	var speed: float = cfg.player_crouch_speed if (is_crouching or is_dragging_body()) else (cfg.player_sprint_speed if sprinting else cfg.player_walk_speed)
	if _takedown_lock_timer > 0.0:
		speed *= 0.2

	velocity.x = move_dir.x * speed
	velocity.z = move_dir.z * speed
	if not is_on_floor():
		velocity.y -= _gravity * dt
	else:
		velocity.y = 0.0

	move_and_slide()

	if move_dir.length_squared() > 0.05 and sprinting:
		NoiseBus.emit_noise(global_position, 6.2, 0, self, false)


func _update_dragged_body() -> void:
	if not is_dragging_body():
		return
	var anchor: Vector3 = global_position - _get_facing_forward() * 0.9
	_dragged_guard.set_dragged(true, anchor)


func _update_cover_snap() -> void:
	in_cover = false
	cover_normal = Vector3.ZERO
	if not is_crouching or is_dragging_body():
		return
	var space: PhysicsDirectSpaceState3D = get_world_3d().direct_space_state
	var origin: Vector3 = global_position + Vector3(0.0, 0.65, 0.0)
	var best_dist: float = 0.72
	for dir: Vector3 in [
		Vector3.FORWARD, Vector3.BACK, Vector3.LEFT, Vector3.RIGHT,
		Vector3(1, 0, 1).normalized(), Vector3(-1, 0, 1).normalized(),
		Vector3(1, 0, -1).normalized(), Vector3(-1, 0, -1).normalized(),
	]:
		var q: PhysicsRayQueryParameters3D = PhysicsRayQueryParameters3D.create(origin, origin + dir * best_dist, 1 | (1 << 6))
		var hit: Dictionary = space.intersect_ray(q)
		if not hit.is_empty():
			var d: float = origin.distance_to(hit["position"])
			if d < best_dist:
				best_dist = d
				in_cover = true
				cover_normal = (hit["normal"] as Vector3)
				cover_normal.y = 0.0
				cover_normal = cover_normal.normalized()


func _compute_muzzle_world(aim_point: Vector3) -> Vector3:
	var base: Vector3 = global_position + Vector3(0.0, 0.88 if is_crouching else 1.38, 0.0) + _get_facing_forward() * 0.48
	# Subtle lateral corner-peek lean when crouched in cover so Ghost fires around edges cleanly.
	if in_cover and cover_normal.length_squared() > 0.1:
		var tangent: Vector3 = Vector3(-cover_normal.z, 0.0, cover_normal.x)
		var to_aim: Vector3 = aim_point - global_position
		var side_sign: float = 1.0 if to_aim.dot(tangent) >= 0.0 else -1.0
		base += tangent * (0.28 * side_sign)
		base.y = maxf(base.y, global_position.y + 1.06)
	return base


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

	if target != null and target.has_method("get_zone_world_point"):
		aim_point = target.get_zone_world_point(zone)
		target_floor_y = (target as Node3D).global_position.y
	elif target is Node3D:
		target_floor_y = (target as Node3D).global_position.y

	res["point"] = aim_point
	_last_aim_result = res
	_camera.set_aim_world_point(aim_point)

	if _model_root != null:
		var to_aim: Vector3 = aim_point - global_position
		to_aim.y = 0.0
		if to_aim.length_squared() > 0.04:
			var desired_yaw: float = atan2(to_aim.x, to_aim.z)
			_model_root.rotation.y = lerp_angle(_model_root.rotation.y, desired_yaw, 1.0 - exp(-18.0 * dt))

	if _aim_visuals != null:
		if is_holstered or trap_mode:
			_shot_blocked = false
			_aim_visuals.hide_laser()
		else:
			var muzzle_world: Vector3 = _compute_muzzle_world(aim_point)
			var los: Dictionary = _check_ballistic_los(muzzle_world, aim_point)
			_shot_blocked = bool(los["blocked"])
			_shot_hit_point = los["hit_point"]
			_aim_visuals.update_visuals(
				muzzle_world,
				aim_point,
				bool(res["has_lock"]),
				target_floor_y,
				zone,
				is_heavy_equipped,
				_shot_blocked,
				_shot_hit_point
			)


func _update_animation() -> void:
	if _animator == null or _takedown_lock_timer > 0.0:
		return

	var horiz_speed: float = Vector2(velocity.x, velocity.z).length()
	var moving: bool = horiz_speed > 0.25

	if is_crouching or is_dragging_body():
		_animator.play_state("crouch_walk" if moving else "crouch_idle", 0.14)
		return

	if not moving:
		_animator.play_state("idle_holstered" if is_holstered else "idle_pistol", 0.14)
		return

	if Input.is_action_pressed("sprint"):
		_animator.play_state("run_pistol", 0.10, 1.15)
		return

	var fwd: Vector3 = _get_facing_forward()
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
	var muzzle_world: Vector3 = _compute_muzzle_world(aim_point)
	var shot_dir: Vector3 = (aim_point - muzzle_world).normalized()
	if shot_dir.length_squared() < 0.001:
		shot_dir = Vector3.FORWARD

	# Real ballistic LOS check — NEVER shoot through walls, containers, or railings!
	var los: Dictionary = _check_ballistic_los(muzzle_world, aim_point)
	if bool(los["blocked"]):
		var hit_pos: Vector3 = los["hit_point"]
		_spawn_wall_impact_spark(hit_pos)
		AudioManager.play_sfx("res://assets/audio/bullet_impact.mp3", 0.06, 0.5)
		_show_toast("SHOT BLOCKED BY COVER")
		return

	if target != null and target is Node and (target as Node).is_in_group("accident_hazards"):
		var puddle: AccidentPuddle = (target as Node).get_meta("puddle_owner") as AccidentPuddle
		if puddle != null:
			_show_toast(puddle.trigger_zap())
			return

	if target != null and target is Node:
		var target_node: Node = target as Node
		if target_node.has_meta("camera_owner"):
			var cam: SecurityCamera = target_node.get_meta("camera_owner") as SecurityCamera
			if cam != null:
				_show_toast(cam.apply_shot(shot_dir))
				return
		if target is SecurityCamera:
			_show_toast((target as SecurityCamera).apply_shot(shot_dir))
			return

	if target != null and target.has_method("apply_shot"):
		var outcome: String = str(target.apply_shot(zone, is_heavy_equipped, shot_dir))
		if outcome == "KILL":
			impact_feel.trigger_gun_kill(is_heavy_equipped)
			_show_toast("HEADSHOT" if zone == AimSolver.FocusZone.HEAD else (".45 KILL" if is_heavy_equipped else "SILENCED KILL"))
		elif outcome == "WOUNDED":
			_show_toast("KNEE SHOT — WOUNDED")


func _check_ballistic_los(muzzle_world: Vector3, target_world: Vector3) -> Dictionary:
	var dist: float = muzzle_world.distance_to(target_world)
	if dist < 0.08:
		return {"blocked": false, "hit_point": target_world}
	var dir: Vector3 = (target_world - muzzle_world) / dist
	# Pull endpoint slightly short of target surface so a target flush with a wall isn't false-blocked.
	var q_end: Vector3 = muzzle_world + dir * maxf(0.05, dist - 0.14)
	var q: PhysicsRayQueryParameters3D = PhysicsRayQueryParameters3D.create(
		muzzle_world,
		q_end,
		1 | (1 << 6)  # Layer 1: World | Layer 7: Cover
	)
	var hit: Dictionary = get_world_3d().direct_space_state.intersect_ray(q)
	if not hit.is_empty():
		return {"blocked": true, "hit_point": hit["position"]}
	return {"blocked": false, "hit_point": target_world}


func _spawn_wall_impact_spark(pos: Vector3) -> void:
	var spark: OmniLight3D = OmniLight3D.new()
	spark.light_color = Color(1.0, 0.78, 0.34, 1.0)
	spark.light_energy = 5.5
	spark.omni_range = 3.2
	get_tree().current_scene.add_child(spark)
	spark.global_position = pos
	var tw: Tween = create_tween()
	tw.tween_property(spark, "light_energy", 0.0, 0.12)
	tw.tween_callback(spark.queue_free)


func _try_takedown() -> void:
	var best: Node3D = _find_nearest_standing_guard(2.5)
	if best == null:
		_show_toast("NO TARGET IN TAKEDOWN RANGE")
		return
	if best.has_method("apply_takedown") and bool(best.apply_takedown(_get_facing_forward())):
		_takedown_lock_timer = 0.85
		if _animator != null:
			_animator.play_state("takedown", 0.06, 2.2, true)
		AudioManager.play_sfx("res://assets/audio/takedown.mp3")
		impact_feel.trigger_takedown()
		if _camera != null:
			_camera.add_trauma(0.22)
		_show_toast("SILENT TAKEDOWN")


func _try_interact() -> void:
	var interactable: Node3D = _find_nearest_interactable(2.8)
	if interactable != null:
		var msg: String = str(interactable.interact(self))
		if not msg.is_empty():
			_show_toast(msg)
		return

	if is_dragging_body():
		_dragged_guard.set_dragged(false, _dragged_guard.global_position)
		_dragged_guard = null
		_show_toast("BODY DROPPED")
		return

	var downed: GuardController = _find_nearest_downed_guard(2.4)
	if downed != null:
		_dragged_guard = downed
		_show_toast("DRAGGING BODY — [E] DROP OR HIDE")
		return

	is_holstered = not is_holstered
	_show_toast("HOLSTERED" if is_holstered else "WEAPON DRAWN")


func _try_disguise_swap() -> void:
	var best_pickup: DisguisePickup = null
	var best_d: float = 2.6
	for n: Node in get_tree().get_nodes_in_group("disguise_pickups"):
		if n is DisguisePickup:
			var p: DisguisePickup = n as DisguisePickup
			if not p.can_take():
				continue
			var d: float = global_position.distance_to(p.global_position)
			if d < best_d:
				best_d = d
				best_pickup = p
	if best_pickup == null:
		_show_toast("NO DISGUISE NEARBY")
		return
	var got: String = best_pickup.take()
	if not got.is_empty():
		active_disguise = got
		is_holstered = true
		_apply_outfit_tint()
		_show_toast("DISGUISE: %s (HOLSTERED)" % got.to_upper())


func _throw_lure() -> void:
	if lures_left <= 0:
		_show_toast("NO LURES LEFT")
		return
	lures_left -= 1
	var target_pos: Vector3 = _last_aim_result.get("point", global_position + _get_facing_forward() * 6.0)
	var lure: LureProjectile = LureProjectile.new()
	get_tree().current_scene.add_child(lure)
	lure.launch(global_position + Vector3(0.0, 1.25, 0.0), Vector3(target_pos.x, global_position.y + 0.05, target_pos.z))
	_show_toast("LURE THROWN (%d LEFT)" % lures_left)


func _throw_smoke() -> void:
	if smoke_left <= 0:
		_show_toast("NO SMOKE LEFT")
		return
	smoke_left -= 1
	var raw_pt: Variant = _last_aim_result.get("point", global_position + _get_facing_forward() * 6.0)
	var target_pos: Vector3 = raw_pt as Vector3 if raw_pt is Vector3 else global_position + _get_facing_forward() * 6.0
	var smoke: SmokeCanister = SmokeCanister.new()
	get_tree().current_scene.add_child(smoke)
	smoke.launch(global_position + Vector3(0.0, 1.25, 0.0), Vector3(target_pos.x, global_position.y + 0.05, target_pos.z))
	_show_toast("SMOKE CANISTER (%d LEFT)" % smoke_left)


func _place_tripwire() -> void:
	if tripwires_left <= 0:
		trap_mode = false
		return
	tripwires_left -= 1
	trap_mode = false
	var wire: ShockTripwire = ShockTripwire.new()
	get_tree().current_scene.add_child(wire)
	var fwd: Vector3 = _get_facing_forward()
	wire.global_position = global_position + fwd * 0.9
	wire.rotation.y = atan2(fwd.x, fwd.z)
	AudioManager.play_sfx("res://assets/audio/radio_click.mp3", 0.05, 0.0)
	_show_toast("SHOCK TRIPWIRE ARMED")


func _get_context_prompt() -> String:
	var best_i: Node3D = _find_nearest_interactable(2.8)
	if best_i != null:
		return str(best_i.get_prompt_text(self))

	for n: Node in get_tree().get_nodes_in_group("disguise_pickups"):
		if n is DisguisePickup and (n as DisguisePickup).can_take():
			if global_position.distance_to((n as Node3D).global_position) < 2.6:
				return "[T] TAKE %s" % (n as DisguisePickup).disguise_label

	if _find_nearest_standing_guard(2.5) != null:
		return "[F] SILENT TAKEDOWN"

	if is_dragging_body():
		return "[E] DROP BODY (OR HIDE IN DUMPSTER/LOCKER)"

	if _find_nearest_downed_guard(2.4) != null:
		return "[E] DRAG BODY"

	return ""


func _find_nearest_interactable(max_dist: float) -> Node3D:
	var best: Node3D = null
	var best_d: float = max_dist
	for n: Node in get_tree().get_nodes_in_group("interactables"):
		if n is Node3D and n.has_method("can_interact") and bool(n.can_interact(self)):
			var d: float = global_position.distance_to((n as Node3D).global_position)
			if d < best_d:
				best_d = d
				best = n as Node3D
	return best


func _find_nearest_standing_guard(max_dist: float) -> Node3D:
	var best: Node3D = null
	var best_d: float = max_dist
	for n: Node in get_tree().get_nodes_in_group("guards"):
		if not (n is Node3D):
			continue
		if n is GuardController:
			var g: GuardController = n as GuardController
			if g.state in [GuardController.State.DOWNED, GuardController.State.HIDDEN, GuardController.State.ELECTROCUTING]:
				continue
		elif n is TestDummy:
			var td: TestDummy = n as TestDummy
			if td.state in [TestDummy.State.DOWNED, TestDummy.State.ELECTROCUTING]:
				continue
		var d: float = global_position.distance_to((n as Node3D).global_position)
		if d < best_d:
			best_d = d
			best = n as Node3D
	return best


func _find_nearest_downed_guard(max_dist: float) -> GuardController:
	var best: GuardController = null
	var best_d: float = max_dist
	for n: Node in get_tree().get_nodes_in_group("guards"):
		if n is GuardController:
			var g: GuardController = n as GuardController
			if g.state == GuardController.State.DOWNED and not g.is_being_dragged:
				var d: float = global_position.distance_to(g.get_hips_world_position())
				if d < best_d:
					best_d = d
					best = g
	return best


func _any_guard_alert() -> bool:
	for n: Node in get_tree().get_nodes_in_group("guards"):
		if n.has_method("is_actively_alert") and bool(n.is_actively_alert()):
			return true
	return false


func _get_facing_forward() -> Vector3:
	if _model_root == null:
		return Vector3.FORWARD
	return Vector3(sin(_model_root.rotation.y), 0.0, cos(_model_root.rotation.y))


func _show_toast(msg: String) -> void:
	_status_toast = msg
	_toast_timer = 1.9


func _push_hud() -> void:
	var target: Object = _last_aim_result.get("target")
	var lock_text: String = ""
	if target is GuardController or target is TestDummy:
		var floor_lbl: String = str(target.floor_label)
		var zone: AimSolver.FocusZone = _last_aim_result.get("zone", AimSolver.FocusZone.CENTER)
		var zname: String = "HEAD" if zone == AimSolver.FocusZone.HEAD else ("KNEES" if zone == AimSolver.FocusZone.KNEES else "CENTER")
		var blk: String = " · BLOCKED" if _shot_blocked else ""
		lock_text = "LOCK: %s · %s%s" % [floor_lbl, zname, blk]
	elif target != null and target is Node and (target as Node).is_in_group("accident_hazards"):
		lock_text = "LOCK: ⚡ OVERHEAD CABLE%s" % (" · BLOCKED" if _shot_blocked else "")
	elif target != null and ((target is Node and (target as Node).has_meta("camera_owner")) or target is SecurityCamera):
		lock_text = "LOCK: ◉ CCTV CAMERA%s" % (" · BLOCKED" if _shot_blocked else "")

	hud_updated.emit({
		"rating": GameState.evaluator.rating_label(),
		"mission_title": GameState.mission_title,
		"covenant_broken": GameState.evaluator.covenant_broken(),
		"objective": GameState.get_objective_summary(),
		"objective_done": GameState.objective_complete,
		"complete": GameState.infiltration_complete,
		"downed": is_downed,
		"elapsed": GameState.elapsed_sec,
		"accidents": GameState.evaluator.accident_kills_count,
		"hp": hp,
		"max_hp": max_hp,
		"lures": lures_left,
		"smoke": smoke_left,
		"traps": tripwires_left,
		"trap_mode": trap_mode,
		"disguise": active_disguise,
		"holstered": is_holstered,
		"weapon": "TRAP MODE" if trap_mode else ("HOLSTERED" if is_holstered else (".45 HEAVY" if is_heavy_equipped else "9MM SILENCED")),
		"ammo": ammo_45 if is_heavy_equipped else ammo_9mm,
		"focus": focus_ctrl.concentration,
		"style_mode": _camera.get_visual_mode_label() if _camera != null else "RETRO",
		"in_cover": in_cover,
		"lock_text": lock_text,
		"context": _get_context_prompt(),
		"toast": _status_toast,
	})


func _apply_outfit_tint() -> void:
	if _model_root == null:
		return
	var meshes: Array[MeshInstance3D] = []
	_collect_meshes(_model_root, meshes)

	var body_mat: StandardMaterial3D = StandardMaterial3D.new()
	body_mat.roughness = 0.62
	body_mat.metallic = 0.22
	body_mat.rim_enabled = true
	body_mat.rim = 0.65
	body_mat.emission_enabled = true
	body_mat.emission_energy_multiplier = 0.35

	var visor_mat: StandardMaterial3D = StandardMaterial3D.new()
	visor_mat.emission_enabled = true
	visor_mat.emission_energy_multiplier = 1.8

	if active_disguise == "port_security":
		body_mat.albedo_color = Color(0.20, 0.30, 0.44, 1.0)
		body_mat.emission = Color(0.05, 0.12, 0.22, 1.0)
		visor_mat.albedo_color = Color(0.88, 0.96, 1.0, 1.0)
	elif active_disguise == "technician":
		body_mat.albedo_color = Color(0.68, 0.56, 0.16, 1.0)
		body_mat.emission = Color(0.24, 0.18, 0.04, 1.0)
		visor_mat.albedo_color = Color(1.0, 0.88, 0.28, 1.0)
	else:
		body_mat.albedo_color = Color(0.11, 0.13, 0.16, 1.0)
		body_mat.emission = Color(0.03, 0.12, 0.18, 1.0)
		visor_mat.albedo_color = Color(0.24, 0.85, 1.0, 1.0)
	visor_mat.emission = visor_mat.albedo_color

	for m: MeshInstance3D in meshes:
		if m.name == "Soldier_body":
			m.set_surface_override_material(0, body_mat)
		elif m.name == "Soldier_head":
			m.set_surface_override_material(0, body_mat)
			if m.get_surface_override_material_count() > 1:
				m.set_surface_override_material(1, visor_mat)


func _collect_meshes(n: Node, out: Array[MeshInstance3D]) -> void:
	if n is MeshInstance3D:
		out.append(n as MeshInstance3D)
	for c: Node in n.get_children():
		_collect_meshes(c, out)
