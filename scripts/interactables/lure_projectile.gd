class_name LureProjectile
extends Node3D

## Thrown coin/bolt distraction ([Q]). Arcs toward aim point, plays metallic clink,
## draws a brief expanding sound ring, and emits on NoiseBus to pull guards.

var _start: Vector3
var _target: Vector3
var _t: float = 0.0
var _duration: float = 0.38
var _landed: bool = false
var _ring_mesh: MeshInstance3D
var _ring_mat: StandardMaterial3D
var _ring_timer: float = 0.0
var _coin: MeshInstance3D


func launch(start_pos: Vector3, target_pos: Vector3) -> void:
	_start = start_pos
	_target = target_pos
	global_position = start_pos
	_duration = clampf(start_pos.distance_to(target_pos) / 14.0, 0.24, 0.55)


func _ready() -> void:
	_coin = MeshInstance3D.new()
	var s: SphereMesh = SphereMesh.new()
	s.radius = 0.09
	s.height = 0.18
	_coin.mesh = s
	var cmat: StandardMaterial3D = StandardMaterial3D.new()
	cmat.albedo_color = Color(1.0, 0.80, 0.28, 1.0)
	cmat.emission_enabled = true
	cmat.emission = Color(1.0, 0.78, 0.25, 1.0)
	cmat.emission_energy_multiplier = 2.0
	_coin.material_override = cmat
	add_child(_coin)

	_ring_mesh = MeshInstance3D.new()
	var torus: TorusMesh = TorusMesh.new()
	torus.inner_radius = 0.88
	torus.outer_radius = 1.0
	_ring_mesh.mesh = torus
	_ring_mesh.visible = false
	_ring_mat = StandardMaterial3D.new()
	_ring_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_ring_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_ring_mat.albedo_color = Color(0.32, 0.90, 1.0, 0.75)
	_ring_mesh.material_override = _ring_mat
	add_child(_ring_mesh)


func _process(delta: float) -> void:
	if not _landed:
		_t += delta / _duration
		if _t >= 1.0:
			_t = 1.0
			_landed = true
			global_position = _target
			_coin.visible = false
			_ring_mesh.visible = true
			_ring_mesh.position = Vector3(0.0, 0.05, 0.0)
			AudioManager.play_sfx("res://assets/audio/brass_clink_1.mp3", 0.08, 1.0)
			NoiseBus.emit_noise(_target, 8.0, 0, self, false)
		else:
			var p: Vector3 = _start.lerp(_target, _t)
			p.y += sin(_t * PI) * 2.1
			global_position = p
		return

	_ring_timer += delta
	var progress: float = _ring_timer / 0.85
	if progress >= 1.0:
		queue_free()
		return
	var scale_r: float = lerpf(0.35, 7.5, progress)
	_ring_mesh.scale = Vector3(scale_r, 0.15, scale_r)
	_ring_mat.albedo_color.a = (1.0 - progress) * 0.72
