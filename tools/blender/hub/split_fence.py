# Splits Poly Haven's modular chainlink fence kit into reusable glbs: a 2 m section (post at x=0, panel from
# x=0 to 2) and a lone post. The kit's wire diffuse has no alpha, so an RGBA copy (diffuse + the kit's
# wire_alpha map) is swapped in and wired through a Greater Than node, which glTF exports as alphaMode MASK.
# Usage: blender -b --python split_fence.py -- <kit.gltf> <out_dir> <wire_diff_rgba.png>
import sys, os, bpy
src, out, rgba = sys.argv[sys.argv.index("--") + 1:][:3]
os.makedirs(out, exist_ok=True)

def fix_wire():
    for mat in bpy.data.materials:
        if "wire" not in mat.name or not mat.use_nodes:
            continue
        nt = mat.node_tree
        bsdf = next(n for n in nt.nodes if n.type == "BSDF_PRINCIPLED")
        link = bsdf.inputs["Base Color"].links[0]
        tex = link.from_node
        tex.image = bpy.data.images.load(rgba)
        for l in list(bsdf.inputs["Alpha"].links):
            nt.links.remove(l)
        gt = nt.nodes.new("ShaderNodeMath")
        gt.operation = "GREATER_THAN"
        gt.inputs[1].default_value = 0.5
        nt.links.new(tex.outputs["Alpha"], gt.inputs[0])
        nt.links.new(gt.outputs[0], bsdf.inputs["Alpha"])
        mat.use_backface_culling = False
        print("wire material fixed:", mat.name)

def build(keep, name):
    bpy.ops.wm.read_factory_settings(use_empty=True)
    bpy.ops.import_scene.gltf(filepath=src)
    for o in list(bpy.context.scene.objects):
        if o.type == "MESH" and o.name not in keep:
            bpy.data.objects.remove(o, do_unlink=True)
    for o in bpy.context.scene.objects:
        if o.name in keep:
            o.location = keep[o.name]
    fix_wire()
    bpy.ops.export_scene.gltf(filepath=os.path.join(out, name + ".glb"), export_format="GLB", export_image_format="AUTO")
    print("exported", name)

build({"modular_chainlink_post_middle": (0, 0, 0), "modular_chainlink_fence_double": (2, 0, 0)}, "chainlink_fence_section")
build({"modular_chainlink_post_middle": (0, 0, 0)}, "chainlink_fence_post")
