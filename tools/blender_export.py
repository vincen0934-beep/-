# 블렌더 모델을 Godot 용 glb 로 내보낸다.
# 실행 (프로젝트 폴더에서):
#   blender -b <game_room.blend>    --python tools/blender_export.py -- room  models
#   blender -b <horror_props.blend> --python tools/blender_export.py -- props models
#   blender -b <dice.blend>         --python tools/blender_export.py -- dice  models
#   blender5 -b <Vespers_II_ReRig.blend> --python tools/blender_export.py -- vespers models   (Blender 5.3: 압축된 새 형식)
import bpy, bmesh, json, os, sys
from mathutils import Vector, Matrix

argv = sys.argv[sys.argv.index("--") + 1:]
MODE, OUT = argv[0], os.path.abspath(argv[1])
os.makedirs(OUT, exist_ok=True)


def export(path, objs=None):
    bpy.ops.object.select_all(action='DESELECT')
    if objs is not None:
        for o in objs:
            o.select_set(True)
    bpy.ops.export_scene.gltf(filepath=path, export_format='GLB', use_selection=objs is not None,
                              export_apply=True, export_cameras=False, export_lights=False,
                              export_yup=True, export_materials='EXPORT')
    print("EXPORTED", path)


def wpos(o):
    return [round(x, 4) for x in o.matrix_world.translation]


def remove(objs):
    for o in list(objs):
        bpy.data.objects.remove(o, do_unlink=True)


# ------------------------------------------------------------------ 방 / 테이블 / 의자
def do_room():
    info = {"lamps": [], "cameras": {}}
    for o in bpy.data.objects:
        if o.type == 'CAMERA':
            info["cameras"][o.name] = {"pos": wpos(o), "rot": [round(x, 4) for x in o.matrix_world.to_euler()], "fov": round(o.data.angle * 57.2958, 2)}
        if o.type == 'MESH' and any(ms.material and ms.material.name == "Lamp" for ms in o.material_slots):
            info["lamps"].append(wpos(o))
    # 재질: 노이즈 -> 색 경사 -> 바탕색 구조를 Godot 에서 다시 만들 수 있게 값만 뽑는다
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
    remove([o for o in bpy.data.objects if o.type in ('CAMERA', 'LIGHT')])
    remove([o for o in bpy.data.objects if o.type == 'MESH' and any(ms.material and ms.material.name == "Cold air" for ms in o.material_slots)])
    with open(os.path.join(OUT, "room_materials.json"), "w", encoding="utf-8") as f:
        json.dump(mats, f, indent=1)
    with open(os.path.join(OUT, "room_info.json"), "w", encoding="utf-8") as f:
        json.dump(info, f, indent=1)
    export(os.path.join(OUT, "room.glb"))


# ------------------------------------------------------------------ 손 / 괴물
def islands(bm):
    seen, out = set(), []
    for v in bm.verts:
        if v.index in seen:
            continue
        st, isl = [v], []
        seen.add(v.index)
        while st:
            x = st.pop()
            isl.append(x)
            for e in x.link_edges:
                w = e.other_vert(x)
                if w.index not in seen:
                    seen.add(w.index)
                    st.append(w)
        out.append(isl)
    return out


def make_part(name, src, faces_idx, pivot, parent=None):
    """src 메시에서 faces_idx 면만 떼어 새 오브젝트로, 원점은 pivot (월드 좌표)."""
    me = src.data
    bm = bmesh.new()
    bm.from_mesh(me)
    bm.transform(src.matrix_world)
    keep = set(faces_idx)
    bmesh.ops.delete(bm, geom=[f for f in bm.faces if f.index not in keep], context='FACES')
    bm.transform(Matrix.Translation(-Vector(pivot)))
    nm = bpy.data.meshes.new(name)
    bm.to_mesh(nm)
    bm.free()
    for mat in me.materials:
        nm.materials.append(mat)
    ob = bpy.data.objects.new(name, nm)
    bpy.context.scene.collection.objects.link(ob)
    ob["pivot"] = list(pivot)
    if parent:
        # 부모 관절 기준 위치 (새로 만든 오브젝트는 matrix_world 가 아직 갱신 전이라 직접 계산)
        ob.parent = parent
        ob.location = Vector(pivot) - Vector(parent["pivot"])
    else:
        ob.location = Vector(pivot)
    return ob


