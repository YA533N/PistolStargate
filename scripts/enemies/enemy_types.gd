
class_name EnemyTypes
extends Node
## Standalone spawner for Scout, Gunner and Brute enemy archetypes.

enum Kind { SCOUT, GUNNER, BRUTE }

# ============================================================
# ALIEN MODELS
# ============================================================

const SCOUT_MODEL: PackedScene = preload(
	"res://scripts/enemies/AlienModels/Alien_Pack/Model/Alien2_Mesh.fbx"
)

const GUNNER_MODEL: PackedScene = preload(
	"res://scripts/enemies/AlienModels/Alien_Pack/Model/Alien3_Mesh.fbx"
)

const BRUTE_MODEL: PackedScene = preload(
	"res://scripts/enemies/AlienModels/Alien_Pack/Model/Alien4_Mesh.fbx"
)

# Change this if the imported models are too large or too small.
const ALIEN_MODEL_SCALE := 1.0


# ============================================================
# AUTOMATIC SPAWNING SETTINGS
# ============================================================

@export_group("Automatic Spawning")
@export var spawn_on_ready: bool = true

@export_group("Enemy Spawn Positions")
@export var scout_position: Vector3 = Vector3(-5, 0, 5)
@export var gunner_position: Vector3 = Vector3(5, 0, 5)
@export var brute_position: Vector3 = Vector3(0, 0, -5)

var _enemies_spawned := false
var _trooper: Node3D
var _trooper_was_visible := false


func _ready() -> void:
	if not spawn_on_ready:
		return

	if GameState.proving_grounds_checkpoint == "boss":
		return

	_trooper = get_tree().current_scene.get_node_or_null("OrangeTrooper") as Node3D

	if _trooper != null:
		_trooper_was_visible = _trooper.visible


func _process(_delta: float) -> void:
	if not spawn_on_ready or _enemies_spawned:
		return

	if not is_instance_valid(_trooper):
		return

	if _trooper_was_visible and not _trooper.visible:
		_enemies_spawned = true
		_spawn_default_enemies()


func _spawn_default_enemies() -> void:
	spawn_enemy(Kind.SCOUT, scout_position)
	spawn_enemy(Kind.GUNNER, gunner_position)
	spawn_enemy(Kind.BRUTE, brute_position)


# ============================================================
# ENEMY SPAWNING
# ============================================================

func spawn_enemy(kind: Kind, world_position: Vector3) -> Enemy:
	var enemy := Archetype.new()
	enemy.configure(kind)

	var parent := get_tree().current_scene
	if parent == null:
		parent = self

	parent.add_child(enemy)
	enemy.global_position = world_position

	return enemy


# ============================================================
# ENEMY ARCHETYPE
# ============================================================

