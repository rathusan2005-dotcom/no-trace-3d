class_name DioramaDressPass
extends Node3D

## Mission 4 / NB3 diorama visual dress-up layer applied cleanly over the verified greybox:
## - Night HDRI sky reflection (glossy puddles & metal grating reflect cool slate tones)
## - Chain-link razor-wire perimeter fences + striped gate barrier arm + guard booth glow
## - Matte-black ink-cap tops on cutaway walls
## - 3 streetlamp poles with soft additive volumetric cones
## - Animated rain-ripple puddles + slanted noir rain curtain + looping rain audio
## - Stenciled asphalt & container markings (KEEP CLEAR, BERTH 04, SECURE, OIS-04)
## - 4-Rule Density Pass cluster prefabs (1F + 2F cutaway-linked container)

@export var player_path: NodePath

var _floor2_props: Node3D
var _player: Node3D


func _ready() -> void:
	_player = get_node_or_null(player_path) as Node3D

	_setup_sky_reflections()
	_dress_perimeter_and_gate()
	_add_cutaway_ink_caps()
	_add_streetlamps_and_cones()
	_add_rain_puddles_and_weather()
	_add_stenciled_markings()
	_place_density_clusters()


func _process(_delta: float) -> void:
	if _player == null or _floor2_props == null:
		return
	var p: Vector3 = _player.global_position
	var under_2f: bool = (
		absf(p.x - 6.8) <= 7.2
		and absf(p.y - 0.9) <= 1.6
		and absf(p.z - (-4.0)) <= 5.8
	)
	_floor2_props.visible = not under_2f


func _setup_sky_reflections() -> void:
	var we: WorldEnvironment = get_node_or_null("../WorldEnvironment") as WorldEnvironment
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


func _dress_perimeter_and_gate() -> void:
	var cl_shader: Shader = load("res://assets/shaders/chain_link.gdshader") as Shader
	var cl_color: String = "res://assets/textures/chain-link/color.jpg"
	var cl_alpha: String = "res://assets/textures/chain-link/opacity.png"
	if cl_shader != null and ResourceLoader.exists(cl_color) and ResourceLoader.exists(cl_alpha):
		var mat: ShaderMaterial = ShaderMaterial.new()
		mat.shader = cl_shader
		mat.set_shader_parameter("albedo_tex", load(cl_color) as Texture2D)
		mat.set_shader_parameter("opacity_tex", load(cl_alpha) as Texture2D)
		mat.set_shader_parameter("tint", Color(0.56, 0.66, 0.76, 1.0))
		mat.set_shader_parameter("uv_scale", Vector2(2.2, 1.3))
		for fence_name: String in ["GateFence_SW", "GateFence_SE"]:
			var f: CSGBox3D = get_node_or_null("../NavigationRegion3D/" + fence_name) as CSGBox3D
			if f != null:
				f.material = mat
				# Steel fence posts every 2.8m + top rail + barbed wire strip
				var posts: int = maxi(2, int(f.size.x / 2.8))
				for pi: int in posts + 1:
					var px: float = (f.position.x - f.size.x * 0.5) + (f.size.x * float(pi) / float(posts))
					_add_box(Vector3(px, 1.45, f.position.z), Vector3(0.11, 2.9, 0.11), Color(0.20, 0.24, 0.28, 1.0), 0.75, 0.45)
				_add_box(Vector3(f.position.x, 2.74, f.position.z), Vector3(f.size.x, 0.08, 0.14), Color(0.26, 0.30, 0.36, 1.0), 0.75, 0.40)
				_add_box(Vector3(f.position.x, 2.96, f.position.z), Vector3(f.size.x, 0.10, 0.10), Color(0.46, 0.54, 0.62, 1.0), 0.78, 0.35)

	# Striped gate barrier arm next to GuardBooth
	var arm_base: Vector3 = Vector3(3.0, 1.15, 8.95)
	_add_box(arm_base, Vector3(0.26, 1.15, 0.26), Color(0.92, 0.68, 0.16, 1.0), 0.2, 0.55)
	for i: int in 6:
		var stripe_col: Color = Color(0.95, 0.76, 0.18, 1.0) if i % 2 == 0 else Color(0.10, 0.11, 0.13, 1.0)
		_add_box(Vector3(2.4 - float(i) * 0.82, 1.24, 8.95), Vector3(0.80, 0.10, 0.09), stripe_col, 0.2, 0.55)

	# Guard booth glowing window strip
	var win_mat: StandardMaterial3D = StandardMaterial3D.new()
	win_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	win_mat.albedo_color = Color(1.0, 0.78, 0.42, 0.92)
	var win: MeshInstance3D = _add_box_mat(Vector3(4.2, 1.65, 9.22), Vector3(1.5, 0.68, 0.05), win_mat)
	win.name = "BoothWindowGlow"


