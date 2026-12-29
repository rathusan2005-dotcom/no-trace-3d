class_name Mission01Pier14
extends Node3D

## Mission 01 — Cold Return: Pier 14 Intermodal Rail & Shipping Depot
## 52m x 36m (X: -26..+26, Z: -18..+18) | Elevations: 1F (y = 0.0m), 2F (y = 3.6m)
## Built strictly with solid StaticBody3D + BoxShape3D + BoxMesh geometry inside
## NavigationRegion3D so RuntimeNavBaker bakes 1F <-> 2F cleanly with zero CSG warnings.

const LAYER_WORLD: int = 1
const LAYER_WORLD_COVER: int = 1 | (1 << 6)

const GUARD_SCENE_PATH: String = "res://scenes/guards/guard.tscn"
const OFFICE_POD_PATH: String = "res://scenes/clusters/office_pod.tscn"
const GUARD_DESK_PATH: String = "res://scenes/clusters/guard_desk.tscn"
const CARGO_PALLET_PATH: String = "res://scenes/clusters/cargo_pallet_corner.tscn"
const WALL_CONDUIT_PATH: String = "res://scenes/clusters/wall_conduit_strip.tscn"

const ACCENT_VOSS: Color = Color(1.0, 0.72, 0.24, 1.0)
const ACCENT_GHOST: Color = Color(0.32, 0.90, 1.0, 1.0)
const ACCENT_PORT: Color = Color(0.45, 0.74, 1.0, 1.0)
const ACCENT_KELLER: Color = Color(1.0, 0.28, 0.24, 1.0)

const EXTERIOR_RIPPLE_COUNT: int = 56

var _nav_region: NavigationRegion3D = null
var _nav_baker: RuntimeNavBaker = null
var _player: Node3D = null
var _cutaway: CutawayController = null
var _comms_overlay: CommsOverlay = null
var _comms_director: CommsDirector = null

var _world_props: Node3D = null
var _floor2_cutaway: Node3D = null
var _extraction_zone: ExtractionZone = null
var _obj1_container: MissionObjectiveNode = null
var _obj2_deaddrop: MissionObjectiveNode = null

var _guard_p3: GuardController = null
var _guard_m9: GuardController = null
var _guards: Array[GuardController] = []
var _customs_lights: Array[Light3D] = []
var _floor2_hide_extras: Array[Node3D] = []
var _burn_lights: Array[OmniLight3D] = []

var _mats: Dictionary = {}
var _cone_shader: Shader = null
var _puddle_shader: Shader = null
var _chain_link_mat: ShaderMaterial = null

var _rng: RandomNumberGenerator = RandomNumberGenerator.new()
var _ripples: Array[Dictionary] = []
var _flicker_time: float = 0.0


func _ready() -> void:
	_rng.seed = 14041

	GameState.configure_mission(
		"PIER 14 · COLD RETURN",
		[
			{"id": "inspect_container_04", "title": "INSPECT CONTAINER #04"},
			{"id": "retrieve_dead_drop", "title": "RETRIEVE 2F DEAD-DROP"},
		],
		"EXTRACT AT HARBOR SKIFF"
	)

	_nav_region = get_node_or_null("NavigationRegion3D") as NavigationRegion3D
	_nav_baker = _nav_region as RuntimeNavBaker
	_player = get_node_or_null("Player") as Node3D
	_cutaway = get_node_or_null("CutawayController") as CutawayController
	_comms_overlay = get_node_or_null("CommsOverlay") as CommsOverlay

	_world_props = Node3D.new()
	_world_props.name = "WorldProps"
	add_child(_world_props)

	_setup_sky_reflections()
	_build_materials()
	_build_base_floors_and_perimeter()
	_build_zone_a_pier_and_gate()
	_build_zone_b_rail_and_customs()
	_build_zone_c_container_yard()
	_build_zone_d_warehouse_and_2f_dispatch()
	_place_cameras()
	_place_guards()
	_place_cover_points()
	_setup_cutaway_controller()
	_setup_weather_and_audio()
	_setup_comms_director()

	call_deferred("_finalize_nav_and_patrols")


func _process(delta: float) -> void:
	_tick_exterior_ripples(delta)
	_tick_burn_flicker(delta)


func _finalize_nav_and_patrols() -> void:
	if _nav_baker != null:
		_nav_baker.bake_now()
	for guard: GuardController in _guards:
		if is_instance_valid(guard) and not guard.patrol_points.is_empty():
			guard.set_patrol_points(guard.patrol_points)


# ------------------------------------------------------------------------------
# SKY, MATERIALS & SHADERS
# ------------------------------------------------------------------------------

func _setup_sky_reflections() -> void:
	var we: WorldEnvironment = get_node_or_null("WorldEnvironment") as WorldEnvironment
	if we == null or we.environment == null:
		return
	var hdri_path: String = "res://assets/textures/hdri/night-noir.jpg"
	if not ResourceLoader.exists(hdri_path):
		return
	var sky_mat: PanoramaSkyMaterial = PanoramaSkyMaterial.new()
	sky_mat.panorama = load(hdri_path) as Texture2D
	var sky: Sky = Sky.new()
	sky.sky_material = sky_mat
	we.environment.sky = sky
	we.environment.reflected_light_source = Environment.REFLECTION_SOURCE_SKY
	we.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	we.environment.background_mode = Environment.BG_COLOR


func _build_materials() -> void:
	_cone_shader = load("res://assets/shaders/volumetric_cone.gdshader") as Shader
	_puddle_shader = load("res://assets/shaders/wet_puddle.gdshader") as Shader

	_mats["asphalt"] = _make_pbr_mat(
		"res://assets/textures/asphalt/color.jpg",
		Vector3(0.26, 0.26, 0.26),
		Color(0.56, 0.66, 0.78, 1.0),
		0.56,
		0.08,
		0.72
	)
	_mats["road"] = _make_pbr_mat(
		"res://assets/textures/road/color.jpg",
		Vector3(0.24, 0.24, 0.24),
		Color(0.52, 0.62, 0.74, 1.0),
		0.52,
		0.08,
		0.68
	)
	_mats["ballast"] = _make_pbr_mat(
		"res://assets/textures/asphalt-cracked/color.jpg",
		Vector3(0.40, 0.40, 0.40),
		Color(0.46, 0.44, 0.43, 1.0),
		0.88,
		0.02,
		0.82
	)
	_mats["concrete"] = _make_pbr_mat(
		"res://assets/textures/concrete/color.jpg",
		Vector3(0.32, 0.32, 0.32),
		Color(0.60, 0.65, 0.70, 1.0),
		0.84,
		0.02,
		0.55
	)
	_mats["concrete_warm"] = _make_pbr_mat(
		"res://assets/textures/concrete/color.jpg",
		Vector3(0.36, 0.36, 0.36),
		Color(0.54, 0.58, 0.62, 1.0),
		0.82,
		0.02,
		0.55
	)
	_mats["concrete_dark"] = _make_pbr_mat(
		"res://assets/textures/concrete/color.jpg",
		Vector3(0.30, 0.30, 0.30),
		Color(0.38, 0.44, 0.50, 1.0),
		0.76,
		0.04,
		0.60
	)
	_mats["marble_slate"] = _make_pbr_mat(
		"res://assets/textures/marble-slate/color.jpg",
		Vector3(0.36, 0.36, 0.36),
		Color(0.46, 0.60, 0.70, 1.0),
		0.46,
		0.08,
		0.44
	)
	_mats["office_tile"] = _make_pbr_mat(
		"res://assets/textures/tiles/color.jpg",
		Vector3(0.42, 0.42, 0.42),
		Color(0.64, 0.66, 0.68, 1.0),
		0.72,
		0.04,
		0.50
	)
	_mats["grating"] = _make_pbr_mat(
		"res://assets/textures/grating/color.jpg",
		Vector3(0.85, 0.85, 0.85),
		Color(0.64, 0.74, 0.84, 1.0),
		0.52,
		0.48,
		0.85
	)
	_mats["container_charcoal"] = _make_pbr_mat(
		"res://assets/textures/corrugated-steel/color.jpg",
		Vector3(0.42, 0.42, 0.42),
		Color(0.42, 0.49, 0.58, 1.0),
		0.64,
		0.34,
		0.90
	)
	_mats["container_navy"] = _make_pbr_mat(
		"res://assets/textures/corrugated-steel/color.jpg",
		Vector3(0.42, 0.42, 0.42),
		Color(0.38, 0.48, 0.62, 1.0),
		0.64,
		0.34,
		0.90
	)
	_mats["container_rust"] = _make_pbr_mat(
		"res://assets/textures/corrugated-rust/color.jpg",
		Vector3(0.42, 0.42, 0.42),
		Color(0.76, 0.46, 0.34, 1.0),
		0.70,
		0.24,
		0.90
	)
	_mats["boxcar_rust"] = _make_pbr_mat(
		"res://assets/textures/corrugated-rust/color.jpg",
		Vector3(0.45, 0.45, 0.45),
		Color(0.48, 0.38, 0.36, 1.0),
		0.74,
		0.22,
		0.86
	)
	_mats["shutter_steel"] = _make_pbr_mat(
		"res://assets/textures/shutter-steel/color.jpg",
		Vector3(0.46, 0.46, 0.46),
		Color(0.58, 0.64, 0.70, 1.0),
		0.58,
		0.42,
		0.82
	)
	_mats["planks"] = _make_pbr_mat(
		"res://assets/textures/planks/color.jpg",
		Vector3(0.50, 0.50, 0.50),
		Color(0.62, 0.50, 0.38, 1.0),
		0.80,
		0.0,
		0.72
	)
	_mats["steel_dark"] = _make_pbr_mat(
		"res://assets/textures/brushed-metal/color.jpg",
		Vector3(0.60, 0.60, 0.60),
		Color(0.32, 0.38, 0.46, 1.0),
		0.56,
		0.54,
		0.60
	)
	_mats["steel_gantry"] = _make_pbr_mat(
		"res://assets/textures/brushed-metal/color.jpg",
		Vector3(0.50, 0.50, 0.50),
		Color(0.54, 0.42, 0.30, 1.0),
		0.64,
		0.44,
		0.65
	)
	_mats["barrier"] = _make_solid_mat(Color(0.44, 0.48, 0.52, 1.0), 0.86, 0.02)
	_mats["yellow_safety"] = _make_solid_mat(Color(0.90, 0.68, 0.16, 1.0), 0.68, 0.16)
	_mats["black_safety"] = _make_solid_mat(Color(0.09, 0.11, 0.13, 1.0), 0.78, 0.12)
	_mats["tarp_olive"] = _make_solid_mat(Color(0.24, 0.31, 0.25, 1.0), 0.84, 0.02)
	_mats["tarp_dark"] = _make_solid_mat(Color(0.13, 0.16, 0.19, 1.0), 0.84, 0.04)
	_mats["suv_body"] = _make_solid_mat(Color(0.16, 0.21, 0.27, 1.0), 0.44, 0.42)
	_mats["suv_glass"] = _make_solid_mat(Color(0.06, 0.11, 0.16, 1.0), 0.16, 0.32)
	_mats["drum_red"] = _make_solid_mat(Color(0.64, 0.18, 0.15, 1.0), 0.66, 0.26)
	_mats["drum_charred"] = _make_solid_mat(Color(0.18, 0.15, 0.14, 1.0), 0.82, 0.24)
	_mats["accent_crimson"] = _make_solid_mat(Color(0.40, 0.12, 0.13, 1.0), 0.82, 0.04)
	_mats["corkboard"] = _make_solid_mat(Color(0.58, 0.45, 0.30, 1.0), 0.90, 0.0)
	_mats["paper_map"] = _make_solid_mat(Color(0.78, 0.72, 0.58, 1.0), 0.86, 0.0)
	_mats["cabinet_grey"] = _make_solid_mat(Color(0.36, 0.41, 0.46, 1.0), 0.66, 0.30)
	_mats["skiff_hull"] = _make_solid_mat(Color(0.22, 0.26, 0.31, 1.0), 0.66, 0.18)
	_mats["brass"] = _make_solid_mat(Color(0.90, 0.72, 0.30, 1.0), 0.32, 0.65)

	var cap_mat: StandardMaterial3D = StandardMaterial3D.new()
	cap_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	cap_mat.albedo_color = Color(0.025, 0.030, 0.038, 1.0)
	_mats["cutaway_cap"] = cap_mat

	var water_mat: StandardMaterial3D = StandardMaterial3D.new()
	water_mat.albedo_color = Color(0.03, 0.075, 0.115, 1.0)
	water_mat.roughness = 0.08
	water_mat.metallic = 0.24
	water_mat.metallic_specular = 0.90
	_mats["water"] = water_mat

	var white_paint: StandardMaterial3D = StandardMaterial3D.new()
	white_paint.albedo_color = Color(0.78, 0.82, 0.86, 0.70)
	white_paint.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	white_paint.roughness = 0.82
	_mats["road_line"] = white_paint

	var sodium_glow: StandardMaterial3D = StandardMaterial3D.new()
	sodium_glow.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	sodium_glow.albedo_color = Color(4.6, 2.5, 0.85, 1.0)
	_mats["sodium_glow"] = sodium_glow

	var amber_glow: StandardMaterial3D = StandardMaterial3D.new()
	amber_glow.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	amber_glow.albedo_color = Color(2.4, 1.65, 0.68, 1.0)
	_mats["amber_glow"] = amber_glow

	var lamp_shade_glow: StandardMaterial3D = StandardMaterial3D.new()
	lamp_shade_glow.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	lamp_shade_glow.albedo_color = Color(3.6, 2.6, 1.2, 1.0)
	_mats["lamp_shade_glow"] = lamp_shade_glow

	var ember_glow: StandardMaterial3D = StandardMaterial3D.new()
	ember_glow.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	ember_glow.albedo_color = Color(5.2, 1.9, 0.45, 1.0)
	_mats["ember_glow"] = ember_glow

	var cool_glow: StandardMaterial3D = StandardMaterial3D.new()
	cool_glow.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	cool_glow.albedo_color = Color(3.2, 4.0, 4.8, 1.0)
	_mats["cool_glow"] = cool_glow

	var cyan_glow: StandardMaterial3D = StandardMaterial3D.new()
	cyan_glow.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	cyan_glow.albedo_color = Color(0.55, 2.1, 2.5, 1.0)
	_mats["cyan_glow"] = cyan_glow

	var red_glow: StandardMaterial3D = StandardMaterial3D.new()
	red_glow.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	red_glow.albedo_color = Color(4.0, 0.35, 0.25, 1.0)
	_mats["red_glow"] = red_glow

	var crimson_strip_glow: StandardMaterial3D = StandardMaterial3D.new()
	crimson_strip_glow.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	crimson_strip_glow.albedo_color = Color(3.2, 0.38, 0.32, 1.0)
	_mats["crimson_strip_glow"] = crimson_strip_glow

	var shadow_core: StandardMaterial3D = StandardMaterial3D.new()
	shadow_core.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	shadow_core.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	shadow_core.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED
	shadow_core.albedo_color = Color(0.01, 0.02, 0.03, 0.34)
	shadow_core.render_priority = -1
	_mats["contact_shadow_core"] = shadow_core

	var shadow_edge: StandardMaterial3D = StandardMaterial3D.new()
	shadow_edge.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	shadow_edge.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	shadow_edge.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED
	shadow_edge.albedo_color = Color(0.01, 0.02, 0.03, 0.22)
	shadow_edge.render_priority = -2
	_mats["contact_shadow_edge"] = shadow_edge

	var cl_shader: Shader = load("res://assets/shaders/chain_link.gdshader") as Shader
	var cl_color: String = "res://assets/textures/chain-link/color.jpg"
	var cl_alpha: String = "res://assets/textures/chain-link/opacity.png"
	if cl_shader != null and ResourceLoader.exists(cl_color) and ResourceLoader.exists(cl_alpha):
		_chain_link_mat = ShaderMaterial.new()
		_chain_link_mat.shader = cl_shader
		_chain_link_mat.set_shader_parameter("albedo_tex", load(cl_color) as Texture2D)
		_chain_link_mat.set_shader_parameter("opacity_tex", load(cl_alpha) as Texture2D)
		_chain_link_mat.set_shader_parameter("tint", Color(0.56, 0.66, 0.76, 1.0))
		_chain_link_mat.set_shader_parameter("uv_scale", Vector2(2.2, 1.3))


