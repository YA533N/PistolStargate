class_name Player
extends CharacterBody3D


signal dash_charges_changed(charges: int, max_charges: int)

@export_group("Movement")
## Metres per second. Placeholder.
@export var move_speed := 8.0
@export var ground_acceleration := 70.0
@export var air_acceleration := 35.0

@export_group("Jump")
## Placeholder. With gravity 24 this gives a jump height of about 1.3 m.
@export var jump_velocity := 8.0
@export var gravity := 24.0
@export var max_fall_speed := 30.0

@export_group("Dash")
## GDD: 2 grid units, any direction, on the ground or in the air.
@export var dash_distance_grid := 2.0
@export var dash_duration := 0.12
## Placeholder.
@export var dash_cooldown := 0.6
## GDD: one charge.
@export var max_dash_charges := 1
## Placeholder: invincibility frames for the whole dash.
@export var dash_invulnerable := true

@export_group("Slide")
## Starting speed of a slide. It fades out over the slide. Placeholder.
@export var slide_speed := 14.0
## Placeholder.
@export var slide_duration := 0.5

@export_group("Grapple")
## Max distance to a grapple point. Placeholder.
@export var grapple_range := 20.0
## Sideways push from WASD while swinging. Placeholder.
@export var swing_acceleration := 30.0
## How fast the rope shortens while held, in metres per second. Placeholder.
@export var reel_speed := 3.0
## The rope never reels in shorter than this. Placeholder.
@export var min_rope_length := 1.5
## How strongly a stretched rope pulls you back in. Placeholder.
@export var rope_stiffness := 10.0
## Fraction of speed lost per second while swinging. Placeholder.
@export var rope_drag := 0.3

## Falling below this height respawns the player at their start point.
@export var kill_height := -20.0

## How near the cursor (in screen pixels at 1080p, beyond the body's edge) an enemy can be and still be the one
## shots go to. Makes aiming forgiving without pulling shots towards enemies the cursor isn't near.
const AIM_ASSIST_PIXELS := 24.0
## Enemies further than this from the player are never picked by the aim assist.
const AIM_ASSIST_RANGE := 45.0

@onready var health: Health = $Health
@onready var body: Node3D = $Body
@onready var arsenal: Arsenal = $Arsenal

## Where the mouse cursor points, at the held gun's muzzle height. Weapons fire toward it.
var aim_point := Vector3.ZERO
var dash_charges := 0
## Turned off during dialogue. The player still falls and finishes a dash, but ignores move/jump/dash/shoot.
var input_enabled := true

var _dash_time_left := 0.0
var _dash_direction := Vector3.ZERO
var _recharge_time_left := 0.0
var _spawn_position := Vector3.ZERO
var _slide_time_left := 0.0
var _slide_direction := Vector3.ZERO
## The grapple_point node we are hanging from. Null when not grappling.
var _grapple_target: Node3D = null
var _rope_length := 0.0


func _ready() -> void:
	add_child(GrappleRope.new())
	dash_charges = max_dash_charges
	_spawn_position = global_position
	aim_point = global_position - global_basis.z
	health.died.connect(_on_died)


func _physics_process(delta: float) -> void:
	_update_aim()
	_tick_dash_recharge(delta)

	if input_enabled and not is_dashing() and dash_charges > 0 and Input.is_action_just_pressed("dash"):
		_release_grapple()  # dashing cancels the grapple
		_end_slide()  # and the slide
		_start_dash()

	if input_enabled and not is_dashing() and not is_grappling() and not is_sliding() and Input.is_action_just_pressed("slide"):
		_start_slide()

	if input_enabled and not is_dashing() and not is_grappling() and Input.is_action_just_pressed("grapple"):
		_start_grapple()
		if is_grappling():
			_end_slide()

	var was_dashing := is_dashing()
	if was_dashing:
		_process_dash(delta)
	elif is_grappling():
		_process_grapple(delta)
	elif is_sliding():
		_process_slide(delta)
	else:
		_process_movement(delta)

	move_and_slide()

	# Ended after moving, so the dash's last partial step still uses dash speed.
	if was_dashing and not is_dashing():
		_end_dash()

	arsenal.update(aim_point, input_enabled, delta)

	if global_position.y < kill_height:
		_respawn()


func is_dashing() -> bool:
	return _dash_time_left > 0.0


func is_grappling() -> bool:
	return _grapple_target != null


func is_sliding() -> bool:
	return _slide_time_left > 0.0


