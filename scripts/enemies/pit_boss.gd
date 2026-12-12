class_name PitBoss
extends Enemy
## The Arena's final boss, alone in The House: THE PIT BOSS, a gold slot machine the size of a car ringed by
## three giant dice. It moves like the ball on the roulette wheel it lives on: it rides the rim, slows down,
## rattles and drops into a pocket, then plays one of its games before it rolls again.
##   SPIRAL  - spins on the spot and fires arms of gold bolts in a spiral (three arms that switch direction
##             below half health). Walk round with it, or put a pillar between you.
##   DICE    - red circles mark where giant dice will land; each one crashes down and blows up a moment later.
##   CHARGE  - a "!" and a red lane across the wheel, then it rolls straight through, hurting whatever it hits.
##   JACKPOT - (below half health) rolls to the hub, flashes 777 and bursts rings of bolts outward, with gaps.
## While it rolls it takes aimed potshots. At half health it goes DOUBLE OR NOTHING: faster and meaner.
## At 75% and 50% health it charges the player's Infinite Pistol and at 25% drops health, like the First Descendant.

enum State { INTRO, ORBIT, DROP, SPIRAL, DICE, CHARGE_WINDUP, CHARGE, JACKPOT, DEAD }
enum Attack { SPIRAL, DICE, CHARGE, JACKPOT }

const SLOT_MODEL := "res://assets/models/CasinoSection/slot_machine_gold.glb"
const DICE_MODEL := "res://assets/models/CasinoSection/giant_dice.glb"
const MODEL_SCALE := 1.9
const ORBIT_RADIUS := 11.0
## The charge stops this far from the wheel's centre (inside the rim).
const CHARGE_LIMIT := 12.5
const HOVER := 0.45
## Bolts fly this high above the floor: under the pillars' tops, so pillars are cover.
const BOLT_HEIGHT := 0.6
const DICE_RADIUS := 2.6

## The wheel's centre (The House's boss spawn). Set before adding it to the scene.
@export var center := Vector3.ZERO
@export var bolt_damage := 7
@export var dice_damage := 18
@export var charge_damage := 22

var state := State.INTRO

var _state_time := 0.0
var _life := 0.0
var _angle := 0.0
var _angular_speed := 0.0
var _direction := 1.0
var _orbit_time := 3.0
var _shot_timer := 0.0
var _spin := 0.0
var _last_attack := -1
var _phase2 := false
var _model: Node3D
var _dice: Array[Node3D] = []
var _bolt := WeaponData.new()
var _ring_bolt := WeaponData.new()
var _warning: Label3D
var _jackpot_sign: Label3D
var _glow: OmniLight3D
var _charge_to := Vector3.ZERO
var _charge_hit := false
var _lane: MeshInstance3D
var _dice_left := 0
var _rings_fired := 0
var _drops_left := [0.75, 0.5, 0.25]
## Telegraph circles and falling dice still in the world, so they can be cleaned up when it dies.
var _props: Array[Node3D] = []
var _last_sound_msec := -1000


func _ready() -> void:
	super()
	health.invulnerable = true
	health.changed.connect(_on_health_changed)
	_bolt.damage = bolt_damage
	_bolt.projectile_speed = 12.5
	_bolt.projectile_size = 0.24
	_bolt.projectile_color = Color(1.0, 0.75, 0.25)
	_bolt.projectile_range = 40.0
	_ring_bolt.damage = bolt_damage
	_ring_bolt.projectile_speed = 9.5
	_ring_bolt.projectile_size = 0.3
	_ring_bolt.projectile_color = Color(1.0, 0.2, 0.45)
	_ring_bolt.projectile_range = 40.0
	_build_model()
	global_position = center
	_model.scale = Vector3.ONE * 0.01
	_enter(State.INTRO)


