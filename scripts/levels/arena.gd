extends Node3D
## The Arena (level design by Yaseen): the Lucky Stargate's back lots, the first real level after the Proving
## Grounds. A cyberpunk casino gone to the aliens, fought through as four zones, each locked behind a gate until
## the one before is cleared:
##   0. THE NEON STRIP (the south street, where you arrive): alien packs and the first security robots.
##      Clear it and Gate A opens east into
##   1. THE GENE VAULT (the bio-lab, east): the aliens' nest. Spike traps, low walls, Brutes.
##      Gate C opens north-west into
##   2. THE HIGH ROLLERS' FLOOR (the casino, west): the casino's own security robots, Juggernauts.
##      Gates D (back to the street) and B (the middle) open:
##   3. THE HOUSE (the vault in the middle): a last robot wave, then THE FIRST DESCENDANT, back for more.
##      Beat him and the House is cleared.
## Each zone's fight starts when you walk in: the gate behind you shuts, the music swings into hot jazz and the
## enemies come in hordes, in packs from the edges of the zone, wave after wave. Between fights the band plays it
## cool. Dying (or leaving for the hub and coming back) restarts you at the zone you'd reached.

const PIT_BOSS := preload("res://scenes/enemies/pit_boss.tscn")
const K := EnemyTypes.Kind

## Most enemies alive at once; the rest of a wave waits its turn.
const MAX_ALIVE := 18
## Enemies come in packs of this size range, one pack every PACK_INTERVAL seconds while there's room.
const PACK_SIZE := Vector2i(3, 5)
const PACK_INTERVAL := 1.8
## Packs appear this far from the player: out of reach but close enough to be in the fight soon.
const SPAWN_DISTANCE := Vector2(13.0, 34.0)
## Spacing of the grid of possible spawn spots in each zone.
const SPAWN_GRID := 2.5
const BREATHER := 3.5
## The objective once the Arena is cleared.
const PORTAL_HOME := "Portal home: west of the strip"

## The zones in order. rect: the zone's floor (x, z, width, depth); a fight starts when the player is inside it.
## start: where the player restarts at this zone. lock: gates shut while its fight is on. open: gates opened
## when it's cleared. Waves list [kind, count] pairs.
const ZONES := [
	{
		"title": "THE NEON STRIP", "rect": Rect2(-59, 19, 118, 40), "start": Vector3(0, 0.1, 44),
		"lock": ["GateA", "GateB", "GateD"], "open": ["GateA"],
		"objective": "Survive the Neon Strip",
		"next": "Gate A open: east to the Gene Vault",
		"waves": [
			{"tip": "They smelled the jackpot on you. Here they come.", "enemies": [[K.SCOUT, 12], [K.GUNNER, 2]]},
			{"tip": "CRAWLERS blow up. Shoot them before they reach you, or in a crowd.", "enemies": [[K.SCOUT, 10], [K.GUNNER, 3], [K.CRAWLER, 4]]},
			{"tip": "ENFORCERS fire in bursts. Grapple out of their sight.", "enemies": [[K.SCOUT, 8], [K.ENFORCER, 3], [K.CRAWLER, 4], [K.DRONE, 2]]},
		],
	},
	{
		"title": "THE GENE VAULT", "rect": Rect2(19, -59, 40, 74), "start": Vector3(40.5, 0.1, 22),
		"lock": ["GateA", "GateC"], "open": ["GateC"],
		"objective": "Purge the Gene Vault",
		"next": "Gate C open: north-west to the High Rollers' Floor",
		"waves": [
			{"tip": "The nest. Mind the spikes.", "enemies": [[K.SCOUT, 14], [K.GUNNER, 3]]},
			{"tip": "BRUTES can't be one-shot. Keep moving.", "enemies": [[K.SCOUT, 8], [K.GUNNER, 4], [K.BRUTE, 1], [K.CRAWLER, 3]]},
			{"tip": "Everything that hatched. All at once.", "enemies": [[K.SCOUT, 12], [K.CRAWLER, 5], [K.BRUTE, 2], [K.DRONE, 3]]},
		],
	},
	{
		"title": "THE HIGH ROLLERS' FLOOR", "rect": Rect2(-59, -59, 58, 74), "start": Vector3(4, 0.1, -38),
		"exclude": Rect2(-19, -19, 38, 38),
		"lock": ["GateC"], "open": ["GateD", "GateB"],
		"objective": "Break the House's security",
		"next": "The House is open: the Pit Boss waits inside",
		"waves": [
			{"tip": "Casino security. DRONES circle: lead your shots.", "enemies": [[K.ENFORCER, 4], [K.DRONE, 5], [K.CRAWLER, 6]]},
			{"tip": "A JUGGERNAUT. Stay out of stomping range.", "enemies": [[K.SCOUT, 10], [K.ENFORCER, 3], [K.GUNNER, 3], [K.JUGGERNAUT, 1]]},
			{"tip": "Last call.", "enemies": [[K.DRONE, 6], [K.ENFORCER, 4], [K.CRAWLER, 8], [K.BRUTE, 2]]},
		],
	},
	{
		"title": "THE HOUSE", "rect": Rect2(-17, -17, 34, 32), "start": Vector3(0, 0.1, 22),
		"lock": ["GateB"], "open": ["GateB"],
		"objective": "Beat the House",
		"next": "",
		# No waves: just the Pit Boss, alone on its roulette wheel (HouseRoom dresses the room).
		"waves": [],
		"boss": true,
	},
]
const GATES := ["GateA", "GateB", "GateC", "GateD"]

