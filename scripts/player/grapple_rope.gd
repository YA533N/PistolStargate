class_name GrappleRope
extends Node3D
## The grappling hook's line, so you can see where the grapple goes. Added to the player by Player._ready().
## - While grappling: a textured rope from Kiyotaka's raised left hand to the grapple point. It shoots out when
##   the grapple starts, wobbles for a moment, sags when you swing closer than its length and goes taut when you
##   pull on it, and snaps back to the hand when you let go.
## - While not grappling: a faint dashed red line to the grapple point a grapple would catch right now (the one
##   nearest the cursor, within range), so you know where the line will go before you throw it.
## The rope is a tube rebuilt every frame along a curve. Texture: ambientCG Rope 001 (CC0, see ASSETS.md), whose
## twisted strands wrap around the tube.

const COLOR_MAP := preload("res://assets/textures/rope_001/Rope001_Color.jpg")
const NORMAL_MAP := preload("res://assets/textures/rope_001/Rope001_NormalGL.jpg")

const RADIUS := 0.055
const SIDES := 6
const SEGMENTS := 24
## Rope length per repeat of the texture. The texture is twice as wide as it is tall, and its width wraps once
## around the rope, so one repeat covers half the rope's circumference.
const TEXTURE_LENGTH := PI * RADIUS
## Seconds for the rope to reach the grapple point, and to snap back to the hand on release.
const THROW_TIME := 0.12
const RETRACT_TIME := 0.1
## Sideways wobble just after the throw (metres), how fast it dies out (per second) and how fast it shakes.
const WOBBLE := 0.35
const WOBBLE_DECAY := 7.0
const WOBBLE_SPEED := 38.0
## Strength of the rope's own faint glow (its texture as emission).
const ROPE_GLOW := 0.1
## Deepest sag of a slack rope, in metres.
const MAX_SAG := 1.6

const PREVIEW_RADIUS := 0.03
const PREVIEW_COLOR := Color(1, 0.3, 0.2, 0.5)
## Dash and gap length of the preview line, in metres.
const DASH := 0.35

## Where the rope starts if the model has no LeftHand bone: this high above the player's feet.
const FALLBACK_HAND_HEIGHT := 1.5

var _player: Player
var _skeleton: Skeleton3D
var _hand_bone := -1
var _rope: MeshInstance3D
var _rope_mesh := ImmediateMesh.new()
var _preview: MeshInstance3D
var _preview_mesh := ImmediateMesh.new()
var _rope_material: StandardMaterial3D
var _preview_material: StandardMaterial3D

## The grapple point the rope is on (kept after release while it snaps back).
var _anchor := Vector3.ZERO
var _attached := false
## Seconds since the throw; and how far out the rope reaches (0 at the hand, 1 at the anchor).
var _age := 0.0
var _reach := 0.0
var _time := 0.0


func _ready() -> void:
	_player = get_parent() as Player
	top_level = true
	global_transform = Transform3D.IDENTITY

	_rope_material = StandardMaterial3D.new()
	_rope_material.albedo_texture = COLOR_MAP
	_rope_material.normal_enabled = true
	_rope_material.normal_texture = NORMAL_MAP
	_rope_material.roughness = 0.85
	# A faint glow of its own, so the rope reads against the dark levels from the game's camera distance.
	_rope_material.emission_enabled = true
	_rope_material.emission_texture = COLOR_MAP
	_rope_material.emission = Color.WHITE
	_rope_material.emission_energy_multiplier = ROPE_GLOW
	_rope_material.texture_repeat = true
	_rope = MeshInstance3D.new()
	_rope.mesh = _rope_mesh
	_rope.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_rope)

	_preview_material = StandardMaterial3D.new()
	_preview_material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_preview_material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_preview_material.albedo_color = PREVIEW_COLOR
	_preview = MeshInstance3D.new()
	_preview.mesh = _preview_mesh
	_preview.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_preview)


func _process(delta: float) -> void:
	if _player == null:
		return
	_time += delta
	var target := _player.grapple_target()
	if target and not _attached:
		_attached = true
		_age = 0.0
		_reach = 0.0
	elif target == null and _attached:
		_attached = false
	if target:
		_anchor = target.global_position
		_age += delta
		_reach = minf(_reach + delta / THROW_TIME, 1.0)
	else:
		_reach = maxf(_reach - delta / RETRACT_TIME, 0.0)

	var hand := hand_position()
	_rope_mesh.clear_surfaces()
	if _reach > 0.0:
		_build_rope(hand)

	_preview_mesh.clear_surfaces()
	if target == null and _reach <= 0.0 and _player.input_enabled:
		var candidate := _player.grapple_candidate()
		if candidate:
			_build_preview(hand, candidate.global_position)


## Kiyotaka's left hand (raised to hold the rope in the grapple pose), in world space.
func hand_position() -> Vector3:
	if _skeleton == null:
		var found := _player.body.find_children("*", "Skeleton3D", true, false)
		if not found.is_empty():
			_skeleton = found[0]
			_hand_bone = _skeleton.find_bone("LeftHand")
	if _skeleton and _hand_bone >= 0:
		return _skeleton.global_transform * _skeleton.get_bone_global_pose(_hand_bone).origin
	return _player.global_position + Vector3.UP * FALLBACK_HAND_HEIGHT


