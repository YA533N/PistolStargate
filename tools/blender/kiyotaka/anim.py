# Step 2 of 2 for the player model: animates the rig from rig.py and exports kiyotaka.glb.
# Every clip is generated from code: the trunk is posed by angles, and the arms and legs by two-bone IK to
# target points, so the feet plant on the ground and the right hand always holds the gun at the player's
# Body/Hand marker (HAND_MARKER below; keep it in step with scenes/player/player.tscn).
# Usage: blender -b <rigged.blend> --python anim.py -- <out_dir> [render: all|none|clip,clip] [export: 0|1]
# Copy <out_dir>/kiyotaka.glb to assets/models/characters/kiyotaka/. "render" saves check images per clip.
# It prints each clip's gun-hand error (should be 0) and how far any limb fell short of its target.
import sys, os, math
import bpy
from mathutils import Vector, Quaternion, Matrix

a = sys.argv[sys.argv.index("--")+1:]
OUT = a[0]
RENDER = a[1] if len(a) > 1 else "all"
EXPORT = (a[2] == "1") if len(a) > 2 else True
FPS = 30

rig = bpy.data.objects["KiyotakaRig"]
REST = {}
for b in rig.data.bones:
    REST[b.name] = dict(head=b.head_local.copy(), tail=b.tail_local.copy(),
                        R=b.matrix_local.to_quaternion(), parent=b.parent.name if b.parent else None)
ORDER = [b.name for b in rig.data.bones]
def length(n): return (REST[n]["tail"] - REST[n]["head"]).length
def V(*c): return Vector(c)

# ---------------------------------------------------------------- rotation helpers (armature space)
def rx(d): return Quaternion((1, 0, 0), math.radians(d))   # +: top tips forward (-Y), toes point down
def ry(d): return Quaternion((0, 1, 0), math.radians(d))
def rz(d): return Quaternion((0, 0, 1), math.radians(d))   # +: turn left
def rot(x=0, y=0, z=0): return rz(z) @ rx(x) @ ry(y)

def frame(d, u):
    d = d.normalized(); u = (u - d * u.dot(d)).normalized()
    return Matrix((d, u, d.cross(u))).transposed()
def aim(rest_d, rest_u, d, u):
    return (frame(d, u) @ frame(rest_d, rest_u).inverted()).to_quaternion()

# ---------------------------------------------------------------- pose: absolute armature-space deltas per bone
class Pose:
    def __init__(self):
        self.D = {}; self.offset = Vector()
    def d(self, n):
        while n is not None and n not in self.D:
            n = REST[n]["parent"]
        return self.D[n] if n is not None else Quaternion()
    def head(self, n):
        p = REST[n]["parent"]
        if p is None:
            return REST[n]["head"] + self.offset
        return self.head(p) + self.d(p) @ (REST[n]["head"] - REST[p]["head"])
    def point(self, n, rest_point):
        return self.head(n) + self.d(n) @ (rest_point - REST[n]["head"])

SHORT = {"clip": None, "max": {}}   # how far each clip's limbs fell short of their IK targets
def ik2(root, target, l1, l2, pole):
    v = target - root
    if SHORT["clip"] and v.length > (l1 + l2) * 0.9995:
        SHORT["max"][SHORT["clip"]] = max(SHORT["max"].get(SHORT["clip"], 0.0), v.length - (l1 + l2) * 0.9995)
    dist = min(max(v.length, abs(l1 - l2) + 1e-4), (l1 + l2) * 0.9995)
    n = v.normalized()
    m = (pole - n * pole.dot(n)).normalized()
    ca = (l1 * l1 + dist * dist - l2 * l2) / (2 * l1 * dist)
    sa = math.sqrt(max(0.0, 1 - ca * ca))
    return root + l1 * (ca * n + sa * m), root + n * dist

def limb(pose, upper, lower, target, pole, rest_pole):
    s = pose.head(upper)
    e, w = ik2(s, target, length(upper), length(lower), pole)
    ru = REST[upper]["tail"] - REST[upper]["head"]
    rl = REST[lower]["tail"] - REST[lower]["head"]
    pose.D[upper] = aim(ru, rest_pole, e - s, pole)
    pose.D[lower] = aim(rl, rest_pole, w - e, pole)
    return e, w

