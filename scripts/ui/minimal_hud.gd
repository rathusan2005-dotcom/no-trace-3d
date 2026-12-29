class_name MinimalHud
extends CanvasLayer

## Sleek No Trace tactical noir HUD matching NT1 Mission 4's bordered dark glass
## frames, crisp monospace typography, weapon card, hotbar chips, and live timer.

@export var player_path: NodePath

var _mono_font: SystemFont
var _objective_label: Label
var _rating_label: Label
var _disguise_label: Label
var _map_title_label: Label
var _style_label: Label
var _timer_label: Label
var _hp_bar: ProgressBar
var _hp_text: Label
var _context_panel: PanelContainer
var _context_label: Label
var _toast_label: Label
var _weapon_ammo: Label
var _weapon_name: Label
var _focus_bar: ProgressBar
var _lock_label: Label
var _hotbar_label: Label
var _end_panel: PanelContainer
var _end_title: Label
var _end_details: Label


func _ready() -> void:
	layer = 2  # Always crisp native 1080p strictly above NoirGradeLayer (layer = 0)
	_mono_font = SystemFont.new()
	_mono_font.font_names = PackedStringArray(["JetBrains Mono", "SF Mono", "Menlo", "Monaco", "monospace"])
	_build_ui()
	if not player_path.is_empty():
		var player: PlayerController = get_node_or_null(player_path) as PlayerController
		if player != null:
			player.hud_updated.connect(_on_hud_updated)


func _make_panel_style(border_col: Color = Color(0.20, 0.34, 0.44, 0.86), bg_alpha: float = 0.84) -> StyleBoxFlat:
	var sb: StyleBoxFlat = StyleBoxFlat.new()
	sb.bg_color = Color(0.035, 0.055, 0.082, bg_alpha)
	sb.border_color = border_col
	sb.border_width_left = 1
	sb.border_width_right = 1
	sb.border_width_top = 1
	sb.border_width_bottom = 1
	sb.content_margin_left = 12
	sb.content_margin_right = 12
	sb.content_margin_top = 6
	sb.content_margin_bottom = 6
	return sb


func _style_label_node(l: Label, size: int, col: Color) -> void:
	l.add_theme_font_override("font", _mono_font)
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", col)


