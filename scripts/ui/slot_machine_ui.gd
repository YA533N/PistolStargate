class_name SlotMachineUI
extends CanvasLayer
## The slot machine screen: three reels that spin and stop one after another, then the payout. Built in code.
## SlotMachine (the cabinet in the hub) calls spin(), which returns the three symbols once the reels have stopped.
## The odds and payouts live here (see WEIGHTS, TRIPLE_CHIPS, TRIPLE_RELICS and payout()).
##
## Looks like the front of a cabinet: a marquee with chasing bulbs and the name, a reel window showing each reel's
## winning symbol on the payline with a slice of its neighbours above and below (shaded, like a curved drum), an LED
## strip for the bet and the result, and the paytable drawn with the reel symbols themselves.

signal closed

enum Symbol { CHIP, DOLLAR, BAR, RELIC, SEVEN }

## Relative chance of each symbol on a reel (same order as Symbol).
const WEIGHTS := [30.0, 25.0, 20.0, 12.0, 8.0]
## Three of a kind pays this many chips (and relics), by Symbol. Any two of a kind gives the bet back.
## With these weights the machine returns about 80% of what goes in, plus a relic now and then.
const TRIPLE_CHIPS := [15, 25, 40, 0, 100]
const TRIPLE_RELICS := [0, 0, 0, 2, 1]
const CHIP_ICON := preload("res://assets/textures/ui/wallet/chip.png")
const RELIC_ICON := preload("res://assets/textures/ui/wallet/relic.png")
## One symbol on a reel. Cells are placed by hand at fixed heights (not in a container), so a tall glyph can't push
## the strip out of line and the reel always stops dead centre on the payline.
const CELL := Vector2(150, 120)
## The reel window shows the payline symbol and part of the ones above and below it.
const REEL_HEIGHT := 210.0
const STRIP_LENGTH := 26
## Seconds until each reel stops.
const STOP_TIMES := [0.9, 1.35, 1.8]

const GOLD := Color(1, 0.78, 0.3)
const NEON := Color(1, 0.25, 0.65)
const BODY := Color(0.07, 0.025, 0.08, 0.98)
const BULB_ON := Color(1, 0.86, 0.4)
const BULB_OFF := Color(0.3, 0.14, 0.08)

var _strips: Array[Control] = []
var _result: Label
var _title: Label
var _bulbs: Array[StyleBoxFlat] = []
var _payline: ColorRect
var _time := 0.0
var _flash := 0.0


func _ready() -> void:
	layer = 40
	process_mode = Node.PROCESS_MODE_ALWAYS
	_build()
	visible = false


## Spins the reels. Returns the three symbols (Symbol values) after they have all stopped.
func spin(bet: int) -> Array[int]:
	visible = true
	_set_result("BET  %d  CHIPS" % bet, Color(1, 0.92, 0.6))
	var outcome: Array[int] = [_roll(), _roll(), _roll()]
	AudioManager.play_sfx("pistol_reload", -4.0)
	var tweens: Array[Tween] = []
	for i in 3:
		_fill_strip(_strips[i], outcome[i])
		# The outcome sits near the top of the strip: the strip slides down from its far end to it, so the symbols
		# roll downwards like a real reel and ease into place.
		_strips[i].position.y = _strip_y(STRIP_LENGTH - 2)
		var tween := create_tween()
		tween.tween_property(_strips[i], "position:y", _strip_y(1), STOP_TIMES[i]).set_trans(Tween.TRANS_QUART).set_ease(Tween.EASE_OUT)
		tween.tween_callback(func() -> void: AudioManager.play_sfx("shotgun_reload", -14.0))
		tweens.append(tween)
	await tweens[2].finished
	return outcome


