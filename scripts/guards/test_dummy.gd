class_name TestDummy
extends CharacterBody3D

## Tier 1 greybox guard target using Swat.fbx (dark navy + crimson visor accent)
## with real MixamoRagdoll physics for 1F/2F cross-floor aiming, Focus HEAD/KNEES flick,
## silent takedown, and the Electrocuted Puddle accident kill sequence
## (blue arcs -> x-ray flash -> blackened smoking ragdoll collapse).

enum State {
	STANDING,
	WOUNDED_KNEES,
	ELECTROCUTING,
	DOWNED,
}

@export var floor_label: String = "1F"
@export var display_name: String = "OIS GUARD"

var state: State = State.STANDING
var is_accident: bool = false

var _model_root: Node3D
var _animator: MixamoAnimator
var _ragdoll: MixamoRagdoll
var _status_label: Label3D
var _arc_light: OmniLight3D
var _mesh_instances: Array[MeshInstance3D] = []
var _xray_mat: StandardMaterial3D
var _charred_mat: StandardMaterial3D
var _electrocute_timer: float = 0.0
var _smoke_particles: GPUParticles3D


func _ready() -> void:
	collision_layer = 1 << 2  # Layer 3: Guard
	collision_mask = 1        # Layer 1: World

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

	_status_label = Label3D.new()
	_status_label.position = Vector3(0.0, 2.15, 0.0)
	_status_label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	_status_label.font_size = 26
	_status_label.outline_size = 8
	_status_label.modulate = Color(0.95, 0.45, 0.42, 0.95)
	_status_label.text = "%s · %s" % [floor_label, display_name]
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


func _process(delta: float) -> void:
	if state == State.ELECTROCUTING:
		_electrocute_timer += delta
		# Stylized blue electric arcs + rapid x-ray skeleton flash before blackened ragdoll collapse.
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
			collision_layer = 0
			collision_mask = 0
			if _ragdoll != null:
				_ragdoll.activate(Vector3(0.0, -0.4, 0.3), 10.0, AimSolver.FocusZone.CENTER)
			elif _animator != null:
				_animator.play_state("dying", 0.12, 1.25, true)
			_status_label.text = "ACCIDENT KILL · NO TRACE OK"
			_status_label.modulate = Color(0.45, 0.95, 0.85, 1.0)
			if GameState != null and GameState.evaluator != null:
				GameState.evaluator.record_body_discovered(true)
		return

	if state == State.DOWNED and _ragdoll != null and _ragdoll.is_active:
		var hips_pos: Vector3 = _ragdoll.get_hips_world_position()
		_status_label.global_position = hips_pos + Vector3(0.0, 0.95, 0.0)
		_smoke_particles.global_position = hips_pos + Vector3(0.0, 0.15, 0.0)


func get_zone_world_point(zone: AimSolver.FocusZone) -> Vector3:
	match zone:
		AimSolver.FocusZone.HEAD:
			return global_position + Vector3(0.0, 1.56, 0.0)
		AimSolver.FocusZone.KNEES:
			return global_position + Vector3(0.0, 0.48, 0.0)
		_:
			var center_y: float = 0.72 if state == State.WOUNDED_KNEES else 1.08
			return global_position + Vector3(0.0, center_y, 0.0)


func apply_shot(
	zone: AimSolver.FocusZone,
	is_heavy: bool,
	shot_dir: Vector3 = Vector3.FORWARD
) -> String:
	if state == State.DOWNED or state == State.ELECTROCUTING:
		return "DOWN"

	if zone == AimSolver.FocusZone.KNEES and not is_heavy and state == State.STANDING:
		state = State.WOUNDED_KNEES
		if _animator != null:
			_animator.play_state("kneel_pistol", 0.12)
		_status_label.text = "WOUNDED (KNEES) · LIMPING"
		_status_label.modulate = Color(0.32, 0.95, 0.85, 1.0)
		return "WOUNDED"

	state = State.DOWNED
	is_accident = false
	collision_layer = 0
	collision_mask = 0
	var impulse: float = 95.0 if is_heavy else 38.0
	if _ragdoll != null:
		_ragdoll.activate(shot_dir, impulse, zone)
	elif _animator != null:
		_animator.play_state("dying", 0.10, 1.15, true)

	if zone == AimSolver.FocusZone.HEAD:
		_status_label.text = "HEADSHOT · ELIMINATED"
		_status_label.modulate = Color(1.0, 0.34, 0.28, 1.0)
	elif is_heavy:
		_status_label.text = ".45 KILL · LOUD"
		_status_label.modulate = Color(1.0, 0.72, 0.25, 1.0)
	else:
		_status_label.text = "DOWNED (BODY EVIDENCE)"
		_status_label.modulate = Color(1.0, 0.60, 0.32, 1.0)
	return "KILL"


func apply_takedown(from_dir: Vector3 = Vector3.FORWARD) -> bool:
	if state == State.DOWNED or state == State.ELECTROCUTING:
		return false
	state = State.DOWNED
	is_accident = false
	collision_layer = 0
	collision_mask = 0
	if _ragdoll != null:
		_ragdoll.activate(from_dir, 14.0, AimSolver.FocusZone.CENTER)
	elif _animator != null:
		_animator.play_state("dying", 0.08, 1.4, true)
	_status_label.text = "SILENT TAKEDOWN"
	_status_label.modulate = Color(0.55, 0.92, 1.0, 1.0)
	return true


func trigger_electrocution() -> bool:
	if state == State.DOWNED or state == State.ELECTROCUTING:
		return false
	state = State.ELECTROCUTING
	_electrocute_timer = 0.0
	_status_label.text = "⚡ ELECTROCUTING..."
	_status_label.modulate = Color(0.35, 0.92, 1.0, 1.0)
	if _animator != null:
		_animator.play_state("electrocuted", 0.06, 1.35, true)
	AudioManager.play_sfx("res://assets/audio/emp_zap.mp3", 0.06, 2.0)
	return true


func _collect_meshes(n: Node, out: Array[MeshInstance3D]) -> void:
	if n is MeshInstance3D:
		out.append(n as MeshInstance3D)
	for c: Node in n.get_children():
		_collect_meshes(c, out)


func _apply_guard_tint() -> void:
	var navy_mat: StandardMaterial3D = StandardMaterial3D.new()
	navy_mat.albedo_color = Color(0.14, 0.17, 0.24, 1.0)
	navy_mat.roughness = 0.68
	navy_mat.metallic = 0.18
	navy_mat.rim_enabled = true
	navy_mat.rim = 0.55
	navy_mat.rim_tint = 0.35
	navy_mat.emission_enabled = true
	navy_mat.emission = Color(0.28, 0.05, 0.05, 1.0)
	navy_mat.emission_energy_multiplier = 0.35

	var crimson_visor: StandardMaterial3D = StandardMaterial3D.new()
	crimson_visor.albedo_color = Color(0.85, 0.16, 0.16, 1.0)
	crimson_visor.emission_enabled = true
	crimson_visor.emission = Color(1.0, 0.22, 0.18, 1.0)
	crimson_visor.emission_energy_multiplier = 1.6

	for m: MeshInstance3D in _mesh_instances:
		if m.name == "Soldier_body":
			m.set_surface_override_material(0, navy_mat)
		elif m.name == "Soldier_head":
			m.set_surface_override_material(0, navy_mat)
			if m.get_surface_override_material_count() > 1:
				m.set_surface_override_material(1, crimson_visor)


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
