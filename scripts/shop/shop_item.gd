class_name ShopItem
extends Area3D
## Something for sale in the hub, Enter the Gungeon style: a gun floating over the bar counter or a relic over its
## pedestal, slowly turning, with a price tag (chip or relic icon and the price) under it. Walk up to it and press
## E (interact) to buy it. A gun goes into the player's Arsenal (the gun it replaces drops on the floor); a relic
## goes into GameState.relics and its perk works at once. Its name (and a relic's perk) shows when the player steps up. Bought items are gone (a SOLD tag stays behind).
## A gun's item card (the same one floor pickups show) appears while the player stands at it.
## The shopkeeper, if set, comments on purchases and on empty pockets with NPC.bark().

signal bought(item: ShopItem)

enum Kind { WEAPON, RELIC }

## Chips for a gun, by Rarity.Tier (common to legendary; the Infinite Pistol is never sold).
const WEAPON_PRICES := [20, 35, 60, 100, 160, 999]
const CHIP_ICON := preload("res://assets/textures/ui/wallet/chip.png")
const RELIC_ICON := preload("res://assets/textures/ui/wallet/relic.png")
## Seconds between "can't afford" barks.
const NAG_COOLDOWN := 1.2

@export var kind := Kind.WEAPON
## For WEAPON items placed in the editor. Code may set it before _ready instead (the bar's random stock).
@export var weapon: WeaponData
@export var relic: RelicData
## Comments on purchases. Optional.
@export var shopkeeper: NPC
## Height of the item's centre above this node (the counter or pedestal top is at 0).
@export var hover_height := 0.55
## Size of a gun on display (guns are modelled hand-sized).
@export var weapon_display_scale := 1.6
## Lines the shopkeeper picks from after a sale, and when the player can't pay.
@export var thanks_lines := PackedStringArray(["Pleasure doing business.", "Good choice.", "It's yours. No refunds."])
@export var broke_lines := PackedStringArray(["Come back with more chips.", "That's not enough, friend.", "Credit? In this economy?"])

## For guns: what the item card shows (a full load).
var slot: WeaponSlot
var sold := false

var _visual: Node3D
var _spinner: Node3D
var _tag: Node3D
var _price_label: Label3D
var _icon: Sprite3D
var _name_label: Label3D
var _perk_label: Label3D
var _prompt: Label3D
var _light: OmniLight3D
var _player: Player
var _time := randf() * TAU
var _nag_cooldown := 0.0
var _card_shown := false


func _ready() -> void:
	collision_layer = 0
	collision_mask = 2
	monitorable = false
	if get_child_count() == 0 or find_children("*", "CollisionShape3D", false).is_empty():
		var shape := CollisionShape3D.new()
		var sphere := SphereShape3D.new()
		sphere.radius = 1.0
		shape.shape = sphere
		shape.position.y = hover_height
		add_child(shape)
	# A relic the player already owns stays sold when they come back to the hub.
	if kind == Kind.RELIC and relic and GameState.has_relic(relic.id):
		sold = true
	_build()
	body_entered.connect(_on_body_entered)
	body_exited.connect(_on_body_exited)


## Turns this spot into a gun for sale (the bar fills its spots from GameState.bar_stock). Null: sold out.
func set_weapon(data: WeaponData) -> void:
	kind = Kind.WEAPON
	weapon = data
	if is_node_ready():
		_build()


func price() -> int:
	if kind == Kind.RELIC:
		return relic.price if relic else 0
	return WEAPON_PRICES[clampi(weapon.rarity, 0, WEAPON_PRICES.size() - 1)] if weapon else 0


func display_name() -> String:
	if kind == Kind.RELIC:
		return relic.display_name if relic else ""
	return weapon.display_name if weapon else ""


func color() -> Color:
	if kind == Kind.RELIC:
		return relic.color if relic else Color.WHITE
	return Rarity.color(weapon.rarity) if weapon else Color.WHITE


