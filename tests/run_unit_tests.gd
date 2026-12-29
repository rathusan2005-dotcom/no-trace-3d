extends SceneTree

var _passed: int = 0
var _failed: int = 0


func _init() -> void:
	print("=== No Trace: Second Blood — Headless Unit & Scene Tests ===")
	_test_no_trace_evaluator()
	_test_multi_objective_tracker()
	_test_smoke_canister_geometry()
	_test_aim_solver_focus_flick()
	_test_focus_controller()
	_test_impact_feel()
	_test_disguise_rules()
	_test_extraction_rules()
	_test_clusters_and_shaders()
	_test_campaign_scripts_and_scenes()
	_test_mixamo_animator_and_scene()

	print("\nResults: %d passed, %d failed" % [_passed, _failed])
	quit(0 if _failed == 0 else 1)


func _assert(cond: bool, msg: String) -> void:
	if cond:
		_passed += 1
		print("  PASS: %s" % msg)
	else:
		_failed += 1
		print("  FAIL: %s" % msg)


func _test_no_trace_evaluator() -> void:
	print("\n[NoTraceEvaluator]")
	var ev: NoTraceEvaluator = NoTraceEvaluator.new()
	_assert(ev.evaluate() == NoTraceEvaluator.Rating.NO_TRACE, "fresh run is NO_TRACE")

	ev.record_body_discovered(true)
	_assert(ev.accident_kills_count == 1, "accident kill increments accident counter")
	_assert(ev.evidence_discovered_count == 0, "accident kill does not add evidence")
	_assert(ev.evaluate() == NoTraceEvaluator.Rating.NO_TRACE, "discovered accident kill preserves NO_TRACE")

	ev.record_body_discovered(false)
	_assert(ev.evaluate() == NoTraceEvaluator.Rating.UNSEEN, "combat body downgrades to UNSEEN")

	ev.reset()
	ev.record_blood_trail_discovered()
	_assert(ev.evaluate() == NoTraceEvaluator.Rating.UNSEEN, "blood trail downgrades to UNSEEN")

	ev.reset()
	ev.record_camera_discovered()
	_assert(ev.evaluate() == NoTraceEvaluator.Rating.UNSEEN, "broken camera downgrades to UNSEEN")

	ev.record_spotted()
	_assert(ev.evaluate() == NoTraceEvaluator.Rating.COMPROMISED, "spotted downgrades to COMPROMISED")

	ev.reset()
	ev.record_alarm()
	_assert(ev.evaluate() == NoTraceEvaluator.Rating.COMPROMISED, "alarm downgrades to COMPROMISED")

	ev.reset()
	_assert(ev.evaluate() == NoTraceEvaluator.Rating.NO_TRACE, "reset fresh run is NO_TRACE")
	_assert(not ev.covenant_broken(), "fresh run covenant not broken")

	ev.record_civilian_killed()
	_assert(ev.covenant_broken(), "civilian kill breaks covenant")
	_assert(ev.evaluate() == NoTraceEvaluator.Rating.COMPROMISED, "civilian kill evaluates to COMPROMISED")
	_assert(ev.rating_label() == "COVENANT BROKEN", "civilian kill label is COVENANT BROKEN")

	ev.reset()
	_assert(not ev.covenant_broken(), "reset clears covenant_broken")
	_assert(ev.evaluate() == NoTraceEvaluator.Rating.NO_TRACE, "reset restores NO_TRACE after covenant breach")


