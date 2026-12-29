class_name OrthoFollowCamera
extends Camera3D

## Fixed angled orthographic follow camera with subtle aim look-ahead,
## Focus zoom-out, and decaying trauma shake.

@export var target_path: NodePath
@export var base_offset: Vector3 = Vector3(18.0, 25.0, 18.0)
@export var base_ortho_size: float = 14.5
@export var focus_ortho_size: float = 17.0
@export var follow_smooth: float = 7.5
@export var aim_look_ahead_max: float = 1.8

var _target: Node3D = null
var _post_fx: NoirPostFx = null
var _trauma: float = 0.0
var _focus_blend: float = 0.0
var _aim_offset: Vector3 = Vector3.ZERO
var _rng: RandomNumberGenerator = RandomNumberGenerator.new()


func _ready() -> void:
	_rng.randomize()
	projection = Camera3D.PROJECTION_ORTHOGONAL
	size = base_ortho_size
	if not target_path.is_empty():
		_target = get_node_or_null(target_path) as Node3D

	_post_fx = NoirPostFx.new()
	_post_fx.name = "NoirPostFx"
	add_child(_post_fx)


func set_sin_city(amount: float) -> void:
	if _post_fx != null:
		_post_fx.set_sin_city(amount)


func get_visual_mode_label() -> String:
	return _post_fx.get_mode_label() if _post_fx != null else "RETRO"


func set_follow_target(node: Node3D) -> void:
	_target = node


func add_trauma(amount: float) -> void:
	_trauma = clampf(_trauma + amount, 0.0, 1.0)


func set_focus_blend(blend: float) -> void:
	_focus_blend = clampf(blend, 0.0, 1.0)


func set_aim_world_point(aim_point: Vector3) -> void:
	if _target == null:
		return
	var delta: Vector3 = aim_point - _target.global_position
	delta.y = 0.0
	if delta.length() > 0.01:
		_aim_offset = delta.limit_length(10.0) * (aim_look_ahead_max / 10.0)
	else:
		_aim_offset = Vector3.ZERO


func _process(delta: float) -> void:
	var unscaled_dt: float = delta / maxf(Engine.time_scale, 0.05)
	if _trauma > 0.0:
		_trauma = maxf(0.0, _trauma - unscaled_dt * 2.4)

	size = lerpf(base_ortho_size, focus_ortho_size, _focus_blend)

	if _target == null:
		return

	var desired_pos: Vector3 = _target.global_position + base_offset + _aim_offset * (0.45 + 0.35 * _focus_blend)
	var alpha: float = 1.0 - exp(-follow_smooth * unscaled_dt)
	global_position = global_position.lerp(desired_pos, alpha)
	look_at(global_position - base_offset, Vector3.UP)

	var shake: float = _trauma * _trauma
	h_offset = _rng.randf_range(-1.0, 1.0) * shake * 0.42
	v_offset = _rng.randf_range(-1.0, 1.0) * shake * 0.42
