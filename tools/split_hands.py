"""Split the generated first-person hands model so the left hand (on the reel
crank) can move on its own.

blender --background --python tools/split_hands.py -- <in.glb> <out.glb>

The model (glTF, Y up) lies along Z with the rod tip at +Z; the left hand and
the crank knob sit on +X and low. In Blender (Z up) that is x > X_CUT and
z < Z_CUT. Faces are assigned by their centre.
"""
import sys
import bpy
import bmesh

X_CUT = -0.035
Z_CUT = 0.30

src, dst = sys.argv[sys.argv.index("--") + 1:][:2]
bpy.ops.wm.read_factory_settings(use_empty=True)
bpy.ops.import_scene.gltf(filepath=src)
mesh_obj = [o for o in bpy.context.scene.objects if o.type == "MESH"][0]
bpy.context.view_layer.objects.active = mesh_obj
mesh_obj.select_set(True)
mw = mesh_obj.matrix_world

bpy.ops.object.mode_set(mode="EDIT")
bm = bmesh.from_edit_mesh(mesh_obj.data)
bpy.ops.mesh.select_all(action="DESELECT")
count = 0
for f in bm.faces:
    c = mw @ f.calc_center_median()
    if c.x > X_CUT and c.z < Z_CUT:
        f.select = True
        count += 1
bmesh.update_edit_mesh(mesh_obj.data)
bpy.ops.mesh.separate(type="SELECTED")
bpy.ops.object.mode_set(mode="OBJECT")
objs = [o for o in bpy.context.scene.objects if o.type == "MESH"]
for o in objs:
    o.name = "Hands" if o == mesh_obj else "LeftHand"
    o.data.name = o.name
print("SPLIT faces_moved=%d objects=%s" % (count, [o.name for o in objs]))
bpy.ops.export_scene.gltf(filepath=dst, export_format="GLB")
print("SPLIT_DONE", dst)
