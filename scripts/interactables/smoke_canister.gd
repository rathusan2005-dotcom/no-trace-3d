class_name SmokeCanister
extends Node3D

## Thrown tactical smoke canister. Flies along a 0.38s parabolic arc, deploys a
## layered dark-slate smoke cloud + rising haze particles that break guard and
## camera line of sight (group "smoke_clouds"), then fades out cleanly.

const FLIGHT_DURATION: float = 0.38
const FADE_DURATION: float = 1.8
const DEPLOY_BLOOM_DURATION: float = 0.28

@export var cloud_radius: float = 3.4
@export var cloud_duration: float = 8.5

var is_deployed: bool = false

var _launched: bool = false
var _start_pos: Vector3 = Vector3.ZERO
var _target_pos: Vector3 = Vector3.ZERO
var _flight_t: float = 0.0
var _cloud_elapsed: float = 0.0

var _canister_root: Node3D
var _cloud_root: Node3D
var _puff_materials: Array[StandardMaterial3D] = []
var _puff_base_alphas: Array[float] = []
var _haze_particles: GPUParticles3D


static func segment_intersects_sphere(a: Vector3, b: Vector3, center: Vector3, radius: float) -> bool:
	if radius < 0.0:
		return false
	var ab: Vector3 = b - a
	var ab_len_sq: float = ab.length_squared()
	if ab_len_sq <= 0.000001:
		return a.distance_squared_to(center) <= radius * radius
	var t: float = clampf((center - a).dot(ab) / ab_len_sq, 0.0, 1.0)
	var closest: Vector3 = a + ab * t
	return closest.distance_squared_to(center) <= radius * radius


func launch(from_pos: Vector3, to_pos: Vector3) -> void:
	_start_pos = from_pos
	_target_pos = to_pos
	_flight_t = 0.0
	_launched = true
	if is_inside_tree():
		global_position = from_pos
	else:
		position = from_pos


func blocks_segment(a: Vector3, b: Vector3) -> bool:
	if not is_deployed:
		return false
	var pos: Vector3 = global_position if is_inside_tree() else position
	return segment_intersects_sphere(a, b, pos + Vector3(0.0, 1.1, 0.0), cloud_radius)


func _ready() -> void:
	_build_canister_mesh()
	if _launched:
		global_position = _start_pos


func _build_canister_mesh() -> void:
	_canister_root = Node3D.new()
	_canister_root.name = "CanisterMesh"
	add_child(_canister_root)

	var body: MeshInstance3D = MeshInstance3D.new()
	var cyl: CylinderMesh = CylinderMesh.new()
	cyl.top_radius = 0.055
	cyl.bottom_radius = 0.055
	cyl.height = 0.22
	cyl.radial_segments = 10
	body.mesh = cyl
	var bmat: StandardMaterial3D = StandardMaterial3D.new()
	bmat.albedo_color = Color(0.18, 0.22, 0.26, 1.0)
	bmat.roughness = 0.45
	bmat.metallic = 0.55
	body.material_override = bmat
	_canister_root.add_child(body)

	var band: MeshInstance3D = MeshInstance3D.new()
	var bcyl: CylinderMesh = CylinderMesh.new()
	bcyl.top_radius = 0.058
	bcyl.bottom_radius = 0.058
	bcyl.height = 0.045
	bcyl.radial_segments = 10
	band.mesh = bcyl
	band.position = Vector3(0.0, 0.03, 0.0)
	var band_mat: StandardMaterial3D = StandardMaterial3D.new()
	band_mat.albedo_color = Color(0.32, 0.88, 1.0, 1.0)
	band_mat.emission_enabled = true
	band_mat.emission = Color(0.28, 0.82, 0.96, 1.0)
	band_mat.emission_energy_multiplier = 1.4
	band.material_override = band_mat
	_canister_root.add_child(band)


func _process(delta: float) -> void:
	if not is_deployed:
		if not _launched:
			return
		_flight_t += delta / FLIGHT_DURATION
		if _canister_root != null:
			_canister_root.rotation.x += delta * 11.5
			_canister_root.rotation.z += delta * 6.8
		if _flight_t >= 1.0:
			_flight_t = 1.0
			global_position = _target_pos
			_deploy_cloud()
		else:
			var pos: Vector3 = _start_pos.lerp(_target_pos, _flight_t)
			pos.y += sin(_flight_t * PI) * 2.2
			global_position = pos
		return

	_cloud_elapsed += delta
	if _cloud_root != null:
		var bloom: float = clampf(_cloud_elapsed / DEPLOY_BLOOM_DURATION, 0.0, 1.0)
		var eased: float = 1.0 - pow(1.0 - bloom, 3.0)
		_cloud_root.scale = Vector3.ONE * lerpf(0.25, 1.0, eased)
		_cloud_root.rotation.y += delta * 0.14

	var fade_start: float = maxf(0.0, cloud_duration - FADE_DURATION)
	if _cloud_elapsed >= fade_start:
		var fade_progress: float = clampf((_cloud_elapsed - fade_start) / maxf(FADE_DURATION, 0.01), 0.0, 1.0)
		var alpha_scale: float = 1.0 - fade_progress
		if _haze_particles != null:
			_haze_particles.emitting = false
		for i: int in _puff_materials.size():
			var mat: StandardMaterial3D = _puff_materials[i]
			var col: Color = mat.albedo_color
			col.a = _puff_base_alphas[i] * alpha_scale
			mat.albedo_color = col

	if _cloud_elapsed >= cloud_duration:
		is_deployed = false
		queue_free()