func _make_pbr_mat(
	tex_path_or_dir: String,
	uv_scale: Vector3,
	tint: Color,
	rough: float,
	metal: float,
	normal_scale_val: float = 0.70
) -> StandardMaterial3D:
	var is_file: bool = tex_path_or_dir.ends_with(".jpg") or tex_path_or_dir.ends_with(".png")
	var dir_path: String = tex_path_or_dir.get_base_dir() if is_file else tex_path_or_dir.trim_suffix("/")
	var color_path: String = tex_path_or_dir if is_file else (dir_path + "/color.jpg")
	var normal_path: String = dir_path + "/normal.jpg"
	var rough_path: String = dir_path + "/roughness.jpg"
	var metal_path: String = dir_path + "/metalness.jpg"

	var mat: StandardMaterial3D = StandardMaterial3D.new()
	if ResourceLoader.exists(color_path):
		mat.albedo_texture = load(color_path) as Texture2D
	if ResourceLoader.exists(normal_path):
		mat.normal_enabled = true
		mat.normal_texture = load(normal_path) as Texture2D
		mat.normal_scale = normal_scale_val
	if ResourceLoader.exists(rough_path):
		mat.roughness_texture = load(rough_path) as Texture2D
	if ResourceLoader.exists(metal_path):
		mat.metallic_texture = load(metal_path) as Texture2D
	mat.albedo_color = tint
	mat.roughness = rough
	mat.metallic = metal
	mat.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST_WITH_MIPMAPS
	mat.uv1_triplanar = true
	mat.uv1_world_triplanar = true
	mat.uv1_scale = uv_scale
	return mat


func _make_solid_mat(col: Color, rough: float, metal: float) -> StandardMaterial3D:
	var mat: StandardMaterial3D = StandardMaterial3D.new()
	mat.albedo_color = col
	mat.roughness = rough
	mat.metallic = metal
	return mat


func _mat(key: String) -> Material:
	return _mats[key] as Material


# ------------------------------------------------------------------------------
# BASE GROUND SLABS, HARBOR RECESS & OUTER PERIMETER
# ------------------------------------------------------------------------------

func _build_base_floors_and_perimeter() -> void:
	# Main walkable 1F Pier 14 slab (X: -26..+26, Z: -18..+14.4)
	_add_solid_box(
		_nav_region,
		"PierFloor_Main",
		Vector3(0.0, -0.25, -1.8),
		Vector3(52.0, 0.5, 32.4),
		_mat("asphalt"),
		false
	)
	# South-East approach road apron slab (X: -14.8..+26, Z: +14.4..+18.0)
	_add_solid_box(
		_nav_region,
		"PierFloor_SouthEast",
		Vector3(5.6, -0.25, 16.2),
		Vector3(40.8, 0.5, 3.6),
		_mat("asphalt"),
		false
	)

	# Concrete seawall drop faces framing the SW harbor water recess (X: -26..-14.8, Z: +14.4..+18)
	_add_visual_box(
		_world_props,
		"DockFace_North",
		Vector3(-20.4, -0.85, 14.35),
		Vector3(11.4, 1.7, 0.25),
		_mat("concrete_dark")
	)
	_add_visual_box(
		_world_props,
		"DockFace_East",
		Vector3(-14.85, -0.85, 16.2),
		Vector3(0.25, 1.7, 3.7),
		_mat("concrete_dark")
	)
	# Glossy dark harbor water extending past SW edges so ortho camera never clips void
	_add_visual_box(
		_world_props,
		"HarborWater_Recess",
		Vector3(-24.0, -0.78, 20.5),
		Vector3(24.0, 0.16, 14.0),
		_mat("water")
	)
	# Dark harbor apron surrounding outer perimeter so ortho camera frames cleanly
	_add_visual_box(
		_world_props,
		"OuterWater_West",
		Vector3(-34.0, -0.85, -2.0),
		Vector3(16.0, 0.16, 48.0),
		_mat("water")
	)
	_add_visual_box(
		_world_props,
		"OuterWater_North",
		Vector3(0.0, -0.85, -25.0),
		Vector3(84.0, 0.16, 14.0),
		_mat("water")
	)
	_add_visual_box(
		_world_props,
		"OuterAsphalt_South",
		Vector3(6.0, -0.45, 23.0),
		Vector3(44.0, 0.4, 10.0),
		_mat("concrete_dark")
	)

	# Outer Concrete Perimeter Walls (North Seawall, West Wall, East Wall)
	_add_solid_box(
		_nav_region,
		"Perimeter_NorthSeawall",
		Vector3(0.0, 1.6, -18.0),
		Vector3(52.5, 3.2, 0.5),
		_mat("concrete"),
		false
	)
	_add_solid_box(
		_nav_region,
		"Perimeter_WestWall",
		Vector3(-26.0, 1.6, -1.8),
		Vector3(0.5, 3.2, 32.6),
		_mat("concrete"),
		false
	)
	_add_solid_box(
		_nav_region,
		"Perimeter_EastWall",
		Vector3(26.0, 1.6, 0.0),
		Vector3(0.5, 3.2, 36.5),
		_mat("concrete"),
		false
	)

	# Low timber dock edge bumper + invisible edge guard along harbor recess (keeps units dry)
	_add_visual_box(
		_world_props,
		"DockTimber_EdgeN",
		Vector3(-20.4, 0.08, 14.32),
		Vector3(11.3, 0.16, 0.24),
		_mat("planks")
	)
	_add_visual_box(
		_world_props,
		"DockTimber_EdgeE",
		Vector3(-14.72, 0.08, 16.2),
		Vector3(0.24, 0.16, 3.6),
		_mat("planks")
	)
	_add_invisible_blocker(_nav_region, "DockEdgeBlocker_N", Vector3(-20.4, 0.8, 14.55), Vector3(11.5, 1.6, 0.25))
	_add_invisible_blocker(_nav_region, "DockEdgeBlocker_E", Vector3(-14.95, 0.8, 16.2), Vector3(0.25, 1.6, 3.8))
	# South road low curb + boundary blocker
	_add_visual_box(
		_world_props,
		"SouthRoadCurb",
		Vector3(5.6, 0.14, 17.92),
		Vector3(41.0, 0.28, 0.26),
		_mat("barrier")
	)
	_add_invisible_blocker(_nav_region, "SouthRoadBlocker", Vector3(5.6, 0.9, 18.05), Vector3(41.2, 1.8, 0.25))


# ------------------------------------------------------------------------------
# ZONE A — SOUTH PIER APRON, SKIFF DOCK & PORT GATE (Z: +6..+18)
# ------------------------------------------------------------------------------

func _build_zone_a_pier_and_gate() -> void:
	# Wet approach road surface + faded white dashed lane markings along Z = +14.3
	_add_visual_box(
		_world_props,
		"ApproachRoadStrip",
		Vector3(5.6, 0.008, 14.3),
		Vector3(40.2, 0.016, 5.8),
		_mat("road")
	)
	for di: int in 10:
		var dx: float = -12.2 + float(di) * 3.8
		_add_visual_box(
			_world_props,
			"RoadDash_%d" % di,
			Vector3(dx, 0.020, 14.3),
			Vector3(2.1, 0.010, 0.16),
			_mat("road_line")
		)
	# Yellow warning threshold line across main gate lane
	_add_visual_box(
		_world_props,
		"GateThresholdStripe",
		Vector3(0.2, 0.020, 6.2),
		Vector3(6.0, 0.010, 0.34),
		_mat("yellow_safety")
	)

	# Chain-Link Perimeter Fence along Z = +6.0:
	# (a) West Cut-Fence Gap: X = -23.6..-21.0 (2.6m breach)
	# (b) Main Gate Opening: X = -2.8..+3.2 (6.0m opening)
	_add_chain_link_fence("Fence_WestStub", Vector3(-24.7, 0.0, 6.0), 2.2)
	_add_chain_link_fence("Fence_WestMid", Vector3(-11.9, 0.0, 6.0), 18.2)
	_add_chain_link_fence("Fence_EastRun", Vector3(14.5, 0.0, 6.0), 22.6)

	# Peeled cut-fence visual flaps marking the west breach cleanly
	_add_visual_box(
		_world_props,
		"CutFenceFlap_W",
		Vector3(-23.52, 0.72, 5.82),
		Vector3(0.32, 1.35, 0.06),
		_mat("steel_dark"),
		Vector3(0.0, 0.48, 0.10)
	)
	_add_visual_box(
		_world_props,
		"CutFenceFlap_E",
		Vector3(-21.08, 0.72, 5.80),
		Vector3(0.32, 1.35, 0.06),
		_mat("steel_dark"),
		Vector3(0.0, -0.52, -0.08)
	)

	# Stacked tarp-covered timber crates masking the west cut-fence gap (-23.5, 0.0, 9.1)
	_add_solid_box(
		_nav_region,
		"WestTarpCrateBase",
		Vector3(-23.5, 0.50, 9.1),
		Vector3(2.1, 1.0, 1.5),
		_mat("planks"),
		true
	)
	_add_contact_shadow("Shadow_WestTarpCrate", Vector2(-23.5, 9.1), Vector2(2.1, 1.5))
	_add_visual_box(
		_world_props,
		"WestTarpCover",
		Vector3(-23.5, 1.06, 9.1),
		Vector3(2.18, 0.34, 1.56),
		_mat("tarp_olive")
	)
	_add_solid_box(
		_nav_region,
		"WestSideCrate",
		Vector3(-21.85, 0.36, 9.45),
		Vector3(0.92, 0.72, 0.88),
		_mat("planks"),
		true
	)
	_add_contact_shadow("Shadow_WestSideCrate", Vector2(-21.85, 9.45), Vector2(0.92, 0.88))

	# Harbor Skiff moored at (-19.8, 0.0, 15.8) + bollards & ExtractionZone
	_build_harbor_skiff(Vector3(-19.8, -0.42, 15.85))
	for b_idx: int in 2:
		var bx: float = -22.2 if b_idx == 0 else -17.0
		_add_visual_cylinder(_world_props, "BollardBase_%d" % b_idx, Vector3(bx, 0.24, 14.12), 0.16, 0.48, _mat("steel_dark"))
		_add_visual_cylinder(_world_props, "BollardCap_%d" % b_idx, Vector3(bx, 0.49, 14.12), 0.21, 0.08, _mat("steel_dark"))
		_add_contact_shadow("Shadow_Bollard_%d" % b_idx, Vector2(bx, 14.12), Vector2(0.42, 0.42))
	# Mooring rope visual lines from bollards to skiff bow/stern
	_add_visual_box(
		_world_props,
		"MooringRope_Bow",
		Vector3(-22.0, 0.05, 14.72),
		Vector3(0.05, 0.05, 1.35),
		_mat("planks"),
		Vector3(0.28, 0.12, 0.0)
	)
	_add_visual_box(
		_world_props,
		"MooringRope_Stern",
		Vector3(-17.35, 0.05, 14.72),
		Vector3(0.05, 0.05, 1.35),
		_mat("planks"),
		Vector3(0.28, -0.18, 0.0)
	)

	_extraction_zone = ExtractionZone.new()
	_extraction_zone.name = "ExtractionZone"
	_extraction_zone.position = Vector3(-19.2, 0.0, 13.0)
	_extraction_zone.zone_size = Vector3(3.6, 2.0, 2.2)
	add_child(_extraction_zone)

	# Concrete Jersey barriers flanking dockside & gate lanes
	_add_solid_box(_nav_region, "JerseyBarrier_Dock", Vector3(-14.6, 0.52, 12.4), Vector3(2.4, 1.04, 0.64), _mat("barrier"), true)
	_add_contact_shadow("Shadow_JerseyDock", Vector2(-14.6, 12.4), Vector2(2.4, 0.64), 0.0, 0.020)
	_add_solid_box(_nav_region, "JerseyBarrier_GateW", Vector3(-1.6, 0.52, 11.5), Vector3(2.2, 1.04, 0.64), _mat("barrier"), true)
	_add_contact_shadow("Shadow_JerseyGateW", Vector2(-1.6, 11.5), Vector2(2.2, 0.64), 0.0, 0.020)
	_add_solid_box(_nav_region, "JerseyBarrier_GateE1", Vector3(4.1, 0.52, 9.6), Vector3(2.2, 1.04, 0.64), _mat("barrier"), true)
	_add_contact_shadow("Shadow_JerseyGateE1", Vector2(4.1, 9.6), Vector2(2.2, 0.64))
	_add_solid_box(_nav_region, "JerseyBarrier_GateE2", Vector3(4.1, 0.52, 12.4), Vector3(2.2, 1.04, 0.64), _mat("barrier"), true)
	_add_contact_shadow("Shadow_JerseyGateE2", Vector2(4.1, 12.4), Vector2(2.2, 0.64), 0.0, 0.020)

	# Illuminated Port Gatehouse Booth (-5.9, 0.0, 10.0)
	_build_gatehouse_booth(Vector3(-5.9, 0.0, 10.0))

	# Yellow-black striped Barrier Arm at Z = +9.85 (pedestal solid, arm beam overhead visual so lanes stay snag-free)
	_add_solid_box(_nav_region, "BarrierPedestal", Vector3(-3.8, 0.58, 9.85), Vector3(0.42, 1.16, 0.42), _mat("yellow_safety"), true)
	_add_contact_shadow("Shadow_BarrierPedestal", Vector2(-3.8, 9.85), Vector2(0.48, 0.48))
	for si: int in 6:
		var stripe_mat: Material = _mat("yellow_safety") if si % 2 == 0 else _mat("black_safety")
		_add_visual_box(
			_world_props,
			"BarrierArmSeg_%d" % si,
			Vector3(-3.1 + float(si) * 0.80, 1.24, 9.85),
			Vector3(0.78, 0.11, 0.09),
			stripe_mat
		)

	# Shadow Disguise Alcove behind Gatehouse (-8.8, 0.0, 10.2)
	_add_solid_box(_nav_region, "GatehouseGenerator", Vector3(-7.75, 0.62, 9.4), Vector3(0.85, 1.24, 1.15), _mat("steel_dark"), true)
	_add_contact_shadow("Shadow_GatehouseGen", Vector2(-7.75, 9.4), Vector2(0.85, 1.15))
	_add_solid_box(_nav_region, "GatehouseLockerProp", Vector3(-9.55, 1.0, 8.85), Vector3(0.95, 2.0, 0.68), _mat("cabinet_grey"), true)
	_add_contact_shadow("Shadow_GatehouseLocker", Vector2(-9.55, 8.85), Vector2(0.95, 0.68))

	var disguise: DisguisePickup = DisguisePickup.new()
	disguise.name = "Disguise_PortSecurity"
	disguise.position = Vector3(-8.8, 0.0, 10.2)
	disguise.disguise_id = "port_security"
	disguise.disguise_label = "PORT SECURITY UNIFORM"
	add_child(disguise)

	# Parked PORT AUTH Utility SUV at (7.5, 0.0, 11.7) facing West (-X)
	_build_port_auth_suv(Vector3(7.5, 0.0, 11.7))

	# Gatehouse Road Streetlamps: cool harbor key + warm sodium-amber east approach (linked to Customs RoomLightSwitch!)
	var west_apron_spot: SpotLight3D = _add_streetlamp(
		"Lamp_WestApron",
		Vector3(-14.6, 0.0, 7.6),
		Vector3(0.9, 0.0, 0.0),
		Color(0.74, 0.90, 1.0, 1.0),
		16.5,
		false,
		false,
		16.5,
		4.0,
		13.5
	)
	_customs_lights.append(west_apron_spot)

	_add_streetlamp(
		"Lamp_MainGate",
		Vector3(-3.8, 0.0, 7.4),
		Vector3(1.1, 0.0, 0.0),
		Color(0.80, 0.92, 1.0, 1.0),
		19.0,
		true,
		false,
		18.0,
		4.4,
		14.5
	)
	_add_streetlamp(
		"Lamp_EastRoad",
		Vector3(14.5, 0.0, 7.4),
		Vector3(-1.0, 0.0, 0.0),
		Color(1.0, 0.56, 0.20, 1.0),
		19.5,
		false,
		true,
		17.5,
		5.0,
		15.0
	)

	# Restrained dock stencil & cargo cluster in Zone A
	_add_floor_stencil("PIER 14", Vector3(-17.2, 0.03, 12.6), Color(0.84, 0.88, 0.92, 0.44), 24)
	_instance_cluster(CARGO_PALLET_PATH, Vector3(21.4, 0.0, 8.0), -0.35, _world_props)


