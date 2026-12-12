class_name RelicData
extends Resource
## One relic: a perk bought with relic currency at the relic shop in the hub, kept for the rest of the run.
## Every relic is a .tres in resources/relics/ and is listed in RelicLibrary. The perk is one or more of the
## multipliers below; GameState.relic_scale() multiplies together those of every relic the player owns.

@export var id := &""
@export var display_name := "Relic"
## What it does, in a few words. Shown on the price tag and when it's bought.
@export var perk := ""
## A joke line for the shop sign.
@export var flavor_text := ""
## Price in relic currency.
@export var price := 2
## Colour of the glow, price tag and pickup flash.
@export var color := Color(0.4, 1, 1)

@export_group("Model")
@export var model: PackedScene
## The Poly Haven props are real-world size (the pocket watch is 8 cm), so they are scaled up for the pedestal.
@export var model_scale := 1.0
@export var model_rotation_degrees := Vector3.ZERO
## Moves the model so it sits centred above the pedestal.
@export var model_offset := Vector3.ZERO

@export_group("Perk")
## Multiplies the dash cooldown. 0.6 = the dash comes back 40% sooner.
@export var dash_cooldown_scale := 1.0
## Multiplies every gun's fire rate (the game has no magazines, so "faster reload" means faster cycling).
@export var fire_rate_scale := 1.0
## Multiplies every gun's maximum ammo (not the Infinite Pistol's).
@export var max_ammo_scale := 1.0
## Multiplies the chips the style meter pays.
@export var style_chips_scale := 1.0


## The model, scaled and turned for display.
func build_model() -> Node3D:
	var holder := Node3D.new()
	holder.name = "Model"
	if model:
		var inst := model.instantiate() as Node3D
		inst.rotation_degrees = model_rotation_degrees
		inst.scale = Vector3.ONE * model_scale
		inst.position = model_offset
		holder.add_child(inst)
	return holder
