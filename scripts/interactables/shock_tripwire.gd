class_name ShockTripwire
extends Area3D

## Doorframe-scale silent shock tripwire gadget ([4] Trap Slot).
## Silently knocks out the first patrolling/investigating guard who crosses the wire.

@export var span_width: float = 2.2

var _armed: bool = true
var _flash_light: OmniLight3D


func _ready() -> void:
	collision_layer = 0
	collision_mask = 1 << 2  # Layer 3: Guard
	body_entered.connect(_on_body_entered)

	var col: CollisionShape3D = CollisionShape3D.new()
	var box: BoxShape3D = BoxShape3D.new()
	box.size = Vector3(span_width, 0.9, 0.35)
	col.shape = box
	col.position = Vector3(0.0, 0.55, 0.0)
	add_child(col)

	# Side anchor pylons
	for side: float in [-span_width * 0.5, span_width * 0.5]:
		var post: MeshInstance3D = MeshInstance3D.new()
		var pmesh: BoxMesh = BoxMesh.new()
		pmesh.size = Vector3(0.10, 0.85, 0.10)
		post.mesh = pmesh
		post.position = Vector3(side, 0.42, 0.0)
		var pmat: StandardMaterial3D = StandardMaterial3D.new()
		pmat.albedo_color = Color(0.18, 0.22, 0.26, 1.0)
		post.material_override = pmat
		add_child(post)

	# Glowing thin cyan tripwire beam
	var wire: MeshInstance3D = MeshInstance3D.new()
	var wmesh: BoxMesh = BoxMesh.new()
	wmesh.size = Vector3(span_width, 0.03, 0.03)
	wire.mesh = wmesh
	wire.position = Vector3(0.0, 0.52, 0.0)
	var wmat: StandardMaterial3D = StandardMaterial3D.new()
	wmat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	wmat.albedo_color = Color(0.28, 0.94, 1.0, 0.95)
	wmat.emission_enabled = true
	wmat.emission = Color(0.28, 0.94, 1.0, 1.0)
	wmat.emission_energy_multiplier = 2.8
	wire.material_override = wmat
	add_child(wire)

	_flash_light = OmniLight3D.new()
	_flash_light.position = Vector3(0.0, 0.65, 0.0)
	_flash_light.light_color = Color(0.28, 0.94, 1.0, 1.0)
	_flash_light.light_energy = 0.8
	_flash_light.omni_range = 3.2
	add_child(_flash_light)


func _on_body_entered(body: Node3D) -> void:
	if not _armed:
		return
	if body.is_in_group("guards") and body.has_method("apply_tripwire_shock"):
		if bool(body.apply_tripwire_shock()):
			_armed = false
			AudioManager.play_sfx("res://assets/audio/emp_zap.mp3", 0.06, 0.0)
			queue_free()
