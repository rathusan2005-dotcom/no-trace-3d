class_name HidingSpot
extends Node3D

## Concealed container (dumpster / locker) where dragged bodies become permanently
## invisible to guards and stop counting as Evidence.

@export var spot_label: String = "DUMPSTER"
@export var capacity: int = 2
@export var box_size: Vector3 = Vector3(1.8, 1.25, 1.1)

var stored_count: int = 0
var _label: Label3D


func _ready() -> void:
	add_to_group("interactables")
	add_to_group("hiding_spots")

	var body: MeshInstance3D = MeshInstance3D.new()
	var mesh: BoxMesh = BoxMesh.new()
	mesh.size = box_size
	body.mesh = mesh
	body.position = Vector3(0.0, box_size.y * 0.5, 0.0)
	var mat: StandardMaterial3D = StandardMaterial3D.new()
	mat.albedo_color = Color(0.14, 0.28, 0.24, 1.0)
	mat.roughness = 0.72
	mat.metallic = 0.28
	body.material_override = mat
	add_child(body)

	var static_body: StaticBody3D = StaticBody3D.new()
	static_body.collision_layer = 1 << 6  # Layer 7: Cover
	static_body.collision_mask = 0
	var col: CollisionShape3D = CollisionShape3D.new()
	var shape: BoxShape3D = BoxShape3D.new()
	shape.size = box_size
	col.shape = shape
	col.position = Vector3(0.0, box_size.y * 0.5, 0.0)
	static_body.add_child(col)
	add_child(static_body)

	_label = Label3D.new()
	_label.position = Vector3(0.0, box_size.y + 0.45, 0.0)
	_label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	_label.font_size = 18
	_label.outline_size = 6
	_label.modulate = Color(0.45, 0.88, 0.78, 0.90)
	_label.text = "%s (%d/%d)" % [spot_label, stored_count, capacity]
	_label.visible = false
	add_child(_label)


func can_interact(player: Node) -> bool:
	if stored_count >= capacity:
		return false
	if player != null and player.has_method("is_dragging_body"):
		return bool(player.is_dragging_body())
	return false


func get_prompt_text(_player: Node) -> String:
	return "[E] HIDE BODY IN %s" % spot_label


func interact(player: Node) -> String:
	if stored_count >= capacity:
		return "%s FULL" % spot_label
	if player != null and player.has_method("hide_dragged_body"):
		if bool(player.hide_dragged_body()):
			stored_count += 1
			_label.text = "%s (%d/%d)" % [spot_label, stored_count, capacity]
			AudioManager.play_sfx("res://assets/audio/hide_locker.mp3", 0.04, 0.0)
			return "BODY HIDDEN IN %s" % spot_label
	return ""