SIGN = {"Left": 1, "Right": -1}
def mx(v, side):   # authoring vectors are written for the left side; mirror x for the right
    return V(v[0] * SIGN[side], v[1], v[2])

# Rest hand frame (left): fingers +X, thumb -Y (forward), back of hand +Z.
def hand_frame_rest(side): return V(SIGN[side], 0, 0), V(0, -1, 0)
def curl_q(side, deg): return ry(deg * SIGN[side])

THUMB_REST = {s: (REST[s + "Thumb"]["tail"] - REST[s + "Thumb"]["head"]).normalized() for s in SIGN}
def set_hand(pose, side, hand_d, curl, thumb=None):
    """thumb: direction in the left hand's rest frame (+X fingers, -Y thumb side, -Z palm), None = by curl."""
    pose.D[side + "Hand"] = hand_d
    c = curl_q(side, curl)
    pose.D[side + "Fingers1"] = hand_d @ c
    pose.D[side + "Fingers2"] = hand_d @ c @ c
    if thumb is None:   # rest thumb for an open hand, tucked across the fingers for a fist
        k = min(max((curl - 20) / 60, 0.0), 1.0)
        thumb = THUMB_REST["Left"].lerp(V(0.55, -0.35, -0.75).normalized(), k)
    pose.D[side + "Thumb"] = hand_d @ THUMB_REST[side].rotation_difference(mx(Vector(thumb).normalized(), side))

def twist_forearm(pose, side, share=0.5):
    """Turn the forearm about its own axis part of the way toward the hand, so the wrist doesn't candy-wrap."""
    la, hd = side + "LowerArm", side + "Hand"
    f = (pose.d(la) @ (REST[la]["tail"] - REST[la]["head"])).normalized()
    a1 = pose.d(la) @ V(0, -1, 0); a2 = pose.d(hd) @ V(0, -1, 0)
    a1 = (a1 - f * a1.dot(f)).normalized(); a2 = (a2 - f * a2.dot(f)).normalized()
    ang = math.atan2(f.dot(a1.cross(a2)), a1.dot(a2))
    pose.D[la] = Quaternion(f, ang * share) @ pose.D[la]

# ---------------------------------------------------------------- the gun hand
# Godot: Body/Hand marker at (0.17, 1.1, -0.30) (x right, -z forward). Blender: right = -X, forward = -Y.
HAND_MARKER = V(-0.17, -0.30, 1.10)
GRIP = HAND_MARKER + V(0, 0, -0.04)          # palm centre sits a little under the gun's middle
GRIP_REST = {"Left": V(0.705, -0.005, 1.335), "Right": V(-0.705, -0.005, 1.335)}
def gun_hand_d(tilt=8):
    # fingers forward (tilted up a little, like a real pistol grip), thumb up, palm facing in (+X)
    d = V(0, -math.cos(math.radians(tilt)), math.sin(math.radians(tilt)))
    u = V(0, math.sin(math.radians(tilt)), math.cos(math.radians(tilt)))
    return aim(*hand_frame_rest("Right"), d, u)

def right_gun_arm(pose, pole=V(-1, 0.35, -0.55), grip=None):
    grip = GRIP if grip is None else grip
    hd = gun_hand_d()
    wrist_rest = REST["RightHand"]["head"]
    wrist = grip - hd @ (GRIP_REST["Right"] - wrist_rest)
    limb(pose, "RightUpperArm", "RightLowerArm", wrist, pole, V(0, 1, 0))
    set_hand(pose, "Right", hd, 78, thumb=V(0.85, -0.25, -0.45))   # thumb along the grip, pointing forward
    twist_forearm(pose, "Right", 0.5)

def free_arm(pose, side, rel, pole, curl=60, hand_bend=None, hand_dir=None, hand_up=None):
    """IK the arm so the wrist sits at shoulder + rel (rel in the chest's frame, written for the left side)."""
    chest_d = pose.d("UpperChest")
    s = pose.head(side + "UpperArm")
    target = s + chest_d @ mx(rel, side)
    limb(pose, side + "UpperArm", side + "LowerArm", target, chest_d @ mx(pole, side), V(0, 1, 0))
    if hand_dir is not None:
        hd = aim(*hand_frame_rest(side), chest_d @ mx(hand_dir, side), chest_d @ mx(hand_up, side))
    else:
        hd = pose.D[side + "LowerArm"] @ curl_q(side, hand_bend or 12)
    set_hand(pose, side, hd, curl)
    twist_forearm(pose, side, 0.5)

