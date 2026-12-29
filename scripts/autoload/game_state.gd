extends Node

## Central autoload holding active version, tuning config, and infiltration rating state.

const APP_VERSION: String = "v1.0.0 BETA 1"
const DEFAULT_TUNING_PATH: String = "res://resources/default_tuning.tres"

var tuning: TuningConfig
var evaluator: NoTraceEvaluator


func _ready() -> void:
	var loaded: Resource = load(DEFAULT_TUNING_PATH)
	if loaded is TuningConfig:
		tuning = loaded
	else:
		push_warning("GameState: Failed to load %s, using fallback TuningConfig." % DEFAULT_TUNING_PATH)
		tuning = TuningConfig.new()
	evaluator = NoTraceEvaluator.new()


func reset_infiltration() -> void:
	evaluator.reset()
