# Keeps one twin-lamp tripod from Poly Haven's flood_lights set, recentred at the origin.
# Usage: blender -b --python pick_flood.py -- <flood_lights.gltf> <out.glb>
import sys, bpy
src, out = sys.argv[sys.argv.index("--") + 1:][:2]
bpy.ops.wm.read_factory_settings(use_empty=True)
bpy.ops.import_scene.gltf(filepath=src)
for o in list(bpy.context.scene.objects):
    if o.type == "MESH" and not (-2.5 < o.location.x < -1.5 and o.location.y > -0.5):
        bpy.data.objects.remove(o, do_unlink=True)
n = 0
for o in bpy.context.scene.objects:
    if o.type == "MESH":
        o.location.x += 2.0; n += 1
print("kept", n)
bpy.ops.export_scene.gltf(filepath=out, export_format="GLB", export_image_format="AUTO")
