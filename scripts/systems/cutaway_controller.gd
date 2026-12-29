class_name CutawayController
extends Node

## Lightweight room cutaway toggle: fades/hides roof or front wall caps whenever
## the player steps inside an interior zone bounding box.

@export var player_path: NodePath
@export var zone_node_paths: Array[NodePath] = []
@export var zone_centers: Array[Vector3] = []
@export var zone_half_extents: Array[Vector3] = []

var _player: Node3D = null
var _zone_nodes: Array[Node3D] = []


func _ready() -> void:
	_player = get_node_or_null(player_path) as Node3D
	for p: NodePath in zone_node_paths:
		_zone_nodes.append(get_node_or_null(p) as Node3D)


func _process(_delta: float) -> void:
	if _player == null:
		return
	var pos: Vector3 = _player.global_position
	var count: int = mini(_zone_nodes.size(), mini(zone_centers.size(), zone_half_extents.size()))
	for i: int in count:
		var node: Node3D = _zone_nodes[i]
		if node == null:
			continue
		var c: Vector3 = zone_centers[i]
		var h: Vector3 = zone_half_extents[i]
		var inside: bool = (
			absf(pos.x - c.x) <= h.x
			and absf(pos.y - c.y) <= h.y
			and absf(pos.z - c.z) <= h.z
		)
		node.visible = not inside