## Shows the win (or loss) for a finished spin, then hides the screen after a moment.
func show_result(outcome: Array[int], chips: int, relics: int) -> void:
	if relics > 0 or chips >= 50:
		_set_result("JACKPOT!  +%d CHIPS%s" % [chips, "  +%d RELIC%s" % [relics, "S" if relics > 1 else ""] if relics > 0 else ""], Color(1, 0.85, 0.2))
		_flash = 2.0
		AudioManager.play_sfx("weapon_pickup")
	elif chips > 0:
		var triple := outcome[0] == outcome[1] and outcome[1] == outcome[2]
		_set_result(("THREE OF A KIND!  +%d" if triple else "PAIR!  +%d  (BET BACK)") % chips, Color(0.45, 1, 0.55))
		_flash = 1.0 if triple else 0.4
		AudioManager.play_sfx("health_pickup")
	else:
		_set_result("NO LUCK.  TRY AGAIN?", Color(1, 0.45, 0.45))
	await get_tree().create_timer(1.6 if chips == 0 else 2.2).timeout
	visible = false
	closed.emit()


## Chips and relics won for three symbols at a bet of bet chips: [chips, relics].
static func payout(outcome: Array[int], bet: int) -> Array[int]:
	if outcome[0] == outcome[1] and outcome[1] == outcome[2]:
		var s := outcome[0]
		return [TRIPLE_CHIPS[s] * bet / 5, TRIPLE_RELICS[s]]
	if outcome[0] == outcome[1] or outcome[1] == outcome[2] or outcome[0] == outcome[2]:
		return [bet, 0]
	return [0, 0]


func _process(delta: float) -> void:
	if not visible:
		return
	_time += delta
	_flash = maxf(_flash - delta, 0.0)
	# Marquee bulbs chase around the sign; they all blink together on a win.
	for i in _bulbs.size():
		var on := (int(_time * 10.0) + i) % 3 == 0
		if _flash > 0.0:
			on = int(_time * 12.0) % 2 == 0
		_bulbs[i].bg_color = BULB_ON if on else BULB_OFF
	_title.modulate = Color(1, 1, 1).lerp(Color(1, 0.55, 0.85), 0.5 + 0.5 * sin(_time * 4.0))
	var line_glow := 0.55 + 0.45 * (float(int(_time * 12.0) % 2) if _flash > 0.0 else 0.5 + 0.5 * sin(_time * 3.0))
	_payline.color = Color(1, 0.2, 0.3, line_glow)


func _roll() -> int:
	var total := 0.0
	for w in WEIGHTS:
		total += w
	var r := randf() * total
	for i in WEIGHTS.size():
		r -= WEIGHTS[i]
		if r <= 0.0:
			return i
	return Symbol.CHIP


## Strip offset that puts cell index on the payline (the middle of the reel window).
func _strip_y(index: int) -> float:
	return REEL_HEIGHT / 2.0 - CELL.y / 2.0 - CELL.y * index


## Random symbols down the strip, with the outcome in cell 1 (where the reel stops; cells 0 and 2 peek in above
## and below it).
func _fill_strip(strip: Control, outcome: int) -> void:
	for child in strip.get_children():
		child.queue_free()
	for i in STRIP_LENGTH:
		var cell := Control.new()
		cell.position = Vector2(0, CELL.y * i)
		cell.size = CELL
		cell.mouse_filter = Control.MOUSE_FILTER_IGNORE
		strip.add_child(cell)
		var symbol := _symbol(outcome if i == 1 else _roll(), CELL.y)
		cell.add_child(symbol)
		symbol.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)


