class_name CutawayController
extends Node

## Smooth auto-cutaway fade for upper floors / rooms using GeometryInstance3D.transparency
## so ALL physics collisions stay 100% active while Ghost sees cleanly underneath.

@export var player_path: NodePath
@export var zone_node_paths: Array[NodePath] = []
@export var zone_centers: Array[Vector3] = []
@export var zone_half_extents: Array[Vector3] = []
@export var hide_extra_paths: Array[NodePath] = []
@export var hide_extra_zone_indices: Array[int] = []

var _player: Node3D = null
var _zone_geom_lists: Array = []
var _zone_fades: Array[float] = []
var _extra_nodes: Array[Node3D] = []


func _ready() -> void:
	_player = get_node_or_null(player_path) as Node3D
	for p: NodePath in zone_node_paths:
		var root: Node = get_node_or_null(p)
		var geoms: Array[GeometryInstance3D] = []
		if root != null:
			_collect_geoms(root, geoms)
		_zone_geom_lists.append(geoms)
		_zone_fades.append(0.0)

	for ep: NodePath in hide_extra_paths:
		_extra_nodes.append(get_node_or_null(ep) as Node3D)


func _process(delta: float) -> void:
	if _player == null:
		return
	var pos: Vector3 = _player.global_position
	var count: int = mini(_zone_geom_lists.size(), mini(zone_centers.size(), zone_half_extents.size()))
	var alpha: float = 1.0 - exp(-10.0 * delta)
	var inside_flags: Array[bool] = []

	for i: int in count:
		var c: Vector3 = zone_centers[i]
		var h: Vector3 = zone_half_extents[i]
		var inside: bool = (
			absf(pos.x - c.x) <= h.x
			and absf(pos.y - c.y) <= h.y
			and absf(pos.z - c.z) <= h.z
		)
		inside_flags.append(inside)
		var target_fade: float = 0.90 if inside else 0.0
		_zone_fades[i] = lerpf(_zone_fades[i], target_fade, alpha)
		var geoms: Array[GeometryInstance3D] = _zone_geom_lists[i]
		for g: GeometryInstance3D in geoms:
			if is_instance_valid(g):
				g.transparency = _zone_fades[i]

	for ei: int in mini(_extra_nodes.size(), hide_extra_zone_indices.size()):
		var n: Node3D = _extra_nodes[ei]
		var zi: int = hide_extra_zone_indices[ei]
		if n != null and zi >= 0 and zi < inside_flags.size():
			n.visible = not inside_flags[zi]


func _collect_geoms(n: Node, out: Array[GeometryInstance3D]) -> void:
	if n is GeometryInstance3D:
		out.append(n as GeometryInstance3D)
	for c: Node in n.get_children():
		_collect_geoms(c, out)
