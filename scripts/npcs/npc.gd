class_name NPC
extends Node3D
## A character the player can talk to. When the player is inside TalkArea a "[E] Talk" prompt shows;
## pressing interact opens the DialogueBox with this NPC's lines and freezes the player until it closes.
## Level scripts can also drive a conversation with say() and ask() (the Proving Grounds does), and bark() pops a
## line in a speech bubble over the NPC's head without stopping the player (the bartender's shop chatter).
## Expects children: Model (an imported character), TalkArea (Area3D) and Prompt (Label3D).

## Emitted after a player-started conversation closes.
signal conversation_finished

@export var speaker_name := "???"
@export var lines := PackedStringArray()
## Used instead of lines once the Proving Grounds is done. Leave empty to always use lines.
@export var lines_after_tutorial := PackedStringArray()
## Off: no prompt and E does nothing (for NPCs that only talk in scripted scenes).
@export var can_talk := true
## Sends the player to this scene after the conversation, with a teleport flash. Empty: stay here.
@export_file("*.tscn") var send_to_scene := ""
## Animation to loop on the model. Leave empty to use the model's first animation.
@export var idle_animation := ""
## Played (looping) while talking instead of idle_animation. Empty: idle_animation.
@export var talk_animation := ""
## Hold the animation still and only move while talking. Off: loop it all the time.
@export var animate_only_while_talking := true
## Off: the model never moves, not even while talking; it stands in the pose at pose_time.
@export var emote := true
## Seconds into idle_animation for the pose held while the NPC isn't animating.
@export var pose_time := 0.0
## Extra bone turns over the held pose: bone name -> rotation in degrees (in the bone's own axes). Lets a model
## with no calm animation stand relaxed, e.g. its T-pose with the arms turned down.
@export var pose_bone_rotations := {}
## Height of bark() speech bubbles above the NPC's feet.
@export var bark_height := 2.6
## Barked (one at random) when the player walks into the talk area, at most once every greet_cooldown seconds.
@export var greetings := PackedStringArray()
@export var greet_cooldown := 25.0
## Turn toward the player when a conversation starts.
@export var face_player := true

@onready var _model: Node3D = $Model
@onready var _talk_area: Area3D = $TalkArea
@onready var _prompt: Label3D = $Prompt

## The player inside the talk area, or null.
var _player_in_range: Player
## The player currently in a conversation with this NPC, or null.
var _talking_to: Player
var _animation_player: AnimationPlayer
var _bubble: Label3D
var _bubble_tween: Tween
## Engine time (seconds) of the last greeting.
var _last_greet := -1000.0


func _ready() -> void:
	_prompt.visible = false
	_talk_area.body_entered.connect(_on_body_entered)
	_talk_area.body_exited.connect(_on_body_exited)
	_setup_animation()


func _unhandled_input(event: InputEvent) -> void:
	if not can_talk or _player_in_range == null or _talking_to != null or not event.is_action_pressed("talk"):
		return
	var box := _dialogue_box()
	if box == null or box.is_open():
		return
	get_viewport().set_input_as_handled()
	_start_talking(box)


## A line in a speech bubble over the NPC's head for a few seconds. Doesn't open the dialogue box or stop the
## player. A new bark replaces the one showing.
func bark(text: String, duration := 2.5) -> void:
	if _bubble == null:
		_bubble = Label3D.new()
		_bubble.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		_bubble.no_depth_test = true
		_bubble.render_priority = 6
		_bubble.outline_render_priority = 5
		_bubble.font_size = 42
		_bubble.outline_size = 16
		_bubble.pixel_size = 0.008
		_bubble.width = 480.0
		_bubble.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		_bubble.modulate = Color(1, 0.95, 0.75)
		_bubble.outline_modulate = Color(0.12, 0.02, 0.1)
		add_child(_bubble)
	_bubble.position = Vector3.UP * bark_height
	_bubble.text = text
	_bubble.visible = true
	if _bubble_tween:
		_bubble_tween.kill()
	_bubble.scale = Vector3.ONE * 0.6
	_bubble.modulate.a = 1.0
	_bubble_tween = create_tween()
	_bubble_tween.tween_property(_bubble, "scale", Vector3.ONE, 0.18).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	_bubble_tween.tween_interval(duration)
	_bubble_tween.tween_property(_bubble, "modulate:a", 0.0, 0.3)
	_bubble_tween.tween_callback(func() -> void: _bubble.visible = false)
	_play_talk()
	get_tree().create_timer(minf(duration, 2.0)).timeout.connect(_stop_talk)


## Scripted line(s) for cutscenes: animates, faces the player and returns once the box is closed.
func say(text: PackedStringArray) -> void:
	var box := _dialogue_box()
	if box == null:
		return
	_begin_scripted()
	box.start(speaker_name, text)
	await box.finished
	_end_scripted()


