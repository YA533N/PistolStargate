class_name Breakable
extends StaticBody3D
## A crate or barrel that smashes when it's shot (it has a Health, so bullets damage it like an enemy) or when the
## player dashes into it. It bursts into tumbling pieces and sometimes drops chips (and, rarely, a relic).
## Put the model (or any visuals) under this node with a CollisionShape3D; everything visible is hidden when it
## breaks. Smashed boxes come back the next time the scene loads.

signal smashed

@export var max_health := 15
## Chips dropped: a random amount in this range (0 means sometimes nothing).
@export var chip_drop := Vector2i(0, 4)
@export_range(0.0, 1.0) var relic_chance := 0.04
## Colour of the flying pieces.
@export var debris_color := Color(0.5, 0.33, 0.18)
## Size of the box, for the pieces and the dash check.
@export var size := Vector3(1, 1, 1)

var broken := false

var _health: Health
var _dash_area: Area3D
## The model(s) under this node: hidden when it breaks, squashed a little when hit.
var _visuals: Array[Node3D] = []
var _base_scales: Array[Vector3] = []


func _ready() -> void:
	add_to_group("breakables")
	for child in get_children():
		if child is Node3D and not child is CollisionShape3D:
			_visuals.append(child)
			_base_scales.append((child as Node3D).scale)
	_health = get_node_or_null("Health") as Health
	if _health == null:
		_health = Health.new()
		_health.name = "Health"
		_health.max_health = max_health
		add_child(_health)
	_health.died.connect(smash)
	_health.damaged.connect(func(_amount: int, _kind: Health.Kind) -> void: _wobble())
	# A slightly bigger area than the box, to notice a dashing player touching it.
	_dash_area = Area3D.new()
	_dash_area.collision_layer = 0
	_dash_area.collision_mask = 2
	_dash_area.monitorable = false
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = size + Vector3(0.5, 0.2, 0.5)
	shape.shape = box
	shape.position.y = size.y * 0.5
	_dash_area.add_child(shape)
	add_child(_dash_area)


func _physics_process(_delta: float) -> void:
	if broken:
		return
	for body in _dash_area.get_overlapping_bodies():
		var player := body as Player
		if player and player.is_dashing():
			smash()
			return


## Breaks the box: pieces fly, the box disappears and maybe drops loot.
func smash() -> void:
	if broken:
		return
	broken = true
	collision_layer = 0
	collision_mask = 0
	for visual in _visuals:
		visual.visible = false
	var center := global_position + Vector3.UP * size.y * 0.5
	Effects.flash(self, center, debris_color.lightened(0.5), 1.2, 0.2)
	Effects.shake(self, 0.12)
	AudioManager.play_sfx("shotgun_reload", -8.0)
	_spawn_pieces(center)
	var chips := randi_range(chip_drop.x, chip_drop.y)
	if chips > 0:
		Loot.spawn_item(self, LootPickup.Kind.MONEY, chips, center, Loot.landing_spot(self, global_position, 0.4, 1.4))
	if randf() < relic_chance:
		Loot.spawn_item(self, LootPickup.Kind.RELIC, 1, center, Loot.landing_spot(self, global_position, 0.4, 1.4))
	smashed.emit()


func _wobble() -> void:
	for i in _visuals.size():
		var visual := _visuals[i]
		var base := _base_scales[i]
		var tween := create_tween()
		tween.tween_property(visual, "scale", base * Vector3(1.08, 0.9, 1.08), 0.05)
		tween.tween_property(visual, "scale", base, 0.1)


## Eight tumbling planks that bounce on the floor and shrink away.
func _spawn_pieces(center: Vector3) -> void:
	var material := StandardMaterial3D.new()
	material.albedo_color = debris_color
	material.roughness = 0.9
	var root := get_tree().current_scene
	for i in 8:
		var piece := RigidBody3D.new()
		piece.collision_layer = 0
		piece.collision_mask = 1
		var piece_size := Vector3(randf_range(0.25, 0.55), randf_range(0.06, 0.12), randf_range(0.12, 0.25)) * maxf(size.x, 0.6)
		var mesh := MeshInstance3D.new()
		var box := BoxMesh.new()
		box.size = piece_size
		box.material = material
		mesh.mesh = box
		piece.add_child(mesh)
		var shape := CollisionShape3D.new()
		var box_shape := BoxShape3D.new()
		box_shape.size = piece_size
		shape.shape = box_shape
		piece.add_child(shape)
		root.add_child(piece)
		piece.global_position = center + Vector3(randf_range(-0.3, 0.3), randf_range(-0.2, 0.3), randf_range(-0.3, 0.3))
		piece.rotation = Vector3(randf() * TAU, randf() * TAU, randf() * TAU)
		var out := Vector3(randf_range(-1, 1), 0, randf_range(-1, 1)).normalized()
		piece.linear_velocity = out * randf_range(2.5, 5.0) + Vector3.UP * randf_range(3.0, 5.5)
		piece.angular_velocity = Vector3(randf_range(-12, 12), randf_range(-12, 12), randf_range(-12, 12))
		var tween := piece.create_tween()
		tween.tween_interval(1.8 + randf() * 0.6)
		tween.tween_property(mesh, "scale", Vector3.ONE * 0.01, 0.35)
		tween.tween_callback(piece.queue_free)