func _test_multi_objective_tracker() -> void:
	print("\n[MultiObjectiveTracker]")
	var tracker: MultiObjectiveTracker = MultiObjectiveTracker.new()
	_assert(tracker.get_summary() == "", "empty tracker summary is empty")
	_assert(not tracker.all_complete(), "empty tracker is not all_complete")

	tracker.add_objective("obj_a", "Disable Relay")
	tracker.add_objective("obj_b", "Extract Ledger")
	tracker.add_objective("obj_a", "Duplicate Relay")
	_assert(tracker.total_count() == 2, "duplicate add ignored (total_count == 2)")

	var first_a: bool = tracker.complete_objective("obj_a")
	_assert(first_a, "completing obj_a returns true")
	var dup_a: bool = tracker.complete_objective("obj_a")
	_assert(not dup_a, "completing obj_a twice returns false")

	var partial: String = tracker.get_summary("EXTRACT BOAT")
	_assert(partial.contains("[1/2]"), "partial summary contains [1/2]")
	_assert(partial.contains("Extract Ledger"), "partial summary contains remaining title")

	var first_b: bool = tracker.complete_objective("obj_b")
	_assert(first_b, "completing obj_b returns true")
	_assert(tracker.all_complete(), "all objectives complete returns true")
	_assert(tracker.get_summary("EXTRACT BOAT") == "EXTRACT BOAT", "completed summary equals extract label")

	tracker.reset()
	_assert(tracker.total_count() == 0, "reset clears total_count")
	_assert(not tracker.all_complete(), "reset clears all_complete")
	_assert(tracker.get_summary("EXTRACT BOAT") == "", "reset clears summary")


func _test_smoke_canister_geometry() -> void:
	print("\n[SmokeCanister Geometry]")
	var center: Vector3 = Vector3(0.0, 1.0, 0.0)
	var radius: float = 3.0

	_assert(
		SmokeCanister.segment_intersects_sphere(Vector3(-5.0, 1.0, 0.0), Vector3(5.0, 1.0, 0.0), center, radius),
		"direct segment through cloud returns true"
	)
	_assert(
		not SmokeCanister.segment_intersects_sphere(Vector3(-5.0, 1.0, 3.5), Vector3(5.0, 1.0, 3.5), center, radius),
		"grazing miss outside radius returns false"
	)
	_assert(
		not SmokeCanister.segment_intersects_sphere(Vector3(-8.0, 1.0, 0.0), Vector3(-3.5, 1.0, 0.0), center, radius),
		"short segment stopping outside cloud returns false"
	)
	_assert(
		SmokeCanister.segment_intersects_sphere(Vector3(1.0, 1.0, 0.0), Vector3(1.0, 1.0, 0.0), center, radius),
		"zero-length point inside cloud returns true"
	)
	_assert(
		not SmokeCanister.segment_intersects_sphere(Vector3(4.0, 1.0, 0.0), Vector3(4.0, 1.0, 0.0), center, radius),
		"zero-length point outside cloud returns false"
	)


func _test_aim_solver_focus_flick() -> void:
	print("\n[AimSolver Focus Flick]")
	var solver: AimSolver = AimSolver.new()
	var dummy_node: Node3D = Node3D.new()
	solver.locked_target = dummy_node
	solver.has_priority_lock = true

	var z_up: AimSolver.FocusZone = solver.apply_focus_flick(-32.0, 28.0)
	_assert(z_up == AimSolver.FocusZone.HEAD, "flick up selects HEAD")
	_assert(solver.locked_target == dummy_node, "flick up preserves target lock")

	var z_down: AimSolver.FocusZone = solver.apply_focus_flick(32.0, 28.0)
	_assert(z_down == AimSolver.FocusZone.KNEES, "flick down selects KNEES")
	_assert(solver.locked_target == dummy_node, "flick down preserves target lock")

	solver.clear_focus()
	_assert(solver.focus_zone == AimSolver.FocusZone.CENTER, "clear_focus resets to CENTER")
	dummy_node.free()


