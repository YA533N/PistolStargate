class_name PlayerModel
extends Node3D
## The player character's model (Kiyotaka Ayanokoji), inside the player's Body. Picks the animation from
## what the Player is doing: idle blended with four run directions (relative to where he aims, so strafing
## and backpedalling look right), plus jump, fall, land, dash, slide and grapple.
## Every clip keeps his right hand on Body/Hand, where the Arsenal puts the gun, so the gun never floats.
## The glTF faces +Z, so player_model.tscn turns it 180 degrees to face the Body's -Z (the aim).
## The clips are made by tools/blender/kiyotaka/ (see docs/ASSETS.md).

## Run clips play this much faster at full move speed, so the feet slide less.
@export var run_speed_scale := 1.35
## Crossfade between states, in seconds.
@export var crossfade := 0.1
## How fast the run direction follows the velocity. Higher is snappier.
@export var direction_sharpness := 12.0

## States, in AnimationNodeTransition input order. "loco" is the idle/run blend space.
const STATES: Array[StringName] = [&"loco", &"jump", &"fall", &"land", &"dash", &"slide", &"grapple"]
const RUNS := [[&"idle", Vector2.ZERO], [&"run_forward", Vector2(0, 1)], [&"run_backward", Vector2(0, -1)],
		[&"run_left", Vector2(-1, 0)], [&"run_right", Vector2(1, 0)]]
## Off the floor for less than this counts as still grounded (steps, slopes).
const AIR_GRACE := 0.08
## A fall longer than this ends with the landing crouch (only when standing still).
const LAND_AFTER_AIR := 0.35
const LAND_TIME := 0.25
## The dash is only 0.12 s; hold its pose a little longer so it reads.
const DASH_MIN_TIME := 0.2

var player: Player
var state: StringName = &"loco"

var _tree: AnimationTree
var _blend := Vector2.ZERO
var _air_time := 0.0
var _land_left := 0.0
var _dash_left := 0.0


func _ready() -> void:
	player = _find_player()
	var anim_player := find_child("AnimationPlayer", true, false) as AnimationPlayer
	if anim_player == null:
		push_error("PlayerModel: the model has no AnimationPlayer")
		return
	_tree = AnimationTree.new()
	_tree.name = "AnimationTree"
	# Next to the AnimationPlayer, so both resolve the clips' track paths from the same root.
	anim_player.get_parent().add_child(_tree)
	_tree.anim_player = _tree.get_path_to(anim_player)
	_tree.tree_root = _build_tree()
	_tree.active = true
	# Evaluate once now so the state machine starts in "loco". A transition request sent before the tree's
	# first update (the player spawns a little above the floor, so the very first frame asks for "fall") left
	# it with no current state at all: no clip plays and he stood in the T-pose for the whole level.
	_tree.advance(0.0)


func _process(delta: float) -> void:
	if player == null or _tree == null:
		return
	_update_locomotion(delta)
	_set_state(_pick_state(delta))


## Run direction and speed, in the Body's frame: x = right, y = forward.
func _update_locomotion(delta: float) -> void:
	var flat := Vector3(player.velocity.x, 0.0, player.velocity.z)
	var local := player.body.global_basis.orthonormalized().inverse() * flat
	var full_speed := maxf(player.move_speed, 0.1)
	var target := Vector2(local.x, -local.z) / full_speed
	target = target.limit_length(1.0)
	if target.length() < 0.06:
		target = Vector2.ZERO
	_blend = _blend.lerp(target, 1.0 - exp(-direction_sharpness * delta))
	_tree.set("parameters/loco/blend_position", _blend)
	_tree.set("parameters/speed/scale", lerpf(1.0, run_speed_scale, clampf(flat.length() / full_speed, 0.0, 1.0)))


func _pick_state(delta: float) -> StringName:
	_dash_left = maxf(_dash_left - delta, 0.0)
	_land_left = maxf(_land_left - delta, 0.0)
	var grounded := player.is_on_floor()
	var was_airborne := _air_time > LAND_AFTER_AIR
	_air_time = 0.0 if grounded else _air_time + delta

	if player.is_grappling():
		return &"grapple"
	if player.is_sliding():
		return &"slide"
	if player.is_dashing():
		if state != &"dash":
			_dash_left = DASH_MIN_TIME
		return &"dash"
	if _dash_left > 0.0:
		return &"dash"
	if not grounded and (_air_time > AIR_GRACE or player.velocity.y > 1.0):
		return &"jump" if player.velocity.y > 0.5 else &"fall"
	if grounded and was_airborne and _blend.length() < 0.3:
		_land_left = LAND_TIME
	if _land_left > 0.0 and _blend.length() < 0.3:
		return &"land"
	_land_left = 0.0
	return &"loco"


func _set_state(new_state: StringName) -> void:
	# Safety net: if the transition ever reports no current state, ask again for the one we want.
	if new_state == state and String(_tree.get("parameters/state/current_state")) != "":
		return
	state = new_state
	_tree.set("parameters/state/transition_request", String(new_state))


func _build_tree() -> AnimationNodeBlendTree:
	var root := AnimationNodeBlendTree.new()

	var loco := AnimationNodeBlendSpace2D.new()
	loco.sync = true  # the run clips share one cycle length, so their feet stay in step while blending
	for run in RUNS:
		loco.add_blend_point(_clip(run[0]), run[1], -1, run[0])
	root.add_node(&"loco", loco, Vector2(0, 0))

	var speed := AnimationNodeTimeScale.new()
	root.add_node(&"speed", speed, Vector2(250, 0))
	root.connect_node(&"speed", 0, &"loco")

	var transition := AnimationNodeTransition.new()
	transition.xfade_time = crossfade
	for state_name in STATES:
		transition.add_input(String(state_name))
	root.add_node(&"state", transition, Vector2(500, 0))
	root.connect_node(&"state", 0, &"speed")
	for i in range(1, STATES.size()):
		root.add_node(STATES[i], _clip(STATES[i]), Vector2(250, 120 * i))
		root.connect_node(&"state", i, STATES[i])

	root.connect_node(&"output", 0, &"state")
	return root


func _clip(clip_name: StringName) -> AnimationNodeAnimation:
	var node := AnimationNodeAnimation.new()
	node.animation = clip_name
	return node


func _find_player() -> Player:
	var node := get_parent()
	while node != null and not node is Player:
		node = node.get_parent()
	return node as Player