func _add_cutaway_ink_caps() -> void:
	var cap_mat: StandardMaterial3D = StandardMaterial3D.new()
	cap_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	cap_mat.albedo_color = Color(0.025, 0.030, 0.038, 1.0)

	for wname: String in [
		"Breaker_WallNorth", "Breaker_WallWest", "Breaker_WallSouthLeft",
		"Breaker_WallEastTop", "Breaker_WallEastBot",
	]:
		var w: CSGBox3D = get_node_or_null("../NavigationRegion3D/" + wname) as CSGBox3D
		if w != null:
			_add_box_mat(
				w.position + Vector3(0.0, w.size.y * 0.5 + 0.03, 0.0),
				Vector3(w.size.x + 0.06, 0.06, w.size.z + 0.06),
				cap_mat
			)

	_floor2_props = Node3D.new()
	_floor2_props.name = "Floor2Props"
	add_child(_floor2_props)

	for wname2: String in ["SecWall_North", "SecWall_West", "SecWall_East", "SecPartition"]:
		var w2: CSGBox3D = get_node_or_null("../NavigationRegion3D/" + wname2) as CSGBox3D
		if w2 != null:
			var cap: MeshInstance3D = _add_box_mat(
				w2.position + Vector3(0.0, w2.size.y * 0.5 + 0.03, 0.0),
				Vector3(w2.size.x + 0.06, 0.06, w2.size.z + 0.06),
				cap_mat
			)
			cap.reparent(_floor2_props)


func _add_streetlamps_and_cones() -> void:
	var cone_shader: Shader = load("res://assets/shaders/volumetric_cone.gdshader") as Shader
	var pole_mat: StandardMaterial3D = StandardMaterial3D.new()
	pole_mat.albedo_color = Color(0.12, 0.14, 0.17, 1.0)
	pole_mat.metallic = 0.72
	pole_mat.roughness = 0.45

	var bulb_mat: StandardMaterial3D = StandardMaterial3D.new()
	bulb_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	bulb_mat.albedo_color = Color(3.2, 2.7, 1.65, 1.0)

	for lp: Array in [
		[Vector3(-2.6, 0.0, 8.2), Color(1.0, 0.58, 0.22, 1.0)],
		[Vector3(-5.8, 0.0, 1.8), Color(1.0, 0.56, 0.20, 1.0)],
		[Vector3(10.8, 0.0, 5.4), Color(0.76, 0.92, 1.0, 1.0)],
	]:
		var base: Vector3 = lp[0]
		var col: Color = lp[1]
		_add_box_mat(base + Vector3(0.0, 2.9, 0.0), Vector3(0.14, 5.8, 0.14), pole_mat)
		_add_box_mat(base + Vector3(0.55, 5.75, 0.0), Vector3(1.2, 0.12, 0.18), pole_mat)
		_add_box_mat(base + Vector3(1.05, 5.66, 0.0), Vector3(0.36, 0.10, 0.28), bulb_mat)

		if cone_shader != null:
			var cone_mesh: CylinderMesh = CylinderMesh.new()
			cone_mesh.top_radius = 0.20
			cone_mesh.bottom_radius = 3.5
			cone_mesh.height = 5.6
			cone_mesh.radial_segments = 24
			cone_mesh.cap_top = false
			cone_mesh.cap_bottom = false
			var cmat: ShaderMaterial = ShaderMaterial.new()
			cmat.shader = cone_shader
			cmat.set_shader_parameter("cone_color", col)
			cmat.set_shader_parameter("intensity", 0.22)
			cmat.render_priority = 4
			var ci: MeshInstance3D = MeshInstance3D.new()
			ci.mesh = cone_mesh
			ci.material_override = cmat
			ci.position = base + Vector3(1.05, 2.84, 0.0)
			ci.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			add_child(ci)

	# Cool white security spotlight on East Stairs lamp pole (matches NT1 warm x cool contrast)
	var cool_spot: SpotLight3D = SpotLight3D.new()
	cool_spot.position = Vector3(11.85, 5.6, 5.4)
	cool_spot.rotation = Vector3(-1.35, 0.35, 0.0)
	cool_spot.light_color = Color(0.76, 0.90, 1.0, 1.0)
	cool_spot.light_energy = 11.0
	cool_spot.spot_range = 16.0
	cool_spot.spot_angle = 46.0
	add_child(cool_spot)