func _build_ui() -> void:
	# --- Top-Left Objective & Rating Strip ---
	var tl_panel: PanelContainer = PanelContainer.new()
	tl_panel.position = Vector2(18, 16)
	tl_panel.add_theme_stylebox_override("panel", _make_panel_style())
	add_child(tl_panel)

	var tl_row: HBoxContainer = HBoxContainer.new()
	tl_row.add_theme_constant_override("separation", 14)
	tl_panel.add_child(tl_row)

	_objective_label = Label.new()
	_objective_label.text = "SECURE 2F INTEL"
	_style_label_node(_objective_label, 13, Color(0.88, 0.93, 0.97, 0.95))
	tl_row.add_child(_objective_label)

	_rating_label = Label.new()
	_rating_label.text = "NO TRACE"
	_style_label_node(_rating_label, 13, Color(0.32, 0.90, 1.0, 1.0))
	tl_row.add_child(_rating_label)

	_disguise_label = Label.new()
	_disguise_label.visible = false
	_style_label_node(_disguise_label, 12, Color(1.0, 0.80, 0.28, 0.98))
	tl_row.add_child(_disguise_label)

	# --- Top-Right Compound, Style Toggle & Timer Strip ---
	var tr_row: HBoxContainer = HBoxContainer.new()
	tr_row.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	tr_row.offset_left = -460
	tr_row.offset_top = 16
	tr_row.offset_right = -18
	tr_row.offset_bottom = 50
	tr_row.alignment = BoxContainer.ALIGNMENT_END
	tr_row.add_theme_constant_override("separation", 8)
	add_child(tr_row)

	var map_panel: PanelContainer = PanelContainer.new()
	map_panel.add_theme_stylebox_override("panel", _make_panel_style())
	_map_title_label = Label.new()
	_map_title_label.text = "BERTH 04 · VERTICAL SLICE"
	_style_label_node(_map_title_label, 12, Color(0.78, 0.86, 0.92, 0.92))
	map_panel.add_child(_map_title_label)
	tr_row.add_child(map_panel)

	var style_panel: PanelContainer = PanelContainer.new()
	style_panel.add_theme_stylebox_override("panel", _make_panel_style(Color(0.28, 0.82, 0.98, 0.9)))
	_style_label = Label.new()
	_style_label.text = "RETRO"
	_style_label_node(_style_label, 12, Color(0.35, 0.92, 1.0, 1.0))
	style_panel.add_child(_style_label)
	tr_row.add_child(style_panel)

	var timer_panel: PanelContainer = PanelContainer.new()
	timer_panel.add_theme_stylebox_override("panel", _make_panel_style())
	_timer_label = Label.new()
	_timer_label.text = "00:00"
	_style_label_node(_timer_label, 12, Color(0.85, 0.91, 0.96, 0.9))
	timer_panel.add_child(_timer_label)
	tr_row.add_child(timer_panel)

	# --- Transient Action Toast ---
	_toast_label = Label.new()
	_toast_label.position = Vector2(22, 62)
	_style_label_node(_toast_label, 14, Color(1.0, 0.74, 0.24, 1.0))
	add_child(_toast_label)

	# --- Center-Bottom Context Prompt Pill ---
	_context_panel = PanelContainer.new()
	_context_panel.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	_context_panel.offset_left = -220
	_context_panel.offset_right = 220
	_context_panel.offset_top = -66
	_context_panel.offset_bottom = -30
	_context_panel.add_theme_stylebox_override("panel", _make_panel_style(Color(0.32, 0.88, 1.0, 0.92), 0.90))
	_context_panel.visible = false
	add_child(_context_panel)

	_context_label = Label.new()
	_context_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_style_label_node(_context_label, 13, Color(0.92, 0.97, 1.0, 1.0))
	_context_panel.add_child(_context_label)

	# --- Bottom-Left HP Card ---
	var bl_panel: PanelContainer = PanelContainer.new()
	bl_panel.set_anchors_preset(Control.PRESET_BOTTOM_LEFT)
	bl_panel.offset_left = 18
	bl_panel.offset_top = -62
	bl_panel.offset_right = 210
	bl_panel.offset_bottom = -16
	bl_panel.add_theme_stylebox_override("panel", _make_panel_style())
	add_child(bl_panel)

	var bl_col: VBoxContainer = VBoxContainer.new()
	bl_col.add_theme_constant_override("separation", 4)
	bl_panel.add_child(bl_col)

	_hp_text = Label.new()
	_hp_text.text = "HP  3/3"
	_style_label_node(_hp_text, 11, Color(0.84, 0.90, 0.95, 0.92))
	bl_col.add_child(_hp_text)

	_hp_bar = ProgressBar.new()
	_hp_bar.min_value = 0.0
	_hp_bar.max_value = 3.0
	_hp_bar.value = 3.0
	_hp_bar.show_percentage = false
	_hp_bar.custom_minimum_size = Vector2(160, 7)
	var hp_bg: StyleBoxFlat = StyleBoxFlat.new()
	hp_bg.bg_color = Color(0.10, 0.14, 0.18, 1.0)
	var hp_fill: StyleBoxFlat = StyleBoxFlat.new()
	hp_fill.bg_color = Color(0.28, 0.88, 0.98, 1.0)
	_hp_bar.add_theme_stylebox_override("background", hp_bg)
	_hp_bar.add_theme_stylebox_override("fill", hp_fill)
	bl_col.add_child(_hp_bar)

	# --- Bottom-Right Weapon Card & Compact Hotbar Strip ---
	var br_box: VBoxContainer = VBoxContainer.new()
	br_box.set_anchors_preset(Control.PRESET_BOTTOM_RIGHT)
	br_box.offset_left = -360
	br_box.offset_top = -142
	br_box.offset_right = -18
	br_box.offset_bottom = -16
	br_box.alignment = BoxContainer.ALIGNMENT_END
	br_box.add_theme_constant_override("separation", 6)
	add_child(br_box)

	_lock_label = Label.new()
	_lock_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_style_label_node(_lock_label, 12, Color(1.0, 0.72, 0.24, 1.0))
	br_box.add_child(_lock_label)

	var weapon_panel: PanelContainer = PanelContainer.new()
	weapon_panel.add_theme_stylebox_override("panel", _make_panel_style(Color(0.28, 0.42, 0.54, 0.92), 0.90))
	br_box.add_child(weapon_panel)

	var wcol: VBoxContainer = VBoxContainer.new()
	wcol.add_theme_constant_override("separation", 5)
	weapon_panel.add_child(wcol)

	var wrow: HBoxContainer = HBoxContainer.new()
	wrow.add_theme_constant_override("separation", 12)
	wcol.add_child(wrow)

	_weapon_ammo = Label.new()
	_weapon_ammo.text = "06"
	_style_label_node(_weapon_ammo, 26, Color(0.96, 0.98, 1.0, 1.0))
	wrow.add_child(_weapon_ammo)

	_weapon_name = Label.new()
	_weapon_name.text = "9MM · SILENCED"
	_weapon_name.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_style_label_node(_weapon_name, 13, Color(0.76, 0.86, 0.94, 0.92))
	wrow.add_child(_weapon_name)

	_focus_bar = ProgressBar.new()
	_focus_bar.min_value = 0.0
	_focus_bar.max_value = 100.0
	_focus_bar.value = 100.0
	_focus_bar.show_percentage = false
	_focus_bar.custom_minimum_size = Vector2(220, 6)
	var fbg: StyleBoxFlat = StyleBoxFlat.new()
	fbg.bg_color = Color(0.08, 0.12, 0.16, 1.0)
	var ffill: StyleBoxFlat = StyleBoxFlat.new()
	ffill.bg_color = Color(1.0, 0.68, 0.22, 1.0)
	_focus_bar.add_theme_stylebox_override("background", fbg)
	_focus_bar.add_theme_stylebox_override("fill", ffill)
	wcol.add_child(_focus_bar)

	var hb_panel: PanelContainer = PanelContainer.new()
	hb_panel.add_theme_stylebox_override("panel", _make_panel_style(Color(0.18, 0.30, 0.40, 0.80), 0.82))
	_hotbar_label = Label.new()
	_hotbar_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_style_label_node(_hotbar_label, 11, Color(0.76, 0.84, 0.92, 0.9))
	hb_panel.add_child(_hotbar_label)
	br_box.add_child(hb_panel)

	# --- End Overlay (Complete / Downed) ---
	_end_panel = PanelContainer.new()
	_end_panel.set_anchors_preset(Control.PRESET_CENTER)
	_end_panel.offset_left = -240
	_end_panel.offset_top = -100
	_end_panel.offset_right = 240
	_end_panel.offset_bottom = 100
	_end_panel.add_theme_stylebox_override("panel", _make_panel_style(Color(0.32, 0.88, 1.0, 0.95), 0.94))
	_end_panel.visible = false
	add_child(_end_panel)

	var evbox: VBoxContainer = VBoxContainer.new()
	evbox.alignment = BoxContainer.ALIGNMENT_CENTER
	evbox.add_theme_constant_override("separation", 8)
	_end_panel.add_child(evbox)

	_end_title = Label.new()
	_end_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_style_label_node(_end_title, 24, Color(0.35, 0.94, 1.0, 1.0))
	evbox.add_child(_end_title)

	_end_details = Label.new()
	_end_details.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_style_label_node(_end_details, 14, Color(0.84, 0.90, 0.95, 0.92))
	evbox.add_child(_end_details)


