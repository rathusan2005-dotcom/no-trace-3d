class_name MissionObjectiveNode
extends Node3D

## Generic reusable campaign objective interactable with a diegetic pulsing ground
## beacon ring and soft OmniLight3D. Completes its objective_id on GameState and
## emits completed(objective_id) when triggered.

signal completed(objective_id: String)

@export var objective_id: String = ""
@export var prompt_text: String = "[E] INSPECT"
@export var toast_text: String = "OBJECTIVE COMPLETE"
@export var accent_color: Color = Color(1.0, 0.72, 0.22, 1.0)
@export var show_beacon: bool = true

var is_completed: bool = false

var _pulse_time: float = 0.0
var _ring_mesh: MeshInstance3D
var _ring_mat: StandardMaterial3D
var _light: OmniLight3D


func _ready() -> void:
	add_to_group("interactables")
	_build_beacon()


func _build_beacon() -> void:
	_ring_mesh = MeshInstance3D.new()
	_ring_mesh.name = "ObjectiveBeaconRing"
	var torus: TorusMesh = TorusMesh.new()
	torus.inner_radius = 0.72
	torus.outer_radius = 0.84
	torus.rings = 24
	torus.ring_segments = 6
	_ring_mesh.mesh = torus
	_ring_mesh.position = Vector3(0.0, 0.055, 0.0)
	_ring_mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_ring_mat = StandardMaterial3D.new()
	_ring_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_ring_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_ring_mat.render_priority = 3
	_ring_mat.albedo_color = Color(accent_color.r, accent_color.g, accent_color.b, 0.82)
	_ring_mesh.material_override = _ring_mat
	_ring_mesh.visible = show_beacon
	add_child(_ring_mesh)

	_light = OmniLight3D.new()
	_light.name = "ObjectiveBeaconLight"
	_light.position = Vector3(0.0, 1.15, 0.0)
	_light.light_color = accent_color
	_light.light_energy = 1.6
	_light.omni_range = 4.5
	_light.visible = show_beacon
	add_child(_light)


func _process(delta: float) -> void:
	if not show_beacon or is_completed:
		return
	_pulse_time += delta
	var pulse: float = 0.5 + 0.5 * sin(_pulse_time * 3.2)
	if _ring_mesh != null:
		var s: float = lerpf(0.94, 1.08, pulse)
		_ring_mesh.scale = Vector3(s, 1.0, s)
	if _ring_mat != null:
		var col: Color = _ring_mat.albedo_color
		col.a = lerpf(0.48, 0.90, pulse)
		_ring_mat.albedo_color = col
	if _light != null:
		_light.light_energy = lerpf(1.15, 2.05, pulse)


func can_interact(_player: Node) -> bool:
	return not is_completed


func get_prompt_text(_player: Node) -> String:
	return prompt_text if not is_completed else ""


func interact(_player: Node) -> String:
	if is_completed:
		return ""
	is_completed = true

	var gs: Node = get_node_or_null("/root/GameState") if is_inside_tree() else null
	if gs != null:
		if gs.has_method("complete_objective"):
			gs.call("complete_objective", objective_id)
		else:
			gs.set("objective_complete", true)

	var done_col: Color = Color(0.28, 0.78, 0.56, 0.36)
	if _ring_mesh != null:
		_ring_mesh.scale = Vector3.ONE
	if _ring_mat != null:
		_ring_mat.albedo_color = done_col
	if _light != null:
		_light.light_color = Color(0.28, 0.82, 0.58, 1.0)
		_light.light_energy = 0.45

	var audio: Node = get_node_or_null("/root/AudioManager") if is_inside_tree() else null
	if audio != null and audio.has_method("play_sfx"):
		audio.call("play_sfx", "res://assets/audio/radio_click.mp3", 0.02, 0.5)

	completed.emit(objective_id)
	return toast_text