## A reel symbol drawn at about height pixels tall, centred in its own box. Also used, small, in the paytable.
func _symbol(symbol: int, height: float) -> Control:
	var box := CenterContainer.new()
	box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	box.custom_minimum_size = Vector2(height, height)
	match symbol:
		Symbol.CHIP, Symbol.RELIC:
			var icon := TextureRect.new()
			icon.texture = CHIP_ICON if symbol == Symbol.CHIP else RELIC_ICON
			icon.custom_minimum_size = Vector2.ONE * height * 0.7
			icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
			icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
			icon.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR if symbol == Symbol.CHIP else CanvasItem.TEXTURE_FILTER_NEAREST
			box.add_child(icon)
		Symbol.BAR:
			# The classic black bar plate.
			var plate := PanelContainer.new()
			var style := StyleBoxFlat.new()
			style.bg_color = Color(0.08, 0.07, 0.1)
			style.border_color = GOLD
			style.set_border_width_all(maxi(roundi(height * 0.025), 1))
			style.set_corner_radius_all(roundi(height * 0.08))
			style.content_margin_left = height * 0.1
			style.content_margin_right = height * 0.1
			plate.add_theme_stylebox_override("panel", style)
			box.add_child(plate)
			var bar := UiKit.label(plate, roundi(height * 0.34), Color(1, 0.96, 0.85), 0)
			bar.text = "BAR"
			bar.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		_:
			var seven := symbol == Symbol.SEVEN
			var glyph := UiKit.label(box, roundi(height * (0.66 if seven else 0.62)), Color(0.92, 0.08, 0.15) if seven else Color(0.12, 0.62, 0.25),
				maxi(roundi(height * 0.05), 2))
			glyph.add_theme_color_override("font_outline_color", GOLD if seven else Color(0.95, 1, 0.9))
			glyph.text = "7" if seven else "$"
	return box


func _bulb_row(parent: Control, count: int) -> void:
	var row := UiKit.hbox(parent, 16)
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	for i in count:
		var bulb := Panel.new()
		bulb.custom_minimum_size = Vector2(13, 13)
		var style := StyleBoxFlat.new()
		style.bg_color = BULB_OFF
		style.set_corner_radius_all(7)
		style.shadow_color = Color(1, 0.7, 0.3, 0.35)
		style.shadow_size = 4
		bulb.add_theme_stylebox_override("panel", style)
		row.add_child(bulb)
		_bulbs.append(style)


func _set_result(text: String, color: Color) -> void:
	_result.text = text
	_result.add_theme_color_override("font_color", color)