func _on_hud_updated(state: Dictionary) -> void:
	var rating: String = str(state["rating"])
	var covenant_broken: bool = bool(state.get("covenant_broken", false))
	_rating_label.text = rating
	var rcol: Color = Color(0.32, 0.92, 1.0, 1.0)
	if covenant_broken:
		rcol = Color(1.0, 0.24, 0.20, 1.0)
	elif rating == "UNSEEN":
		rcol = Color(1.0, 0.72, 0.24, 1.0)
	elif rating != "NO TRACE":
		rcol = Color(1.0, 0.30, 0.24, 1.0)
	_rating_label.add_theme_color_override("font_color", rcol)

	if _map_title_label != null:
		_map_title_label.text = str(state.get("mission_title", "BERTH 04 · VERTICAL SLICE"))

	var obj_done: bool = bool(state["objective_done"])
	_objective_label.text = str(state["objective"])
	_objective_label.add_theme_color_override("font_color", Color(0.34, 0.98, 0.76, 1.0) if obj_done else Color(0.92, 0.95, 0.98, 0.94))

	var disg: String = str(state["disguise"])
	if disg.is_empty():
		_disguise_label.visible = false
	else:
		_disguise_label.visible = true
		var bl: bool = bool(state["holstered"])
		_disguise_label.text = "%s · %s" % [disg.to_upper(), "BLENDING" if bl else "DRAWN!"]
		_disguise_label.add_theme_color_override("font_color", Color(0.45, 0.98, 0.76, 1.0) if bl else Color(1.0, 0.36, 0.30, 1.0))

	var secs: int = int(float(state["elapsed"]))
	_timer_label.text = "%02d:%02d" % [secs / 60, secs % 60]
	_style_label.text = "%s [V]" % str(state.get("style_mode", "RETRO"))

	var hp: int = int(state["hp"])
	var max_hp: int = int(state["max_hp"])
	_hp_text.text = "HP  %d/%d" % [hp, max_hp]
	_hp_bar.max_value = float(max_hp)
	_hp_bar.value = float(hp)

	var weapon: String = str(state["weapon"])
	var ammo: int = int(state["ammo"])
	_weapon_ammo.text = "--" if weapon in ["HOLSTERED", "TRAP MODE"] else "%02d" % ammo
	_weapon_name.text = weapon
	var smoke_count: int = int(state.get("smoke", 0))
	var lure_count: int = int(state.get("lures", 0))
	var trap_count: int = int(state.get("traps", 0))
	var hotbar_text: String = "[1] 9MM  [2] .45  [3] SMOKE:%d  [Q] LURE:%d  [T] DISG  [V] FX" % [smoke_count, lure_count]
	if trap_count > 0:
		hotbar_text += "  [4] TRAP:%d" % trap_count
	_hotbar_label.text = hotbar_text

	_lock_label.text = str(state["lock_text"])
	_toast_label.text = str(state["toast"])
	_focus_bar.value = float(state["focus"]) * 100.0

	var ctx: String = str(state["context"])
	if ctx.is_empty() and bool(state.get("in_cover", false)):
		ctx = "IN COVER · PEEK READY"
	_context_panel.visible = not ctx.is_empty()
	_context_label.text = ctx

	if bool(state["complete"]):
		_end_panel.visible = true
		_end_title.text = "INFILTRATION COMPLETE — %s" % rating
		_end_title.add_theme_color_override("font_color", rcol)
		var end_text: String = "TIME %02d:%02d  ·  ACCIDENT KILLS: %d" % [
			secs / 60, secs % 60, int(state["accidents"])
		]
		if covenant_broken:
			end_text += "\nCIVILIAN PORT GUARD KILLED — COVENANT BROKEN"
		end_text += "\nPRESS [R] TO REPLAY"
		_end_details.text = end_text
	elif bool(state["downed"]):
		_end_panel.visible = true
		_end_title.text = "AGENT DOWN"
		_end_title.add_theme_color_override("font_color", Color(1.0, 0.30, 0.24, 1.0))
		_end_details.text = "CIVILIAN PORT GUARD KILLED — COVENANT BROKEN\nPRESS [R] TO RESTART" if covenant_broken else "PRESS [R] TO RESTART"
	else:
		_end_panel.visible = false