func _build_model() -> void:
	_model = Node3D.new()
	_model.name = "Model"
	add_child(_model)
	var slot := (load(SLOT_MODEL) as PackedScene).instantiate() as Node3D
	slot.scale = Vector3.ONE * MODEL_SCALE
	# The machine's origin is at its back-left corner: centre it on the body.
	slot.position = Vector3(-0.155, 0.0, -0.04) * MODEL_SCALE
	_model.add_child(slot)
	var dice_scene := load(DICE_MODEL) as PackedScene
	for i in 3:
		var die := dice_scene.instantiate() as Node3D
		die.scale = Vector3.ONE * 0.55
		_model.add_child(die)
		_dice.append(die)
	_glow = OmniLight3D.new()
	_glow.light_color = Color(1.0, 0.7, 0.3)
	_glow.light_energy = 2.5
	_glow.omni_range = 8.0
	_glow.position = Vector3(0, 2.5, 1.5)
	add_child(_glow)
	_warning = _sign("!", Color(1, 0.2, 0.1), 110, 5.6)
	_warning.name = &"Warning"   # NoWorldText keeps the bosses' "!" signs by this name
	_jackpot_sign = _sign("777", Color(1, 0.8, 0.25), 150, 6.2)


func _sign(text: String, color: Color, size: int, height: float) -> Label3D:
	var label := Label3D.new()
	label.text = text
	label.modulate = color
	label.font_size = size
	label.outline_size = 24
	label.pixel_size = 0.012
	label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	label.no_depth_test = true
	label.position.y = height
	label.visible = false
	add_child(label)
	return label


func _physics_process(delta: float) -> void:
	_state_time += delta
	_life += delta
	_animate_dice(delta)
	var player := get_player()
	match state:
		State.INTRO:
			_intro()
		State.ORBIT:
			_orbit(delta, player)
		State.DROP:
			_drop(delta)
		State.SPIRAL:
			_spiral(delta)
		State.DICE:
			_hold(delta)
			if _dice_left <= 0 and _state_time > 1.0:
				_enter(State.ORBIT)
		State.CHARGE_WINDUP:
			_hold(delta)
			if player:
				face(player.global_position - global_position, delta, 10.0)
			_glow.light_energy = 2.5 + sin(_state_time * 30.0) * 2.0
			if _state_time >= (0.55 if _phase2 else 0.75):
				_enter(State.CHARGE)
		State.CHARGE:
			_charge(delta, player)
		State.JACKPOT:
			_jackpot(delta)
	if state != State.CHARGE and state != State.CHARGE_WINDUP and state != State.SPIRAL and player:
		face(player.global_position - global_position, delta, 6.0)
	# Hover with a slow bob.
	var target_y := center.y + HOVER + sin(_life * 2.2) * 0.12
	velocity.y = (target_y - global_position.y) * 10.0
	move_and_slide()


func _enter(new_state: State) -> void:
	state = new_state
	_state_time = 0.0
	_warning.visible = new_state == State.CHARGE_WINDUP
	_jackpot_sign.visible = new_state == State.JACKPOT
	if _lane and new_state != State.CHARGE_WINDUP and new_state != State.CHARGE:
		_lane.queue_free()
		_lane = null
	match new_state:
		State.INTRO:
			var tween := create_tween()
			tween.tween_property(_model, "scale", Vector3.ONE, 1.4).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
			tween.parallel().tween_property(_model, "rotation:y", TAU * 3.0, 1.4).set_ease(Tween.EASE_OUT)
			Effects.flash(self, center + Vector3.UP, Color(1, 0.75, 0.3), 6.0, 0.8)
		State.ORBIT:
			_orbit_time = randf_range(2.2, 3.4) * (0.75 if _phase2 else 1.0)
			_shot_timer = 0.6
			var offset := global_position - center
			_angle = atan2(offset.z, offset.x)
			if randf() < 0.35:
				_direction = -_direction
		State.SPIRAL:
			_shot_timer = 0.0
			_spin = randf() * TAU
		State.DICE:
			_drop_dice()
		State.CHARGE_WINDUP:
			_aim_charge()
		State.CHARGE:
			_charge_hit = false
			AudioManager.play_sfx("boss_stomp", -4.0, 0.8)
		State.JACKPOT:
			_rings_fired = 0
			Effects.float_text(self, global_position + Vector3.UP * 6.8, "JACKPOT!", Color(1, 0.8, 0.25), 1.4)


