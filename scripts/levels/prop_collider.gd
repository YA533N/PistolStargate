class_name PropCollider
extends Node3D
## Makes an imported prop solid. The Poly Haven models (barriers, tyres, bins, bags, boxes, generators, shrubs, fences,
## floodlights) come without collision, so the player walked through them. Put this script on the root of a placed
## model: on _ready it adds a StaticBody3D on the world layer with one box per mesh, sized from that mesh's bounds
## (a shrub file holds several bushes, a floodlight several parts, so one box round the whole model would be too big).
## Code can call build() for a model that already has a script (Patron puts a cylinder round each casino guest).

## Boxes are shrunk across (not in height) by this factor, so the player can brush past the soft edges of irregular
## shapes (bags, bushes) instead of bumping into air.
@export_range(0.1, 1.0) var footprint := 0.85


func _ready() -> void:
	build(self, footprint)


## Adds the collision body under root and returns it. radius > 0: one upright cylinder of that radius, as tall as the
## model (people, whose skinned meshes don't fit a box). Otherwise one box per mesh, shrunk across by footprint.
static func build(root: Node3D, footprint := 0.85, radius := 0.0) -> StaticBody3D:
	var body := StaticBody3D.new()
	body.name = "PropCollision"
	body.collision_layer = 1
	body.collision_mask = 0
	if radius > 0.0:
		var bounds := WeaponData.mesh_bounds(root)
		var cylinder := CylinderShape3D.new()
		cylinder.radius = radius
		cylinder.height = maxf(bounds.size.y, 0.2)
		var center := bounds.get_center()
		_add_shape(body, cylinder, Vector3(center.x, bounds.position.y + cylinder.height / 2, center.z))
	else:
		for node in root.find_children("*", "MeshInstance3D", true, false):
			var box := _bounds_in(root, node as MeshInstance3D)
			if box.size.length() < 0.05:
				continue
			var shape := BoxShape3D.new()
			shape.size = Vector3(maxf(box.size.x * footprint, 0.05), maxf(box.size.y, 0.05), maxf(box.size.z * footprint, 0.05))
			_add_shape(body, shape, box.get_center())
	root.add_child(body)
	return body


static func _add_shape(body: StaticBody3D, shape: Shape3D, at: Vector3) -> void:
	var collision := CollisionShape3D.new()
	collision.shape = shape
	collision.position = at
	body.add_child(collision)


static func _bounds_in(root: Node3D, mesh_instance: MeshInstance3D) -> AABB:
	var to_root := Transform3D.IDENTITY
	var walker: Node = mesh_instance
	while walker != root and walker is Node3D:
		to_root = (walker as Node3D).transform * to_root
		walker = walker.get_parent()
	return to_root * mesh_instance.get_aabb()
