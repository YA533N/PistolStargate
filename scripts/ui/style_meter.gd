class_name StyleMeter
extends Control
## ULTRAKILL-style style meter on the right of the HUD. Fighting with style earns points; enough points climbs
## to the next rank, the team's five Aseprite titles: Demise, Cutie, Afro, StarGate, SStargate.
## The red bar under the rank is the time left: it drains all the time (faster at higher ranks) and every bonus
## refills it. When it runs out you drop a rank; when Demise runs out the meter fades away.
## Under the bar: the combo multiplier (every kill without getting hit adds to it, and it multiplies all style)
## and the bonus feed, newest on top: + KILL, + MIDAIR KILL, + PERFECT DODGE, + 5 KILL STREAK, ...
## Getting hit costs style and resets the combo and the kill streak.
## Style is the money: every bonus point (kills and tricks; plain hits don't pay) earns CHIPS_PER_POINT chips
## (weapon currency), times the rank's payout
## (RANK_PAYOUT, x1 at Demise up to x5 at SStargate). The HUD wallet shows the payout and the chips coming in.
##
## Art: assets/textures/ui/style_meter/<n>-style-<Rank>.png, exported as-is from Aseprite. Each PNG holds the
## title, the red bar under it and a mock-up of the box; the title and the bar are cut out when the game starts
## (rows of empty pixels split them), so re-exporting the PNGs with the same layout just works.
## Shaders: shaders/style_rank.gdshader (title), style_bar.gdshader (timer), style_box.gdshader (box).
## Built by the HUD, which calls watch(player).

const RANK_ART := [
	preload("res://assets/textures/ui/style_meter/first-style-Demise.png"),
	preload("res://assets/textures/ui/style_meter/second-style-Cutie.png"),
	preload("res://assets/textures/ui/style_meter/third-style-Afro.png"),
	preload("res://assets/textures/ui/style_meter/fourth-style-stargate.png"),
	preload("res://assets/textures/ui/style_meter/fifth-style-SStargate.png"),
]
## Per rank: glow colour (taken from the art), the points that fill its bar, and how many points per second
## the bar drains. A plain kill is 40, so Demise takes two or three kills and SStargate takes a real rampage.
const RANK_GLOW := [Color(0.37, 0.8, 0.9), Color(0.72, 0.45, 0.88), Color(0.95, 0.5, 0.18), Color(1.0, 0.96, 0.3), Color(1.0, 0.2, 0.15)]
const RANK_POINTS := [90.0, 140.0, 190.0, 250.0, 300.0]
const RANK_DRAIN := [7.0, 10.0, 14.0, 19.0, 26.0]
## Chips paid per style point at payout x1. A plain kill (40 points) pays 2 chips at Demise with no combo, and
## 30 at SStargate with a full x3 combo, before its bonuses. Floor cash from a kill is 3 to 8.
const CHIPS_PER_POINT := 0.05
const RANK_PAYOUT := [1.0, 1.5, 2.0, 3.0, 5.0]
const TITLE_SHADER := preload("res://shaders/style_rank.gdshader")
const BAR_SHADER := preload("res://shaders/style_bar.gdshader")
const BOX_SHADER := preload("res://shaders/style_box.gdshader")
const FONT := preload("res://assets/fonts/space.ttf")

## After dropping a rank the bar starts this full, so there's a moment to win it back.
const DROP_REFILL := 0.6
## Seconds the bar holds still after a bonus before it starts draining again.
const GAIN_GRACE := 0.5
## Every hit on an enemy gives amount * HIT_STYLE points, at most MAX_HIT_STYLE. Kept below the slowest drain even
## for the fastest guns, so ranks come from kills and tricks, not from holding the trigger.
const HIT_STYLE := 0.04
const MAX_HIT_STYLE := 4.0
## Each kill in a combo adds MULTIPLIER_STEP to the multiplier, up to MAX_MULTIPLIER.
const MULTIPLIER_STEP := 0.08
const MAX_MULTIPLIER := 3.0
## Kills this close together (seconds) are a DOUBLE KILL, TRIPLE KILL, MULTIKILL.
const MULTIKILL_WINDOW := 0.7
## A kill this soon (seconds) after switching weapons is a SWITCH KILL.
const SWITCH_WINDOW := 1.5
## One PERFECT DODGE per dash at most (a dash lasts 0.12 s).
const DODGE_COOLDOWN := 0.4
## A KILL STREAK line every this many kills without getting hit.
const STREAK_STEP := 5