def do_props():
    made = []
    # 손: 손목(손바닥 아래 끝)을 원점으로
    for src_name, nm in (("Left hand", "HandL"), ("Right hand.001", "HandR")):
        src = bpy.data.objects[src_name]
        vs = [src.matrix_world @ v.co for v in src.data.vertices]
        pivot = Vector(((min(v.x for v in vs) + max(v.x for v in vs)) / 2, min(v.y for v in vs), (min(v.z for v in vs) + max(v.z for v in vs)) / 2))
        made.append(make_part(nm, src, range(len(src.data.polygons)), pivot))
    export(os.path.join(OUT, "hands.glb"), made)

    # 괴물: 원래부터 부위별 조각(섬)으로 되어 있다 -> 관절마다 따로 움직이게 나눈다
    g = bpy.data.objects["Guest"]
    cx0 = 1.8
    bm = bmesh.new()
    bm.from_mesh(g.data)
    bm.verts.ensure_lookup_table()
    mw = g.matrix_world
    groups = {}
    for isl in islands(bm):
        pts = [mw @ v.co for v in isl]
        x0, x1 = min(p.x for p in pts) - cx0, max(p.x for p in pts) - cx0
        z0, z1 = min(p.z for p in pts), max(p.z for p in pts)
        cx = (x0 + x1) / 2
        side = "L" if cx < 0 else "R"
        if abs(cx) > 0.3:
            key = "ArmUpper" + side if z1 > 1.3 else "ArmLower" + side
        elif abs(cx) > 0.05 and z1 < 1.12:
            key = "Thigh" + side if z1 > 0.8 else "Shin" + side
        elif z0 >= 1.6:
            key = "Head"
        else:
            key = "Body"
        fs = set()
        for v in isl:
            for f in v.link_faces:
                fs.add(f.index)
        groups.setdefault(key, set()).update(fs)
    bm.free()
    print("GUEST GROUPS", {k: len(v) for k, v in groups.items()})

    def bbox(key):
        fidx = groups[key]
        pts = [mw @ g.data.vertices[vi].co for fi in fidx for vi in g.data.polygons[fi].vertices]
        return (Vector((min(p.x for p in pts), min(p.y for p in pts), min(p.z for p in pts))),
                Vector((max(p.x for p in pts), max(p.y for p in pts), max(p.z for p in pts))))

    root = bpy.data.objects.new("GuestRoot", None)
    bpy.context.scene.collection.objects.link(root)
    root.location = (cx0, 0, 1.05)                      # 엉덩이 높이
    root["pivot"] = [cx0, 0, 1.05]
    body = make_part("Body", g, groups["Body"], (cx0, 0, 1.05), root)
    head = make_part("Head", g, groups["Head"], (cx0, -0.1, 1.66), body)
    pivots = {}
    for s in ("L", "R"):
        up_mn, up_mx = bbox("ArmUpper" + s)
        lo_mn, lo_mx = bbox("ArmLower" + s)
        sx = up_mx.x if s == "L" else up_mn.x            # 어깨 = 위팔 안쪽 위
        shoulder = (sx - (0.06 if s == "L" else -0.06), (up_mn.y + up_mx.y) / 2, up_mx.z - 0.06)
        elbow = ((lo_mn.x + lo_mx.x) / 2, (lo_mn.y + lo_mx.y) / 2, lo_mx.z - 0.06)
        au = make_part("ArmUpper" + s, g, groups["ArmUpper" + s], shoulder, body)
        make_part("ArmLower" + s, g, groups["ArmLower" + s], elbow, au)
        th_mn, th_mx = bbox("Thigh" + s)
        sh_mn, sh_mx = bbox("Shin" + s)
        hip = ((th_mn.x + th_mx.x) / 2, (th_mn.y + th_mx.y) / 2, th_mx.z - 0.04)
        knee = ((sh_mn.x + sh_mx.x) / 2, (sh_mn.y + sh_mx.y) / 2, sh_mx.z - 0.05)
        th = make_part("Thigh" + s, g, groups["Thigh" + s], hip, root)
        make_part("Shin" + s, g, groups["Shin" + s], knee, th)
        pivots[s] = {"shoulder": shoulder, "elbow": elbow, "hip": hip, "knee": knee}
    print("GUEST PIVOTS", pivots)
    parts = [o for o in bpy.data.objects if o == root or (o.parent and (o.parent == root or o.parent.parent == root or (o.parent.parent and o.parent.parent.parent == root)))]
    export(os.path.join(OUT, "guest.glb"), parts)


