class_name Patron
extends Node3D
## A casino guest going about their business: loops one animation on the character model under this node (a
## gambler at a slot machine, someone cheering at a table). Not interactive, but solid (a cylinder the player bumps
## into). Put it on an imported character's root.

## Radius of the guest's collision cylinder.
const BODY_RADIUS := 0.3

@export var animation := ""
@export var speed := 1.0
## Seconds into the animation to start at, so neighbours don't move in step. Negative: a random point.
@export var start_time := -1.0


func _ready() -> void:
	PropCollider.build(self, 1.0, BODY_RADIUS)
	var player := find_child("AnimationPlayer") as AnimationPlayer
	if player == null or not player.has_animation(animation):
		push_warning("Patron '%s' has no animation called '%s'." % [name, animation])
		return
	player.get_animation(animation).loop_mode = Animation.LOOP_LINEAR
	player.play(animation, -1.0, speed)
	player.seek(start_time if start_time >= 0.0 else randf() * player.current_animation_length, true)
