class_name ExtractionZone
extends Area3D

## Dynamic Extraction pad: opens immediately once GameState.objective_complete is true
## and NO living guard is actively ALERT.

signal extracted()

@export var zone_size: Vector3 = Vector3(4.2, 2.0, 2.6)

var _player_inside: bool = false
var _pad_mat: StandardMaterial3D
var _beacon_mat: StandardMaterial3D
var _label: Label3D


func _ready() -> void:
	collision_layer = 0
	collision_mask = 1 << 1  # Layer 2: Player
	body_entered.connect(_on_body_entered)
	body_exited.connect(_on_body_exited)

	var col: CollisionShape3D = CollisionShape3D.new()
	var box: BoxShape3D = BoxShape3D.new()
	box.size = zone_size
	col.shape = box
	col.position = Vector3(0.0, zone_size.y * 0.5, 0.0)
	add_child(col)

	var pad: MeshInstance3D = MeshInstance3D.new()
	var pmesh: BoxMesh = BoxMesh.new()
	pmesh.size = Vector3(zone_size.x, 0.04, zone_size.z)
	pad.mesh = pmesh
	pad.position = Vector3(0.0, 0.02, 0.0)
	_pad_mat = StandardMaterial3D.new()
	_pad_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_pad_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_pad_mat.albedo_color = Color(0.45, 0.52, 0.58, 0.25)
	pad.material_override = _pad_mat
	add_child(pad)

	_beacon_mat = StandardMaterial3D.new()
	_beacon_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_beacon_mat.albedo_color = Color(0.45, 0.52, 0.58, 0.9)
	for cx: float in [-zone_size.x * 0.48, zone_size.x * 0.48]:
		for cz: float in [-zone_size.z * 0.48, zone_size.z * 0.48]:
			var post: MeshInstance3D = MeshInstance3D.new()
			var pm: BoxMesh = BoxMesh.new()
			pm.size = Vector3(0.08, 0.65, 0.08)
			post.mesh = pm
			post.position = Vector3(cx, 0.32, cz)
			post.material_override = _beacon_mat
			add_child(post)

	_label = Label3D.new()
	_label.position = Vector3(0.0, 1.5, 0.0)
	_label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	_label.font_size = 24
	_label.outline_size = 8
	_label.modulate = Color(0.62, 0.70, 0.78, 0.85)
	_label.text = "EXTRACTION (LOCKED)"
	_label.visible = false
	add_child(_label)


func _process(_delta: float) -> void:
	if GameState.infiltration_complete:
		return

	var any_alert: bool = _any_guard_alert()
	var can_go: bool = ExtractionRules.can_extract(GameState.objective_complete, any_alert)

	if not GameState.objective_complete:
		_pad_mat.albedo_color = Color(0.45, 0.52, 0.58, 0.20)
		_beacon_mat.albedo_color = Color(0.45, 0.52, 0.58, 0.85)
	elif any_alert:
		_pad_mat.albedo_color = Color(1.0, 0.24, 0.20, 0.35)
		_beacon_mat.albedo_color = Color(1.0, 0.24, 0.20, 1.0)
	else:
		_pad_mat.albedo_color = Color(0.24, 0.96, 0.72, 0.38)
		_beacon_mat.albedo_color = Color(0.24, 0.98, 0.76, 1.0)

	if can_go and _player_inside:
		GameState.infiltration_complete = true
		extracted.emit()
		AudioManager.play_sfx("res://assets/audio/bgm/mission_complete.mp3", 0.0, -6.0)


func _any_guard_alert() -> bool:
	for g: Node in get_tree().get_nodes_in_group("guards"):
		if g.has_method("is_actively_alert") and bool(g.is_actively_alert()):
			return true
	return false


func _on_body_entered(body: Node3D) -> void:
	if body is PlayerController:
		_player_inside = true


func _on_body_exited(body: Node3D) -> void:
	if body is PlayerController:
		_player_inside = false