BALL_REST = {s: REST[s + "Toes"]["head"] for s in SIGN}
ANKLE_REST = {s: REST[s + "Foot"]["head"] for s in SIGN}
def leg(pose, side, ball, pitch=0.0, yaw=0.0, pole=None, toe=0.0):
    """Place the foot by the ball of the foot (ground contact point) with pitch (+ = toes down) and yaw."""
    yaw_s = yaw * SIGN[side]
    fd = rz(yaw_s) @ rx(pitch)
    ball = mx(ball, side)
    ankle = ball + fd @ (ANKLE_REST[side] - BALL_REST[side])
    if pole is None:
        pole = pose.d("Hips") @ V(0.12 * SIGN[side], -1, 0)
    else:
        pole = mx(pole, side)
    limb(pose, side + "UpperLeg", side + "LowerLeg", ankle, pole, V(0, -1, 0))
    pose.D[side + "Foot"] = fd
    pose.D[side + "Toes"] = fd @ rx(-toe)

def trunk(pose, off=V(0, 0, 0), hips=(0, 0, 0), spine=(0, 0, 0), chest=(0, 0, 0), upper=(0, 0, 0),
          neck=(0, 0, 0), head=(0, 0, 0), shoulders=((0, 0), (0, 0))):
    """Hips absolute, each spine bone relative to its parent; head is absolute (keeps looking ahead)."""
    pose.offset = Vector(off)
    pose.D["Hips"] = rot(*hips)
    pose.D["Spine"] = pose.D["Hips"] @ rot(*spine)
    pose.D["Chest"] = pose.D["Spine"] @ rot(*chest)
    pose.D["UpperChest"] = pose.D["Chest"] @ rot(*upper)
    pose.D["Neck"] = pose.D["UpperChest"] @ rot(*neck)
    pose.D["Head"] = rot(*head)
    for side, (raise_, fwd) in zip(("Left", "Right"), shoulders):   # degrees: shrug up, roll forward
        pose.D[side + "Shoulder"] = pose.D["UpperChest"] @ rz(-fwd * SIGN[side]) @ ry(-raise_ * SIGN[side])

# ---------------------------------------------------------------- clips: t -> Pose
def lerp(a, b, t): return a + (b - a) * t
def sstep(t): t = min(max(t, 0.0), 1.0); return t * t * (3 - 2 * t)
def tcos(p): return math.cos(2 * math.pi * p)
def tsin(p): return math.sin(2 * math.pi * p)

POCKET_REL, POCKET_DIR = V(-0.005, -0.015, -0.455), V(-0.35, -0.12, -1)
def pocket_arm(pose, sway=0.0):
    free_arm(pose, "Left", POCKET_REL + V(0, sway, 0), V(0.6, 1, 0.1), curl=30,
             hand_dir=POCKET_DIR, hand_up=V(0, -1, 0))

def idle(t, T):
    p = t / T
    pose = Pose()
    breath = tsin(p)
    trunk(pose, off=V(-0.012, 0, -0.012 - 0.003 * (1 - tcos(p)) / 2), hips=(0, -2, 2),
          spine=(0, 1, 0), chest=(-0.8 * breath, 1, -1), upper=(-0.6 * breath, 0, -1),
          head=(4 + 1.0 * tsin(p + 0.2), 0.5 * tsin(p * 1), 0.8 * tsin(p + 0.5)),
          shoulders=((0.8 * breath, 0), (0.8 * breath, 0)))
    leg(pose, "Left", V(0.115, -0.075, 0.025), yaw=9)
    leg(pose, "Right", V(0.105, -0.045, 0.025), yaw=7)
    pocket_arm(pose, 0.004 * breath)
    right_gun_arm(pose)
    return pose