func _intro() -> void:
	_set_horizontal(Vector3.ZERO, 1.0)
	if _state_time >= 1.6:
		health.invulnerable = false
		Effects.shake(self, 0.6)
		get_tree().call_group("hud", "track_boss", self)
		_enter(State.ORBIT)


## Rides the rim like the ball, speeding up, with potshots at the player.
func _orbit(delta: float, player: Player) -> void:
	var top_speed := 1.5 if _phase2 else 1.1
	_angular_speed = move_toward(_angular_speed, top_speed, 1.5 * delta)
	_angle += _angular_speed * _direction * delta
	_steer_to(center + Vector3(cos(_angle), 0.0, sin(_angle)) * ORBIT_RADIUS, delta, 7.0)
	_model.rotation.z = lerpf(_model.rotation.z, -0.12 * _direction * _angular_speed, 1.0 - exp(-4.0 * delta))
	_shot_timer -= delta
	if player and _shot_timer <= 0.0 and _state_time > 0.6:
		_shot_timer = 0.45 if _phase2 else 0.7
		var to_player := player.global_position - global_position
		_shoot(atan2(to_player.x, to_player.z) + randf_range(-0.05, 0.05), _bolt)
	if _state_time >= _orbit_time:
		_enter(State.DROP)


## Slows down and rattles between pockets before it settles.
func _drop(delta: float) -> void:
	_angular_speed = move_toward(_angular_speed, 0.0, 2.5 * delta)
	var rattle := sin(_state_time * 26.0) * 0.06 * (1.0 - _state_time / 0.8)
	_angle += (_angular_speed * _direction + rattle) * delta
	_steer_to(center + Vector3(cos(_angle), 0.0, sin(_angle)) * ORBIT_RADIUS, delta, 7.0)
	_model.rotation.z = lerpf(_model.rotation.z, 0.0, 1.0 - exp(-6.0 * delta))
	if _state_time >= 0.8:
		_angular_speed = 0.0
		Effects.flash(self, global_position + Vector3.UP * 0.2, Color(1, 0.75, 0.3), 2.5, 0.3)
		_start_attack(_pick_attack())


func _pick_attack() -> int:
	var options := [Attack.SPIRAL, Attack.DICE, Attack.CHARGE]
	if _phase2:
		options.append(Attack.JACKPOT)
	options.erase(_last_attack)
	var attack: int = options.pick_random()
	_last_attack = attack
	return attack


func _start_attack(attack: int) -> void:
	match attack:
		Attack.SPIRAL:
			_enter(State.SPIRAL)
		Attack.DICE:
			_enter(State.DICE)
		Attack.CHARGE:
			_enter(State.CHARGE_WINDUP)
		Attack.JACKPOT:
			_enter(State.JACKPOT)


func _spiral(delta: float) -> void:
	_hold(delta)
	var duration := 3.6 if _phase2 else 3.0
	var arms := 3 if _phase2 else 2
	var spin_rate := 1.9
	if _phase2 and _state_time > duration * 0.5:
		spin_rate = -2.2
	_spin += spin_rate * delta
	_model.rotation.y += spin_rate * 1.5 * delta
	_shot_timer -= delta
	while _shot_timer <= 0.0:
		_shot_timer += 0.085
		for arm in arms:
			_shoot(_spin + arm * TAU / arms, _bolt)
	if _state_time >= duration:
		_enter(State.ORBIT)