## 0 right after a dash, 1 when the next charge is ready. For the HUD.
func dash_recharge_progress() -> float:
	var cooldown := current_dash_cooldown()
	if dash_charges >= max_dash_charges or cooldown <= 0.0:
		return 1.0
	return 1.0 - _recharge_time_left / cooldown


## dash_cooldown after relics (the Stallion Figurine shortens it).
func current_dash_cooldown() -> float:
	return dash_cooldown * GameState.relic_scale(&"dash_cooldown_scale")


func _process_movement(delta: float) -> void:
	var input := Vector2.ZERO
	if input_enabled:
		input = Input.get_vector("move_left", "move_right", "move_forward", "move_back")
	var target_velocity := _camera_relative(input) * move_speed
	var acceleration := ground_acceleration if is_on_floor() else air_acceleration
	var horizontal := Vector3(velocity.x, 0.0, velocity.z).move_toward(target_velocity, acceleration * delta)
	velocity.x = horizontal.x
	velocity.z = horizontal.z

	if is_on_floor():
		if input_enabled and Input.is_action_just_pressed("jump"):
			velocity.y = jump_velocity
	else:
		velocity.y = maxf(velocity.y - gravity * delta, -max_fall_speed)


func _start_dash() -> void:
	var input := Input.get_vector("move_left", "move_right", "move_forward", "move_back")
	var direction := _camera_relative(input)
	if direction == Vector3.ZERO:
		# No movement key held: dash toward where the player is aiming.
		direction = -body.global_basis.z
		direction.y = 0.0
	_dash_direction = direction.normalized()
	_dash_time_left = dash_duration

	if dash_charges == max_dash_charges:
		_recharge_time_left = current_dash_cooldown()
	dash_charges -= 1
	health.invulnerable = dash_invulnerable
	dash_charges_changed.emit(dash_charges, max_dash_charges)


func _process_dash(delta: float) -> void:
	# Scale the last frame's step so the dash covers exactly the set distance.
	var step := minf(delta, _dash_time_left)
	var speed := Grid.to_world(dash_distance_grid) / dash_duration
	# y stays 0, so a dash ignores gravity, including in the air.
	velocity = _dash_direction * (speed * step / delta)
	_dash_time_left -= step


## Needs a movement key held, so a slide always has a direction.
func _start_slide() -> void:
	if not is_on_floor():
		return
	var input := Input.get_vector("move_left", "move_right", "move_forward", "move_back")
	var direction := _camera_relative(input)
	if direction == Vector3.ZERO:
		return
	_slide_direction = direction.normalized()
	_slide_time_left = slide_duration


## Burst of speed that fades out. Jumping, running off a ledge or running out of time ends it.
func _process_slide(delta: float) -> void:
	_slide_time_left -= delta
	if _slide_time_left <= 0.0 or not is_on_floor() or not input_enabled or Input.is_action_just_pressed("jump"):
		_end_slide()
		# Hands over to normal movement this same frame, which also handles the jump.
		_process_movement(delta)
		return

	var speed := slide_speed * (0.4 + 0.6 * _slide_time_left / slide_duration)
	velocity.x = _slide_direction.x * speed
	velocity.z = _slide_direction.z * speed
	# Keeps the player pressed to the floor on slopes.
	velocity.y = maxf(velocity.y - gravity * delta, -max_fall_speed)


func _end_slide() -> void:
	_slide_time_left = 0.0


## The grapple_point a grapple would catch right now: the one nearest the cursor (measured flat on the ground
## plane) within range. Null if none is in range. GrappleRope shows a faint line to it.
func grapple_candidate() -> Node3D:
	var best: Node3D = null
	var best_dist := INF
	for node in get_tree().get_nodes_in_group("grapple_point"):
		var point := node as Node3D
		if point == null or point.global_position.distance_to(global_position) > grapple_range:
			continue
		var flat := point.global_position
		flat.y = aim_point.y
		var d := flat.distance_to(aim_point)
		if d < best_dist:
			best_dist = d
			best = point
	return best


## The grapple_point we hang from, or null.
func grapple_target() -> Node3D:
	return _grapple_target


## How long the rope is right now (it reels in while held). The rope sags when we're closer than this.
func rope_length() -> float:
	return _rope_length


func _start_grapple() -> void:
	_grapple_target = grapple_candidate()
	if _grapple_target:
		_rope_length = _grapple_target.global_position.distance_to(global_position)


