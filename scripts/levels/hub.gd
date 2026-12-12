extends Node3D
## Level 1, the hub (GDD 14.2): the casino of the Stargate prison. The player wakes up here at the start of a run and
## comes back here after every level. Inside: the bar (the weapon shop, restocked after every level, see Bar), the
## relic stand next to it, playable slot machines and the bouncer at the door. Outside is the prison yard, gritty
## asphalt lit by neon, fire barrels and floodlights: the fenced training yard (the movement course plus a shooting
## range of unkillable dummies to try a newly bought gun on), the red-carpet walkway to the arena portal, a junkyard
## between shipping containers (one stack has a grapple point), breakable crates and Pickle-yo, who sends the player
## to the Proving Grounds.


func _ready() -> void:
	# Chill lounge jazz in the casino; the fights elsewhere swing it up (AudioManager moods).
	AudioManager.set_mood(&"lounge")
	if GameState.wake_up_pending:
		GameState.wake_up_pending = false
		WakeUp.play(self)
