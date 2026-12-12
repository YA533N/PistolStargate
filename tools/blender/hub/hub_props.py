# Builds the hub's bar furniture and relic pedestal, and exports one .glb per prop:
#   bar_counter    - a 7 m casino bar: dark wood front with raised panels and gold pinstripes, black marble top,
#                    padded leather armrest, gold foot rail on brackets, a neon strip under the overhang and a
#                    work shelf on the bartender's side.
#   bottle_shelf   - a 2.4 m back-bar shelf unit: three wood shelves on gold brackets in front of a glowing panel
#                    (the bottles are placed on it in Godot, from Poly Haven's wine bottles).
#   relic_pedestal - a white marble plinth with gold bands and a glowing ring on top, for the relic shop.
# Every part is generated here, so the props can be tweaked and re-exported. Godot replaces the materials with
# assets/materials/hub/*.tres (see each .glb.import): textured wood, marble, gold and leather from ambientCG
# (mapped triplanar in Godot, so nothing here needs UVs) and two emissive neon materials.
# Usage: blender -b --python hub_props.py -- <out_dir> [render]
# Blender axes: Z up, Godot gets (x, z, -y). Origins are on the floor. The customer side of the counter and the
# open front of the shelf face Blender -Y, which is Godot +Z.
import sys, os, math
import bpy, bmesh
from mathutils import Vector, Matrix

a = sys.argv[sys.argv.index("--") + 1:]
OUT = a[0]
RENDER = len(a) > 1 and a[1] == "render"

PREVIEW = {
    "Wood": (0.16, 0.08, 0.04, 1), "BlackMarble": (0.03, 0.03, 0.035, 1), "Gold": (0.95, 0.7, 0.25, 1),
    "Leather": (0.05, 0.03, 0.03, 1), "Neon": (1.0, 0.2, 0.7, 1), "WhiteMarble": (0.9, 0.9, 0.88, 1),
    "Glow": (0.3, 0.9, 1.0, 1), "BackPanel": (0.9, 0.5, 0.2, 1),
}


def material(name):
    m = bpy.data.materials.get(name)
    if m is None:
        m = bpy.data.materials.new(name)
        m.diffuse_color = PREVIEW[name]
        m.use_nodes = True
        m.node_tree.nodes["Principled BSDF"].inputs["Base Color"].default_value = PREVIEW[name]
    return m


def reset():
    bpy.ops.wm.read_factory_settings(use_empty=True)


def obj_from_bmesh(name, bm, mat):
    me = bpy.data.meshes.new(name)
    bm.to_mesh(me)
    bm.free()
    me.materials.append(material(mat))
    o = bpy.data.objects.new(name, me)
    bpy.context.collection.objects.link(o)
    for p in me.polygons:
        p.use_smooth = False
    return o


def box(name, size, center, mat, bevel=0.0):
    """Axis-aligned box. size and center in metres (Blender axes)."""
    bm = bmesh.new()
    bmesh.ops.create_cube(bm, size=1.0)
    bmesh.ops.scale(bm, vec=Vector(size), verts=bm.verts)
    bmesh.ops.translate(bm, vec=Vector(center), verts=bm.verts)
    if bevel > 0:
        bmesh.ops.bevel(bm, geom=bm.edges[:], offset=bevel, segments=2, affect="EDGES", profile=0.5)
    return obj_from_bmesh(name, bm, mat)


def cylinder(name, radius, length, center, axis, mat, segments=16):
    """Cylinder of radius and length along axis 'x', 'y' or 'z', centred on center."""
    bm = bmesh.new()
    bmesh.ops.create_cone(bm, cap_ends=True, segments=segments, radius1=radius, radius2=radius, depth=length)
    if axis == "x":
        bmesh.ops.rotate(bm, verts=bm.verts, cent=(0, 0, 0), matrix=Matrix.Rotation(math.pi / 2, 3, "Y"))
    elif axis == "y":
        bmesh.ops.rotate(bm, verts=bm.verts, cent=(0, 0, 0), matrix=Matrix.Rotation(math.pi / 2, 3, "X"))
    bmesh.ops.translate(bm, vec=Vector(center), verts=bm.verts)
    o = obj_from_bmesh(name, bm, mat)
    for p in o.data.polygons:
        p.use_smooth = len(p.vertices) == 4
    return o


def torus(name, major, minor, center, mat, segments=32, ring=8):
    bm = bmesh.new()
    for i in range(segments):
        for j in range(ring):
            u, v = 2 * math.pi * i / segments, 2 * math.pi * j / ring
            bm.verts.new(((major + minor * math.cos(v)) * math.cos(u), (major + minor * math.cos(v)) * math.sin(u), minor * math.sin(v)))
    bm.verts.ensure_lookup_table()
    for i in range(segments):
        for j in range(ring):
            a0 = i * ring + j
            a1 = ((i + 1) % segments) * ring + j
            a2 = ((i + 1) % segments) * ring + (j + 1) % ring
            a3 = i * ring + (j + 1) % ring
            bm.faces.new((bm.verts[a0], bm.verts[a1], bm.verts[a2], bm.verts[a3]))
    bmesh.ops.translate(bm, vec=Vector(center), verts=bm.verts)
    o = obj_from_bmesh(name, bm, mat)
    for p in o.data.polygons:
        p.use_smooth = True
    return o


