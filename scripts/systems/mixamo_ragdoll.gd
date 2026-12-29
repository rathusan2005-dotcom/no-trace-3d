class_name MixamoRagdoll
extends Node

## Builds a procedural Godot 4.8 PhysicalBoneSimulator3D ragdoll on a Mixamo Swat.fbx rig
## using the verified Skeleton3D:mixamorig_* bone hierarchy.
## Self-collision is disabled (Ragdoll layer 8 collides only with World & Cover layers).

const RAGDOLL_COLLISION_LAYER: int = 1 << 7          # Layer 8: Ragdoll
const RAGDOLL_COLLISION_MASK: int = 1 | (1 << 6)     # Layer 1: World | Layer 7: Cover
const SETTLE_DELAY_SEC: float = 3.5

# Verified Mixamo bone segments: bone -> child (for capsule axis & length), radius, mass, swing/twist deg
const BONE_SPECS: Array[Dictionary] = [
	{"bone": "mixamorig_Hips", "child": "mixamorig_Spine1", "radius": 0.145, "mass": 18.0, "swing": 25.0, "twist": 15.0},
	{"bone": "mixamorig_Spine1", "child": "mixamorig_Neck", "radius": 0.145, "mass": 16.0, "swing": 32.0, "twist": 22.0},
	{"bone": "mixamorig_Head", "child": "mixamorig_HeadTop_End", "radius": 0.115, "mass": 5.0, "swing": 38.0, "twist": 30.0},
	{"bone": "mixamorig_LeftArm", "child": "mixamorig_LeftForeArm", "radius": 0.068, "mass": 3.5, "swing": 72.0, "twist": 35.0},
	{"bone": "mixamorig_LeftForeArm", "child": "mixamorig_LeftHand", "radius": 0.056, "mass": 2.5, "swing": 65.0, "twist": 25.0},
	{"bone": "mixamorig_RightArm", "child": "mixamorig_RightForeArm", "radius": 0.068, "mass": 3.5, "swing": 72.0, "twist": 35.0},
	{"bone": "mixamorig_RightForeArm", "child": "mixamorig_RightHand", "radius": 0.056, "mass": 2.5, "swing": 65.0, "twist": 25.0},
	{"bone": "mixamorig_LeftUpLeg", "child": "mixamorig_LeftLeg", "radius": 0.088, "mass": 6.5, "swing": 55.0, "twist": 22.0},
	{"bone": "mixamorig_LeftLeg", "child": "mixamorig_LeftFoot", "radius": 0.068, "mass": 5.0, "swing": 55.0, "twist": 12.0},
	{"bone": "mixamorig_RightUpLeg", "child": "mixamorig_RightLeg", "radius": 0.088, "mass": 6.5, "swing": 55.0, "twist": 22.0},
	{"bone": "mixamorig_RightLeg", "child": "mixamorig_RightFoot", "radius": 0.068, "mass": 5.0, "swing": 55.0, "twist": 12.0},
]

var simulator: PhysicalBoneSimulator3D = null
var skeleton: Skeleton3D = null
var anim_player: AnimationPlayer = null
var is_active: bool = false
var bone_count: int = 0

var _bones_by_name: Dictionary = {}
var _hips_bone: PhysicalBone3D = null
var _settle_timer: float = 0.0
var _settled: bool = false


