class_name CommsDirector
extends Node

## FIFO mission radio & narrative beat director with spatial zone triggers.
## Emits line_shown / line_cleared for CommsOverlay and plays subtle radio clicks.

signal line_shown(speaker: String, text: String, accent_color: Color)
signal line_cleared()

const DEFAULT_ACCENT: Color = Color(0.32, 0.90, 1.0, 1.0)
const RADIO_CLICK_SFX: String = "res://assets/audio/radio_click.mp3"

var _queue: Array[Dictionary] = []
var _zone_triggers: Array[Dictionary] = []
var _player: Node3D = null
var _active_timer: float = 0.0
var _has_active_line: bool = false


func set_player(player: Node3D) -> void:
	_player = player


func queue_line(
	speaker: String,
	text: String,
	accent: Color = DEFAULT_ACCENT,
	duration: float = 4.6
) -> void:
	_queue.append({
		"speaker": speaker,
		"text": text,
		"accent": accent,
		"duration": maxf(0.5, duration),
	})


func queue_sequence(lines: Array[Dictionary]) -> void:
	for entry: Dictionary in lines:
		var speaker: String = str(entry.get("speaker", "COMMS"))
		var text: String = str(entry.get("text", ""))
		var accent_val: Variant = entry.get("accent", DEFAULT_ACCENT)
		var accent: Color = accent_val as Color if accent_val is Color else DEFAULT_ACCENT
		var duration: float = float(entry.get("duration", 4.6))
		queue_line(speaker, text, accent, duration)


func add_zone_trigger(
	trigger_id: String,
	center: Vector3,
	radius: float,
	lines: Array[Dictionary]
) -> void:
	var copied_lines: Array[Dictionary] = []
	for entry: Dictionary in lines:
		copied_lines.append(entry.duplicate(true))
	_zone_triggers.append({
		"id": trigger_id,
		"center": center,
		"radius": maxf(0.1, radius),
		"lines": copied_lines,
		"fired": false,
	})


func clear_queue() -> void:
	_queue.clear()
	if _has_active_line:
		_has_active_line = false
		_active_timer = 0.0
		line_cleared.emit()


func _process(delta: float) -> void:
	_check_zone_triggers()

	if _has_active_line:
		_active_timer -= delta
		if _active_timer <= 0.0:
			if _queue.is_empty():
				_has_active_line = false
				_active_timer = 0.0
				line_cleared.emit()
			else:
				_pop_and_emit_next()
	elif not _queue.is_empty():
		_pop_and_emit_next()


func _check_zone_triggers() -> void:
	if _player == null or not is_instance_valid(_player):
		return
	var p: Vector3 = _player.global_position if _player.is_inside_tree() else _player.position
	for trig: Dictionary in _zone_triggers:
		if bool(trig["fired"]):
			continue
		var center_val: Variant = trig["center"]
		if not (center_val is Vector3):
			continue
		var center: Vector3 = center_val as Vector3
		var radius: float = float(trig["radius"])
		var xz_dist: float = Vector2(p.x - center.x, p.z - center.z).length()
		var y_diff: float = absf(p.y - center.y)
		if xz_dist <= radius and y_diff <= maxf(2.6, radius):
			trig["fired"] = true
			var raw_lines: Variant = trig["lines"]
			if raw_lines is Array:
				var typed_lines: Array[Dictionary] = []
				for item: Variant in (raw_lines as Array):
					if item is Dictionary:
						typed_lines.append(item as Dictionary)
				queue_sequence(typed_lines)


func _pop_and_emit_next() -> void:
	var item: Dictionary = _queue.pop_front() as Dictionary
	var speaker: String = str(item.get("speaker", "COMMS"))
	var text: String = str(item.get("text", ""))
	var accent_val: Variant = item.get("accent", DEFAULT_ACCENT)
	var accent: Color = accent_val as Color if accent_val is Color else DEFAULT_ACCENT
	var duration: float = maxf(0.5, float(item.get("duration", 4.6)))

	_has_active_line = true
	_active_timer = duration

	var audio: Node = get_node_or_null("/root/AudioManager") if is_inside_tree() else null
	if audio != null and audio.has_method("play_sfx"):
		audio.call("play_sfx", RADIO_CLICK_SFX, 0.04, -5.0)

	line_shown.emit(speaker, text, accent)
