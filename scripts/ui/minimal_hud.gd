class_name MinimalHud
extends CanvasLayer

## Clean, lightweight Tier 1 playtest HUD showing rating, weapon/ammo, Focus bar,
## live cross-floor Aim Lock badge, and temporary control hints.

@export var player_path: NodePath

var _rating_label: Label
var _weapon_label: Label
var _lock_label: Label
var _toast_label: Label
var _focus_bar: ProgressBar


func _ready() -> void:
	_build_ui()
	if not player_path.is_empty():
		var player: PlayerController = get_node_or_null(player_path) as PlayerController
		if player != null:
			player.hud_updated.connect(_on_hud_updated)


func _build_ui() -> void:
	var top_left: VBoxContainer = VBoxContainer.new()
	top_left.position = Vector2(24, 20)
	add_child(top_left)

	var title: Label = Label.new()
	title.text = "NO TRACE: SECOND BLOOD · %s" % GameState.APP_VERSION
	title.add_theme_font_size_override("font_size", 16)
	title.modulate = Color(0.75, 0.85, 0.92, 0.92)
	top_left.add_child(title)

	_rating_label = Label.new()
	_rating_label.text = "RATING: NO TRACE"
	_rating_label.add_theme_font_size_override("font_size", 22)
	_rating_label.modulate = Color(0.32, 0.90, 1.0, 1.0)
	top_left.add_child(_rating_label)

	var hints: Label = Label.new()
	hints.text = "WASD Move · C Crouch · Shift Sprint · Hold Space Focus + Flick Up/Down (HEAD/KNEES) · 1/2 Weapon · LMB Fire · E Zap Puddle · F Takedown · R Restart"
	hints.add_theme_font_size_override("font_size", 13)
	hints.modulate = Color(0.65, 0.74, 0.82, 0.78)
	top_left.add_child(hints)

	_toast_label = Label.new()
	_toast_label.position = Vector2(24, 108)
	_toast_label.add_theme_font_size_override("font_size", 18)
	_toast_label.modulate = Color(1.0, 0.76, 0.28, 1.0)
	add_child(_toast_label)

	var bottom_right: VBoxContainer = VBoxContainer.new()
	bottom_right.set_anchors_preset(Control.PRESET_BOTTOM_RIGHT)
	bottom_right.offset_left = -300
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


func _on_hud_updated(state: Dictionary) -> void:
	var rating: String = str(state["rating"])
	_rating_label.text = "RATING: %s" % rating
	if rating == "NO TRACE":
		_rating_label.modulate = Color(0.32, 0.90, 1.0, 1.0)
	elif rating == "UNSEEN":
		_rating_label.modulate = Color(1.0, 0.72, 0.26, 1.0)
	else:
		_rating_label.modulate = Color(1.0, 0.30, 0.26, 1.0)

	var weapon: String = str(state["weapon"])
	var ammo: int = int(state["ammo"])
	_weapon_label.text = "HOLSTERED" if weapon == "HOLSTERED" else "%s  [%d]" % [weapon, ammo]
	_lock_label.text = str(state["lock_text"])
	_toast_label.text = str(state["toast"])
	_focus_bar.value = float(state["focus"]) * 100.0
