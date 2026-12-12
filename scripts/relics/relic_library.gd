class_name RelicLibrary
## Every relic in the game. To add one, make a RelicData .tres in resources/relics/ and list it in ALL.

const ALL: Array[RelicData] = [
	preload("res://resources/relics/stallion_figurine.tres"),
	preload("res://resources/relics/gamblers_pocket_watch.tres"),
	preload("res://resources/relics/bottomless_ammo_box.tres"),
	preload("res://resources/relics/card_shark.tres"),
]


static func find(id: StringName) -> RelicData:
	for relic in ALL:
		if relic.id == id:
			return relic
	return null
