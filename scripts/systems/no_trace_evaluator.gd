class_name NoTraceEvaluator
extends RefCounted

## Tracks infiltration purity under the No Trace 2 domain rule:
## Discovered Accident Kills do NOT break No Trace or raise global alarms.
## Unhidden combat bodies, blood trails, and shot cameras remain Evidence.

enum Rating {
	NO_TRACE,
	UNSEEN,
	COMPROMISED,
}

var spotted_by_hostile: bool = false
var alarm_triggered: bool = false
var evidence_discovered_count: int = 0
var accident_kills_count: int = 0
var civilian_killed_count: int = 0


func reset() -> void:
	spotted_by_hostile = false
	alarm_triggered = false
	evidence_discovered_count = 0
	accident_kills_count = 0
	civilian_killed_count = 0


func record_body_discovered(is_accident: bool) -> void:
	if is_accident:
		accident_kills_count += 1
		return
	evidence_discovered_count += 1


func record_camera_discovered() -> void:
	evidence_discovered_count += 1


func record_blood_trail_discovered() -> void:
	evidence_discovered_count += 1


func record_spotted() -> void:
	spotted_by_hostile = true


func record_alarm() -> void:
	alarm_triggered = true


func record_civilian_killed() -> void:
	civilian_killed_count += 1


func covenant_broken() -> bool:
	return civilian_killed_count > 0


func evaluate() -> Rating:
	if civilian_killed_count > 0:
		return Rating.COMPROMISED
	if spotted_by_hostile or alarm_triggered:
		return Rating.COMPROMISED
	if evidence_discovered_count > 0:
		return Rating.UNSEEN
	return Rating.NO_TRACE


func rating_label() -> String:
	if civilian_killed_count > 0:
		return "COVENANT BROKEN"
	match evaluate():
		Rating.NO_TRACE:
			return "NO TRACE"
		Rating.UNSEEN:
			return "UNSEEN"
		_:
			return "COMPROMISED"
