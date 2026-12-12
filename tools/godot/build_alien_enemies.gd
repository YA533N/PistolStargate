extends SceneTree
## Builds the animations and materials of the three alien enemies (Scout, Gunner, Brute: EnemyTypes).
## The Alien Pack models come rigged (a 71-bone Character Creator / UE-style skeleton, skinned) but with no
## animations and cartoon textures. This writes, per enemy:
##   assets/models/enemies/aliens/<kind>_animations.res  AnimationLibrary: idle, walk, run, attack, hit, death
##   assets/materials/enemies/<kind>.tres                the re-skin from tools/textures/alien_skins.py
## Every clip is generated from code. A pose says, per bone, how far to turn it in the skeleton's own space
## (Y up, +Z forward, +X the alien's left), relative to how its parent already moved; that is turned into the
## bone's local pose against its rest pose, so the same pose works on all three bodies.
## Usage: godot --headless --path . -s tools/godot/build_alien_enemies.gd

const MODEL_DIR := "res://scripts/enemies/AlienModels/Alien_Pack/Model/"
const TEXTURES := "res://assets/textures/enemies/aliens/"
const OUT_ANIM := "res://assets/models/enemies/aliens/"
const OUT_MAT := "res://assets/materials/enemies/"
const FPS := 30.0
## kind: pack model, attack style, neon glow strength
const KINDS := {
	"scout": {"model": 2, "attack": "swipe", "glow": 0.7},
	"gunner": {"model": 3, "attack": "spit", "glow": 2.0},
	"brute": {"model": 4, "attack": "slam", "glow": 1.4},
}

var _skeleton: Skeleton3D
var _height := 1.0


func _initialize() -> void:
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(OUT_ANIM))
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(OUT_MAT))
	for kind in KINDS:
		var spec: Dictionary = KINDS[kind]
		var model: Node3D = load(MODEL_DIR + "Alien%d_Mesh.fbx" % spec.model).instantiate()
		_skeleton = model.find_children("*", "Skeleton3D", true, false)[0]
		_height = _skeleton.get_bone_global_rest(_skeleton.find_bone("head")).origin.y
		var library := AnimationLibrary.new()
		library.add_animation(&"idle", _clip(_idle, 2.4, true))
		library.add_animation(&"walk", _clip(_walk, 1.0, true))
		library.add_animation(&"run", _clip(_run, 0.62, true))
		match spec.attack:
			"swipe": library.add_animation(&"attack", _clip(_swipe, 0.8, false))
			"spit": library.add_animation(&"attack", _clip(_spit, 0.75, false))
			"slam": library.add_animation(&"attack", _clip(_slam, 1.25, false))
		library.add_animation(&"hit", _clip(_hit, 0.4, false))
		library.add_animation(&"death", _clip(_death, 1.3, false))
		_check(ResourceSaver.save(library, OUT_ANIM + kind + "_animations.res"), kind + " animations")
		_check(ResourceSaver.save(_material(kind, spec.glow), OUT_MAT + kind + ".tres"), kind + " material")
		model.free()
	quit()


func _check(err: Error, what: String) -> void:
	print(("saved " if err == OK else "FAILED (%d) " % err) + what)


func _material(kind: String, glow: float) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.resource_name = kind + "_skin"
	m.albedo_texture = load(TEXTURES + kind + "_albedo.png")
	m.normal_enabled = true
	m.normal_texture = load(TEXTURES + kind + "_normal.png")
	m.normal_scale = 1.2
	m.roughness_texture = load(TEXTURES + kind + "_roughness.png")
	m.roughness_texture_channel = BaseMaterial3D.TEXTURE_CHANNEL_GRAYSCALE
	m.metallic = 0.0
	m.metallic_specular = 0.45
	m.emission_enabled = true
	m.emission_texture = load(TEXTURES + kind + "_emission.png")
	m.emission = Color.WHITE
	# Multiply, not the default add: added to white the glow map would light the whole body.
	m.emission_operator = BaseMaterial3D.EMISSION_OP_MULTIPLY
	m.emission_energy_multiplier = glow
	# Rim light so the dark skin still separates from the dark floors (same idea as the hub characters).
	m.rim_enabled = true
	m.rim = 0.35
	m.rim_tint = 0.6
	return m