## Layout, in HUD pixels (the HUD is 1920x1080).
const WIDTH := 460.0
const PAD := 18.0
const TITLE_SCALE := 1.25
const BAR_SCALE := 1.25
## Empty art pixels kept around each title so its glow has room.
const TITLE_PAD := 12
## Height the titles' letters can take (the tallest is 61 art pixels).
const TITLE_HEIGHT := 78.0
const LINE_HEIGHT := 30.0
const MAX_LINES := 6
## Seconds a bonus line stays, and how long the same bonus keeps stacking onto it (+ KILL x3).
const LINE_LIFE := 3.5
const MERGE_TIME := 2.0

## Bonus line colours.
const WHITE := Color(1, 1, 1)
const GOLD := Color(1, 0.82, 0.3)
const CYAN := Color(0.45, 0.95, 1)
const RED := Color(1, 0.35, 0.3)
const ORANGE := Color(1, 0.6, 0.2)
const GREEN := Color(0.5, 1, 0.4)
const SKY := Color(0.55, 0.75, 1)
const PINK := Color(1, 0.45, 0.85)
const PURPLE := Color(0.75, 0.55, 1)

## The rank went up or down; -1 when the meter fades away. The HUD wallet shows the payout from it.
signal rank_changed(rank: int)

## Title and bar textures per rank, cut from RANK_ART once per run.
static var _titles: Array[Texture2D] = []
static var _bars: Array[Texture2D] = []
static var _sounds := {}

var _player: Player
## -1 while the meter is hidden, else an index into RANK_ART.
var _rank := -1
## Points in the current rank's bar, 0 to RANK_POINTS[_rank].
var _points := 0.0
var _grace := 0.0
var _multiplier := 1.0
## Chips earned but not paid yet (payouts are whole chips; the fraction carries over).
var _unpaid := 0.0
## Kills since the last hit taken (or since the meter appeared): feeds the multiplier.
var _combo := 0
var _streak := 0
var _multikill := 0
## Seconds of unpaused play, for the kill/switch/dodge timing.
var _clock := 0.0
var _last_kill := -100.0
var _last_switch := -100.0
var _last_dodge := -100.0

## What the bar shows, and its pale trail after a sudden drop.
var _fill := 0.0
var _ghost := 0.0
## Effects that fade out by themselves, pushed to the shaders every frame.
var _flash := 0.0
var _glitch := 0.0
var _bar_flash := 0.0
var _pulse := 0.0
var _hurt := 0.0
var _shake := 0.0
var _slide := 0.0
var _box_height := 0.0

var _root: Control
var _box: ColorRect
var _title: TextureRect
var _bar: TextureRect
var _multiplier_label: Label
var _lines: VBoxContainer
var _burst: CPUParticles2D
var _blip: AudioStreamPlayer
var _chime: AudioStreamPlayer
var _fade_tween: Tween
var _title_tween: Tween
var _multiplier_tween: Tween
## One entry per bonus line: {holder, label, key, text, count, age}.
var _feed: Array[Dictionary] = []


func _ready() -> void:
	add_to_group("style_meter")
	mouse_filter = MOUSE_FILTER_IGNORE
	_cut_art()
	_build()
	modulate.a = 0.0
	visible = false


## Hooks the meter to the game. Called once by the HUD.
func watch(player: Player) -> void:
	_player = player
	GameState.enemy_killed.connect(_on_enemy_killed)
	GameState.enemy_damaged.connect(_on_enemy_damaged)
	player.health.damaged.connect(_on_player_damaged)
	player.health.blocked.connect(_on_player_blocked)
	player.arsenal.switched.connect(func() -> void: _last_switch = _clock)


