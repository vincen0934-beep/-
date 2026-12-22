# game_room_two.blend -> models/room2.glb + models/room2_materials.json
# 실행: blender -b <game_room_two.blend> --python tools/export_room.py -- models
# 2300여 개의 물체를 방/문/의자/탁자 단위로 합쳐 그리기 횟수를 줄인다.
# 문은 경첩을, 의자는 바닥 가운데를 원점으로 두어 Godot 에서 따로 움직인다.
import bpy, bmesh, json, os, sys
from mathutils import Matrix, Vector

OUT = os.path.abspath(sys.argv[sys.argv.index("--") + 1])
s = bpy.context.scene
s.frame_set(1)                                   # 닫힌 문
dg = bpy.context.evaluated_depsgraph_get()

mats = {}
for m in bpy.data.materials:
    if not m.use_nodes:
        continue
    d = {}
    for n in m.node_tree.nodes:
        if n.type == 'TEX_NOISE':
            d["scale"] = n.inputs['Scale'].default_value
        elif n.type == 'VALTORGB':
            d["ramp"] = [[e.position, list(e.color[:3])] for e in n.color_ramp.elements]
        elif n.type == 'VECT_MATH':
            d["stretch"] = list(n.inputs[1].default_value)
        elif n.type == 'BUMP':
            d["bump"] = n.inputs['Strength'].default_value
        elif n.type == 'BSDF_PRINCIPLED':
            d["rough"] = n.inputs['Roughness'].default_value
            d["metal"] = n.inputs['Metallic'].default_value
            d["base"] = list(n.inputs['Base Color'].default_value[:3])
        elif n.type == 'EMISSION':
            d["emission"] = list(n.inputs[0].default_value[:3])
            d["emission_strength"] = n.inputs[1].default_value
    mats[m.name] = d
with open(os.path.join(OUT, "room2_materials.json"), "w", encoding="utf-8") as f:
    json.dump(mats, f, indent=1)

PIVOT = {"Door": (-.884, -6.726, 0), "ChairP": (0, -1.53, 0), "ChairD": (0, 1.53, 0), "Table": (0, 0, 0)}
groups = {}


def group_of(o):
    cs = [c.name for c in o.users_collection]
    if o.parent and o.parent.name.startswith("Door"):
        return "Door"
    if "GAME | Seat -1" in cs:
        return "ChairP"
    if "GAME | Seat 1" in cs:
        return "ChairD"
    if "GAME | Walnut table" in cs:
        return "Table"
    y = o.matrix_world.translation.y
    if y < -7.14:
        return "RoomB_far" if y < -14 else "RoomB_near"
    return "RoomA_south" if y < -2.4 else ("RoomA_mid" if y < 2.4 else "RoomA_north")


for o in list(bpy.data.objects):
    if o.type != 'MESH' or any(m.material and m.material.name == "Cold air" for m in o.material_slots):
        continue
    groups.setdefault(group_of(o), []).append(o)

made = []
for g, objs in groups.items():
    piv = Matrix.Translation(-Vector(PIVOT.get(g, (0, 0, 0))))
    bm = bmesh.new()
    slots = []
    for o in objs:
        ev = o.evaluated_get(dg)
        me = ev.to_mesh()
        tmp = me.copy()
        ev.to_mesh_clear()
        idx = []
        for m in o.material_slots:
            if m.material.name not in slots:
                slots.append(m.material.name)
            idx.append(slots.index(m.material.name))
        tmp.transform(piv @ o.matrix_world)
        if o.matrix_world.determinant() < 0:
            tmp.flip_normals()
        n0 = len(bm.faces)
        bm.from_mesh(tmp)
        bm.faces.ensure_lookup_table()
        for f in bm.faces[n0:]:
            f.material_index = idx[min(f.material_index, len(idx) - 1)] if idx else 0
        bpy.data.meshes.remove(tmp)
    me = bpy.data.meshes.new(g)
    bm.to_mesh(me)
    bm.free()
    for n in slots:
        me.materials.append(bpy.data.materials[n])
    me.use_auto_smooth = True
    ob = bpy.data.objects.new(g, me)
    s.collection.objects.link(ob)
    ob.location = Vector(PIVOT.get(g, (0, 0, 0)))
    made.append(ob)
    print("GROUP", g, len(objs), "objs", len(me.polygons), "faces")

bpy.ops.object.select_all(action='DESELECT')
for o in made:
    o.select_set(True)
bpy.ops.export_scene.gltf(filepath=os.path.join(OUT, "room2.glb"), export_format='GLB', use_selection=True, export_apply=False,
                          export_cameras=False, export_lights=False, export_yup=True, export_materials='EXPORT', export_animations=False)
print("DONE")