def gait(q, stance, stride, lift, m, pitch_toeoff=35, pitch_swing=55, pitch_land=-8):
    """Ball position offset + foot pitch for one leg at phase q (0 = foot strike)."""
    if q < stance:
        s = q / stance
        off = stride * (1 - 2 * s)
        k = sstep((s - 0.65) / 0.35)
        return m * off, 0.0, lerp(0.0, pitch_toeoff, k)
    s = (q - stance) / (1 - stance)
    off = stride * (-1 + 2 * sstep(s))
    h = lift * math.sin(math.pi * s ** 0.7)
    if s < 0.3:
        pitch = lerp(pitch_toeoff, pitch_swing, s / 0.3)
    else:
        pitch = lerp(pitch_swing, pitch_land, sstep((s - 0.3) / 0.7))
    return m * off, h, pitch

def run(direction):
    cfg = {
        "forward":  dict(m=V(0, -1, 0), stride=0.42, lift=0.30, lean=11, bob=0.095, swing=1.0),
        "backward": dict(m=V(0, 1, 0), stride=0.32, lift=0.20, lean=-3, bob=0.08, swing=0.7,
                         pitch=(20, 35, 12)),
        "left":     dict(m=V(1, 0, 0), stride=0.27, lift=0.16, lean=4, bob=0.065, swing=0.5, roll=-6,
                         pitch=(20, 30, 0)),
        "right":    dict(m=V(-1, 0, 0), stride=0.27, lift=0.16, lean=4, bob=0.065, swing=0.5, roll=6,
                         pitch=(20, 30, 0)),
    }[direction]
    def clip(t, T):
        p = t / T
        pose = Pose()
        bob = -cfg["bob"] - 0.022 * math.cos(4 * math.pi * (p - 0.2))
        yaw = -7 * tcos(p) * cfg["swing"]
        roll = cfg.get("roll", 0)
        trunk(pose, off=V(0, 0, bob), hips=(cfg["lean"] * 0.6, roll + 2.5 * tsin(p), yaw),
              spine=(cfg["lean"] * 0.2, 0, -yaw * 0.6), chest=(cfg["lean"] * 0.2, -roll * 0.5, -yaw * 0.6),
              upper=(0, -roll * 0.3, -yaw * 0.2), head=(2, 0, 0))
        pt = cfg.get("pitch", (35, 55, -8))
        for side, ph in (("Left", 0.0), ("Right", 0.5)):
            q = (p + ph) % 1.0
            off, h, pitch = gait(q, 0.42, cfg["stride"], cfg["lift"], cfg["m"], *pt)
            base = V(0.10, -0.06, 0.025)
            ball = base + mx(off, side) + V(0, 0, h)
            leg(pose, side, ball, pitch=pitch, yaw=4)
        sw = (1 - tcos(p)) / 2                    # 0: left arm back (left foot forward), 1: left arm forward
        back, front = V(0.05, 0.20 * cfg["swing"] + 0.03, -0.36), V(-0.03, -0.22 * cfg["swing"], -0.24)
        free_arm(pose, "Left", back.lerp(front, sw), V(0.35, 1, -0.4), curl=75, hand_bend=15)
        right_gun_arm(pose)
        return pose
    return clip

def keyed(keys):
    """keys: [(time, value)], smooth-stepped interpolation of floats/Vectors."""
    def f(t):
        if t <= keys[0][0]: return keys[0][1]
        for (t0, v0), (t1, v1) in zip(keys, keys[1:]):
            if t <= t1:
                k = sstep((t - t0) / (t1 - t0))
                return v0 + (v1 - v0) * k
        return keys[-1][1]
    return f

def jump(t, T):
    pose = Pose()
    k = keyed([(0, 0.0), (0.16, 1.0)])(t)
    trunk(pose, off=V(0, 0, lerp(-0.05, 0.03, k)), hips=(lerp(10, 4, k), 0, -4), spine=(lerp(4, 2, k), 0, 2),
          chest=(0, 0, 2), head=(lerp(-4, 2, k), 0, 0))
    leg(pose, "Left", V(0.10, -0.06, 0.025).lerp(V(0.10, -0.24, 0.40), k), pitch=lerp(40, 25, k), yaw=4)
    leg(pose, "Right", V(0.10, 0.02, 0.025).lerp(V(0.10, 0.10, 0.30), k), pitch=lerp(45, 50, k), yaw=4)
    free_arm(pose, "Left", V(0.05, 0.22, -0.34).lerp(V(0.26, -0.14, 0.10), k), V(0.2, 1, -0.6), curl=lerp(70, 25, k))
    right_gun_arm(pose)
    return pose