func _add_rain_puddles_and_weather() -> void:
	var puddle_shader: Shader = load("res://assets/shaders/wet_puddle.gdshader") as Shader
	if puddle_shader != null:
		for pd: Array in [
			[Vector3(-0.6, 0.025, 6.2), Vector2(4.2, 2.6)],
			[Vector3(6.2, 0.025, 6.0), Vector2(3.6, 2.2)],
			[Vector3(-8.2, 0.025, 5.8), Vector2(2.8, 2.0)],
		]:
			var pos: Vector3 = pd[0]
			var sz: Vector2 = pd[1]
			var pm: PlaneMesh = PlaneMesh.new()
			pm.size = sz
			var mat: ShaderMaterial = ShaderMaterial.new()
			mat.shader = puddle_shader
			var mi: MeshInstance3D = MeshInstance3D.new()
			mi.mesh = pm
			mi.material_override = mat
			mi.position = pos
			mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			add_child(mi)

	# Expanding circular raindrop ripple rings across wet exterior asphalt (NT1 atmosphere!)
	var ripples: RainRipples = RainRipples.new()
	ripples.name = "RainRipples"
	add_child(ripples)

	# Slanted noir rain streaks
	var rain: GPUParticles3D = GPUParticles3D.new()
	rain.name = "NoirRain"
	rain.position = Vector3(0.0, 12.0, 0.0)
	rain.amount = 260
	rain.lifetime = 0.85
	rain.preprocess = 0.5
	var pmat: ParticleProcessMaterial = ParticleProcessMaterial.new()
	pmat.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
	pmat.emission_box_extents = Vector3(18.0, 1.0, 14.0)
	pmat.direction = Vector3(0.14, -1.0, 0.08)
	pmat.spread = 3.0
	pmat.initial_velocity_min = 18.0
	pmat.initial_velocity_max = 22.0
	pmat.gravity = Vector3.ZERO
	rain.process_material = pmat

	var streak: BoxMesh = BoxMesh.new()
	streak.size = Vector3(0.02, 0.65, 0.02)
	var smat: StandardMaterial3D = StandardMaterial3D.new()
	smat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	smat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	smat.albedo_color = Color(0.62, 0.78, 0.92, 0.22)
	streak.material = smat
	rain.draw_pass_1 = streak
	rain.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(rain)

	# Quiet ambient rain audio loop (independent of BGM stem)
	var rain_path: String = "res://assets/audio/rain_loop.mp3"
	if ResourceLoader.exists(rain_path):
		var ap: AudioStreamPlayer = AudioStreamPlayer.new()
		ap.stream = load(rain_path) as AudioStream
		ap.volume_db = -18.0
		ap.autoplay = true
		add_child(ap)


func _add_stenciled_markings() -> void:
	_add_floor_stencil("KEEP CLEAR", Vector3(-1.4, 0.03, 7.6), Color(0.95, 0.74, 0.18, 0.78), 38)
	_add_floor_stencil("BERTH 04", Vector3(2.8, 0.03, 1.6), Color(0.95, 0.76, 0.22, 0.72), 46)
	_add_floor_stencil("SECURE", Vector3(6.8, 0.03, 6.9), Color(0.95, 0.74, 0.18, 0.68), 34)

	# Crisp camera-facing OIS-04 / BERTH 04 / SECURE container stencils
	_add_wall_stencil("OIS-04", Vector3(-4.2, 1.55, 5.03), 0.0, Color(0.92, 0.96, 1.0, 0.90))
	_add_wall_stencil("OIS-04", Vector3(-1.47, 1.55, 3.8), PI * 0.5, Color(0.92, 0.96, 1.0, 0.88))
	_add_wall_stencil("OIS-04", Vector3(5.4, 1.55, 4.23), 0.0, Color(0.96, 0.92, 0.86, 0.88))
	_add_wall_stencil("SECURE", Vector3(8.03, 1.55, 3.0), PI * 0.5, Color(0.96, 0.92, 0.86, 0.86))
	_add_wall_stencil("BERTH 04", Vector3(2.63, 1.55, -0.4), PI * 0.5, Color(0.92, 0.96, 1.0, 0.88))

	# Hazard stripe pad under container yard bay
	var stripe_path: String = "res://assets/textures/decals/road-lines/stripes-color.jpg"
	if ResourceLoader.exists(stripe_path):
		var smat: StandardMaterial3D = StandardMaterial3D.new()
		smat.albedo_texture = load(stripe_path) as Texture2D
		smat.albedo_color = Color(0.92, 0.76, 0.28, 0.72)
		smat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		smat.roughness = 0.72
		_add_box_mat(Vector3(10.0, 0.02, 2.2), Vector3(2.2, 0.02, 2.8), smat)


