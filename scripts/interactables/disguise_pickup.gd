class_name DisguisePickup
extends Node3D

## Zone-scoped uniform pickup ([T]). Equips the disguise on the player and
## auto-holsters their weapon so they immediately blend past normal guards.

@export var disguise_id: String = "technician"
@export var disguise_label: String = "TECHNICIAN UNIFORM"

var collected: bool = false
var _visual: Node3D
var _label: Label3D


func _ready() -> void:
	add_to_group("disguise_pickups")

	_visual = Node3D.new()
	add_child(_visual)

	var folded: MeshInstance3D = MeshInstance3D.new()
	var box: BoxMesh = BoxMesh.new()
	box.size = Vector3(0.62, 0.24, 0.48)
	folded.mesh = box
	folded.position = Vector3(0.0, 0.14, 0.0)
	var mat: StandardMaterial3D = StandardMaterial3D.new()
	mat.albedo_color = Color(0.92, 0.72, 0.18, 1.0)
	mat.roughness = 0.75
	mat.emission_enabled = true
	mat.emission = Color(0.92, 0.70, 0.14, 1.0)
	mat.emission_energy_multiplier = 0.35
	folded.material_override = mat
	_visual.add_child(folded)

	var stripe: MeshInstance3D = MeshInstance3D.new()
	var sbox: BoxMesh = BoxMesh.new()
	sbox.size = Vector3(0.64, 0.06, 0.50)
	stripe.mesh = sbox
	stripe.position = Vector3(0.0, 0.18, 0.0)
	var smat: StandardMaterial3D = StandardMaterial3D.new()
	smat.albedo_color = Color(0.95, 0.98, 1.0, 1.0)
	smat.emission_enabled = true
	smat.emission = Color(0.7, 0.9, 1.0, 1.0)
	smat.emission_energy_multiplier = 0.65
	stripe.material_override = smat
	_visual.add_child(stripe)

	_label = Label3D.new()
	_label.position = Vector3(0.0, 0.72, 0.0)
	_label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	_label.font_size = 20
	_label.outline_size = 6
	_label.modulate = Color(1.0, 0.84, 0.26, 0.95)
	_label.text = "[T] %s" % disguise_label
	_label.visible = false
	add_child(_label)


func can_take() -> bool:
	return not collected


func take() -> String:
	if collected:
		return ""
	collected = true
	_visual.visible = false
	_label.visible = false
	AudioManager.play_sfx("res://assets/audio/cloth_rustle.mp3", 0.05, 0.0)
	return disguise_id