## Red circles on the floor where the dice will land: on the player, where they're heading, and round them.
func _drop_dice() -> void:
	var player := get_player()
	if player == null:
		_dice_left = 0
		return
	var count := 5 if _phase2 else 3
	_dice_left = count
	var heading := Vector3(player.velocity.x, 0.0, player.velocity.z) * 0.7
	for i in count:
		var target := player.global_position
		if i == 1:
			target += heading
		elif i > 1:
			var angle := randf() * TAU
			target += Vector3(cos(angle), 0.0, sin(angle)) * randf_range(3.0, 5.5)
		target = _inside_wheel(target, CHARGE_LIMIT)
		target.y = center.y
		_land_die(target, i * 0.28)


func _land_die(target: Vector3, delay: float) -> void:
	var marker := MeshInstance3D.new()
	var disc := CylinderMesh.new()
	disc.top_radius = DICE_RADIUS
	disc.bottom_radius = DICE_RADIUS
	disc.height = 0.02
	disc.radial_segments = 40
	var material := StandardMaterial3D.new()
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	material.albedo_color = Color(1.0, 0.1, 0.08, 0.0)
	disc.material = material
	marker.mesh = disc
	marker.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	get_tree().current_scene.add_child(marker)
	marker.global_position = target + Vector3.UP * 0.06
	_props.append(marker)
	var warn := 1.1 if not _phase2 else 0.9
	var tween := marker.create_tween()
	tween.tween_interval(delay)
	tween.tween_property(material, "albedo_color:a", 0.45, warn * 0.5)
	tween.tween_property(material, "albedo_color:a", 0.2, warn * 0.25)
	tween.tween_property(material, "albedo_color:a", 0.55, warn * 0.25)
	tween.tween_callback(func() -> void: _crash_die(target, marker))


func _crash_die(target: Vector3, marker: MeshInstance3D) -> void:
	if state == State.DEAD or not is_inside_tree():
		return
	var die := (load(DICE_MODEL) as PackedScene).instantiate() as Node3D
	get_tree().current_scene.add_child(die)
	die.global_position = target + Vector3.UP * 12.0
	die.rotation = Vector3(randf() * TAU, randf() * TAU, randf() * TAU)
	die.scale = Vector3.ONE * 0.9
	_props.append(die)
	var tween := die.create_tween()
	tween.tween_property(die, "global_position", target + Vector3.UP * 0.75, 0.3).set_ease(Tween.EASE_IN).set_trans(Tween.TRANS_QUAD)
	tween.tween_callback(func() -> void:
		_dice_left -= 1
		if state == State.DEAD:
			return
		Combat.explode(self, target, DICE_RADIUS, dice_damage, Color(1, 0.35, 0.2), false)
		Effects.shake(self, 0.3)
		if is_instance_valid(marker):
			marker.queue_free())
	tween.tween_interval(0.5)
	tween.tween_property(die, "scale", Vector3.ONE * 0.01, 0.3)
	tween.tween_callback(die.queue_free)


## Picks the far end of a straight lane through the player and shows it on the floor.
func _aim_charge() -> void:
	var player := get_player()
	var from := global_position
	var direction := (player.global_position - from) if player else (center - from)
	direction.y = 0.0
	if direction.length() < 0.5:
		direction = center - from
		direction.y = 0.0
	direction = direction.normalized()
	# Ray from the boss to the circle of radius CHARGE_LIMIT round the centre.
	var offset := from - center
	offset.y = 0.0
	var b := offset.dot(direction)
	var c := offset.length_squared() - CHARGE_LIMIT * CHARGE_LIMIT
	var distance := -b + sqrt(maxf(b * b - c, 0.0))
	_charge_to = from + direction * maxf(distance, 2.0)
	_charge_to.y = center.y
	_lane = MeshInstance3D.new()
	var box := BoxMesh.new()
	box.size = Vector3(2.4, 0.02, from.distance_to(_charge_to))
	var material := StandardMaterial3D.new()
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	material.albedo_color = Color(1.0, 0.1, 0.08, 0.35)
	box.material = material
	_lane.mesh = box
	_lane.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	get_tree().current_scene.add_child(_lane)
	var middle := (from + _charge_to) * 0.5
	_lane.global_position = Vector3(middle.x, center.y + 0.07, middle.z)
	_lane.look_at(Vector3(_charge_to.x, center.y + 0.07, _charge_to.z), Vector3.UP)