func _build_harbor_skiff(origin: Vector3) -> void:
	var skiff: Node3D = Node3D.new()
	skiff.name = "HarborSkiff"
	skiff.position = origin
	_world_props.add_child(skiff)

	_add_contact_shadow("Shadow_HarborSkiff", Vector2(origin.x, origin.z), Vector2(4.6, 1.9), 0.0, -0.68)
	_add_visual_box(skiff, "HullBottom", Vector3(0.0, 0.16, 0.0), Vector3(4.3, 0.52, 1.62), _mat("skiff_hull"))
	_add_visual_box(skiff, "DeckFloor", Vector3(0.0, 0.42, 0.0), Vector3(3.8, 0.08, 1.32), _mat("planks"))
	_add_visual_box(skiff, "GunwaleN", Vector3(0.0, 0.56, -0.74), Vector3(4.2, 0.24, 0.12), _mat("steel_dark"))
	_add_visual_box(skiff, "GunwaleS", Vector3(0.0, 0.56, 0.74), Vector3(4.2, 0.24, 0.12), _mat("steel_dark"))
	_add_visual_box(skiff, "BowTip", Vector3(-2.3, 0.34, 0.0), Vector3(0.75, 0.48, 0.95), _mat("skiff_hull"), Vector3(0.0, 0.785, 0.0))
	_add_visual_box(skiff, "Console", Vector3(0.55, 0.80, 0.0), Vector3(0.55, 0.72, 0.78), _mat("steel_dark"))
	_add_visual_box(skiff, "Outboard", Vector3(2.26, 0.42, 0.0), Vector3(0.42, 0.78, 0.38), _mat("black_safety"))
	# Warm amber stern mooring beacon
	_add_visual_cylinder(skiff, "BeaconMast", Vector3(1.92, 0.92, -0.58), 0.035, 0.78, _mat("steel_dark"))
	_add_visual_box(skiff, "BeaconBulb", Vector3(1.92, 1.34, -0.58), Vector3(0.16, 0.18, 0.16), _mat("sodium_glow"))

	var beacon_light: OmniLight3D = OmniLight3D.new()
	beacon_light.position = Vector3(1.92, 1.48, -0.58)
	beacon_light.light_color = Color(1.0, 0.62, 0.22, 1.0)
	beacon_light.light_energy = 3.6
	beacon_light.omni_range = 8.0
	skiff.add_child(beacon_light)


func _build_gatehouse_booth(pos: Vector3) -> void:
	_add_solid_box(_nav_region, "Gatehouse_Body", pos + Vector3(0.0, 1.42, 0.0), Vector3(2.8, 2.84, 2.8), _mat("concrete_dark"), true)
	_add_contact_shadow("Shadow_GatehouseBooth", Vector2(pos.x, pos.z), Vector2(2.8, 2.8))
	_add_visual_box(_world_props, "Gatehouse_Awning", pos + Vector3(0.0, 2.94, 0.0), Vector3(3.35, 0.18, 3.35), _mat("steel_dark"))
	_add_visual_box(_world_props, "Gatehouse_Cap", pos + Vector3(0.0, 3.06, 0.0), Vector3(3.40, 0.06, 3.40), _mat("cutaway_cap"))
	# Warm amber glowing window bands on all 4 sides
	_add_visual_box(_world_props, "BoothWin_S", pos + Vector3(0.0, 1.78, 1.42), Vector3(2.05, 0.86, 0.05), _mat("amber_glow"))
	_add_visual_box(_world_props, "BoothWin_E", pos + Vector3(1.42, 1.78, 0.0), Vector3(0.05, 0.86, 2.05), _mat("amber_glow"))
	_add_visual_box(_world_props, "BoothWin_N", pos + Vector3(0.0, 1.78, -1.42), Vector3(2.05, 0.86, 0.05), _mat("amber_glow"))
	_add_visual_box(_world_props, "BoothWin_W", pos + Vector3(-1.42, 1.78, 0.0), Vector3(0.05, 0.86, 1.65), _mat("amber_glow"))

	var booth_light: OmniLight3D = OmniLight3D.new()
	booth_light.name = "GatehouseWarmLight"
	booth_light.position = pos + Vector3(0.0, 2.25, 1.75)
	booth_light.light_color = Color(1.0, 0.70, 0.30, 1.0)
	booth_light.light_energy = 3.8
	booth_light.light_volumetric_fog_energy = 1.6
	booth_light.omni_range = 8.5
	_world_props.add_child(booth_light)


func _build_port_auth_suv(pos: Vector3) -> void:
	# Matte-slate utility SUV facing West (-X) with grounded shadow + crimson taillights
	_add_contact_shadow("Shadow_PortAuthSUV", Vector2(pos.x, pos.z), Vector2(4.6, 2.1), 0.0, 0.020)
	_add_solid_box(_nav_region, "PortAuthSUV_Chassis", pos + Vector3(0.0, 0.72, 0.0), Vector3(4.5, 1.10, 2.0), _mat("suv_body"), true)
	_add_visual_box(_world_props, "PortAuthSUV_Cabin", pos + Vector3(0.35, 1.54, 0.0), Vector3(2.65, 0.72, 1.82), _mat("suv_glass"))
	_add_visual_box(_world_props, "PortAuthSUV_Roof", pos + Vector3(0.35, 1.92, 0.0), Vector3(2.55, 0.08, 1.76), _mat("suv_body"))
	_add_visual_box(_world_props, "PortAuthSUV_Lightbar", pos + Vector3(0.15, 2.02, 0.0), Vector3(0.28, 0.12, 1.15), _mat("steel_dark"))
	# Wheels
	for wx: float in [-1.45, 1.45]:
		for wz: float in [-0.96, 0.96]:
			_add_visual_cylinder(
				_world_props,
				"SUVWheel_%.1f_%.1f" % [wx, wz],
				pos + Vector3(wx, 0.36, wz),
				0.36,
				0.24,
				_mat("black_safety"),
				Vector3(PI * 0.5, 0.0, 0.0)
			)
	# Headlight lenses (-X face) & blazing crimson taillights (+X face)
	for hz: float in [-0.62, 0.62]:
		_add_visual_box(_world_props, "SUVHeadlight_%.2f" % hz, pos + Vector3(-2.27, 0.76, hz), Vector3(0.06, 0.22, 0.36), _mat("cool_glow"))
		_add_visual_box(_world_props, "SUVTaillight_%.2f" % hz, pos + Vector3(2.27, 0.78, hz), Vector3(0.07, 0.20, 0.42), _mat("red_glow"))

		# Twin cool white-blue headlight SpotLight3Ds pointing West (-X)
		var hl: SpotLight3D = SpotLight3D.new()
		hl.position = pos + Vector3(-2.35, 0.78, hz)
		hl.rotation = Vector3(-0.12, PI * 0.5, 0.0)
		hl.light_color = Color(0.76, 0.90, 1.0, 1.0)
		hl.light_energy = 9.5
		hl.light_volumetric_fog_energy = 2.2
		hl.spot_range = 13.5
		hl.spot_angle = 28.0
		hl.shadow_enabled = false
		_world_props.add_child(hl)

		# Soft volumetric headlight beam cone extending West (-X)
		_add_volumetric_cone(
			pos + Vector3(-5.1, 0.58, hz),
			0.18,
			1.55,
			5.4,
			Color(0.74, 0.90, 1.0, 1.0),
			0.20,
			Vector3(0.0, 0.0, -PI * 0.5 - 0.08)
		)

	# Crimson taillight glow pool spilling onto wet asphalt behind the SUV
	var tail_light: OmniLight3D = OmniLight3D.new()
	tail_light.name = "SUVTaillightGlow"
	tail_light.position = pos + Vector3(2.48, 0.76, 0.0)
	tail_light.light_color = Color(1.0, 0.18, 0.12, 1.0)
	tail_light.light_energy = 1.6
	tail_light.light_volumetric_fog_energy = 1.2
	tail_light.omni_range = 3.5
	_world_props.add_child(tail_light)

	_add_wall_stencil("PORT AUTH", pos + Vector3(0.2, 0.94, 1.03), 0.0, Color(0.84, 0.88, 0.92, 0.62), 18, 0.014)


# ------------------------------------------------------------------------------
# ZONE B — WEST RAIL SIDING & 1F CUTAWAY CUSTOMS SHED (X: -26..-4, Z: -18..+6)
# ------------------------------------------------------------------------------

func _build_zone_b_rail_and_customs() -> void:
	# North-South gravel ballast bed (X: -24.2..-16.8, Z: -17.2..+5.6)
	_add_visual_box(
		_world_props,
		"RailBallastBed",
		Vector3(-20.5, 0.012, -5.8),
		Vector3(7.4, 0.024, 22.8),
		_mat("ballast")
	)
	# Wooden sleepers every 0.95m & dual parallel steel rails (zero collision so movement stays silky smooth)
	for ti: int in 24:
		var tz: float = -16.4 + float(ti) * 0.94
		_add_visual_box(_world_props, "Sleeper_%d" % ti, Vector3(-20.5, 0.032, tz), Vector3(2.85, 0.04, 0.22), _mat("planks"))
	_add_visual_box(_world_props, "SteelRail_W", Vector3(-21.25, 0.068, -5.8), Vector3(0.09, 0.07, 22.4), _mat("steel_dark"))
	_add_visual_box(_world_props, "SteelRail_E", Vector3(-19.75, 0.068, -5.8), Vector3(0.09, 0.07, 22.4), _mat("steel_dark"))

	# Yellow steel Rail Buffer Stop at Z = -15.9
	_add_solid_box(_nav_region, "RailBufferStop", Vector3(-20.5, 0.56, -15.9), Vector3(2.6, 1.12, 0.95), _mat("yellow_safety"), true)
	_add_contact_shadow("Shadow_RailBuffer", Vector2(-20.5, -15.9), Vector2(2.6, 0.95), 0.0, 0.028)
	_add_visual_box(_world_props, "RailBufferStripe", Vector3(-20.5, 0.72, -15.40), Vector3(2.3, 0.22, 0.06), _mat("black_safety"))

	# Flatbed Railcar (X = -20.5, Z: -4.0..+3.8) with 2 tarped cylindrical turbines
	_add_solid_box(_nav_region, "FlatbedDeck", Vector3(-20.5, 0.54, -0.1), Vector3(2.8, 1.08, 7.8), _mat("boxcar_rust"), true)
	_add_contact_shadow("Shadow_FlatbedRailcar", Vector2(-20.5, -0.1), Vector2(2.9, 7.9), 0.0, 0.028)
	_add_visual_box(_world_props, "FlatbedDeckPlanks", Vector3(-20.5, 1.10, -0.1), Vector3(2.64, 0.06, 7.6), _mat("planks"))
	for turb_z: float in [-2.0, 1.8]:
		_add_visual_cylinder(
			_world_props,
			"TurbineCargo_%.1f" % turb_z,
			Vector3(-20.5, 1.72, turb_z),
			0.78,
			2.45,
			_mat("tarp_olive"),
			Vector3(PI * 0.5, 0.0, 0.0)
		)
		_add_visual_box(_world_props, "TurbineStrapA_%.1f" % turb_z, Vector3(-20.5, 1.82, turb_z - 0.65), Vector3(1.66, 0.14, 0.10), _mat("steel_dark"))
		_add_visual_box(_world_props, "TurbineStrapB_%.1f" % turb_z, Vector3(-20.5, 1.82, turb_z + 0.65), Vector3(1.66, 0.14, 0.10), _mat("steel_dark"))

	# Corrugated Boxcar (X = -20.5, Z: -14.4..-6.2) with REAL walkable open center passage (Z: -11.4..-9.2, width 2.2m!)
	_add_solid_box(_nav_region, "Boxcar_NorthHalf", Vector3(-20.5, 1.70, -12.9), Vector3(3.0, 3.4, 3.0), _mat("boxcar_rust"), true)
	_add_contact_shadow("Shadow_BoxcarNorth", Vector2(-20.5, -12.9), Vector2(3.1, 3.1), 0.0, 0.028)
	_add_solid_box(_nav_region, "Boxcar_SouthHalf", Vector3(-20.5, 1.70, -7.7), Vector3(3.0, 3.4, 3.0), _mat("boxcar_rust"), true)
	_add_contact_shadow("Shadow_BoxcarSouth", Vector2(-20.5, -7.7), Vector2(3.1, 3.1), 0.0, 0.028)
	# Overhead bridge roof clearing y = 3.08m so agent_height (1.75m) bakes straight through!
	_add_visual_box(_world_props, "Boxcar_CenterRoof", Vector3(-20.5, 3.24, -10.3), Vector3(3.06, 0.32, 2.3), _mat("boxcar_rust"))
	_add_visual_box(_world_props, "Boxcar_InteriorFloor", Vector3(-20.5, 0.025, -10.3), Vector3(2.9, 0.03, 2.2), _mat("planks"))
	# Slid-open corrugated side door panels mounted outside north/south halves
	_add_visual_box(_world_props, "Boxcar_DoorPanelE", Vector3(-18.92, 1.72, -12.6), Vector3(0.10, 2.7, 2.1), _mat("container_navy"))
	_add_visual_box(_world_props, "Boxcar_DoorPanelW", Vector3(-22.08, 1.72, -8.0), Vector3(0.10, 2.7, 2.1), _mat("container_navy"))

	# Warm sodium-amber rail siding lamp painting the boxcar, flatbed, and steel tracks
	_add_streetlamp(
		"Lamp_RailSiding",
		Vector3(-24.8, 0.0, -5.0),
		Vector3(1.6, 0.0, 0.0),
		Color(1.0, 0.56, 0.20, 1.0),
		18.5,
		false,
		true,
		17.0,
		4.8,
		14.5
	)

	# Cover crates tucked neatly along the shed west wall (preserving >=2.4m stealth lane!)
	_add_solid_box(_nav_region, "RailLaneCrate_S", Vector3(-15.1, 0.48, 1.3), Vector3(1.1, 0.96, 1.1), _mat("planks"), true)
	_add_contact_shadow("Shadow_RailCrateS", Vector2(-15.1, 1.3), Vector2(1.1, 1.1))
	_add_solid_box(_nav_region, "RailLaneCrate_N", Vector3(-15.1, 0.48, -7.1), Vector3(1.1, 0.96, 1.1), _mat("planks"), true)
	_add_contact_shadow("Shadow_RailCrateN", Vector2(-15.1, -7.1), Vector2(1.1, 1.1))

	# --------------------------------------------------------------------------
	# 1F Black-Capped Cutaway Customs & Security Shed (X: -14..-4, Z: -8..+2)
	# --------------------------------------------------------------------------
	_add_visual_box(_world_props, "CustomsFloor_WestBay", Vector3(-11.5, 0.016, -3.0), Vector3(5.0, 0.032, 10.0), _mat("concrete_warm"))
	_add_visual_box(_world_props, "CustomsFloor_EastBay", Vector3(-6.5, 0.016, -3.0), Vector3(5.0, 0.032, 10.0), _mat("marble_slate"))

	# Outer & interior partition cutaway walls (North & West full height 2.9m; South & East camera-facing step-down 1.55m visual + full collider!)
	_add_cutaway_wall(_nav_region, "Customs_WallNorth", Vector3(-9.0, 0.0, -8.0), Vector3(10.32, 2.9, 0.32), 2.9, _mat("concrete"))
	# West wall split around rear door Z: -4.2..-2.2 (width 2.0m)
	_add_cutaway_wall(_nav_region, "Customs_WallWestN", Vector3(-14.0, 0.0, -6.1), Vector3(0.32, 2.9, 3.8), 2.9, _mat("concrete"))
	_add_cutaway_wall(_nav_region, "Customs_WallWestS", Vector3(-14.0, 0.0, -0.1), Vector3(0.32, 2.9, 4.2), 2.9, _mat("concrete"))
	# South wall split around front door X: -11.4..-9.2 (width 2.2m)
	_add_cutaway_wall(_nav_region, "Customs_WallSouthW", Vector3(-12.7, 0.0, 2.0), Vector3(2.6, 2.9, 0.32), 1.55, _mat("concrete"))
	_add_cutaway_wall(_nav_region, "Customs_WallSouthE", Vector3(-6.6, 0.0, 2.0), Vector3(5.2, 2.9, 0.32), 1.55, _mat("concrete"))
	# East wall split around east alley door Z: -1.6..+0.4 (width 2.0m)
	_add_cutaway_wall(_nav_region, "Customs_WallEastN", Vector3(-4.0, 0.0, -4.8), Vector3(0.32, 2.9, 6.4), 1.55, _mat("concrete"))
	_add_cutaway_wall(_nav_region, "Customs_WallEastS", Vector3(-4.0, 0.0, 1.2), Vector3(0.32, 2.9, 1.6), 1.55, _mat("concrete"))
	# Central partition wall at X = -9.0 split around interior doorway Z: -4.2..-1.8 (width 2.4m)
	_add_cutaway_wall(_nav_region, "Customs_PartitionN", Vector3(-9.0, 0.0, -6.1), Vector3(0.28, 2.9, 3.8), 2.4, _mat("concrete"))
	_add_cutaway_wall(_nav_region, "Customs_PartitionS", Vector3(-9.0, 0.0, 0.1), Vector3(0.28, 2.9, 3.8), 1.85, _mat("concrete"))

	# West Bay (Locker & Breaker Room)
	var locker_a: HidingSpot = HidingSpot.new()
	locker_a.name = "HidingSpot_CustomsLockerA"
	locker_a.position = Vector3(-13.1, 0.0, -7.2)
	locker_a.spot_label = "CUSTOMS LOCKER A"
	locker_a.capacity = 1
	locker_a.box_size = Vector3(1.1, 2.0, 0.78)
	add_child(locker_a)

	var locker_b: HidingSpot = HidingSpot.new()
	locker_b.name = "HidingSpot_CustomsLockerB"
	locker_b.position = Vector3(-11.8, 0.0, -7.2)
	locker_b.spot_label = "CUSTOMS LOCKER B"
	locker_b.capacity = 1
	locker_b.box_size = Vector3(1.1, 2.0, 0.78)
	add_child(locker_b)

	_instance_cluster(WALL_CONDUIT_PATH, Vector3(-10.6, 1.15, -7.78), 0.0, _world_props)
	_add_solid_box(_nav_region, "CustomsWorkbench", Vector3(-10.1, 0.44, -6.2), Vector3(1.4, 0.88, 0.72), _mat("cabinet_grey"), true)
	_add_visual_box(_world_props, "CustomsCorkboard", Vector3(-9.18, 1.55, -5.8), Vector3(0.06, 0.92, 1.35), _mat("corkboard"))
	_add_visual_box(_world_props, "CustomsRubberMat", Vector3(-11.5, 0.035, -3.2), Vector3(2.4, 0.02, 2.6), _mat("black_safety"))
	_add_visual_box(_world_props, "CustomsFuseBoxA", Vector3(-13.78, 1.48, -5.4), Vector3(0.14, 0.56, 0.42), _mat("steel_dark"))
	_add_visual_box(_world_props, "CustomsFuseBoxB", Vector3(-13.78, 1.48, -1.2), Vector3(0.14, 0.56, 0.42), _mat("steel_dark"))
	_add_visual_box(_world_props, "CustomsWestBulkhead", Vector3(-13.78, 2.38, -3.2), Vector3(0.12, 0.14, 0.42), _mat("amber_glow"))

	# East Bay (Security Control Room — rich cool-cyan monitor glow + muted crimson security strip)
	_add_visual_box(_world_props, "ControlCrimsonAccent", Vector3(-6.5, 1.50, -7.80), Vector3(4.6, 2.6, 0.06), _mat("accent_crimson"))
	_add_visual_box(_world_props, "ControlCrimsonStrip", Vector3(-6.5, 2.55, -7.72), Vector3(2.6, 0.09, 0.09), _mat("crimson_strip_glow"))
	_add_solid_box(_nav_region, "CustomsServerRackA", Vector3(-8.2, 1.05, -6.8), Vector3(0.82, 2.1, 0.90), _mat("steel_dark"), true)
	_add_solid_box(_nav_region, "CustomsServerRackB", Vector3(-7.2, 1.05, -6.8), Vector3(0.82, 2.1, 0.90), _mat("steel_dark"), true)
	_add_visual_box(_world_props, "ServerLedA", Vector3(-8.2, 1.52, -6.33), Vector3(0.56, 0.06, 0.03), _mat("cyan_glow"))
	_add_visual_box(_world_props, "ServerLedB", Vector3(-7.2, 1.32, -6.33), Vector3(0.56, 0.06, 0.03), _mat("amber_glow"))
	# Floor cable ramps (zero collision)
	_add_visual_box(_world_props, "CustomsCableRampA", Vector3(-6.4, 0.035, -1.4), Vector3(2.6, 0.03, 0.34), _mat("black_safety"))
	_add_visual_box(_world_props, "CustomsCableRampStripe", Vector3(-6.4, 0.052, -1.4), Vector3(2.4, 0.01, 0.12), _mat("yellow_safety"))

	# GuardDesk cluster along East wall + CCTV SecurityTerminal at (-6.2, 0.0, -3.4)
	_instance_cluster(GUARD_DESK_PATH, Vector3(-4.85, 0.0, -5.8), -PI * 0.5, _world_props)

	_add_solid_box(_nav_region, "CustomsTerminalBaseCol", Vector3(-6.2, 0.40, -3.4), Vector3(1.65, 0.80, 0.72), _mat("steel_dark"), true)
	var sec_term: SecurityTerminal = SecurityTerminal.new()
	sec_term.name = "SecurityTerminal_Customs"
	sec_term.position = Vector3(-6.2, 0.0, -3.4)
	sec_term.terminal_label = "CUSTOMS CCTV TERMINAL"
	add_child(sec_term)

	# Interior lights for Customs Shed (linked to RoomLightSwitch!)
	var west_bay_light: OmniLight3D = OmniLight3D.new()
	west_bay_light.name = "CustomsWestLight"
	west_bay_light.position = Vector3(-11.4, 2.75, -3.0)
	west_bay_light.light_color = Color(1.0, 0.76, 0.40, 1.0)
	west_bay_light.light_energy = 3.4
	west_bay_light.light_volumetric_fog_energy = 1.4
	west_bay_light.omni_range = 8.8
	add_child(west_bay_light)
	_customs_lights.append(west_bay_light)

	var east_bay_light: OmniLight3D = OmniLight3D.new()
	east_bay_light.name = "CustomsEastCyanLight"
	east_bay_light.position = Vector3(-6.4, 2.55, -3.4)
	east_bay_light.light_color = Color(0.28, 0.88, 1.0, 1.0)
	east_bay_light.light_energy = 4.4
	east_bay_light.light_volumetric_fog_energy = 1.8
	east_bay_light.omni_range = 9.0
	add_child(east_bay_light)
	_customs_lights.append(east_bay_light)

	var crimson_strip_light: OmniLight3D = OmniLight3D.new()
	crimson_strip_light.name = "CustomsCrimsonLight"
	crimson_strip_light.position = Vector3(-6.5, 2.45, -7.25)
	crimson_strip_light.light_color = Color(1.0, 0.22, 0.18, 1.0)
	crimson_strip_light.light_energy = 1.9
	crimson_strip_light.light_volumetric_fog_energy = 1.0
	crimson_strip_light.omni_range = 5.2
	add_child(crimson_strip_light)
	_customs_lights.append(crimson_strip_light)

	# RoomLightSwitch at (-12.4, 1.3, 1.5) — wired to shed + west apron lights BEFORE add_child!
	var light_sw: RoomLightSwitch = RoomLightSwitch.new()
	light_sw.name = "LightSwitch_Customs"
	light_sw.position = Vector3(-12.4, 1.3, 1.5)
	light_sw.rotation.y = PI
	light_sw.switch_label = "CUSTOMS & APRON LIGHTS"
	light_sw.room_zone_center = Vector3(-9.0, 0.0, -3.0)
	light_sw.room_radius = 9.0
	var light_paths: Array[NodePath] = []
	for l_node: Light3D in _customs_lights:
		light_paths.append(NodePath("../" + String(get_path_to(l_node))))
	light_sw.linked_light_paths = light_paths
	add_child(light_sw)