def lathe(name, profile, mat, segments=32):
    """Solid of revolution around Z from a list of (radius, z) points, bottom to top."""
    bm = bmesh.new()
    rings = []
    for r, z in profile:
        ring = []
        for i in range(segments):
            t = 2 * math.pi * i / segments
            ring.append(bm.verts.new((r * math.cos(t), r * math.sin(t), z)))
        rings.append(ring)
    for k in range(len(rings) - 1):
        for i in range(segments):
            j = (i + 1) % segments
            bm.faces.new((rings[k][i], rings[k][j], rings[k + 1][j], rings[k + 1][i]))
    bm.faces.new(list(reversed(rings[0])))
    bm.faces.new(rings[-1])
    o = obj_from_bmesh(name, bm, mat)
    for p in o.data.polygons:
        p.use_smooth = len(p.vertices) == 4
    return o


def join(name):
    objs = [o for o in bpy.context.scene.objects if o.type == "MESH"]
    bpy.ops.object.select_all(action="DESELECT")
    for o in objs:
        o.select_set(True)
    bpy.context.view_layer.objects.active = objs[0]
    bpy.ops.object.join()
    o = bpy.context.view_layer.objects.active
    o.name = name
    o.data.name = name
    return o


def export(name):
    path = os.path.join(OUT, name + ".glb")
    bpy.ops.export_scene.gltf(filepath=path, export_format="GLB", export_materials="PLACEHOLDER",
                              export_image_format="NONE", use_selection=False, export_yup=True)
    print("exported", path)
    if RENDER:
        render(name)


def render(name):
    scene = bpy.context.scene
    scene.render.engine = "BLENDER_EEVEE"
    scene.render.resolution_x, scene.render.resolution_y = 900, 600
    cam = bpy.data.objects.new("Cam", bpy.data.cameras.new("Cam"))
    scene.collection.objects.link(cam)
    scene.camera = cam
    objs = [o for o in scene.objects if o.type == "MESH"]
    lo = Vector((min(v[0] for o in objs for v in o.bound_box), min(v[1] for o in objs for v in o.bound_box), min(v[2] for o in objs for v in o.bound_box)))
    hi = Vector((max(v[0] for o in objs for v in o.bound_box), max(v[1] for o in objs for v in o.bound_box), max(v[2] for o in objs for v in o.bound_box)))
    c = (lo + hi) / 2
    d = (hi - lo).length
    cam.location = c + Vector((0.9, -1.4, 0.8)).normalized() * d * 1.3
    cam.rotation_euler = (c - cam.location).to_track_quat("-Z", "Y").to_euler()
    sun = bpy.data.objects.new("Sun", bpy.data.lights.new("Sun", "SUN"))
    sun.data.energy = 3
    sun.rotation_euler = (0.8, 0.2, 0.6)
    scene.collection.objects.link(sun)
    world = bpy.data.worlds.new("W")
    world.use_nodes = True
    world.node_tree.nodes["Background"].inputs[0].default_value = (0.15, 0.15, 0.18, 1)
    scene.world = world
    scene.render.filepath = os.path.join(OUT, name + "_preview.png")
    bpy.ops.render.render(write_still=True)


# ---------------------------------------------------------------- bar counter
def bar_counter():
    reset()
    L, D, H = 7.0, 0.62, 1.0          # body length, depth, height
    front = -D / 2                     # customer side (Blender -Y)
    # Body and kick plate.
    box("Body", (L, D, H - 0.12), (0, 0, 0.12 + (H - 0.12) / 2), "Wood")
    box("Kick", (L - 0.04, D - 0.06, 0.12), (0, 0.03, 0.06), "BlackMarble")
    # Raised front panels with gold pinstripes between them.
    n = 7
    pw = L / n
    for i in range(n):
        x = -L / 2 + pw * (i + 0.5)
        box(f"Panel{i}", (pw - 0.16, 0.03, H - 0.42), (x, front - 0.015, 0.12 + 0.12 + (H - 0.42) / 2 + 0.03), "Wood", bevel=0.01)
        if i > 0:
            box(f"Pin{i}", (0.025, 0.02, H - 0.2), (-L / 2 + pw * i, front - 0.01, 0.12 + (H - 0.2) / 2 + 0.04), "Gold")
    # Gold band under the top, neon strip tucked under the overhang.
    box("TopBand", (L + 0.02, D + 0.02, 0.04), (0, 0, H - 0.02), "Gold")
    box("Neon", (L - 0.1, 0.03, 0.025), (0, front - 0.07, H - 0.06), "Neon")
    # Black marble top with an overhang toward the customer, and the leather armrest along its front edge.
    top_d = D + 0.26
    box("Top", (L + 0.2, top_d, 0.07), (0, front - 0.13 + top_d / 2 - 0.0, H + 0.035), "BlackMarble", bevel=0.012)
    cylinder("Armrest", 0.055, L + 0.2, (0, front - 0.13 - 0.01, H + 0.06), "x", "Leather", segments=14)
    for s in (-1, 1):
        lathe(f"ArmrestCap{s}", [(0.0, -0.005), (0.055, -0.005), (0.055, 0.005), (0.0, 0.03)], "Leather", 14).matrix_world = \
            Matrix.Translation((s * (L / 2 + 0.1), front - 0.14, H + 0.06)) @ Matrix.Rotation(s * math.pi / 2, 4, "Y")
    # Gold foot rail on brackets.
    rail_y = front - 0.24
    cylinder("Rail", 0.028, L - 0.2, (0, rail_y, 0.24), "x", "Gold", segments=14)
    for i in range(6):
        x = -L / 2 + 0.3 + (L - 0.6) * i / 5
        cylinder(f"Bracket{i}", 0.018, 0.24, (x, (rail_y + front) / 2, 0.24), "y", "Gold", 10)
        lathe(f"Foot{i}", [(0.04, 0.0), (0.035, 0.02), (0.02, 0.04), (0.018, 0.24)], "Gold", 12).location = (x, rail_y, 0)
    # Bartender side: a lower work shelf.
    box("Shelf", (L - 0.2, 0.32, 0.04), (0, D / 2 + 0.16, 0.82), "Wood")
    box("ShelfLip", (L - 0.2, 0.02, 0.06), (0, D / 2 + 0.32, 0.85), "Gold")
    join("BarCounter")
    export("bar_counter")