func _charge(delta: float, player: Player) -> void:
	var to_target := _charge_to - global_position
	to_target.y = 0.0
	var speed := 28.0 if _phase2 else 24.0
	# Never overshoot the end of the lane: the last step is only as long as what's left.
	var step := minf(speed, to_target.length() / maxf(delta, 0.001))
	velocity.x = to_target.normalized().x * step
	velocity.z = to_target.normalized().z * step
	_model.rotation.y += 18.0 * delta
	if player and not _charge_hit:
		var gap := player.global_position - global_position
		gap.y = 0.0
		if gap.length() < 2.4:
			_charge_hit = true
			player.health.take_damage(charge_damage)
			Effects.shake(self, 0.5)
	# Done at the end of the lane, or when a pillar stops it.
	if to_target.length() < 0.3 or _state_time > 1.4 or (_state_time > 0.25 and get_real_velocity().length() < 4.0):
		velocity.x = 0.0
		velocity.z = 0.0
		Effects.flash(self, global_position + Vector3.UP * 0.3, Color(1, 0.4, 0.2), 4.0, 0.4)
		Effects.shake(self, 0.45)
		AudioManager.play_sfx("explosion", -8.0, 0.7)
		if _phase2:
			_ring(14, 0.0, _bolt)
		_enter(State.ORBIT)


func _jackpot(delta: float) -> void:
	if _state_time < 0.9:
		_steer_to(center, delta, 5.0)
		return
	_hold(delta)
	_model.rotation.y += 3.0 * delta
	var due := int((_state_time - 0.9) / 0.6) + 1
	while _rings_fired < mini(due, 3):
		_ring(24, _rings_fired * 0.13, _ring_bolt, 3)
		_rings_fired += 1
	if _rings_fired >= 3 and _state_time > 0.9 + 3 * 0.6:
		_enter(State.ORBIT)


## count bolts in a ring, rotated by offset; leaves gaps gaps (a run of 2 missing bolts each) to slip through.
func _ring(count: int, offset: float, data: WeaponData, gaps := 0) -> void:
	var gap_starts: Array[int] = []
	for g in gaps:
		gap_starts.append(randi() % count)
	for i in count:
		var skip := false
		for start in gap_starts:
			if posmod(i - start, count) < 2:
				skip = true
		if not skip:
			_shoot(offset + i * TAU / count, data)


func _shoot(yaw: float, data: WeaponData) -> void:
	var direction := Vector3(sin(yaw), 0.0, cos(yaw))
	var bullet := Projectile.new()
	bullet.cruise_height = center.y + BOLT_HEIGHT
	get_tree().current_scene.add_child(bullet)
	bullet.launch(data, global_position + Vector3.UP * 1.4 + direction * 1.7, direction, Combat.ENEMY_SHOT_MASK)
	var now := Time.get_ticks_msec()
	if now - _last_sound_msec >= 70:
		_last_sound_msec = now
		AudioManager.play_sfx("boss_bolt", -12.0, randf_range(0.9, 1.1))


## The dice circle the machine like a shield; faster while it attacks.
func _animate_dice(delta: float) -> void:
	var fast := state == State.SPIRAL or state == State.JACKPOT or state == State.CHARGE
	for i in _dice.size():
		var die := _dice[i]
		var angle := _life * (3.2 if fast else 1.4) + i * TAU / 3.0
		die.position = Vector3(cos(angle) * 2.7, 2.0 + sin(_life * 2.0 + i) * 0.5, sin(angle) * 2.7)
		die.rotate_x(delta * 1.7)
		die.rotate_y(delta * 1.1)


