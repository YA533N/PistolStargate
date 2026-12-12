extends CanvasLayer
## Esc toggles pause. This node's process_mode is Always, so it still runs while the tree is paused.
## Shows the title art with Resume / Settings / Restart / Main Menu / Quit (see RowMenu). Settings opens the
## volume sliders (SettingsPanel) in the menu's place.

const MAIN_MENU := "res://scenes/ui/main_menu.tscn"

@onready var _menu: RowMenu = %Menu

var _settings: SettingsPanel


func _ready() -> void:
	visible = false
	_menu.visible = false
	_menu.chosen.connect(_on_menu_chosen)
	_settings = _make_settings(_menu)
	_settings.closed.connect(func() -> void:
		_menu.visible = true)


func _unhandled_input(event: InputEvent) -> void:
	if _settings.visible:
		return   # the settings panel handles Esc (back to this menu)
	if event.is_action_pressed("pause"):
		_set_paused(not get_tree().paused)
		get_viewport().set_input_as_handled()


func _set_paused(paused: bool) -> void:
	get_tree().paused = paused
	visible = paused
	# Hidden with the layer too, so it ignores up/down/accept during play.
	_menu.visible = paused
	_settings.visible = false
	if paused:
		_menu.reset()


func _on_menu_chosen(index: int) -> void:
	match index:
		0:
			_set_paused(false)
		1:
			_menu.visible = false
			_settings.open()
		2:
			_set_paused(false)
			get_tree().reload_current_scene()
		3:
			_set_paused(false)
			get_tree().change_scene_to_file(MAIN_MENU)
		4:
			get_tree().quit()


## A SettingsPanel in the same place as menu (bottom of the screen, full width), sized for its four rows.
static func _make_settings(menu: Control) -> SettingsPanel:
	var panel := SettingsPanel.new()
	menu.get_parent().add_child(panel)
	panel.anchor_left = menu.anchor_left
	panel.anchor_right = menu.anchor_right
	panel.anchor_top = menu.anchor_top
	panel.anchor_bottom = menu.anchor_bottom
	panel.offset_left = menu.offset_left
	panel.offset_right = menu.offset_right
	panel.offset_bottom = menu.offset_bottom
	panel.offset_top = menu.offset_bottom - 4 * 64.0
	panel.grow_vertical = Control.GROW_DIRECTION_BEGIN
	return panel
