class_name EnemyTypes
extends Node
## The alien enemies (made by Mizo): Scout, Gunner and Brute, and a spawner for them.
## Models from the Alien Pack, already rigged; re-skinned in the game's look by tools/textures/alien_skins.py and
## animated by tools/godot/build_alien_enemies.gd (idle, walk, run, attack, hit, death).
##   Scout:  small and fast, runs at you and claws. Weak. Comes in packs.
##   Gunner: the cyclops. Keeps its distance and spits bolts from its eye; hide behind cover.
##   Brute:  big and slow, slams the ground in front of it. Elite: the Infinite Pistol can't one-shot it.
## Spawn one from code with EnemyTypes.spawn(context, kind, position), or place an EnemyTypes node in a level and
## call spawn_enemy(). Levels with waves (the Proving Grounds) drive this themselves.

enum Kind { SCOUT, GUNNER, BRUTE }

const MODELS := {
	Kind.SCOUT: preload("res://scripts/enemies/AlienModels/Alien_Pack/Model/Alien2_Mesh.fbx"),
	Kind.GUNNER: preload("res://scripts/enemies/AlienModels/Alien_Pack/Model/Alien3_Mesh.fbx"),
	Kind.BRUTE: preload("res://scripts/enemies/AlienModels/Alien_Pack/Model/Alien4_Mesh.fbx"),
}
const SKINS := {
	Kind.SCOUT: preload("res://assets/materials/enemies/scout.tres"),
	Kind.GUNNER: preload("res://assets/materials/enemies/gunner.tres"),
	Kind.BRUTE: preload("res://assets/materials/enemies/brute.tres"),
}
const ANIMATIONS := {
	Kind.SCOUT: preload("res://assets/models/enemies/aliens/scout_animations.res"),
	Kind.GUNNER: preload("res://assets/models/enemies/aliens/gunner_animations.res"),
	Kind.BRUTE: preload("res://assets/models/enemies/aliens/brute_animations.res"),
}
const NAMES := {Kind.SCOUT: "scout", Kind.GUNNER: "gunner", Kind.BRUTE: "brute"}

## Spawn the three at the positions below when the level starts (for testing a level by hand).
@export var spawn_on_ready := false
@export_group("Enemy Spawn Positions")
@export var scout_position := Vector3(-5, 0, 5)
@export var gunner_position := Vector3(5, 0, 5)
@export var brute_position := Vector3(0, 0, -5)


func _ready() -> void:
	if spawn_on_ready:
		_spawn_default_enemies.call_deferred()


func _spawn_default_enemies() -> void:
	spawn_enemy(Kind.SCOUT, scout_position)
	spawn_enemy(Kind.GUNNER, gunner_position)
	spawn_enemy(Kind.BRUTE, brute_position)


func spawn_enemy(kind: Kind, world_position: Vector3) -> Enemy:
	return spawn(self, kind, world_position)


## Adds an alien of this kind to the current scene at position, teleporting in with a flash in its neon colour.
static func spawn(context: Node, kind: Kind, world_position: Vector3) -> Archetype:
	var enemy := Archetype.new()
	enemy.configure(kind)
	var parent := context.get_tree().current_scene
	parent.add_child(enemy)
	enemy.global_position = world_position
	Effects.flash(parent, world_position + Vector3.UP * enemy.body_height * 0.5, enemy.neon, enemy.body_height, 0.35)
	return enemy


# ============================================================
# ENEMY ARCHETYPE
# ============================================================

