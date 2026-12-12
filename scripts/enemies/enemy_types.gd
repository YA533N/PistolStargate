class_name EnemyTypes
extends Node
## Every regular enemy in the game, and a spawner for them.
##
## The aliens (made by Mizo): models from the Alien Pack, already rigged; re-skinned in the game's look by
## tools/textures/alien_skins.py and animated by tools/godot/build_alien_enemies.gd (idle, walk, run, attack, hit,
## death).
##   Scout:  small and fast, runs at you and claws. Weak. Comes in packs.
##   Gunner: the cyclops. Keeps its distance and spits bolts from its eye; hide behind cover.
##   Brute:  big and slow, slams the ground in front of it. Elite: the Infinite Pistol can't one-shot it.
##
## The casino's security robots: Quaternius's robot enemies (CC0, rigged and animated), repainted in scratched
## liveries by tools/textures/robot_skins.py, with glowing neon trim.
##   Crawler:    a little kamikaze bot. Sprints at you, arms itself with a rising whine and blows up. It also
##               blows up when shot, hurting the aliens and robots round it: shoot it in a crowd.
##   Enforcer:   the armed guard. Fires three-round bursts of red tracer from range.
##   Drone:      flies, circles you and zaps you with quick blue bolts. Fragile.
##   Juggernaut: the heavy (elite). Fires a fan of gold bolts from range and stomps anything that gets close.
##
## Spawn one from code with EnemyTypes.spawn(context, kind, position), or place an EnemyTypes node in a level and
## call spawn_enemy(). Levels with waves (the Proving Grounds, the Arena) drive this themselves.

enum Kind { SCOUT, GUNNER, BRUTE, CRAWLER, ENFORCER, DRONE, JUGGERNAUT }