## Adds style points (already multiplied). grace pauses the drain for a moment, which hits don't get.
func add_style(points: float, grace := true) -> void:
	if points <= 0.0:
		return
	var appearing := _rank < 0
	if appearing:
		_rank = 0
		_points = 0.0
		_appear()
	_points += points
	var ranked_up := false
	while _points >= RANK_POINTS[_rank] and _rank < RANK_ART.size() - 1:
		_points -= RANK_POINTS[_rank]
		_rank += 1
		ranked_up = true
	if _rank == RANK_ART.size() - 1:
		_points = minf(_points, RANK_POINTS[_rank])
	if appearing or ranked_up:
		_show_rank(true)
	if grace:
		_grace = GAIN_GRACE


## The current payout (RANK_PAYOUT), or 0 while the meter is hidden.
func payout() -> float:
	return RANK_PAYOUT[_rank] if _rank >= 0 else 0.0


## The current rank's colour, white while the meter is hidden.
func rank_color() -> Color:
	return RANK_GLOW[_rank] if _rank >= 0 else WHITE


func _pay(chips: float) -> void:
	_unpaid += chips
	var whole := floori(_unpaid)
	if whole > 0:
		_unpaid -= whole
		GameState.add_currency(whole, 0, &"style")


## Debug (F4 menu): enough style to climb one rank (or to bring the meter up at Demise).
func cheat_rank_up() -> void:
	var needed: float = RANK_POINTS[0] * 0.9 if _rank < 0 else RANK_POINTS[_rank] - maxf(_points, 0.0) + 1.0
	_bonus("cheat", "CHEATER", needed / _multiplier, Color(0.6, 0.6, 0.65))


func _process(delta: float) -> void:
	_clock += delta
	if _rank >= 0:
		_drain(delta)
	_animate(delta)


func _drain(delta: float) -> void:
	# No drain while the player can't fight (dialogue, cutscenes).
	if _player and not _player.input_enabled:
		return
	if _grace > 0.0:
		_grace -= delta
		return
	_points -= RANK_DRAIN[_rank] * delta
	if _points <= 0.0:
		_drop_rank()


func _drop_rank() -> void:
	if _rank > 0:
		_rank -= 1
		_points = RANK_POINTS[_rank] * DROP_REFILL
		_ghost = 1.0
		_show_rank(false)
	else:
		_disappear()


# --- What earns style --------------------------------------------------------------------------------

## Hits keep a meter that's already up alive a little longer. They can't bring it up on their own: they earn
## less than it drains, so it would flicker in and out while the trigger is held.
func _on_enemy_damaged(_enemy: Node, amount: int, _kind: int) -> void:
	if _rank >= 0:
		add_style(minf(amount * HIT_STYLE, MAX_HIT_STYLE) * _multiplier, false)


