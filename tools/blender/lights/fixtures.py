# Builds the light fixtures used to light the levels (chandelier, pendant lamp, lantern post, wall lantern)
# as low-poly meshes in the casino pack's style, and exports one .glb per fixture.
# Every part is generated here, so the fixtures can be tweaked and re-exported. Godot replaces the
# materials with assets/materials/lights/*.tres (see each .glb.import), so the colours below are previews.
# Usage: blender -b --python fixtures.py -- <out_dir> [render]
# (crystal_cluster is a small glowing prop rather than a lamp; it lives here because it is built the same way.)
# Blender axes: Z up. Godot gets (x, z, -y). Origins:
#   chandelier   - the top of its body, where the chain starts; body below, chain up to +3 m (fades in Godot)
#   pendant_lamp - the top of the shade; shade below, rod up to +3 m (fades in Godot)
#   lantern_post - on the ground; the arm and lantern stick out along +X
#   wall_lantern - on the wall at mount height; the arm sticks out along +X, away from the wall
#   crystal_cluster - on the ground
import sys, os, math
import bpy, bmesh
from mathutils import Vector, Matrix

a = sys.argv[sys.argv.index("--") + 1:]
OUT = a[0]
RENDER = len(a) > 1 and a[1] == "render"
pi = math.pi

PREVIEW = {
    "Gold": (0.9, 0.62, 0.22, 1), "GoldChain": (0.9, 0.62, 0.22, 1), "Crystal": (0.8, 0.88, 1.0, 1),
    "Wax": (0.95, 0.9, 0.8, 1), "Flame": (1.0, 0.75, 0.35, 1), "Iron": (0.07, 0.07, 0.08, 1),
    "LanternGlass": (1.0, 0.68, 0.3, 1), "Brass": (0.8, 0.58, 0.28, 1), "BrassRod": (0.8, 0.58, 0.28, 1),
    "Shade": (0.08, 0.42, 0.22, 1), "ShadeInner": (1.0, 0.92, 0.75, 1), "Bulb": (1.0, 0.92, 0.75, 1),
    "Rock": (0.25, 0.2, 0.24, 1), "GlowCrystal": (0.3, 0.9, 1.0, 1),
}


def catmull(points, n=4):
    """Smooth path through points (Catmull-Rom), n samples per span."""
    p = [points[0]] + list(points) + [points[-1]]
    out = []
    for i in range(1, len(p) - 2):
        p0, p1, p2, p3 = p[i - 1], p[i], p[i + 1], p[i + 2]
        for k in range(n):
            t = k / n
            t2, t3 = t * t, t * t * t
            out.append(0.5 * ((2 * p1) + (-p0 + p2) * t + (2 * p0 - 5 * p1 + 4 * p2 - p3) * t2 + (-p0 + 3 * p1 - 3 * p2 + p3) * t3))
    out.append(points[-1])
    return out


def teardrop(w, h):
    """Flame profile (r, z) from the tip down, base at z=0."""
    return [(0, h), (w * 0.45, h * 0.72), (w * 0.85, h * 0.42), (w, h * 0.2), (w * 0.7, h * 0.04), (0, 0)]


def bipyramid(w, h):
    """Crystal drop: hangs from z=0 down to -h."""
    return [(0, 0), (w, -h * 0.35), (0, -h)]