const MODELS := {
	Kind.SCOUT: preload("res://scripts/enemies/AlienModels/Alien_Pack/Model/Alien2_Mesh.fbx"),
	Kind.GUNNER: preload("res://scripts/enemies/AlienModels/Alien_Pack/Model/Alien3_Mesh.fbx"),
	Kind.BRUTE: preload("res://scripts/enemies/AlienModels/Alien_Pack/Model/Alien4_Mesh.fbx"),
	Kind.CRAWLER: preload("res://assets/models/enemies/robots/robot_enemy.glb"),
	Kind.ENFORCER: preload("res://assets/models/enemies/robots/robot_legs_gun.glb"),
	Kind.DRONE: preload("res://assets/models/enemies/robots/robot_flying_gun.glb"),
	Kind.JUGGERNAUT: preload("res://assets/models/enemies/robots/robot_large.glb"),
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
const NAMES := {
	Kind.SCOUT: "scout", Kind.GUNNER: "gunner", Kind.BRUTE: "brute",
	Kind.CRAWLER: "crawler", Kind.ENFORCER: "enforcer", Kind.DRONE: "drone", Kind.JUGGERNAUT: "juggernaut",
}
## Robot paint jobs: [body livery, accent livery] from assets/textures/enemies/robots/paint_<livery>_albedo.png.
const ROBOT_LIVERIES := {
	Kind.CRAWLER: ["black", "yellow"],
	Kind.ENFORCER: ["black", "red"],
	Kind.DRONE: ["white", "blue"],
	Kind.JUGGERNAUT: ["black", "gold"],
}
const ROBOT_TEXTURES := "res://assets/textures/enemies/robots/"

## Spawn the three aliens at the positions below when the level starts (for testing a level by hand).
@export var spawn_on_ready := false
@export_group("Enemy Spawn Positions")
@export var scout_position := Vector3(-5, 0, 5)
@export var gunner_position := Vector3(5, 0, 5)
@export var brute_position := Vector3(0, 0, -5)

static var _robot_materials := {}


func _ready() -> void:
	if spawn_on_ready:
		_spawn_default_enemies.call_deferred()


func _spawn_default_enemies() -> void:
	spawn_enemy(Kind.SCOUT, scout_position)
	spawn_enemy(Kind.GUNNER, gunner_position)
	spawn_enemy(Kind.BRUTE, brute_position)


func spawn_enemy(kind: Kind, world_position: Vector3) -> Enemy:
	return spawn(self, kind, world_position)


## Adds an enemy of this kind to the current scene at position, teleporting in with a flash in its neon colour.
static func spawn(context: Node, kind: Kind, world_position: Vector3) -> Archetype:
	var enemy := Archetype.new()
	enemy.configure(kind)
	var parent := context.get_tree().current_scene
	parent.add_child(enemy)
	enemy.global_position = world_position
	Effects.flash(parent, world_position + Vector3.UP * enemy.top_height() * 0.5, enemy.neon, enemy.top_height(), 0.35)
	return enemy


static func is_robot(kind: int) -> bool:
	return kind >= Kind.CRAWLER


## A robot's material for one of its model's surfaces (by the model's material name), shared by every robot of
## that kind: scratched paint for the body and accents, bare dark steel, glowing neon trim and eye.
static func robot_material(kind: int, surface: String, neon: Color) -> Material:
	var role := "body"
	match surface:
		"Main", "Material.001":
			role = "accent"
		"Edge":
			role = "trim"
		"Eye", "Material":
			role = "eye"
		"Dark", "Grey", "LightGrey", "Material.002", "Material.003", "Material.004":
			role = "steel"
	var key := "%d/%s" % [kind, role]
	if _robot_materials.has(key):
		return _robot_materials[key]
	var m := StandardMaterial3D.new()
	match role:
		"trim", "eye":
			m.albedo_color = neon if role == "trim" else neon.lightened(0.4)
			m.emission_enabled = true
			m.emission = neon
			m.emission_energy_multiplier = 2.5 if role == "trim" else 5.0
			m.roughness = 0.4
		_:
			var livery := "black"
			if role != "steel":
				livery = ROBOT_LIVERIES[kind][0 if role == "body" else 1]
			m.albedo_texture = load(ROBOT_TEXTURES + "paint_%s_albedo.png" % livery)
			if role == "steel":
				m.albedo_color = Color(0.55, 0.55, 0.6)
			m.normal_enabled = true
			m.normal_texture = load(ROBOT_TEXTURES + "paint_normal.png")
			m.normal_scale = 1.3
			m.roughness_texture = load(ROBOT_TEXTURES + "paint_roughness.png")
			m.metallic_texture = load(ROBOT_TEXTURES + "paint_metalness.png")
			m.metallic = 1.0
			m.metallic_specular = 0.6
			m.uv1_triplanar = true
			m.uv1_scale = Vector3.ONE * 1.6
			m.rim_enabled = true
			m.rim = 0.25
			m.rim_tint = 0.7
	m.resource_name = "%s %s" % [NAMES[kind], role]
	_robot_materials[key] = m
	return m


# ============================================================
# ENEMY ARCHETYPE
# ============================================================

class Archetype:
	extends Enemy

	enum State { CHASE, ATTACK, DEAD }

	const SCOUT := 0
	const GUNNER := 1
	const BRUTE := 2
	const CRAWLER := 3
	const ENFORCER := 4
	const DRONE := 5
	const JUGGERNAUT := 6
	const HEALTH_BAR_SEGMENTS := 10
	## Voices: assets/audio/sfx/aliens/<kind>_<event>.ogg and assets/audio/sfx/robots/<kind>_<event>.ogg
	## (attack, hurt, death, idle), built by tools/audio/make_alien_sfx.py and make_robot_sfx.py. A missing file
	## just stays silent.
	const VOICE_DIRS := ["res://assets/audio/sfx/aliens/", "res://assets/audio/sfx/robots/"]
	## Enemies closer than this push apart, so a horde spreads out instead of stacking into one body.
	const SEPARATION_RADIUS := 1.4
	## The robots' own clips (Quaternius names) under the names the AI plays.
	const ROBOT_CLIPS := {
		&"idle": "CharacterArmature|Idle", &"walk": "CharacterArmature|Walk", &"run": "CharacterArmature|Run",
		&"shoot": "CharacterArmature|Shoot", &"melee": "CharacterArmature|Attack",
		&"death": "CharacterArmature|Death", &"dead": "CharacterArmature|Dead",
	}

	var kind := SCOUT
	var max_health := 55
	var move_speed := 4.5
	var attack_range := 1.5
	var attack_damage := 8
	var attack_cooldown := 1.0
	## When in the attack the blow lands (or the first shot leaves the gun).
	var attack_hit_time := 0.4
	## Gunners: the distance they try to keep. Brute and Juggernaut: the slam's radius. Crawler: the blast's.
	var preferred_range := 8.0
	var slam_radius := 2.6
	var body_radius := 0.35
	var body_height := 1.4
	## Drones fly this high (their body starts here).
	var hover := 0.0
	var neon := Color(0.2, 1.0, 0.85)
	## Robots: how much bigger than the model as it comes.
	var model_scale := 1.0
	## Shots per attack and the gap between them (Enforcer bursts, Juggernaut fans).
	var burst := 1
	var burst_gap := 0.12
	var spread_degrees := 0.0

	var _state := State.CHASE
	var _attack_time := 0.0
	var _state_time := 0.0
	var _attack_length := 0.0
	var _shots_fired := 0
	var _melee := false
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
	var _strafe_sign := 1.0
	var _alive_time := 0.0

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
				_gun = _make_gun(13.0, 0.2, Color(1.0, 0.5, 0.1))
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
			CRAWLER:
				display_name = "Crawler"
				max_health = 30
				move_speed = 7.0
				attack_range = 1.8
				attack_damage = 24
				attack_hit_time = 0.55
				slam_radius = 2.8
				body_radius = 0.38
				body_height = 1.0
				model_scale = 1.6
				neon = Color(0.75, 1.0, 0.15)
			ENFORCER:
				display_name = "Enforcer"
				max_health = 110
				move_speed = 3.4
				attack_range = 16.0
				attack_damage = 7
				attack_cooldown = 2.0
				attack_hit_time = 0.25
				preferred_range = 10.0
				burst = 3
				burst_gap = 0.14
				spread_degrees = 4.0
				body_radius = 0.55
				body_height = 1.7
				model_scale = 2.6
				neon = Color(1.0, 0.12, 0.18)
				_gun = _make_gun(19.0, 0.15, Color(1.0, 0.15, 0.15))
			DRONE:
				display_name = "Drone"
				max_health = 45
				move_speed = 5.2
				attack_range = 13.0
				attack_damage = 6
				attack_cooldown = 1.1
				attack_hit_time = 0.1
				preferred_range = 7.0
				body_radius = 0.5
				body_height = 0.9
				hover = 1.0
				model_scale = 1.8
				neon = Color(0.3, 0.55, 1.0)
				_gun = _make_gun(17.0, 0.14, Color(0.35, 0.6, 1.0))
			JUGGERNAUT:
				display_name = "Juggernaut"
				tier = Tier.ELITE
				max_health = 650
				move_speed = 1.9
				attack_range = 15.0
				attack_damage = 10
				attack_cooldown = 2.6
				attack_hit_time = 0.3
				slam_radius = 3.6
				burst = 5
				burst_gap = 0.0
				spread_degrees = 40.0
				body_radius = 1.1
				body_height = 2.6
				model_scale = 3.8
				neon = Color(1.0, 0.72, 0.15)
				_gun = _make_gun(12.0, 0.26, Color(1.0, 0.75, 0.2))
		if is_robot():
			gore = "oil"
		var elite := tier != Tier.NORMAL
		money_drop = Vector2i(10, 18) if elite else Vector2i(3, 8)
		if elite:
			ammo_drop_chance = 0.8
			health_drop_chance = 0.45
		collision_layer = 4
		collision_mask = 1 | 2 | 4
		_build_body()


	func is_robot() -> bool:
		return EnemyTypes.is_robot(kind)


	## Height of its top above the ground (a drone's body floats).
	func top_height() -> float:
		return hover + body_height


	func _make_gun(speed: float, size: float, color: Color) -> WeaponData:
		var gun := WeaponData.new()
		gun.damage = attack_damage
		gun.projectile_speed = speed
		gun.projectile_size = size
		gun.projectile_color = color * 2.0
		gun.projectile_range = attack_range + 6.0
		return gun


	func _ready() -> void:
		super()
		_health_component = health
		_create_health_bar()
		health.changed.connect(_update_health_bar)
		health.damaged.connect(_on_damaged)
		_update_health_bar(health.current, health.max_health)
		_idle_voice_time = randf_range(2.0, 6.0)
		_strafe_sign = 1.0 if randi() % 2 == 0 else -1.0
		_play(&"idle")
		LevelNav.ensure(self)


	# ========================================================
	# BUILD ENEMY BODY AND MODEL
	# ========================================================

	func _build_body() -> void:
		var shape := CapsuleShape3D.new()
		shape.radius = body_radius
		shape.height = maxf(body_height, body_radius * 2.0)
		var collision := CollisionShape3D.new()
		collision.position.y = hover + shape.height * 0.5
		collision.shape = shape
		add_child(collision)

		_model = (EnemyTypes.MODELS[kind] as PackedScene).instantiate() as Node3D
		_model.name = display_name + "Model"
		# The drone file ships with two directional lights (and an exporter could add a camera): each drone
		# would add a sun to the level and wash every prop out to white.
		for stray in _model.find_children("*", "Light3D", true, false) + _model.find_children("*", "Camera3D", true, false):
			stray.get_parent().remove_child(stray)
			stray.free()
		add_child(_model)
		if is_robot():
			_model.scale = Vector3.ONE * model_scale
			_model.position.y = hover
			for node in _model.find_children("*", "MeshInstance3D", true, false):
				var mesh := node as MeshInstance3D
				for i in mesh.mesh.get_surface_count():
					var original := mesh.mesh.surface_get_material(i)
					var surface_name := original.resource_name if original else ""
					mesh.set_surface_override_material(i, EnemyTypes.robot_material(kind, surface_name, neon))
			_anim = _model.find_children("*", "AnimationPlayer", true, false)[0] as AnimationPlayer
			_alias_robot_clips()
		else:
			var mesh := _model.find_children("*", "MeshInstance3D", true, false)[0] as MeshInstance3D
			# The pack's meshes stand along their Z axis before skinning: that is their height.
			_model.scale = Vector3.ONE * body_height / mesh.get_aabb().size.z
			mesh.material_override = EnemyTypes.SKINS[kind]
			_anim = AnimationPlayer.new()
			_model.add_child(_anim)
			_anim.add_animation_library(&"", EnemyTypes.ANIMATIONS[kind])
		_skeleton = _model.find_children("*", "Skeleton3D", true, false)[0] as Skeleton3D

		# Path-finding round cover (LevelNav bakes the level's walkable area the first time it's needed).
		_agent = NavigationAgent3D.new()
		_agent.radius = body_radius
		_agent.height = body_height
		_agent.path_desired_distance = 0.6
		_agent.target_desired_distance = 0.6
		add_child(_agent)

		_voice = AudioStreamPlayer3D.new()
		_voice.bus = &"SFX"
		_voice.unit_size = 14.0
		_voice.max_db = 2.0
		_voice.position.y = top_height() * 0.8
		add_child(_voice)

		var health_component := Health.new()
		health_component.name = "Health"
		health_component.max_health = max_health
		health_component.number_height = top_height() + 0.3
		add_child(health_component)


	## The robot models' clips under the AI's names (idle, walk, run, attack, death); the looping ones loop.
	func _alias_robot_clips() -> void:
		var library := _anim.get_animation_library(&"")
		var attack: String = ROBOT_CLIPS[&"melee"] if kind == CRAWLER else ROBOT_CLIPS[&"shoot"]
		var names := {&"idle": ROBOT_CLIPS[&"idle"], &"walk": ROBOT_CLIPS[&"walk"], &"run": ROBOT_CLIPS[&"run"],
			&"attack": attack, &"melee": ROBOT_CLIPS[&"melee"],
			&"death": ROBOT_CLIPS[&"death"] if library.has_animation(ROBOT_CLIPS[&"death"]) else ROBOT_CLIPS[&"dead"]}
		for alias: StringName in names:
			if library.has_animation(alias) or not library.has_animation(names[alias]):
				continue
			var clip := library.get_animation(names[alias])
			if alias in [&"idle", &"walk", &"run"]:
				clip.loop_mode = Animation.LOOP_LINEAR
			library.add_animation(alias, clip)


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
		_health_bar_fill.position = Vector3(0, top_height() + 0.4, 0)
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
		_health_label.position = Vector3(0, top_height() + 0.75, 0)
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
		if hover > 0.0:
			velocity.y = 0.0
			_alive_time += delta
			_model.position.y = hover + sin(_alive_time * 3.0) * 0.12
		else:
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
				elif kind == DRONE:
					target_velocity = direction.cross(Vector3.UP) * move_speed * 0.5 * _strafe_sign
			else:
				var clear_shot := not _shoots() or _has_line_of_fire(player)
				target_velocity = _chase_velocity(direction, path_direction, distance, clear_shot)
				var reach := attack_range
				if kind == JUGGERNAUT and not clear_shot:
					reach = slam_radius     # no shot: it can still stomp you
				if distance <= reach and _attack_time == 0.0 and (clear_shot or reach == slam_radius):
					_start_attack(distance)
				else:
					_play(&"run" if target_velocity.length() > 4.0 else (&"walk" if target_velocity.length() > 0.3 else &"idle"))
			# Face the player when close or shooting, else the way it's walking.
			var look := offset if (distance < attack_range + 2.0 or _state == State.ATTACK) else Vector3(target_velocity.x, 0, target_velocity.z)
			face(look, delta, 6.0 if tier != Tier.NORMAL else 10.0)
		elif _state != State.ATTACK:
			_play(&"idle")
		target_velocity += _separation_push(delta)
		velocity.x = move_toward(velocity.x, target_velocity.x, 20.0 * delta)
		velocity.z = move_toward(velocity.z, target_velocity.z, 20.0 * delta)
		move_and_slide()


	## Whether its attack is a shot (it then needs a clear line to the player).
	func _shoots() -> bool:
		return _gun != null


	## Where to walk: along the navigation path (path) toward the player, or straight (direction) when close.
	func _chase_velocity(direction: Vector3, path: Vector3, distance: float, clear_shot := true) -> Vector3:
		if _shoots() and kind != JUGGERNAUT:
			if distance > preferred_range + 1.5 or not clear_shot:
				return path * move_speed
			if distance < preferred_range - 2.5:
				return -direction * move_speed
			# In range: sidestep so it isn't a sitting duck (a drone circles).
			var flip := 1.0
			if kind != DRONE:
				flip = 1.0 if int(Time.get_ticks_msec() / 1500.0 + get_instance_id()) % 2 == 0 else -1.0
			return direction.cross(Vector3.UP) * move_speed * (0.8 if kind == DRONE else 0.5) * flip * _strafe_sign
		if kind == JUGGERNAUT:
			# Walks in steadily, shooting; never backs off.
			return path * move_speed if distance > slam_radius * 0.7 else Vector3.ZERO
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


	## A horde spreads out: each enemy is pushed away from the others within SEPARATION_RADIUS.
	func _separation_push(delta: float) -> Vector3:
		_separation_time -= delta
		if _separation_time <= 0.0:
			_separation_time = 0.2
			_separation = Vector3.ZERO
			var radius := maxf(SEPARATION_RADIUS, body_radius * 2.2)
			for node in get_tree().get_nodes_in_group("enemies"):
				var other := node as Node3D
				if other == null or other == self:
					continue
				var away := global_position - other.global_position
				away.y = 0.0
				var d := away.length()
				if d < radius and d > 0.01:
					_separation += away / d * (radius - d) * 3.0
		return _separation


	func _has_line_of_fire(player: Player) -> bool:
		var space := get_world_3d().direct_space_state
		var query := PhysicsRayQueryParameters3D.create(_eye_position(), player.global_position + Vector3.UP, 1)
		return space.intersect_ray(query).is_empty()


	func _start_attack(distance := 0.0) -> void:
		_state = State.ATTACK
		_state_time = 0.0
		_hit_done = false
		_shots_fired = 0
		_melee = not _shoots() or (kind == JUGGERNAUT and distance <= slam_radius)
		var clip := &"melee" if (kind == JUGGERNAUT and _melee) else &"attack"
		_anim.play(clip, 0.08)
		_anim.speed_scale = 1.0
		_attack_length = _anim.current_animation_length
		match kind:
			CRAWLER:
				_anim.speed_scale = 2.4     # a frantic wind-up
				_attack_length = attack_hit_time + 0.05
				_flash_warning()
			ENFORCER:
				_attack_length = attack_hit_time + burst * burst_gap + 0.35
			DRONE:
				_attack_length = 0.45
			JUGGERNAUT:
				_attack_length = 1.15 if _melee else 0.9
		_say(&"attack")


	func _update_attack(player: Player, direction: Vector3, distance: float) -> void:
		if _shoots() and not _melee:
			# Shots: the first at attack_hit_time, the rest of a burst burst_gap apart (a fan fires all at once).
			while _shots_fired < burst and _state_time >= attack_hit_time + _shots_fired * burst_gap:
				if burst_gap <= 0.0:
					for i in burst:
						_fire(player, lerpf(-spread_degrees * 0.5, spread_degrees * 0.5, float(i) / maxf(burst - 1, 1)))
					_shots_fired = burst
				else:
					_fire(player, randf_range(-spread_degrees, spread_degrees) * 0.5)
					_shots_fired += 1
					if kind == ENFORCER and _shots_fired > 1:
						_say(&"attack", -2.0)
						_anim.play(&"attack", 0.02)
		elif not _hit_done and _state_time >= attack_hit_time:
			_hit_done = true
			match kind:
				SCOUT:
					if distance <= attack_range + 0.4:
						player.health.take_damage(attack_damage)
				BRUTE, JUGGERNAUT:
					_slam(player)
				CRAWLER:
					_self_destruct()
					return
		if _state_time >= _attack_length or (not _anim.is_playing() and _state_time >= attack_hit_time + burst * burst_gap):
			_state = State.CHASE
			_anim.speed_scale = 1.0
			_attack_time = attack_cooldown * randf_range(0.85, 1.15)


	## One bolt at the player's chest, angle_degrees off to the side.
	func _fire(player: Player, angle_degrees := 0.0) -> void:
		var origin := _eye_position()
		var direction := (player.global_position + Vector3.UP * 0.9 - origin).normalized()
		direction = direction.rotated(Vector3.UP, deg_to_rad(angle_degrees))
		var bolt := Projectile.new()
		get_tree().current_scene.add_child(bolt)
		bolt.launch(_gun, origin, direction, Combat.ENEMY_SHOT_MASK)
		Effects.flash(self, origin, neon, 0.5, 0.12)


	## Everything within slam_radius in front of it takes the hit; the ground shakes.
	func _slam(player: Player) -> void:
		var center := global_position + global_basis.z * (1.2 if kind == BRUTE else 0.8)
		Effects.flash(self, center + Vector3.UP * 0.1, neon, slam_radius, 0.3)
		Effects.shake(self, 0.35 if kind == BRUTE else 0.45)
		if kind == JUGGERNAUT:
			_say(&"stomp")
		var to_player := player.global_position - center
		to_player.y = 0.0
		var damage := attack_damage if kind == BRUTE else attack_damage * 3
		if to_player.length() <= slam_radius and absf(player.global_position.y - global_position.y) < 1.5:
			player.health.take_damage(damage)


	## The Crawler's wind-up: its trim flashes white-hot.
	func _flash_warning() -> void:
		Effects.flash(self, global_position + Vector3.UP * 0.5, Color(1, 1, 0.6), 1.2, attack_hit_time)


	## The Crawler blows up: hurts the player (and every enemy) within slam_radius, then dies.
	func _self_destruct() -> void:
		health.take_damage(health.current + 1000, Health.Kind.EXPLOSION)


	func _explode_blast() -> void:
		var center := global_position + Vector3.UP * 0.5
		Combat.explode(self, center, slam_radius, attack_damage, neon, true)
		var player := get_player()
		if player != null:
			var offset := player.global_position - center
			offset.y = 0.0
			if offset.length() <= slam_radius + 0.3 and absf(player.global_position.y - global_position.y) < 2.0:
				player.health.take_damage(attack_damage)


	func _eye_position() -> Vector3:
		if is_robot():
			var gun_bone := _skeleton.find_bone("Gun")
			var muzzle := _skeleton.global_transform * _skeleton.get_bone_global_pose(gun_bone)
			return muzzle.origin + global_basis.z * body_radius * 0.9
		var head := _skeleton.find_bone("head")
		var pose := _skeleton.global_transform * _skeleton.get_bone_global_pose(head)
		# The head bone sits at the neck; the eye is a little higher, at the front of the head.
		return pose.origin + Vector3.UP * body_height * 0.1 + global_basis.z * body_radius * 0.8


	func _on_damaged(_amount: int, _kind: Health.Kind) -> void:
		if _state == State.DEAD or health.is_dead():
			return
		_say(&"hurt", -3.0)
		if _state == State.CHASE and tier == Tier.NORMAL and _anim.has_animation(&"hit"):
			_anim.play(&"hit", 0.05)
			_anim.queue(&"walk")


	func _play(clip: StringName) -> void:
		if _anim.current_animation != clip and (_anim.current_animation != &"hit" or not _anim.is_playing()):
			_anim.play(clip, 0.2)


	func _say(event: StringName, volume_db := 0.0) -> void:
		var path: String = VOICE_DIRS[1 if is_robot() else 0] + "%s_%s.ogg" % [EnemyTypes.NAMES[kind], event]
		if not ResourceLoader.exists(path):
			return
		_voice.stream = load(path)
		_voice.volume_db = volume_db
		_voice.pitch_scale = randf_range(0.92, 1.08)
		_voice.play()


	# ========================================================
	# DEATH
	# ========================================================

	## Plays the fall, then dissolves (the base Enemy dissolves straight away). Robots spark and burst; a
	## Crawler blows up whatever killed it.
	func _die() -> void:
		_state = State.DEAD
		_health_bar_fill.visible = false
		_health_label.visible = false
		_anim.speed_scale = 1.0
		_say(&"death")
		if kind == CRAWLER:
			_explode_blast()
			Effects.dissolve(self, 0.35, neon)
			return
		_anim.play(&"death", 0.05)
		Effects.flash(self, global_position + Vector3.UP * top_height() * 0.5, neon, 1.0, 0.25)
		if is_robot():
			Effects.flash(self, global_position + Vector3.UP * top_height() * 0.6, Color(1, 0.7, 0.3), 1.6, 0.18)
		var wait := 1.15
		if is_robot():
			wait = 0.9 if kind != JUGGERNAUT else 1.3
		await get_tree().create_timer(wait).timeout
		if is_instance_valid(self):
			if kind == JUGGERNAUT:
				Effects.flash(self, global_position + Vector3.UP, Color(1, 0.6, 0.2), 3.0, 0.4)
				Effects.shake(self, 0.3)
				AudioManager.play_sfx("explosion", -3.0, 0.8)
			Effects.dissolve(self, DISSOLVE_TIME, death_edge_color())