# ------------------------------------------------------------------------------
# ZONE C — CONTAINER #04 FORENSIC BAY & CRANE YARD (X: -4..+14, Z: -16..+6)
# ------------------------------------------------------------------------------

func _build_zone_c_container_yard() -> void:
	# Double-stacked & single corrugated shipping containers (one restrained stencil per container, zero overlaps!)
	_add_shipping_container("Cont_NW_Stack", Vector3(-0.1, 0.0, -14.3), Vector3(4.6, 2.6, 2.2), true, _mat("container_charcoal"), "PIER 14", "")
	_add_shipping_container("Cont_East_Stack", Vector3(10.6, 0.0, -12.4), Vector3(2.0, 2.6, 5.6), true, _mat("container_navy"), "", "BERTH 14")
	_add_shipping_container("Cont_WestMid_Stack", Vector3(-0.8, 0.0, -8.4), Vector3(2.0, 2.6, 5.2), true, _mat("container_charcoal"), "", "PIER 14")
	_add_shipping_container("Cont_MidSouth", Vector3(0.5, 0.0, -2.1), Vector3(4.6, 2.6, 2.2), false, _mat("container_navy"), "BERTH 14", "")
	_add_shipping_container("Cont_SouthWest", Vector3(0.5, 0.0, 2.3), Vector3(4.6, 2.6, 2.2), false, _mat("container_charcoal"), "PIER 14", "")
	_add_shipping_container("Cont_SouthEast", Vector3(7.9, 0.0, 2.1), Vector3(5.0, 2.6, 2.2), false, _mat("container_charcoal"), "BERTH 14", "")

	# Cleanly open-topped / cutaway Rust-Red Container #04 (X: +2.2..+7.6, Z: -13.0..-8.2, open south mouth!)
	# Grounded stencil "CON-04" only on outer camera-facing East face; East wall steps down visually while keeping full 2.84m collider
	_add_contact_shadow("Shadow_Cont04", Vector2(4.9, -10.6), Vector2(5.6, 5.0))
	_add_cutaway_wall(_nav_region, "Cont04_WallNorth", Vector3(4.9, 0.0, -13.0), Vector3(5.4, 2.84, 0.24), 2.84, _mat("container_rust"), true)
	_add_cutaway_wall(_nav_region, "Cont04_WallWest", Vector3(2.2, 0.0, -10.6), Vector3(0.24, 2.84, 4.8), 2.84, _mat("container_rust"), true)
	_add_cutaway_wall(_nav_region, "Cont04_WallEast", Vector3(7.6, 0.0, -10.6), Vector3(0.24, 2.84, 4.8), 1.85, _mat("container_rust"), true)
	_add_visual_box(_world_props, "Cont04_FloorPlanks", Vector3(4.9, 0.018, -10.6), Vector3(5.1, 0.036, 4.6), _mat("planks"))
	# Swung-open corrugated container doors flanking the mouth
	_add_visual_box(_world_props, "Cont04_DoorW", Vector3(1.86, 1.42, -8.15), Vector3(0.12, 2.74, 1.15), _mat("container_rust"), Vector3(0.0, -0.58, 0.0))
	_add_visual_box(_world_props, "Cont04_DoorE", Vector3(7.94, 0.94, -8.15), Vector3(0.12, 1.84, 1.15), _mat("container_rust"), Vector3(0.0, 0.58, 0.0))
	_add_wall_stencil("CON-04", Vector3(7.76, 1.02, -10.6), PI * 0.5, Color(0.92, 0.88, 0.82, 0.56), 24, 0.018)

	# Forensic Bay Interior: 2 blazing burn barrels, tripod work lights, spilled crates, dark tarp, brass casings
	_add_burn_barrel("BurnBarrel_Mouth", Vector3(3.55, 0.0, -9.15))
	_add_burn_barrel("BurnBarrel_Back", Vector3(6.25, 0.0, -11.45))

	for tl_pos: Vector3 in [Vector3(3.05, 0.0, -10.85), Vector3(6.65, 0.0, -10.15)]:
		_add_visual_cylinder(_world_props, "TripodMast", tl_pos + Vector3(0.0, 0.82, 0.0), 0.04, 1.64, _mat("steel_dark"))
		_add_visual_box(_world_props, "TripodLampHead", tl_pos + Vector3(0.0, 1.68, 0.0), Vector3(0.32, 0.22, 0.16), _mat("sodium_glow"))

	var forensic_light: OmniLight3D = OmniLight3D.new()
	forensic_light.name = "Container04ForensicLight"
	forensic_light.position = Vector3(4.9, 2.25, -10.2)
	forensic_light.light_color = Color(1.0, 0.42, 0.15, 1.0)
	forensic_light.light_energy = 5.2
	forensic_light.light_volumetric_fog_energy = 2.4
	forensic_light.omni_range = 10.5
	_world_props.add_child(forensic_light)

	_add_solid_box(_nav_region, "Cont04_CrateNW", Vector3(2.95, 0.38, -12.1), Vector3(0.88, 0.76, 0.88), _mat("planks"), true)
	_add_contact_shadow("Shadow_Cont04CrateNW", Vector2(2.95, -12.1), Vector2(0.88, 0.88), 0.0, 0.040)
	_add_solid_box(_nav_region, "Cont04_CrateNE", Vector3(6.85, 0.32, -12.15), Vector3(0.76, 0.64, 0.76), _mat("planks"), true)
	_add_contact_shadow("Shadow_Cont04CrateNE", Vector2(6.85, -12.15), Vector2(0.76, 0.64), 0.0, 0.040)
	_add_visual_box(_world_props, "Cont04_DraggedTarp", Vector3(4.85, 0.042, -11.0), Vector3(1.85, 0.025, 1.45), _mat("tarp_dark"), Vector3(0.0, 0.18, 0.0))
	_add_visual_box(_world_props, "Cont04_Satchel", Vector3(4.35, 0.09, -10.55), Vector3(0.42, 0.14, 0.30), _mat("tarp_olive"), Vector3(0.0, -0.35, 0.0))
	for ci: int in 12:
		var cx: float = 3.9 + _rng.randf_range(0.0, 2.1)
		var cz: float = -9.4 + _rng.randf_range(0.0, 1.3)
		_add_visual_cylinder(_world_props, "ShellCasing_%d" % ci, Vector3(cx, 0.048, cz), 0.025, 0.07, _mat("brass"), Vector3(PI * 0.5, _rng.randf_range(0.0, PI), 0.0))

	# Objective 1: Inspect Container #04 at (4.8, 0.0, -9.8)
	_obj1_container = MissionObjectiveNode.new()
	_obj1_container.name = "Objective_Container04"
	_obj1_container.position = Vector3(4.8, 0.0, -9.8)
	_obj1_container.objective_id = "inspect_container_04"
	_obj1_container.prompt_text = "[E] INSPECT CONTAINER #04"
	_obj1_container.toast_text = "FORENSICS LOGGED: KOWALSKI CUTOUT — BURN BARRELS, HEAVY CASINGS, ERASED FREIGHT LOG."
	_obj1_container.accent_color = Color(1.0, 0.54, 0.18, 1.0)
	add_child(_obj1_container)

	# Sleek rear industrial floodlight towers behind CON-04 keeping center sightline 100% open & readable
	_build_crane_floodlight_towers()

	# Warm sodium-amber Central Container Maze yard lamp anchored cleanly at Cont_SouthWest NE corner
	_add_streetlamp(
		"Lamp_ContainerMaze",
		Vector3(2.75, 0.0, 1.25),
		Vector3(0.85, 0.0, -0.65),
		Color(1.0, 0.56, 0.20, 1.0),
		20.0,
		false,
		true,
		17.0,
		5.2,
		14.5
	)

	# Crane Puddle #1 (AccidentPuddle) at (4.8, 0.0, -5.0) + manual junction box prop
	var crane_puddle: AccidentPuddle = AccidentPuddle.new()
	crane_puddle.name = "AccidentPuddle_Crane01"
	crane_puddle.position = Vector3(4.8, 0.0, -5.0)
	crane_puddle.puddle_size = Vector3(3.8, 0.8, 2.6)
	crane_puddle.label_text = "[E] ZAP CRANE PUDDLE"
	add_child(crane_puddle)

	_add_solid_box(_nav_region, "CraneJunctionPost", Vector3(7.05, 0.72, -5.0), Vector3(0.32, 1.44, 0.32), _mat("steel_dark"), true)
	_add_visual_box(_world_props, "CraneJunctionBox", Vector3(6.88, 1.18, -5.0), Vector3(0.20, 0.44, 0.34), _mat("yellow_safety"))
	_add_visual_box(_world_props, "CraneJunctionLed", Vector3(6.77, 1.28, -5.0), Vector3(0.04, 0.09, 0.09), _mat("cyan_glow"))

	# 2 Passive EMP-Foreshadow Puddles (visual wet_puddle.gdshader + low conduit stub, NOT zappable in M01)
	_add_wet_puddle_decal("ForeshadowPuddle_02", Vector3(1.4, 0.025, 0.1), Vector2(2.8, 1.8), Color(0.07, 0.20, 0.28, 0.84))
	_add_visual_cylinder(_world_props, "ConduitStub_P2", Vector3(1.4, 2.25, -0.95), 0.055, 1.1, _mat("steel_dark"))
	_add_visual_box(_world_props, "ConduitBox_P2", Vector3(1.4, 1.85, -0.95), Vector3(0.26, 0.32, 0.18), _mat("cabinet_grey"))

	_add_wet_puddle_decal("ForeshadowPuddle_03", Vector3(10.8, 0.025, -2.0), Vector2(3.0, 2.0), Color(0.07, 0.20, 0.28, 0.84))
	_add_visual_cylinder(_world_props, "ConduitStub_P3", Vector3(13.55, 2.35, -2.0), 0.055, 1.2, _mat("steel_dark"))
	_add_visual_box(_world_props, "ConduitBox_P3", Vector3(13.55, 1.95, -2.0), Vector3(0.22, 0.34, 0.28), _mat("cabinet_grey"))

	# Yard clutter cluster (zero noisy floor text under Puddle #1!)
	_instance_cluster(CARGO_PALLET_PATH, Vector3(6.8, 0.0, -16.4), 0.22, _world_props)


