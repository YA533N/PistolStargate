class_name Gate
extends CSGBox3D
## A locked door in the arena. Closed: visible and solid. Open: hidden and walk-through.

signal opened

## Tick in the Inspector for a gate that should start open.
@export var start_open := false

var is_open := false


func _ready() -> void:
	if start_open:
		_set_open(true)
		
		
func open() -> void:
	if is_open:
		return
	_set_open(true)
	opened.emit()


func close() -> void:
	_set_open(false)


func _set_open(value: bool) -> void:
	is_open = value
	visible = not value
	use_collision = not value
