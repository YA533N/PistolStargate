extends Node
## Keeps the 3D world free of floating text, except the text the player acts on.
##
## Every other Label3D that hangs in the air facing the camera is never drawn: level and portal titles, movement
## hints, the training dummies' and enemies' names, the boss call-outs ("ARMOR CRACKED!", "777", "DOUBLE OR
## NOTHING!"), pickup pop-ups and the Infinite Pistol's notes. The labels still exist, so the scripts that set their
## text or show and hide them keep working; they get a visibility range of 1 mm, so the camera is always too far away
## to draw them. (Render layer 0 hid them too, but Godot then logs "indexing did not unpair geometries from light"
## errors on every level change.)
##
## Kept:
## - the shop: guns at the bar and relics on Madame Fortuna's stand (ShopItem: price tag, name, perk,
##   "[E] Buy", "SOLD!"),
## - the slot machines (SlotMachine: the "[E]" prompt and the wins they pay out),
## - weapons on the floor (WeaponPickup: the name and "[E] Inspect"),
## - characters (NPC: the "[E] Talk" prompt and speech bubbles, like the bartender's and Madame Fortuna's),
## - damage numbers (Effects.float_text from a Health),
## - the bosses' "!" warning before an attack and the enemy health bar (by name, see KEEP),
## - signs fixed to walls and marquees (their billboard is off, they are level art).
## Set ENABLED to false to bring every label back.

const ENABLED := true

## Labels kept wherever they are: the enemy health bar (block characters, not words) and the bosses' "!" warning
## (the First Descendant's Warning node; the Pit Boss names its sign the same).
const KEEP: Array[StringName] = [&"HealthBarFill", &"Warning"]

## Effects.float_text puts pop-ups from a node that keeps_text() in this group, so they stay.
const KEEP_GROUP := &"kept_world_text"

## A hidden label is drawn only by a camera nearer than this (in metres), which never happens.
const HIDE_RANGE := 0.001


func _ready() -> void:
	if ENABLED:
		get_tree().node_added.connect(_on_node_added)


## The places that keep their floating text: labels under them, and their Effects.float_text pop-ups.
static func keeps_text(source: Node) -> bool:
	return source is ShopItem or source is SlotMachine or source is WeaponPickup or source is NPC or source is Health


func _on_node_added(node: Node) -> void:
	# Deferred: labels made in code often get their billboard and parent just after add_child.
	if node is Label3D:
		_check.call_deferred(node)


## Untyped on purpose: the label may have been freed before this deferred call runs.
func _check(node) -> void:
	if not is_instance_valid(node) or node.name in KEEP or node.is_in_group(KEEP_GROUP):
		return
	var ancestor: Node = node.get_parent()
	while ancestor:
		if keeps_text(ancestor):
			return
		ancestor = ancestor.get_parent()
	var label := node as Label3D
	if label.billboard != BaseMaterial3D.BILLBOARD_DISABLED:
		label.visibility_range_end = HIDE_RANGE
