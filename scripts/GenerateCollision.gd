@tool
extends EditorScript

func _run():
	var selection = EditorInterface.get_selection().get_selected_nodes()
	for node in selection:
		if node is Node3D:
			# Look inside the node to find the actual mesh
			var mesh_instance = _find_mesh(node)
			if mesh_instance and mesh_instance.mesh:
				# Check if it already has collision so we don't duplicate
				var has_body = false
				for child in node.get_children():
					if child is StaticBody3D:
						has_body = true
						break
				
				if not has_body:
					var body = StaticBody3D.new()
					var shape = CollisionShape3D.new()
					var box = BoxShape3D.new()
					
					# Size the box perfectly to the model
					var aabb = mesh_instance.get_aabb()
					box.size = aabb.size
					shape.shape = box
					shape.position = aabb.get_center() 
					
					body.add_child(shape)
					node.add_child(body)
					
					# Set owner so it saves to your scene
					body.owner = EditorInterface.get_edited_scene_root()
					shape.owner = EditorInterface.get_edited_scene_root()

func _find_mesh(node):
	if node is MeshInstance3D:
		return node
	for child in node.get_children():
		var result = _find_mesh(child)
		if result:
			return result
	return null
