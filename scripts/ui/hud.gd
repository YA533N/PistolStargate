extends CanvasLayer
## Gameplay HUD: the health/dash bar (the team's sprite: three red health segments and a green dash block that
## refills like water, see shaders/), current objective and short pop-up messages,
## plus the weapon panel, the item card for weapons on the floor, a boss health bar, and blood-red screen edges
## (shaders/hurt_vignette.gdshader) that flash when hurt and keep pulsing while health is low.
## Top right: the Infinite Pistol's charge coins (PistolCharge). Under them on the right: the style meter (StyleMeter).
## Under the health/dash bar: the wallet (chips and relics, and the style meter's payout). Bottom right: the weapon panel.
## The weapon card, panel, wallet, pistol coins, style meter and boss bar are built in code (see WeaponCard,
## WeaponPanel, Wallet, PistolCharge, StyleMeter).

## Gap between a pickup's position on screen and its item card.
const CARD_OFFSET := Vector2(70, -40)
const SCREEN_MARGIN := 16.0
## The style meter's top edge, below the pistol coins.
const STYLE_METER_TOP := 140.0
## The wallet's left edge, in from the health bar's (where the slanted dash block starts in the vitals art).
const WALLET_INDENT := 40
const HURT_VIGNETTE := preload("res://shaders/hurt_vignette.gdshader")
## Below this fraction of max health the screen edges keep pulsing red, stronger and faster the lower it gets.
const LOW_HEALTH := 0.34

@export var player: Player

@onready var _root: Control = $Root
@onready var _health_segments: Array[TextureRect] = [%HealthSegment1, %HealthSegment2, %HealthSegment3]
@onready var _dash_fill: TextureRect = %DashFill
@onready var _objective_label: Label = %ObjectiveLabel
@onready var _message_label: Label = %MessageLabel

var _message_tween: Tween
## Small caption at the bottom centre: "1ST WAVE", "WAVE CLEARED" (show_wave, show_caption).
var _caption: Label
var _caption_tween: Tween
var _weapon_panel: WeaponPanel
var _wallet: Wallet
var _pistol_charge: PistolCharge
var _card: WeaponCard
## The pause-and-choose screen for a gun on the floor (E next to it).
var _inspect: WeaponInspect
## What the item card describes: a WeaponPickup on the floor or a ShopItem gun. Both have a slot (WeaponSlot).
var _card_target: Node3D
var _style_meter: StyleMeter
var _boss: Enemy
var _boss_box: VBoxContainer
var _boss_name: Label
var _boss_bar: ProgressBar
var _hurt_vignette: ColorRect
var _hurt_material: ShaderMaterial
var _hurt_tween: Tween
## The red edges' strength from the last hit (fades out) and from low health (stays); the stronger one shows.
var _hurt_level := 0.0
var _low_health_level := 0.0
var _health := 0
var _max_health := 1
## Health shown pale in the segments: lags behind real health after a hit, then drains down to it.
var _ghost_health := 0.0
var _ghost_tween: Tween
var _dash_level := 1.0


func _ready() -> void:
	add_to_group("hud")
	_message_label.modulate.a = 0.0
	_build_weapon_ui()
	_build_style_meter()
	_wallet.watch(_style_meter)
	_build_boss_bar()
	_build_caption()
	_build_hurt_vignette()

	if player == null:
		push_warning("HUD has no player assigned.")
		return
	if not player.is_node_ready():
		await player.ready
	player.health.changed.connect(_on_health_changed)
	player.health.damaged.connect(_on_player_damaged)
	_on_health_changed(player.health.current, player.health.max_health)
	player.arsenal.changed.connect(_refresh_weapons)
	player.arsenal.focus_changed.connect(_on_focus_changed)
	player.arsenal.inspect_requested.connect(func(pickup: WeaponPickup) -> void: _inspect.open(pickup, player.arsenal))
	_pistol_charge.watch(player.arsenal)
	_style_meter.watch(player)
	_refresh_weapons()


func _process(_delta: float) -> void:
	if player:
		_set_dash_level(player.dash_recharge_progress())
	_place_card()
	if _boss_box.visible and not is_instance_valid(_boss):
		_boss_box.visible = false


func set_objective(text: String) -> void:
	_objective_label.text = text


## Shows text in the middle of the screen for a moment, then fades it out.
func show_message(text: String, duration := 2.5) -> void:
	_message_label.text = text
	if _message_tween:
		_message_tween.kill()
	_message_label.modulate.a = 1.0
	_message_tween = create_tween()
	_message_tween.tween_interval(duration)
	_message_tween.tween_property(_message_label, "modulate:a", 0.0, 0.5)


## Shows a health bar for this enemy at the top of the screen until it dies.
## A new wave: a small "1ST WAVE" at the bottom of the screen.
func show_wave(number: int, duration := 2.5) -> void:
	show_caption("%s WAVE" % UiKit.ordinal(number), duration)