func _test_focus_controller() -> void:
	print("\n[FocusController]")
	var cfg: TuningConfig = TuningConfig.new()
	var fc_calm: FocusController = FocusController.new(cfg)
	var fc_combat: FocusController = FocusController.new(cfg)

	fc_calm.update(true, false, 1.0)
	fc_combat.update(true, true, 1.0)
	_assert(fc_combat.concentration < fc_calm.concentration, "combat focus drains faster than calm")

	var drain_ratio: float = (1.0 - fc_combat.concentration) / (1.0 - fc_calm.concentration)
	_assert(absf(drain_ratio - cfg.focus_combat_drain_mult) < 0.01, "combat drain matches 1.85x multiplier")

	# Deplete completely and verify lockout until >= 22% recovery
	fc_calm.update(true, false, 10.0)
	_assert(fc_calm.depleted, "exhausting meter triggers depleted lockout")
	fc_calm.update(false, false, cfg.focus_regen_delay_sec + 0.5)
	_assert(fc_calm.depleted, "stays locked out below 22% recovery")
	fc_calm.update(false, false, 1.2)
	_assert(not fc_calm.depleted, "unlocks after recovering past 22%")


func _test_impact_feel() -> void:
	print("\n[ImpactFeel]")
	var imp: ImpactFeel = ImpactFeel.new()
	imp.trigger_takedown()
	var s1: Dictionary = imp.update(0.02)
	_assert(bool(s1["hitstop_active"]), "takedown hitstop active at 20ms")
	_assert(float(s1["sin_city"]) == 1.0, "sin city active on first kill")

	# Second kill inside 0.36s cooldown shouldn't re-trigger sin city peak if already faded
	imp.update(0.20)
	imp.trigger_gun_kill(false)
	var s2: Dictionary = imp.update(0.04)
	_assert(bool(s2["hitstop_active"]), "9MM hitstop active at 40ms")
	_assert(float(s2["sin_city"]) < 1.0, "sin city respects 0.36s cooldown")

	imp.reset()
	imp.trigger_gun_kill(true)
	var s3: Dictionary = imp.update(0.09)
	_assert(bool(s3["hitstop_active"]), ".45 hitstop still active at 90ms")


func _test_disguise_rules() -> void:
	print("\n[DisguiseRules]")
	var blend: Dictionary = DisguiseRules.evaluate_visibility("technician", "technician", false, true, false, false, false, false)
	_assert(bool(blend["blends_in"]), "matching holstered standing disguise blends past normal guard")

	var drawn: Dictionary = DisguiseRules.evaluate_visibility("technician", "technician", false, false, false, false, false, false)
	_assert(not bool(drawn["blends_in"]), "drawn weapon breaks disguise blend")

	var crouch: Dictionary = DisguiseRules.evaluate_visibility("technician", "technician", false, true, true, false, false, false)
	_assert(not bool(crouch["blends_in"]), "crouching breaks disguise blend")

	var sprint: Dictionary = DisguiseRules.evaluate_visibility("technician", "technician", false, true, false, true, false, false)
	_assert(not bool(sprint["blends_in"]), "sprinting breaks disguise blend")

	var drag: Dictionary = DisguiseRules.evaluate_visibility("technician", "technician", false, true, false, false, true, false)
	_assert(not bool(drag["blends_in"]), "dragging body breaks disguise blend")

	var restricted: Dictionary = DisguiseRules.evaluate_visibility("technician", "technician", true, true, false, false, false, false)
	_assert(not bool(restricted["blends_in"]), "restricted zone breaks disguise blend")

	var enforcer: Dictionary = DisguiseRules.evaluate_visibility("technician", "technician", false, true, false, false, false, true)
	_assert(not bool(enforcer["blends_in"]), "Enforcer always sees through matching disguise")


func _test_extraction_rules() -> void:
	print("\n[ExtractionRules]")
	_assert(not ExtractionRules.can_extract(false, false), "locked before objective complete")
	_assert(not ExtractionRules.can_extract(true, true), "blocked while any guard is alert")
	_assert(ExtractionRules.can_extract(true, false), "open immediately when objective complete and no alert")


