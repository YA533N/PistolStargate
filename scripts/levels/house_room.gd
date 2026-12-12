class_name HouseRoom
## Dresses The House, the Arena's final room, as the Pit Boss's table: the floor becomes a giant roulette wheel
## (shaders/roulette_wheel.gdshader) with a glowing gold rim, the card tables go (the boss rides the rim and
## charges across the wheel), the four gold pillars move in round the hub as cover, and the room is lit red and
## gold from above. Built in code from Arena._ready so the scene file stays Yaseen's layout.

const WHEEL_SHADER := preload("res://shaders/roulette_wheel.gdshader")
## The wheel's centre is the boss spawn (the middle of The House).
const WHEEL_RADIUS := 15.2
## Where the pillars stand: round the hub, on the diagonals, so the charge lanes past them stay open.
const PILLAR_RADIUS := 6.0


static func build(level: Node3D, center: Vector3) -> void:
	var art := level.get_node_or_null("ArtPass")
	if art == null:
		return
	var dressing := art.get_node_or_null("VaultDressing")
	if dressing:
		var pillar_index := 0
		for child in dressing.get_children():
			if String(child.name).begins_with("VaultTable"):
				# Out of the tree now, so the navigation bake that follows doesn't see them.
				dressing.remove_child(child)
				child.queue_free()
			elif String(child.name).begins_with("VaultPillar") and child is Node3D:
				var angle := PI * 0.25 + pillar_index * PI * 0.5
				(child as Node3D).global_position = center + Vector3(cos(angle), 0.0, sin(angle)) * PILLAR_RADIUS
				pillar_index += 1
	var glow := art.get_node_or_null("Lights/VaultGlow") as OmniLight3D
	if glow:
		glow.light_color = Color(1.0, 0.55, 0.3)
		glow.light_energy = 2.2
		glow.omni_range = 20.0

	var root := Node3D.new()
	root.name = "HouseRoom"
	level.add_child(root)
	root.global_position = center

	var wheel := MeshInstance3D.new()
	wheel.name = "RouletteWheel"
	var plane := PlaneMesh.new()
	plane.size = Vector2.ONE * WHEEL_RADIUS * 2.0
	var material := ShaderMaterial.new()
	material.shader = WHEEL_SHADER
	plane.material = material
	wheel.mesh = plane
	wheel.position.y = 0.03   # just above the vault carpet
	wheel.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.add_child(wheel)

	# A neon gold ring standing on the rim, so the wheel's edge reads from any camera angle.
	var rim := MeshInstance3D.new()
	rim.name = "RimRing"
	var torus := TorusMesh.new()
	torus.inner_radius = WHEEL_RADIUS - 0.12
	torus.outer_radius = WHEEL_RADIUS + 0.12
	torus.rings = 96
	torus.ring_segments = 8
	var rim_material := StandardMaterial3D.new()
	rim_material.albedo_color = Color(1.0, 0.74, 0.3)
	rim_material.emission_enabled = true
	rim_material.emission = Color(1.0, 0.7, 0.28)
	rim_material.emission_energy_multiplier = 3.0
	rim_material.metallic = 1.0
	rim_material.roughness = 0.3
	torus.material = rim_material
	rim.mesh = torus
	rim.position.y = 0.1
	rim.scale = Vector3(1.0, 0.5, 1.0)
	rim.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.add_child(rim)

	# Red pools round the rim and a gold key light over the hub.
	for i in 4:
		var angle := i * PI * 0.5
		var red := OmniLight3D.new()
		red.light_color = Color(1.0, 0.12, 0.1)
		red.light_energy = 2.4
		red.omni_range = 9.0
		red.position = Vector3(cos(angle), 0.0, sin(angle)) * (WHEEL_RADIUS - 2.0) + Vector3.UP * 3.0
		root.add_child(red)
	var key := SpotLight3D.new()
	key.light_color = Color(1.0, 0.85, 0.55)
	key.light_energy = 3.5
	key.spot_range = 16.0
	key.spot_angle = 38.0
	key.position = Vector3.UP * 12.0
	key.rotation_degrees = Vector3(-90, 0, 0)
	key.shadow_enabled = true
	root.add_child(key)
