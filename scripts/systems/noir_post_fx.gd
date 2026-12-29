class_name NoirPostFx
extends MeshInstance3D

## Proper Godot 4.8 2-Pass Port of No Trace 1's Noir Ink + Chunky Retro 3D pipeline:
## - Pass 1 (this MeshInstance3D, render_priority = -128): Opaque depth-silhouette dark
##   ink outlines only — NEVER reads hint_screen_texture or normal_tex, so 100% of
##   transparent elements (vision cones, volumetric cones, puddles, rain ripples,
##   Ghost ring, stencils) render cleanly on top without CAD wireframe creases.
## - Native 3D viewport low-res scaling (`scaling_3d_scale`) fuses PBR speculars, HDR
##   bloom halos, rain, and feathered vision cones into cohesive retro pixels while
##   MinimalHud (layer = 2) stays crisp native 1080p.
## - Pass 2 (CanvasLayer layer = 0, strictly below MinimalHud layer = 2): Pixelation,
##   4x4 Bayer dithering, Prussian-teal split toning, grain, vignette, and Sin City over
##   the COMPLETE opaque + transparent 3D frame.

signal mode_changed(label: String)

enum VisualMode {
	RETRO,
	CLEAN_INK,
}

const MODE_CONFIGS: Dictionary = {
	VisualMode.RETRO: {
		"label": "RETRO",
		"pixel_size": 2.6,
		"normal_edge": 0.0,
		"depth_edge": 0.42,
		"dither": 0.55,
		"render_scale": 0.44,
	},
	VisualMode.CLEAN_INK: {
		"label": "CLEAN INK",
		"pixel_size": 1.0,
		"normal_edge": 0.0,
		"depth_edge": 0.46,
		"dither": 0.16,
		"render_scale": 1.0,
	},
}

var current_mode: VisualMode = VisualMode.RETRO
var _outline_mat: ShaderMaterial = null
var _grade_layer: CanvasLayer = null
var _grade_mat: ShaderMaterial = null


func _ready() -> void:
	# --- Pass 1: Opaque-only ink outline quad (render_priority = -128) ---
	var quad: QuadMesh = QuadMesh.new()
	quad.size = Vector2(2.0, 2.0)
	quad.flip_faces = true
	mesh = quad
	extra_cull_margin = 16384.0
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

	var outline_shader: Shader = load("res://assets/shaders/noir_outlines.gdshader") as Shader
	if outline_shader != null:
		_outline_mat = ShaderMaterial.new()
		_outline_mat.shader = outline_shader
		_outline_mat.render_priority = -128
		material_override = _outline_mat

	# --- Pass 2: Fullscreen 2D grade + pixelation (below MinimalHud layer 2) ---
	_grade_layer = CanvasLayer.new()
	_grade_layer.name = "NoirGradeLayer"
	_grade_layer.layer = 0
	add_child(_grade_layer)

	var grade_shader: Shader = load("res://assets/shaders/noir_grade_2d.gdshader") as Shader
	if grade_shader != null:
		_grade_mat = ShaderMaterial.new()
		_grade_mat.shader = grade_shader
		var rect: ColorRect = ColorRect.new()
		rect.set_anchors_preset(Control.PRESET_FULL_RECT)
		rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
		rect.material = _grade_mat
		_grade_layer.add_child(rect)

	set_mode(current_mode)
	_apply_agx_environment()


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("toggle_visual_style"):
		toggle_mode()


func set_mode(mode: VisualMode) -> void:
	current_mode = mode
	var cfg: Dictionary = MODE_CONFIGS[mode]
	var pixel_size: float = float(cfg["pixel_size"])
	var render_scale: float = float(cfg["render_scale"])
	var vp: Viewport = get_viewport()
	if vp != null:
		vp.scaling_3d_mode = Viewport.SCALING_3D_MODE_BILINEAR
		vp.scaling_3d_scale = render_scale
	if _outline_mat != null:
		var outline_pixel_size: float = maxf(1.0, pixel_size * render_scale)
		_outline_mat.set_shader_parameter("u_pixel_size", outline_pixel_size)
		_outline_mat.set_shader_parameter("u_normal_edge_strength", float(cfg["normal_edge"]))
		_outline_mat.set_shader_parameter("u_depth_edge_strength", float(cfg["depth_edge"]))
	if _grade_mat != null:
		_grade_mat.set_shader_parameter("u_pixel_size", pixel_size)
		_grade_mat.set_shader_parameter("u_retro_dither", float(cfg["dither"]))
	mode_changed.emit(str(cfg["label"]))


func toggle_mode() -> String:
	var next: VisualMode = VisualMode.CLEAN_INK if current_mode == VisualMode.RETRO else VisualMode.RETRO
	set_mode(next)
	return get_mode_label()


func get_mode_label() -> String:
	return str(MODE_CONFIGS[current_mode]["label"])


func set_sin_city(amount: float) -> void:
	if _grade_mat != null:
		_grade_mat.set_shader_parameter("u_impact_sin_city", clampf(amount, 0.0, 1.0))


func _apply_agx_environment() -> void:
	var cur: Node = get_tree().current_scene
	if cur == null:
		return
	var we: WorldEnvironment = cur.get_node_or_null("WorldEnvironment") as WorldEnvironment
	if we == null or we.environment == null:
		return
	var env: Environment = we.environment
	env.tonemap_mode = Environment.TONE_MAPPER_AGX
	env.glow_enabled = true
	env.glow_normalized = true
	env.glow_blend_mode = Environment.GLOW_BLEND_MODE_SCREEN
	env.glow_hdr_threshold = 0.84
	env.glow_hdr_scale = 1.55
	env.glow_intensity = 0.82
	env.glow_bloom = 0.40
	env.set_glow_level(1, 0.45)
	env.set_glow_level(2, 0.85)
	env.set_glow_level(3, 1.0)
	env.set_glow_level(4, 0.78)
	env.set_glow_level(5, 0.40)
	env.ssao_enabled = true
	env.ssao_radius = 1.1
	env.ssao_intensity = 1.65
	env.ssao_power = 1.8