## A short word or two at the bottom centre that fades in, holds and fades out.
func show_caption(text: String, duration := 2.5) -> void:
	_caption.text = text
	if _caption_tween:
		_caption_tween.kill()
	_caption_tween = create_tween()
	_caption_tween.tween_property(_caption, "modulate:a", 1.0, 0.2)
	_caption_tween.tween_interval(duration)
	_caption_tween.tween_property(_caption, "modulate:a", 0.0, 0.5)


func track_boss(enemy: Enemy) -> void:
	_boss = enemy
	_boss_name.text = enemy.display_name
	_boss_bar.max_value = enemy.health.max_health
	_boss_bar.value = enemy.health.current
	_boss_box.visible = true
	enemy.health.changed.connect(func(current: int, _maximum: int) -> void: _boss_bar.value = current)
	enemy.killed.connect(func(_enemy: Enemy) -> void: _boss_box.visible = false)


func _refresh_weapons() -> void:
	_weapon_panel.refresh(player.arsenal)
	_pistol_charge.refresh(player.arsenal)
	if is_instance_valid(_card_target):
		_show_card(_card_target)


## Guns on the floor no longer pop up a card (it covered the middle of the fight): only their name and
## "[E] Inspect" float above them, and E opens the inspect screen. Hides the card if it was showing a pickup.
func _on_focus_changed(_pickup: WeaponPickup) -> void:
	if _card_target is WeaponPickup:
		_show_card(null)


## Shows the item card for a gun for sale (ShopItem), or hides it again with null if it's still showing that item.
func show_shop_card(item: Node3D) -> void:
	if item == null and _card_target is WeaponPickup:
		return
	_show_card(item)


func _show_card(target: Node3D) -> void:
	_card_target = target
	var slot := _card_slot()
	if slot == null:
		_card.visible = false
		return
	_card.show_weapon(slot, player.arsenal.current(), player.arsenal.slot_to_replace())
	_place_card()


func _card_slot() -> WeaponSlot:
	if not is_instance_valid(_card_target):
		return null
	return _card_target.get("slot") as WeaponSlot


## Keeps the item card beside its pickup on screen, inside the screen edges.
func _place_card() -> void:
	if not _card.visible:
		return
	if _card_slot() == null:
		_card.visible = false
		return
	var camera := get_viewport().get_camera_3d()
	if camera == null:
		return
	var screen := camera.unproject_position(_card_target.global_position + Vector3.UP)
	var view := _root.size
	var position := screen + CARD_OFFSET
	if position.x + _card.size.x > view.x - SCREEN_MARGIN:
		position.x = screen.x - CARD_OFFSET.x - _card.size.x
	position.x = clampf(position.x, SCREEN_MARGIN, view.x - _card.size.x - SCREEN_MARGIN)
	position.y = clampf(position.y - _card.size.y * 0.5, SCREEN_MARGIN, view.y - _card.size.y - SCREEN_MARGIN)
	_card.position = position


func _on_health_changed(current: int, maximum: int) -> void:
	_health = current
	_max_health = maxi(maximum, 1)
	if _ghost_tween:
		_ghost_tween.kill()
	if current >= _ghost_health:
		_ghost_health = current
	else:
		_ghost_tween = create_tween()
		_ghost_tween.tween_interval(0.35)
		_ghost_tween.tween_method(_set_ghost_health, _ghost_health, float(current), 0.3)
	_update_health_segments()
	# Low health: the red edges stay on, from 0.3 at a third of max health up to 0.6 near zero.
	var ratio := float(current) / _max_health
	_low_health_level = lerpf(0.3, 0.6, 1.0 - ratio / LOW_HEALTH) if current > 0 and ratio <= LOW_HEALTH else 0.0
	_update_hurt_vignette()


func _set_ghost_health(value: float) -> void:
	_ghost_health = value
	_update_health_segments()


## Each segment holds a third of max health and drains from its right edge, the last segment first.
func _update_health_segments() -> void:
	var per_segment := float(_max_health) / _health_segments.size()
	for i in _health_segments.size():
		var material := _health_segments[i].material as ShaderMaterial
		material.set_shader_parameter("fill", clampf((_health - i * per_segment) / per_segment, 0.0, 1.0))
		material.set_shader_parameter("ghost", clampf((_ghost_health - i * per_segment) / per_segment, 0.0, 1.0))


## The dash block fills like water while recharging and flashes when the dash is ready again.
func _set_dash_level(level: float) -> void:
	if is_equal_approx(level, _dash_level):
		return
	if level >= 1.0 and _dash_level < 1.0:
		_dash_fill.modulate = Color(2.2, 2.2, 2.2)
		create_tween().tween_property(_dash_fill, "modulate", Color.WHITE, 0.3)
	_dash_level = level
	(_dash_fill.material as ShaderMaterial).set_shader_parameter("level", level)