# ------------------------------------------------------------------ 주사위
def do_dice():
    d = [o for o in bpy.data.objects if o.type == 'MESH'][0]
    # 원점을 정육면체 가운데로
    vs = [d.matrix_world @ v.co for v in d.data.vertices]
    c = Vector([(min(v[i] for v in vs) + max(v[i] for v in vs)) / 2 for i in range(3)])
    half = max(max(v[i] for v in vs) - min(v[i] for v in vs) for i in range(3)) / 2
    me = d.data
    me.transform(d.matrix_world)
    me.transform(Matrix.Translation(-c))
    d.matrix_world = Matrix.Identity(4)
    d.name = "Die"
    # 어느 면에 눈이 몇 개인지: 검은 재질 면의 중심을 면 방향별로 모아 덩어리 수를 센다
    black = [i for i, m in enumerate(me.materials) if m and m.name == "Black"]
    axes = {"+X": Vector((1, 0, 0)), "-X": Vector((-1, 0, 0)), "+Y": Vector((0, 1, 0)), "-Y": Vector((0, -1, 0)), "+Z": Vector((0, 0, 1)), "-Z": Vector((0, 0, -1))}
    # 검은 면끼리 변을 공유하면 같은 눈 -> 연결 덩어리 = 눈 하나
    bm = bmesh.new()
    bm.from_mesh(me)
    bm.faces.ensure_lookup_table()
    seen = set()
    faces = {k: 0 for k in axes}
    for f in bm.faces:
        if f.material_index not in black or f.index in seen:
            continue
        st, isl = [f], []
        seen.add(f.index)
        while st:
            x = st.pop()
            isl.append(x)
            for e in x.edges:
                for y in e.link_faces:
                    if y.material_index in black and y.index not in seen:
                        seen.add(y.index)
                        st.append(y)
        cen = sum((x.calc_center_median() for x in isl), Vector()) / len(isl)
        k = max(axes, key=lambda a: cen.dot(axes[a]))
        faces[k] += 1
    bm.free()
    print("DICE FACES", faces, "half", half)
    with open(os.path.join(OUT, "dice_info.json"), "w", encoding="utf-8") as f:
        json.dump({"faces": faces, "half": half, "materials": [m.name for m in me.materials]}, f, indent=1)
    export(os.path.join(OUT, "dice.glb"), [d])