# ---------------------------------------------------------------- clip baking
## fn(t, length) returns {bone: Vector3 degrees (x, y, z)} plus optional "lift": metres to raise the body,
## as a fraction of the alien's head height so it scales with each body.
func _clip(fn: Callable, length: float, loop: bool) -> Animation:
	var anim := Animation.new()
	anim.length = length
	anim.loop_mode = Animation.LOOP_LINEAR if loop else Animation.LOOP_NONE
	var frames := int(round(length * FPS))
	var tracks := {}
	var lift_track := -1
	for f in frames + 1:
		# Every clip's waves repeat over its length, so a looping clip's last key matches its first.
		var t := minf(f / FPS, length)
		var pose: Dictionary = fn.call(t, length)
		for bone in pose:
			if bone == "lift":
				if lift_track < 0:
					lift_track = anim.add_track(Animation.TYPE_POSITION_3D)
					anim.track_set_path(lift_track, "Skeleton3D:pelvis")
				anim.position_track_insert_key(lift_track, t, _pelvis_position(pose[bone]))
				continue
			if not tracks.has(bone):
				var track := anim.add_track(Animation.TYPE_ROTATION_3D)
				anim.track_set_path(track, "Skeleton3D:" + bone)
				tracks[bone] = track
			anim.rotation_track_insert_key(tracks[bone], t, _local_rotation(bone, pose[bone]))
	return anim


## The bone's local pose rotation that turns it by `degrees` (skeleton space, relative to its parent's motion).
func _local_rotation(bone: String, degrees: Vector3) -> Quaternion:
	var i := _skeleton.find_bone(bone)
	assert(i >= 0, "no bone " + bone)
	var turn := Quaternion.from_euler(Vector3(deg_to_rad(degrees.x), deg_to_rad(degrees.y), deg_to_rad(degrees.z)))
	var global_rest := _skeleton.get_bone_global_rest(i).basis.orthonormalized().get_rotation_quaternion()
	var local_rest := _skeleton.get_bone_rest(i).basis.orthonormalized().get_rotation_quaternion()
	return (local_rest * (global_rest.inverse() * turn * global_rest)).normalized()


func _pelvis_position(lift: float) -> Vector3:
	var i := _skeleton.find_bone("pelvis")
	var parent_rest := _skeleton.get_bone_global_rest(_skeleton.get_bone_parent(i)).basis.orthonormalized()
	return _skeleton.get_bone_rest(i).origin + parent_rest.inverse() * Vector3(0, lift * _height, 0)


# ---------------------------------------------------------------- helpers
static func wave(t: float, period: float, offset := 0.0) -> float:
	return sin(TAU * (t / period + offset))


## Smooth 0 -> 1 between a and b.
static func ramp(t: float, a: float, b: float) -> float:
	return smoothstep(a, b, t)


## Arms hang a little out from the A-pose and slightly bent; side 1 = left, -1 = right.
static func arm(pose: Dictionary, side: String, swing: float, out: float, elbow: float, twist := 0.0) -> void:
	var s := 1.0 if side == "l" else -1.0
	pose["upperarm_" + side] = Vector3(-swing, twist * s, out * s)
	pose["lowerarm_" + side] = Vector3(-elbow, 0, 0)


## Leg: hip swing (+ forward), knee bend, and the foot pitched to stay roughly level.
static func leg(pose: Dictionary, side: String, hip: float, knee: float, toe := 0.0) -> void:
	pose["thigh_" + side] = Vector3(-hip, 0, 0)
	pose["calf_" + side] = Vector3(knee, 0, 0)
	pose["foot_" + side] = Vector3(hip - knee - toe, 0, 0) * 0.7


