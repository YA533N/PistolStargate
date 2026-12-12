class_name SlotMachine
extends Area3D
## Makes a casino slot machine playable. Add it as a child of a slot machine model (the model faces +Z): walk up to
## its front, press E (interact), and it takes bet chips and spins the reels on the SlotMachineUI screen. Wins are
## paid in chips (and, for the best lines, relics) through GameState.add_currency(..., &"slots"). The player can't
## move while the reels spin. With several machines in reach, the closest one answers.
## The casino models have no collision, so this also gives the machine a solid box the size of the model.

@export var bet := 5
## Where the [E] prompt floats, above this node.
@export var prompt_height := 2.3
## Add a solid box around the parent model so the player can't walk through it.
@export var solid := true

var _player: Player
var _prompt: Label3D
var _light: OmniLight3D
var _busy := false
var _time := randf() * TAU


func _ready() -> void:
	add_to_group("slot_machines")
	collision_layer = 0
	collision_mask = 2
	monitorable = false
	# The parent model's size, in this node's space.
	var parent_3d := get_parent() as Node3D
	var bounds := WeaponData.mesh_bounds(parent_3d) if parent_3d else AABB()
	bounds = transform.affine_inverse() * bounds
	if find_children("*", "CollisionShape3D", false).is_empty():
		var shape := CollisionShape3D.new()
		var sphere := SphereShape3D.new()
		sphere.radius = 1.0
		shape.shape = sphere
		# In front of the machine, where the player stands to play.
		shape.position = Vector3(bounds.get_center().x, 1.0, bounds.end.z + 0.35) if bounds.size != Vector3.ZERO else Vector3(0, 1.0, 0.6)
		add_child(shape)
	if solid and bounds.size != Vector3.ZERO:
		var body := StaticBody3D.new()
		body.name = "Solid"
		var body_shape := CollisionShape3D.new()
		var box := BoxShape3D.new()
		box.size = bounds.size * Vector3(0.9, 1.0, 0.9)
		body_shape.shape = box
		body_shape.position = bounds.get_center()
		body.add_child(body_shape)
		add_child(body)
	_prompt = Label3D.new()
	_prompt.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	_prompt.no_depth_test = true
	_prompt.render_priority = 6
	_prompt.outline_render_priority = 5
	_prompt.font_size = 44
	_prompt.outline_size = 14
	_prompt.pixel_size = 0.008
	_prompt.modulate = Color(1, 0.85, 0.3)
	_prompt.position.y = prompt_height
	_prompt.text = "[E] Spin  (%d chips)" % bet
	_prompt.visible = false
	add_child(_prompt)
	_light = OmniLight3D.new()
	_light.light_color = Color(1, 0.8, 0.3)
	_light.omni_range = 3.0
	_light.light_energy = 0.0
	_light.position = Vector3(0, 1.4, 0.4)
	add_child(_light)
	body_entered.connect(func(body: Node3D) -> void: if body is Player: _player = body)
	body_exited.connect(func(body: Node3D) -> void: if body == _player: _player = null)


func _process(delta: float) -> void:
	_time += delta
	_prompt.visible = _is_focused()
	if _prompt.visible:
		_prompt.modulate = Color(1, 0.85, 0.3) if GameState.can_afford(bet, 0) else Color(1, 0.45, 0.4)
	if _light.light_energy > 0.0:
		_light.light_energy = move_toward(_light.light_energy, 0.0, delta * 1.5)
		_light.light_color = Color.from_hsv(fmod(_time * 1.5, 1.0), 0.6, 1.0)


func _unhandled_input(event: InputEvent) -> void:
	if not event.is_action_pressed("interact") or not _is_focused():
		return
	get_viewport().set_input_as_handled()
	play()


## Takes the bet and spins. Does nothing while already spinning; says so if the player can't pay.
func play() -> void:
	if _busy or _player == null:
		return
	if not GameState.spend(bet, 0):
		get_tree().call_group("hud", "show_message", "A spin costs %d chips. Earn chips with style!" % bet, 1.8)
		AudioManager.play_sfx("shotgun_reload", -6.0)
		return
	_busy = true
	var player := _player
	player.input_enabled = false
	var ui := _ui()
	var outcome: Array[int] = await ui.spin(bet)
	var win := SlotMachineUI.payout(outcome, bet)
	if win[0] > 0 or win[1] > 0:
		GameState.add_currency(win[0], win[1], &"slots")
		_light.light_energy = 3.0 if win[0] > bet or win[1] > 0 else 1.2
		Effects.float_text(self, global_position + Vector3.UP * 2.0, "+%d" % win[0] if win[1] == 0 else "JACKPOT!", Color(1, 0.85, 0.3), 1.0)
	await ui.show_result(outcome, win[0], win[1])
	if is_instance_valid(player):
		player.input_enabled = true
	_busy = false


func _is_focused() -> bool:
	if _player == null or _busy or not _player.input_enabled or _player.arsenal.focused_pickup != null:
		return false
	var mine := global_position.distance_squared_to(_player.global_position)
	for node in get_tree().get_nodes_in_group("slot_machines"):
		var other := node as SlotMachine
		if other != self and other._player != null and other.global_position.distance_squared_to(_player.global_position) < mine:
			return false
	return true


## The scene's one slot machine screen, made on first use.
func _ui() -> SlotMachineUI:
	var ui := get_tree().get_first_node_in_group("slot_machine_ui") as SlotMachineUI
	if ui == null:
		ui = SlotMachineUI.new()
		ui.add_to_group("slot_machine_ui")
		get_tree().current_scene.add_child(ui)
	return ui