def fall(t, T):
    p = t / T
    pose = Pose()
    trunk(pose, off=V(0, -0.02, 0.0), hips=(0, 1.5 * tsin(p), 0), spine=(2, 0, 0), chest=(2, 0, 0),
          head=(1, 0, 0))
    leg(pose, "Left", V(0.11, -0.16 + 0.03 * tsin(p), 0.22 + 0.02 * tcos(p)), pitch=30, yaw=6)
    leg(pose, "Right", V(0.11, 0.08 - 0.03 * tsin(p), 0.15 - 0.02 * tcos(p)), pitch=45, yaw=6)
    free_arm(pose, "Left", V(0.32, -0.04, 0.02 + 0.04 * tsin(p + 0.1)), V(0.1, 1, -0.5), curl=20)
    right_gun_arm(pose)
    return pose

def land(t, T):
    pose = Pose()
    k = keyed([(0, 0.0), (0.06, 1.0), (0.12, 1.0), (T, 0.0)])(t)
    trunk(pose, off=V(-0.006, 0, lerp(-0.012, -0.21, k)), hips=(lerp(0, 14, k), lerp(-1, 0, k), 0),
          spine=(lerp(0, 6, k), 0, 0), chest=(lerp(0, 4, k), 0, 0), head=(lerp(4, -6, k), 0, 0))
    leg(pose, "Left", V(0.115, -0.075, 0.025), yaw=9)
    leg(pose, "Right", V(0.105, -0.045, 0.025), yaw=7)
    free_arm(pose, "Left", POCKET_REL.lerp(V(0.14, -0.20, -0.30), k), V(0.6, 1, 0.1), curl=lerp(30, 50, k),
             hand_dir=POCKET_DIR.lerp(V(0.2, -0.5, -1), k), hand_up=V(0, -1, 0))
    right_gun_arm(pose)
    return pose

def dash(t, T):
    pose = Pose()
    k = keyed([(0, 0.0), (0.05, 1.0), (0.16, 1.0), (T, 0.55)])(t)
    # Lean kept mild: a deep crouch folds the gun arm, and blending a folded arm with the others' extended one
    # pulls the hand off the gun during the crossfade.
    trunk(pose, off=V(0, lerp(0, -0.04, k), lerp(-0.02, -0.09, k)), hips=(lerp(0, 10, k), 0, lerp(0, -6, k)),
          spine=(lerp(0, 3, k), 0, lerp(0, 3, k)), chest=(lerp(0, 2, k), 0, lerp(0, 3, k)),
          head=(lerp(2, -4, k), 0, 0))
    leg(pose, "Left", V(0.11, -0.07, 0.025).lerp(V(0.11, -0.42, 0.025), k), pitch=lerp(0, -5, k), yaw=4)
    leg(pose, "Right", V(0.10, 0.0, 0.025).lerp(V(0.10, 0.50, 0.07), k), pitch=lerp(10, 55, k), yaw=4)
    free_arm(pose, "Left", V(0.03, 0.0, -0.42).lerp(V(0.10, 0.30, -0.30), k), V(0.3, 1, -0.4), curl=70)
    right_gun_arm(pose)
    return pose

def slide(t, T):
    pose = Pose()
    k = keyed([(0, 0.0), (0.12, 1.0)])(t)
    wob = 0.01 * math.sin(t * 40) * k
    trunk(pose, off=V(lerp(0, 0.03, k), lerp(0, -0.10, k), lerp(-0.02, -0.47, k) + wob),
          hips=(lerp(0, -16, k), lerp(0, 8, k), lerp(0, 10, k)), spine=(lerp(0, 4, k), 0, 0),
          chest=(lerp(0, 3, k), 0, lerp(0, -4, k)), upper=(lerp(0, 4, k), 0, lerp(0, -4, k)), head=(lerp(2, 0, k), 0, 0))
    leg(pose, "Left", V(0.11, -0.07, 0.025).lerp(V(0.13, -0.86, 0.07), k), pitch=lerp(0, -30, k), yaw=lerp(4, 10, k),
        pole=None if k < 0.5 else V(0.1, -0.3, 1))
    leg(pose, "Right", V(0.10, 0.0, 0.025).lerp(V(0.22, 0.02, 0.04), k), pitch=lerp(0, 5, k), yaw=lerp(4, 75, k),
        pole=V(0.15, -1, 0) if k < 0.5 else V(1, -0.7, -0.4))
    free_arm(pose, "Left", V(0.03, 0.0, -0.42).lerp(V(0.30, 0.16, -0.30), k), V(0.2, 1, -0.3), curl=lerp(60, 15, k))
    right_gun_arm(pose)
    return pose