# ---------------------------------------------------------------- clips
func _idle(t: float, length: float) -> Dictionary:
	var breathe := wave(t, length)
	var p := {
		"spine_01": Vector3(3 + 1.5 * breathe, 0, 0), "spine_02": Vector3(1.0 * breathe, 0, 0),
		"spine_03": Vector3(2 + 1.5 * breathe, 0, 0), "neck_01": Vector3(-2, 0, 0),
		"head": Vector3(-3 - 2 * breathe, 12 * wave(t, length, 0.1), 0), "lift": -0.006 * (1 + breathe),
	}
	arm(p, "l", 4 + 3 * breathe, -8, 18 + 4 * breathe)
	arm(p, "r", 4 + 3 * wave(t, length, 0.15), -8, 18 + 4 * wave(t, length, 0.15))
	leg(p, "l", 3, 6)
	leg(p, "r", 3, 6)
	return p


func _walk(t: float, length: float) -> Dictionary:
	var s := wave(t, length)            # left leg forward at s = 1
	var c := wave(t, length, 0.25)      # > 0 while the left leg swings forward
	var p := {
		"pelvis": Vector3(0, 6 * s, 0), "spine_01": Vector3(6, -4 * s, 0), "spine_03": Vector3(3, -4 * s, 0),
		"head": Vector3(-6, 0, 0), "lift": -0.012 + 0.018 * absf(wave(t, length * 2.0, 0.25)),
	}
	leg(p, "l", 26 * s, 10 + 38 * maxf(c, 0.0))
	leg(p, "r", -26 * s, 10 + 38 * maxf(-c, 0.0))
	arm(p, "l", -24 * s, -6, 24 - 10 * s)
	arm(p, "r", 24 * s, -6, 24 + 10 * s)
	return p


func _run(t: float, length: float) -> Dictionary:
	var s := wave(t, length)
	var c := wave(t, length, 0.25)
	var p := {
		"pelvis": Vector3(0, 9 * s, 0), "spine_01": Vector3(14, -7 * s, 0), "spine_03": Vector3(5, -7 * s, 0),
		"neck_01": Vector3(-8, 0, 0), "head": Vector3(-8, 0, 0), "lift": -0.03 + 0.05 * absf(wave(t, length * 2.0, 0.25)),
	}
	leg(p, "l", 42 * s, 18 + 75 * maxf(c, 0.0))
	leg(p, "r", -42 * s, 18 + 75 * maxf(-c, 0.0))
	arm(p, "l", -45 * s, -4, 75)
	arm(p, "r", 45 * s, -4, 75)
	return p


## Scout: a fast clawing swipe with the right arm, the body twisting into it.
func _swipe(t: float, _length: float) -> Dictionary:
	var wind := ramp(t, 0.0, 0.28) * (1.0 - ramp(t, 0.3, 0.42))
	var strike := ramp(t, 0.3, 0.42) * (1.0 - ramp(t, 0.5, 0.8))
	var p := {
		"spine_01": Vector3(8 + 10 * strike, 25 * wind - 30 * strike, 0), "spine_03": Vector3(4, 10 * wind - 15 * strike, 0),
		"head": Vector3(-8, -20 * wind + 25 * strike, 0), "lift": -0.03 * (wind + strike),
	}
	arm(p, "r", -40 * wind + 95 * strike, 35 * wind + 10 * strike, 70 * wind + 15 * strike, -40 * strike)
	arm(p, "l", 20 * wind - 25 * strike, -10, 30)
	leg(p, "l", 18 * strike, 25 * (wind + strike))
	leg(p, "r", -12 * strike, 20 * (wind + strike))
	return p


