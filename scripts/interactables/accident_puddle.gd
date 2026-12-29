class_name AccidentPuddle
extends Area3D

## Electrifiable wet puddle Area3D: tracks overlapping guards and triggers
## blue electric arcs -> x-ray skeleton flash -> blackened smoking ragdoll collapse
## via either [E] junction switch OR shooting the edge coupler target (Layer 6: Hazard).

@export var puddle_size: Vector3 = Vector3(3.8, 0.8, 2.6)
@export var label_text: String = "[E] ZAP PUDDLE"

var used: bool = false
var _overlapping_guards: Array[Node3D] = []
var _cable_target: StaticBody3D
var _spark_light: OmniLight3D
var _spark_cap_mat: StandardMaterial3D
var _spark_timer: float = 0.0


func _ready() -> void:
	add_to_group("interactables")
	collision_layer = 0
	collision_mask = 1 << 2  # Layer 3: Guard

	body_entered.connect(_on_body_entered)
	body_exited.connect(_on_body_exited)

	var col: CollisionShape3D = CollisionShape3D.new()
	var box: BoxShape3D = BoxShape3D.new()
	box.size = puddle_size
	col.shape = box
	col.position = Vector3(0.0, 0.35, 0.0)
	add_child(col)

	# Organic feathered wet puddle using wet_puddle.gdshader (zero neon rectangle!)
	var mesh_inst: MeshInstance3D = MeshInstance3D.new()
	var pmesh: PlaneMesh = PlaneMesh.new()
	pmesh.size = Vector2(puddle_size.x * 1.15, puddle_size.z * 1.15)
	mesh_inst.mesh = pmesh
	mesh_inst.position = Vector3(0.0, 0.025, 0.0)
	mesh_inst.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var pshader: Shader = load("res://assets/shaders/wet_puddle.gdshader") as Shader
	if pshader != null:
		var smat: ShaderMaterial = ShaderMaterial.new()
		smat.shader = pshader
		smat.set_shader_parameter("puddle_tint", Color(0.07, 0.22, 0.30, 0.88))
		smat.set_shader_parameter("ripple_strength", 0.22)
		mesh_inst.material_override = smat
	else:
		var pmat: StandardMaterial3D = StandardMaterial3D.new()
		pmat.albedo_color = Color(0.06, 0.14, 0.20, 0.85)
		pmat.roughness = 0.05
		pmat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		mesh_inst.material_override = pmat
	add_child(mesh_inst)

	# Grounded dark rubber lead-in conduit + sparking insulated coupler at puddle edge
	var edge_x: float = puddle_size.x * 0.42
	var rubber_mat: StandardMaterial3D = StandardMaterial3D.new()
	rubber_mat.albedo_color = Color(0.09, 0.10, 0.12, 1.0)
	rubber_mat.roughness = 0.88
	rubber_mat.metallic = 0.08

	var conduit: MeshInstance3D = MeshInstance3D.new()
	conduit.name = "LeadInConduit"
	var conduit_mesh: BoxMesh = BoxMesh.new()
	conduit_mesh.size = Vector3(0.86, 0.055, 0.075)
	conduit.mesh = conduit_mesh
	conduit.position = Vector3(edge_x + 0.45, 0.032, 0.0)
	conduit.material_override = rubber_mat
	add_child(conduit)

	var wet_lead: MeshInstance3D = MeshInstance3D.new()
	wet_lead.name = "PuddleLead"
	var wet_lead_mesh: BoxMesh = BoxMesh.new()
	wet_lead_mesh.size = Vector3(0.32, 0.045, 0.06)
	wet_lead.mesh = wet_lead_mesh
	wet_lead.position = Vector3(edge_x - 0.18, 0.028, 0.0)
	wet_lead.material_override = rubber_mat
	add_child(wet_lead)

	var coupler: MeshInstance3D = MeshInstance3D.new()
	coupler.name = "InsulatedCoupler"
	var coupler_mesh: BoxMesh = BoxMesh.new()
	coupler_mesh.size = Vector3(0.24, 0.18, 0.20)
	coupler.mesh = coupler_mesh
	coupler.position = Vector3(edge_x, 0.14, 0.0)
	var coupler_mat: StandardMaterial3D = StandardMaterial3D.new()
	coupler_mat.albedo_color = Color(0.14, 0.16, 0.19, 1.0)
	coupler_mat.roughness = 0.62
	coupler_mat.metallic = 0.35
	coupler.material_override = coupler_mat
	add_child(coupler)

	var spark_cap: MeshInstance3D = MeshInstance3D.new()
	spark_cap.name = "SparkTerminal"
	var cap_mesh: BoxMesh = BoxMesh.new()
	cap_mesh.size = Vector3(0.10, 0.06, 0.10)
	spark_cap.mesh = cap_mesh
	spark_cap.position = Vector3(0.0, 0.10, 0.0)
	_spark_cap_mat = StandardMaterial3D.new()
	_spark_cap_mat.albedo_color = Color(0.42, 0.66, 0.85, 1.0)
	_spark_cap_mat.roughness = 0.35
	_spark_cap_mat.metallic = 0.6
	_spark_cap_mat.emission_enabled = true
	_spark_cap_mat.emission = Color(0.45, 0.78, 1.0, 1.0)
	_spark_cap_mat.emission_energy_multiplier = 1.6
	spark_cap.material_override = _spark_cap_mat
	coupler.add_child(spark_cap)

	_spark_light = OmniLight3D.new()
	_spark_light.name = "CouplerSparkLight"
	_spark_light.position = Vector3(0.0, 0.22, 0.0)
	_spark_light.light_color = Color(0.48, 0.78, 1.0, 1.0)
	_spark_light.light_energy = 0.85
	_spark_light.omni_range = 2.6
	coupler.add_child(_spark_light)

	# Shootable Priority-1 Hazard target at sparking coupler (Layer 6)
	_cable_target = StaticBody3D.new()
	_cable_target.name = "ShootableCable"
	_cable_target.position = Vector3(edge_x, 0.45, 0.0)
	_cable_target.collision_layer = 1 << 5  # Layer 6: Hazard
	_cable_target.collision_mask = 0
	_cable_target.add_to_group("accident_hazards")
	_cable_target.set_meta("puddle_owner", self)
	var tcol: CollisionShape3D = CollisionShape3D.new()
	var tbox: BoxShape3D = BoxShape3D.new()
	tbox.size = Vector3(0.55, 0.9, 0.55)
	tcol.shape = tbox
	_cable_target.add_child(tcol)
	add_child(_cable_target)


