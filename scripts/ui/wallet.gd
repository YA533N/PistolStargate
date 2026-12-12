class_name Wallet
extends PanelContainer
## Top-left HUD block, under the health and dash bar: the player's money.
##   [chip]  1,240  +20
##   [relic] 3
##   STYLE PAYOUT x2   (only while the style meter is up)
## Chips (a red poker chip) are the weapon currency; relics (an ancient eye amulet) are the relic currency.
## The style meter pays chips for style (StyleMeter.RANK_PAYOUT): while the meter is up, the line under the
## counts shows the payout in the rank's colour; while it's down the line is hidden.
## Every gain counts up, bumps its icon and slides a "+12" out to the right of the count: in the rank's colour for style
## payouts, green for cash picked up, red for "-N" when spent.
## Art (both CC0, see ASSETS.md): chip.png is chipRedWhite_border from Kenney's Boardgame Pack (68 x 68, drawn
## smooth); relic.png is the cyan eye amulet from the Dungeon Crawl Stone Soup tiles (32 x 32 pixel art, drawn
## at 2x with no smoothing). Built by the HUD.

const CHIP := preload("res://assets/textures/ui/wallet/chip.png")
const RELIC := preload("res://assets/textures/ui/wallet/relic.png")
const FONT := preload("res://assets/fonts/space.ttf")

## On-screen icon sizes: the chip scaled down a little, the amulet's pixels doubled.
const CHIP_SIZE := 54.0
const RELIC_SIZE := 64.0
const COUNT_TIME := 0.4
## A gain this soon (seconds) after the last one adds to its "+N" instead of starting a new one.
const MERGE_TIME := 0.6
const POP_LIFE := 1.1
## How far a "+N" slides right as it fades.
const POP_SLIDE := 36.0

const CHIP_TEXT := Color(1, 0.94, 0.82)
const RELIC_TEXT := Color(0.62, 0.95, 1)
const PICKUP_COLOR := Color(0.35, 1, 0.45)
const SPEND_COLOR := Color(1, 0.35, 0.3)
## Slot machine winnings.
const SLOTS_COLOR := Color(1, 0.82, 0.25)

var _style_meter: StyleMeter
var _counts: Array[Label] = []
var _icons: Array[TextureRect] = []
## What each count shows (it counts towards the real value), per currency: 0 chips, 1 relics.
var _shown: Array[float] = [0.0, 0.0]
var _count_tweens: Array[Tween] = [null, null]
## The newest "+N" per currency: {label, amount, age}, or empty.
var _pops: Array[Dictionary] = [{}, {}]
var _payout: Label
var _payout_tween: Tween


func _ready() -> void:
	mouse_filter = MOUSE_FILTER_IGNORE
	# Dark backing so the counts read over the bright casino floor; the outline is the vitals bar's cyan.
	var style := UiKit.panel_style(Color(0.37, 0.8, 0.9, 0.55), Color(0.03, 0.03, 0.06, 0.72), 2)
	style.content_margin_left = 12.0
	style.content_margin_right = 20.0
	style.content_margin_top = 4.0
	style.content_margin_bottom = 6.0
	add_theme_stylebox_override("panel", style)
	var column := UiKit.vbox(self, 0)
	_add_currency(column, CHIP, CHIP_SIZE, CanvasItem.TEXTURE_FILTER_LINEAR, CHIP_TEXT)
	_add_currency(column, RELIC, RELIC_SIZE, CanvasItem.TEXTURE_FILTER_NEAREST, RELIC_TEXT)
	_payout = _label(17, Color.WHITE, 5)
	column.add_child(_payout)
	_show_payout(-1)

	GameState.currency_changed.connect(_on_currency_changed)
	GameState.currency_added.connect(_on_currency_added)
	_shown = [float(GameState.weapon_currency), float(GameState.relic_currency)]
	_set_count(_shown[0], 0)
	_set_count(_shown[1], 1)


## Shows the style meter's payout under the counts. Called once by the HUD.
func watch(style_meter: StyleMeter) -> void:
	_style_meter = style_meter
	style_meter.rank_changed.connect(_show_payout)


func _process(delta: float) -> void:
	for i in _pops.size():
		var pop: Dictionary = _pops[i]
		if pop.is_empty():
			continue
		pop.age += delta
		if pop.age >= POP_LIFE:
			pop.label.queue_free()
			_pops[i] = {}


## One row: the icon in a box as wide as the biggest icon (so both counts line up), then the count.
func _add_currency(column: VBoxContainer, texture: Texture2D, icon_size: float, filter: CanvasItem.TextureFilter, color: Color) -> void:
	var icon := TextureRect.new()
	icon.texture = texture
	icon.texture_filter = filter
	icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	icon.custom_minimum_size = Vector2(icon_size, icon_size)
	icon.size_flags_vertical = SIZE_SHRINK_CENTER
	icon.size_flags_horizontal = SIZE_SHRINK_CENTER
	icon.pivot_offset = Vector2(icon_size, icon_size) * 0.5
	icon.mouse_filter = MOUSE_FILTER_IGNORE
	var row := UiKit.hbox(column, 10)
	var slot := CenterContainer.new()
	slot.custom_minimum_size = Vector2(maxf(CHIP_SIZE, RELIC_SIZE), maxf(CHIP_SIZE, RELIC_SIZE) - 6.0)
	slot.mouse_filter = MOUSE_FILTER_IGNORE
	slot.use_top_left = false
	row.add_child(slot)
	slot.add_child(icon)
	_icons.append(icon)
	var count := _label(40, color, 8)
	count.size_flags_vertical = SIZE_SHRINK_CENTER
	row.add_child(count)
	_counts.append(count)


