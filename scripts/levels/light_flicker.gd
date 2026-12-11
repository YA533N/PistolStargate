class_name LightFlicker
extends Light3D
## Put on an OmniLight3D or SpotLight3D that belongs to a visible light source, so the light behaves
## like its source: flames flicker, neon buzzes, slot machines pulse and cycle colours.
## The light_energy set in the editor is the brightest it gets; the effects only dim it.

enum Mode { STEADY, FLAME, NEON, PULSE, CYCLE }

@export var mode := Mode.FLAME
## How far the energy can dip below the editor value, as a fraction (FLAME, NEON, PULSE).
@export_range(0.0, 1.0) var amount := 0.2
## Cycles per second for PULSE and CYCLE; for FLAME, higher is more restless.
@export var speed := 1.0
## CYCLE fades through these colours in order and back to the first.
@export var colors := PackedColorArray()

var _base_energy := 0.0
var _time := 0.0
## NEON: seconds left in the current dip.
var _dip := 0.0
var _noise := FastNoiseLite.new()


func _ready() -> void:
	_base_energy = light_energy
	# A random start, so lights of the same kind don't flicker in step.
	_time = randf() * 100.0
	_noise.seed = randi()
	_noise.frequency = 1.0
	set_process(mode != Mode.STEADY)


func _process(delta: float) -> void:
	_time += delta * speed
	match mode:
		Mode.FLAME:
			# Two octaves: a slow sway and a fast flutter.
			var n := 0.65 * _noise.get_noise_1d(_time * 2.0) + 0.35 * _noise.get_noise_1d(_time * 9.0 + 50.0)
			light_energy = _base_energy * (1.0 - amount * clampf(0.5 + n, 0.0, 1.0))
		Mode.NEON:
			if _dip > 0.0:
				_dip -= delta
				light_energy = _base_energy * (1.0 - amount)
			else:
				light_energy = _base_energy
				# About once every four seconds the tube stutters.
				if randf() < delta * 0.25:
					_dip = randf_range(0.04, 0.16)
		Mode.PULSE:
			light_energy = _base_energy * (1.0 - amount * (0.5 - 0.5 * cos(_time * TAU)))
		Mode.CYCLE:
			if colors.size() > 1:
				var f := fposmod(_time, float(colors.size()))
				var i := int(f)
				light_color = colors[i].lerp(colors[(i + 1) % colors.size()], smoothstep(0.0, 1.0, f - i))