func _process(delta: float) -> void:
	if _spark_light == null:
		return
	if used:
		_spark_light.light_energy = 0.0
		return
	_spark_timer += delta
	var wave_a: float = 0.5 + 0.5 * sin(_spark_timer * 11.3)
	var wave_b: float = 0.5 + 0.5 * sin(_spark_timer * 27.7 + 1.4)
	var flicker: float = clampf(wave_a * 0.6 + wave_b * 0.4, 0.0, 1.0)
	_spark_light.light_energy = lerpf(0.4, 1.4, flicker)
	var spark_col: Color = Color(0.38, 0.78, 1.0, 1.0).lerp(Color(1.0, 0.74, 0.34, 1.0), wave_b * 0.45)
	_spark_light.light_color = spark_col
	if _spark_cap_mat != null:
		_spark_cap_mat.emission = spark_col
		_spark_cap_mat.emission_energy_multiplier = lerpf(0.9, 2.2, flicker)


func can_interact(_player: Node) -> bool:
	return not used


func get_prompt_text(_player: Node) -> String:
	return label_text if not used else ""


func interact(_player: Node) -> String:
	return trigger_zap()


func trigger_zap() -> String:
	if used:
		return "JUNCTION ALREADY BLOWN"
	used = true
	if _spark_light != null:
		_spark_light.light_energy = 0.0
	if _spark_cap_mat != null:
		_spark_cap_mat.emission_energy_multiplier = 0.0
	if _cable_target != null:
		_cable_target.collision_layer = 0

	AudioManager.play_sfx("res://assets/audio/emp_zap.mp3", 0.05, 2.5)
	var zapped: int = 0
	for g: Node3D in _overlapping_guards:
		if is_instance_valid(g) and g.has_method("trigger_electrocution"):
			if bool(g.trigger_electrocution()):
				zapped += 1

	if zapped > 0:
		return "⚡ PUDDLE ELECTROCUTED (%d ACCIDENT)" % zapped
	return "⚡ PUDDLE DISCHARGED — NO TARGET INSIDE"


func _on_body_entered(body: Node3D) -> void:
	if body.is_in_group("guards") and not _overlapping_guards.has(body):
		_overlapping_guards.append(body)


func _on_body_exited(body: Node3D) -> void:
	_overlapping_guards.erase(body)
