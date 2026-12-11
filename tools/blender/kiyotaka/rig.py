# Step 1 of 2 for the player model: builds the Kiyotaka rig from the downloaded FBX (see docs/ASSETS.md).
# Scales him to 1.8 m, joins the meshes, adds a humanoid armature (Godot SkeletonProfileHumanoid names, plus
# one bone per finger group and a thumb) and paints skin weights by rule, per source mesh.
# Usage: blender -b --python rig.py -- <model.fbx> <textures_dir> <out.blend>
# Then run anim.py on the .blend it saves.
import sys, os
import bpy, math
from mathutils import Vector, Matrix


def load_model(fbx, tex_dir):
    bpy.ops.wm.read_factory_settings(use_empty=True)
    bpy.ops.import_scene.fbx(filepath=fbx)
    # Link the two textures: Cloth -> Cloth.png, Material.002 -> head.png
    imgs = {"Cloth": "Cloth.png", "Material.002": "head.png"}
    for m in bpy.data.materials:
        if m.name not in imgs: continue
        m.use_nodes = True
        nt = m.node_tree
        bsdf = next(n for n in nt.nodes if n.type == 'BSDF_PRINCIPLED')
        tex = nt.nodes.new('ShaderNodeTexImage')
        tex.image = bpy.data.images.load(os.path.join(tex_dir, imgs[m.name]))
        tex.interpolation = 'Closest'
        nt.links.new(tex.outputs['Color'], bsdf.inputs['Base Color'])
    return [o for o in bpy.data.objects if o.type == 'MESH']


a = sys.argv[sys.argv.index("--")+1:]
FBX, TEX, OUT = a[0], a[1], a[2]

meshes = load_model(FBX, TEX)
for o in bpy.data.objects:
    o.select_set(o.type == 'MESH')
bpy.context.view_layer.objects.active = meshes[0]
bpy.ops.object.parent_clear(type='CLEAR_KEEP_TRANSFORM')
bpy.ops.object.transform_apply(location=True, rotation=True, scale=True)
H = max(v.co.z for o in meshes for v in o.data.vertices)
S = 1.8 / H
for o in meshes:
    o.data.transform(Matrix.Scale(S, 4))
print("scale", S, "materials", sorted({m.name for o in meshes for m in o.data.materials if m}))
for o in [o for o in bpy.data.objects if o.type != 'MESH']:
    bpy.data.objects.remove(o)

# ---------------------------------------------------------------- armature (Blender: Z up, faces -Y, left = +X)
CENTRE = [
    ("Hips", (0, 0.03, 0.97), (0, 0.03, 1.07), None),
    ("Spine", (0, 0.03, 1.07), (0, 0.03, 1.18), "Hips"),
    ("Chest", (0, 0.03, 1.18), (0, 0.04, 1.30), "Spine"),
    ("UpperChest", (0, 0.04, 1.30), (0, 0.04, 1.46), "Chest"),
    ("Neck", (0, 0.04, 1.46), (0, 0.03, 1.56), "UpperChest"),
    ("Head", (0, 0.03, 1.56), (0, 0.03, 1.80), "Neck"),
]
SIDE = [
    ("Shoulder", (0.03, 0.04, 1.42), (0.18, 0.035, 1.415), "UpperChest"),
    ("UpperArm", (0.18, 0.035, 1.415), (0.42, 0.03, 1.38), "Shoulder"),
    ("LowerArm", (0.42, 0.03, 1.38), (0.655, 0.01, 1.374), "UpperArm"),
    ("Hand", (0.655, 0.01, 1.374), (0.745, 0.0, 1.368), "LowerArm"),
    ("Fingers1", (0.745, -0.005, 1.366), (0.785, -0.005, 1.362), "Hand"),
    ("Fingers2", (0.785, -0.005, 1.362), (0.823, -0.005, 1.357), "Fingers1"),
    ("Thumb", (0.685, -0.03, 1.36), (0.714, -0.09, 1.325), "Hand"),
    ("UpperLeg", (0.085, 0.03, 0.93), (0.08, 0.04, 0.50), "Hips"),
    ("LowerLeg", (0.08, 0.04, 0.50), (0.08, 0.055, 0.09), "UpperLeg"),
    ("Foot", (0.08, 0.055, 0.09), (0.085, -0.06, 0.025), "LowerLeg"),
    ("Toes", (0.085, -0.06, 0.025), (0.085, -0.118, 0.02), "Foot"),
]
arm_data = bpy.data.armatures.new("KiyotakaRig")
rig = bpy.data.objects.new("KiyotakaRig", arm_data)
bpy.context.scene.collection.objects.link(rig)
bpy.context.view_layer.objects.active = rig
for o in bpy.data.objects: o.select_set(o == rig)
bpy.ops.object.mode_set(mode='EDIT')
def add_bone(name, head, tail, parent, roll_axis):
    eb = arm_data.edit_bones.new(name)
    eb.head, eb.tail = Vector(head), Vector(tail)
    eb.align_roll(Vector(roll_axis))
    if parent:
        eb.parent = arm_data.edit_bones[parent]
        eb.use_connect = (eb.parent.tail - eb.head).length < 1e-4
for n, h, t, p in CENTRE:
    add_bone(n, h, t, p, (0, -1, 0))