func _on_enemy_killed(node: Node) -> void:
	var enemy := node as Enemy
	if enemy == null:
		return
	var health := enemy.health
	_multikill = _multikill + 1 if _clock - _last_kill <= MULTIKILL_WINDOW else 1
	_last_kill = _clock
	_streak += 1

	match enemy.tier:
		Enemy.Tier.BOSS:
			_bonus("boss", "BOSS DOWN", 250.0, GOLD)
		Enemy.Tier.ELITE:
			_bonus("elite", "BIG KILL", 90.0, GOLD)
		_:
			_bonus("kill", "KILL", 40.0, WHITE)
	if enemy.killed_by_infinite_pistol:
		_bonus("jackpot", "JACKPOT", 50.0, CYAN)
	match health.last_hit_kind:
		Health.Kind.EXPLOSION:
			_bonus("exploded", "EXPLODED", 20.0, ORANGE)
		Health.Kind.CHAIN:
			_bonus("chain", "CHAIN REACTION", 25.0, CYAN)
		Health.Kind.POISON:
			_bonus("poison", "POISONED", 20.0, GREEN)
	if health.last_overkill >= maxf(20.0, health.max_health * 0.5):
		_bonus("overkill", "OVERKILL", 25.0, RED)
	if _player:
		if _player.is_grappling():
			_bonus("grapple", "GRAPPLE KILL", 40.0, PURPLE)
		elif _player.is_dashing():
			_bonus("dash", "DASH KILL", 30.0, CYAN)
		elif not _player.is_on_floor():
			_bonus("midair", "MIDAIR KILL", 30.0, SKY)
		if _player.is_sliding():
			_bonus("slide", "SLIDE KILL", 25.0, SKY)
		if _player.health.current * 3 <= _player.health.max_health:
			_bonus("close", "CLOSE CALL", 30.0, RED)
	if _clock - _last_switch <= SWITCH_WINDOW:
		_bonus("switch", "SWITCH KILL", 35.0, PINK)
	if _multikill == 2:
		_bonus("multi", "DOUBLE KILL", 30.0, ORANGE)
	elif _multikill == 3:
		_bonus("multi", "TRIPLE KILL", 60.0, ORANGE)
	elif _multikill > 3:
		_bonus("multi", "MULTIKILL x%d" % _multikill, 90.0, ORANGE)
	if _streak % STREAK_STEP == 0:
		_bonus("streak%d" % _streak, "%d KILL STREAK" % _streak, 40.0 + 10.0 * _streak / STREAK_STEP, GOLD)

	_combo += 1
	_set_multiplier(minf(1.0 + _combo * MULTIPLIER_STEP, MAX_MULTIPLIER))


## The player's dash soaked up a hit.
func _on_player_blocked(_amount: int, _kind: Health.Kind) -> void:
	if _player == null or not _player.is_dashing() or _clock - _last_dodge < DODGE_COOLDOWN:
		return
	_last_dodge = _clock
	_bonus("dodge", "PERFECT DODGE", 35.0, CYAN)


func _on_player_damaged(amount: int, _kind: Health.Kind) -> void:
	_streak = 0
	_combo = 0
	_set_multiplier(1.0)
	if _rank < 0:
		return
	_points -= clampf(amount * 2.0, 10.0, 40.0)
	_hurt = 1.0
	_shake = 14.0
	_ghost = maxf(_ghost, _fill)
	if _points <= 0.0:
		_drop_rank()


## A named bonus: style points (times the multiplier), chips for them at the rank it was earned in, a line in
## the feed, and a flash and blip. Plain hits on enemies don't pay: only kills and tricks do (and not the cheat).
func _bonus(key: String, text: String, points: float, color: Color) -> void:
	var payout_rank := maxi(_rank, 0)
	add_style(points * _multiplier)
	if key != "cheat":
		_pay(points * _multiplier * CHIPS_PER_POINT * RANK_PAYOUT[payout_rank] * GameState.relic_scale(&"style_chips_scale"))
	_add_line(key, text, color)
	_bar_flash = 1.0
	_pulse = maxf(_pulse, 0.6)
	_play(_blip, 1.0 + 0.04 * mini(_combo, 25))


# --- Looks -------------------------------------------------------------------------------------------