@onready var _player: Player = $Player
@onready var _boss_spawn: Marker3D = $BossSpawn

var zone := 0
var wave := 0
## "intro" (the level's first seconds), "waiting" (for the player to walk into the next zone), "fighting" or "done".
var state := "intro"
var _spawn_spots: Array = []
var _alive := 0
var _queue: Array = []
var _boss: PitBoss
## The portal home in the west of the strip. Sealed while any zone's fight is on, so the waves can't be skipped
## by running back to the hub.
@onready var _exit_portal: Portal = $ExitPortal
@onready var _hub_scene: String = _exit_portal.target_scene


func _ready() -> void:
	AudioManager.set_mood(&"lounge")
	zone = clampi(GameState.arena_checkpoint, 0, ZONES.size())
	for gate_name in GATES:
		_gate(gate_name).close()
	for i in mini(zone, ZONES.size()):
		for gate_name in ZONES[i].open:
			_gate(gate_name).open()
	if GameState.arena_done:
		zone = ZONES.size()
		state = "done"
	_tame_prop_glow($Geometry/Casino)
	HouseRoom.build(self, _boss_spawn.global_position)
	_setup.call_deferred()


## The casino props' trim (pillar bases, table rims, dice pips) is pale gold and emissive across whole
## surfaces: under the chandeliers it blew out into white blobs. Their emission is dimmed so only the neon blooms.
func _tame_prop_glow(root: Node) -> void:
	var done := {}
	for node in root.find_children("*", "MeshInstance3D", true, false):
		var mesh_instance := node as MeshInstance3D
		if mesh_instance.mesh == null:
			continue
		for surface in mesh_instance.mesh.get_surface_count():
			var material := mesh_instance.get_active_material(surface) as BaseMaterial3D
			if material == null or not material.emission_enabled:
				continue
			if not done.has(material):
				var dim := material.duplicate() as BaseMaterial3D
				dim.emission_energy_multiplier *= 0.35
				done[material] = dim
			mesh_instance.set_surface_override_material(surface, done[material])


func _setup() -> void:
	# Bake the walkable area now, with the gates as they are, so it doesn't hitch the first fight.
	var map := get_world_3d().navigation_map
	var before := NavigationServer3D.map_get_iteration_id(map)
	LevelNav.ensure(self)
	# The baked region takes effect after the navigation server syncs it, a few frames later: until then the
	# map has no floor and no spot passes.
	for i in 120:
		await get_tree().physics_frame
		if NavigationServer3D.map_get_iteration_id(map) > before:
			break
	for attempt in 60:
		_find_spawn_spots()
		if _spawn_spots.all(func(spots: Array) -> bool: return not spots.is_empty()):
			break
		await get_tree().physics_frame
	# Arriving shows one short line at most: the screen stays on the fight, not on text.
	if state == "done":
		_objective(PORTAL_HOME)
		return
	if zone > 0:
		# Back at a checkpoint, at the zone's gate: only a small pointer at the top, the zone's name shows on entry.
		_player.global_position = ZONES[zone].start
		_objective("Enter " + _title_case(ZONES[zone].title))
	else:
		# You arrive in the middle of the strip: a few seconds to look round before they find you.
		_message("THE ARENA", 2.0)
		await _wait(4.0)
	state = "waiting"


