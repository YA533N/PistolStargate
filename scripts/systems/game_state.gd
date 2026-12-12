extends Node
## Autoload "GameState": run-wide state that survives scene changes.
## Holds the two currencies from the GDD (weapon currency, shown as poker chips, and relic currency), the player's weapons
## between scenes, tutorial progress, and the hub's run state: relics bought, the bar's stock and whether the
## wake-up intro still has to play.

signal currency_changed(weapon_currency: int, relic_currency: int)
## One change to the currencies (negative when spent) and where it came from: &"style" (the style meter pays
## chips for style), &"pickup" (cash on the floor), &"spend", &"cheat" or &"". The HUD wallet shows it as "+12".
signal currency_added(weapon: int, relic: int, source: StringName)
## Every enemy death. The Infinite Pistol charges from these. Emitted by Enemy, not here.
@warning_ignore("unused_signal")
signal enemy_killed(enemy: Node)
## Every hit an enemy takes (amount, Health.Kind). The style meter gives a little style per hit. Emitted by Enemy.
@warning_ignore("unused_signal")
signal enemy_damaged(enemy: Node, amount: int, kind: int)

## A relic was bought (or the run was reset). Player, Arsenal and the style meter re-read their multipliers.
signal relics_changed

var weapon_currency := 0
var relic_currency := 0
## The player's weapons, written by Arsenal whenever they change. Empty at the start of a run.
var loadout := {}
## The Proving Grounds (tutorial) has been beaten at least once this run.
var proving_grounds_done := false
## Where the Proving Grounds restarts after the player dies: "" (the beginning) or "boss".
var proving_grounds_checkpoint := ""
## The Arena: the zone the player has reached (0 the Neon Strip, 1 the Gene Vault, 2 the High Rollers' Floor,
## 3 the House). Dying, or leaving for the hub and coming back, restarts at that zone with the earlier ones open.
var arena_checkpoint := 0
## The Arena's boss has been beaten this run.
var arena_done := false
## Ids of the relics bought this run (see RelicLibrary).
var relics: Array[StringName] = []
## The guns for sale on the hub's bar counter, one weapon id per spot ("" once bought). Rolled again each time
## the player comes back to the hub from another scene (see roll_bar_stock()).
var bar_stock: Array[StringName] = []
## A new run starts with the player waking up in the hub (the screen opens from black). The hub clears it.
var wake_up_pending := true

## Path of the scene that was running before the last scene change finished. A scene's _ready runs before the
## change finishes, so inside _ready this is the scene the player came from (see came_from()).
var _scene_path := ""


func _ready() -> void:
	get_tree().scene_changed.connect(_on_scene_changed)


## Inside a scene's _ready: the path of the scene the player just left ("" at start-up).
func came_from() -> String:
	return _scene_path


func has_relic(id: StringName) -> bool:
	return id in relics


func add_relic(relic: RelicData) -> void:
	if relic == null or has_relic(relic.id):
		return
	relics.append(relic.id)
	relics_changed.emit()


## The product of one perk multiplier (a RelicData property such as &"fire_rate_scale") over every relic owned.
func relic_scale(property: StringName) -> float:
	var result := 1.0
	for id in relics:
		var relic := RelicLibrary.find(id)
		if relic:
			result *= float(relic.get(property))
	return result


## Fills the bar with count different guns, picked by rarity weight like a drop (never the Infinite Pistol).
func roll_bar_stock(count: int) -> void:
	bar_stock.clear()
	var tries := 0
	while bar_stock.size() < count and tries < 200:
		tries += 1
		var weapon := WeaponLibrary.random_drop()
		if not weapon.id in bar_stock:
			bar_stock.append(weapon.id)


func add_currency(weapon: int, relic: int, source := &"") -> void:
	if weapon == 0 and relic == 0:
		return
	weapon_currency += weapon
	relic_currency += relic
	currency_changed.emit(weapon_currency, relic_currency)
	currency_added.emit(weapon, relic, source)


func can_afford(weapon_cost: int, relic_cost: int) -> bool:
	return weapon_currency >= weapon_cost and relic_currency >= relic_cost


## Returns false and spends nothing if the player can't afford it.
func spend(weapon_cost: int, relic_cost: int) -> bool:
	if not can_afford(weapon_cost, relic_cost):
		return false
	add_currency(-weapon_cost, -relic_cost, &"spend")
	return true


## A new run: no money, weapons or relics, tutorial not done, and the player wakes up in the hub.
func reset_run() -> void:
	weapon_currency = 0
	relic_currency = 0
	loadout = {}
	proving_grounds_done = false
	proving_grounds_checkpoint = ""
	arena_checkpoint = 0
	arena_done = false
	relics.clear()
	bar_stock.clear()
	wake_up_pending = true
	currency_changed.emit(weapon_currency, relic_currency)
	relics_changed.emit()


func _on_scene_changed() -> void:
	var scene := get_tree().current_scene
	_scene_path = scene.scene_file_path if scene else ""