# ---------------------------------------------------------------- back-bar bottle shelf
def bottle_shelf():
    reset()
    W, D = 2.4, 0.32
    box("Back", (W, 0.06, 2.5), (0, D / 2, 1.25), "Wood")
    box("Glow", (W - 0.2, 0.02, 1.25), (0, D / 2 - 0.04, 1.62), "BackPanel")
    for i, z in enumerate((1.05, 1.5, 1.95)):
        box(f"Shelf{i}", (W - 0.1, D, 0.04), (0, 0, z), "Wood")
        box(f"Lip{i}", (W - 0.1, 0.015, 0.035), (0, -D / 2, z + 0.0), "Gold")
        box(f"Strip{i}", (W - 0.3, 0.02, 0.012), (0, -D / 2 + 0.05, z - 0.026), "Neon")
        for s in (-1, 1):
            box(f"Bracket{i}{s}", (0.03, D - 0.05, 0.12), (s * (W / 2 - 0.25), 0.02, z - 0.08), "Gold")
    box("Crown", (W + 0.1, D + 0.08, 0.1), (0, 0.0, 2.5), "Wood", bevel=0.01)
    box("CrownBand", (W + 0.12, D + 0.1, 0.03), (0, 0.0, 2.43), "Gold")
    for s in (-1, 1):
        box(f"Side{s}", (0.06, D + 0.04, 2.5), (s * (W / 2 + 0.02), 0.0, 1.25), "Wood")
    # Low cupboard under the shelves.
    box("Cupboard", (W, D + 0.1, 0.85), (0, 0.0, 0.425), "Wood")
    box("CupTop", (W + 0.06, D + 0.16, 0.05), (0, 0.0, 0.875), "BlackMarble")
    for i in range(3):
        x = -W / 2 + W / 3 * (i + 0.5)
        box(f"Door{i}", (W / 3 - 0.1, 0.02, 0.62), (x, -(D + 0.1) / 2 - 0.01, 0.45), "Wood", bevel=0.008)
        cylinder(f"Knob{i}", 0.018, 0.04, (x + W / 6 - 0.12, -(D + 0.1) / 2 - 0.03, 0.55), "y", "Gold", 10)
    join("BottleShelf")
    export("bottle_shelf")


# ---------------------------------------------------------------- relic pedestal
def relic_pedestal():
    reset()
    # Stepped marble base, a fluted-looking column (lathed), gold bands, and a glowing ring on top.
    lathe("Base", [(0.42, 0.0), (0.42, 0.08), (0.36, 0.1), (0.36, 0.16), (0.3, 0.18)], "WhiteMarble", 32)
    lathe("Column", [(0.24, 0.17), (0.22, 0.25), (0.2, 0.3), (0.19, 0.75), (0.21, 0.82), (0.25, 0.88)], "WhiteMarble", 24)
    lathe("Cap", [(0.3, 0.87), (0.34, 0.9), (0.34, 0.97), (0.3, 1.0), (0.0, 1.0)], "WhiteMarble", 32)
    torus("BandLow", 0.305, 0.022, (0, 0, 0.18), "Gold", 32, 8)
    torus("BandMid", 0.2, 0.018, (0, 0, 0.3), "Gold", 32, 8)
    torus("BandHigh", 0.215, 0.018, (0, 0, 0.82), "Gold", 32, 8)
    torus("BandCap", 0.345, 0.02, (0, 0, 0.935), "Gold", 32, 8)
    torus("GlowRing", 0.24, 0.018, (0, 0, 1.01), "Glow", 40, 8)
    join("RelicPedestal")
    export("relic_pedestal")


os.makedirs(OUT, exist_ok=True)
bar_counter()
bottle_shelf()
relic_pedestal()
