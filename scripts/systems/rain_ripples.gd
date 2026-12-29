class_name RainRipples
extends Node3D

## Spawns 36 expanding circular raindrop ripple rings scattered across the exterior
## wet asphalt yard (porting No Trace 1's tactile ambient rain atmosphere).

const RIPPLE_COUNT: int = 36

var _rng: RandomNumberGenerator = RandomNumberGenerator.new()
var _rings: Array[Dictionary] = []


func _ready() -> void:
	_rng.seed = 8087
	var torus: TorusMesh = TorusMesh.new()
	torus.inner_radius = 0.86
	torus.outer_radius = 1.0
	torus.rings = 16
	torus.ring_segments = 6

	for i: int in RIPPLE_COUNT:
		var mi: MeshInstance3D = MeshInstance3D.new()
		mi.mesh = torus
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		var mat: StandardMaterial3D = StandardMaterial3D.new()
		mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		mat.albedo_color = Color(0.56, 0.78, 0.92, 0.0)
		mi.material_override = mat
		add_child(mi)

		var entry: Dictionary = {
			"node": mi,
			"mat": mat,
			"age": _rng.randf_range(0.0, 0.75),
			"duration": _rng.randf_range(0.55, 0.90),
			"max_r": _rng.randf_range(0.32, 0.56),
		}
		_respawn(entry)
		_rings.append(entry)


func _process(delta: float) -> void:
	for entry: Dictionary in _rings:
		var age: float = float(entry["age"]) + delta
		var dur: float = float(entry["duration"])
		if age >= dur:
			age = 0.0
			_respawn(entry)
		entry["age"] = age
		var t: float = age / dur
		var r: float = lerpf(0.06, float(entry["max_r"]), t)
		var mi: MeshInstance3D = entry["node"] as MeshInstance3D
		var mat: StandardMaterial3D = entry["mat"] as StandardMaterial3D
		mi.scale = Vector3(r, 0.08, r)
		mat.albedo_color.a = (1.0 - t) * (1.0 - t) * 0.42


func _respawn(entry: Dictionary) -> void:
	var mi: MeshInstance3D = entry["node"] as MeshInstance3D
	mi.position = Vector3(
		_rng.randf_range(-13.0, 11.5),
		0.032,
		_rng.randf_range(-8.0, 11.5)
	)