for side, sx in (("Left", 1), ("Right", -1)):
    for n, h, t, p in SIDE:
        m = lambda v: (v[0] * sx, v[1], v[2])
        is_arm = n in ("Shoulder", "UpperArm", "LowerArm", "Hand", "Fingers1", "Fingers2", "Thumb")
        roll = (0, 0, 1) if is_arm or n in ("Foot", "Toes") else (0, -1, 0)
        add_bone(side + n, m(h), m(t), (side + p) if p in [s[0] for s in SIDE] else p, roll)
bpy.ops.object.mode_set(mode='OBJECT')

# ---------------------------------------------------------------- weights
def smooth(e0, e1, x):
    t = min(max((x - e0) / (e1 - e0), 0.0), 1.0)
    return t * t * (3 - 2 * t)

def chain(u, bones, bounds):
    """Piecewise blend along u: bones[0] below bounds[0], bones[-1] above bounds[-1]."""
    ts = [smooth(c - h, c + h, u) for c, h in bounds] + [0.0]
    w = {bones[0]: 1.0 - ts[0]}
    for i in range(1, len(bones)):
        w[bones[i]] = ts[i - 1] - ts[i]
    return w

def add(dst, src, k=1.0, prefix=""):
    for b, v in src.items():
        if v * k > 0:
            dst[prefix + b] = dst.get(prefix + b, 0.0) + v * k

def split_sides(src, x, edge):
    """Weights for side bones (no prefix) shared between Left/Right by a soft split around x = 0."""
    sl = smooth(-edge, edge, x)
    out = {}
    add(out, src, sl, "Left"); add(out, src, 1 - sl, "Right")
    return out

def w_pants(co):
    x, z = co.x, co.z
    c = chain(-z, ["Hips", "UpperLeg", "LowerLeg", "Foot"], [(-0.90, 0.06), (-0.50, 0.05), (-0.07, 0.03)])
    out = {"Hips": c.pop("Hips")}
    add(out, split_sides(c, x, 0.03))
    return out

def w_shoes(co):
    side = "Left" if co.x > 0 else "Right"
    return {side + b: v for b, v in chain(co.y, ["Toes", "Foot"], [(-0.05, 0.025)]).items()}

def w_torso(co):
    x, z, ax = co.x, co.z, abs(co.x)
    side = "Left" if x > 0 else "Right"
    trunk = chain(z, ["Hips", "Spine", "Chest", "UpperChest", "Neck"],
                  [(1.03, 0.04), (1.17, 0.05), (1.30, 0.05), (1.50, 0.03)])
    sh = smooth(0.06, 0.16, ax) * smooth(1.30, 1.38, z)
    uc = trunk.pop("UpperChest")
    trunk["UpperChest"] = uc * (1 - sh)
    trunk[side + "Shoulder"] = uc * sh
    # jacket hem follows the thighs a little, more at the front where a raised thigh would poke through
    lw = smooth(1.0, 0.86, z) * (0.25 + 0.3 * smooth(0.06, -0.02, co.y))
    if lw > 0:
        trunk = {b: v * (1 - lw) for b, v in trunk.items()}
        add(trunk, split_sides({"UpperLeg": lw}, x, 0.05))
    arm_k = smooth(0.17, 0.235, ax) * smooth(1.27, 1.335, z)
    arm = chain(ax, ["Shoulder", "UpperArm", "LowerArm", "Hand", "Fingers1", "Fingers2"],
                [(0.205, 0.03), (0.425, 0.035), (0.655, 0.02), (0.745, 0.012), (0.785, 0.01)])
    th = smooth(-0.03, -0.055, co.y) * smooth(0.726, 0.708, ax) * smooth(1.40, 1.385, z)
    if th > 0 and "Hand" in arm:
        arm["Thumb"] = arm["Hand"] * th; arm["Hand"] *= 1 - th
    out = {}
    add(out, trunk, 1 - arm_k); add(out, arm, arm_k, side)
    return out

def w_head(co):
    return chain(co.z, ["UpperChest", "Neck", "Head"], [(1.47, 0.03), (1.565, 0.035)])

RULES = {"Object": w_pants, "Object.008": w_shoes, "Object.001": w_torso, "Object.002": w_head}
for o in meshes:
    rule = RULES.get(o.name, lambda co: {"Head": 1.0})
    groups = {}
    for v in o.data.vertices:
        w = {b: x for b, x in rule(v.co).items() if x > 0.01}
        total = sum(w.values())
        for b, x in w.items():
            if b not in groups:
                groups[b] = o.vertex_groups.new(name=b)
            groups[b].add([v.index], x / total, 'REPLACE')

# ---------------------------------------------------------------- join, bind, tidy
for o in bpy.data.objects: o.select_set(o.type == 'MESH')
bpy.context.view_layer.objects.active = meshes[1]
bpy.ops.object.join()
body = bpy.context.view_layer.objects.active
body.name = body.data.name = "Kiyotaka"
body.parent = rig
mod = body.modifiers.new("Armature", 'ARMATURE'); mod.object = rig
for m in body.data.materials:
    if m.name == "Cloth": m.name = "KiyotakaCloth"
    elif m.name == "Material.002": m.name = "KiyotakaHead"
print("materials", [m.name for m in body.data.materials], "verts", len(body.data.vertices),
      "groups", len(body.vertex_groups))
bpy.ops.wm.save_as_mainfile(filepath=OUT)