class Archetype:
	extends Enemy

	const SCOUT := 0
	const GUNNER := 1
	const BRUTE := 2

	const HEALTH_BAR_SEGMENTS := 10

	var kind := SCOUT

	var max_health := 55
	var move_speed := 4.5
	var melee_range := 1.5
	var attack_range := 1.5
	var attack_damage := 8
	var attack_cooldown := 1.0
	var preferred_range := 8.0

	var body_radius := 0.35
	var body_height := 1.4

	var _attack_time := 0.0
	var _gun: WeaponData

	var _health_component: Health
	var _health_bar_fill: Label3D
	var _health_label: Label3D


	func configure(archetype_kind: int) -> void:
		kind = archetype_kind

		match kind:
			SCOUT:
				display_name = "Scout"
				max_health = 55
				move_speed = 4.5
				melee_range = 1.5
				attack_range = melee_range
				attack_damage = 8
				attack_cooldown = 1.0
				body_radius = 0.35
				body_height = 1.4

			GUNNER:
				display_name = "Gunner"
				max_health = 75
				move_speed = 2.5
				attack_range = 16.0
				attack_damage = 7
				attack_cooldown = 1.2
				preferred_range = 8.0
				body_radius = 0.42
				body_height = 1.7

				_gun = WeaponData.new()
				_gun.damage = attack_damage
				_gun.projectile_speed = 14.0
				_gun.projectile_size = 0.16
				_gun.projectile_color = Color(0.85, 0.25, 0.16)
				_gun.projectile_range = attack_range

			BRUTE:
				display_name = "Brute"
				max_health = 220
				move_speed = 1.6
				melee_range = 2.0
				attack_range = melee_range
				attack_damage = 20
				attack_cooldown = 1.8
				body_radius = 0.65
				body_height = 2.4

		money_drop = Vector2i(5, 12) if kind == BRUTE else Vector2i(3, 8)

		collision_layer = 4
		collision_mask = 3

		_build_body()


	func _ready() -> void:
		super()

		_gun = _gun if _gun != null else WeaponData.new()

		_health_component = get_node_or_null("Health") as Health

		_create_health_bar()

		if _health_component != null:
			_health_component.changed.connect(_on_health_changed)

			_update_health_bar(
				_health_component.current,
				_health_component.max_health
			)


	# ========================================================
	# BUILD ENEMY BODY AND MODEL
	# ========================================================

	func _build_body() -> void:
		# Keep the collision capsule for enemy physics.
		var shape := CapsuleShape3D.new()
		shape.radius = body_radius
		shape.height = body_height

		var collision := CollisionShape3D.new()
		collision.position.y = body_height * 0.5
		collision.shape = shape
		add_child(collision)

		# Select the correct alien model.
		var model_scene: PackedScene

		match kind:
			SCOUT:
				model_scene = EnemyTypes.SCOUT_MODEL
			GUNNER:
				model_scene = EnemyTypes.GUNNER_MODEL
			BRUTE:
				model_scene = EnemyTypes.BRUTE_MODEL
			_:
				return

		# Instantiate the imported FBX model.
		var alien_model := model_scene.instantiate() as Node3D

		if alien_model == null:
			push_error("Could not instantiate alien model for " + display_name)
			return

		alien_model.name = display_name + "Model"
		alien_model.scale = Vector3.ONE * EnemyTypes.ALIEN_MODEL_SCALE

		add_child(alien_model)

		# Health component.
		var health_component := Health.new()
		health_component.name = "Health"
		health_component.max_health = max_health
		health_component.number_height = body_height + 0.3
		add_child(health_component)


	# ========================================================
	# HEALTH BAR CREATION
	# ========================================================

	func _create_health_bar() -> void:
		_health_bar_fill = Label3D.new()
		_health_bar_fill.name = "HealthBarFill"
		_health_bar_fill.text = "██████████"
		_health_bar_fill.font_size = 48
		_health_bar_fill.pixel_size = 0.0035
		_health_bar_fill.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		_health_bar_fill.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		_health_bar_fill.no_depth_test = true
		_health_bar_fill.modulate = Color(0.1, 1.0, 0.1)
		_health_bar_fill.outline_size = 0
		_health_bar_fill.position = Vector3(0, body_height + 0.4, 0)
		add_child(_health_bar_fill)

		_health_label = Label3D.new()
		_health_label.name = "HealthBarLabel"
		_health_label.text = display_name
		_health_label.font_size = 32
		_health_label.pixel_size = 0.0035
		_health_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		_health_label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		_health_label.no_depth_test = true
		_health_label.modulate = Color.WHITE
		_health_label.outline_size = 8
		_health_label.position = Vector3(0, body_height + 0.75, 0)
		add_child(_health_label)


	# ========================================================
	# HEALTH BAR UPDATES
	# ========================================================

	func _on_health_changed(current: int, maximum: int) -> void:
		_update_health_bar(current, maximum)


	func _update_health_bar(current: int, maximum: int) -> void:
		if _health_bar_fill == null:
			return

		var health_ratio := clampf(
			float(current) / maxf(float(maximum), 1.0),
			0.0,
			1.0
		)

		var remaining_segments := roundi(
			health_ratio * HEALTH_BAR_SEGMENTS
		)

		_health_bar_fill.text = "█".repeat(remaining_segments)

		if health_ratio > 0.6:
			_health_bar_fill.modulate = Color(0.1, 1.0, 0.1)
		elif health_ratio > 0.3:
			_health_bar_fill.modulate = Color(1.0, 0.8, 0.05)
		else:
			_health_bar_fill.modulate = Color(1.0, 0.1, 0.1)


	# ========================================================
	# ENEMY AI
	# ========================================================

	func _physics_process(delta: float) -> void:
		apply_gravity(delta)

		_attack_time = maxf(_attack_time - delta, 0.0)

		var target_velocity := Vector3.ZERO
		var player := get_player()

		if player != null:
			var offset := player.global_position - global_position
			offset.y = 0.0

			var distance := offset.length()
			var direction := offset.normalized()

			if kind == GUNNER:
				if distance > preferred_range + 1.0:
					target_velocity = direction * move_speed
				elif distance < preferred_range - 2.0:
					target_velocity = -direction * move_speed

				if distance <= attack_range and _attack_time == 0.0:
					_shoot(direction)
					_attack_time = attack_cooldown

			elif distance > melee_range:
				target_velocity = direction * move_speed

			elif _attack_time == 0.0:
				player.health.take_damage(attack_damage)
				_attack_time = attack_cooldown

			face(offset, delta)

		velocity.x = move_toward(
			velocity.x,
			target_velocity.x,
			20.0 * delta
		)

		velocity.z = move_toward(
			velocity.z,
			target_velocity.z,
			20.0 * delta
		)

		move_and_slide()


	# ========================================================
	# GUNNER PROJECTILE
	# ========================================================

	func _shoot(direction: Vector3) -> void:
		var projectile := Projectile.new()

		var parent := get_tree().current_scene
		if parent == null:
			parent = self

		parent.add_child(projectile)

		projectile.launch(
			_gun,
			global_position + Vector3.UP * (body_height * 0.65),
			direction,
			Combat.ENEMY_SHOT_MASK
		)
