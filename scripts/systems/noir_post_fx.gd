class_name NoirPostFx
extends MeshInstance3D

## Proper Godot 4.8 2-Pass Port of No Trace 1's Noir Ink + Chunky Retro 3D pipeline:
## - Pass 1 (this MeshInstance3D, render_priority = -128): Opaque depth+normal ink
##   outlines only — NEVER reads hint_screen_texture, so 100% of transparent elements
##   (vision cones, volumetric cones, puddles, rain ripples, Ghost ring, stencils) render!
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
		"pixel_size": 2.85,
		"normal_edge": 0.18,
		"depth_edge": 0.66,
		"dither": 0.58,
	},
	VisualMode.CLEAN_INK: {
		"label": "CLEAN INK",
		"pixel_size": 1.0,
		"normal_edge": 0.20,
		"depth_edge": 0.66,
		"dither": 0.18,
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
	if _outline_mat != null:
		_outline_mat.set_shader_parameter("u_pixel_size", float(cfg["pixel_size"]))
		_outline_mat.set_shader_parameter("u_normal_edge_strength", float(cfg["normal_edge"]))
		_outline_mat.set_shader_parameter("u_depth_edge_strength", float(cfg["depth_edge"]))
	if _grade_mat != null:
		_grade_mat.set_shader_parameter("u_pixel_size", float(cfg["pixel_size"]))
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
	we.environment.tonemap_mode = Environment.TONE_MAPPER_AGX
	we.environment.glow_enabled = true
	we.environment.glow_hdr_threshold = 0.92
	we.environment.glow_intensity = 0.42
	we.environment.glow_bloom = 0.15