## Scripted question. Returns the index of the answer the player picked.
func ask(question: String, options: PackedStringArray) -> int:
	var box := _dialogue_box()
	if box == null:
		return 0
	_begin_scripted()
	box.ask(speaker_name, question, options)
	var answer: int = await box.choice_made
	_end_scripted()
	return answer


func _start_talking(box: DialogueBox) -> void:
	_talking_to = _player_in_range
	_talking_to.input_enabled = false
	_prompt.visible = false
	if face_player:
		_turn_toward(_talking_to.global_position)
	_play_talk()
	box.finished.connect(_on_dialogue_finished, CONNECT_ONE_SHOT)
	var text := lines_after_tutorial if GameState.proving_grounds_done and not lines_after_tutorial.is_empty() else lines
	box.start(speaker_name, text)


func _on_dialogue_finished() -> void:
	var player := _talking_to
	_talking_to = null
	_stop_talk()
	conversation_finished.emit()
	if not send_to_scene.is_empty():
		# The player stays frozen through the teleport.
		Effects.flash(self, player.global_position + Vector3.UP, Color(1, 0.6, 0.2), 2.5, 0.6)
		Transition.change_scene(send_to_scene, Color(1, 0.75, 0.4))
		return
	player.input_enabled = true
	_prompt.visible = _player_in_range != null and can_talk


func _begin_scripted() -> void:
	var player := get_tree().get_first_node_in_group("player") as Player
	if face_player and player:
		_turn_toward(player.global_position)
	_play_talk()


func _end_scripted() -> void:
	_stop_talk()


## Starts the talking animation (talk_animation, or the idle one if it was held still).
func _play_talk() -> void:
	if _animation_player == null or not emote:
		return
	if not talk_animation.is_empty() and _animation_player.has_animation(talk_animation):
		_animation_player.play(talk_animation, 0.25)
	elif animate_only_while_talking:
		_animation_player.play()


## Back to idle: the held pose, or the idle loop.
func _stop_talk() -> void:
	if _animation_player == null or not emote or _talking_to != null:
		return
	if animate_only_while_talking:
		_hold_pose()
	elif not talk_animation.is_empty():
		_animation_player.play(_idle_name(), 0.25)


func _dialogue_box() -> DialogueBox:
	var box := get_tree().get_first_node_in_group("dialogue_box") as DialogueBox
	if box == null:
		push_warning("NPC '%s' has no DialogueBox in the scene to talk through." % speaker_name)
	return box


func _turn_toward(target: Vector3) -> void:
	var offset := target - global_position
	# Imported characters face +Z, so the yaw that points them at the target is atan2(x, z).
	var target_yaw := atan2(offset.x, offset.z)
	var start_yaw := rotation.y
	var tween := create_tween()
	tween.tween_method(func(t: float) -> void: rotation.y = lerp_angle(start_yaw, target_yaw, t), 0.0, 1.0, 0.25)


func _setup_animation() -> void:
	_animation_player = _model.find_child("AnimationPlayer") as AnimationPlayer
	if _animation_player == null:
		return
	var animation := _idle_name()
	if not _animation_player.has_animation(animation):
		push_warning("NPC '%s' has no animation called '%s'." % [speaker_name, animation])
		_animation_player = null
		return
	# Imported clips often don't loop; idle and talk loops should.
	for loop_name in [animation, talk_animation]:
		if _animation_player.has_animation(loop_name):
			_animation_player.get_animation(loop_name).loop_mode = Animation.LOOP_LINEAR
	_animation_player.play(animation)
	if animate_only_while_talking or not emote:
		_hold_pose()


func _idle_name() -> String:
	if idle_animation.is_empty() and _animation_player and not _animation_player.get_animation_list().is_empty():
		return _animation_player.get_animation_list()[0]
	return idle_animation


## Freezes the model at pose_time in the idle animation (a standing pose, not the T-pose).
func _hold_pose() -> void:
	if _animation_player.assigned_animation != _idle_name():
		_animation_player.play(_idle_name())
	_animation_player.seek(pose_time, true)
	_animation_player.pause()
	var skeleton := _model.find_child("Skeleton3D") as Skeleton3D
	if skeleton == null:
		return
	for bone_name in pose_bone_rotations:
		var bone := skeleton.find_bone(bone_name)
		if bone < 0:
			push_warning("NPC '%s' has no bone called '%s'." % [speaker_name, bone_name])
			continue
		var turn: Vector3 = pose_bone_rotations[bone_name] * (PI / 180.0)
		skeleton.set_bone_pose_rotation(bone, skeleton.get_bone_pose_rotation(bone) * Quaternion.from_euler(turn))


func _on_body_entered(body: Node3D) -> void:
	if body is Player:
		_player_in_range = body
		_prompt.visible = _talking_to == null and can_talk
		var now := Time.get_ticks_msec() / 1000.0
		if not greetings.is_empty() and now - _last_greet > greet_cooldown:
			_last_greet = now
			bark(greetings[randi() % greetings.size()])


func _on_body_exited(body: Node3D) -> void:
	if body == _player_in_range:
		_player_in_range = null
		_prompt.visible = false
