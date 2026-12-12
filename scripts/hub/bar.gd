class_name Bar
extends Node3D
## The hub's bar, which is also the weapon shop. The guns on the counter are ShopItem children of this node; they
## show GameState.bar_stock, which is rolled fresh every time the player comes back to the hub from a level (and
## at the start of a run). A gun that's bought stays sold until the next restock.

const HUB_SCENE := "res://scenes/levels/hub.tscn"

var _spots: Array[ShopItem] = []


func _ready() -> void:
	for node in find_children("*", "Area3D", true, false):
		if node is ShopItem and (node as ShopItem).kind == ShopItem.Kind.WEAPON:
			_spots.append(node)
	# Reloading the hub itself (no level in between) keeps the same stock.
	if GameState.bar_stock.size() != _spots.size() or GameState.came_from() != HUB_SCENE:
		GameState.roll_bar_stock(_spots.size())
	for i in _spots.size():
		var id: StringName = GameState.bar_stock[i] if i < GameState.bar_stock.size() else &""
		var weapon := WeaponLibrary.find(id) if id != &"" else null
		_spots[i].sold = id == &""
		_spots[i].set_weapon(weapon)
		_spots[i].bought.connect(_on_bought.bind(i))


func _on_bought(_item: ShopItem, index: int) -> void:
	if index < GameState.bar_stock.size():
		GameState.bar_stock[index] = &""
