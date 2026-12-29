class_name MixamoAnimator
extends Node

## Loads curated Mixamo FBX animations into an AnimationLibrary bound to a Swat.fbx rig,
## strips horizontal X/Z Hips root-motion drift for in-place movement, and exposes smooth
## state-based playback.

const LIB_NAME: String = "mixamo"

const CLIP_DEFS: Dictionary = {
	"idle_holstered": {
		"path": "res://assets/models/characters/Breathing Idle.fbx",
		"loop": true,
		"strip_xz": true,
	},
	"idle_pistol": {
		"path": "res://assets/models/characters/Pistol_Handgun Locomotion Pack/pistol idle.fbx",
		"loop": true,
		"strip_xz": true,
	},
	"walk_pistol": {
		"path": "res://assets/models/characters/Pistol_Handgun Locomotion Pack/pistol walk.fbx",
		"loop": true,
		"strip_xz": true,
	},
	"walk_back_pistol": {
		"path": "res://assets/models/characters/Pistol_Handgun Locomotion Pack/pistol walk backward.fbx",
		"loop": true,
		"strip_xz": true,
	},
	"strafe_pistol": {
		"path": "res://assets/models/characters/Pistol_Handgun Locomotion Pack/pistol strafe.fbx",
		"loop": true,
		"strip_xz": true,
	},
	"run_pistol": {
		"path": "res://assets/models/characters/Pistol_Handgun Locomotion Pack/pistol run.fbx",
		"loop": true,
		"strip_xz": true,
	},
	"crouch_idle": {
		"path": "res://assets/models/characters/Crouching Idle.fbx",
		"loop": true,
		"strip_xz": true,
	},
	"crouch_walk": {
		"path": "res://assets/models/characters/Crouched Walking.fbx",
		"loop": true,
		"strip_xz": true,
	},
	"kneel_pistol": {
		"path": "res://assets/models/characters/Pistol_Handgun Locomotion Pack/pistol kneeling idle.fbx",
		"loop": true,
		"strip_xz": true,
	},
	"takedown": {
		"path": "res://assets/models/characters/Double Leg Takedown - Attacker.fbx",
		"loop": false,
		"strip_xz": true,
	},
	"electrocuted": {
		"path": "res://assets/models/characters/Being Electrocuted.fbx",
		"loop": false,
		"strip_xz": true,
	},
	"dying": {
		"path": "res://assets/models/characters/Dying.fbx",
		"loop": false,
		"strip_xz": false,
	},
}

var anim_player: AnimationPlayer = null
var skeleton: Skeleton3D = null
var current_state: String = ""
var loaded_clip_count: int = 0


func setup(character_root: Node) -> bool:
	skeleton = _find_skeleton(character_root)
	if skeleton == null:
		push_error("MixamoAnimator: No Skeleton3D found under '%s'." % character_root.name)
		return false

	anim_player = _find_animation_player(character_root)
	if anim_player == null:
		anim_player = AnimationPlayer.new()
		anim_player.name = "AnimationPlayer"
		character_root.add_child(anim_player)

	var skel_rel_path: String = str(character_root.get_path_to(skeleton))
	var lib: AnimationLibrary = AnimationLibrary.new()
	loaded_clip_count = 0

	for state_key: String in CLIP_DEFS.keys():
		var def: Dictionary = CLIP_DEFS[state_key]
		var clip_path: String = def["path"]
		if not ResourceLoader.exists(clip_path):
			push_warning("MixamoAnimator: Missing clip '%s'" % clip_path)
			continue
		var ps: PackedScene = load(clip_path) as PackedScene
		if ps == null:
			push_warning("MixamoAnimator: Could not load PackedScene '%s'" % clip_path)
			continue
		var temp_inst: Node = ps.instantiate()
		var src_ap: AnimationPlayer = _find_animation_player(temp_inst)
		if src_ap == null:
			temp_inst.free()
			continue
		var src_anim: Animation = _pick_primary_animation(src_ap)
		if src_anim == null:
			temp_inst.free()
			continue

		var anim_copy: Animation = src_anim.duplicate(true) as Animation
		_remap_and_clean_tracks(anim_copy, skel_rel_path, bool(def["strip_xz"]))
		anim_copy.loop_mode = Animation.LOOP_LINEAR if bool(def["loop"]) else Animation.LOOP_NONE
		lib.add_animation(state_key, anim_copy)
		loaded_clip_count += 1
		temp_inst.free()

	if anim_player.has_animation_library(LIB_NAME):
		anim_player.remove_animation_library(LIB_NAME)
	anim_player.add_animation_library(LIB_NAME, lib)
	return loaded_clip_count > 0


func play_state(state_name: String, blend_sec: float = 0.14, speed_scale: float = 1.0, force_restart: bool = false) -> void:
	if anim_player == null:
		return
	var full_name: String = "%s/%s" % [LIB_NAME, state_name]
	if not anim_player.has_animation(full_name):
		return
	if not force_restart and current_state == state_name and anim_player.is_playing():
		anim_player.speed_scale = speed_scale
		return
	current_state = state_name
	anim_player.speed_scale = speed_scale
	anim_player.play(full_name, blend_sec)


func get_loaded_states() -> Array[String]:
	var out: Array[String] = []
	if anim_player == null or not anim_player.has_animation_library(LIB_NAME):
		return out
	var lib: AnimationLibrary = anim_player.get_animation_library(LIB_NAME)
	for anim_name: StringName in lib.get_animation_list():
		out.append(String(anim_name))
	return out


func _pick_primary_animation(src_ap: AnimationPlayer) -> Animation:
	for anim_name: String in src_ap.get_animation_list():
		if anim_name != "RESET":
			return src_ap.get_animation(anim_name)
	return null


func _remap_and_clean_tracks(anim: Animation, skel_rel_path: String, strip_xz: bool) -> void:
	var track_count: int = anim.get_track_count()
	for ti: int in track_count:
		var track_path: NodePath = anim.track_get_path(ti)
		var subnames: String = str(track_path.get_concatenated_subnames())
		if subnames.is_empty():
			continue
		var new_path: NodePath = NodePath("%s:%s" % [skel_rel_path, subnames])
		anim.track_set_path(ti, new_path)

		if strip_xz and "Hips" in subnames and anim.track_get_type(ti) == Animation.TYPE_POSITION_3D:
			var key_count: int = anim.track_get_key_count(ti)
			for ki: int in key_count:
				var pos: Vector3 = anim.track_get_key_value(ti, ki)
				anim.track_set_key_value(ti, ki, Vector3(0.0, pos.y, 0.0))


func _find_skeleton(n: Node) -> Skeleton3D:
	if n is Skeleton3D:
		return n as Skeleton3D
	for c: Node in n.get_children():
		var found: Skeleton3D = _find_skeleton(c)
		if found != null:
			return found
	return null


func _find_animation_player(n: Node) -> AnimationPlayer:
	if n is AnimationPlayer:
		return n as AnimationPlayer
	for c: Node in n.get_children():
		var found: AnimationPlayer = _find_animation_player(c)
		if found != null:
			return found
	return null