## Rope swing: gravity and WASD push you around, and the rope only stops you moving away from the anchor.
func _process_grapple(delta: float) -> void:
	if not is_instance_valid(_grapple_target) or not input_enabled \
			or Input.is_action_just_released("grapple") or Input.is_action_just_pressed("jump"):
		_release_grapple()
		return

	_rope_length = maxf(_rope_length - reel_speed * delta, min_rope_length)

	var input := Input.get_vector("move_left", "move_right", "move_forward", "move_back")
	velocity.y = maxf(velocity.y - gravity * delta, -max_fall_speed)
	velocity += _camera_relative(input) * swing_acceleration * delta
	velocity *= 1.0 - rope_drag * delta

	var to_anchor := _grapple_target.global_position - global_position
	var dist := to_anchor.length()
	if dist > _rope_length and dist > 0.001:
		var rope_dir := to_anchor / dist
		# Cancel only the part of the velocity that points away from the anchor.
		var away := velocity.dot(-rope_dir)
		if away > 0.0:
			velocity += rope_dir * away
		velocity += rope_dir * (dist - _rope_length) * rope_stiffness


## Velocity is kept, so letting go flings you along your swing.
func _release_grapple() -> void:
	_grapple_target = null


func _end_dash() -> void:
	_dash_time_left = 0.0
	# Keep some momentum instead of stopping dead.
	velocity = _dash_direction * move_speed
	health.invulnerable = false


func _tick_dash_recharge(delta: float) -> void:
	if dash_charges >= max_dash_charges:
		return
	_recharge_time_left -= delta
	if _recharge_time_left <= 0.0:
		dash_charges += 1
		_recharge_time_left = current_dash_cooldown() if dash_charges < max_dash_charges else 0.0
		dash_charges_changed.emit(dash_charges, max_dash_charges)


## Turns WASD input into a world direction, so "up" on the keyboard is "up" on screen.
func _camera_relative(input: Vector2) -> Vector3:
	var camera := get_viewport().get_camera_3d()
	if camera == null:
		return Vector3(input.x, 0.0, input.y)
	var forward := -camera.global_basis.z
	forward.y = 0.0
	var right := camera.global_basis.x
	right.y = 0.0
	return (right.normalized() * input.x - forward.normalized() * input.y).limit_length(1.0)


func _update_aim() -> void:
	var camera := get_viewport().get_camera_3d()
	if camera == null:
		return
	var mouse := get_viewport().get_mouse_position()
	var ray_origin := camera.project_ray_origin(mouse)
	var ray_normal := camera.project_ray_normal(mouse)
	# Aim at gun height, not the floor: with the tilted camera, a bullet passing over a floor point shows up
	# above it on screen, so it would miss the cursor.
	var muzzle_height := arsenal.held.muzzle_position().y if arsenal.held else global_position.y + 1.0
	var aim_height := muzzle_height
	# What's under the cursor: an enemy, or the floor / a prop.
	var under := get_world_3d().direct_space_state.intersect_ray(
			PhysicsRayQueryParameters3D.create(ray_origin, ray_origin + ray_normal * 500.0, Combat.PLAYER_SHOT_MASK))
	var hit: Variant = null
	var target := _enemy_at_cursor(camera, mouse, under)
	if target:
		# The cursor is on an enemy (or just next to it on screen): shoot at that enemy's body, so the shot goes
		# where the cursor is. Without this the tilted camera made shots at an enemy's head or feet pass beside it.
		hit = _aim_at_body(target, muzzle_height)
	else:
		# Up high, aim at gun height above the ground under the cursor, so shots angle down to enemies below.
		# Never higher than the gun: on flat ground this is the same height and shots stay flat.
		if not under.is_empty():
			aim_height = minf(muzzle_height, under.position.y + muzzle_height - global_position.y)
		hit = Plane(Vector3.UP, aim_height).intersects_ray(ray_origin, ray_normal)
	if hit == null:
		return
	aim_point = hit
	var look_target := Vector3(aim_point.x, body.global_position.y, aim_point.z)
	if body.global_position.distance_squared_to(look_target) > 0.01:
		body.look_at(look_target, Vector3.UP)