func _physics_process(_delta: float) -> void:
	if state != "waiting" or zone >= ZONES.size():
		return
	var p := _player.global_position
	var z: Dictionary = ZONES[zone]
	if (z.rect as Rect2).has_point(Vector2(p.x, p.z)) and absf(p.y) < 3.0:
		_start_zone()


func _start_zone() -> void:
	state = "fighting"
	var z: Dictionary = ZONES[zone]
	GameState.arena_checkpoint = zone
	for gate_name in z.lock:
		_gate(gate_name).close()
	_seal_portal(true)
	AudioManager.set_mood(&"combat")
	_message(z.title, 2.6)
	await _wait(2.0)
	for w in z.waves.size():
		wave = w
		await _run_wave(z, w)
		if w < z.waves.size() - 1:
			get_tree().call_group("hud", "show_caption", "WAVE CLEARED", 1.6)
			await _wait(BREATHER)
	if z.get("boss", false):
		await _run_boss()
	_zone_cleared()


func _run_wave(z: Dictionary, w: int) -> void:
	var data: Dictionary = z.waves[w]
	_objective("")   # nothing at the top during a fight
	_queue.clear()
	for entry in data.enemies:
		for i in entry[1]:
			_queue.append(entry[0])
	_queue.shuffle()
	# Elites come in the second half of a wave, once the small fry have thinned out.
	_queue.sort_custom(func(a: int, b: int) -> bool: return _is_elite(a) == false and _is_elite(b))
	# The zone's name has just announced the first wave; later waves get the small caption at the bottom.
	if w > 0:
		get_tree().call_group("hud", "show_wave", w + 1)
	var total := _queue.size()
	var spawned := 0
	while not _queue.is_empty() or _alive > 0:
		if not _queue.is_empty() and _alive < MAX_ALIVE:
			var pack := mini(randi_range(PACK_SIZE.x, PACK_SIZE.y), mini(_queue.size(), MAX_ALIVE - _alive))
			_spawn_pack(pack)
			spawned += pack
		await _wait(PACK_INTERVAL if not _queue.is_empty() else 0.25)
		if _player.health.is_dead():
			return


## A pack teleports in together round one spot, out of the player's reach.
func _spawn_pack(count: int) -> void:
	var spots := _spots_for_zone()
	if spots.is_empty():
		return
	var origin: Vector3 = spots.pick_random()
	var near := spots.filter(func(s: Vector3) -> bool: return s.distance_to(origin) < 6.0)
	near.shuffle()
	for i in count:
		var kind: int = _queue.pop_front()
		var spot: Vector3 = near[i % near.size()]
		var enemy := EnemyTypes.spawn(self, kind, spot + Vector3(randf_range(-0.4, 0.4), 0.05, randf_range(-0.4, 0.4)))
		_alive += 1
		enemy.killed.connect(func(_e: Enemy) -> void: _alive -= 1)


## Spawn spots in the current zone a good distance from the player (closer ones if none are that far).
func _spots_for_zone() -> Array:
	var p := _player.global_position
	var all: Array = _spawn_spots[zone]
	var good := all.filter(func(s: Vector3) -> bool:
		var d := s.distance_to(Vector3(p.x, s.y, p.z))
		return d >= SPAWN_DISTANCE.x and d <= SPAWN_DISTANCE.y)
	if good.is_empty():
		good = all.filter(func(s: Vector3) -> bool: return s.distance_to(p) >= 8.0)
	return good


func _run_boss() -> void:
	_objective("")
	_boss = PIT_BOSS.instantiate() as PitBoss
	_boss.center = _boss_spawn.global_position
	add_child(_boss)
	# The tall tower on the strip stands between the camera and the south of the wheel: hide it for the fight.
	var tower := get_node_or_null("Geometry/NeonSlum/tower_block2") as Node3D
	if tower:
		tower.visible = false
	while is_instance_valid(_boss) and not _boss.is_dead():
		await _wait(0.25)
		if _player.health.is_dead():
			return
	if tower:
		tower.visible = true