func setup(character_root: Node) -> bool:
	skeleton = _find_skeleton(character_root)
	if skeleton == null:
		push_error("MixamoRagdoll: No Skeleton3D found under '%s'." % character_root.name)
		return false

	anim_player = _find_animation_player(character_root)

	simulator = PhysicalBoneSimulator3D.new()
	simulator.name = "PhysicalBoneSimulator3D"
	skeleton.add_child(simulator)

	_bones_by_name.clear()
	bone_count = 0

	for spec: Dictionary in BONE_SPECS:
		var bone_name: String = str(spec["bone"])
		var child_name: String = str(spec["child"])
		var b_idx: int = skeleton.find_bone(bone_name)
		var c_idx: int = skeleton.find_bone(child_name)
		if b_idx < 0:
			push_warning("MixamoRagdoll: Bone '%s' not found." % bone_name)
			continue

		var b_rest: Transform3D = skeleton.get_bone_global_rest(b_idx)
		var local_end: Vector3 = Vector3(0.0, 0.24, 0.0)
		if c_idx >= 0:
			var c_rest: Transform3D = skeleton.get_bone_global_rest(c_idx)
			local_end = b_rest.affine_inverse() * c_rest.origin

		var seg_len: float = clampf(local_end.length(), 0.18, 0.52)
		var radius: float = float(spec["radius"])
		var cap_height: float = maxf(seg_len, radius * 2.0 + 0.04)

		var pb: PhysicalBone3D = PhysicalBone3D.new()
		pb.name = "PB_%s" % bone_name
		pb.bone_name = bone_name
		pb.mass = float(spec["mass"])
		pb.linear_damp = 1.4
		pb.angular_damp = 3.0
		pb.friction = 0.85
		pb.bounce = 0.05
		pb.can_sleep = true
		pb.collision_layer = RAGDOLL_COLLISION_LAYER
		pb.collision_mask = RAGDOLL_COLLISION_MASK

		# Orient capsule local +Y axis along the bone->child vector in bone-local space.
		var axis_y: Vector3 = local_end.normalized() if local_end.length_squared() > 0.0001 else Vector3.UP
		var body_basis: Basis = _basis_from_y(axis_y)
		pb.body_offset = Transform3D(body_basis, local_end * 0.5)

		if bone_name != "mixamorig_Hips":
			pb.joint_type = PhysicalBone3D.JOINT_TYPE_CONE
			pb.set("joint_constraints/swing_span", float(spec["swing"]))
			pb.set("joint_constraints/twist_span", float(spec["twist"]))

		var col: CollisionShape3D = CollisionShape3D.new()
		var cap: CapsuleShape3D = CapsuleShape3D.new()
		cap.radius = radius
		cap.height = cap_height
		col.shape = cap
		pb.add_child(col)

		simulator.add_child(pb)
		_bones_by_name[bone_name] = pb
		if bone_name == "mixamorig_Hips":
			_hips_bone = pb
		bone_count += 1

	return bone_count >= 10


func activate(
	impulse_dir: Vector3 = Vector3.FORWARD,
	impulse_strength: float = 38.0,
	zone: AimSolver.FocusZone = AimSolver.FocusZone.CENTER
) -> void:
	if is_active or simulator == null:
		return
	is_active = true
	_settle_timer = 0.0
	_settled = false

	if anim_player != null:
		anim_player.stop()

	simulator.physical_bones_start_simulation()

	var target_bone_name: String = "mixamorig_Spine1"
	if zone == AimSolver.FocusZone.HEAD:
		target_bone_name = "mixamorig_Head"
	elif zone == AimSolver.FocusZone.KNEES:
		target_bone_name = "mixamorig_Hips"

	var dir: Vector3 = impulse_dir.normalized() if impulse_dir.length_squared() > 0.0001 else Vector3.FORWARD
	# Slight upward lift on strong shots helps 2F railing hits tumble naturally.
	if impulse_strength >= 30.0:
		dir = (dir + Vector3(0.0, 0.16, 0.0)).normalized()

	var target_pb: PhysicalBone3D = _bones_by_name.get(target_bone_name) as PhysicalBone3D
	if target_pb != null:
		target_pb.apply_central_impulse(dir * impulse_strength)
	if _hips_bone != null and _hips_bone != target_pb:
		_hips_bone.apply_central_impulse(dir * (impulse_strength * 0.45))


func _process(delta: float) -> void:
	if not is_active or _settled:
		return
	_settle_timer += delta
	if _settle_timer >= SETTLE_DELAY_SEC:
		_settled = true
		# Damp any tiny residual jitter so bodies sleep cleanly without snapping back to T-pose.
		for pb_obj: Variant in _bones_by_name.values():
			var pb: PhysicalBone3D = pb_obj as PhysicalBone3D
			if pb != null:
				pb.linear_velocity = Vector3.ZERO
				pb.angular_velocity = Vector3.ZERO
				pb.linear_damp = 8.0
				pb.angular_damp = 10.0


func get_hips_world_position() -> Vector3:
	if is_active and is_instance_valid(_hips_bone):
		return _hips_bone.global_position
	if is_instance_valid(skeleton):
		return skeleton.global_position + Vector3(0.0, 0.96, 0.0)
	return Vector3.ZERO


func _basis_from_y(y_axis: Vector3) -> Basis:
	var y: Vector3 = y_axis.normalized()
	var ref: Vector3 = Vector3.FORWARD if absf(y.dot(Vector3.FORWARD)) < 0.9 else Vector3.RIGHT
	var x: Vector3 = ref.cross(y).normalized()
	var z: Vector3 = x.cross(y).normalized()
	return Basis(x, y, z)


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