## Gunner: rears back, then snaps its head forward to spit a bolt from the eye (Archetype fires at ~0.3 s).
func _spit(t: float, _length: float) -> Dictionary:
	var rear := ramp(t, 0.0, 0.22) * (1.0 - ramp(t, 0.24, 0.32))
	var snap := ramp(t, 0.24, 0.32) * (1.0 - ramp(t, 0.42, 0.75))
	var p := {
		"spine_01": Vector3(-10 * rear + 12 * snap, 0, 0), "spine_03": Vector3(-8 * rear + 8 * snap, 0, 0),
		"neck_01": Vector3(-12 * rear + 14 * snap, 0, 0), "head": Vector3(-14 * rear + 16 * snap, 0, 0),
		"lift": 0.01 * rear - 0.02 * snap,
	}
	arm(p, "l", -15 * rear + 10 * snap, 25 * rear, 30 + 30 * rear)
	arm(p, "r", -15 * rear + 10 * snap, 25 * rear, 30 + 30 * rear)
	leg(p, "l", 6 * snap, 10 + 15 * snap)
	leg(p, "r", -4 * snap, 10 + 15 * snap)
	return p


## Brute: both arms up over the head, then a ground-shaking slam (Archetype deals the hit at ~0.6 s).
func _slam(t: float, _length: float) -> Dictionary:
	var lift := ramp(t, 0.0, 0.45) * (1.0 - ramp(t, 0.5, 0.62))
	var slam := ramp(t, 0.5, 0.62) * (1.0 - ramp(t, 0.85, 1.25))
	var p := {
		"spine_01": Vector3(-12 * lift + 28 * slam, 0, 0), "spine_03": Vector3(-6 * lift + 10 * slam, 0, 0),
		"head": Vector3(-10 * lift - 10 * slam, 0, 0), "lift": 0.02 * lift - 0.07 * slam,
	}
	arm(p, "l", 150 * lift + 70 * slam, 10 * lift, 25 + 20 * lift)
	arm(p, "r", 150 * lift + 70 * slam, 10 * lift, 25 + 20 * lift)
	leg(p, "l", 10 * slam, 10 + 40 * slam)
	leg(p, "r", 10 * slam, 10 + 40 * slam)
	return p


func _hit(t: float, _length: float) -> Dictionary:
	var k := ramp(t, 0.0, 0.08) * (1.0 - ramp(t, 0.12, 0.4))
	var p := {
		"spine_01": Vector3(-14 * k, 6 * k, 0), "spine_03": Vector3(-8 * k, 0, 0), "head": Vector3(-18 * k, -10 * k, 6 * k),
		"lift": -0.01 * k,
	}
	arm(p, "l", -20 * k, 25 * k, 30)
	arm(p, "r", -20 * k, 25 * k, 30)
	leg(p, "l", 0, 10 + 15 * k)
	leg(p, "r", 0, 10 + 15 * k)
	return p


## Knees buckle, then the body topples backwards onto the floor and the arms flop out.
func _death(t: float, _length: float) -> Dictionary:
	var buckle := ramp(t, 0.0, 0.3)
	var fall := pow(clampf((t - 0.2) / 0.6, 0.0, 1.0), 2.0)       # accelerates like falling
	var bounce := sin(clampf((t - 0.8) / 0.25, 0.0, 1.0) * PI) * 6.0
	var p := {
		"root": Vector3(-84 * fall + bounce, 0, 0),
		"spine_01": Vector3(10 * buckle - 15 * fall, 0, 0), "head": Vector3(-25 * fall, 15 * fall, 0),
		"lift": -0.08 * buckle * (1.0 - fall),
	}
	arm(p, "l", 30 * buckle - 50 * fall, 40 * fall, 40 - 20 * fall)
	arm(p, "r", 30 * buckle - 40 * fall, 55 * fall, 40 - 25 * fall)
	leg(p, "l", 30 * buckle - 20 * fall, 50 * buckle - 30 * fall)
	leg(p, "r", 15 * buckle - 10 * fall, 35 * buckle - 25 * fall)
	return p
