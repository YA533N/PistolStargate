class_name WakeUp
extends CanvasLayer
## The start of a new run: the screen is black, then the player's eyes open in a few slow, blurry blinks. The player can't move and the HUD stays hidden until the eyes are
## fully open. The hub plays it once per run (GameState.wake_up_pending).

signal finished

const SHADER := preload("res://shaders/wake_up.gdshader")
## Each step: [open, blur, drowsy, seconds to get there, seconds to hold].
const STEPS := [
	[0.0, 5.0, 1.0, 0.0, 1.0],
	[0.22, 4.5, 1.0, 0.9, 0.35],
	[0.0, 4.5, 1.0, 0.3, 0.6],
	[0.5, 3.0, 0.8, 0.9, 0.3],
	[0.12, 3.0, 0.8, 0.22, 0.12],
	[0.75, 1.5, 0.45, 0.8, 0.25],
	[0.6, 1.5, 0.45, 0.15, 0.0],
	[1.0, 0.0, 0.0, 1.3, 0.0],
]

var _rect: ColorRect
var _material: ShaderMaterial


## Adds the wake-up to the scene and plays it. The screen is black from the very first frame.
static func play(scene: Node) -> WakeUp:
	var wake := WakeUp.new()
	scene.add_child(wake)
	return wake


func _ready() -> void:
	layer = 90
	_material = ShaderMaterial.new()
	_material.shader = SHADER
	_rect = ColorRect.new()
	_rect.material = _material
	_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_rect)
	_rect.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_apply(STEPS[0][0], STEPS[0][1], STEPS[0][2])
	_run()


func _run() -> void:
	var player := get_tree().get_first_node_in_group("player") as Player
	var hud := get_tree().get_first_node_in_group("hud") as CanvasLayer
	if player:
		player.input_enabled = false
	if hud:
		hud.visible = false
	var current: Array = STEPS[0]
	for i in STEPS.size():
		var step: Array = STEPS[i]
		if step[3] > 0.0:
			var from: Array = current
			var tween := create_tween()
			tween.tween_method(func(t: float) -> void:
				_apply(lerpf(from[0], step[0], t), lerpf(from[1], step[1], t), lerpf(from[2], step[2], t)),
				0.0, 1.0, step[3]).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
			await tween.finished
		current = step
		if step[4] > 0.0:
			await get_tree().create_timer(step[4]).timeout
	if player:
		player.input_enabled = true
	if hud:
		hud.visible = true
	finished.emit()
	queue_free()


func _apply(open: float, blur: float, drowsy: float) -> void:
	_material.set_shader_parameter("open", open)
	_material.set_shader_parameter("blur", blur)
	_material.set_shader_parameter("drowsy", drowsy)