func _test_clusters_and_shaders() -> void:
	print("\n[Clusters & Shaders]")
	for cp: String in [
		"res://scenes/clusters/office_pod.tscn",
		"res://scenes/clusters/guard_desk.tscn",
		"res://scenes/clusters/cargo_pallet_corner.tscn",
		"res://scenes/clusters/wall_conduit_strip.tscn",
	]:
		var ps: PackedScene = load(cp) as PackedScene
		_assert(ps != null, "cluster loads: %s" % cp.get_file())
	for sp: String in [
		"res://assets/shaders/sin_city_impact.gdshader",
		"res://assets/shaders/wet_puddle.gdshader",
		"res://assets/shaders/volumetric_cone.gdshader",
		"res://assets/shaders/noir_post_fx.gdshader",
		"res://assets/shaders/noir_outlines.gdshader",
		"res://assets/shaders/noir_grade_2d.gdshader",
		"res://assets/shaders/chain_link.gdshader",
		"res://assets/shaders/vision_cone.gdshader",
	]:
		var sh: Shader = load(sp) as Shader
		_assert(sh != null, "shader loads: %s" % sp.get_file())

	var pfx: NoirPostFx = NoirPostFx.new()
	_assert(pfx.get_mode_label() == "RETRO", "NoirPostFx defaults to RETRO")
	pfx.toggle_mode()
	_assert(pfx.get_mode_label() == "CLEAN INK", "NoirPostFx toggles to CLEAN INK")
	pfx.toggle_mode()
	_assert(pfx.get_mode_label() == "RETRO", "NoirPostFx toggles back to RETRO")
	pfx.free()


func _test_campaign_scripts_and_scenes() -> void:
	print("\n[Campaign Scripts & Scenes]")
	var script_paths: Array[String] = [
		"res://scripts/systems/comms_director.gd",
		"res://scripts/ui/comms_overlay.gd",
		"res://scripts/interactables/security_camera.gd",
		"res://scripts/interactables/security_terminal.gd",
		"res://scripts/interactables/mission_objective_node.gd",
		"res://scripts/interactables/smoke_canister.gd",
		"res://scripts/maps/mission_01_pier14.gd",
	]
	for sp: String in script_paths:
		var scr: Script = load(sp) as Script
		_assert(scr != null, "script loads: %s" % sp.get_file())

	var pier_scene: PackedScene = load("res://scenes/maps/mission_01_pier14.tscn") as PackedScene
	_assert(pier_scene != null, "scene loads: mission_01_pier14.tscn")


func _test_mixamo_animator_and_scene() -> void:
	print("\n[Swat Rig & MixamoAnimator]")
	var swat_ps: PackedScene = load("res://assets/models/characters/Swat.fbx") as PackedScene
	_assert(swat_ps != null, "Swat.fbx loads")
	if swat_ps == null:
		return

	var swat: Node = swat_ps.instantiate()
	var anim: MixamoAnimator = MixamoAnimator.new()
	var ok: bool = anim.setup(swat)
	_assert(ok, "MixamoAnimator setup succeeded on Swat.fbx")
	var states: Array[String] = anim.get_loaded_states()
	_assert(states.size() >= 10, "MixamoAnimator loaded >=10 clips (got %d)" % states.size())
	_assert(
		states.has("idle_pistol")
		and states.has("walk_pistol")
		and states.has("crouch_walk")
		and states.has("takedown")
		and states.has("electrocuted")
		and states.has("dying"),
		"key gameplay clips present"
	)
	anim.free()

	print("\n[MixamoRagdoll]")
	var ragdoll: MixamoRagdoll = MixamoRagdoll.new()
	var rag_ok: bool = ragdoll.setup(swat)
	_assert(rag_ok, "MixamoRagdoll setup succeeded on Swat.fbx")
	_assert(ragdoll.bone_count == 13, "MixamoRagdoll built 13 PhysicalBone3D capsules (got %d)" % ragdoll.bone_count)
	_assert(ragdoll.simulator != null, "PhysicalBoneSimulator3D attached to Skeleton3D")
	_assert(not ragdoll.is_active, "ragdoll starts inactive")
	ragdoll.free()

	swat.free()