func _deploy_cloud() -> void:
	is_deployed = true
	_cloud_elapsed = 0.0
	add_to_group("smoke_clouds")

	if _canister_root != null:
		_canister_root.rotation = Vector3(PI * 0.5, _canister_root.rotation.y, 0.0)
		_canister_root.position = Vector3(0.0, 0.06, 0.0)

	var audio: Node = get_node_or_null("/root/AudioManager") if is_inside_tree() else null
	if audio != null and audio.has_method("play_sfx"):
		audio.call("play_sfx", "res://assets/audio/brass_clink_1.mp3", 0.08, -1.0)
		audio.call("play_sfx", "res://assets/audio/cloth_rustle.mp3", 0.06, 1.5)

	var noise_bus: Node = get_node_or_null("/root/NoiseBus") if is_inside_tree() else null
	if noise_bus != null and noise_bus.has_method("emit_noise"):
		var pos: Vector3 = global_position if is_inside_tree() else position
		noise_bus.call("emit_noise", pos, 4.5, 0, self, false)

	_build_smoke_cloud()


func _build_smoke_cloud() -> void:
	_cloud_root = Node3D.new()
	_cloud_root.name = "SmokeCloudVisuals"
	_cloud_root.scale = Vector3.ONE * 0.25
	add_child(_cloud_root)

	var puff_specs: Array[Dictionary] = [
		{"offset": Vector3(0.0, 1.05, 0.0), "scale": Vector3(1.0, 0.62, 1.0), "radius_mult": 0.72, "alpha": 0.66, "tint": Color(0.11, 0.16, 0.20, 0.66)},
		{"offset": Vector3(0.95, 0.90, 0.65), "scale": Vector3(0.86, 0.56, 0.86), "radius_mult": 0.62, "alpha": 0.58, "tint": Color(0.14, 0.20, 0.25, 0.58)},
		{"offset": Vector3(-1.05, 0.95, 0.45), "scale": Vector3(0.84, 0.58, 0.84), "radius_mult": 0.60, "alpha": 0.56, "tint": Color(0.10, 0.15, 0.19, 0.56)},
		{"offset": Vector3(0.35, 0.85, -1.05), "scale": Vector3(0.88, 0.55, 0.88), "radius_mult": 0.62, "alpha": 0.58, "tint": Color(0.13, 0.19, 0.24, 0.58)},
		{"offset": Vector3(-0.65, 1.25, -0.75), "scale": Vector3(0.78, 0.56, 0.78), "radius_mult": 0.55, "alpha": 0.52, "tint": Color(0.16, 0.22, 0.27, 0.52)},
		{"offset": Vector3(0.10, 1.55, 0.15), "scale": Vector3(0.76, 0.48, 0.76), "radius_mult": 0.56, "alpha": 0.46, "tint": Color(0.18, 0.24, 0.30, 0.46)},
	]

	var scale_ratio: float = cloud_radius / 3.4
	for spec: Dictionary in puff_specs:
		var mesh_inst: MeshInstance3D = MeshInstance3D.new()
		var sphere: SphereMesh = SphereMesh.new()
		var r: float = cloud_radius * float(spec["radius_mult"])
		sphere.radius = r
		sphere.height = r * 2.0
		sphere.radial_segments = 14
		sphere.rings = 8
		mesh_inst.mesh = sphere
		mesh_inst.position = (spec["offset"] as Vector3) * scale_ratio
		mesh_inst.scale = spec["scale"] as Vector3
		mesh_inst.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

		var mat: StandardMaterial3D = StandardMaterial3D.new()
		mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		mat.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED
		mat.albedo_color = spec["tint"] as Color
		mat.render_priority = 4
		mesh_inst.material_override = mat

		_puff_materials.append(mat)
		_puff_base_alphas.append(float(spec["alpha"]))
		_cloud_root.add_child(mesh_inst)

	_haze_particles = GPUParticles3D.new()
	_haze_particles.name = "SmokeHazeParticles"
	_haze_particles.position = Vector3(0.0, 0.35, 0.0)
	_haze_particles.emitting = true
	_haze_particles.amount = 24
	_haze_particles.lifetime = 2.4

	var pmat: ParticleProcessMaterial = ParticleProcessMaterial.new()
	pmat.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_SPHERE
	pmat.emission_sphere_radius = cloud_radius * 0.62
	pmat.direction = Vector3(0.0, 1.0, 0.0)
	pmat.spread = 28.0
	pmat.initial_velocity_min = 0.25
	pmat.initial_velocity_max = 0.65
	pmat.gravity = Vector3(0.0, 0.12, 0.0)
	pmat.scale_min = 0.45
	pmat.scale_max = 1.05
	_haze_particles.process_material = pmat

	var psphere: SphereMesh = SphereMesh.new()
	psphere.radius = 0.42
	psphere.height = 0.84
	psphere.radial_segments = 10
	psphere.rings = 6
	var draw_mat: StandardMaterial3D = StandardMaterial3D.new()
	draw_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	draw_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	draw_mat.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED
	draw_mat.albedo_color = Color(0.16, 0.22, 0.28, 0.34)
	draw_mat.render_priority = 5
	psphere.material = draw_mat
	_haze_particles.draw_pass_1 = psphere
	add_child(_haze_particles)