## Is the rope (or its retracting end) out right now? For tests.
func rope_visible() -> bool:
	return _reach > 0.0


func preview_visible() -> bool:
	return _preview_mesh.get_surface_count() > 0


func _build_rope(hand: Vector3) -> void:
	var tip := hand.lerp(_anchor, _ease_out(_reach))
	var span := tip - hand
	var length := span.length()
	if length < 0.01:
		return
	var direction := span / length
	var side := direction.cross(Vector3.UP)
	side = side.normalized() if side.length() > 0.01 else Vector3.RIGHT

	# A slack rope (we're closer to the anchor than the rope is long) sags under its own weight.
	var slack := maxf(_player.rope_length() - _player.global_position.distance_to(_anchor), 0.0) if _attached else 0.0
	var sag := minf(sqrt(slack * length) * 0.5, MAX_SAG)
	var wobble := WOBBLE * exp(-_age * WOBBLE_DECAY) if _attached else 0.0

	var points := PackedVector3Array()
	for i in SEGMENTS + 1:
		var t := float(i) / SEGMENTS
		var bow := 4.0 * t * (1.0 - t)
		var point := hand + span * t
		point += Vector3.DOWN * sag * bow
		point += side * wobble * bow * sin(t * TAU * 1.5 - _age * WOBBLE_SPEED)
		points.append(point)
	_tube(_rope_mesh, _rope_material, points, RADIUS, 0.0)


## Dashes from the hand to the point, drifting slowly towards the point.
func _build_preview(hand: Vector3, point: Vector3) -> void:
	var span := point - hand
	var length := span.length()
	if length < 0.1:
		return
	var direction := span / length
	_preview_material.albedo_color.a = PREVIEW_COLOR.a * (0.75 + 0.25 * sin(_time * 5.0))
	_preview_mesh.surface_begin(Mesh.PRIMITIVE_TRIANGLES, _preview_material)
	var offset := fmod(_time * 0.6, DASH * 2.0)
	var start := offset - DASH * 2.0
	while start < length:
		var a := maxf(start, 0.0)
		var b := minf(start + DASH, length)
		if b > a:
			_tube_segment(_preview_mesh, hand + direction * a, hand + direction * b, PREVIEW_RADIUS)
		start += DASH * 2.0
	_preview_mesh.surface_end()


## A closed tube of SIDES sides along points, with the texture's U around it and V along it.
func _tube(mesh: ImmediateMesh, material: Material, points: PackedVector3Array, radius: float, v_start: float) -> void:
	var rings: Array[PackedVector3Array] = []
	var normals: Array[PackedVector3Array] = []
	var tangents: Array[PackedVector3Array] = []
	var vs := PackedFloat32Array()
	var v := v_start
	for i in points.size():
		var forward := (points[mini(i + 1, points.size() - 1)] - points[maxi(i - 1, 0)]).normalized()
		var across := forward.cross(Vector3.UP)
		across = across.normalized() if across.length() > 0.01 else Vector3.RIGHT
		var up := across.cross(forward).normalized()
		if i > 0:
			v += points[i].distance_to(points[i - 1]) / TEXTURE_LENGTH
		vs.append(v)
		var ring := PackedVector3Array()
		var ring_normals := PackedVector3Array()
		var ring_tangents := PackedVector3Array()
		for k in SIDES + 1:
			var angle := TAU * k / SIDES
			var normal := across * cos(angle) + up * sin(angle)
			ring.append(points[i] + normal * radius)
			ring_normals.append(normal)
			ring_tangents.append(-across * sin(angle) + up * cos(angle))
		rings.append(ring)
		normals.append(ring_normals)
		tangents.append(ring_tangents)

	mesh.surface_begin(Mesh.PRIMITIVE_TRIANGLES, material)
	for i in points.size() - 1:
		for k in SIDES:
			var corners := [[i, k], [i + 1, k], [i + 1, k + 1], [i, k], [i + 1, k + 1], [i, k + 1]]
			for corner in corners:
				var r: int = corner[0]
				var s: int = corner[1]
				mesh.surface_set_normal(normals[r][s])
				mesh.surface_set_tangent(Plane(tangents[r][s], 1.0))
				mesh.surface_set_uv(Vector2(float(s) / SIDES, vs[r]))
				mesh.surface_add_vertex(rings[r][s])
	mesh.surface_end()


## One straight piece of tube, added to a surface that's already begun (no texture, for the preview).
func _tube_segment(mesh: ImmediateMesh, a: Vector3, b: Vector3, radius: float) -> void:
	var forward := (b - a).normalized()
	var across := forward.cross(Vector3.UP)
	across = across.normalized() if across.length() > 0.01 else Vector3.RIGHT
	var up := across.cross(forward).normalized()
	for k in SIDES:
		var n0 := across * cos(TAU * k / SIDES) + up * sin(TAU * k / SIDES)
		var n1 := across * cos(TAU * (k + 1) / SIDES) + up * sin(TAU * (k + 1) / SIDES)
		for p in [a + n0 * radius, b + n0 * radius, b + n1 * radius, a + n0 * radius, b + n1 * radius, a + n1 * radius]:
			mesh.surface_add_vertex(p)


static func _ease_out(t: float) -> float:
	return 1.0 - (1.0 - t) * (1.0 - t)
