class_name MinimalHud
extends CanvasLayer

## Tier 1 playtest HUD: rating, objective, disguise badge, dynamic context prompt,
## HP / lures / trap counters, Focus bar, Aim Lock badge, and clean End Overlay.

@export var player_path: NodePath

var _rating_label: Label
var _objective_label: Label
var _disguise_label: Label
var _context_label: Label
var _toast_label: Label
var _kit_label: Label
var _weapon_label: Label
var _lock_label: Label
var _focus_bar: ProgressBar
var _sin_city_rect: ColorRect
var _sin_city_mat: ShaderMaterial
var _end_panel: PanelContainer
var _end_title: Label
var _end_details: Label


func _ready() -> void:
	_build_ui()
	if not player_path.is_empty():
		var player: PlayerController = get_node_or_null(player_path) as PlayerController
		if player != null:
			player.hud_updated.connect(_on_hud_updated)


func _build_ui() -> void:
	# Fullscreen Sin City kill impact post-FX overlay behind HUD text
	var fx_shader: Shader = load("res://assets/shaders/sin_city_impact.gdshader") as Shader
	if fx_shader != null:
		_sin_city_mat = ShaderMaterial.new()
		_sin_city_mat.shader = fx_shader
		_sin_city_mat.set_shader_parameter("intensity", 0.0)
		_sin_city_rect = ColorRect.new()
		_sin_city_rect.set_anchors_preset(Control.PRESET_FULL_RECT)
		_sin_city_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_sin_city_rect.material = _sin_city_mat
		add_child(_sin_city_rect)

	var top_left: VBoxContainer = VBoxContainer.new()
	top_left.position = Vector2(24, 18)
	add_child(top_left)

	var title: Label = Label.new()
	title.text = "NO TRACE: SECOND BLOOD · %s" % GameState.APP_VERSION
	title.add_theme_font_size_override("font_size", 14)
	title.modulate = Color(0.75, 0.85, 0.92, 0.9)
	top_left.add_child(title)

	_rating_label = Label.new()
	_rating_label.text = "RATING: NO TRACE"
	_rating_label.add_theme_font_size_override("font_size", 22)
	top_left.add_child(_rating_label)

	_objective_label = Label.new()
	_objective_label.add_theme_font_size_override("font_size", 15)
	_objective_label.modulate = Color(1.0, 0.78, 0.28, 0.95)
	top_left.add_child(_objective_label)

	_disguise_label = Label.new()
	_disguise_label.add_theme_font_size_override("font_size", 14)
	_disguise_label.modulate = Color(0.95, 0.84, 0.30, 0.95)
	top_left.add_child(_disguise_label)

	var hints: Label = Label.new()
	hints.text = "WASD Move · C Crouch · Shift Sprint · Space+Flick HEAD/KNEES · 1/2 Weapon · 4 Tripwire · Q Lure · T Disguise · L Light · E Interact/Drag · F Takedown · R Restart"
	hints.add_theme_font_size_override("font_size", 12)
	hints.modulate = Color(0.65, 0.74, 0.82, 0.72)
	top_left.add_child(hints)

	_toast_label = Label.new()
	_toast_label.position = Vector2(24, 138)
	_toast_label.add_theme_font_size_override("font_size", 18)
	_toast_label.modulate = Color(1.0, 0.76, 0.28, 1.0)
	add_child(_toast_label)

	_context_label = Label.new()
	_context_label.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	_context_label.offset_left = -280
	_context_label.offset_right = 280
	_context_label.offset_top = -62
	_context_label.offset_bottom = -28
	_context_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_context_label.add_theme_font_size_override("font_size", 18)
	_context_label.modulate = Color(0.35, 0.94, 1.0, 1.0)
	add_child(_context_label)

	var bottom_left: VBoxContainer = VBoxContainer.new()
	bottom_left.set_anchors_preset(Control.PRESET_BOTTOM_LEFT)
	bottom_left.offset_left = 24
	bottom_left.offset_top = -84
	bottom_left.offset_right = 340
	bottom_left.offset_bottom = -20
	bottom_left.alignment = BoxContainer.ALIGNMENT_END
	add_child(bottom_left)

	_kit_label = Label.new()
	_kit_label.add_theme_font_size_override("font_size", 16)
	_kit_label.modulate = Color(0.86, 0.92, 0.98, 0.94)
	bottom_left.add_child(_kit_label)

	var bottom_right: VBoxContainer = VBoxContainer.new()
	bottom_right.set_anchors_preset(Control.PRESET_BOTTOM_RIGHT)
	bottom_right.offset_left = -310
	bottom_right.offset_top = -124
	bottom_right.offset_right = -24
	bottom_right.offset_bottom = -20
	bottom_right.alignment = BoxContainer.ALIGNMENT_END
	add_child(bottom_right)

	_lock_label = Label.new()
	_lock_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_lock_label.add_theme_font_size_override("font_size", 16)
	_lock_label.modulate = Color(1.0, 0.72, 0.26, 1.0)
	bottom_right.add_child(_lock_label)

	_weapon_label = Label.new()
	_weapon_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_weapon_label.add_theme_font_size_override("font_size", 22)
	_weapon_label.modulate = Color(0.92, 0.96, 1.0, 1.0)
	bottom_right.add_child(_weapon_label)

	_focus_bar = ProgressBar.new()
	_focus_bar.min_value = 0.0
	_focus_bar.max_value = 100.0
	_focus_bar.value = 100.0
	_focus_bar.show_percentage = false
	_focus_bar.custom_minimum_size = Vector2(240, 10)
	bottom_right.add_child(_focus_bar)

	# End overlay (Infiltration Complete / Downed)
	_end_panel = PanelContainer.new()
	_end_panel.set_anchors_preset(Control.PRESET_CENTER)
	_end_panel.offset_left = -240
	_end_panel.offset_top = -110
	_end_panel.offset_right = 240
	_end_panel.offset_bottom = 110
	_end_panel.visible = false
	add_child(_end_panel)

	var evbox: VBoxContainer = VBoxContainer.new()
	evbox.alignment = BoxContainer.ALIGNMENT_CENTER
	_end_panel.add_child(evbox)

	_end_title = Label.new()
	_end_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_end_title.add_theme_font_size_override("font_size", 28)
	evbox.add_child(_end_title)

	_end_details = Label.new()
	_end_details.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_end_details.add_theme_font_size_override("font_size", 16)
	evbox.add_child(_end_details)


