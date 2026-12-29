class_name MultiObjectiveTracker
extends RefCounted

## Tracks multi-step mission objectives for campaign compounds.
## Returns true on first completion of each objective and formats HUD summaries.

var _objectives: Array[Dictionary] = []


func reset() -> void:
	_objectives.clear()


func add_objective(id: String, title: String) -> void:
	for entry: Dictionary in _objectives:
		if str(entry["id"]) == id:
			return
	_objectives.append({
		"id": id,
		"title": title,
		"done": false,
	})


func complete_objective(id: String) -> bool:
	for entry: Dictionary in _objectives:
		if str(entry["id"]) == id:
			if bool(entry["done"]):
				return false
			entry["done"] = true
			return true
	return false


func is_objective_complete(id: String) -> bool:
	for entry: Dictionary in _objectives:
		if str(entry["id"]) == id:
			return bool(entry["done"])
	return false


func all_complete() -> bool:
	if _objectives.is_empty():
		return false
	for entry: Dictionary in _objectives:
		if not bool(entry["done"]):
			return false
	return true


func completed_count() -> int:
	var count: int = 0
	for entry: Dictionary in _objectives:
		if bool(entry["done"]):
			count += 1
	return count


func total_count() -> int:
	return _objectives.size()


func get_summary(extract_label: String = "EXTRACT") -> String:
	if _objectives.is_empty():
		return ""
	if all_complete():
		return extract_label
	var remaining: PackedStringArray = PackedStringArray()
	for entry: Dictionary in _objectives:
		if not bool(entry["done"]):
			remaining.append(str(entry["title"]))
	return "[%d/%d] %s" % [completed_count(), total_count(), " · ".join(remaining)]
