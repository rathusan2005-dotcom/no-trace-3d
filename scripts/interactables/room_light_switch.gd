class_name RoomLightSwitch
extends Node3D

## Per-room light switch: cuts linked room lights, flips indicator LED,
## and dispatches nearby guards to investigate with active weapon flashlights.

@export var switch_label: String = "BREAKER ROOM LIGHTS"
@export var linked_light_paths: Array[NodePath] = []
@export var room_zone_center: Vector3 = Vector3.ZERO
@export var room_radius: float = 6.5

var lights_on: bool = true

var _lights: Array[Light3D] = []
var _indicator_mat: StandardMaterial3D
var _label: Label3D


func _ready() -> void:
	add_to_group("interactables")
	for p: NodePath in linked_light_paths:
		var l: Light3D = get_node_or_null(p) as Light3D
		if l != null:
			_lights.append(l)

	var plate: MeshInstance3D = MeshInstance3D.new()
	var box: BoxMesh = BoxMesh.new()
	box.size = Vector3(0.24, 0.36, 0.12)
	plate.mesh = box
	var pmat: StandardMaterial3D = StandardMaterial3D.new()
	pmat.albedo_color = Color(0.18, 0.21, 0.24, 1.0)
	plate.material_override = pmat
	add_child(plate)

	var led: MeshInstance3D = MeshInstance3D.new()
	led.position = Vector3(0.0, 0.08, 0.07)
	var lbox: BoxMesh = BoxMesh.new()
	lbox.size = Vector3(0.10, 0.10, 0.04)
	led.mesh = lbox
	_indicator_mat = StandardMaterial3D.new()
	_indicator_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_indicator_mat.albedo_color = Color(1.0, 0.78, 0.26, 1.0)
	led.material_override = _indicator_mat
	add_child(led)

	_label = Label3D.new()
	_label.position = Vector3(0.0, 0.65, 0.0)
	_label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	_label.font_size = 20
	_label.outline_size = 6
	_label.modulate = Color(1.0, 0.80, 0.32, 0.92)
	_label.text = "[E] CUT LIGHTS"
	_label.visible = false
	add_child(_label)


func can_interact(_player: Node) -> bool:
	return true


func get_prompt_text(_player: Node) -> String:
	return ("[E] CUT %s" % switch_label) if lights_on else ("[E] RESTORE %s" % switch_label)


func interact(_player: Node) -> String:
	lights_on = not lights_on
	for l: Light3D in _lights:
		l.visible = lights_on

	_indicator_mat.albedo_color = Color(1.0, 0.78, 0.26, 1.0) if lights_on else Color(1.0, 0.22, 0.18, 1.0)
	_label.text = "[E] CUT LIGHTS" if lights_on else "LIGHTS OFF"
	_label.modulate = Color(1.0, 0.80, 0.32, 0.92) if lights_on else Color(1.0, 0.36, 0.30, 0.92)

	AudioManager.play_sfx("res://assets/audio/radio_click.mp3", 0.05, 0.0)
	NoiseBus.emit_noise(global_position, 9.0, 0, self, false)

	if not lights_on:
		var center: Vector3 = room_zone_center if room_zone_center != Vector3.ZERO else global_position
		for g: Node in get_tree().get_nodes_in_group("guards"):
			if g.has_method("on_room_lights_cut"):
				g.on_room_lights_cut(center, room_radius, global_position)
		return "LIGHTS CUT — %s" % switch_label

	return "LIGHTS RESTORED — %s" % switch_label