class Archetype:
	extends Enemy

	enum State { CHASE, ATTACK, DEAD }

	const SCOUT := 0
	const GUNNER := 1
	const BRUTE := 2
	const HEALTH_BAR_SEGMENTS := 10
	## Alien voices: assets/audio/sfx/aliens/<kind>_<event>.ogg (attack, hurt, death, idle), built by
	## tools/audio/make_alien_sfx.py. A missing file just stays silent.
	const VOICE_DIR := "res://assets/audio/sfx/aliens/"
	## Enemies closer than this push apart, so a horde spreads out instead of stacking into one body.
	const SEPARATION_RADIUS := 1.4

	var kind := SCOUT
	var max_health := 55
	var move_speed := 4.5
	var attack_range := 1.5
	var attack_damage := 8
	var attack_cooldown := 1.0
	## When in the attack clip the blow lands (or the Gunner's bolt leaves its eye).
	var attack_hit_time := 0.4
	## Gunner: the distance it tries to keep. Brute: the slam's radius.
	var preferred_range := 8.0
	var slam_radius := 2.6
	var body_radius := 0.35
	var body_height := 1.4
	var neon := Color(0.2, 1.0, 0.85)

	var _state := State.CHASE
	var _attack_time := 0.0
	var _state_time := 0.0
	var _hit_done := false
	var _gun: WeaponData
	var _model: Node3D
	var _skeleton: Skeleton3D
	var _anim: AnimationPlayer
	var _voice: AudioStreamPlayer3D
	var _idle_voice_time := 0.0
	var _separation := Vector3.ZERO
	var _separation_time := 0.0
	var _agent: NavigationAgent3D
	var _repath_time := 0.0

	var _health_component: Health
	var _health_bar_fill: Label3D
	var _health_label: Label3D


	func configure(archetype_kind: int) -> void:
		kind = archetype_kind
		match kind:
			SCOUT:
				display_name = "Scout"
				max_health = 40
				move_speed = 6.2
				attack_range = 1.4
				attack_damage = 8
				attack_cooldown = 0.9
				attack_hit_time = 0.4
				body_radius = 0.32
				body_height = 1.5
				neon = Color(0.2, 1.0, 0.85)
			GUNNER:
				display_name = "Gunner"
				max_health = 70
				move_speed = 3.0
				attack_range = 15.0
				attack_damage = 9
				attack_cooldown = 1.7
				attack_hit_time = 0.3
				preferred_range = 9.0
				body_radius = 0.4
				body_height = 1.8
				neon = Color(1.0, 0.45, 0.1)
				_gun = WeaponData.new()
				_gun.damage = attack_damage
				_gun.projectile_speed = 13.0
				_gun.projectile_size = 0.2
				_gun.projectile_color = Color(1.0, 0.5, 0.1) * 2.0
				_gun.projectile_range = attack_range + 4.0
			BRUTE:
				display_name = "Brute"
				tier = Tier.ELITE
				max_health = 280
				move_speed = 2.3
				attack_range = 2.2
				attack_damage = 22
				attack_cooldown = 2.4
				attack_hit_time = 0.6
				slam_radius = 2.8
				body_radius = 0.62
				body_height = 2.3
				neon = Color(1.0, 0.2, 0.75)
		money_drop = Vector2i(10, 18) if kind == BRUTE else Vector2i(3, 8)
		collision_layer = 4
		collision_mask = 1 | 2 | 4
		_build_body()


	func _ready() -> void:
		super()
		_health_component = health
		_create_health_bar()
		health.changed.connect(_update_health_bar)
		health.damaged.connect(_on_damaged)
		_update_health_bar(health.current, health.max_health)
		_idle_voice_time = randf_range(2.0, 6.0)
		_play(&"idle")
		LevelNav.ensure(self)


	# ========================================================
	# BUILD ENEMY BODY AND MODEL
	# ========================================================

	func _build_body() -> void:
		var shape := CapsuleShape3D.new()
		shape.radius = body_radius
		shape.height = body_height
		var collision := CollisionShape3D.new()
		collision.position.y = body_height * 0.5
		collision.shape = shape
		add_child(collision)

		_model = (EnemyTypes.MODELS[kind] as PackedScene).instantiate() as Node3D
		_model.name = display_name + "Model"
		add_child(_model)
		var mesh := _model.find_children("*", "MeshInstance3D", true, false)[0] as MeshInstance3D
		# The pack's meshes stand along their Z axis before skinning: that is their height.
		_model.scale = Vector3.ONE * body_height / mesh.get_aabb().size.z
		mesh.material_override = EnemyTypes.SKINS[kind]
		_skeleton = _model.find_children("*", "Skeleton3D", true, false)[0] as Skeleton3D
		_anim = AnimationPlayer.new()
		_model.add_child(_anim)
		_anim.add_animation_library(&"", EnemyTypes.ANIMATIONS[kind])

		# Path-finding round cover (LevelNav bakes the level's walkable area the first time it's needed).
		_agent = NavigationAgent3D.new()
		_agent.radius = body_radius
		_agent.height = body_height
		_agent.path_desired_distance = 0.6
		_agent.target_desired_distance = 0.6
		add_child(_agent)

		_voice = AudioStreamPlayer3D.new()
		_voice.unit_size = 14.0
		_voice.max_db = 2.0
		_voice.position.y = body_height * 0.8
		add_child(_voice)

		var health_component := Health.new()
		health_component.name = "Health"
		health_component.max_health = max_health
		health_component.number_height = body_height + 0.3
		add_child(health_component)


	# ========================================================
	# HEALTH BAR
	# ========================================================

	func _create_health_bar() -> void:
		_health_bar_fill = Label3D.new()
		_health_bar_fill.name = "HealthBarFill"
		_health_bar_fill.text = "█".repeat(HEALTH_BAR_SEGMENTS)
		_health_bar_fill.font_size = 48
		_health_bar_fill.pixel_size = 0.0035
		_health_bar_fill.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		_health_bar_fill.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		_health_bar_fill.no_depth_test = true
		_health_bar_fill.modulate = Color(0.1, 1.0, 0.1)
		_health_bar_fill.outline_size = 0
		_health_bar_fill.position = Vector3(0, body_height + 0.4, 0)
		_health_bar_fill.visible = false     # shows once it's been hurt
		add_child(_health_bar_fill)

		_health_label = Label3D.new()
		_health_label.name = "HealthBarLabel"
		_health_label.text = display_name.to_upper()
		_health_label.font_size = 32
		_health_label.pixel_size = 0.0035
		_health_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		_health_label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		_health_label.no_depth_test = true
		_health_label.modulate = neon.lightened(0.3)
		_health_label.outline_size = 8
		_health_label.position = Vector3(0, body_height + 0.75, 0)
		_health_label.visible = false
		add_child(_health_label)


	func _update_health_bar(current: int, maximum: int) -> void:
		if _health_bar_fill == null:
			return
		var ratio := clampf(float(current) / maxf(float(maximum), 1.0), 0.0, 1.0)
		_health_bar_fill.text = "█".repeat(roundi(ratio * HEALTH_BAR_SEGMENTS))
		_health_bar_fill.visible = ratio < 1.0 and current > 0
		_health_label.visible = _health_bar_fill.visible
		if ratio > 0.6:
			_health_bar_fill.modulate = Color(0.1, 1.0, 0.1)
		elif ratio > 0.3:
			_health_bar_fill.modulate = Color(1.0, 0.8, 0.05)
		else:
			_health_bar_fill.modulate = Color(1.0, 0.1, 0.1)


	# ========================================================
	# AI
	# ========================================================

	func _physics_process(delta: float) -> void:
		apply_gravity(delta)
		if _state == State.DEAD:
			velocity.x = move_toward(velocity.x, 0.0, 20.0 * delta)
			velocity.z = move_toward(velocity.z, 0.0, 20.0 * delta)
			move_and_slide()
			return
		_attack_time = maxf(_attack_time - delta, 0.0)
		_state_time += delta
		_idle_voice_time -= delta
		if _idle_voice_time <= 0.0:
			_idle_voice_time = randf_range(4.0, 9.0)
			_say(&"idle", -6.0)

		var target_velocity := Vector3.ZERO
		var player := get_player()
		if player != null and not player.health.is_dead():
			var offset := player.global_position - global_position
			offset.y = 0.0
			var distance := offset.length()
			var direction := offset.normalized() if distance > 0.01 else -global_basis.z
			var path_direction := _path_direction(player, delta, direction)
			if _state == State.ATTACK:
				_update_attack(player, direction, distance)
				if kind == SCOUT and _state_time < attack_hit_time:
					target_velocity = direction * move_speed * 0.6     # lunges into the swipe
			else:
				var clear_shot := kind != GUNNER or _has_line_of_fire(player)
				target_velocity = _chase_velocity(direction, path_direction, distance, clear_shot)
				if distance <= attack_range and _attack_time == 0.0 and clear_shot:
					_start_attack()
				else:
					_play(&"run" if target_velocity.length() > 4.0 else (&"walk" if target_velocity.length() > 0.3 else &"idle"))
			# Face the player when close or shooting, else the way it's walking.
			var look := offset if (distance < attack_range + 2.0 or _state == State.ATTACK) else Vector3(target_velocity.x, 0, target_velocity.z)
			face(look, delta, 6.0 if kind == BRUTE else 10.0)
		elif _state != State.ATTACK:
			_play(&"idle")
		target_velocity += _separation_push(delta)
		velocity.x = move_toward(velocity.x, target_velocity.x, 20.0 * delta)
		velocity.z = move_toward(velocity.z, target_velocity.z, 20.0 * delta)
		move_and_slide()


	## Where to walk: along the navigation path (path) toward the player, or straight (direction) when close.
	func _chase_velocity(direction: Vector3, path: Vector3, distance: float, clear_shot := true) -> Vector3:
		if kind == GUNNER:
			if distance > preferred_range + 1.5 or not clear_shot:
				return path * move_speed
			if distance < preferred_range - 2.5:
				return -direction * move_speed
			# In range: sidestep so it isn't a sitting duck.
			return direction.cross(Vector3.UP) * move_speed * 0.5 * (1.0 if int(Time.get_ticks_msec() / 1500.0 + get_instance_id()) % 2 == 0 else -1.0)
		if distance > attack_range * 0.8:
			return (direction if distance < 3.0 else path) * move_speed
		return Vector3.ZERO


	## Next step along the navigation path to the player (re-planned five times a second); straight at them if
	## there's no path yet.
	func _path_direction(player: Player, delta: float, fallback: Vector3) -> Vector3:
		_repath_time -= delta
		if _repath_time <= 0.0:
			_repath_time = 0.2
			_agent.target_position = player.global_position
		if _agent.is_navigation_finished():
			return fallback
		var step := _agent.get_next_path_position() - global_position
		step.y = 0.0
		return step.normalized() if step.length() > 0.05 else fallback


	## A horde spreads out: each alien is pushed away from the others within SEPARATION_RADIUS.
	func _separation_push(delta: float) -> Vector3:
		_separation_time -= delta
		if _separation_time <= 0.0:
			_separation_time = 0.2
			_separation = Vector3.ZERO
			for node in get_tree().get_nodes_in_group("enemies"):
				var other := node as Node3D
				if other == null or other == self:
					continue
				var away := global_position - other.global_position
				away.y = 0.0
				var d := away.length()
				if d < SEPARATION_RADIUS and d > 0.01:
					_separation += away / d * (SEPARATION_RADIUS - d) * 3.0
		return _separation


	func _has_line_of_fire(player: Player) -> bool:
		var space := get_world_3d().direct_space_state
		var query := PhysicsRayQueryParameters3D.create(_eye_position(), player.global_position + Vector3.UP, 1)
		return space.intersect_ray(query).is_empty()


	func _start_attack() -> void:
		_state = State.ATTACK
		_state_time = 0.0
		_hit_done = false
		_anim.play(&"attack", 0.08)
		_say(&"attack")


	func _update_attack(player: Player, direction: Vector3, distance: float) -> void:
		if not _hit_done and _state_time >= attack_hit_time:
			_hit_done = true
			match kind:
				SCOUT:
					if distance <= attack_range + 0.4:
						player.health.take_damage(attack_damage)
				GUNNER:
					_spit(player)
				BRUTE:
					_slam(player)
		if _state_time >= _anim.current_animation_length or not _anim.is_playing():
			_state = State.CHASE
			_attack_time = attack_cooldown


	## A bolt from the eye at the player's chest.
	func _spit(player: Player) -> void:
		var origin := _eye_position()
		var direction := (player.global_position + Vector3.UP * 0.9 - origin).normalized()
		var bolt := Projectile.new()
		get_tree().current_scene.add_child(bolt)
		bolt.launch(_gun, origin, direction, Combat.ENEMY_SHOT_MASK)
		Effects.flash(self, origin, neon, 0.5, 0.12)


	## Everything within slam_radius in front of the Brute takes the hit; the ground shakes.
	func _slam(player: Player) -> void:
		var center := global_position + global_basis.z * 1.2
		Effects.flash(self, center + Vector3.UP * 0.1, neon, slam_radius, 0.3)
		Effects.shake(self, 0.35)
		var to_player := player.global_position - center
		to_player.y = 0.0
		if to_player.length() <= slam_radius and absf(player.global_position.y - global_position.y) < 1.5:
			player.health.take_damage(attack_damage)


	func _eye_position() -> Vector3:
		var head := _skeleton.find_bone("head")
		var pose := _skeleton.global_transform * _skeleton.get_bone_global_pose(head)
		# The head bone sits at the neck; the eye is a little higher, at the front of the head.
		return pose.origin + Vector3.UP * body_height * 0.1 + global_basis.z * body_radius * 0.8


	func _on_damaged(_amount: int, _kind: Health.Kind) -> void:
		if _state == State.DEAD or health.is_dead():
			return
		_say(&"hurt", -3.0)
		if _state == State.CHASE and kind != BRUTE:
			_anim.play(&"hit", 0.05)
			_anim.queue(&"walk")


	func _play(clip: StringName) -> void:
		if _anim.current_animation != clip and (_anim.current_animation != &"hit" or not _anim.is_playing()):
			_anim.play(clip, 0.2)


	func _say(event: StringName, volume_db := 0.0) -> void:
		var path := VOICE_DIR + "%s_%s.ogg" % [EnemyTypes.NAMES[kind], event]
		if not ResourceLoader.exists(path):
			return
		_voice.stream = load(path)
		_voice.volume_db = volume_db
		_voice.pitch_scale = randf_range(0.92, 1.08)
		_voice.play()


	# ========================================================
	# DEATH
	# ========================================================

	## Plays the fall, then dissolves (the base Enemy dissolves straight away).
	func _die() -> void:
		_state = State.DEAD
		_health_bar_fill.visible = false
		_health_label.visible = false
		_say(&"death")
		_anim.play(&"death", 0.05)
		Effects.flash(self, global_position + Vector3.UP * body_height * 0.5, neon, 1.0, 0.25)
		await get_tree().create_timer(1.15).timeout
		if is_instance_valid(self):
			Effects.dissolve(self, DISSOLVE_TIME, death_edge_color())
