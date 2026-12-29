class_name FloorMaterialApplier
extends Node

## Applies carried-over CC0 ambientCG PBR textures with triplanar world-space UVs
## to greybox CSG nodes so 1F asphalt, 1F concrete breaker room, 2F metallic grating,
## 2F cyan slate security office, and corrugated containers read effortlessly at a glance.

const MATERIAL_MAP: Array[Dictionary] = [
	{
		"nodes": ["../NavigationRegion3D/YardFloor_1F"],
		"dir": "res://assets/textures/asphalt",
		"scale": Vector3(0.32, 0.32, 0.32),
		"tint": Color(0.75, 0.80, 0.86, 1.0),
		"roughness_scale": 0.90,
		"metallic": 0.05,
	},
	{
		"nodes": ["../NavigationRegion3D/Breaker_Floor"],
		"dir": "res://assets/textures/concrete",
		"scale": Vector3(0.45, 0.45, 0.45),
		"tint": Color(0.88, 0.80, 0.68, 1.0),
		"roughness_scale": 1.0,
		"metallic": 0.0,
	},
	{
		"nodes": [
			"../NavigationRegion3D/Catwalk_2F",
			"../NavigationRegion3D/EastStairsRamp",
			"../NavigationRegion3D/Landing_2F",
		],
		"dir": "res://assets/textures/grating",
		"scale": Vector3(0.95, 0.95, 0.95),
		"tint": Color(0.88, 0.94, 1.0, 1.0),
		"roughness_scale": 0.72,
		"metallic": 0.62,
	},
	{
		"nodes": ["../NavigationRegion3D/SecurityFloor_2F"],
		"dir": "res://assets/textures/marble-slate",
		"scale": Vector3(0.42, 0.42, 0.42),
		"tint": Color(0.56, 0.76, 0.88, 1.0),
		"roughness_scale": 0.65,
		"metallic": 0.15,
	},
	{
		"nodes": [
			"../NavigationRegion3D/ContainerWest",
			"../NavigationRegion3D/ContainerNorth",
		],
		"dir": "res://assets/textures/corrugated-steel",
		"scale": Vector3(0.55, 0.55, 0.55),
		"tint": Color(0.55, 0.64, 0.74, 1.0),
		"roughness_scale": 0.85,
		"metallic": 0.35,
	},
	{
		"nodes": ["../NavigationRegion3D/ContainerEast"],
		"dir": "res://assets/textures/corrugated-rust",
		"scale": Vector3(0.55, 0.55, 0.55),
		"tint": Color(0.85, 0.68, 0.60, 1.0),
		"roughness_scale": 0.90,
		"metallic": 0.25,
	},
]


func _ready() -> void:
	for entry: Dictionary in MATERIAL_MAP:
		var mat: StandardMaterial3D = _build_pbr_material(
			str(entry["dir"]),
			entry["scale"],
			entry["tint"],
			float(entry["roughness_scale"]),
			float(entry["metallic"])
		)
		if mat == null:
			continue
		for np: String in entry["nodes"]:
			var node: Node = get_node_or_null(np)
			if node is CSGBox3D:
				(node as CSGBox3D).material = mat


func _build_pbr_material(
	tex_dir: String,
	uv_scale: Vector3,
	tint: Color,
	rough_scale: float,
	metal: float
) -> StandardMaterial3D:
	var color_path: String = "%s/color.jpg" % tex_dir
	if not ResourceLoader.exists(color_path):
		return null

	var mat: StandardMaterial3D = StandardMaterial3D.new()
	mat.albedo_texture = load(color_path) as Texture2D
	mat.albedo_color = tint
	mat.metallic = metal
	mat.roughness = rough_scale
	mat.uv1_triplanar = true
	mat.uv1_world_triplanar = true
	mat.uv1_scale = uv_scale

	var normal_path: String = "%s/normal.jpg" % tex_dir
	if ResourceLoader.exists(normal_path):
		mat.normal_enabled = true
		mat.normal_texture = load(normal_path) as Texture2D
		mat.normal_scale = 0.85

	var rough_path: String = "%s/roughness.jpg" % tex_dir
	if ResourceLoader.exists(rough_path):
		mat.roughness_texture = load(rough_path) as Texture2D

	return mat