func _on_hud_updated(state: Dictionary) -> void:
	var rating: String = str(state["rating"])
	_rating_label.text = "RATING: %s" % rating
	if rating == "NO TRACE":
		_rating_label.modulate = Color(0.32, 0.90, 1.0, 1.0)
	elif rating == "UNSEEN":
		_rating_label.modulate = Color(1.0, 0.72, 0.26, 1.0)
	else:
		_rating_label.modulate = Color(1.0, 0.30, 0.26, 1.0)

	var obj_done: bool = bool(state["objective_done"])
	_objective_label.text = "OBJECTIVE: %s" % str(state["objective"])
	_objective_label.modulate = Color(0.32, 0.98, 0.76, 1.0) if obj_done else Color(1.0, 0.78, 0.28, 0.95)

	var disg: String = str(state["disguise"])
	if disg.is_empty():
		_disguise_label.text = ""
	else:
		var status: String = "BLENDING" if bool(state["holstered"]) else "WEAPON DRAWN!"
		_disguise_label.text = "DISGUISE: %s · %s" % [disg.to_upper(), status]
		_disguise_label.modulate = Color(0.45, 0.98, 0.76, 1.0) if bool(state["holstered"]) else Color(1.0, 0.36, 0.30, 1.0)

	_kit_label.text = "HP: %d/%d   ·   LURE [Q]: %d   ·   TRAP [4]: %d" % [
		int(state["hp"]), int(state["max_hp"]), int(state["lures"]), int(state["traps"])
	]

	var weapon: String = str(state["weapon"])
	var ammo: int = int(state["ammo"])
	_weapon_label.text = weapon if weapon in ["HOLSTERED", "TRAP MODE"] else "%s  [%d]" % [weapon, ammo]
	_lock_label.text = str(state["lock_text"])
	_context_label.text = str(state["context"])
	if bool(state.get("in_cover", false)) and _context_label.text.is_empty():
		_context_label.text = "IN COVER — PEEK READY"
	_toast_label.text = str(state["toast"])
	_focus_bar.value = float(state["focus"]) * 100.0
	if _sin_city_mat != null:
		_sin_city_mat.set_shader_parameter("intensity", float(state.get("sin_city", 0.0)))

	if bool(state["complete"]):
		_end_panel.visible = true
		_end_title.text = "INFILTRATION COMPLETE — %s" % rating
		_end_title.modulate = _rating_label.modulate
		_end_details.text = "Time: %.1fs  ·  Accident Kills: %d\nPress [R] to replay" % [
			float(state["elapsed"]), int(state["accidents"])
		]
	elif bool(state["downed"]):
		_end_panel.visible = true
		_end_title.text = "AGENT DOWN"
		_end_title.modulate = Color(1.0, 0.30, 0.26, 1.0)
		_end_details.text = "Press [R] to restart immediately"
	else:
		_end_panel.visible = false
