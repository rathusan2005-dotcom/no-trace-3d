class_name AccidentPuddle
extends Area3D

## Electrifiable wet puddle Area3D: tracks overlapping guards and triggers
## blue electric arcs -> x-ray skeleton flash -> blackened smoking ragdoll collapse
## via either [E] junction switch OR shooting the overhead cable target (Layer 6: Hazard).

@export var puddle_size: Vector3 = Vector3(3.8, 0.8, 2.6)
@export var label_text: String = "[E] ZAP PUDDLE"

var used: bool = false
var _overlapping_guards: Array[Node3D] = []
var _vfx: PuddleSparkVfx
var _cable_target: StaticBody3D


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

	# Hanging overhead cable + shootable Priority-1 Hazard box (Layer 6)
	var cable: MeshInstance3D = MeshInstance3D.new()
	var cmesh: BoxMesh = BoxMesh.new()
	cmesh.size = Vector3(0.08, 3.6, 0.08)
	cable.mesh = cmesh
	cable.position = Vector3(0.0, 2.2, 0.0)
	var cmat: StandardMaterial3D = StandardMaterial3D.new()
	cmat.albedo_color = Color(0.95, 0.74, 0.22, 1.0)
	cmat.emission_enabled = true
	cmat.emission = Color(0.32, 0.88, 1.0, 1.0)
	cmat.emission_energy_multiplier = 0.7
	cable.material_override = cmat
	add_child(cable)

	_cable_target = StaticBody3D.new()
	_cable_target.name = "ShootableCable"
	_cable_target.collision_layer = 1 << 5  # Layer 6: Hazard
	_cable_target.collision_mask = 0
	_cable_target.add_to_group("accident_hazards")
	_cable_target.set_meta("puddle_owner", self)
	var tcol: CollisionShape3D = CollisionShape3D.new()
	var tbox: BoxShape3D = BoxShape3D.new()
	tbox.size = Vector3(0.55, 0.9, 0.55)
	tcol.shape = tbox
	tcol.position = Vector3(0.0, 2.0, 0.0)
	_cable_target.add_child(tcol)
	add_child(_cable_target)

	_vfx = PuddleSparkVfx.new()
	_vfx.label_text = label_text
	add_child(_vfx)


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
	if _vfx != null:
		_vfx.mark_used()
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