class Builder:
    def __init__(self):
        self.bm = bmesh.new()
        self.mats = []

    def mat(self, name):
        if name not in self.mats:
            self.mats.append(name)
        return self.mats.index(name)

    def faces(self, verts, faces, mat, M=None):
        vs = [self.bm.verts.new((M @ Vector(v)) if M else Vector(v)) for v in verts]
        mi = self.mat(mat)
        for f in faces:
            face = self.bm.faces.new([vs[i] for i in f])
            face.material_index = mi
        return vs

    def lathe(self, profile, seg, mat, offset=(0, 0, 0), phase=0.0, cap=True, flip=False, M=None):
        """Spins a (r, z) profile, listed top to bottom, around Z. r=0 makes a pole."""
        verts, faces, rings = [], [], []
        for r, z in profile:
            if r == 0:
                rings.append([len(verts)])
                verts.append((0, 0, z))
            else:
                ring = []
                for k in range(seg):
                    t = phase + 2 * pi * k / seg
                    ring.append(len(verts))
                    verts.append((r * math.cos(t), r * math.sin(t), z))
                rings.append(ring)
        for up, lo in zip(rings, rings[1:]):
            for k in range(seg):
                k1 = (k + 1) % seg
                if len(up) == 1 and len(lo) == 1:
                    continue
                if len(up) == 1:
                    f = (up[0], lo[k], lo[k1])
                elif len(lo) == 1:
                    f = (up[k], lo[0], up[k1])
                else:
                    f = (up[k], lo[k], lo[k1], up[k1])
                faces.append(tuple(reversed(f)) if flip else f)
        if cap and len(rings[0]) > 1:
            faces.append(tuple(rings[0]) if not flip else tuple(reversed(rings[0])))
        if cap and len(rings[-1]) > 1:
            faces.append(tuple(reversed(rings[-1])) if not flip else tuple(rings[-1]))
        T = Matrix.Translation(offset)
        return self.faces(verts, faces, mat, (M @ T) if M else T)

    def tube(self, points, radius, seg, mat, cap=True):
        """A round tube swept along a path (parallel-transport frames)."""
        pts = [Vector(p) for p in points]
        n = len(pts)
        tangents = []
        for i in range(n):
            t = pts[min(i + 1, n - 1)] - pts[max(i - 1, 0)]
            tangents.append(t.normalized())
        ref = Vector((0, 0, 1)) if abs(tangents[0].z) < 0.9 else Vector((1, 0, 0))
        normal = (ref - ref.dot(tangents[0]) * tangents[0]).normalized()
        verts, faces = [], []
        for i in range(n):
            t = tangents[i]
            normal = (normal - normal.dot(t) * t).normalized()
            binormal = t.cross(normal)
            for k in range(seg):
                ang = 2 * pi * k / seg
                verts.append(tuple(pts[i] + radius * (math.cos(ang) * normal + math.sin(ang) * binormal)))
        for i in range(n - 1):
            for k in range(seg):
                k1 = (k + 1) % seg
                faces.append((i * seg + k, i * seg + k1, (i + 1) * seg + k1, (i + 1) * seg + k))
        if cap:
            faces.append(tuple(reversed(range(seg))))
            faces.append(tuple(range((n - 1) * seg, n * seg)))
        return self.faces(verts, faces, mat)

    def torus(self, R, r, segR, segr, mat, M=None, stretch=1.0):
        """Lies in the XY plane; stretch elongates it along Y (chain links)."""
        verts, faces = [], []
        for i in range(segR):
            u = 2 * pi * i / segR
            for j in range(segr):
                v = 2 * pi * j / segr
                verts.append(((R + r * math.cos(v)) * math.cos(u), (R + r * math.cos(v)) * math.sin(u) * stretch, r * math.sin(v)))
        for i in range(segR):
            for j in range(segr):
                i1, j1 = (i + 1) % segR, (j + 1) % segr
                faces.append((i * segr + j, i1 * segr + j, i1 * segr + j1, i * segr + j1))
        return self.faces(verts, faces, mat, M)

    def box(self, centre, size, mat):
        c, s = Vector(centre), Vector(size) / 2
        v = [c + Vector((x * s.x, y * s.y, z * s.z)) for z in (-1, 1) for y in (-1, 1) for x in (-1, 1)]
        f = [(0, 2, 3, 1), (4, 5, 7, 6), (0, 1, 5, 4), (2, 6, 7, 3), (0, 4, 6, 2), (1, 3, 7, 5)]
        return self.faces([tuple(p) for p in v], f, mat)

    def chain(self, z0, z1, mat, link=0.05):
        """Vertical chain of alternating links from z0 up to z1."""
        i, z = 0, z0
        while z < z1:
            M = Matrix.Translation((0, 0, z + link / 2)) @ Matrix.Rotation(pi / 2 * (i % 2), 4, 'Z') @ Matrix.Rotation(pi / 2, 4, 'X')
            self.torus(0.02, 0.0055, 8, 4, mat, M, stretch=1.5)
            z += link
            i += 1

    def to_object(self, name, sharp_deg=38.0):
        bm = self.bm
        bm.normal_update()
        for f in bm.faces:
            f.smooth = True
        for e in bm.edges:
            if len(e.link_faces) == 2 and e.link_faces[0].normal.angle(e.link_faces[1].normal, 0.0) > math.radians(sharp_deg):
                e.smooth = False
        me = bpy.data.meshes.new(name)
        bm.to_mesh(me)
        bm.free()
        for m in self.mats:
            me.materials.append(material(m))
        ob = bpy.data.objects.new(name, me)
        bpy.context.scene.collection.objects.link(ob)
        print("%s: %d verts, %d faces, materials %s" % (name, len(me.vertices), len(me.polygons), self.mats))
        return ob


