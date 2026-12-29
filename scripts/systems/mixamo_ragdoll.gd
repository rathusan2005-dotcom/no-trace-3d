class_name MixamoRagdoll
extends Node

## Builds a stable procedural Godot 4.8 PhysicalBoneSimulator3D ragdoll on a Mixamo
## Swat.fbx rig using JOINT_TYPE_PIN (zero conflicting rest-axis twist torque),
## contiguous core bones, inset non-overlapping capsules, World-only collision mask,
## weighty damping, and grounded tactical impulses (no upward launch or flying).

const RAGDOLL_COLLISION_LAYER: int = 1 << 7   # Layer 8: Ragdoll
const RAGDOLL_COLLISION_MASK: int = 1         # Layer 1: World only (floors, walls, catwalk)
const SETTLE_DELAY_SEC: float = 2.6

# Contiguous Mixamo bone chain with inset capsules so feet/limbs never overlap floor on frame 1.
const BONE_SPECS: Array[Dictionary] = [
	{"bone": "mixamorig_Hips", "child": "mixamorig_Spine", "radius": 0.125, "mass": 18.0, "inset": 0.85},
	{"bone": "mixamorig_Spine", "child": "mixamorig_Spine1", "radius": 0.120, "mass": 10.0, "inset": 0.85},
	{"bone": "mixamorig_Spine1", "child": "mixamorig_Spine2", "radius": 0.125, "mass": 12.0, "inset": 0.85},
	{"bone": "mixamorig_Spine2", "child": "mixamorig_Neck", "radius": 0.125, "mass": 10.0, "inset": 0.85},
	{"bone": "mixamorig_Head", "child": "mixamorig_HeadTop_End", "radius": 0.095, "mass": 4.5, "inset": 0.82},
	{"bone": "mixamorig_LeftArm", "child": "mixamorig_LeftForeArm", "radius": 0.055, "mass": 3.0, "inset": 0.84},
	{"bone": "mixamorig_LeftForeArm", "child": "mixamorig_LeftHand", "radius": 0.048, "mass": 2.2, "inset": 0.84},
	{"bone": "mixamorig_RightArm", "child": "mixamorig_RightForeArm", "radius": 0.055, "mass": 3.0, "inset": 0.84},
	{"bone": "mixamorig_RightForeArm", "child": "mixamorig_RightHand", "radius": 0.048, "mass": 2.2, "inset": 0.84},
	{"bone": "mixamorig_LeftUpLeg", "child": "mixamorig_LeftLeg", "radius": 0.075, "mass": 6.0, "inset": 0.84},
	{"bone": "mixamorig_LeftLeg", "child": "mixamorig_LeftFoot", "radius": 0.058, "mass": 4.5, "inset": 0.72},
	{"bone": "mixamorig_RightUpLeg", "child": "mixamorig_RightLeg", "radius": 0.075, "mass": 6.0, "inset": 0.84},
	{"bone": "mixamorig_RightLeg", "child": "mixamorig_RightFoot", "radius": 0.058, "mass": 4.5, "inset": 0.72},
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
		var local_end: Vector3 = Vector3(0.0, 0.22, 0.0)
		if c_idx >= 0:
			var c_rest: Transform3D = skeleton.get_bone_global_rest(c_idx)
			local_end = b_rest.affine_inverse() * c_rest.origin

		var inset: float = float(spec["inset"])
		var radius: float = float(spec["radius"])
		var seg_len: float = clampf(local_end.length() * inset, 0.14, 0.42)
		var cap_height: float = maxf(seg_len, radius * 2.0 + 0.02)

		var pb: PhysicalBone3D = PhysicalBone3D.new()
		pb.name = "PB_%s" % bone_name
		pb.bone_name = bone_name
		pb.mass = float(spec["mass"])
		pb.gravity_scale = 1.45
		pb.linear_damp = 1.35
		pb.angular_damp = 3.8
		pb.friction = 0.88
		pb.bounce = 0.0
		pb.can_sleep = true
		pb.collision_layer = RAGDOLL_COLLISION_LAYER
		pb.collision_mask = RAGDOLL_COLLISION_MASK

		# Orient capsule local +Y axis along the bone->child vector in bone-local space.
		var axis_y: Vector3 = local_end.normalized() if local_end.length_squared() > 0.0001 else Vector3.UP
		var body_basis: Basis = _basis_from_y(axis_y)
		var center_offset: Vector3 = local_end * (0.45 if bone_name.ends_with("Leg") and not bone_name.ends_with("UpLeg") else 0.5)
		pb.body_offset = Transform3D(body_basis, center_offset)

		# Ball-and-socket pin joint prevents conflicting Mixamo rest-axis cone explosions.
		if bone_name != "mixamorig_Hips":
			pb.joint_type = PhysicalBone3D.JOINT_TYPE_PIN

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
	kick_speed: float = 1.6,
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

	# Mass-independent initial velocity kick so the ~84 kg rig gets crisp, predictable
	# knockback (.45 throws ~1.0-1.5m back; 9MM gives a tight ~0.3-0.5m slump; zero launch).
	var clamped_speed: float = clampf(kick_speed, 0.0, 6.0)
	var flat_dir: Vector3 = Vector3(impulse_dir.x, -0.08, impulse_dir.z)
	if flat_dir.length_squared() < 0.0001:
		flat_dir = Vector3(0.0, -0.08, 1.0)
	flat_dir = flat_dir.normalized()

	var target_bone_name: String = "mixamorig_Spine1"
	if zone == AimSolver.FocusZone.HEAD:
		target_bone_name = "mixamorig_Head"
	elif zone == AimSolver.FocusZone.KNEES:
		target_bone_name = "mixamorig_Hips"

	for bone_key: Variant in _bones_by_name.keys():
		var bname: String = str(bone_key)
		var pb: PhysicalBone3D = _bones_by_name[bone_key] as PhysicalBone3D
		if pb == null:
			continue
		var mult: float = 0.65
		if bname == target_bone_name:
			mult = 1.25
		elif bname == "mixamorig_Hips" or bname.begins_with("mixamorig_Spine"):
			mult = 0.98
		pb.linear_velocity = flat_dir * (clamped_speed * mult)


func _process(delta: float) -> void:
	if not is_active or _settled:
		return
	_settle_timer += delta
	if _settle_timer >= SETTLE_DELAY_SEC:
		_settled = true
		for pb_obj: Variant in _bones_by_name.values():
			var pb: PhysicalBone3D = pb_obj as PhysicalBone3D
			if pb != null:
				pb.linear_velocity = Vector3.ZERO
				pb.angular_velocity = Vector3.ZERO
				pb.linear_damp = 10.0
				pb.angular_damp = 12.0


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
