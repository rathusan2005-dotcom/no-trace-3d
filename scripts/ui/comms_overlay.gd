class_name CommsOverlay
extends CanvasLayer

## Crisp native-1080p NT1-styled tactical radio comms panel anchored top-center.
## Renders strictly above NoirGradeLayer (layer = 0) with typewriter reveal and
## zero mouse interception (MOUSE_FILTER_IGNORE on all controls).

const CHARS_PER_SEC: float = 48.0
const PANEL_WIDTH: float = 580.0

var _mono_font: SystemFont
var _panel: PanelContainer
var _panel_style: StyleBoxFlat
var _speaker_label: Label
var _body_label: Label
var _director: CommsDirector = null

var _full_text: String = ""
var _revealed_chars: float = 0.0
var _cursor_blink_time: float = 0.0


func _ready() -> void:
	layer = 2
	_mono_font = SystemFont.new()
	_mono_font.font_names = PackedStringArray(["JetBrains Mono", "SF Mono", "Menlo", "Monaco", "monospace"])
	_build_ui()


func _build_ui() -> void:
	_panel_style = StyleBoxFlat.new()
	_panel_style.bg_color = Color(0.035, 0.055, 0.082, 0.92)
	_panel_style.border_color = Color(0.32, 0.90, 1.0, 1.0)
	_panel_style.border_width_left = 1
	_panel_style.border_width_right = 1
	_panel_style.border_width_top = 1
	_panel_style.border_width_bottom = 1
	_panel_style.content_margin_left = 14
	_panel_style.content_margin_right = 14
	_panel_style.content_margin_top = 9
	_panel_style.content_margin_bottom = 9

	_panel = PanelContainer.new()
	_panel.name = "CommsPanel"
	_panel.anchor_left = 0.5
	_panel.anchor_right = 0.5
	_panel.anchor_top = 0.0
	_panel.anchor_bottom = 0.0
	_panel.offset_left = -PANEL_WIDTH * 0.5
	_panel.offset_right = PANEL_WIDTH * 0.5
	_panel.offset_top = 60.0
	_panel.offset_bottom = 60.0
	_panel.grow_horizontal = Control.GROW_DIRECTION_BOTH
	_panel.grow_vertical = Control.GROW_DIRECTION_END
	_panel.custom_minimum_size = Vector2(PANEL_WIDTH, 0.0)
	_panel.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_panel.add_theme_stylebox_override("panel", _panel_style)
	_panel.visible = false
	add_child(_panel)

	var vbox: VBoxContainer = VBoxContainer.new()
	vbox.add_theme_constant_override("separation", 4)
	vbox.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_panel.add_child(vbox)

	_speaker_label = Label.new()
	_speaker_label.text = ""
	_speaker_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_speaker_label.add_theme_font_override("font", _mono_font)
	_speaker_label.add_theme_font_size_override("font_size", 11)
	_speaker_label.add_theme_color_override("font_color", Color(0.32, 0.90, 1.0, 1.0))
	vbox.add_child(_speaker_label)

	_body_label = Label.new()
	_body_label.text = ""
	_body_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_body_label.custom_minimum_size = Vector2(PANEL_WIDTH - 28.0, 0.0)
	_body_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_body_label.add_theme_font_override("font", _mono_font)
	_body_label.add_theme_font_size_override("font_size", 13)
	_body_label.add_theme_color_override("font_color", Color(0.90, 0.95, 0.98, 0.96))
	vbox.add_child(_body_label)


func bind_director(director: CommsDirector) -> void:
	if _director != null and is_instance_valid(_director):
		if _director.line_shown.is_connected(_on_line_shown):
			_director.line_shown.disconnect(_on_line_shown)
		if _director.line_cleared.is_connected(_on_line_cleared):
			_director.line_cleared.disconnect(_on_line_cleared)

	_director = director
	if _director == null:
		return
	if not _director.line_shown.is_connected(_on_line_shown):
		_director.line_shown.connect(_on_line_shown)
	if not _director.line_cleared.is_connected(_on_line_cleared):
		_director.line_cleared.connect(_on_line_cleared)


func _on_line_shown(speaker: String, text: String, accent_color: Color) -> void:
	if _panel == null:
		return
	_full_text = text
	_revealed_chars = 0.0
	_cursor_blink_time = 0.0
	_panel_style.border_color = accent_color
	_speaker_label.text = speaker.to_upper()
	_speaker_label.add_theme_color_override("font_color", accent_color)
	_body_label.text = "▌" if not text.is_empty() else ""
	_panel.visible = true
	_panel.reset_size()


func _on_line_cleared() -> void:
	_full_text = ""
	_revealed_chars = 0.0
	if _panel != null:
		_panel.visible = false


func _process(delta: float) -> void:
	if _panel == null or not _panel.visible or _full_text.is_empty():
		return
	var unscaled_dt: float = delta / maxf(Engine.time_scale, 0.04)
	_cursor_blink_time += unscaled_dt

	var target_len: int = _full_text.length()
	if _revealed_chars < float(target_len):
		_revealed_chars = minf(float(target_len), _revealed_chars + CHARS_PER_SEC * unscaled_dt)
		var count: int = int(floor(_revealed_chars))
		var show_cursor: bool = int(_cursor_blink_time * 5.0) % 2 == 0
		var suffix: String = "▌" if (count < target_len and show_cursor) else ""
		_body_label.text = _full_text.substr(0, count) + suffix
	elif _body_label.text != _full_text:
		_body_label.text = _full_text