## Seals the portal home (no veil, a red "SEALED" sign, and walking in only shows a message) or opens it again.
func _seal_portal(sealed: bool) -> void:
	_exit_portal.target_scene = "" if sealed else _hub_scene
	_exit_portal.locked_message = "The portal home is sealed until this fight is over."
	_exit_portal.get_node("Veil").visible = not sealed
	var label := _exit_portal.get_node("Label") as Label3D
	label.text = "SEALED" if sealed else "HUB"
	label.modulate = Color(1.0, 0.3, 0.3) if sealed else Color.WHITE
	if not sealed:
		Effects.flash(self, _exit_portal.global_position + Vector3.UP * 2.0, Color(0.6, 0.9, 1), 3.0, 0.5)


func _zone_cleared() -> void:
	if _player.health.is_dead():
		return
	var z: Dictionary = ZONES[zone]
	for gate_name in z.open:
		_gate(gate_name).open()
		Effects.flash(self, _gate(gate_name).global_position, Color(0.4, 1.0, 0.7), 4.0, 0.6)
	AudioManager.set_mood(&"lounge")
	_seal_portal(false)
	# A breather and a reward: health by the player (never ammo: that only comes from the Infinite Pistol).
	for i in 2:
		Loot.spawn_item(self, LootPickup.Kind.HEALTH, 25, _player.global_position + Vector3.UP * 2.0,
			Loot.landing_spot(_player, _player.global_position, 1.5, 3.0))
	zone += 1
	GameState.arena_checkpoint = zone
	if zone >= ZONES.size():
		state = "done"
		GameState.arena_done = true
		_message("THE HOUSE ALWAYS LOSES", 3.0)
		_objective(PORTAL_HOME)
		return
	state = "waiting"
	# One line in the middle; where to go next stays in the small objective line at the top.
	_message("%s CLEARED" % z.title, 2.5)
	_objective(z.next)


## A grid of floor spots in each zone where an enemy can stand: on the walkable area at ground level, with room
## for a Juggernaut, and not in a zone's excluded part.
func _find_spawn_spots() -> void:
	_spawn_spots.clear()
	var space := get_world_3d().direct_space_state
	var shape := CapsuleShape3D.new()
	shape.radius = 1.0
	shape.height = 2.6
	var query := PhysicsShapeQueryParameters3D.new()
	query.shape = shape
	query.collision_mask = 1
	var map := get_world_3d().navigation_map
	for z in ZONES:
		var spots := []
		var rect: Rect2 = z.rect
		var exclude: Rect2 = z.get("exclude", Rect2())
		var x := rect.position.x + 1.5
		while x < rect.end.x - 1.0:
			var zz := rect.position.y + 1.5
			while zz < rect.end.y - 1.0:
				var p := Vector3(x, 0.0, zz)
				zz += SPAWN_GRID
				if exclude.has_area() and exclude.has_point(Vector2(p.x, p.z)):
					continue
				# The walkable surface sits a little above the floor (the bake's cell height); a rooftop is far above.
				var on_nav := NavigationServer3D.map_get_closest_point(map, p)
				if Vector2(on_nav.x - p.x, on_nav.z - p.z).length() > 0.3 or absf(on_nav.y - p.y) > 0.8:
					continue
				query.transform = Transform3D(Basis.IDENTITY, p + Vector3.UP * 1.45)
				if not space.intersect_shape(query, 1).is_empty():
					continue
				spots.append(p)
			x += SPAWN_GRID
		_spawn_spots.append(spots)


func _is_elite(kind: int) -> bool:
	return kind == K.BRUTE or kind == K.JUGGERNAUT


func _gate(gate_name: String) -> Gate:
	return get_node("Geometry/Gates/" + gate_name) as Gate


func _title_case(text: String) -> String:
	return text.to_lower().capitalize().replace("'S", "'s")


func _message(text: String, duration: float) -> void:
	get_tree().call_group("hud", "show_message", text, duration)


func _objective(text: String) -> void:
	get_tree().call_group("hud", "set_objective", text)


func _wait(seconds: float) -> void:
	await get_tree().create_timer(seconds).timeout
