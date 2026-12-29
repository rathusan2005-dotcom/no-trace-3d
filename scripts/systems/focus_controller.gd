class_name FocusController
extends RefCounted

## Exact GDScript port of No Trace v3.0.0's concentration / Focus meter.

var concentration: float = 1.0
var depleted: bool = false
var blend: float = 0.0
var active: bool = false

var _regen_delay: float = 0.0
var _duration_calm_sec: float
var _combat_drain_mult: float
var _regen_delay_sec: float
var _regen_duration_sec: float
var _depleted_recovery: float


func _init(tuning: TuningConfig = null) -> void:
	var cfg: TuningConfig = tuning if tuning != null else TuningConfig.new()
	_duration_calm_sec = cfg.focus_duration_calm_sec
	_combat_drain_mult = cfg.focus_combat_drain_mult
	_regen_delay_sec = cfg.focus_regen_delay_sec
	_regen_duration_sec = cfg.focus_regen_duration_sec
	_depleted_recovery = cfg.focus_depleted_recovery


func update(want_focus: bool, in_combat: bool, dt: float) -> Dictionary:
	var safe_dt: float = maxf(0.0, dt)
	var calm_drain_rate: float = 1.0 / _duration_calm_sec
	var regen_rate: float = 1.0 / _regen_duration_sec
	active = false

	if want_focus and not depleted and concentration > 0.0:
		active = true
		var drain_mult: float = _combat_drain_mult if in_combat else 1.0
		concentration = maxf(0.0, concentration - calm_drain_rate * drain_mult * safe_dt)
		_regen_delay = _regen_delay_sec
		if concentration <= 0.0:
			depleted = true
			active = false
	else:
		if _regen_delay > 0.0:
			_regen_delay = maxf(0.0, _regen_delay - safe_dt)
		elif concentration < 1.0:
			concentration = minf(1.0, concentration + regen_rate * safe_dt)
			if depleted and concentration >= _depleted_recovery:
				depleted = false

	var target_blend: float = 1.0 if active else 0.0
	var alpha: float = 1.0 - exp(-12.0 * safe_dt)
	blend += (target_blend - blend) * alpha
	if blend < 0.002 and target_blend == 0.0:
		blend = 0.0

	return {
		"concentration": concentration,
		"active": active,
		"depleted": depleted,
		"blend": blend,
	}


func reset() -> void:
	concentration = 1.0
	_regen_delay = 0.0
	depleted = false
	blend = 0.0
	active = false
