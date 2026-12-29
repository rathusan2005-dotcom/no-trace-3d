class_name SecurityTerminal
extends Node3D

## Compound CCTV security terminal. Interacting disables all active SecurityCamera
## nodes cleanly without creating Evidence, preserving No Trace purity.

@export var terminal_label: String = "CUSTOMS CCTV TERMINAL"

var hacked: bool = false

var _screen_mats: Array[StandardMaterial3D] = []
var _light: OmniLight3D


func _ready() -> void:
	add_to_group("interactables")
	_build_visuals()


func _build_visuals() -> void:
	var console_mat: StandardMaterial3D = StandardMaterial3D.new()
	console_mat.albedo_color = Color(0.13, 0.16, 0.21, 1.0)
	console_mat.roughness = 0.58
	console_mat.metallic = 0.35

	var desk: MeshInstance3D = MeshInstance3D.new()
	var dbox: BoxMesh = BoxMesh.new()
	dbox.size = Vector3(1.65, 0.80, 0.72)
	desk.mesh = dbox
	desk.position = Vector3(0.0, 0.40, 0.0)
	desk.material_override = console_mat
	add_child(desk)

	var bezel_mat: StandardMaterial3D = StandardMaterial3D.new()
	bezel_mat.albedo_color = Color(0.08, 0.10, 0.13, 1.0)
	bezel_mat.roughness = 0.45
	bezel_mat.metallic = 0.55

	var monitor_layouts: Array[Dictionary] = [
		{"pos": Vector3(-0.56, 1.12, -0.06), "yaw": 0.26, "size": Vector3(0.48, 0.34, 0.05)},
		{"pos": Vector3(0.0, 1.15, -0.14), "yaw": 0.0, "size": Vector3(0.56, 0.38, 0.05)},
		{"pos": Vector3(0.56, 1.12, -0.06), "yaw": -0.26, "size": Vector3(0.48, 0.34, 0.05)},
	]

	for spec: Dictionary in monitor_layouts:
		var pivot: Node3D = Node3D.new()
		pivot.position = spec["pos"] as Vector3
		pivot.rotation.y = float(spec["yaw"])
		add_child(pivot)

		var sz: Vector3 = spec["size"] as Vector3
		var bezel: MeshInstance3D = MeshInstance3D.new()
		var bbox: BoxMesh = BoxMesh.new()
		bbox.size = sz
		bezel.mesh = bbox
		bezel.material_override = bezel_mat
		pivot.add_child(bezel)

		var screen: MeshInstance3D = MeshInstance3D.new()
		var sbox: BoxMesh = BoxMesh.new()
		sbox.size = Vector3(sz.x - 0.05, sz.y - 0.05, 0.02)
		screen.mesh = sbox
		screen.position = Vector3(0.0, 0.0, sz.z * 0.5)
		var smat: StandardMaterial3D = StandardMaterial3D.new()
		smat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		smat.albedo_color = Color(0.24, 0.88, 1.0, 1.0)
		smat.emission_enabled = true
		smat.emission = Color(0.20, 0.82, 0.98, 1.0)
		smat.emission_energy_multiplier = 2.0
		screen.material_override = smat
		_screen_mats.append(smat)
		pivot.add_child(screen)

	_light = OmniLight3D.new()
	_light.position = Vector3(0.0, 1.38, 0.35)
	_light.light_color = Color(0.24, 0.88, 1.0, 1.0)
	_light.light_energy = 2.2
	_light.omni_range = 5.2
	add_child(_light)


func can_interact(_player: Node) -> bool:
	return not hacked


func get_prompt_text(_player: Node) -> String:
	return "[E] DISABLE CCTV (%s)" % terminal_label if not hacked else ""


func interact(_player: Node) -> String:
	if hacked:
		return ""
	hacked = true

	if is_inside_tree():
		var tree: SceneTree = get_tree()
		if tree != null:
			for node: Node in tree.get_nodes_in_group("security_cameras"):
				if not (node is StaticBody3D) and node.has_method("disable_via_terminal"):
					node.call("disable_via_terminal")

	var ok_col: Color = Color(0.28, 0.96, 0.68, 1.0)
	for smat: StandardMaterial3D in _screen_mats:
		smat.albedo_color = ok_col
		smat.emission = ok_col
		smat.emission_energy_multiplier = 1.4
	if _light != null:
		_light.light_color = ok_col
		_light.light_energy = 1.4

	var audio: Node = get_node_or_null("/root/AudioManager") if is_inside_tree() else null
	if audio != null and audio.has_method("play_sfx"):
		audio.call("play_sfx", "res://assets/audio/radio_click.mp3", 0.02, 0.5)

	return "CCTV NETWORK DISABLED — NO TRACE INTACT"