func _build() -> void:
	var dim := ColorRect.new()
	dim.color = Color(0.02, 0.0, 0.05, 0.6)
	dim.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(dim)
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var center := CenterContainer.new()
	center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(center)
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

	# Cabinet body: near-black lacquer, gold trim, a pink neon glow behind it.
	var cabinet := PanelContainer.new()
	var style := UiKit.panel_style(GOLD, BODY, 5)
	style.set_corner_radius_all(28)
	style.content_margin_left = 34.0
	style.content_margin_right = 34.0
	style.content_margin_top = 24.0
	style.content_margin_bottom = 26.0
	style.shadow_color = Color(NEON, 0.5)
	style.shadow_size = 28
	cabinet.add_theme_stylebox_override("panel", style)
	center.add_child(cabinet)
	var column := UiKit.vbox(cabinet, 18)

	# Marquee: bulbs, the name, bulbs.
	var marquee := PanelContainer.new()
	var marquee_style := UiKit.panel_style(Color(NEON, 0.9), Color(0.32, 0.02, 0.12, 1), 3)
	marquee_style.set_corner_radius_all(18)
	marquee_style.content_margin_top = 12.0
	marquee_style.content_margin_bottom = 12.0
	marquee_style.content_margin_left = 22.0
	marquee_style.content_margin_right = 22.0
	marquee.add_theme_stylebox_override("panel", marquee_style)
	column.add_child(marquee)
	var sign := UiKit.vbox(marquee, 8)
	_bulb_row(sign, 15)
	_title = UiKit.label(sign, 52, Color(1, 0.9, 0.55), 10)
	_title.add_theme_color_override("font_outline_color", Color(0.45, 0.0, 0.25))
	_title.text = "LUCKY STARGATE"
	_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_bulb_row(sign, 15)

	# Reel window: chrome bezel, three drums, the payline across the middle with a pointer at each end.
	var bezel := PanelContainer.new()
	var bezel_style := UiKit.panel_style(Color(0.62, 0.6, 0.66), Color(0.02, 0.0, 0.02, 1), 4)
	bezel_style.set_corner_radius_all(14)
	bezel_style.set_content_margin_all(12.0)
	bezel.add_theme_stylebox_override("panel", bezel_style)
	bezel.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	column.add_child(bezel)
	var window := Control.new()
	window.custom_minimum_size = Vector2(CELL.x * 3 + 12 * 2 + 44, REEL_HEIGHT)
	bezel.add_child(window)
	var reels := UiKit.hbox(window, 12)
	reels.position = Vector2(22, 0)
	for i in 3:
		var reel := Panel.new()
		var reel_style := StyleBoxFlat.new()
		reel_style.bg_color = Color(0.97, 0.94, 0.86)
		reel_style.set_corner_radius_all(6)
		reel.add_theme_stylebox_override("panel", reel_style)
		reel.custom_minimum_size = Vector2(CELL.x, REEL_HEIGHT)
		reel.clip_contents = true
		reels.add_child(reel)
		var strip := Control.new()
		strip.mouse_filter = Control.MOUSE_FILTER_IGNORE
		strip.size = Vector2(CELL.x, CELL.y * STRIP_LENGTH)
		reel.add_child(strip)
		_strips.append(strip)
		_fill_strip(strip, _roll())
		strip.position.y = _strip_y(1)
		# Shading top and bottom: the drum curves away from the glass.
		var shade := TextureRect.new()
		var gradient := Gradient.new()
		gradient.offsets = PackedFloat32Array([0.0, 0.3, 0.7, 1.0])
		gradient.colors = PackedColorArray([Color(0.05, 0.0, 0.05, 0.85), Color(0, 0, 0, 0), Color(0, 0, 0, 0), Color(0.05, 0.0, 0.05, 0.85)])
		var texture := GradientTexture2D.new()
		texture.gradient = gradient
		texture.fill_from = Vector2(0, 0)
		texture.fill_to = Vector2(0, 1)
		texture.width = 4
		texture.height = 64
		shade.texture = texture
		shade.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		shade.stretch_mode = TextureRect.STRETCH_SCALE
		shade.mouse_filter = Control.MOUSE_FILTER_IGNORE
		reel.add_child(shade)
		shade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_payline = ColorRect.new()
	_payline.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_payline.position = Vector2(14, REEL_HEIGHT / 2.0 - 1.5)
	_payline.size = Vector2(window.custom_minimum_size.x - 28, 3)
	window.add_child(_payline)
	for side in [-1, 1]:
		var pointer := Polygon2D.new()
		var x := 2.0 if side == -1 else window.custom_minimum_size.x - 2.0
		var y := REEL_HEIGHT / 2.0
		pointer.polygon = PackedVector2Array([Vector2(x, y - 13), Vector2(x - side * 18, y), Vector2(x, y + 13)])
		pointer.color = GOLD
		window.add_child(pointer)

	# LED strip: the bet while spinning, the result after.
	var led := PanelContainer.new()
	var led_style := UiKit.panel_style(Color(0.35, 0.12, 0.08), Color(0.015, 0.0, 0.01, 1), 2)
	led_style.set_corner_radius_all(8)
	led_style.content_margin_top = 6.0
	led_style.content_margin_bottom = 6.0
	led.add_theme_stylebox_override("panel", led_style)
	column.add_child(led)
	_result = UiKit.label(led, 32, Color(1, 0.92, 0.6), 6)
	_result.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER

	# Paytable, with the reel symbols themselves.
	var table := GridContainer.new()
	table.columns = 2
	table.add_theme_constant_override("h_separation", 46)
	table.add_theme_constant_override("v_separation", 4)
	table.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	column.add_child(table)
	for entry in [[Symbol.SEVEN, "100 + RELIC"], [Symbol.RELIC, "2 RELICS"], [Symbol.BAR, "40"],
			[Symbol.DOLLAR, "25"], [Symbol.CHIP, "15"]]:
		var row := UiKit.hbox(table, 2)
		for k in 3:
			row.add_child(_symbol(entry[0], 36.0))
		var pays := UiKit.label(row, 20, Color(1, 0.88, 0.7), 4)
		pays.text = "  " + entry[1]
		pays.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	var pair := UiKit.label(table, 20, Color(0.75, 0.95, 0.8), 4)
	pair.text = "ANY PAIR  =  BET BACK"
	pair.size_flags_vertical = Control.SIZE_SHRINK_CENTER