## Heads for target, braking in time to stop on it (rolling out from the hub used to overshoot the rim).
func _steer_to(target: Vector3, delta: float, sharpness: float) -> void:
	var offset := target - global_position
	offset.y = 0.0
	var distance := offset.length()
	if distance < 0.001:
		_set_horizontal(Vector3.ZERO, delta)
		return
	var speed := minf(minf(distance * sharpness, 20.0), sqrt(2.0 * 45.0 * distance))
	_set_horizontal(offset / distance * speed, delta)


func _hold(delta: float) -> void:
	_set_horizontal(Vector3.ZERO, delta)


func _set_horizontal(target: Vector3, delta: float) -> void:
	velocity.x = move_toward(velocity.x, target.x, 60.0 * delta)
	velocity.z = move_toward(velocity.z, target.z, 60.0 * delta)


func _inside_wheel(point: Vector3, radius: float) -> Vector3:
	var offset := point - center
	offset.y = 0.0
	if offset.length() > radius:
		offset = offset.normalized() * radius
	return center + offset


func _on_health_changed(current: int, maximum: int) -> void:
	while not _drops_left.is_empty() and current > 0 and current <= maximum * _drops_left[0]:
		var threshold: float = _drops_left.pop_front()
		if threshold <= 0.25:
			for i in 2:
				Loot.spawn_item(self, LootPickup.Kind.HEALTH, 25, global_position + Vector3.UP * 2.0, Loot.landing_spot(self, global_position, 3.0, 4.5))
		else:
			# No ammo: it charges the Infinite Pistol, and a pistol hit makes the boss spill ammo (Loot.pistol_spill).
			var player := get_player()
			if player and player.arsenal.pistol and not player.arsenal.pistol.is_full():
				player.arsenal.charge_pistol()
				get_tree().call_group("hud", "show_message", "INFINITE PISTOL CHARGED!", 1.6)
	if not _phase2 and current > 0 and current <= maximum * 0.5:
		_phase2 = true
		Effects.float_text(self, global_position + Vector3.UP * 6.4, "DOUBLE OR NOTHING!", Color(1, 0.3, 0.2), 1.3)
		Effects.flash(self, global_position + Vector3.UP * 2.0, Color(1, 0.3, 0.2), 5.0, 0.5)
		Effects.shake(self, 0.5)
		_glow.light_color = Color(1.0, 0.25, 0.15)


func _die() -> void:
	state = State.DEAD
	_warning.visible = false
	_jackpot_sign.visible = false
	set_physics_process(false)
	if _lane:
		_lane.queue_free()
	for prop in _props:
		if is_instance_valid(prop) and prop is MeshInstance3D and (prop as MeshInstance3D).mesh is CylinderMesh:
			prop.queue_free()
	Effects.shake(self, 0.8)
	Effects.float_text(self, global_position + Vector3.UP * 6.0, "THE HOUSE IS BROKE", Color(1, 0.8, 0.25), 1.5)
	# The prize: a Legendary weapon on top of the normal drop.
	Loot.spawn_weapon(self, WeaponSlot.new(WeaponLibrary.random_drop(Rarity.Tier.LEGENDARY)), global_position + Vector3.UP * 2.0,
		Loot.landing_spot(self, global_position, 2.0, 3.0))
	var tween := create_tween()
	for i in 5:
		tween.tween_callback(func() -> void:
			Effects.flash(self, global_position + Vector3(randf_range(-1.5, 1.5), randf_range(1.0, 4.0), randf_range(-1.5, 1.5)),
				Color(1, 0.7, 0.25), 2.2, 0.3)
			AudioManager.play_sfx("explosion", -6.0, randf_range(0.8, 1.1)))
		tween.tween_interval(0.25)
	tween.tween_property(_model, "rotation:z", 0.5, 0.6).set_ease(Tween.EASE_IN)
	tween.tween_callback(func() -> void: Effects.dissolve(self, 2.0, Color(1, 0.7, 0.2)))
