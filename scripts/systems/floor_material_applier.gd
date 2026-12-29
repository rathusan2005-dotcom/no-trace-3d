class_name FloorMaterialApplier
extends Node

## Applies calm, matte, cohesive CC0 textures matching No Trace 1 Mission 4's aesthetic:
## - No noisy high-frequency normal maps (prevents sparkling static under pixelation)
## - Deep matte charcoal OIS containers (zero shiny metallic glare)
## - Dark Prussian-charcoal asphalt & calm warm concrete interior

const MATERIAL_MAP: Array[Dictionary] = [
	{
		"nodes": ["../NavigationRegion3D/YardFloor_1F"],
		"dir": "res://assets/textures/asphalt",
		"scale": Vector3(0.28, 0.28, 0.28),
		"tint": Color(0.46, 0.56, 0.66, 1.0),
		"roughness": 0.90,
		"metallic": 0.02,
	},
	{
		"nodes": ["../NavigationRegion3D/Breaker_Floor"],
		"dir": "res://assets/textures/concrete",
		"scale": Vector3(0.38, 0.38, 0.38),
		"tint": Color(0.58, 0.50, 0.40, 1.0),
		"roughness": 0.92,
		"metallic": 0.0,
	},
	{
		"nodes": [
			"../NavigationRegion3D/Catwalk_2F",
			"../NavigationRegion3D/EastStairsRamp",
			"../NavigationRegion3D/Landing_2F",
		],
		"dir": "res://assets/textures/grating",
		"scale": Vector3(0.85, 0.85, 0.85),
		"tint": Color(0.56, 0.66, 0.76, 1.0),
		"roughness": 0.68,
		"metallic": 0.32,
	},
	{
		"nodes": ["../NavigationRegion3D/SecurityFloor_2F"],
		"dir": "res://assets/textures/marble-slate",
		"scale": Vector3(0.35, 0.35, 0.35),
		"tint": Color(0.40, 0.58, 0.70, 1.0),
		"roughness": 0.78,
		"metallic": 0.06,
	},
	{
		"nodes": [
			"../NavigationRegion3D/ContainerWest",
			"../NavigationRegion3D/ContainerNorth",
		],
		"dir": "res://assets/textures/corrugated-steel",
		"scale": Vector3(0.45, 0.45, 0.45),
		"tint": Color(0.20, 0.24, 0.29, 1.0),
		"roughness": 0.92,
		"metallic": 0.08,
	},
	{
		"nodes": ["../NavigationRegion3D/ContainerEast"],
		"dir": "res://assets/textures/corrugated-rust",
		"scale": Vector3(0.45, 0.45, 0.45),
		"tint": Color(0.34, 0.21, 0.18, 1.0),
		"roughness": 0.93,
		"metallic": 0.05,
	},
]


func _ready() -> void:
	for entry: Dictionary in MATERIAL_MAP:
		var mat: StandardMaterial3D = _build_calm_material(
			str(entry["dir"]),
			entry["scale"],
			entry["tint"],
			float(entry["roughness"]),
			float(entry["metallic"])
		)
		if mat == null:
			continue
		for np: String in entry["nodes"]:
			var node: Node = get_node_or_null(np)
			if node is CSGBox3D:
				(node as CSGBox3D).material = mat


func _build_calm_material(
	tex_dir: String,
	uv_scale: Vector3,
	tint: Color,
	rough: float,
	metal: float
) -> StandardMaterial3D:
	var color_path: String = "%s/color.jpg" % tex_dir
	if not ResourceLoader.exists(color_path):
		return null

	var mat: StandardMaterial3D = StandardMaterial3D.new()
	mat.albedo_texture = load(color_path) as Texture2D
	mat.albedo_color = tint
	mat.metallic = metal
	mat.roughness = rough
	mat.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST_WITH_MIPMAPS
	mat.uv1_triplanar = true
	mat.uv1_world_triplanar = true
	mat.uv1_scale = uv_scale
	# Intentionally skip noisy high-frequency normal maps for crisp, calm NT1 silhouettes.
	return mat