## The enemy the cursor is on: the one the mouse ray hits, else the one whose body is drawn closest to the cursor
## on screen, within AIM_ASSIST_PIXELS. Null when the cursor isn't on or next to any enemy.
func _enemy_at_cursor(camera: Camera3D, mouse: Vector2, under: Dictionary) -> Node3D:
	if not under.is_empty() and Combat.health_of(under.collider) and under.collider is Node3D:
		return under.collider
	var allowed := AIM_ASSIST_PIXELS * get_viewport().get_visible_rect().size.y / 1080.0
	var best: Node3D = null
	var best_distance := allowed
	for node in get_tree().get_nodes_in_group("enemies"):
		var enemy := node as Node3D
		if enemy == null or not enemy.is_visible_in_tree():
			continue
		var health := Combat.health_of(enemy)
		if health == null or health.is_dead():
			continue
		if enemy.global_position.distance_squared_to(global_position) > AIM_ASSIST_RANGE * AIM_ASSIST_RANGE:
			continue
		var span := _body_span(enemy)
		var feet := Vector3(span.center.x, span.bottom, span.center.z)
		var head := Vector3(span.center.x, span.top, span.center.z)
		if camera.is_position_behind(feet):
			continue
		# The body as drawn on screen: a line from feet to head, as thick as the body.
		var a := camera.unproject_position(feet)
		var b := camera.unproject_position(head)
		var radius := camera.unproject_position(span.center).distance_to(
				camera.unproject_position(span.center + camera.global_basis.x * span.radius))
		var distance := Geometry2D.get_closest_point_to_segment(mouse, a, b).distance_to(mouse) - radius
		if distance <= best_distance:
			best_distance = distance
			best = enemy
	return best


## Where to shoot to hit target: the middle of its body, at gun height if the body reaches it (a flat shot, the
## same as before), otherwise as close to it as the body goes (shots angle down from above, up from below).
func _aim_at_body(target: Node3D, muzzle_height: float) -> Vector3:
	var span := _body_span(target)
	var margin := minf(0.25, (span.top - span.bottom) * 0.25)
	return Vector3(span.center.x, clampf(muzzle_height, span.bottom + margin, span.top - margin), span.center.z)


## A body's hitbox from its collision shapes: centre, bottom and top heights, and radius.
func _body_span(target: Node3D) -> Dictionary:
	var span := {}
	for child in target.get_children():
		var shape_node := child as CollisionShape3D
		if shape_node == null or shape_node.shape == null or shape_node.disabled:
			continue
		var half_height := 0.0
		var radius := 0.0
		var shape := shape_node.shape
		if shape is CapsuleShape3D:
			half_height = shape.height * 0.5
			radius = shape.radius
		elif shape is CylinderShape3D:
			half_height = shape.height * 0.5
			radius = shape.radius
		elif shape is SphereShape3D:
			half_height = shape.radius
			radius = shape.radius
		elif shape is BoxShape3D:
			half_height = shape.size.y * 0.5
			radius = maxf(shape.size.x, shape.size.z) * 0.5
		else:
			continue
		var shape_scale := shape_node.global_basis.get_scale()
		half_height *= shape_scale.y
		radius *= maxf(shape_scale.x, shape_scale.z)
		var center := shape_node.global_position
		if span.is_empty():
			span = {center = center, bottom = center.y - half_height, top = center.y + half_height, radius = radius}
		else:
			span.bottom = minf(span.bottom, center.y - half_height)
			span.top = maxf(span.top, center.y + half_height)
			span.radius = maxf(span.radius, radius)
	if span.is_empty():
		var p := target.global_position
		span = {center = p + Vector3.UP * 0.9, bottom = p.y, top = p.y + 1.8, radius = 0.4}
	else:
		var c: Vector3 = span.center
		span.center = Vector3(c.x, (span.bottom + span.top) * 0.5, c.z)
	return span


func _respawn() -> void:
	_release_grapple()
	_end_slide()
	global_position = _spawn_position
	velocity = Vector3.ZERO


## Death: a slow-motion beat with "BUSTED" on screen, then the level restarts from its checkpoint (the Proving
## Grounds and the Arena keep theirs in GameState).
func _on_died() -> void:
	input_enabled = false
	_release_grapple()
	get_tree().call_group("hud", "show_message", "BUSTED", 2.0)
	Effects.shake(self, 0.5)
	Engine.time_scale = 0.3
	await get_tree().create_timer(1.1, true, false, true).timeout
	Engine.time_scale = 1.0
	var path := get_tree().current_scene.scene_file_path if get_tree().current_scene else ""
	if path.is_empty():
		get_tree().reload_current_scene.call_deferred()
	else:
		Transition.change_scene(path, Color(0.35, 0.0, 0.02), 0.5)
