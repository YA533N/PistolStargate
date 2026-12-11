@tool
class_name GlowTrim
extends Node3D
## Glowing strips on a box, with a small light of their own, so a platform, crate or low wall gives off a little
## light instead of relying on a lamp. Put it as a child of a CSGBox3D (it reads the box's size) or set `size`.
## The strips and the light are built when the scene loads and are never saved into it.

enum Style {
	TOP_EDGES, ## A glowing outline round the top face: platforms and walls you climb or hide behind.
	BAND, ## A glowing seam round the sides, near the top: crates.
}

@export var style := Style.TOP_EDGES:
	set(value):
		style = value
		_rebuild()
@export var color := Color(0.3, 0.85, 1.0):
	set(value):
		color = value
		_rebuild()
## The box to trim, centred on this node. Zero means "the parent CSGBox3D's size".
@export var size := Vector3.ZERO:
	set(value):
		size = value
		_rebuild()
## Width of a strip, in metres.
@export var thickness := 0.07:
	set(value):
		thickness = value
		_rebuild()
## For BAND: how high the seam sits, as a fraction of the box's height.
@export_range(0.0, 1.0) var band_height := 0.8:
	set(value):
		band_height = value
		_rebuild()
@export var glow_strength := 3.0:
	set(value):
		glow_strength = value
		_rebuild()
@export var light_energy := 0.8:
	set(value):
		light_energy = value
		_rebuild()
@export var light_range := 4.5:
	set(value):
		light_range = value
		_rebuild()

var _strips: MeshInstance3D
var _light: OmniLight3D


func _ready() -> void:
	_rebuild()


func box_size() -> Vector3:
	if size != Vector3.ZERO:
		return size
	var box := get_parent() as CSGBox3D
	return box.size if box else Vector3.ONE


func _rebuild() -> void:
	if not is_inside_tree():
		return
	if _strips:
		_strips.queue_free()
	if _light:
		_light.queue_free()
	var s := box_size()
	var t := thickness
	var pieces: Array[AABB] = []
	var light_at := Vector3.ZERO
	match style:
		Style.TOP_EDGES:
			var y := s.y * 0.5
			for z in [-s.z * 0.5, s.z * 0.5]:
				pieces.append(AABB(Vector3(-s.x * 0.5 - t * 0.5, y - t * 0.5, z - t * 0.5), Vector3(s.x + t, t, t)))
			for x in [-s.x * 0.5, s.x * 0.5]:
				pieces.append(AABB(Vector3(x - t * 0.5, y - t * 0.5, -s.z * 0.5 + t * 0.5), Vector3(t, t, s.z - t)))
			# Just under the top face: the top stays as it is (no hot spot), the ground round the box lights up.
			light_at = Vector3(0, y - 0.05, 0)
		Style.BAND:
			# Proud of the faces by half a strip, so it never z-fights with the box.
			var y := -s.y * 0.5 + s.y * band_height
			var hx := s.x * 0.5 + t * 0.25
			var hz := s.z * 0.5 + t * 0.25
			for z in [-hz, hz - t * 0.5]:
				pieces.append(AABB(Vector3(-hx, y - t * 0.5, z), Vector3(hx * 2.0, t, t * 0.5)))
			for x in [-hx, hx - t * 0.5]:
				pieces.append(AABB(Vector3(x, y - t * 0.5, -hz), Vector3(t * 0.5, t, hz * 2.0)))
			# Inside the box, like TOP_EDGES: its own faces face away from the light.
			light_at = Vector3(0, y, 0)

	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	for piece in pieces:
		var box := BoxMesh.new()
		box.size = piece.size
		tool.append_from(box, 0, Transform3D(Basis.IDENTITY, piece.get_center()))
	var material := StandardMaterial3D.new()
	material.albedo_color = color.darkened(0.5)
	material.roughness = 0.4
	material.emission_enabled = true
	material.emission = color
	material.emission_energy_multiplier = glow_strength
	_strips = MeshInstance3D.new()
	_strips.name = "Strips"
	_strips.mesh = tool.commit()
	_strips.material_override = material
	_strips.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_strips)

	_light = OmniLight3D.new()
	_light.name = "Light"
	_light.position = light_at
	_light.light_color = color
	_light.light_energy = light_energy
	_light.omni_range = light_range
	_light.light_specular = 0.3
	add_child(_light)