# ------------------------------------------------------------------ 새 괴물 (Vespers_II_ReRig)
# 뼈대와 표정 셰이프키는 그대로 두고, 77만 정점짜리 털만 실시간용으로 가볍게 다시 만든다.
# 손(Arms | articulated hands)은 텍스처를 입힌 채 따로 내보낸다 (손바닥뼈 + 마디 셋인 손가락).
def do_vespers():
    import random
    from mathutils import noise
    random.seed(7)
    arm = [o for o in bpy.data.objects if o.type == 'ARMATURE'][0]
    face = bpy.data.objects["FACE | Expressions"]
    base = {}
    for m in bpy.data.materials:
        if m.node_tree:
            for n in m.node_tree.nodes:
                if n.type == 'BSDF_PRINCIPLED':
                    base[m.name] = (list(n.inputs['Base Color'].default_value[:3]), n.inputs['Roughness'].default_value,
                                    n.inputs['Metallic'].default_value, any(x.type == 'TEX_NOISE' for x in m.node_tree.nodes))

    def bone_name(n):
        return n.replace(".", "_")

    def shade(p, mat):
        c, _, _, noisy = base[mat]
        k = 1.0
        if noisy:
            v = 0.5 + 0.5 * noise.noise(p * 9.0) + 0.2 * noise.noise(p * 27.0)
            k = 0.35 + 0.65 * max(0.0, min(1.0, (v - 0.26) / 0.44))
        return [x * k for x in c] + [1.0]

    V, F, C, W = [], [], [], []
    hands = bpy.data.objects.get("Arms | articulated hands")

    # 털 가닥 = 3각/5각 단면 링이 이어진 관. (남길 비율, 남길 링 수, 굵기, 이 높이 아래는 버림)
    HAIR = {"03 | Mantle": (1.0, 5, 1.12, -9), "Groom | 03 | Mantle": (0.6, 5, 1.3, 2.6),
            "04 | Veil": (1.0, 8, 1.05, -9), "Groom | 04 | Veil": (0.7, 7, 1.25, -9)}
    for o in [x for x in bpy.data.objects if x.type == 'MESH' and x != face and x != hands]:
        me, mw = o.data, o.matrix_world
        names = [bone_name(g.name) for g in o.vertex_groups]
        co = [mw @ v.co for v in me.vertices]
        wt = [{names[g.group]: g.weight for g in v.groups if g.weight > 0.001} for v in me.vertices]
        if o.name not in HAIR:
            off = len(V)
            mat_of = {}
            for p in me.polygons:
                F.append([off + i for i in p.vertices])
                for i in p.vertices:
                    mat_of[i] = me.materials[p.material_index].name
            for i, p in enumerate(co):
                V.append(p)
                C.append(shade(p, mat_of.get(i, "Ash")))
                W.append(wt[i])
            continue
        keep, rings_n, thick, cut_z = HAIR[o.name]
        bm = bmesh.new()
        bm.from_mesh(me)
        kept = raw = 0
        for isl in islands(bm):
            ids = sorted(v.index for v in isl)
            fs = {f for v in isl for f in v.link_faces}
            sides = 5 if any(len(f.verts) == 5 for f in fs) else 3
            mat = me.materials[next(iter(fs)).material_index].name
            if len(ids) % sides or ids[-1] - ids[0] + 1 != len(ids) or len(ids) > 100:
                raw += 1
                remap = {i: len(V) + k for k, i in enumerate(ids)}
                for i in ids:
                    V.append(co[i]); C.append(shade(co[i], mat)); W.append(wt[i])
                for f in fs:
                    F.append([remap[v.index] for v in f.verts])
                continue
            if max(co[i].z for i in ids) < cut_z or random.random() > keep:
                continue
            kept += 1
            total = len(ids) // sides
            n = min(total, rings_n)
            tint = random.uniform(0.75, 1.3)
            off = len(V)
            pick = [0, 2, 3] if sides == 5 else [0, 1, 2]
            for r in range(n):
                ring = ids[0] + round(r * (total - 1) / (n - 1)) * sides
                cen = sum((co[ring + k] for k in range(sides)), Vector()) / sides
                for k in pick:
                    i = ring + k
                    V.append(cen + (co[i] - cen) * thick)
                    C.append([x * w * tint * (0.7 + 0.5 * r / (n - 1)) for x, w in zip(base[mat][0], (0.3, 0.36, 0.46))] + [1.0])   # 게임의 주황 조명 아래서도 검게 보이도록
                    W.append(wt[i])
            for r in range(n - 1):
                for k in range(3):
                    a, b = off + r * 3 + k, off + r * 3 + (k + 1) % 3
                    F.append([a, b, b + 3, a + 3])
        bm.free()
        print("HAIR", o.name, "kept", kept, "raw", raw)

    me = bpy.data.meshes.new("VesperBody")
    me.from_pydata([tuple(p) for p in V], [], F)
    me.polygons.foreach_set("use_smooth", [True] * len(me.polygons))
    ca = me.color_attributes.new(name="Col", type='FLOAT_COLOR', domain='POINT')
    ca.data.foreach_set("color", [x for c in C for x in c])
    me.color_attributes.active_color = ca
    mat = bpy.data.materials.new("Fur")
    me.materials.append(mat)
    bm = bmesh.new()
    bm.from_mesh(me)
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    bm.to_mesh(me)
    bm.free()
    body = bpy.data.objects.new("VesperBody", me)
    bpy.context.scene.collection.objects.link(body)
    vg = {bone_name(b.name): body.vertex_groups.new(name=bone_name(b.name)) for b in arm.data.bones}
    for i, w in enumerate(W):
        for k, x in w.items():
            if k in vg:
                vg[k].add([i], x, 'REPLACE')
    body.parent = arm
    body.modifiers.new("Armature", 'ARMATURE').object = arm

    for b in arm.data.bones:
        b.name = bone_name(b.name)          # 얼굴의 정점 그룹 이름도 블렌더가 함께 바꾼다
    keys = {"Jaw open": "JawOpen", "Smile | corners": "Smile", "Snarl | expose teeth": "Snarl", "Brow | corrugator": "Brow",
            "Squint | lids": "Squint", "Nostril flare": "Nostril", "Eyes wide": "EyesWide", "Upper lip": "UpperLip"}
    bpy.context.view_layer.objects.active = face
    face.active_shape_key_index = face.data.shape_keys.key_blocks.find("Mandible | jaw bone")
    face.shape_key_remove(face.active_shape_key)      # Jaw open 과 같은 모양
    face.data.shape_keys.animation_data_clear()
    for k in face.data.shape_keys.key_blocks:
        k.name = keys.get(k.name, k.name)
        k.value = 0.0
    face.name = "VesperFace"
    img = bpy.data.images["idle.png"]
    for i, m in enumerate(face.data.materials):
        c, r, me_, noisy = base[m.name]
        nm = bpy.data.materials.new("F_" + m.name.split(" ")[0])
        if not nm.node_tree:
            nm.use_nodes = True
        p = nm.node_tree.nodes["Principled BSDF"]
        p.inputs['Base Color'].default_value = [x * (0.75 if noisy else 1.0) for x in c] + [1.0]
        p.inputs['Roughness'].default_value = r
        p.inputs['Metallic'].default_value = me_
        if m.name.startswith("Porcelain"):
            t = nm.node_tree.nodes.new('ShaderNodeTexImage')
            t.image = img
            nm.node_tree.links.new(t.outputs['Color'], p.inputs['Base Color'])
        face.data.materials[i] = nm
    print("VESPER verts", len(V), "faces", len(F), "tris", sum(len(f) - 2 for f in F))
    out = [arm, body, face]
    if hands:
        # 손: 색(풍화 정도 Weathering 을 곱한다), 노멀, 거칠기/금속 텍스처를 glTF 가 읽는 모양으로 다시 잇는다
        hm = hands.data
        we = hm.attributes.get("Weathering")
        fb = hm.attributes.get("Forearm blend")
        cols = []
        for i in range(len(hm.vertices)):
            c = list(we.data[i].vector) if we else [1.0, 1.0, 1.0]
            k = fb.data[i].value if fb else 0.0          # 팔뚝 쪽은 블렌더에서도 거친 피부색으로 바뀐다
            c = [a * (1.0 - k) + b * k for a, b in zip(c, (0.62, 0.52, 0.47))]
            cols += [max(0.0, min(1.0, x)) for x in c] + [1.0]
        ca = hm.color_attributes.new(name="Col", type='FLOAT_COLOR', domain='POINT')
        ca.data.foreach_set("color", cols)
        hm.color_attributes.active_color = ca
        print("HANDS weathering", we is not None, "min", round(min(cols[0::4]), 3), "max", round(max(cols[0::4]), 3))
        img = {k: bpy.data.images["monster_character_3d_model_" + k] for k in ("basecolor", "normal", "rm")}
        nm = bpy.data.materials.new("VesperHands")
        if not nm.node_tree:
            nm.use_nodes = True
        nt = nm.node_tree
        pb = nt.nodes["Principled BSDF"]
        def tex(k):
            t = nt.nodes.new('ShaderNodeTexImage')
            t.image = img[k]
            return t
        bc = tex("basecolor")                # 풍화(Col)는 Godot 에서 정점 색으로 곱한다 (devil.gd)
        nt.links.new(bc.outputs['Color'], pb.inputs['Base Color'])
        rm = tex("rm")
        sp = nt.nodes.new('ShaderNodeSeparateColor')
        nt.links.new(rm.outputs['Color'], sp.inputs['Color'])
        nt.links.new(sp.outputs['Green'], pb.inputs['Roughness'])
        nt.links.new(sp.outputs['Blue'], pb.inputs['Metallic'])
        nmap = nt.nodes.new('ShaderNodeNormalMap')
        nt.links.new(tex("normal").outputs['Color'], nmap.inputs['Color'])
        nt.links.new(nmap.outputs['Normal'], pb.inputs['Normal'])
        hm.materials.clear()
        hm.materials.append(nm)
        hands.name = "VesperHands"
        out.append(hands)
        print("HANDS verts", len(hm.vertices), "faces", len(hm.polygons))
    bpy.ops.object.select_all(action='DESELECT')
    for o in out:
        o.hide_set(False)
        o.select_set(True)
    bpy.ops.export_scene.gltf(filepath=os.path.join(OUT, "vespers.glb"), export_format='GLB', use_selection=True,
                              export_apply=False, export_animations=False, export_morph=True, export_morph_normal=True,
                              export_skins=True, export_vertex_color='ACTIVE', export_yup=True, export_cameras=False, export_lights=False,
                              export_image_format='AUTO')


{"room": do_room, "props": do_props, "dice": do_dice, "vespers": do_vespers}[MODE]()