def material(name):
    if name in bpy.data.materials:
        return bpy.data.materials[name]
    m = bpy.data.materials.new(name)
    m.diffuse_color = PREVIEW[name]
    return m


# ---------------------------------------------------------------- fixtures
def chandelier():
    """Two tiers of candle bulbs on gold arms, crystal drops and bead swags, on a chain."""
    b = Builder()
    S = 1.35  # body scale; the chain is added afterwards at real size
    G = "Gold"
    b.torus(0.035, 0.009, 10, 5, G, Matrix.Translation((0, 0, -0.035 / S)) @ Matrix.Rotation(pi / 2, 4, 'X') @ Matrix.Scale(1 / S, 4))
    b.lathe([(0.0, -0.06), (0.03, -0.06), (0.03, -0.08), (0.05, -0.11), (0.03, -0.14), (0.02, -0.19), (0.02, -0.36),
             (0.05, -0.38), (0.065, -0.41), (0.045, -0.44), (0.03, -0.47), (0.07, -0.51), (0.13, -0.56), (0.155, -0.61),
             (0.14, -0.66), (0.09, -0.70), (0.04, -0.73), (0.035, -0.79), (0.06, -0.83), (0.035, -0.87), (0.0, -0.98)], 12, G)

    def tier(n, pts_rz, cup, tilt):
        for i in range(n):
            ang = 2 * pi * (i + tilt) / n
            d = Vector((math.cos(ang), math.sin(ang), 0))
            arm = [d * r + Vector((0, 0, z)) for r, z in pts_rz]
            b.tube(catmull(arm, 4), 0.015, 6, G)
            c = d * cup[0] + Vector((0, 0, cup[1]))
            b.lathe([(0.0, 0.0), (0.05, 0.0), (0.055, -0.012), (0.03, -0.028), (0.0, -0.032)], 10, G, offset=c)
            b.lathe([(0.0, 0.11), (0.018, 0.11), (0.018, 0.0), (0.0, 0.0)], 8, "Wax", offset=c)
            b.lathe(teardrop(0.02, 0.055), 8, "Flame", offset=c + Vector((0, 0, 0.112)))
            b.lathe(bipyramid(0.018, 0.045), 6, "Crystal", offset=c + Vector((0, 0, -0.035)))

    lower = [(0.10, -0.58), (0.26, -0.70), (0.46, -0.70), (0.60, -0.62), (0.66, -0.53), (0.66, -0.47)]
    upper = [(0.04, -0.40), (0.14, -0.47), (0.26, -0.45), (0.33, -0.37), (0.33, -0.31)]
    tier(8, lower, (0.66, -0.465), 0.0)
    tier(6, upper, (0.33, -0.305), 0.5)
    b.torus(0.45, 0.011, 32, 5, G, Matrix.Translation((0, 0, -0.665)))
    for i in range(16):  # drops under the gold ring
        ang = 2 * pi * (i + 0.5) / 16
        b.lathe(bipyramid(0.016, 0.04), 6, "Crystal", offset=Vector((math.cos(ang), math.sin(ang), 0)) * 0.45 + Vector((0, 0, -0.675)))
    for i in range(8):  # bead swags between the lower arm tips
        a0, a1 = 2 * pi * i / 8, 2 * pi * (i + 1) / 8
        p0 = Vector((math.cos(a0), math.sin(a0), 0)) * 0.64 + Vector((0, 0, -0.50))
        p1 = Vector((math.cos(a1), math.sin(a1), 0)) * 0.64 + Vector((0, 0, -0.50))
        for k in range(1, 7):
            t = k / 7
            p = p0.lerp(p1, t)
            p.z -= 0.11 * math.sin(pi * t)
            b.lathe(bipyramid(0.011, 0.022), 4, "Crystal", offset=p + Vector((0, 0, 0.011)))
    b.bm.transform(Matrix.Scale(S, 4))
    b.chain(0.0, 3.0, "GoldChain")
    return b.to_object("Chandelier")