func _place_density_clusters() -> void:
	var office_ps: PackedScene = load("res://scenes/clusters/office_pod.tscn") as PackedScene
	var guard_ps: PackedScene = load("res://scenes/clusters/guard_desk.tscn") as PackedScene
	var cargo_ps: PackedScene = load("res://scenes/clusters/cargo_pallet_corner.tscn") as PackedScene
	var conduit_ps: PackedScene = load("res://scenes/clusters/wall_conduit_strip.tscn") as PackedScene

	# 1F yard & breaker room workspace clusters (4-Rule Density Pass)
	if cargo_ps != null:
		_instance_at(cargo_ps, Vector3(-9.6, 0.0, 6.2), 0.25, self)
		_instance_at(cargo_ps, Vector3(9.4, 0.0, -0.8), -0.4, self)
		_instance_at(cargo_ps, Vector3(-13.2, 0.0, 1.2), 1.57, self)
	if conduit_ps != null:
		_instance_at(conduit_ps, Vector3(-7.0, 1.2, -6.28), 0.0, self)
		_instance_at(conduit_ps, Vector3(-10.76, 1.2, -3.2), PI * 0.5, self)
	if guard_ps != null:
		_instance_at(guard_ps, Vector3(-5.8, 0.0, -5.6), 0.0, self)

	# 2F Security Office clusters (parented to Floor2Props so cutaway hides them cleanly!)
	if office_ps != null:
		_instance_at(office_ps, Vector3(3.4, 3.6, -5.4), 0.15, _floor2_props)
	if guard_ps != null:
		_instance_at(guard_ps, Vector3(7.4, 3.6, -7.8), 0.0, _floor2_props)
	if conduit_ps != null:
		_instance_at(conduit_ps, Vector3(6.2, 4.8, -8.38), 0.0, _floor2_props)


func _instance_at(ps: PackedScene, pos: Vector3, yaw: float, parent_node: Node) -> Node3D:
	var inst: Node3D = ps.instantiate() as Node3D
	inst.position = pos
	inst.rotation.y = yaw
	parent_node.add_child(inst)
	return inst


func _add_floor_stencil(text: String, pos: Vector3, col: Color, size: int) -> void:
	var l: Label3D = Label3D.new()
	l.text = text
	l.position = pos
	l.rotation = Vector3(-PI * 0.5, 0.0, 0.0)
	l.font_size = size
	l.outline_size = 0
	l.modulate = col
	l.pixel_size = 0.025
	add_child(l)


func _add_wall_stencil(text: String, pos: Vector3, yaw: float, col: Color) -> void:
	var l: Label3D = Label3D.new()
	l.text = text
	l.position = pos
	l.rotation = Vector3(0.0, yaw, 0.0)
	l.font_size = 42
	l.outline_size = 0
	l.modulate = col
	l.pixel_size = 0.022
	add_child(l)


func _add_box(pos: Vector3, sz: Vector3, col: Color, metallic: float, rough: float) -> MeshInstance3D:
	var mat: StandardMaterial3D = StandardMaterial3D.new()
	mat.albedo_color = col
	mat.metallic = metallic
	mat.roughness = rough
	return _add_box_mat(pos, sz, mat)


func _add_box_mat(pos: Vector3, sz: Vector3, mat: Material) -> MeshInstance3D:
	var mi: MeshInstance3D = MeshInstance3D.new()
	var bm: BoxMesh = BoxMesh.new()
	bm.size = sz
	mi.mesh = bm
	mi.material_override = mat
	mi.position = pos
	add_child(mi)
	return mi
