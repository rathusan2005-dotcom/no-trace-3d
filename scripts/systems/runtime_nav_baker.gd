class_name RuntimeNavBaker
extends NavigationRegion3D

## Builds a NavigationMesh automatically at runtime so 1F yard, west breaker room,
## east stairs, and 2F catwalk/security office are immediately navigable on Cmd+B.

@export var agent_radius: float = 0.50
@export var agent_height: float = 1.75
@export var agent_max_climb: float = 0.50
@export var agent_max_slope: float = 42.0
@export var auto_bake_on_ready: bool = true


func _ready() -> void:
	_ensure_nav_mesh()
	if auto_bake_on_ready:
		call_deferred("_bake_safe")


func _ensure_nav_mesh() -> void:
	if navigation_mesh == null:
		var nm: NavigationMesh = NavigationMesh.new()
		nm.agent_radius = agent_radius
		nm.agent_height = agent_height
		nm.agent_max_climb = agent_max_climb
		nm.agent_max_slope = agent_max_slope
		nm.cell_size = 0.25
		nm.cell_height = 0.25
		nm.geometry_parsed_geometry_type = NavigationMesh.PARSED_GEOMETRY_STATIC_COLLIDERS
		nm.geometry_collision_mask = 1
		navigation_mesh = nm


func bake_now() -> void:
	_ensure_nav_mesh()
	if navigation_mesh.get_polygon_count() == 0:
		bake_navigation_mesh(false)


func _bake_safe() -> void:
	# Skip redundant expensive bake if already populated in editor.
	bake_now()
