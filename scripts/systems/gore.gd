class_name Gore
## Blood (aliens and anything living) and oil (robots) on the floor, as decals that stay for the rest of the
## level. Enemy calls on_hit() when it takes damage and on_death() when it dies; its `gore` property picks
## "blood", "oil" or "none".
## The splatters are built by tools/textures/blood_decals.py: a wet, glossy pool with a darker drying rim,
## streaks thrown out the way the blood flew, and droplets. A death pool spreads out over a second, as a real one
## does; a burst of droplets flies off the body first.

## Splatters kept in a level; past this the oldest fade away.
const MAX_DECALS := 120
const TEXTURE_DIR := "res://assets/textures/gore/"
const POOLS := {"blood": ["pool_0", "pool_1", "pool_2", "pool_3"], "oil": ["oil_0", "oil_1"]}
const SPRAYS := ["spray_0", "spray_1", "spray_2", "spray_3"]
const DROPLET_COLORS := {"blood": Color(0.32, 0.01, 0.01), "oil": Color(0.03, 0.025, 0.02)}

static var _decals: Array[Decal] = []
static var _textures := {}
static var _droplet_meshes := {}


## A small splash under it, for some hits (more often for heavy ones).
static func on_hit(enemy: Enemy, amount: int) -> void:
	if enemy.gore == "none" or not enemy.is_inside_tree() or enemy.is_dead():
		return
	if randf() > 0.3 + amount * 0.012:
		return
	var offset := Vector3(randf_range(-0.6, 0.6), 0, randf_range(-0.6, 0.6))
	splat(enemy, enemy.global_position + offset, SPRAYS.pick_random(), randf_range(0.9, 1.5), enemy.gore, 0.15)
	droplets(enemy, enemy.global_position + Vector3.UP * 1.0, enemy.gore, 8)


## A pool where it fell, sized to the body, and a burst of droplets.
static func on_death(enemy: Enemy) -> void:
	if enemy.gore == "none" or not enemy.is_inside_tree():
		return
	var size := 2.4
	if enemy.tier != Enemy.Tier.NORMAL:
		size = 3.6
	var pools: Array = POOLS.get(enemy.gore, POOLS["blood"])
	splat(enemy, enemy.global_position, pools.pick_random(), size * randf_range(0.85, 1.15), enemy.gore, 1.1)
	if enemy.gore == "blood":
		# A couple of extra splashes round the pool, thrown off as it went down.
		for i in 2:
			var a := randf() * TAU
			splat(enemy, enemy.global_position + Vector3(cos(a), 0, sin(a)) * randf_range(0.9, 1.6),
				SPRAYS.pick_random(), randf_range(0.8, 1.3), "blood", 0.2)
	droplets(enemy, enemy.global_position + Vector3.UP * 0.9, enemy.gore, 22)


## Puts one splatter (texture name from tools/textures/blood_decals.py) on the floor under position, size metres
## across, growing to full size over spread_time seconds. Returns the decal (null if there's no floor below).
static func splat(context: Node, position: Vector3, texture: String, size: float, style := "blood", spread_time := 0.0) -> Decal:
	var floor_y := _floor_below(context, position)
	if is_nan(floor_y):
		return null
	var decal := Decal.new()
	decal.texture_albedo = _texture(texture, "albedo")
	decal.texture_normal = _texture(texture, "normal")
	decal.texture_orm = _texture(texture, "orm")
	decal.normal_fade = 0.5
	decal.upper_fade = 0.15
	decal.lower_fade = 0.15
	decal.cull_mask = 1
	if style == "oil":
		decal.albedo_mix = 1.0
	decal.size = Vector3(size, 0.7, size)
	_root(context).add_child(decal)
	decal.global_position = Vector3(position.x, floor_y, position.z)
	decal.rotation.y = randf() * TAU
	if spread_time > 0.0:
		decal.size = Vector3(size * 0.35, 0.7, size * 0.35)
		decal.create_tween().tween_property(decal, "size", Vector3(size, 0.7, size), spread_time) \
			.set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	_remember(decal)
	return decal


## Droplets flying off and falling (a one-shot particle burst that frees itself).
static func droplets(context: Node, position: Vector3, style: String, amount: int) -> void:
	var particles := CPUParticles3D.new()
	particles.one_shot = true
	particles.emitting = false
	particles.amount = amount
	particles.lifetime = 0.8
	particles.explosiveness = 0.95
	particles.direction = Vector3.UP
	particles.spread = 70.0
	particles.initial_velocity_min = 2.0
	particles.initial_velocity_max = 5.5
	particles.gravity = Vector3(0, -20, 0)
	particles.scale_amount_min = 0.5
	particles.scale_amount_max = 1.4
	particles.mesh = _droplet(style)
	_root(context).add_child(particles)
	particles.global_position = position
	particles.emitting = true
	particles.get_tree().create_timer(1.3).timeout.connect(particles.queue_free)


## Clears the record of splatters (they belong to the scene and go with it).
static func clear() -> void:
	_decals.clear()


static func _remember(decal: Decal) -> void:
	# Splatters from a previous scene are already freed: keep only live ones. (filter() would return an untyped
	# Array, which can't be assigned to Array[Decal].)
	var live: Array[Decal] = []
	for old_decal in _decals:
		if is_instance_valid(old_decal):
			live.append(old_decal)
	_decals = live
	_decals.append(decal)
	while _decals.size() > MAX_DECALS:
		var old: Decal = _decals.pop_front()
		var fade := old.create_tween()
		fade.tween_property(old, "modulate:a", 0.0, 1.5)
		fade.tween_callback(old.queue_free)


static func _floor_below(context: Node, position: Vector3) -> float:
	var node := context as Node3D
	if node == null or not node.is_inside_tree():
		return NAN
	var query := PhysicsRayQueryParameters3D.create(position + Vector3.UP * 0.6, position + Vector3.DOWN * 4.0, 1)
	var hit := node.get_world_3d().direct_space_state.intersect_ray(query)
	return NAN if hit.is_empty() else (hit.position as Vector3).y


static func _texture(name: String, map: String) -> Texture2D:
	var key := name + "_" + map
	if not _textures.has(key):
		_textures[key] = load(TEXTURE_DIR + key + ".png")
	return _textures[key]


static func _droplet(style: String) -> SphereMesh:
	if not _droplet_meshes.has(style):
		var mesh := SphereMesh.new()
		mesh.radius = 0.035
		mesh.height = 0.07
		mesh.radial_segments = 6
		mesh.rings = 3
		var material := StandardMaterial3D.new()
		material.albedo_color = DROPLET_COLORS.get(style, DROPLET_COLORS["blood"])
		material.roughness = 0.15
		material.metallic_specular = 0.8
		mesh.material = material
		_droplet_meshes[style] = mesh
	return _droplet_meshes[style]


static func _root(context: Node) -> Node:
	return context.get_tree().current_scene
