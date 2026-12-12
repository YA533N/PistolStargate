class_name LevelNav
extends RefCounted
## Walkable-area map for enemies that path-find (the aliens), so they walk round cover walls and props instead of
## running into them. Baked on demand from the level's own static collision (the world layer), the first time an
## enemy asks for it in a scene, so no level needs a hand-made navigation mesh.

const NODE_NAME := "AutoNavigation"
const AGENT_RADIUS := 0.5


## The level's navigation region, baking it first if needed. Call from inside the scene tree.
static func ensure(context: Node) -> NavigationRegion3D:
	var scene := context.get_tree().current_scene
	var existing := scene.get_node_or_null(NODE_NAME) as NavigationRegion3D
	if existing:
		return existing
	var region := NavigationRegion3D.new()
	region.name = NODE_NAME
	var mesh := NavigationMesh.new()
	mesh.geometry_parsed_geometry_type = NavigationMesh.PARSED_GEOMETRY_STATIC_COLLIDERS
	mesh.geometry_collision_mask = 1
	mesh.agent_radius = AGENT_RADIUS
	mesh.agent_height = 1.6
	mesh.agent_max_climb = 0.4
	mesh.agent_max_slope = 40.0
	mesh.cell_size = 0.25
	mesh.cell_height = 0.25
	mesh.region_min_size = 4.0
	var source := NavigationMeshSourceGeometryData3D.new()
	NavigationServer3D.parse_source_geometry_data(mesh, source, scene)
	NavigationServer3D.bake_from_source_geometry_data(mesh, source)
	region.navigation_mesh = mesh
	scene.add_child(region)
	return region
