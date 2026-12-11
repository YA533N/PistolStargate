class_name WeaponPanel
extends PanelContainer
## Bottom-right HUD block: the weapon in hand (name in rarity colour, big ammo count) and the other slots.
## The Infinite Pistol's charge is the coin row in the top right (PistolCharge).
## Background: the team's Aseprite box (assets/textures/ui/weapon_panel/bottom-right-box-UI.png), used as
## exported. Its empty canvas is trimmed when the game starts, its pixels are scaled up PIXEL_SCALE times, and it
## stretches as a nine-slice: the rounded corners keep their pixels and only the straight edges and the middle
## stretch, so it fits however many weapons are listed. Re-exporting the PNG with a new look just works, as long
## as the corners stay within the CORNER margins.

const BOX_ART := preload("res://assets/textures/ui/weapon_panel/bottom-right-box-UI.png")
const PIXEL_SCALE := 3
## Art pixels (left, top, right, bottom) that belong to the corners and never stretch.
const CORNER := [7, 7, 10, 7]
## Text sits this many screen pixels in from the box's edges (left, top, right, bottom).
const PADDING := [26.0, 20.0, 28.0, 22.0]
## Text on the red box: everything has a black outline, and an empty gun shows amber instead of red.
const EMPTY_COLOR := Color(1, 0.8, 0.25)
const SOFT_TEXT := Color(1, 0.88, 0.88)

static var _box_style: StyleBoxTexture

var _name: Label
var _ammo: Label
var _ammo_max: Label
var _slots: VBoxContainer
var _hint: Label


func _ready() -> void:
	mouse_filter = MOUSE_FILTER_IGNORE
	custom_minimum_size.x = 400.0
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	add_theme_stylebox_override("panel", box_style())
	var column := UiKit.vbox(self, 4)
	_name = UiKit.label(column, 28, Color.WHITE, 7)
	var ammo_row := UiKit.hbox(column, 6)
	_ammo = UiKit.label(ammo_row, 54, Color.WHITE, 9)
	_ammo_max = UiKit.label(ammo_row, 24, SOFT_TEXT, 6)
	_ammo_max.size_flags_vertical = SIZE_SHRINK_END
	_slots = UiKit.vbox(column, 2)
	_hint = UiKit.label(column, 16, SOFT_TEXT, 5)
	_hint.text = "[Q]/wheel swap   [1][2][3] select   [E] pick up"


func refresh(arsenal: Arsenal) -> void:
	var current := arsenal.current()
	if current == null:
		_name.text = "UNARMED"
		_name.add_theme_color_override("font_color", SOFT_TEXT)
		_ammo.text = "--"
		_ammo_max.text = ""
	else:
		var color := Rarity.color(current.data.rarity)
		_name.text = current.data.display_name
		_name.add_theme_color_override("font_color", color)
		if current == arsenal.pistol:
			_ammo.text = "READY" if not current.is_out_of_ammo() else "EMPTY"
			_ammo_max.text = ""
		else:
			_ammo.text = "EMPTY" if current.is_out_of_ammo() else str(current.ammo)
			_ammo_max.text = "/ %d" % current.data.max_ammo
		_ammo.add_theme_color_override("font_color", EMPTY_COLOR if current.is_out_of_ammo() else Color.WHITE)

	for child in _slots.get_children():
		child.queue_free()
	var loadout := arsenal.loadout()
	for i in loadout.size():
		var slot := loadout[i]
		var line := UiKit.label(_slots, 19, Rarity.color(slot.data.rarity), 5)
		var ammo_text := ("ready" if not slot.is_out_of_ammo() else "empty") if slot == arsenal.pistol else str(slot.ammo)
		line.text = "%s[%d] %s   %s" % ["> " if i == arsenal.active else "   ", i + 1, slot.data.display_name, ammo_text]
		if i != arsenal.active:
			line.modulate.a = 0.65


## The box art as a stretchable panel background, built once per run.
static func box_style() -> StyleBoxTexture:
	if _box_style:
		return _box_style
	var image := BOX_ART.get_image()
	if image.is_compressed():
		image.decompress()
	image.convert(Image.FORMAT_RGBA8)
	image = image.get_region(image.get_used_rect())
	image.resize(image.get_width() * PIXEL_SCALE, image.get_height() * PIXEL_SCALE, Image.INTERPOLATE_NEAREST)
	_box_style = StyleBoxTexture.new()
	_box_style.texture = ImageTexture.create_from_image(image)
	_box_style.texture_margin_left = CORNER[0] * PIXEL_SCALE
	_box_style.texture_margin_top = CORNER[1] * PIXEL_SCALE
	_box_style.texture_margin_right = CORNER[2] * PIXEL_SCALE
	_box_style.texture_margin_bottom = CORNER[3] * PIXEL_SCALE
	_box_style.content_margin_left = PADDING[0]
	_box_style.content_margin_top = PADDING[1]
	_box_style.content_margin_right = PADDING[2]
	_box_style.content_margin_bottom = PADDING[3]
	return _box_style