func _build_crane_floodlight_towers() -> void:
	# Two sleek industrial floodlight towers / crane side-stanchions positioned cleanly behind CON-04
	# at NW (-0.4, 0.0, -13.2) and NE (9.8, 0.0, -13.0) — ZERO overhead bridge blocking the camera!
	var tower_specs: Array[Dictionary] = [
		{
			"name": "FloodTower_NW",
			"base": Vector3(-0.4, 0.0, -13.2),
			"target": Vector3(4.2, 0.0, -7.8),
			"omni_offset": Vector3(1.2, 5.4, 1.8),
		},
		{
			"name": "FloodTower_NE",
			"base": Vector3(9.8, 0.0, -13.0),
			"target": Vector3(5.4, 0.0, -6.2),
			"omni_offset": Vector3(-1.2, 5.4, 1.8),
		},
	]
	for spec: Dictionary in tower_specs:
		var tname: String = str(spec["name"])
		var base: Vector3 = spec["base"] as Vector3
		var target: Vector3 = spec["target"] as Vector3
		var omni_offset: Vector3 = spec["omni_offset"] as Vector3

		# Concrete base plinth + twin tapered steel truss stanchions + cross-braces
		_add_visual_box(_world_props, tname + "_Plinth", base + Vector3(0.0, 0.32, 0.0), Vector3(0.76, 0.64, 0.76), _mat("concrete_dark"))
		_add_visual_box(_world_props, tname + "_MastL", base + Vector3(-0.20, 3.85, 0.0), Vector3(0.14, 7.1, 0.16), _mat("steel_gantry"))
		_add_visual_box(_world_props, tname + "_MastR", base + Vector3(0.20, 3.85, 0.0), Vector3(0.14, 7.1, 0.16), _mat("steel_gantry"))
		for rung_i: int in 6:
			var ry: float = 1.2 + float(rung_i) * 1.1
			_add_visual_box(_world_props, "%s_Rung_%d" % [tname, rung_i], base + Vector3(0.0, ry, 0.0), Vector3(0.46, 0.08, 0.12), _mat("steel_dark"))
		# Top floodlight crossbar & twin blazing HDR sodium lamp heads
		var head_pos: Vector3 = base + Vector3(0.0, 7.25, 0.24)
		_add_visual_box(_world_props, tname + "_Crossbar", head_pos + Vector3(0.0, 0.14, -0.10), Vector3(1.15, 0.16, 0.24), _mat("steel_gantry"))
		_add_visual_box(_world_props, tname + "_LampHousingL", head_pos + Vector3(-0.34, 0.0, 0.0), Vector3(0.36, 0.22, 0.24), _mat("steel_dark"))
		_add_visual_box(_world_props, tname + "_LampHousingR", head_pos + Vector3(0.34, 0.0, 0.0), Vector3(0.36, 0.22, 0.24), _mat("steel_dark"))
		_add_visual_box(_world_props, tname + "_LampBulbL", head_pos + Vector3(-0.34, -0.08, 0.10), Vector3(0.32, 0.14, 0.08), _mat("sodium_glow"))
		_add_visual_box(_world_props, tname + "_LampBulbR", head_pos + Vector3(0.34, -0.08, 0.10), Vector3(0.32, 0.14, 0.08), _mat("sodium_glow"))

		var aim_dir: Vector3 = (target - head_pos).normalized()
		var spot: SpotLight3D = SpotLight3D.new()
		spot.name = tname + "_SodiumSpot"
		spot.transform = Transform3D(Basis.looking_at(aim_dir, Vector3.UP), head_pos)
		spot.light_color = Color(1.0, 0.54, 0.18, 1.0)
		spot.light_energy = 23.0
		spot.light_volumetric_fog_energy = 3.2
		spot.spot_range = 19.0
		spot.spot_angle = 52.0
		spot.shadow_enabled = true
		_world_props.add_child(spot)

		# Soft angled volumetric halo cone projecting cleanly down onto CON-04 & Crane Puddle #1
		_attach_spot_volumetric_cone(spot, 0.28, 4.1, 8.2, Color(1.0, 0.58, 0.22, 1.0), 0.28)

		# Radial warm sodium omni spill painting nearby corrugated container roofs & wet tarmac
		var spill: OmniLight3D = OmniLight3D.new()
		spill.name = tname + "_SodiumSpill"
		spill.position = base + omni_offset
		spill.light_color = Color(1.0, 0.54, 0.18, 1.0)
		spill.light_energy = 5.6
		spill.light_volumetric_fog_energy = 1.6
		spill.omni_range = 15.5
		spill.shadow_enabled = false
		_world_props.add_child(spill)


# ------------------------------------------------------------------------------
# ZONE D — EAST 1F WAREHOUSE BAY & ELEVATED 2F RAIL-DISPATCH OFFICE
# ------------------------------------------------------------------------------

func _build_zone_d_warehouse_and_2f_dispatch() -> void:
	# 1F Warehouse Bay Floor Visual (X: +13.8..+25.0, Z: -15.0..-2.0)
	_add_visual_box(_world_props, "WarehouseFloor_1F", Vector3(19.4, 0.016, -8.5), Vector3(11.2, 0.032, 13.0), _mat("concrete_dark"))

	# 1F Warehouse Outer Walls (height = 3.6m, collision_layer = 1)
	_add_solid_box(_nav_region, "Warehouse1F_North", Vector3(19.4, 1.8, -15.0), Vector3(11.54, 3.6, 0.34), _mat("concrete"), false)
	_add_solid_box(_nav_region, "Warehouse1F_East", Vector3(25.0, 1.8, -8.5), Vector3(0.34, 3.6, 13.34), _mat("concrete"), false)
	# South wall split around South Service Doorway (X: 21.8..24.0, width 2.2m)
	_add_solid_box(_nav_region, "Warehouse1F_SouthW", Vector3(17.8, 1.8, -2.0), Vector3(8.0, 3.6, 0.34), _mat("concrete"), false)
	_add_solid_box(_nav_region, "Warehouse1F_SouthE", Vector3(24.5, 1.8, -2.0), Vector3(1.0, 3.6, 0.34), _mat("concrete"), false)
	# West wall split around Roll-Up Shutter Loading Bay (Z: -7.8..-4.4, width 3.4m)
	_add_solid_box(_nav_region, "Warehouse1F_WestN", Vector3(13.8, 1.8, -11.4), Vector3(0.34, 3.6, 7.2), _mat("concrete"), false)
	_add_solid_box(_nav_region, "Warehouse1F_WestS", Vector3(13.8, 1.8, -3.2), Vector3(0.34, 3.6, 2.4), _mat("concrete"), false)

	# Partially raised corrugated roll-up shutter (bottom at y = 2.35m -> fully walkable underneath!)
	_add_visual_box(_world_props, "WarehouseRollUpShutter", Vector3(13.8, 2.95, -6.1), Vector3(0.24, 1.22, 3.44), _mat("shutter_steel"))
	_add_visual_box(_world_props, "RollUpShutterTrim", Vector3(13.66, 2.36, -6.1), Vector3(0.08, 0.14, 3.44), _mat("yellow_safety"))
	# Yellow bollards & bold KEEP CLEAR hazard apron outside shutter
	_add_solid_box(_nav_region, "ShutterBollard_N", Vector3(13.35, 0.50, -8.05), Vector3(0.24, 1.0, 0.24), _mat("yellow_safety"), true)
	_add_solid_box(_nav_region, "ShutterBollard_S", Vector3(13.35, 0.50, -4.15), Vector3(0.24, 1.0, 0.24), _mat("yellow_safety"), true)
	_add_keep_clear_pad(Vector3(12.2, 0.022, -6.1), Vector2(2.4, 3.4))
	_add_floor_stencil("KEEP CLEAR", Vector3(12.2, 0.036, -6.1), Color(0.95, 0.76, 0.20, 0.82), 24)

	# Warm sodium-amber exterior loading bay floodlight mounted neatly above the roll-up shutter
	var bay_lamp_pos: Vector3 = Vector3(13.62, 3.32, -6.1)
	_add_visual_box(_world_props, "WarehouseBayLampHousing", bay_lamp_pos + Vector3(0.04, 0.04, 0.0), Vector3(0.22, 0.14, 0.86), _mat("steel_dark"))
	_add_visual_box(_world_props, "WarehouseBayLampBulb", bay_lamp_pos + Vector3(-0.04, -0.03, 0.0), Vector3(0.14, 0.09, 0.74), _mat("sodium_glow"))
	var bay_aim: Vector3 = (Vector3(11.8, 0.0, -6.1) - bay_lamp_pos).normalized()
	var bay_spot: SpotLight3D = SpotLight3D.new()
	bay_spot.name = "WarehouseBaySodiumSpot"
	bay_spot.transform = Transform3D(Basis.looking_at(bay_aim, Vector3.UP), bay_lamp_pos)
	bay_spot.light_color = Color(1.0, 0.58, 0.22, 1.0)
	bay_spot.light_energy = 17.5
	bay_spot.light_volumetric_fog_energy = 2.6
	bay_spot.spot_range = 15.0
	bay_spot.spot_angle = 54.0
	bay_spot.shadow_enabled = false
	_world_props.add_child(bay_spot)
	_attach_spot_volumetric_cone(bay_spot, 0.18, 2.4, 3.6, Color(1.0, 0.58, 0.22, 1.0), 0.26)
	var bay_omni: OmniLight3D = OmniLight3D.new()
	bay_omni.name = "WarehouseBaySodiumSpill"
	bay_omni.position = Vector3(12.2, 2.75, -6.1)
	bay_omni.light_color = Color(1.0, 0.58, 0.22, 1.0)
	bay_omni.light_energy = 4.0
	bay_omni.omni_range = 12.0
	bay_omni.shadow_enabled = false
	_world_props.add_child(bay_omni)

	# 1F Warehouse Subdivision (Rule 1: shelves, crate island, drums, hiding locker)
	_add_solid_box(_nav_region, "Warehouse1F_ShelfNorth", Vector3(19.6, 1.15, -13.6), Vector3(5.8, 2.3, 1.05), _mat("steel_dark"), true)
	_add_visual_box(_world_props, "ShelfBoxesA", Vector3(18.2, 1.45, -13.6), Vector3(1.6, 0.62, 0.84), _mat("planks"))
	_add_visual_box(_world_props, "ShelfBoxesB", Vector3(21.0, 1.45, -13.6), Vector3(1.8, 0.62, 0.84), _mat("tarp_olive"))
	# Central crate island breaking warehouse into clean >=2.2m L-lanes
	_add_solid_box(_nav_region, "Warehouse1F_CrateIsland", Vector3(19.2, 0.72, -8.5), Vector3(3.0, 1.44, 2.2), _mat("planks"), true)
	_instance_cluster(CARGO_PALLET_PATH, Vector3(19.2, 0.0, -6.4), 0.12, _world_props)
	_instance_cluster(WALL_CONDUIT_PATH, Vector3(24.75, 1.35, -8.5), -PI * 0.5, _world_props)

	# Red hazard drums
	_add_solid_box(_nav_region, "HazardDrum_WH1", Vector3(15.2, 0.45, -13.6), Vector3(0.62, 0.90, 0.62), _mat("drum_red"), true)
	_add_solid_box(_nav_region, "HazardDrum_Ext", Vector3(13.1, 0.45, -3.4), Vector3(0.62, 0.90, 0.62), _mat("drum_red"), true)

	# 1F Warehouse HidingSpot Locker
	var wh_locker: HidingSpot = HidingSpot.new()
	wh_locker.name = "HidingSpot_WarehouseLocker"
	wh_locker.position = Vector3(15.0, 0.0, -10.8)
	wh_locker.spot_label = "WAREHOUSE LOCKER"
	wh_locker.capacity = 2
	wh_locker.box_size = Vector3(1.1, 2.0, 0.85)
	add_child(wh_locker)

	# Warm 1F interior warehouse bay lamp
	var wh_light: OmniLight3D = OmniLight3D.new()
	wh_light.name = "Warehouse1FLight"
	wh_light.position = Vector3(19.2, 3.05, -8.5)
	wh_light.light_color = Color(1.0, 0.72, 0.38, 1.0)
	wh_light.light_energy = 3.2
	wh_light.omni_range = 10.5
	add_child(wh_light)

	# --------------------------------------------------------------------------
	# Exterior Galvanized Steel Staircase (rise 3.6m over run 7.0m = 27.2 deg <= 32 deg!)
	# Bottom at (20.8, 0.0, -0.8) ascending West (-X) to Top at (13.8, 3.6, -0.8)
	# --------------------------------------------------------------------------
	var slope_rad: float = atan2(3.6, 7.0)
	var ramp_len: float = sqrt(7.0 * 7.0 + 3.6 * 3.6) + 0.32
	_add_solid_box(
		_nav_region,
		"ExteriorStairsRamp",
		Vector3(17.3, 1.676, -0.8),
		Vector3(ramp_len, 0.22, 2.0),
		_mat("grating"),
		false,
		Vector3(0.0, 0.0, -slope_rad)
	)
	# Galvanized steel stair treads & outer stringer rail visuals along the ramp
	var tread_count: int = 16
	for st: int in tread_count:
		var frac: float = (float(st) + 0.5) / float(tread_count)
		var tx: float = lerpf(20.65, 13.95, frac)
		var ty: float = lerpf(0.12, 3.52, frac)
		_add_visual_box(_world_props, "StairTread_%d" % st, Vector3(tx, ty, -0.8), Vector3(0.36, 0.05, 1.94), _mat("grating"))
	_add_visual_box(
		_world_props,
		"StairHandrail_South",
		Vector3(17.3, 2.74, 0.16),
		Vector3(ramp_len, 0.08, 0.08),
		_mat("steel_dark"),
		Vector3(0.0, 0.0, -slope_rad)
	)
	for sp: int in 5:
		var sfrac: float = float(sp) / 4.0
		var spx: float = lerpf(20.6, 14.0, sfrac)
		var spy: float = lerpf(0.0, 3.6, sfrac) + 0.52
		_add_visual_box(_world_props, "StairPost_%d" % sp, Vector3(spx, spy, 0.16), Vector3(0.08, 1.04, 0.08), _mat("steel_dark"))

	# 2F Exterior Grated Steel Catwalk (X: 11.8..14.2, Z: -13.6..+0.4, top y = 3.6m)
	_add_solid_box(_nav_region, "Catwalk2F_Slab", Vector3(13.0, 3.49, -6.6), Vector3(2.4, 0.22, 14.0), _mat("grating"), false)
	# Catwalk West Cover Railing (collider height 0.95m so standing Ghost/M10 shoot cleanly across floors while crouched stays shielded!)
	_add_solid_box(_nav_region, "Catwalk2F_RailWestCol", Vector3(11.88, 4.075, -6.6), Vector3(0.12, 0.95, 13.9), _mat("steel_dark"), true)
	_add_visual_box(_world_props, "Catwalk2F_TopRailW", Vector3(11.88, 4.62, -6.6), Vector3(0.12, 0.08, 14.0), _mat("steel_dark"))
	_add_solid_box(_nav_region, "Catwalk2F_RailNorth", Vector3(13.0, 4.10, -13.54), Vector3(2.4, 1.0, 0.12), _mat("steel_dark"), true)
	_add_solid_box(_nav_region, "Catwalk2F_RailSouth", Vector3(12.8, 4.10, 0.34), Vector3(2.0, 1.0, 0.12), _mat("steel_dark"), true)
	# Support I-beam columns under catwalk
	for cz: float in [-13.4, -8.8, -3.4, 0.2]:
		_add_solid_box(_nav_region, "CatwalkCol_%.1f" % cz, Vector3(11.96, 1.72, cz), Vector3(0.22, 3.44, 0.22), _mat("steel_dark"), true)

	# --------------------------------------------------------------------------
	# Floor2Cutaway Root (inside NavigationRegion3D so 2F navmesh bakes cleanly,
	# AND wired to CutawayController so it fades smoothly when Ghost enters 1F Warehouse!)
	# --------------------------------------------------------------------------
	_floor2_cutaway = Node3D.new()
	_floor2_cutaway.name = "Floor2Cutaway"
	_nav_region.add_child(_floor2_cutaway)

	# 1F Warehouse Ceiling / 2F Floor Slab (X: 13.8..25.0, Z: -15.0..-2.0, top y = 3.6m)
	_add_solid_box(_floor2_cutaway, "WarehouseRoof_2FSlab", Vector3(19.4, 3.49, -8.5), Vector3(11.2, 0.22, 13.0), _mat("concrete_dark"), false)
	# Scuffed warm office tile floor inside 2F Dispatch Office (X: 14.2..24.0, Z: -12.6..-4.4)
	_add_visual_box(_floor2_cutaway, "Dispatch2F_TileFloor", Vector3(19.1, 3.616, -8.5), Vector3(9.6, 0.032, 8.0), _mat("office_tile"))

	# 2F Rail-Dispatch Office Cutaway Walls: calm industrial cool-slate concrete naturally washed in golden-ochre lamp glow!
	# (North & West full height 2.9m; South & East low-cutaway 1.15m visual + full collider!)
	_add_cutaway_wall(_floor2_cutaway, "Dispatch2F_WallNorth", Vector3(19.1, 3.6, -12.6), Vector3(10.12, 2.9, 0.32), 2.9, _mat("concrete"))
	_add_cutaway_wall(_floor2_cutaway, "Dispatch2F_WallEast", Vector3(24.0, 3.6, -8.5), Vector3(0.32, 2.9, 8.52), 1.15, _mat("concrete"))
	_add_cutaway_wall(_floor2_cutaway, "Dispatch2F_WallSouth", Vector3(19.1, 3.6, -4.4), Vector3(10.12, 2.9, 0.32), 1.15, _mat("concrete"))
	# West wall split around Catwalk Doorway (Z: -9.5..-7.3, width 2.2m)
	_add_cutaway_wall(_floor2_cutaway, "Dispatch2F_WallWestN", Vector3(14.2, 3.6, -11.05), Vector3(0.32, 2.9, 3.1), 2.9, _mat("concrete"))
	_add_cutaway_wall(_floor2_cutaway, "Dispatch2F_WallWestS", Vector3(14.2, 3.6, -5.85), Vector3(0.32, 2.9, 2.9), 2.9, _mat("concrete"))

	# Barred Industrial Window Slot on North Wall + warm wall sconce bar
	_add_visual_box(_floor2_cutaway, "DispatchWinFrame", Vector3(17.8, 5.15, -12.42), Vector3(2.4, 1.15, 0.08), _mat("suv_glass"))
	for bi: int in 5:
		var bx: float = 16.8 + float(bi) * 0.50
		_add_visual_box(_floor2_cutaway, "DispatchWinBar_%d" % bi, Vector3(bx, 5.15, -12.36), Vector3(0.05, 1.15, 0.05), _mat("steel_dark"))
	_add_visual_box(_floor2_cutaway, "DispatchWallSconce", Vector3(15.9, 5.88, -12.36), Vector3(0.95, 0.12, 0.12), _mat("lamp_shade_glow"))

	# 2F Office Interior Clusters & Storytelling Props
	var office_pod: Node3D = _instance_cluster(OFFICE_POD_PATH, Vector3(18.6, 3.6, -10.5), 0.0, _floor2_cutaway)
	if office_pod != null:
		var pod_lamp: Node3D = office_pod.get_node_or_null("DeskLamp") as Node3D
		if pod_lamp != null:
			_floor2_hide_extras.append(pod_lamp)
	# Glowing golden-ochre desk lamp base + HDR shade (fades seamlessly with Floor2Cutaway!)
	_add_visual_cylinder(_floor2_cutaway, "DispatchDeskLampStem", Vector3(19.22, 4.56, -10.45), 0.025, 0.34, _mat("steel_dark"))
	_add_visual_cylinder(_floor2_cutaway, "DispatchDeskLampShade", Vector3(19.22, 4.78, -10.45), 0.16, 0.18, _mat("lamp_shade_glow"))
	_add_solid_box(_floor2_cutaway, "Dispatch2F_DeskCol", Vector3(18.6, 4.02, -10.5), Vector3(1.65, 0.84, 0.85), _mat("steel_dark"), true)

	# Filing cabinets & Harbor Map Corkboard
	_add_solid_box(_floor2_cutaway, "Dispatch2F_CabinetA", Vector3(15.5, 4.35, -11.9), Vector3(0.85, 1.5, 0.72), _mat("cabinet_grey"), true)
	_add_solid_box(_floor2_cutaway, "Dispatch2F_CabinetB", Vector3(16.45, 4.35, -11.9), Vector3(0.85, 1.5, 0.72), _mat("cabinet_grey"), true)
	_add_solid_box(_floor2_cutaway, "Dispatch2F_Credenza", Vector3(21.6, 4.02, -9.6), Vector3(1.6, 0.84, 0.78), _mat("cabinet_grey"), true)
	_add_solid_box(_floor2_cutaway, "Dispatch2F_CabinetE", Vector3(23.2, 4.35, -11.2), Vector3(0.76, 1.5, 0.92), _mat("cabinet_grey"), true)

	_add_visual_box(_floor2_cutaway, "HarborMapBoard", Vector3(21.0, 5.15, -12.38), Vector3(2.2, 1.25, 0.06), _mat("corkboard"))
	_add_visual_box(_floor2_cutaway, "HarborMapPaper", Vector3(21.0, 5.15, -12.34), Vector3(1.92, 0.98, 0.03), _mat("paper_map"))
	_add_visual_box(_floor2_cutaway, "HarborMapPin", Vector3(21.2, 5.22, -12.31), Vector3(0.10, 0.10, 0.04), _mat("red_glow"))

	# Warm Golden-Ochre Lantern Glow contrasting cool-slate walls & Prussian night rain outside (hidden when player enters 1F below!)
	var dispatch_lamp: OmniLight3D = OmniLight3D.new()
	dispatch_lamp.name = "Dispatch2FOchreLight"
	dispatch_lamp.position = Vector3(19.6, 5.25, -9.2)
	dispatch_lamp.light_color = Color(1.0, 0.76, 0.36, 1.0)
	dispatch_lamp.light_energy = 5.4
	dispatch_lamp.light_volumetric_fog_energy = 1.8
	dispatch_lamp.omni_range = 9.5
	add_child(dispatch_lamp)
	_floor2_hide_extras.append(dispatch_lamp)

	var dispatch_fill: OmniLight3D = OmniLight3D.new()
	dispatch_fill.name = "Dispatch2FFillLight"
	dispatch_fill.position = Vector3(16.6, 5.75, -8.4)
	dispatch_fill.light_color = Color(1.0, 0.78, 0.42, 1.0)
	dispatch_fill.light_energy = 2.4
	dispatch_fill.omni_range = 7.4
	add_child(dispatch_fill)
	_floor2_hide_extras.append(dispatch_fill)

	# Objective 2: Retrieve Kowalski Dead-Drop at (20.6, 3.6, -8.2)
	_obj2_deaddrop = MissionObjectiveNode.new()
	_obj2_deaddrop.name = "Objective_DeadDrop2F"
	_obj2_deaddrop.position = Vector3(20.6, 3.6, -8.2)
	_obj2_deaddrop.objective_id = "retrieve_dead_drop"
	_obj2_deaddrop.prompt_text = "[E] RETRIEVE KOWALSKI DEAD-DROP"
	_obj2_deaddrop.toast_text = "DEAD-DROP RECOVERED: FORGED DPU WORK ORDER — APT. 4B, MERCER ROW."
	_obj2_deaddrop.accent_color = Color(1.0, 0.76, 0.24, 1.0)
	add_child(_obj2_deaddrop)
	_floor2_hide_extras.append(_obj2_deaddrop)