func _build() -> void:
	_root = Control.new()
	_root.mouse_filter = MOUSE_FILTER_IGNORE
	add_child(_root)

	_box = ColorRect.new()
	_box.mouse_filter = MOUSE_FILTER_IGNORE
	var box_material := ShaderMaterial.new()
	box_material.shader = BOX_SHADER
	_box.material = box_material
	_root.add_child(_box)

	_bar = TextureRect.new()
	_bar.mouse_filter = MOUSE_FILTER_IGNORE
	_bar.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_bar.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_bar.stretch_mode = TextureRect.STRETCH_SCALE
	var bar_material := ShaderMaterial.new()
	bar_material.shader = BAR_SHADER
	_bar.material = bar_material
	_root.add_child(_bar)

	_title = TextureRect.new()
	_title.mouse_filter = MOUSE_FILTER_IGNORE
	_title.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_title.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_title.stretch_mode = TextureRect.STRETCH_SCALE
	var title_material := ShaderMaterial.new()
	title_material.shader = TITLE_SHADER
	_title.material = title_material
	_root.add_child(_title)

	_multiplier_label = _label(30, WHITE)
	_root.add_child(_multiplier_label)
	_multiplier_label.text = "x1.00"

	_lines = UiKit.vbox(_root, 0)
	_lines.size = Vector2(WIDTH - PAD * 2.0, 0.0)

	_burst = CPUParticles2D.new()
	_burst.emitting = false
	_burst.one_shot = true
	_burst.amount = 48
	_burst.lifetime = 0.8
	_burst.explosiveness = 1.0
	_burst.spread = 180.0
	_burst.initial_velocity_min = 180.0
	_burst.initial_velocity_max = 520.0
	_burst.gravity = Vector2(0, 700)
	_burst.damping_min = 60.0
	_burst.damping_max = 120.0
	_burst.scale_amount_min = 4.0
	_burst.scale_amount_max = 9.0
	_burst.emission_shape = CPUParticles2D.EMISSION_SHAPE_RECTANGLE
	_burst.emission_rect_extents = Vector2(150, 25)
	var fade := Gradient.new()
	fade.set_color(0, Color(1, 1, 1, 1))
	fade.set_color(1, Color(1, 1, 1, 0))
	_burst.color_ramp = fade
	_root.add_child(_burst)

	_blip = _sound_player(_sound("blip", PackedFloat32Array([1320.0]), 0.0, 0.07), -12.0)
	_chime = _sound_player(_sound("chime", PackedFloat32Array([660.0, 830.0, 990.0, 1320.0]), 0.055, 0.3), -7.0)


func _label(font_size: int, color: Color) -> Label:
	var label := Label.new()
	label.mouse_filter = MOUSE_FILTER_IGNORE
	label.add_theme_font_override("font", FONT)
	label.add_theme_font_size_override("font_size", font_size)
	label.add_theme_color_override("font_color", color)
	label.add_theme_constant_override("outline_size", 7)
	label.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.9))
	return label


## Puts the current rank's title, bar and colours up. up: slam in with a flash and sparks; else stagger down.
func _show_rank(up: bool) -> void:
	var rank := _rank
	rank_changed.emit(rank)
	var top := rank == RANK_ART.size() - 1
	var heat := float(rank) / (RANK_ART.size() - 1)

	_title.texture = _titles[rank]
	_title.size = Vector2(_titles[rank].get_size()) * TITLE_SCALE
	_title.pivot_offset = _title.size * Vector2(0.3, 0.55)
	var title_material := _title.material as ShaderMaterial
	title_material.set_shader_parameter("glow_color", RANK_GLOW[rank])
	title_material.set_shader_parameter("glow", 0.55 + 0.3 * rank)
	title_material.set_shader_parameter("rainbow", 1.0 if top else 0.0)
	title_material.set_shader_parameter("shine_every", lerpf(3.5, 1.4, heat))

	_bar.texture = _bars[rank]
	_bar.size = Vector2(_bars[rank].get_size()) * BAR_SCALE

	var box_material := _box.material as ShaderMaterial
	box_material.set_shader_parameter("accent", RANK_GLOW[rank])
	box_material.set_shader_parameter("heat", heat)
	_layout()

	if _title_tween:
		_title_tween.kill()
	_title_tween = create_tween()
	if up:
		_flash = 1.0
		_glitch = 1.0
		_pulse = 1.0
		_bar_flash = 1.0
		_title.scale = Vector2.ONE * 1.9
		_title_tween.tween_property(_title, "scale", Vector2.ONE, 0.35).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
		_burst.position = _title.position + _title.size * 0.5
		_burst.color = RANK_GLOW[rank].lightened(0.2)
		_burst.amount = 30 + 12 * rank
		_burst.restart()
		_play(_chime, 1.0 + 0.12 * rank)
		Effects.shake(self, 0.08 + 0.04 * rank)
	else:
		_glitch = 0.8
		_hurt = maxf(_hurt, 0.7)
		_shake = 18.0
		_title.scale = Vector2(1.15, 0.8)
		_title_tween.tween_property(_title, "scale", Vector2.ONE, 0.45).set_trans(Tween.TRANS_ELASTIC).set_ease(Tween.EASE_OUT)
		_play(_chime, 0.55)


