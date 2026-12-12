class_name WeaponInspect
extends CanvasLayer
## The screen for a gun on the floor. Walking over a gun only shows its name and "[E] Inspect" above it, so no card
## covers the fight; pressing E opens this: the game pauses, the gun's item card (description, stats compared with
## the gun in hand, what it would replace) sits in the middle of the screen, and the player chooses to equip it
## (E or click) or leave it (Q, Esc or click). The HUD owns one of these (see HUD and Arsenal.inspect_requested).

signal closed

const DIM := Color(0.02, 0.0, 0.04, 0.62)

var _arsenal: Arsenal
var _pickup: WeaponPickup
var _card: WeaponCard
var _equip_button: Button
var _leave_button: Button
var _was_paused := false


func _ready() -> void:
	layer = 60
	process_mode = Node.PROCESS_MODE_ALWAYS
	var dim := ColorRect.new()
	dim.color = DIM
	dim.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(dim)
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var center := CenterContainer.new()
	center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(center)
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var column := UiKit.vbox(center, 14)
	var title := UiKit.label(column, 26, Color(1, 0.85, 0.35), 8)
	title.text = "WEAPON FOUND"
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_card = WeaponCard.new()
	column.add_child(_card)
	var buttons := UiKit.hbox(column, 18)
	buttons.alignment = BoxContainer.ALIGNMENT_CENTER
	_equip_button = _button(buttons, "[E]  EQUIP", Color(0.35, 1, 0.45))
	_equip_button.pressed.connect(_equip)
	_leave_button = _button(buttons, "[Q]  LEAVE IT", Color(1, 0.55, 0.45))
	_leave_button.pressed.connect(close)
	visible = false


## Pauses the game and shows the pickup's gun. Does nothing if the pickup can't be taken any more.
func open(pickup: WeaponPickup, arsenal: Arsenal) -> void:
	if not is_instance_valid(pickup) or not pickup.can_be_picked():
		return
	_pickup = pickup
	_arsenal = arsenal
	var replaces := arsenal.slot_to_replace()
	_card.show_weapon(pickup.slot, arsenal.current(), replaces)
	_card.set_footer("Replaces %s (dropped on the floor)" % replaces.data.display_name if replaces else "Goes into a free slot")
	_equip_button.text = "[E]  SWAP" if replaces else "[E]  EQUIP"
	_was_paused = get_tree().paused
	get_tree().paused = true
	visible = true
	AudioManager.play_sfx("weapon_pickup", -10.0)


func is_open() -> bool:
	return visible


func close() -> void:
	if not visible:
		return
	visible = false
	get_tree().paused = _was_paused
	_pickup = null
	closed.emit()


func _equip() -> void:
	var pickup := _pickup
	var arsenal := _arsenal
	close()
	if is_instance_valid(pickup) and arsenal:
		arsenal.pick_up(pickup)


# _input, not _unhandled_input: Esc must close this before the pause menu sees it (same as the cheat menu).
func _input(event: InputEvent) -> void:
	if not visible:
		return
	if event.is_action_pressed("interact"):
		get_viewport().set_input_as_handled()
		_equip()
	elif (event.is_action_pressed("swap_weapon") and not event is InputEventMouseButton) or event.is_action_pressed("pause") \
			or event.is_action_pressed("ui_cancel"):
		get_viewport().set_input_as_handled()
		close()


func _button(parent: Control, text: String, color: Color) -> Button:
	var button := Button.new()
	button.text = text
	button.focus_mode = Control.FOCUS_NONE
	button.custom_minimum_size = Vector2(210, 54)
	button.add_theme_font_size_override("font_size", 24)
	button.add_theme_color_override("font_color", color)
	button.add_theme_color_override("font_hover_color", color.lightened(0.4))
	for state in ["normal", "hover", "pressed"]:
		var style := UiKit.panel_style(color)
		style.bg_color = Color(0.06, 0.03, 0.08, 0.95) if state == "normal" else Color(0.14, 0.07, 0.16, 0.97)
		button.add_theme_stylebox_override(state, style)
	parent.add_child(button)
	return button
