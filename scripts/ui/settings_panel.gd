class_name SettingsPanel
extends VBoxContainer
## Volume settings, laid out like RowMenu (full-width rows, right-aligned cyan text, the selected row on a cyan
## bar): MASTER, MUSIC and SOUND EFFECTS sliders, then BACK. Used by the pause menu and the main menu.
## Mouse: drag a slider, click BACK. Keys/pad: up/down to pick a row, left/right to change it by 5%,
## accept on BACK or Esc (ui_cancel / pause) to close. Changes apply at once and are saved (AudioManager).

signal closed

const CYAN := RowMenu.CYAN
const DARK := RowMenu.DARK
const FONT := RowMenu.FONT
const ROW_HEIGHT := 60.0
const RIGHT_MARGIN := 110.0
const STEP := 0.05
const SLIDERS := [[&"Master", "MASTER"], [&"Music", "MUSIC"], [&"SFX", "SOUND EFFECTS"]]

@export var font_size := 34

var _rows: Array[Dictionary] = []
var _selected := 0


func _ready() -> void:
	mouse_filter = MOUSE_FILTER_IGNORE
	add_theme_constant_override("separation", 4)
	for entry in SLIDERS:
		_rows.append(_build_row(entry[1], entry[0]))
	_rows.append(_build_row("BACK", &""))
	visible = false


func open() -> void:
	for row in _rows:
		if row.bus != &"":
			row.slider.set_value_no_signal(AudioManager.get_volume(row.bus) * 100.0)
			row.value.text = "%d%%" % roundi(row.slider.value)
	_select(0)
	visible = true


func close() -> void:
	visible = false
	closed.emit()


func _unhandled_input(event: InputEvent) -> void:
	if not is_visible_in_tree():
		return
	var viewport := get_viewport()
	if event.is_action_pressed("ui_cancel") or event.is_action_pressed("pause"):
		viewport.set_input_as_handled()
		close()
		return
	if event.is_action_pressed("ui_down"):
		_select(wrapi(_selected + 1, 0, _rows.size()))
	elif event.is_action_pressed("ui_up"):
		_select(wrapi(_selected - 1, 0, _rows.size()))
	elif event.is_action_pressed("ui_right"):
		_nudge(1)
	elif event.is_action_pressed("ui_left"):
		_nudge(-1)
	elif event.is_action_pressed("ui_accept"):
		if _rows[_selected].bus == &"":
			viewport.set_input_as_handled()
			close()
			return
	else:
		return
	viewport.set_input_as_handled()


func _nudge(direction: int) -> void:
	var row: Dictionary = _rows[_selected]
	if row.bus != &"":
		row.slider.value = clampf(row.slider.value + direction * STEP * 100.0, 0.0, 100.0)


func _build_row(text: String, bus: StringName) -> Dictionary:
	var index := _rows.size()
	var root := Control.new()
	root.custom_minimum_size.y = ROW_HEIGHT
	add_child(root)
	root.mouse_entered.connect(_select.bind(index))

	var bar := ColorRect.new()
	bar.color = CYAN
	bar.mouse_filter = MOUSE_FILTER_IGNORE
	bar.set_anchors_preset(PRESET_FULL_RECT)
	root.add_child(bar)

	var line := HBoxContainer.new()
	line.set_anchors_preset(PRESET_FULL_RECT)
	line.offset_right = -RIGHT_MARGIN
	line.alignment = BoxContainer.ALIGNMENT_END
	line.add_theme_constant_override("separation", 28)
	line.mouse_filter = MOUSE_FILTER_IGNORE
	root.add_child(line)

	var label := _label(line, text)
	var row := {"root": root, "bar": bar, "label": label, "bus": bus, "slider": null, "value": null}
	if bus != &"":
		var slider := HSlider.new()
		slider.min_value = 0.0
		slider.max_value = 100.0
		slider.step = 1.0
		slider.custom_minimum_size = Vector2(420, 28)
		slider.size_flags_vertical = SIZE_SHRINK_CENTER
		slider.focus_mode = FOCUS_NONE
		slider.mouse_entered.connect(_select.bind(index))
		_style_slider(slider)
		line.add_child(slider)
		var value := _label(line, "100%")
		value.custom_minimum_size.x = 110
		row.slider = slider
		row.value = value
		slider.value_changed.connect(func(v: float) -> void:
			value.text = "%d%%" % roundi(v)
			AudioManager.set_volume(bus, v / 100.0))
	else:
		root.gui_input.connect(func(event: InputEvent) -> void:
			var click := event as InputEventMouseButton
			if click and click.pressed and click.button_index == MOUSE_BUTTON_LEFT:
				accept_event()
				close())
	return row


func _label(parent: Node, text: String) -> Label:
	var label := Label.new()
	label.text = text
	label.add_theme_font_override("font", FONT)
	label.add_theme_font_size_override("font_size", font_size)
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	label.mouse_filter = MOUSE_FILTER_IGNORE
	parent.add_child(label)
	return label


## A track with a fill and a square handle: cyan on the dark background, dark on the selected row's cyan bar
## (cyan there would vanish into the bar).
func _style_slider(slider: HSlider, on_bar := false) -> void:
	var ink := DARK if on_bar else CYAN
	var track := StyleBoxFlat.new()
	track.bg_color = Color(CYAN, 0.0) if on_bar else Color(0.02, 0.05, 0.07, 0.85)
	track.border_color = ink
	track.set_border_width_all(2)
	track.content_margin_top = 6.0
	track.content_margin_bottom = 6.0
	var fill := StyleBoxFlat.new()
	fill.bg_color = ink
	fill.content_margin_top = 6.0
	fill.content_margin_bottom = 6.0
	slider.add_theme_stylebox_override("slider", track)
	slider.add_theme_stylebox_override("grabber_area", fill)
	slider.add_theme_stylebox_override("grabber_area_highlight", fill)
	var image := Image.create(18, 30, false, Image.FORMAT_RGBA8)
	image.fill(CYAN if on_bar else Color(1, 1, 1))
	image.fill_rect(Rect2i(2, 2, 14, 26), ink)
	var handle := ImageTexture.create_from_image(image)
	slider.add_theme_icon_override("grabber", handle)
	slider.add_theme_icon_override("grabber_highlight", handle)


func _select(index: int) -> void:
	_selected = index
	for i in _rows.size():
		var selected := i == _selected
		_rows[i].bar.visible = selected
		var color := DARK if selected else CYAN
		_rows[i].label.add_theme_color_override("font_color", color)
		if _rows[i].value:
			_rows[i].value.add_theme_color_override("font_color", color)
			_style_slider(_rows[i].slider, selected)