## Places the title, then the bar with the multiplier beside it (like the mock-up's "x2.08" row), then the feed.
func _layout() -> void:
	var title_pad := TITLE_PAD * TITLE_SCALE
	_title.position = Vector2(PAD - title_pad, PAD + TITLE_HEIGHT - (_title.size.y - title_pad))
	_bar.position = Vector2(PAD, PAD + TITLE_HEIGHT + 6.0)
	_multiplier_label.position = Vector2(_bar.position.x + _bar.size.x + 16.0, _bar.position.y + (_bar.size.y - 40.0) * 0.5)
	_lines.position = Vector2(PAD, _bar.position.y + _bar.size.y + 10.0)


func _set_multiplier(value: float) -> void:
	if is_equal_approx(value, _multiplier):
		return
	var rising := value > _multiplier
	_multiplier = value
	_multiplier_label.text = "x%.2f" % value
	var heat := inverse_lerp(1.0, MAX_MULTIPLIER, value)
	var color := WHITE.lerp(GOLD, clampf(heat * 2.0, 0.0, 1.0)).lerp(PINK, clampf(heat * 2.0 - 1.0, 0.0, 1.0))
	_multiplier_label.add_theme_color_override("font_color", color)
	if rising:
		_multiplier_label.pivot_offset = Vector2(0, 18)
		if _multiplier_tween:
			_multiplier_tween.kill()
		_multiplier_tween = create_tween()
		_multiplier_label.scale = Vector2.ONE * 1.4
		_multiplier_tween.tween_property(_multiplier_label, "scale", Vector2.ONE, 0.25).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


## Adds "+ TEXT" at the top of the feed. The same bonus again soon stacks onto its line (+ KILL x2), and a
## multikill line is rewritten (DOUBLE -> TRIPLE) instead of adding another.
func _add_line(key: String, text: String, color: Color) -> void:
	for entry in _feed:
		if entry.key == key and entry.age < MERGE_TIME:
			if entry.text == text:
				entry.count += 1
			else:
				entry.text = text
				entry.count = 1
			entry.label.text = _line_text(entry.text, entry.count)
			entry.age = 0.0
			_lines.move_child(entry.holder, 0)
			_feed.erase(entry)
			_feed.push_front(entry)
			_pop_line(entry.label, color)
			return

	var holder := Control.new()
	holder.mouse_filter = MOUSE_FILTER_IGNORE
	holder.custom_minimum_size = Vector2(WIDTH - PAD * 2.0, LINE_HEIGHT)
	var label := _label(24, color)
	label.text = _line_text(text, 1)
	holder.add_child(label)
	_lines.add_child(holder)
	_lines.move_child(holder, 0)
	_feed.push_front({"holder": holder, "label": label, "key": key, "text": text, "count": 1, "age": 0.0})
	_pop_line(label, color)
	while _feed.size() > MAX_LINES:
		var old: Dictionary = _feed.pop_back()
		old.holder.queue_free()


func _line_text(text: String, count: int) -> String:
	return "+ %s" % text if count < 2 else "+ %s x%d" % [text, count]


## A line slams in from the right, white-hot, and cools to its colour.
func _pop_line(label: Label, color: Color) -> void:
	label.position = Vector2(70, 0)
	label.pivot_offset = Vector2(0, LINE_HEIGHT * 0.5)
	label.scale = Vector2.ONE * 1.35
	label.modulate = Color(2.0, 2.0, 2.0, 1.0)
	label.add_theme_color_override("font_color", color)
	var tween := label.create_tween().set_parallel()
	tween.tween_property(label, "position:x", 0.0, 0.22).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tween.tween_property(label, "scale", Vector2.ONE, 0.22).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tween.tween_property(label, "modulate", Color.WHITE, 0.3)