func _label(font_size: int, color: Color, outline: int) -> Label:
	var label := Label.new()
	label.mouse_filter = MOUSE_FILTER_IGNORE
	label.add_theme_font_override("font", FONT)
	label.add_theme_font_size_override("font_size", font_size)
	label.add_theme_color_override("font_color", color)
	label.add_theme_constant_override("outline_size", outline)
	label.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.9))
	return label


func _on_currency_changed(weapon: int, relic: int) -> void:
	_count_to(weapon, 0)
	_count_to(relic, 1)


func _on_currency_added(weapon: int, relic: int, source: StringName) -> void:
	var color := _source_color(source)
	if weapon != 0:
		_pop(weapon, 0, color)
	if relic != 0:
		_pop(relic, 1, color if source == &"style" or source == &"spend" else RELIC_TEXT)


func _source_color(source: StringName) -> Color:
	match source:
		&"style":
			return _style_meter.rank_color() if _style_meter else CHIP_TEXT
		&"pickup":
			return PICKUP_COLOR
		&"spend":
			return SPEND_COLOR
		&"slots":
			return SLOTS_COLOR
	return CHIP_TEXT


## The count runs from what it shows now to the new value.
func _count_to(value: int, index: int) -> void:
	if is_equal_approx(_shown[index], value):
		return
	if _count_tweens[index]:
		_count_tweens[index].kill()
	_count_tweens[index] = create_tween()
	_count_tweens[index].tween_method(_set_count.bind(index), _shown[index], float(value), COUNT_TIME) \
			.set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)


func _set_count(value: float, index: int) -> void:
	_shown[index] = value
	_counts[index].text = _group_digits(roundi(value))


## A "+N" (or "-N") rising over the count, merged with the last one if it's still fresh. The icon bumps.
func _pop(amount: int, index: int, color: Color) -> void:
	var pop: Dictionary = _pops[index]
	if not pop.is_empty() and pop.age < MERGE_TIME and signi(pop.amount) == signi(amount):
		pop.amount += amount
		pop.age = 0.0
	else:
		if not pop.is_empty():
			pop.label.queue_free()
		var label := _label(26, color, 7)
		# On top of the count; not in the container, so it doesn't move the layout.
		_counts[index].add_child(label)
		pop = {"label": label, "amount": amount, "age": 0.0}
		_pops[index] = pop
	var pop_label: Label = pop.label
	pop_label.text = ("+%s" if pop.amount > 0 else "-%s") % _group_digits(absi(pop.amount))
	pop_label.add_theme_color_override("font_color", color)
	pop_label.reset_size()
	# Just right of the count, sliding further right and fading.
	var count := _counts[index]
	var start := Vector2(count.size.x + 14.0, (count.size.y - pop_label.size.y) * 0.5)
	pop_label.position = start
	pop_label.pivot_offset = pop_label.size * Vector2(0.0, 0.5)
	pop_label.scale = Vector2.ONE * 1.35
	pop_label.modulate = Color(1.8, 1.8, 1.8, 1.0)
	if pop.has("tween"):
		(pop.tween as Tween).kill()
	var tween := pop_label.create_tween().set_parallel()
	tween.tween_property(pop_label, "scale", Vector2.ONE, 0.2).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tween.tween_property(pop_label, "position:x", start.x + POP_SLIDE, POP_LIFE).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_CUBIC)
	tween.tween_property(pop_label, "modulate", Color.WHITE, 0.25)
	tween.chain().tween_property(pop_label, "modulate:a", 0.0, POP_LIFE - 0.3)
	pop.tween = tween

	if amount > 0:
		var icon := _icons[index]
		icon.scale = Vector2.ONE * 1.3
		icon.modulate = Color(1.9, 1.9, 1.9)
		var bump := icon.create_tween().set_parallel()
		bump.tween_property(icon, "scale", Vector2.ONE, 0.25).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
		bump.tween_property(icon, "modulate", Color.WHITE, 0.3)


## "STYLE PAYOUT x2" in the rank's colour while the meter is up; hidden while it's down.
func _show_payout(rank: int) -> void:
	_payout.visible = rank >= 0 and _style_meter != null
	if not _payout.visible:
		return
	_payout.text = "STYLE PAYOUT x%s" % _trim(_style_meter.payout())
	_payout.add_theme_color_override("font_color", _style_meter.rank_color())
	_payout.pivot_offset = Vector2(0.0, _payout.size.y * 0.5)
	_payout.scale = Vector2.ONE * 1.25
	if _payout_tween:
		_payout_tween.kill()
	_payout_tween = create_tween()
	_payout_tween.tween_property(_payout, "scale", Vector2.ONE, 0.3).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


## 1.0 -> "1", 1.5 -> "1.5".
static func _trim(value: float) -> String:
	return str(int(value)) if is_equal_approx(value, roundf(value)) else "%.1f" % value


## 1240 -> "1,240".
static func _group_digits(value: int) -> String:
	var digits := str(absi(value))
	var result := ""
	while digits.length() > 3:
		result = "," + digits.right(3) + result
		digits = digits.left(digits.length() - 3)
	return ("-" if value < 0 else "") + digits + result
