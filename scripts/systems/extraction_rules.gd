class_name ExtractionRules
extends RefCounted

## Dynamic Extraction rule: once the Primary Objective is complete, extract immediately
## unless any living guard is actively Alert.


static func can_extract(objective_complete: bool, any_guard_alert: bool) -> bool:
	return objective_complete and not any_guard_alert
