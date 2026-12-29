class_name DisguiseRules
extends RefCounted

## Pure Hitman-style disguise & Enforcer visibility rules.
## Normal guards ignore a matching disguise ONLY while weapon is holstered,
## standing/walking, not dragging a body, and outside restricted zones.
## Enforcers always see through matching disguises at close range.


static func evaluate_visibility(
	player_disguise: String,
	zone_allowed_disguise: String,
	is_restricted_zone: bool,
	is_holstered: bool,
	is_crouching: bool,
	is_sprinting: bool,
	is_dragging_body: bool,
	guard_is_enforcer: bool
) -> Dictionary:
	if player_disguise.is_empty():
		return {
			"blends_in": false,
			"suspicion_rate": 1.65,
			"reason": "TRESPASSING",
		}

	if guard_is_enforcer:
		return {
			"blends_in": false,
			"suspicion_rate": 0.90,
			"reason": "ENFORCER",
		}

	if is_restricted_zone:
		return {
			"blends_in": false,
			"suspicion_rate": 1.55,
			"reason": "RESTRICTED ZONE",
		}

	if player_disguise != zone_allowed_disguise:
		return {
			"blends_in": false,
			"suspicion_rate": 1.45,
			"reason": "WRONG UNIFORM",
		}

	if is_dragging_body:
		return {
			"blends_in": false,
			"suspicion_rate": 2.4,
			"reason": "DRAGGING BODY",
		}

	if not is_holstered:
		return {
			"blends_in": false,
			"suspicion_rate": 1.85,
			"reason": "WEAPON DRAWN",
		}

	if is_crouching:
		return {
			"blends_in": false,
			"suspicion_rate": 1.15,
			"reason": "SUSPICIOUS POSTURE",
		}

	if is_sprinting:
		return {
			"blends_in": false,
			"suspicion_rate": 1.35,
			"reason": "RUNNING",
		}

	return {
		"blends_in": true,
		"suspicion_rate": 0.0,
		"reason": "BLENDING",
	}