func can_afford() -> bool:
	return GameState.can_afford(price(), 0) if kind == Kind.WEAPON else GameState.can_afford(0, price())


## Buys the item for the player if they can pay. Returns true if it was bought.
func buy(player: Player) -> bool:
	if sold or not _has_item():
		return false
	if not can_afford():
		AudioManager.play_sfx("shotgun_reload")
		if _nag_cooldown <= 0.0:
			_nag_cooldown = NAG_COOLDOWN
			_say(broke_lines)
			get_tree().call_group("hud", "show_message", "Not enough %s for %s" % ["chips" if kind == Kind.WEAPON else "relics", display_name()], 1.5)
		return false
	if kind == Kind.WEAPON:
		GameState.spend(price(), 0)
		player.arsenal.add_weapon(WeaponSlot.new(weapon))
		get_tree().call_group("hud", "show_message", "Bought %s" % weapon.display_name, 1.5)
	else:
		GameState.spend(0, price())
		GameState.add_relic(relic)
		if relic.max_ammo_scale > 1.0:
			player.arsenal.fill_ammo()
		get_tree().call_group("hud", "show_message", "%s: %s" % [relic.display_name, relic.perk], 2.5)
	AudioManager.play_sfx("weapon_pickup")
	Effects.flash(self, global_position + Vector3.UP * hover_height, color(), 1.4, 0.35)
	Effects.float_text(self, global_position + Vector3.UP * (hover_height + 1.0), "SOLD!", color(), 1.1)
	_say(thanks_lines)
	sold = true
	_build()
	bought.emit(self)
	return true


func _process(delta: float) -> void:
	_time += delta
	_nag_cooldown = maxf(_nag_cooldown - delta, 0.0)
	if _spinner:
		_spinner.rotation.y += delta * 0.9
		_spinner.position.y = hover_height + sin(_time * 2.0) * 0.05
	if _light:
		_light.light_energy = 1.1 + 0.25 * sin(_time * 3.0)
	# The camera never turns, so the tag can simply copy its rotation to face the screen.
	var camera := get_viewport().get_camera_3d()
	if camera and _tag:
		_tag.global_basis = camera.global_basis
	_update_prompt()


func _unhandled_input(event: InputEvent) -> void:
	if not event.is_action_pressed("interact") or not _is_focused():
		return
	get_viewport().set_input_as_handled()
	buy(_player)


## The player is in reach, can act, and this is the closest item for sale in reach (and no floor gun takes E).
func _is_focused() -> bool:
	if _player == null or not _player.input_enabled or sold or not _has_item():
		return false
	if _player.arsenal.focused_pickup != null:
		return false
	var mine := global_position.distance_squared_to(_player.global_position)
	for node in get_tree().get_nodes_in_group("shop_items"):
		var other := node as ShopItem
		if other != self and other._player != null and not other.sold and other._has_item() \
				and other.global_position.distance_squared_to(_player.global_position) < mine:
			return false
	return true


func _has_item() -> bool:
	return (weapon != null) if kind == Kind.WEAPON else (relic != null)


func _say(lines: PackedStringArray) -> void:
	if shopkeeper and not lines.is_empty():
		shopkeeper.bark(lines[randi() % lines.size()])


func _update_prompt() -> void:
	var focused := _is_focused()
	var hud := get_tree().get_first_node_in_group("hud")
	if hud and hud.has_method("show_shop_card"):
		if focused and kind == Kind.WEAPON and not _card_shown:
			_card_shown = true
			hud.show_shop_card(self)
		elif (not focused or kind != Kind.WEAPON) and _card_shown:
			_card_shown = false
			hud.show_shop_card(null)
	if _prompt == null:
		return
	_prompt.visible = focused
	_name_label.visible = focused
	if _perk_label:
		_perk_label.visible = focused
	if focused:
		var have := GameState.weapon_currency if kind == Kind.WEAPON else GameState.relic_currency
		_prompt.text = "[E] Buy" if can_afford() else "Need %d more" % (price() - have)
		_prompt.modulate = Color(0.55, 1, 0.6) if can_afford() else Color(1, 0.45, 0.4)