def pendant_lamp():
    """Green glass dome over a card table, on a brass rod."""
    b = Builder()
    b.lathe([(0.008, 3.0), (0.008, 0.04)], 6, "BrassRod")
    b.lathe([(0.0, 0.07), (0.022, 0.07), (0.028, 0.03), (0.06, 0.005), (0.065, -0.015), (0.0, -0.015)], 12, "Brass")
    outer = [(0.05, 0.0), (0.09, -0.035), (0.17, -0.095), (0.25, -0.17), (0.31, -0.24), (0.335, -0.28)]
    inner = [(r - 0.012, z - 0.004) for r, z in outer]
    b.lathe(outer, 16, "Shade", cap=False)
    b.lathe(inner, 16, "ShadeInner", cap=False, flip=True)
    b.torus(0.33, 0.012, 24, 5, "Brass", Matrix.Translation((0, 0, -0.282)))
    b.lathe([(0.0, -0.02), (0.02, -0.03), (0.02, -0.07), (0.0, -0.07)], 8, "Brass")  # socket
    b.lathe([(0.0, -0.07), (0.03, -0.085), (0.05, -0.12), (0.045, -0.16), (0.02, -0.18), (0.0, -0.185)], 10, "Bulb")
    return b.to_object("PendantLamp")


def lantern_head(b, top):
    """A square iron lantern with amber glass, hanging from top."""
    top = Vector(top)
    r4 = 0.095 * math.sqrt(2)  # seg-4 lathes with a 45 degree phase are squares; half-width 0.095
    q = pi / 4
    b.torus(0.022, 0.006, 8, 4, "Iron", Matrix.Translation(top + Vector((0, 0, -0.022))) @ Matrix.Rotation(pi / 2, 4, 'X'))
    b.lathe([(0.0, -0.04), (0.02, -0.045), (0.035 * math.sqrt(2), -0.06), (0.125 * math.sqrt(2), -0.13), (0.13 * math.sqrt(2), -0.15), (0.0, -0.15)], 4, "Iron", offset=top, phase=q)
    b.lathe([(r4 * 0.98, -0.15), (r4 * 0.98, -0.40)], 4, "LanternGlass", offset=top, phase=q, cap=False)
    for sx in (-1, 1):
        for sy in (-1, 1):
            b.box(top + Vector((sx * 0.095, sy * 0.095, -0.275)), (0.022, 0.022, 0.25), "Iron")
    b.lathe([(0.0, -0.40), (0.115 * math.sqrt(2), -0.40), (0.115 * math.sqrt(2), -0.43), (0.06 * math.sqrt(2), -0.45), (0.0, -0.45)], 4, "Iron", offset=top, phase=q)
    b.lathe([(0.0, -0.45), (0.025, -0.46), (0.012, -0.49), (0.0, -0.51)], 6, "Iron", offset=top)
    b.lathe(teardrop(0.035, 0.11), 8, "Flame", offset=top + Vector((0, 0, -0.36)))
    return top + Vector((0, 0, -0.29))  # where the light goes


def lantern_post():
    b = Builder()
    b.lathe([(0.0, 2.90), (0.03, 2.84), (0.05, 2.78), (0.03, 2.72), (0.06, 2.69), (0.06, 2.63), (0.045, 2.60),
             (0.045, 1.12), (0.062, 1.09), (0.062, 1.04), (0.045, 1.01), (0.045, 0.38), (0.065, 0.36), (0.08, 0.32),
             (0.11, 0.26), (0.13, 0.15), (0.18, 0.12), (0.18, 0.0), (0.0, 0.0)], 8, "Iron", phase=pi / 8)
    b.tube(catmull([Vector((0.02, 0, 2.52)), Vector((0.2, 0, 2.63)), Vector((0.42, 0, 2.65)), Vector((0.56, 0, 2.6)), Vector((0.58, 0, 2.52))], 5), 0.02, 6, "Iron")
    b.tube(catmull([Vector((0.02, 0, 2.18)), Vector((0.12, 0, 2.26)), Vector((0.22, 0, 2.42)), Vector((0.3, 0, 2.6))], 5), 0.014, 6, "Iron")
    light = lantern_head(b, (0.58, 0, 2.52))
    print("lantern_post light at", tuple(round(x, 3) for x in light))
    return b.to_object("LanternPost")