# ------------------------------------------------------------------------------
# 3 SWEEPING CCTV CAMERAS (Verified against fwd = Vector3(sin(yaw), 0, cos(yaw)))
# ------------------------------------------------------------------------------

func _place_cameras() -> void:
	# CAM 1: (0.34, 3.8, -6.0) -> sweeps 73..129 deg across Crane Puddle #1 (4.8,-5.0) & Container #04 mouth (4.8,-9.5)
	_spawn_camera("CCTV_01_CraneYard", "CAM 1", Vector3(0.34, 3.8, -6.0), 101.0, 28.0, 8.4, 22.0, true)
	# CAM 2: (11.72, 3.28, -9.4) mounted just below outer catwalk lip -> sweeps -46..+6 deg SW cleanly unobstructed
	_spawn_camera("CCTV_02_EastApproach", "CAM 2", Vector3(11.72, 3.28, -9.4), -20.0, 26.0, 7.4, 22.0, true)
	# CAM 3: (3.6, 3.6, 4.4) mounted on yard steel pole -> sweeps -100..-52 deg across south gate chokepoint
	_add_visual_cylinder(_world_props, "Cam3MountPole", Vector3(3.6, 1.9, 4.4), 0.08, 3.8, _mat("steel_dark"))
	_spawn_camera("CCTV_03_SouthGate", "CAM 3", Vector3(3.6, 3.6, 4.4), -76.0, 24.0, 6.8, 22.0, true)


func _spawn_camera(
	node_name: String,
	cam_id: String,
	pos: Vector3,
	yaw_deg: float,
	sweep_half_deg: float,
	cam_range: float,
	cone_half_deg: float,
	restricted: bool
) -> SecurityCamera:
	var cam: SecurityCamera = SecurityCamera.new()
	cam.name = node_name
	cam.position = pos
	cam.camera_id = cam_id
	cam.base_yaw_deg = yaw_deg
	cam.sweep_half_angle_deg = sweep_half_deg
	cam.sight_range = cam_range
	cam.cone_half_angle_deg = cone_half_deg
	cam.ground_y = 0.0
	cam.is_restricted = restricted
	cam.allowed_disguise_tag = "port_security"
	add_child(cam)
	return cam


# ------------------------------------------------------------------------------
# 10 GUARDS (5 Civilian Port Authority + 5 Armed Meridian Sweepers)
# ------------------------------------------------------------------------------

func _place_guards() -> void:
	var guard_ps: PackedScene = load(GUARD_SCENE_PATH) as PackedScene
	if guard_ps == null:
		push_error("Mission01Pier14: Could not load %s" % GUARD_SCENE_PATH)
		return

	# --- 5 Civilian Port Authority Security Guards (Lethal kill breaks Ghost's Covenant!) ---
	_spawn_guard(
		guard_ps,
		"P1",
		"PORT GATE 1",
		"port_authority",
		true,
		false,
		"1F",
		false,
		Vector3(-2.0, 0.0, 12.6),
		[
			Vector3(-2.0, 0.0, 12.6),
			Vector3(-2.0, 0.0, 8.2),
			Vector3(1.4, 0.0, 8.4),
			Vector3(1.4, 0.0, 12.6),
		]
	)
	_spawn_guard(
		guard_ps,
		"P2",
		"PORT GATE 2",
		"port_authority",
		true,
		false,
		"1F",
		false,
		Vector3(12.2, 0.0, 12.8),
		[
			Vector3(12.2, 0.0, 12.8),
			Vector3(18.5, 0.0, 13.6),
			Vector3(17.5, 0.0, 8.4),
			Vector3(11.2, 0.0, 8.4),
		]
	)
	_guard_p3 = _spawn_guard(
		guard_ps,
		"P3",
		"PORT APRON 3",
		"port_authority",
		true,
		false,
		"1F",
		false,
		Vector3(-15.5, 0.0, 9.2),
		[
			Vector3(-15.5, 0.0, 9.2),
			Vector3(-20.2, 0.0, 8.4),
			Vector3(-19.6, 0.0, 11.2),
			Vector3(-12.5, 0.0, 11.0),
		]
	)
	_spawn_guard(
		guard_ps,
		"P4",
		"PORT YARD 4",
		"port_authority",
		true,
		false,
		"1F",
		false,
		Vector3(0.4, 0.0, 5.0),
		[
			Vector3(0.4, 0.0, 5.0),
			Vector3(-5.2, 0.0, 4.6),
			Vector3(0.4, 0.0, 5.0),
			Vector3(5.8, 0.0, 4.8),
		]
	)
	_spawn_guard(
		guard_ps,
		"P5",
		"PORT SUPERVISOR",
		"port_authority",
		true,
		true,
		"1F",
		false,
		Vector3(-3.2, 0.0, 7.6),
		[
			Vector3(-3.2, 0.0, 7.6),
			Vector3(0.0, 0.0, 6.2),
			Vector3(-10.2, 0.0, 3.6),
			Vector3(1.8, 0.0, 4.4),
			Vector3(0.0, 0.0, 7.8),
		]
	)

	# --- 5 Armed Meridian Sweepers (Restricted Inner Yard & 2F Dispatch) ---
	_spawn_guard(
		guard_ps,
		"M6",
		"MERIDIAN CUSTOMS",
		"meridian",
		false,
		false,
		"1F",
		true,
		Vector3(-6.4, 0.0, -1.2),
		[
			Vector3(-6.4, 0.0, -1.2),
			Vector3(-2.6, 0.0, -0.6),
			Vector3(-3.0, 0.0, 3.6),
			Vector3(-10.3, 0.0, 3.4),
			Vector3(-10.4, 0.0, -0.6),
			Vector3(-10.4, 0.0, -3.0),
			Vector3(-6.6, 0.0, -2.4),
		]
	)
	# M7 walks directly across Crane Puddle #1 (4.8, 0.0, -5.0) for clean Accident Kill window
	_spawn_guard(
		guard_ps,
		"M7",
		"MERIDIAN SWEEPER 7",
		"meridian",
		false,
		false,
		"1F",
		true,
		Vector3(4.8, 0.0, -7.4),
		[
			Vector3(4.8, 0.0, -7.4),
			Vector3(4.8, 0.0, -5.0),
			Vector3(4.8, 0.0, -3.8),
			Vector3(4.8, 0.0, -5.0),
		]
	)
	_spawn_guard(
		guard_ps,
		"M8",
		"MERIDIAN SWEEPER 8",
		"meridian",
		false,
		false,
		"1F",
		true,
		Vector3(8.6, 0.0, -14.2),
		[
			Vector3(8.6, 0.0, -14.2),
			Vector3(8.6, 0.0, -9.2),
			Vector3(8.6, 0.0, -14.2),
			Vector3(3.8, 0.0, -16.4),
		]
	)
	_guard_m9 = _spawn_guard(
		guard_ps,
		"M9",
		"MERIDIAN SWEEPER 9",
		"meridian",
		false,
		false,
		"1F",
		true,
		Vector3(1.6, 0.0, 0.1),
		[
			Vector3(1.6, 0.0, 0.1),
			Vector3(4.1, 0.0, 0.0),
			Vector3(10.8, 0.0, -2.0),
			Vector3(7.6, 0.0, -2.2),
			Vector3(4.1, 0.0, 0.2),
		]
	)
	_spawn_guard(
		guard_ps,
		"M10",
		"MERIDIAN DISPATCH",
		"meridian",
		false,
		true,
		"2F",
		true,
		Vector3(17.2, 3.6, -8.2),
		[
			Vector3(17.2, 3.6, -8.2),
			Vector3(12.8, 3.6, -8.4),
			Vector3(12.8, 3.6, -3.2),
			Vector3(12.8, 3.6, -11.4),
			Vector3(12.8, 3.6, -8.4),
			Vector3(19.0, 3.6, -6.8),
		]
	)


func _spawn_guard(
	ps: PackedScene,
	gid: String,
	gname: String,
	gfaction: String,
	civilian: bool,
	enforcer: bool,
	flabel: String,
	restricted: bool,
	spawn_pos: Vector3,
	waypoints: Array[Vector3]
) -> GuardController:
	var g: GuardController = ps.instantiate() as GuardController
	g.name = "Guard_%s" % gid
	g.position = spawn_pos
	g.guard_id = gid
	g.guard_name = gname
	g.faction = gfaction
	g.is_civilian = civilian
	g.is_enforcer = enforcer
	g.floor_label = flabel
	g.allowed_disguise_tag = "port_security"
	g.guards_restricted_zone = restricted
	g.patrol_points = waypoints
	add_child(g)
	_guards.append(g)
	return g


# ------------------------------------------------------------------------------
# COVER POINTS (18 Tactical Marker3Ds in group "cover_points")
# ------------------------------------------------------------------------------