func _appear() -> void:
	if _fade_tween:
		_fade_tween.kill()
	visible = true
	_slide = 90.0
	_fill = 0.0
	_ghost = 0.0
	_fade_tween = create_tween().set_parallel()
	_fade_tween.tween_property(self, "modulate:a", 1.0, 0.15)
	_fade_tween.tween_property(self, "_slide", 0.0, 0.3).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


func _disappear() -> void:
	_rank = -1
	_points = 0.0
	rank_changed.emit(-1)
	_combo = 0
	_set_multiplier(1.0)
	if _fade_tween:
		_fade_tween.kill()
	_fade_tween = create_tween()
	_fade_tween.tween_property(self, "modulate:a", 0.0, 0.45)
	_fade_tween.tween_callback(_clear_feed)


func _clear_feed() -> void:
	if _rank >= 0:
		return
	visible = false
	for entry in _feed:
		entry.holder.queue_free()
	_feed.clear()


## Fades the timed effects, moves the bar, ages the feed and shakes, every frame.
func _animate(delta: float) -> void:
	if not visible:
		return
	var target := clampf(_points / RANK_POINTS[_rank], 0.0, 1.0) if _rank >= 0 else 0.0
	# Gains sweep up quickly; drains are already smooth.
	_fill = lerpf(_fill, target, 1.0 - exp(-14.0 * delta)) if target > _fill else target
	_ghost = maxf(move_toward(_ghost, _fill, 0.9 * delta), _fill)
	var danger := _rank >= 0 and target < 0.25 and (_player == null or _player.input_enabled)

	# The top rank flickers now and then.
	if _rank == RANK_ART.size() - 1 and randf() < delta * 1.2:
		_glitch = maxf(_glitch, 0.45)
	_flash = move_toward(_flash, 0.0, 3.0 * delta)
	_glitch = move_toward(_glitch, 0.0, 2.2 * delta)
	_bar_flash = move_toward(_bar_flash, 0.0, 5.0 * delta)
	_pulse = move_toward(_pulse, 0.0, 2.0 * delta)
	_hurt = move_toward(_hurt, 0.0, 2.5 * delta)
	_shake = move_toward(_shake, 0.0, 45.0 * delta)

	var title_material := _title.material as ShaderMaterial
	title_material.set_shader_parameter("flash", _flash)
	title_material.set_shader_parameter("glitch", _glitch)
	var bar_material := _bar.material as ShaderMaterial
	bar_material.set_shader_parameter("fill", _fill)
	bar_material.set_shader_parameter("ghost", _ghost)
	bar_material.set_shader_parameter("flash", _bar_flash)
	bar_material.set_shader_parameter("danger", 1.0 if danger else 0.0)

	# Feed: lines expire oldest first and fade out.
	for i in range(_feed.size() - 1, -1, -1):
		var entry: Dictionary = _feed[i]
		entry.age += delta
		var left: float = LINE_LIFE - entry.age
		(entry.label as Label).modulate.a = clampf(left / 0.4, 0.0, 1.0)
		if left <= 0.0:
			entry.holder.queue_free()
			_feed.remove_at(i)

	# The box grows and shrinks smoothly with the feed.
	var target_height := _lines.position.y + _feed.size() * LINE_HEIGHT + PAD
	_box_height = target_height if _box_height <= 0.0 else lerpf(_box_height, target_height, 1.0 - exp(-12.0 * delta))
	_box.size = Vector2(WIDTH, _box_height)
	var box_material := _box.material as ShaderMaterial
	box_material.set_shader_parameter("rect_size", _box.size)
	box_material.set_shader_parameter("pulse", _pulse)
	box_material.set_shader_parameter("hurt", _hurt)

	var jitter := Vector2(randf_range(-1.0, 1.0), randf_range(-1.0, 1.0)) * _shake
	if danger and _rank > 0:
		jitter += Vector2(randf_range(-1.5, 1.5), 0.0)
	_root.position = Vector2(_slide, 0.0) + jitter


