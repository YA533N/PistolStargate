class_name TrainingDummy
extends Enemy
## A target for trying weapons out (spawned from the cheat menu). It never moves, shows damage numbers,
## and heals back to full reset_delay seconds after the last hit. It counts as a normal enemy, so the
## Infinite Pistol one-shots it and it counts toward the pistol's recharge when killed.
## The hub's shooting range sets unkillable: it shows every hit but never dies, so it drops no loot and
## can't charge the Infinite Pistol (no free jackpots or ammo between runs).

@export var reset_delay := 3.0
@export var unkillable := false

var _since_hit := 0.0


func _ready() -> void:
	gore = "none"  # a sandbag doesn't bleed
	super()
	if unkillable:
		health.min_health = 1
	health.damaged.connect(func(_amount: int, _kind: Health.Kind) -> void: _since_hit = 0.0)


func _physics_process(delta: float) -> void:
	apply_gravity(delta)
	move_and_slide()
	_since_hit += delta
	if _since_hit > reset_delay and health.current < health.max_health:
		health.reset()