def wall_lantern():
    b = Builder()
    b.box((0.012, 0, 0), (0.024, 0.13, 0.26), "Iron")
    b.tube(catmull([Vector((0.0, 0, 0.04)), Vector((0.16, 0, 0.08)), Vector((0.32, 0, 0.07)), Vector((0.40, 0, 0.02)), Vector((0.40, 0, -0.02))], 5), 0.018, 6, "Iron")
    b.tube(catmull([Vector((0.0, 0, -0.10)), Vector((0.10, 0, -0.06)), Vector((0.2, 0, 0.02)), Vector((0.26, 0, 0.07))], 5), 0.013, 6, "Iron")
    light = lantern_head(b, (0.40, 0, -0.02))
    print("wall_lantern light at", tuple(round(x, 3) for x in light))
    return b.to_object("WallLantern")


def crystal_cluster():
    """Glowing crystals growing out of a rock, for the asteroid's mountains."""
    import random
    rnd = random.Random(7)
    b = Builder()
    b.lathe([(0.0, 0.22), (0.25, 0.2), (0.42, 0.1), (0.5, 0.0), (0.0, 0.0)], 7, "Rock", phase=0.3)
    specs = [(0.0, 0.0, 0.0, 0.0, 0.11, 1.05), (0.2, 25, 0.12, 30, 0.08, 0.7), (0.22, 140, 0.1, -25, 0.07, 0.6),
             (0.25, 250, 0.14, 35, 0.075, 0.75), (0.3, 80, 0.06, -40, 0.055, 0.45), (0.3, 200, 0.05, 50, 0.05, 0.4),
             (0.18, 310, 0.1, -20, 0.06, 0.55)]
    for r, ang, z, tilt, w, h in specs:
        a_ = math.radians(ang)
        base = Vector((r * math.cos(a_), r * math.sin(a_), z))
        lean = Matrix.Rotation(math.radians(abs(tilt) * 0.8 + rnd.uniform(0, 8)), 4, Vector((-math.sin(a_), math.cos(a_), 0)))
        M = Matrix.Translation(base) @ lean @ Matrix.Rotation(rnd.uniform(0, pi), 4, 'Z')
        b.lathe([(0.0, h), (w, h * 0.8), (w, 0.0), (0.0, -0.05)], 6, "GlowCrystal", M=M)
    return b.to_object("CrystalCluster")


bpy.ops.wm.read_factory_settings(use_empty=True)
os.makedirs(OUT, exist_ok=True)
fixtures = {"chandelier": chandelier(), "pendant_lamp": pendant_lamp(), "lantern_post": lantern_post(),
            "wall_lantern": wall_lantern(), "crystal_cluster": crystal_cluster()}
for name, ob in fixtures.items():
    for o in bpy.data.objects:
        o.select_set(o == ob)
    bpy.context.view_layer.objects.active = ob
    bpy.ops.export_scene.gltf(filepath=os.path.join(OUT, name + ".glb"), export_format='GLB', use_selection=True,
                              export_yup=True, export_apply=True, export_materials='EXPORT', export_animations=False)
    print("exported", name)

if RENDER:  # quick shape check: workbench render of each fixture from the game's isometric angle
    scene = bpy.context.scene
    scene.render.engine = 'BLENDER_WORKBENCH'
    scene.display.shading.color_type = 'MATERIAL'
    scene.display.shading.light = 'STUDIO'
    scene.render.resolution_x, scene.render.resolution_y = 900, 900
    cam = bpy.data.objects.new("Cam", bpy.data.cameras.new("Cam"))
    scene.collection.objects.link(cam)
    scene.camera = cam
    cam.data.type = 'ORTHO'
    for name, ob in fixtures.items():
        for o in fixtures.values():
            o.hide_render = o != ob
        lo = Vector([min((ob.matrix_world @ v.co)[i] for v in ob.data.vertices) for i in range(3)])
        hi = Vector([max((ob.matrix_world @ v.co)[i] for v in ob.data.vertices) for i in range(3)])
        if name in ("chandelier", "pendant_lamp"):
            hi.z = min(hi.z, 0.6)
        c = (lo + hi) / 2
        cam.data.ortho_scale = max(hi - lo) * 1.25
        d = Vector((1, -1, 0.816)).normalized()  # 45 degree yaw, 35 degree pitch, like the game camera
        cam.location = c + d * 10
        cam.rotation_euler = (-d).to_track_quat('-Z', 'Y').to_euler()
        scene.render.filepath = os.path.join(OUT, "preview_" + name + ".png")
        bpy.ops.render.render(write_still=True)
