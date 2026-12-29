class_name ObjectiveTerminal
extends Node3D

## Primary Objective terminal (2F Security Office). Completes the infiltration objective
## and unlocks Dynamic Extraction immediately (unless actively spotted/alert).

@export var terminal_label: String = "2F INTEL TERMINAL"

var completed: bool = false
var _screen_mat: StandardMaterial3D
var _light: OmniLight3D
var _label: Label3D


func _ready() -> void:
	add_to_group("interactables")

	var desk: MeshInstance3D = MeshInstance3D.new()
	var dbox: BoxMesh = BoxMesh.new()
	dbox.size = Vector3(1.5, 0.82, 0.72)
	desk.mesh = dbox
	desk.position = Vector3(0.0, 0.41, 0.0)
	var dmat: StandardMaterial3D = StandardMaterial3D.new()
	dmat.albedo_color = Color(0.16, 0.19, 0.23, 1.0)
	desk.material_override = dmat
	add_child(desk)

	var screen: MeshInstance3D = MeshInstance3D.new()
	var sbox: BoxMesh = BoxMesh.new()
	sbox.size = Vector3(0.95, 0.56, 0.08)
	screen.mesh = sbox
	screen.position = Vector3(0.0, 1.15, -0.15)
	_screen_mat = StandardMaterial3D.new()
	_screen_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_screen_mat.albedo_color = Color(1.0, 0.72, 0.24, 1.0)
	_screen_mat.emission_enabled = true
	_screen_mat.emission = Color(1.0, 0.70, 0.20, 1.0)
	_screen_mat.emission_energy_multiplier = 2.0
	screen.material_override = _screen_mat
	add_child(screen)

	_light = OmniLight3D.new()
	_light.position = Vector3(0.0, 1.4, 0.3)
	_light.light_color = Color(1.0, 0.72, 0.24, 1.0)
	_light.light_energy = 2.4
	_light.omni_range = 5.5
	add_child(_light)

	_label = Label3D.new()
	_label.position = Vector3(0.0, 1.9, 0.0)
	_label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	_label.font_size = 24
	_label.outline_size = 8
	_label.modulate = Color(1.0, 0.78, 0.26, 1.0)
	_label.text = "[E] SECURE INTEL"
	_label.visible = false
	add_child(_label)


func can_interact(_player: Node) -> bool:
	return not completed


func get_prompt_text(_player: Node) -> String:
	return "[E] SECURE INTEL (%s)" % terminal_label if not completed else ""


func interact(_player: Node) -> String:
	if completed:
		return ""
	completed = true
	GameState.objective_complete = true
	_screen_mat.albedo_color = Color(0.28, 0.96, 0.72, 1.0)
	_screen_mat.emission = Color(0.28, 0.96, 0.72, 1.0)
	_light.light_color = Color(0.28, 0.96, 0.72, 1.0)
	_label.text = "INTEL SECURED — EXTRACT!"
	_label.modulate = Color(0.32, 0.98, 0.76, 1.0)
	AudioManager.play_sfx("res://assets/audio/radio_click.mp3", 0.02, 1.0)
	return "INTEL SECURED — HEAD TO SOUTH GATE EXTRACTION"