func _place_cover_points() -> void:
	var pts: Array[Vector3] = [
		Vector3(-22.0, 0.0, 10.2),
		Vector3(-14.6, 0.0, 11.4),
		Vector3(-8.2, 0.0, 11.6),
		Vector3(-1.6, 0.0, 12.4),
		Vector3(4.2, 0.0, 10.8),
		Vector3(10.8, 0.0, 11.7),
		Vector3(-18.2, 0.0, 0.2),
		Vector3(-18.2, 0.0, -10.3),
		Vector3(-10.2, 0.0, -5.0),
		Vector3(-7.8, 0.0, -4.6),
		Vector3(-2.8, 0.0, -4.6),
		Vector3(1.2, 0.0, -6.2),
		Vector3(3.4, 0.0, -2.2),
		Vector3(8.6, 0.0, -7.8),
		Vector3(6.6, 0.0, -0.2),
		Vector3(17.2, 0.0, -8.6),
		Vector3(21.2, 0.0, -8.6),
		Vector3(18.6, 3.6, -9.2),
	]
	for idx: int in pts.size():
		var m: Marker3D = Marker3D.new()
		m.name = "CoverPoint_%02d" % (idx + 1)
		m.position = pts[idx]
		m.add_to_group("cover_points")
		add_child(m)


# ------------------------------------------------------------------------------
# CUTAWAY CONTROLLER WIRING (Fades 2F Office/Roof when Ghost is inside 1F Warehouse)
# ------------------------------------------------------------------------------

func _setup_cutaway_controller() -> void:
	if _cutaway == null or _floor2_cutaway == null:
		return

	_cutaway.player_path = NodePath("../Player")
	_cutaway.zone_node_paths = [
		NodePath("../NavigationRegion3D/Floor2Cutaway"),
	]
	# 1F Warehouse interior: X: 13.8..25.0 (c=19.4, h=5.6), Y: 0..2.4 (c=1.2, h=1.2), Z: -15.0..-2.0 (c=-8.5, h=6.5)
	_cutaway.zone_centers = [Vector3(19.4, 1.2, -8.5)]
	_cutaway.zone_half_extents = [Vector3(5.6, 1.2, 6.5)]

	var extra_paths: Array[NodePath] = []
	var extra_indices: Array[int] = []
	for extra: Node3D in _floor2_hide_extras:
		if is_instance_valid(extra):
			extra_paths.append(NodePath("../" + String(get_path_to(extra))))
			extra_indices.append(0)
	_cutaway.hide_extra_paths = extra_paths
	_cutaway.hide_extra_zone_indices = extra_indices

	# Re-run CutawayController's initialization now that Floor2Cutaway & 2F extras exist!
	_cutaway._ready()


# ------------------------------------------------------------------------------
# WEATHER, WET PUDDLE SHEENS, EXTERIOR RAIN RIPPLES & AMBIENT AUDIO
# ------------------------------------------------------------------------------

func _setup_weather_and_audio() -> void:
	# Ambient wet asphalt puddle sheen decals across exterior zones
	_add_wet_puddle_decal("WetSheen_GateRoad", Vector3(-1.2, 0.024, 13.2), Vector2(4.4, 2.5), Color(0.07, 0.16, 0.22, 0.74))
	_add_wet_puddle_decal("WetSheen_SUVFront", Vector3(3.4, 0.024, 13.8), Vector2(3.8, 2.2), Color(0.07, 0.16, 0.22, 0.72))
	_add_wet_puddle_decal("WetSheen_WestApron", Vector3(-17.8, 0.024, 10.6), Vector2(3.4, 2.2), Color(0.06, 0.15, 0.22, 0.74))
	_add_wet_puddle_decal("WetSheen_RailLane", Vector3(-16.6, 0.024, -1.8), Vector2(2.6, 3.6), Color(0.06, 0.14, 0.20, 0.72))
	_add_wet_puddle_decal("WetSheen_EastApron", Vector3(16.8, 0.024, 2.4), Vector2(4.0, 2.4), Color(0.07, 0.16, 0.22, 0.72))

	# Full-compound slanted noir rain curtain (softened slightly for clean low-res cohesion)
	var rain: GPUParticles3D = GPUParticles3D.new()
	rain.name = "NoirRain"
	rain.position = Vector3(0.0, 13.5, 0.0)
	rain.amount = 340
	rain.lifetime = 0.88
	rain.preprocess = 0.5
	var pmat: ParticleProcessMaterial = ParticleProcessMaterial.new()
	pmat.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
	pmat.emission_box_extents = Vector3(28.0, 1.0, 20.0)
	pmat.direction = Vector3(0.14, -1.0, 0.08)
	pmat.spread = 3.0
	pmat.initial_velocity_min = 19.0
	pmat.initial_velocity_max = 23.0
	pmat.gravity = Vector3.ZERO
	rain.process_material = pmat

	var streak: BoxMesh = BoxMesh.new()
	streak.size = Vector3(0.018, 0.62, 0.018)
	var smat: StandardMaterial3D = StandardMaterial3D.new()
	smat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	smat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	smat.albedo_color = Color(0.60, 0.76, 0.90, 0.15)
	streak.material = smat
	rain.draw_pass_1 = streak
	rain.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_world_props.add_child(rain)

	# Expanded exterior-only RainRipples across wet puddles, dock, road & crane yard
	_spawn_exterior_rain_ripples()

	# Quiet looping ambient rain (-18 dB) & harbor generator hum (-28 dB)
	_spawn_looping_audio("AmbientRainAudio", "res://assets/audio/rain_loop.mp3", -18.0)
	_spawn_looping_audio("AmbientGeneratorAudio", "res://assets/audio/generator_hum.mp3", -28.0)


func _spawn_looping_audio(node_name: String, res_path: String, vol_db: float) -> void:
	if not ResourceLoader.exists(res_path):
		return
	var stream: AudioStream = load(res_path) as AudioStream
	if stream == null:
		return
	var ap: AudioStreamPlayer = AudioStreamPlayer.new()
	ap.name = node_name
	ap.stream = stream
	ap.volume_db = vol_db
	ap.autoplay = true
	ap.finished.connect(ap.play)
	add_child(ap)


func _spawn_exterior_rain_ripples() -> void:
	var container: Node3D = Node3D.new()
	container.name = "ExteriorRainRipples"
	_world_props.add_child(container)

	var torus: TorusMesh = TorusMesh.new()
	torus.inner_radius = 0.86
	torus.outer_radius = 1.0
	torus.rings = 16
	torus.ring_segments = 6

	for idx: int in EXTERIOR_RIPPLE_COUNT:
		var mi: MeshInstance3D = MeshInstance3D.new()
		mi.mesh = torus
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		var mat: StandardMaterial3D = StandardMaterial3D.new()
		mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		mat.albedo_color = Color(0.56, 0.78, 0.92, 0.0)
		mi.material_override = mat
		container.add_child(mi)

		var entry: Dictionary = {
			"node": mi,
			"mat": mat,
			"age": _rng.randf_range(0.0, 0.80),
			"duration": _rng.randf_range(0.55, 0.92),
			"max_r": _rng.randf_range(0.32, 0.58),
		}
		_respawn_ripple(entry)
		_ripples.append(entry)


func _tick_exterior_ripples(delta: float) -> void:
	for entry: Dictionary in _ripples:
		var age: float = float(entry["age"]) + delta
		var dur: float = float(entry["duration"])
		if age >= dur:
			age = 0.0
			_respawn_ripple(entry)
		entry["age"] = age
		var t: float = age / dur
		var r: float = lerpf(0.06, float(entry["max_r"]), t)
		var mi: MeshInstance3D = entry["node"] as MeshInstance3D
		var mat: StandardMaterial3D = entry["mat"] as StandardMaterial3D
		mi.scale = Vector3(r, 0.08, r)
		mat.albedo_color.a = (1.0 - t) * (1.0 - t) * 0.34


func _respawn_ripple(entry: Dictionary) -> void:
	# Biased across exterior puddles, road, dock apron & crane yard while strictly skipping indoors
	var mi: MeshInstance3D = entry["node"] as MeshInstance3D
	var zones: Array[Rect2] = [
		Rect2(-24.0, 7.0, 48.0, 9.5),   # Zone A road & pier apron
		Rect2(-19.0, -15.0, 4.5, 20.0), # Zone B rail lane
		Rect2(2.6, -7.2, 5.2, 4.2),     # Crane Puddle #1 bay
		Rect2(-1.2, -0.8, 5.4, 2.0),    # Puddle #2 container lane
		Rect2(9.2, -4.4, 3.8, 4.4),     # Puddle #3 warehouse apron
		Rect2(13.0, 0.8, 11.0, 4.6),    # Zone D south exterior stairs apron
	]
	var zrect: Rect2 = zones[_rng.randi_range(0, zones.size() - 1)]
	var px: float = _rng.randf_range(zrect.position.x, zrect.position.x + zrect.size.x)
	var pz: float = _rng.randf_range(zrect.position.y, zrect.position.y + zrect.size.y)
	# Keep harbor recess water ripples at water height
	var py: float = -0.68 if (px < -14.8 and pz > 14.4) else 0.034
	mi.position = Vector3(px, py, pz)


func _tick_burn_flicker(delta: float) -> void:
	if _burn_lights.is_empty():
		return
	_flicker_time += delta
	for bi: int in _burn_lights.size():
		var l: OmniLight3D = _burn_lights[bi]
		if is_instance_valid(l):
			var phase: float = _flicker_time * (5.4 + float(bi) * 1.4) + float(bi) * 1.7
			l.light_energy = 6.75 + 0.85 * sin(phase) + 0.40 * cos(phase * 2.3)


# ------------------------------------------------------------------------------
# STORY BIBLE V4 COMMS DIRECTOR & DYNAMIC EXFIL SHIFT
# ------------------------------------------------------------------------------

func _setup_comms_director() -> void:
	_comms_director = CommsDirector.new()
	_comms_director.name = "CommsDirector"
	add_child(_comms_director)

	if _player != null:
		_comms_director.set_player(_player)
	if _comms_overlay != null:
		_comms_overlay.bind_director(_comms_director)

	# Beat 1: Spawn Opener at Harbor Skiff
	_comms_director.queue_sequence([
		{
			"speaker": "VOSS",
			"text": "Cedar hull still leaking, or did you finally seal the seams? ...I only call you when a room needs a surgeon, not a mop. You know that.",
			"accent": ACCENT_VOSS,
			"duration": 5.8,
		},
		{
			"speaker": "GHOST",
			"text": "That's why I picked up.",
			"accent": ACCENT_GHOST,
			"duration": 3.0,
		},
	])

	# Beat 2: Overheard Port Authority Gate Chatter
	_comms_director.add_zone_trigger(
		"port_gate_chatter",
		Vector3(-3.0, 0.0, 10.5),
		7.5,
		[
			{
				"speaker": "PORT GUARD A",
				"text": "Private consultants locked Berth 14 down at midnight. Told us to stay outside the yellow line.",
				"accent": ACCENT_PORT,
				"duration": 4.8,
			},
			{
				"speaker": "PORT GUARD B",
				"text": "Good. Smells like burnt diesel and copper back there anyway.",
				"accent": ACCENT_PORT,
				"duration": 4.2,
			},
		]
	)

	# Beat 3: Intercepted Meridian Radio (Dane Keller / TR-01) approaching Container #04
	_comms_director.add_zone_trigger(
		"keller_intercept",
		Vector3(3.8, 0.0, -5.5),
		6.5,
		[
			{
				"speaker": "TR-01 / KELLER",
				"text": "Tell Harrow the old man's on-site. Let him dust for prints—by the time OIS files a memo, we'll own the building.",
				"accent": ACCENT_KELLER,
				"duration": 5.6,
			},
		]
	)

	# Beat 4: Objective completion radio lines + Dynamic Exfil Shift
	if _obj1_container != null:
		_obj1_container.completed.connect(_on_objective_completed)
	if _obj2_deaddrop != null:
		_obj2_deaddrop.completed.connect(_on_objective_completed)

	# Beat 5: Extraction at Harbor Skiff
	if _extraction_zone != null:
		_extraction_zone.extracted.connect(_on_extracted)


func _on_objective_completed(obj_id: String) -> void:
	if _comms_director == null:
		return
	if obj_id == "inspect_container_04":
		_comms_director.queue_line(
			"GHOST",
			"Burn barrels still warm. Heavy casings, freight manifest wiped clean. Kowalski kept a backup in 2F Rail-Dispatch.",
			ACCENT_GHOST,
			5.2
		)
	elif obj_id == "retrieve_dead_drop":
		_comms_director.queue_line(
			"VOSS",
			"Forged DPU work order—Apt. 4B, Mercer Row. Meridian sweepers are tightening the south fence. Get back to the skiff clean.",
			ACCENT_VOSS,
			5.4
		)
		_trigger_dynamic_exfil_shift()


func _trigger_dynamic_exfil_shift() -> void:
	if _guard_m9 != null and is_instance_valid(_guard_m9):
		_guard_m9.set_patrol_points([
			Vector3(3.8, 0.0, 2.8),
			Vector3(1.2, 0.0, 4.6),
			Vector3(-1.4, 0.0, 4.8),
			Vector3(4.2, 0.0, 0.2),
		])
	if _guard_p3 != null and is_instance_valid(_guard_p3):
		_guard_p3.set_patrol_points([
			Vector3(-14.5, 0.0, 9.8),
			Vector3(-21.6, 0.0, 7.6),
			Vector3(-22.2, 0.0, 11.4),
			Vector3(-16.2, 0.0, 11.8),
		])


func _on_extracted() -> void:
	if _comms_director == null:
		return
	_comms_director.clear_queue()
	_comms_director.queue_line(
		"VOSS",
		"Mercer Row. Stay dark—I'm clearing your channel.",
		ACCENT_VOSS,
		4.6
	)


# ------------------------------------------------------------------------------
# SOLID GEOMETRY & DRESS-UP BUILDER HELPERS
# ------------------------------------------------------------------------------

func _add_solid_box(
	parent_node: Node,
	box_name: String,
	pos: Vector3,
	sz: Vector3,
	mat: Material,
	is_cover: bool,
	rot_euler: Vector3 = Vector3.ZERO
) -> StaticBody3D:
	var body: StaticBody3D = StaticBody3D.new()
	body.name = box_name
	body.position = pos
	body.rotation = rot_euler
	body.collision_layer = LAYER_WORLD_COVER if is_cover else LAYER_WORLD
	body.collision_mask = 0

	var col: CollisionShape3D = CollisionShape3D.new()
	var shape: BoxShape3D = BoxShape3D.new()
	shape.size = sz
	col.shape = shape
	body.add_child(col)

	var mi: MeshInstance3D = MeshInstance3D.new()
	var bm: BoxMesh = BoxMesh.new()
	bm.size = sz
	mi.mesh = bm
	mi.material_override = mat
	body.add_child(mi)

	parent_node.add_child(body)
	return body


func _add_invisible_blocker(
	parent_node: Node,
	blocker_name: String,
	pos: Vector3,
	sz: Vector3
) -> StaticBody3D:
	var body: StaticBody3D = StaticBody3D.new()
	body.name = blocker_name
	body.position = pos
	body.collision_layer = LAYER_WORLD
	body.collision_mask = 0
	var col: CollisionShape3D = CollisionShape3D.new()
	var shape: BoxShape3D = BoxShape3D.new()
	shape.size = sz
	col.shape = shape
	body.add_child(col)
	parent_node.add_child(body)
	return body


func _add_cutaway_wall(
	parent_node: Node,
	wall_name: String,
	base_pos: Vector3,
	col_size: Vector3,
	visual_height: float,
	wall_mat: Material,
	is_cover: bool = false
) -> StaticBody3D:
	var body: StaticBody3D = StaticBody3D.new()
	body.name = wall_name
	body.position = base_pos
	body.collision_layer = LAYER_WORLD_COVER if is_cover else LAYER_WORLD
	body.collision_mask = 0

	var col: CollisionShape3D = CollisionShape3D.new()
	var shape: BoxShape3D = BoxShape3D.new()
	shape.size = col_size
	col.shape = shape
	col.position = Vector3(0.0, col_size.y * 0.5, 0.0)
	body.add_child(col)

	var mi: MeshInstance3D = MeshInstance3D.new()
	var bm: BoxMesh = BoxMesh.new()
	bm.size = Vector3(col_size.x, visual_height, col_size.z)
	mi.mesh = bm
	mi.position = Vector3(0.0, visual_height * 0.5, 0.0)
	mi.material_override = wall_mat
	body.add_child(mi)

	var cap: MeshInstance3D = MeshInstance3D.new()
	var cbm: BoxMesh = BoxMesh.new()
	cbm.size = Vector3(col_size.x + 0.06, 0.06, col_size.z + 0.06)
	cap.mesh = cbm
	cap.position = Vector3(0.0, visual_height + 0.03, 0.0)
	cap.material_override = _mat("cutaway_cap")
	cap.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	body.add_child(cap)

	parent_node.add_child(body)
	return body