## (Re)builds the floating model, glow and price tag for what's on sale.
func _build() -> void:
	add_to_group("shop_items")
	for node in [_visual, _tag]:
		if node:
			node.queue_free()
	_visual = null
	_spinner = null
	_tag = null
	_prompt = null
	_light = null
	slot = WeaponSlot.new(weapon) if kind == Kind.WEAPON and weapon and not sold else null

	_visual = Node3D.new()
	_visual.name = "Visual"
	add_child(_visual)
	_tag = Node3D.new()
	_tag.name = "Tag"
	_tag.position.y = 0.12
	add_child(_tag)

	if sold or not _has_item():
		var sold_label := _label("SOLD OUT" if not sold else "SOLD", 44, Color(1, 0.35, 0.45))
		sold_label.position = Vector3(0, hover_height - 0.2, 0)
		_tag.add_child(sold_label)
		return

	var tint := color()
	_spinner = Node3D.new()
	_spinner.position.y = hover_height
	_visual.add_child(_spinner)
	var model: Node3D
	if kind == Kind.WEAPON:
		model = weapon.build_model()
		model.scale = Vector3.ONE * weapon_display_scale
	else:
		model = relic.build_model()
	_spinner.add_child(model)
	_center(model)

	_light = OmniLight3D.new()
	_light.light_color = tint
	_light.omni_range = 2.2
	_light.position.y = hover_height + 0.3
	_visual.add_child(_light)

	# Price tag: [icon] price, facing the camera.
	_icon = Sprite3D.new()
	_icon.texture = CHIP_ICON if kind == Kind.WEAPON else RELIC_ICON
	_icon.pixel_size = 0.0045 if kind == Kind.WEAPON else 0.009
	_icon.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS if kind == Kind.WEAPON else BaseMaterial3D.TEXTURE_FILTER_NEAREST
	_icon.no_depth_test = true
	_icon.render_priority = 6
	_icon.position = Vector3(-0.28, -0.05, 0)
	_tag.add_child(_icon)
	_price_label = _label(str(price()), 64, Color(1, 0.92, 0.55))
	_price_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	_price_label.position = Vector3(-0.1, -0.05, 0)
	_tag.add_child(_price_label)
	_name_label = _label(display_name(), 38, tint)
	_name_label.position = Vector3(0, hover_height + 0.75, 0)
	_name_label.visible = false
	_tag.add_child(_name_label)
	_perk_label = null
	if kind == Kind.RELIC:
		_perk_label = _label(relic.perk, 30, Color(0.92, 0.92, 1))
		_perk_label.position = Vector3(0, hover_height + 0.52, 0)
		_perk_label.visible = false
		_tag.add_child(_perk_label)
	_prompt = _label("[E] Buy", 40, Color(0.55, 1, 0.6))
	_prompt.position = Vector3(0, -0.3, 0)
	_prompt.visible = false
	_tag.add_child(_prompt)


func _label(text: String, size: int, tint: Color) -> Label3D:
	var label := Label3D.new()
	label.text = text
	label.font_size = size
	label.outline_size = 14
	label.pixel_size = 0.008
	label.modulate = tint
	label.outline_modulate = Color(0.08, 0.02, 0.08)
	label.no_depth_test = true
	label.render_priority = 6
	label.outline_render_priority = 5
	return label


## Moves the model so the middle of its meshes sits on the spinner's axis.
func _center(model: Node3D) -> void:
	var bounds := WeaponData.mesh_bounds(model)
	if bounds.size == Vector3.ZERO:
		return
	var offset := -bounds.get_center()
	for child in model.get_children():
		if child is Node3D:
			(child as Node3D).position += offset


func _on_body_entered(body: Node3D) -> void:
	if body is Player:
		_player = body


func _on_body_exited(body: Node3D) -> void:
	if body == _player:
		_player = null
