class_name PuddleSparkVfx
extends Node3D

## Visual cue for an electrifiable wet puddle: subtle flickering cyan pool light,
## dripping electric spark particles from the overhead cable, and a floating [E] prompt.

@export var label_text: String = "[E] ZAP PUDDLE"

var _spark_light: OmniLight3D
var _sparks: GPUParticles3D
var _prompt: Label3D
var _timer: float = 0.0
var _active: bool = true


func _ready() -> void:
	_spark_light = OmniLight3D.new()
	_spark_light.position = Vector3(0.0, 0.45, 0.0)
	_spark_light.light_color = Color(0.28, 0.90, 1.0, 1.0)
	_spark_light.light_energy = 2.6
	_spark_light.omni_range = 5.2
	add_child(_spark_light)

	_sparks = GPUParticles3D.new()
	_sparks.position = Vector3(0.0, 1.35, 0.0)
	_sparks.amount = 14
	_sparks.lifetime = 0.55
	_sparks.emitting = true
	var pmat: ParticleProcessMaterial = ParticleProcessMaterial.new()
	pmat.direction = Vector3(0.0, -1.0, 0.0)
	pmat.spread = 38.0
	pmat.initial_velocity_min = 1.6
	pmat.initial_velocity_max = 3.6
	pmat.gravity = Vector3(0.0, -9.8, 0.0)
	pmat.scale_min = 0.05
	pmat.scale_max = 0.11
	_sparks.process_material = pmat

	var box: BoxMesh = BoxMesh.new()
	box.size = Vector3(0.09, 0.09, 0.09)
	var smat: StandardMaterial3D = StandardMaterial3D.new()
	smat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	smat.albedo_color = Color(0.52, 0.96, 1.0, 1.0)
	smat.emission_enabled = true
	smat.emission = Color(0.32, 0.92, 1.0, 1.0)
	smat.emission_energy_multiplier = 4.0
	box.material = smat
	_sparks.draw_pass_1 = box
	add_child(_sparks)

	_prompt = Label3D.new()
	_prompt.position = Vector3(0.0, 0.35, 1.2)
	_prompt.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	_prompt.font_size = 24
	_prompt.outline_size = 8
	_prompt.modulate = Color(0.45, 0.94, 1.0, 0.95)
	_prompt.text = label_text
	_prompt.visible = false
	add_child(_prompt)


func _process(delta: float) -> void:
	if not _active:
		return
	_timer += delta
	var pulse: float = 0.5 + 0.5 * sin(_timer * 14.0)
	var burst: float = 1.0 if fmod(_timer, 1.8) < 0.22 else 0.35
	_spark_light.light_energy = (1.8 + pulse * 1.4) * (1.0 + burst * 0.9)


func mark_used() -> void:
	_active = false
	_sparks.emitting = false
	_spark_light.light_energy = 0.4
	_prompt.visible = false
