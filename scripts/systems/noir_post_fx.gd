class_name NoirPostFx
extends MeshInstance3D

## Fullscreen Godot 4.8 port of No Trace 1's Noir Ink + Chunky Retro 3D pipeline.
## Lives as a child of Camera3D so 3D renders with ink outlines, pixelation, Bayer
## dithering, and Prussian-teal shadow grading while CanvasLayer HUD stays native 1080p.

signal mode_changed(label: String)

enum VisualMode {
	RETRO,
	CLEAN_INK,
}

const MODE_CONFIGS: Dictionary = {
	VisualMode.RETRO: {
		"label": "RETRO",
		"pixel_size": 2.6,
		"normal_edge": 0.16,
		"depth_edge": 0.58,
		"dither": 0.50,
	},
	VisualMode.CLEAN_INK: {
		"label": "CLEAN INK",
		"pixel_size": 1.0,
		"normal_edge": 0.20,
		"depth_edge": 0.62,
		"dither": 0.18,
	},
}

var current_mode: VisualMode = VisualMode.RETRO
var _mat: ShaderMaterial = null


func _ready() -> void:
	var quad: QuadMesh = QuadMesh.new()
	quad.size = Vector2(2.0, 2.0)
	quad.flip_faces = true
	mesh = quad
	extra_cull_margin = 16384.0
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

	var shader: Shader = load("res://assets/shaders/noir_post_fx.gdshader") as Shader
	if shader != null:
		_mat = ShaderMaterial.new()
		_mat.shader = shader
		material_override = _mat
		set_mode(current_mode)

	_apply_agx_environment()


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("toggle_visual_style"):
		toggle_mode()


func set_mode(mode: VisualMode) -> void:
	current_mode = mode
	if _mat == null:
		return
	var cfg: Dictionary = MODE_CONFIGS[mode]
	_mat.set_shader_parameter("u_pixel_size", float(cfg["pixel_size"]))
	_mat.set_shader_parameter("u_normal_edge_strength", float(cfg["normal_edge"]))
	_mat.set_shader_parameter("u_depth_edge_strength", float(cfg["depth_edge"]))
	_mat.set_shader_parameter("u_retro_dither", float(cfg["dither"]))
	mode_changed.emit(str(cfg["label"]))


func toggle_mode() -> String:
	var next: VisualMode = VisualMode.CLEAN_INK if current_mode == VisualMode.RETRO else VisualMode.RETRO
	set_mode(next)
	return get_mode_label()


func get_mode_label() -> String:
	return str(MODE_CONFIGS[current_mode]["label"])


func set_sin_city(amount: float) -> void:
	if _mat != null:
		_mat.set_shader_parameter("u_impact_sin_city", clampf(amount, 0.0, 1.0))


func _apply_agx_environment() -> void:
	var we: WorldEnvironment = get_tree().current_scene.get_node_or_null("WorldEnvironment") as WorldEnvironment
	if we == null or we.environment == null:
		return
	we.environment.tonemap_mode = Environment.TONE_MAPPER_AGX
	we.environment.glow_enabled = true
	we.environment.glow_hdr_threshold = 0.92
	we.environment.glow_intensity = 0.42
	we.environment.glow_bloom = 0.15