func _add_shipping_container(
	cont_name: String,
	base_pos: Vector3,
	single_size: Vector3,
	double_stack: bool,
	mat: Material,
	stencil_s: String,
	stencil_e: String
) -> void:
	var total_h: float = single_size.y * (2.0 if double_stack else 1.0)
	_add_contact_shadow("Shadow_" + cont_name, Vector2(base_pos.x, base_pos.z), Vector2(single_size.x, single_size.z))
	_add_solid_box(
		_nav_region,
		cont_name,
		base_pos + Vector3(0.0, total_h * 0.5, 0.0),
		Vector3(single_size.x, total_h, single_size.z),
		mat,
		true
	)
	if double_stack:
		# Subtle dark horizontal seam between lower & upper container tiers
		_add_visual_box(
			_world_props,
			cont_name + "_Seam",
			base_pos + Vector3(0.0, single_size.y, 0.0),
			Vector3(single_size.x + 0.06, 0.08, single_size.z + 0.06),
			_mat("black_safety")
		)
	var lbl_y: float = single_size.y * (1.50 if double_stack else 0.56)
	var stencil_col: Color = Color(0.84, 0.88, 0.92, 0.48)
	if not stencil_s.is_empty():
		_add_wall_stencil(
			stencil_s,
			base_pos + Vector3(0.0, lbl_y, single_size.z * 0.5 + 0.03),
			0.0,
			stencil_col,
			24,
			0.018
		)
	elif not stencil_e.is_empty():
		_add_wall_stencil(
			stencil_e,
			base_pos + Vector3(single_size.x * 0.5 + 0.03, lbl_y, 0.0),
			PI * 0.5,
			stencil_col,
			24,
			0.018
		)


func _add_chain_link_fence(fence_name: String, base_pos: Vector3, length_x: float) -> void:
	var fence_mat: Material = _chain_link_mat if _chain_link_mat != null else _mat("steel_dark")
	_add_solid_box(
		_nav_region,
		fence_name,
		base_pos + Vector3(0.0, 1.40, 0.0),
		Vector3(length_x, 2.8, 0.16),
		fence_mat,
		false
	)
	var post_count: int = maxi(2, int(round(length_x / 2.6)))
	for pi: int in post_count + 1:
		var px: float = (base_pos.x - length_x * 0.5) + (length_x * float(pi) / float(post_count))
		_add_visual_box(_world_props, "%s_Post_%d" % [fence_name, pi], Vector3(px, 1.48, base_pos.z), Vector3(0.10, 2.96, 0.10), _mat("steel_dark"))
	_add_visual_box(_world_props, fence_name + "_TopRail", Vector3(base_pos.x, 2.78, base_pos.z), Vector3(length_x, 0.08, 0.12), _mat("steel_dark"))
	_add_visual_box(_world_props, fence_name + "_BarbedStrip", Vector3(base_pos.x, 3.00, base_pos.z), Vector3(length_x, 0.14, 0.16), _mat("barrier"))


func _add_streetlamp(
	lamp_name: String,
	base_pos: Vector3,
	arm_offset: Vector3,
	light_col: Color,
	energy: float,
	cast_shadows: bool,
	is_sodium: bool = false,
	spot_range_val: float = 17.5,
	omni_energy_val: float = 4.4,
	omni_range_val: float = 14.0
) -> SpotLight3D:
	_add_visual_box(_world_props, lamp_name + "_Pole", base_pos + Vector3(0.0, 3.0, 0.0), Vector3(0.15, 6.0, 0.15), _mat("steel_dark"))
	_add_visual_box(
		_world_props,
		lamp_name + "_Arm",
		base_pos + Vector3(arm_offset.x * 0.5, 5.92, arm_offset.z * 0.5),
		Vector3(absf(arm_offset.x) + 0.22, 0.12, absf(arm_offset.z) + 0.18),
		_mat("steel_dark")
	)
	var head_pos: Vector3 = base_pos + Vector3(arm_offset.x, 5.82, arm_offset.z)
	var bulb_mat: Material = _mat("sodium_glow") if is_sodium else _mat("cool_glow")
	_add_visual_box(_world_props, lamp_name + "_Hood", head_pos + Vector3(0.0, 0.08, 0.0), Vector3(0.46, 0.08, 0.34), _mat("steel_dark"))
	_add_visual_box(_world_props, lamp_name + "_Bulb", head_pos, Vector3(0.40, 0.11, 0.30), bulb_mat)

	var spot: SpotLight3D = SpotLight3D.new()
	spot.name = lamp_name + "_Spot"
	spot.position = head_pos + Vector3(0.0, -0.08, 0.0)
	spot.rotation = Vector3(-1.46, 0.0, 0.0)
	spot.light_color = light_col
	spot.light_energy = energy
	spot.light_volumetric_fog_energy = 2.8
	spot.spot_range = spot_range_val
	spot.spot_angle = 52.0
	spot.shadow_enabled = cast_shadows
	add_child(spot)

	# Radial companion OmniLight3D parented to SpotLight3D so RoomLightSwitch toggles both cleanly
	var pool: OmniLight3D = OmniLight3D.new()
	pool.name = lamp_name + "_RadialPool"
	pool.position = Vector3(0.0, 0.0, -1.1)
	pool.light_color = light_col
	pool.light_energy = omni_energy_val
	pool.light_volumetric_fog_energy = 1.4
	pool.omni_range = omni_range_val
	pool.shadow_enabled = false
	spot.add_child(pool)

	# Soft volumetric halo cone aligned to the spotlight beam (also toggles with SpotLight3D!)
	_attach_spot_volumetric_cone(spot, 0.22, 3.8, 5.7, light_col, 0.28)
	return spot


func _attach_spot_volumetric_cone(
	spot: SpotLight3D,
	top_r: float,
	bot_r: float,
	height: float,
	col: Color,
	intensity: float
) -> void:
	if _cone_shader == null:
		return
	var mesh: CylinderMesh = CylinderMesh.new()
	mesh.top_radius = top_r
	mesh.bottom_radius = bot_r
	mesh.height = height
	mesh.radial_segments = 24
	mesh.cap_top = false
	mesh.cap_bottom = false
	var cmat: ShaderMaterial = ShaderMaterial.new()
	cmat.shader = _cone_shader
	cmat.set_shader_parameter("cone_color", col)
	cmat.set_shader_parameter("intensity", intensity)
	cmat.render_priority = 4

	var mi: MeshInstance3D = MeshInstance3D.new()
	mi.name = "VolumetricCone"
	mi.mesh = mesh
	mi.material_override = cmat
	mi.position = Vector3(0.0, 0.0, -height * 0.5)
	mi.rotation = Vector3(PI * 0.5, 0.0, 0.0)
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	spot.add_child(mi)


func _add_volumetric_cone(
	pos: Vector3,
	top_r: float,
	bot_r: float,
	height: float,
	col: Color,
	intensity: float,
	rot_euler: Vector3
) -> void:
	if _cone_shader == null:
		return
	var mesh: CylinderMesh = CylinderMesh.new()
	mesh.top_radius = top_r
	mesh.bottom_radius = bot_r
	mesh.height = height
	mesh.radial_segments = 24
	mesh.cap_top = false
	mesh.cap_bottom = false
	var cmat: ShaderMaterial = ShaderMaterial.new()
	cmat.shader = _cone_shader
	cmat.set_shader_parameter("cone_color", col)
	cmat.set_shader_parameter("intensity", intensity)
	cmat.render_priority = 4

	var mi: MeshInstance3D = MeshInstance3D.new()
	mi.mesh = mesh
	mi.material_override = cmat
	mi.position = pos
	mi.rotation = rot_euler
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_world_props.add_child(mi)


func _add_burn_barrel(barrel_name: String, base_pos: Vector3) -> void:
	_add_contact_shadow("Shadow_" + barrel_name, Vector2(base_pos.x, base_pos.z), Vector2(0.76, 0.76), 0.0, 0.040)
	_add_solid_box(_nav_region, barrel_name + "_Col", base_pos + Vector3(0.0, 0.45, 0.0), Vector3(0.64, 0.90, 0.64), _mat("drum_charred"), true)
	# Blazing HDR fire core + inner flame plume so AgX bloom wraps each barrel in a fiery halo
	_add_visual_cylinder(_world_props, barrel_name + "_Embers", base_pos + Vector3(0.0, 0.91, 0.0), 0.30, 0.08, _mat("ember_glow"))
	_add_visual_box(_world_props, barrel_name + "_FlameCoreA", base_pos + Vector3(0.0, 1.04, 0.0), Vector3(0.32, 0.28, 0.32), _mat("ember_glow"), Vector3(0.0, 0.45, 0.0))
	_add_visual_box(_world_props, barrel_name + "_FlameCoreB", base_pos + Vector3(0.0, 1.18, 0.0), Vector3(0.18, 0.22, 0.18), _mat("sodium_glow"), Vector3(0.0, 0.95, 0.0))

	var glow: OmniLight3D = OmniLight3D.new()
	glow.name = barrel_name + "_Light"
	glow.position = base_pos + Vector3(0.0, 1.25, 0.0)
	glow.light_color = Color(1.0, 0.44, 0.12, 1.0)
	glow.light_energy = 6.75
	glow.light_volumetric_fog_energy = 2.4
	glow.omni_range = 9.5
	_world_props.add_child(glow)
	_burn_lights.append(glow)

	# Warm rising glowing ember sparks
	var sparks: GPUParticles3D = GPUParticles3D.new()
	sparks.name = barrel_name + "_EmberSparks"
	sparks.position = base_pos + Vector3(0.0, 1.02, 0.0)
	sparks.amount = 24
	sparks.lifetime = 1.35
	var spark_pmat: ParticleProcessMaterial = ParticleProcessMaterial.new()
	spark_pmat.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_SPHERE
	spark_pmat.emission_sphere_radius = 0.22
	spark_pmat.direction = Vector3(0.14, 1.0, 0.08)
	spark_pmat.spread = 24.0
	spark_pmat.initial_velocity_min = 0.95
	spark_pmat.initial_velocity_max = 2.10
	spark_pmat.gravity = Vector3(0.0, -0.35, 0.0)
	spark_pmat.scale_min = 0.65
	spark_pmat.scale_max = 1.25
	sparks.process_material = spark_pmat
	var spark_mesh: BoxMesh = BoxMesh.new()
	spark_mesh.size = Vector3(0.045, 0.045, 0.045)
	spark_mesh.material = _mat("ember_glow")
	sparks.draw_pass_1 = spark_mesh
	sparks.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_world_props.add_child(sparks)

	var smoke: GPUParticles3D = GPUParticles3D.new()
	smoke.name = barrel_name + "_Smoke"
	smoke.position = base_pos + Vector3(0.0, 1.08, 0.0)
	smoke.amount = 18
	smoke.lifetime = 2.2
	var pmat: ParticleProcessMaterial = ParticleProcessMaterial.new()
	pmat.direction = Vector3(0.12, 1.0, 0.06)
	pmat.spread = 18.0
	pmat.initial_velocity_min = 0.55
	pmat.initial_velocity_max = 1.10
	pmat.gravity = Vector3(0.0, 0.15, 0.0)
	pmat.scale_min = 0.18
	pmat.scale_max = 0.48
	smoke.process_material = pmat

	var sp: SphereMesh = SphereMesh.new()
	sp.radius = 0.22
	sp.height = 0.44
	var smat: StandardMaterial3D = StandardMaterial3D.new()
	smat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	smat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	smat.albedo_color = Color(0.18, 0.17, 0.16, 0.28)
	sp.material = smat
	smoke.draw_pass_1 = sp
	smoke.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_world_props.add_child(smoke)


func _add_contact_shadow(
	shadow_name: String,
	pos_xz: Vector2,
	footprint_xz: Vector2,
	rot_y: float = 0.0,
	y_height: float = 0.015
) -> void:
	var outer_pm: PlaneMesh = PlaneMesh.new()
	outer_pm.size = Vector2(footprint_xz.x + 0.72, footprint_xz.y + 0.72)
	var outer_mi: MeshInstance3D = MeshInstance3D.new()
	outer_mi.name = shadow_name + "_Penumbra"
	outer_mi.mesh = outer_pm
	outer_mi.material_override = _mat("contact_shadow_edge")
	outer_mi.position = Vector3(pos_xz.x, y_height, pos_xz.y)
	outer_mi.rotation = Vector3(0.0, rot_y, 0.0)
	outer_mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_world_props.add_child(outer_mi)

	var core_pm: PlaneMesh = PlaneMesh.new()
	core_pm.size = Vector2(footprint_xz.x + 0.24, footprint_xz.y + 0.24)
	var core_mi: MeshInstance3D = MeshInstance3D.new()
	core_mi.name = shadow_name + "_Core"
	core_mi.mesh = core_pm
	core_mi.material_override = _mat("contact_shadow_core")
	core_mi.position = Vector3(pos_xz.x, y_height + 0.002, pos_xz.y)
	core_mi.rotation = Vector3(0.0, rot_y, 0.0)
	core_mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_world_props.add_child(core_mi)


func _add_wet_puddle_decal(puddle_name: String, pos: Vector3, sz: Vector2, tint: Color) -> void:
	if _puddle_shader == null:
		return
	var pm: PlaneMesh = PlaneMesh.new()
	pm.size = sz
	var smat: ShaderMaterial = ShaderMaterial.new()
	smat.shader = _puddle_shader
	smat.set_shader_parameter("puddle_tint", tint)
	smat.set_shader_parameter("ripple_strength", 0.18)

	var mi: MeshInstance3D = MeshInstance3D.new()
	mi.name = puddle_name
	mi.mesh = pm
	mi.material_override = smat
	mi.position = pos
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_world_props.add_child(mi)


func _add_keep_clear_pad(pos: Vector3, sz: Vector2) -> void:
	var stripe_path: String = "res://assets/textures/decals/road-lines/stripes-color.jpg"
	var smat: StandardMaterial3D = StandardMaterial3D.new()
	if ResourceLoader.exists(stripe_path):
		smat.albedo_texture = load(stripe_path) as Texture2D
	smat.albedo_color = Color(0.95, 0.76, 0.22, 0.78)
	smat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	smat.roughness = 0.78
	_add_visual_box(_world_props, "KeepClearPad", pos, Vector3(sz.x, 0.016, sz.y), smat)


func _add_visual_box(
	parent_node: Node,
	mesh_name: String,
	pos: Vector3,
	sz: Vector3,
	mat: Material,
	rot_euler: Vector3 = Vector3.ZERO
) -> MeshInstance3D:
	var mi: MeshInstance3D = MeshInstance3D.new()
	mi.name = mesh_name
	var bm: BoxMesh = BoxMesh.new()
	bm.size = sz
	mi.mesh = bm
	mi.material_override = mat
	mi.position = pos
	mi.rotation = rot_euler
	parent_node.add_child(mi)
	return mi


func _add_visual_cylinder(
	parent_node: Node,
	mesh_name: String,
	pos: Vector3,
	radius: float,
	height: float,
	mat: Material,
	rot_euler: Vector3 = Vector3.ZERO
) -> MeshInstance3D:
	var mi: MeshInstance3D = MeshInstance3D.new()
	mi.name = mesh_name
	var cm: CylinderMesh = CylinderMesh.new()
	cm.top_radius = radius
	cm.bottom_radius = radius
	cm.height = height
	cm.radial_segments = 14
	mi.mesh = cm
	mi.material_override = mat
	mi.position = pos
	mi.rotation = rot_euler
	parent_node.add_child(mi)
	return mi


func _add_floor_stencil(text: String, pos: Vector3, col: Color, fsize: int = 24, px_size: float = 0.018) -> void:
	var l: Label3D = Label3D.new()
	l.text = text
	l.position = pos
	l.rotation = Vector3(-PI * 0.5, 0.0, 0.0)
	l.font_size = fsize
	l.outline_size = 0
	l.modulate = col
	l.pixel_size = px_size
	_world_props.add_child(l)


func _add_wall_stencil(text: String, pos: Vector3, yaw: float, col: Color, fsize: int = 24, px_size: float = 0.018) -> void:
	var l: Label3D = Label3D.new()
	l.text = text
	l.position = pos
	l.rotation = Vector3(0.0, yaw, 0.0)
	l.font_size = fsize
	l.outline_size = 0
	l.modulate = col
	l.pixel_size = px_size
	_world_props.add_child(l)


func _instance_cluster(scene_path: String, pos: Vector3, yaw: float, parent_node: Node) -> Node3D:
	if not ResourceLoader.exists(scene_path):
		return null
	var ps: PackedScene = load(scene_path) as PackedScene
	if ps == null:
		return null
	var inst: Node3D = ps.instantiate() as Node3D
	inst.position = pos
	inst.rotation.y = yaw
	parent_node.add_child(inst)
	return inst
