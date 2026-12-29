class_name ImpactFeel
extends RefCounted

## Real-time impact feel owner for hit-stop & tiered Sin City kill impact frames:
## - Silent takedown: 50ms
## - Silenced 9MM kill: 80ms
## - Loud/Heavy .45 kill: 100ms
## Always tick with unscaled delta so hit-stop never freezes itself.

const SIN_CITY_HOLD_TAKEDOWN: float = 0.05
const SIN_CITY_FADE_TAKEDOWN: float = 0.09
const SIN_CITY_HOLD_9MM: float = 0.08
const SIN_CITY_FADE_9MM: float = 0.13
const SIN_CITY_HOLD_45: float = 0.10
const SIN_CITY_FADE_45: float = 0.15

var _hitstop_takedown_sec: float
var _hitstop_9mm_sec: float
var _hitstop_45_sec: float
var _sin_city_cooldown_sec: float

var _hitstop_remaining: float = 0.0
var _sin_city_hold: float = 0.0
var _sin_city_fade: float = 0.0
var _sin_city_fade_duration: float = SIN_CITY_FADE_9MM
var _sin_city_cooldown: float = 0.0


func _init(tuning: TuningConfig = null) -> void:
	var cfg: TuningConfig = tuning if tuning != null else TuningConfig.new()
	_hitstop_takedown_sec = cfg.hitstop_takedown_sec
	_hitstop_9mm_sec = cfg.hitstop_9mm_sec
	_hitstop_45_sec = cfg.hitstop_45_sec
	_sin_city_cooldown_sec = cfg.sin_city_cooldown_sec


func trigger_gun_kill(heavy: bool) -> void:
	var stop_duration: float = _hitstop_45_sec if heavy else _hitstop_9mm_sec
	_hitstop_remaining = maxf(_hitstop_remaining, stop_duration)
	_trigger_sin_city(
		SIN_CITY_HOLD_45 if heavy else SIN_CITY_HOLD_9MM,
		SIN_CITY_FADE_45 if heavy else SIN_CITY_FADE_9MM
	)


func trigger_takedown() -> void:
	_hitstop_remaining = maxf(_hitstop_remaining, _hitstop_takedown_sec)
	_trigger_sin_city(SIN_CITY_HOLD_TAKEDOWN, SIN_CITY_FADE_TAKEDOWN)


func update(real_dt: float) -> Dictionary:
	var dt: float = maxf(0.0, real_dt)
	_hitstop_remaining = maxf(0.0, _hitstop_remaining - dt)
	var hitstop_active: bool = _hitstop_remaining > 0.0

	if _sin_city_cooldown > 0.0:
		_sin_city_cooldown = maxf(0.0, _sin_city_cooldown - dt)

	var sin_city: float = 0.0
	if _sin_city_hold > 0.0:
		if dt < _sin_city_hold:
			_sin_city_hold -= dt
			sin_city = 1.0
		else:
			var overflow: float = dt - _sin_city_hold
			_sin_city_hold = 0.0
			_sin_city_fade = maxf(0.0, _sin_city_fade - overflow)
			var t: float = _sin_city_fade / _sin_city_fade_duration if _sin_city_fade_duration > 0.0 else 0.0
			sin_city = t * t
	elif _sin_city_fade > 0.0:
		_sin_city_fade = maxf(0.0, _sin_city_fade - dt)
		var t: float = _sin_city_fade / _sin_city_fade_duration if _sin_city_fade_duration > 0.0 else 0.0
		sin_city = t * t

	return {
		"sim_scale": 0.04 if hitstop_active else 1.0,
		"hitstop_active": hitstop_active,
		"sin_city": sin_city,
	}


func reset() -> void:
	_hitstop_remaining = 0.0
	_sin_city_hold = 0.0
	_sin_city_fade = 0.0
	_sin_city_fade_duration = SIN_CITY_FADE_9MM
	_sin_city_cooldown = 0.0


func _trigger_sin_city(hold_sec: float, fade_sec: float) -> void:
	# Eye-safe WCAG cap: at most ~2.7 Sin City flips per second.
	if _sin_city_cooldown <= 0.0:
		_sin_city_hold = hold_sec
		_sin_city_fade_duration = fade_sec
		_sin_city_fade = fade_sec
		_sin_city_cooldown = _sin_city_cooldown_sec