# --- Art and sound -----------------------------------------------------------------------------------

## Cuts each rank PNG into its title and its bar: bands of rows with visible pixels, top to bottom, are the
## title, the bar and the mock-up box. Done once per run.
static func _cut_art() -> void:
	if not _titles.is_empty():
		return
	for texture: Texture2D in RANK_ART:
		var image := texture.get_image()
		if image.is_compressed():
			image.decompress()
		image.convert(Image.FORMAT_RGBA8)
		var bands: Array[Vector2i] = []
		var start := -1
		for y in image.get_height():
			var empty := image.get_region(Rect2i(0, y, image.get_width(), 1)).is_invisible()
			if not empty and start < 0:
				start = y
			elif empty and start >= 0:
				bands.append(Vector2i(start, y - 1))
				start = -1
		if start >= 0:
			bands.append(Vector2i(start, image.get_height() - 1))
		if bands.size() < 2:
			push_warning("Style meter art %s should have a title and a bar under it." % texture.resource_path)
			_titles.append(texture)
			_bars.append(_crop(image, Vector2i(0, image.get_height() - 1), 0))
			continue
		_titles.append(_crop(image, bands[0], TITLE_PAD))
		_bars.append(_crop(image, bands[1], 0))


## The visible part of rows band.x to band.y, with pad empty pixels around it.
static func _crop(image: Image, band: Vector2i, pad: int) -> ImageTexture:
	var rows := image.get_region(Rect2i(0, band.x, image.get_width(), band.y - band.x + 1))
	var used := rows.get_used_rect()
	var piece := rows.get_region(used)
	var padded := Image.create_empty(used.size.x + pad * 2, used.size.y + pad * 2, false, Image.FORMAT_RGBA8)
	padded.blit_rect(piece, Rect2i(Vector2i.ZERO, used.size), Vector2i(pad, pad))
	return ImageTexture.create_from_image(padded)


func _sound_player(stream: AudioStream, volume_db: float) -> AudioStreamPlayer:
	var player := AudioStreamPlayer.new()
	player.bus = &"SFX"
	player.stream = stream
	player.volume_db = volume_db
	player.max_polyphony = 4
	add_child(player)
	return player


func _play(player: AudioStreamPlayer, pitch: float) -> void:
	player.pitch_scale = pitch
	player.play()


## A short retro sound made in code (no audio file): notes played one after another, each a sine with a bit
## of square wave for an 8-bit edge, fading out. Cached for the run.
static func _sound(sound_name: String, notes: PackedFloat32Array, gap: float, length: float) -> AudioStreamWAV:
	if _sounds.has(sound_name):
		return _sounds[sound_name]
	var rate := 22050
	var count := int((gap * (notes.size() - 1) + length) * rate)
	var data := PackedByteArray()
	data.resize(count * 2)
	for i in count:
		var t := float(i) / rate
		var sample := 0.0
		for n in notes.size():
			var local := t - n * gap
			if local < 0.0 or local > length:
				continue
			var envelope := minf(local / 0.004, 1.0) * exp(-local * 6.0 / length)
			var phase := local * notes[n]
			var square := 1.0 if fmod(phase, 1.0) < 0.5 else -1.0
			sample += (sin(TAU * phase) * 0.7 + square * 0.3) * envelope
		data.encode_s16(i * 2, int(clampf(sample * 0.35, -1.0, 1.0) * 32767.0))
	var wav := AudioStreamWAV.new()
	wav.format = AudioStreamWAV.FORMAT_16_BITS
	wav.mix_rate = rate
	wav.stereo = false
	wav.data = data
	_sounds[sound_name] = wav
	return wav