def grapple(t, T):
    p = t / T
    pose = Pose()
    sw = tsin(p)
    trunk(pose, off=V(0, -0.03, 0.0), hips=(1 + 2 * sw, 0, 0), spine=(1, 0, 0), chest=(1, 0, 0),
          upper=(0, 0, 0), head=(-3, 0, 0), shoulders=((12, 0), (0, 0)))
    leg(pose, "Left", V(0.07, -0.02 - 0.05 * sw, 0.13), pitch=45, yaw=2, pole=V(0.1, -1, 0))
    leg(pose, "Right", V(0.07, 0.04 - 0.05 * sw, 0.10), pitch=50, yaw=2, pole=V(0.1, -1, 0))
    free_arm(pose, "Left", V(0.04, -0.12, 0.44), V(0.3, 1, 0.2), curl=88,
             hand_dir=V(0, -0.2, 1), hand_up=V(0, -1, -0.1))
    right_gun_arm(pose)
    return pose

CLIPS = [  # name, function, length (s), loops
    ("idle", idle, 2.4, True),
    ("run_forward", run("forward"), 16 / 30, True),
    ("run_backward", run("backward"), 16 / 30, True),
    ("run_left", run("left"), 16 / 30, True),
    ("run_right", run("right"), 16 / 30, True),
    ("jump", jump, 0.4, False),
    ("fall", fall, 0.8, True),
    ("land", land, 0.3, False),
    ("dash", dash, 0.3, False),
    ("slide", slide, 0.6, False),
    ("grapple", grapple, 1.2, True),
]

# ---------------------------------------------------------------- bake to actions
bpy.context.scene.render.fps = FPS
rig.animation_data_create()
for pb in rig.pose.bones:
    pb.rotation_mode = 'QUATERNION'

def bake(name, fn, T, loops):
    act = bpy.data.actions.new(name)
    act.use_fake_user = True
    rig.animation_data.action = act
    n = round(T * FPS)
    prev = {}
    for f in range(n + 1):
        t = f / FPS
        pose = fn(0.0 if (loops and f == n) else t, T)
        for bn in ORDER:
            pb = rig.pose.bones[bn]
            rq = REST[bn]["R"]; par = REST[bn]["parent"]
            dp = pose.d(par) if par else Quaternion()
            q = rq.inverted() @ dp.inverted() @ pose.d(bn) @ rq
            if bn in prev and prev[bn].dot(q) < 0:
                q.negate()
            prev[bn] = q.copy()
            pb.rotation_quaternion = q
            pb.keyframe_insert("rotation_quaternion", frame=f)
            if par is None:
                pb.location = rq.inverted() @ pose.offset
                pb.keyframe_insert("location", frame=f)
            else:
                pb.location = (0, 0, 0)
    act.frame_range = (0, n)
    return act, n

ACTS = {}
for name, fn, T, loops in CLIPS:
    SHORT["clip"] = name
    ACTS[name] = bake(name, fn, T, loops)
SHORT["clip"] = None
print("baked", list(ACTS))
print("IK shortfall (m):", {k: round(v, 3) for k, v in SHORT["max"].items()})

