extends Node

## Central autoload holding active version, tuning config, and infiltration rating state.

signal objective_progress_changed(objective_id: String, all_complete: bool)

const APP_VERSION: String = "v1.0.0 BETA 1"
const DEFAULT_TUNING_PATH: String = "res://resources/default_tuning.tres"

var tuning: TuningConfig
var evaluator: NoTraceEvaluator
var objectives: MultiObjectiveTracker
var mission_title: String = "BERTH 04 · VERTICAL SLICE"
var extract_label: String = "EXTRACT AT SOUTH GATE"
var objective_complete: bool = false
var infiltration_complete: bool = false
var elapsed_sec: float = 0.0


func _ready() -> void:
	var loaded: Resource = load(DEFAULT_TUNING_PATH)
	if loaded is TuningConfig:
		tuning = loaded
	else:
		push_warning("GameState: Failed to load %s, using fallback TuningConfig." % DEFAULT_TUNING_PATH)
		tuning = TuningConfig.new()
	evaluator = NoTraceEvaluator.new()
	objectives = MultiObjectiveTracker.new()


func configure_mission(title: String, obj_specs: Array[Dictionary], extract_lbl: String) -> void:
	if objectives == null:
		objectives = MultiObjectiveTracker.new()
	objectives.reset()
	for spec: Dictionary in obj_specs:
		var obj_id: String = str(spec.get("id", ""))
		var obj_title: String = str(spec.get("title", ""))
		if not obj_id.is_empty():
			objectives.add_objective(obj_id, obj_title)
	mission_title = title
	extract_label = extract_lbl
	objective_complete = false
	infiltration_complete = false


func complete_objective(id: String) -> bool:
	if objectives == null:
		return false
	if objectives.complete_objective(id):
		objective_complete = objectives.all_complete()
		objective_progress_changed.emit(id, objective_complete)
		return true
	return false


func get_objective_summary() -> String:
	if objectives != null and objectives.total_count() > 0:
		return objectives.get_summary(extract_label)
	return "EXTRACT AT SOUTH GATE" if objective_complete else "SECURE 2F SECURITY INTEL"


func reset_infiltration() -> void:
	evaluator.reset()
	if objectives != null:
		objectives.reset()
	objective_complete = false
	infiltration_complete = false
	elapsed_sec = 0.0