## Red screen edges flash, harder for bigger hits, and fade out (the shader page's flash_damage()).
func _on_player_damaged(amount: int, _kind: Health.Kind) -> void:
	var strength := clampf(0.6 + 2.0 * amount / _max_health, 0.6, 1.0)
	if _hurt_tween:
		_hurt_tween.kill()
	_hurt_tween = create_tween()
	_hurt_tween.tween_method(_set_hurt_level, strength, 0.0, 0.6).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)


func _set_hurt_level(value: float) -> void:
	_hurt_level = value
	_update_hurt_vignette()


## Shows the stronger of the hit flash and the low-health pulse. Low health also speeds the pulse up like a heartbeat.
func _update_hurt_vignette() -> void:
	_hurt_material.set_shader_parameter("max_alpha", maxf(_hurt_level, _low_health_level))
	var heartbeat := _low_health_level > 0.0 and _low_health_level >= _hurt_level
	_hurt_material.set_shader_parameter("pulse_speed", lerpf(1.3, 2.4, inverse_lerp(0.3, 0.6, _low_health_level)) if heartbeat else 1.8)


func _build_weapon_ui() -> void:
	_weapon_panel = WeaponPanel.new()
	_root.add_child(_weapon_panel)
	_weapon_panel.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_RIGHT, Control.PRESET_MODE_MINSIZE, 32)
	_weapon_panel.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	_weapon_panel.grow_vertical = Control.GROW_DIRECTION_BEGIN
	# Under the health and dash bar, lined up with the dash block's left edge, only as wide as its contents.
	_wallet = Wallet.new()
	_wallet.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	var indent := MarginContainer.new()
	indent.mouse_filter = Control.MOUSE_FILTER_IGNORE
	indent.add_theme_constant_override("margin_left", WALLET_INDENT)
	indent.add_child(_wallet)
	$Root/Stats.add_child(indent)
	_card = WeaponCard.new()
	_root.add_child(_card)
	_inspect = WeaponInspect.new()
	add_child(_inspect)
	_pistol_charge = PistolCharge.new()
	_root.add_child(_pistol_charge)
	# Pinned 32 px from the top right corner; grows to the left as wide as its coins.
	_pistol_charge.set_anchors_and_offsets_preset(Control.PRESET_TOP_RIGHT, Control.PRESET_MODE_MINSIZE, 32)
	_pistol_charge.grow_horizontal = Control.GROW_DIRECTION_BEGIN


## Right edge, 32 px in like the pistol coins, under them. It draws its own box and grows downward.
func _build_style_meter() -> void:
	_style_meter = StyleMeter.new()
	_root.add_child(_style_meter)
	_style_meter.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	_style_meter.offset_right = -32.0
	_style_meter.offset_left = -32.0 - StyleMeter.WIDTH
	_style_meter.offset_top = STYLE_METER_TOP
	_style_meter.offset_bottom = STYLE_METER_TOP


func _build_boss_bar() -> void:
	_boss_box = UiKit.vbox(_root, 4)
	_boss_box.set_anchors_and_offsets_preset(Control.PRESET_CENTER_TOP)
	_boss_box.offset_left = -480.0
	_boss_box.offset_right = 480.0
	_boss_box.offset_top = 90.0
	_boss_name = UiKit.label(_boss_box, 30, Color(1, 0.45, 0.3), 8)
	_boss_name.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_boss_bar = ProgressBar.new()
	_boss_bar.custom_minimum_size = Vector2(960, 24)
	_boss_bar.show_percentage = false
	_boss_bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var background := StyleBoxFlat.new()
	background.bg_color = Color(0.08, 0.04, 0.06, 0.85)
	background.set_corner_radius_all(4)
	var fill := StyleBoxFlat.new()
	fill.bg_color = Color(0.9, 0.25, 0.15)
	fill.set_corner_radius_all(4)
	_boss_bar.add_theme_stylebox_override("background", background)
	_boss_bar.add_theme_stylebox_override("fill", fill)
	_boss_box.add_child(_boss_bar)
	_boss_box.visible = false


func _build_caption() -> void:
	_caption = UiKit.label(_root, 28, Color(1, 0.82, 0.4), 6)
	_caption.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_caption.set_anchors_and_offsets_preset(Control.PRESET_CENTER_BOTTOM)
	_caption.offset_left = -300.0
	_caption.offset_right = 300.0
	_caption.offset_top = -86.0
	_caption.offset_bottom = -48.0
	_caption.modulate.a = 0.0


## Full screen, behind the rest of the HUD, invisible until max_alpha goes up.
func _build_hurt_vignette() -> void:
	_hurt_vignette = ColorRect.new()
	_hurt_vignette.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_hurt_material = ShaderMaterial.new()
	_hurt_material.shader = HURT_VIGNETTE
	_hurt_material.set_shader_parameter("max_alpha", 0.0)
	_hurt_vignette.material = _hurt_material
	_root.add_child(_hurt_vignette)
	_hurt_vignette.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_root.move_child(_hurt_vignette, 0)