# report hand error against the grip target at every frame of every clip
sc = bpy.context.scene
dg = bpy.context.evaluated_depsgraph_get()
worst = {}
for name, (act, n) in ACTS.items():
    rig.animation_data.action = act
    for f in range(0, n + 1, max(1, n // 6)):
        sc.frame_set(f)
        pb = rig.pose.bones["RightHand"]
        m = rig.matrix_world @ pb.matrix
        rest_m = rig.data.bones["RightHand"].matrix_local
        grip = m @ (rest_m.inverted() @ GRIP_REST["Right"])
        worst[name] = max(worst.get(name, 0), (grip - GRIP).length)
print("grip error (m):", {k: round(v, 4) for k, v in worst.items()})

# ---------------------------------------------------------------- render checks
def render_views(prefix, views, target, ortho, res):
    sc.render.engine = 'BLENDER_WORKBENCH'
    sc.display.shading.light = 'STUDIO'; sc.display.shading.color_type = 'TEXTURE'
    sc.render.resolution_x, sc.render.resolution_y = res
    cam = sc.objects.get("cam")
    if cam is None:
        cd = bpy.data.cameras.new("cam"); cd.type = 'ORTHO'
        cam = bpy.data.objects.new("cam", cd); sc.collection.objects.link(cam); sc.camera = cam
    cam.data.ortho_scale = ortho
    t = Vector(target)
    for vname, d in views.items():
        cam.location = t + Vector(d).normalized() * 10
        cam.rotation_euler = (t - cam.location).to_track_quat('-Z', 'Y').to_euler()
        sc.render.filepath = prefix + vname + ".png"
        bpy.ops.render.render(write_still=True)

if RENDER != "none":
    plane_mesh = bpy.data.meshes.new("ground")
    plane_mesh.from_pydata([(-2, -2, 0), (2, -2, 0), (2, 2, 0), (-2, 2, 0)], [], [(0, 1, 2, 3)])
    ground = bpy.data.objects.new("ground", plane_mesh); sc.collection.objects.link(ground)
    # gun proxy at the Hand marker: barrel forward of it, grip under it
    import bmesh
    gm = bpy.data.meshes.new("gun"); bm = bmesh.new()
    for c, s in ((V(0, -0.12, 0.0), V(0.035, 0.22, 0.05)), (V(0, -0.03, -0.05), V(0.03, 0.04, 0.09))):
        r = bmesh.ops.create_cube(bm, size=1.0)
        for v in r["verts"]:
            v.co = V(v.co.x * s.x, v.co.y * s.y, v.co.z * s.z) + c + HAND_MARKER
    bm.to_mesh(gm); gun = bpy.data.objects.new("gun", gm); sc.collection.objects.link(gun)
    VIEWS = {"front": (0, -1, 0.05), "side": (1, 0, 0.05), "q": (0.75, -0.75, 0.9), "iso": (-0.6, -0.6, 0.55)}
    want = list(ACTS) if RENDER == "all" else RENDER.split(",")
    for name in want:
        act, n = ACTS[name]
        rig.animation_data.action = act
        frames = sorted({0, n // 4, n // 2, (3 * n) // 4, n} if n > 4 else {0, n})
        if name in ("jump", "land", "dash", "slide"):
            frames = sorted({0, n // 3, (2 * n) // 3, n})
        for f in frames:
            sc.frame_set(f)
            render_views(os.path.join(OUT, f"r_{name}_{f:02d}_"), VIEWS, target=(0, 0, 0.9),
                                ortho=2.3, res=(360, 360))
    print("rendered", want)

# ---------------------------------------------------------------- export
rig.animation_data.action = None
for pb in rig.pose.bones:
    pb.rotation_quaternion = (1, 0, 0, 0); pb.location = (0, 0, 0)
for o in list(sc.objects):
    if o.name in ("ground", "gun", "cam"):
        bpy.data.objects.remove(o)
bpy.ops.wm.save_as_mainfile(filepath=os.path.join(OUT, "animated.blend"))
if EXPORT:
    for o in bpy.data.objects:
        o.select_set(o.name in ("KiyotakaRig", "Kiyotaka"))
    bpy.ops.export_scene.gltf(
        filepath=os.path.join(OUT, "kiyotaka.glb"), export_format='GLB', use_selection=True,
        export_image_format='NONE', export_animation_mode='ACTIONS', export_force_sampling=True,
        export_def_bones=False, export_skins=True, export_morph=False, export_yup=True,
        export_apply=False, export_materials='EXPORT')
    print("exported", os.path.join(OUT, "kiyotaka.glb"))
