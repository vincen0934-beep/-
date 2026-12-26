"""장비 85개의 모형(models/items/<이름>.glb)과 그림(images/items/<이름>.png)을 만든다.
python 3.11 에 bpy 를 깔고 (pip install bpy==4.5.18):
    python tools/item_art/make.py [이름 ...] [--icon] [--model] [--out 폴더] [--size 256] [--spp 48]
--icon 이나 --model 만 적으면 그것만 만든다. 모형을 빚는 법은 items.py, 재질과 도구는 kit.py 에 있다.
"""
import math
import os
import sys
import traceback

import bpy
from mathutils import Matrix, Vector

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)
import items                                   # noqa: E402
import kit                                     # noqa: E402

ROOT = os.path.dirname(os.path.dirname(HERE))
TEX = 512
TRIS = 9000


def opt(k, d):
    return sys.argv[sys.argv.index(k) + 1] if k in sys.argv else d


def scene(size, spp):
    s = bpy.context.scene
    s.render.engine = "CYCLES"
    s.cycles.device = "CPU"
    s.cycles.samples = spp
    s.cycles.use_adaptive_sampling = True
    s.cycles.adaptive_threshold = 0.03
    s.cycles.use_denoising = True
    s.cycles.denoiser = "OPENIMAGEDENOISE"
    s.cycles.max_bounces = 6
    s.cycles.transparent_max_bounces = 12
    s.cycles.sample_clamp_indirect = 4.0
    s.render.film_transparent = True
    s.render.resolution_x = s.render.resolution_y = size
    s.render.image_settings.file_format = "PNG"
    s.render.image_settings.color_mode = "RGBA"
    s.view_settings.view_transform = "Khronos PBR Neutral"      # 불꽃과 보석의 색이 바래지 않는다
    s.view_settings.exposure = 0.35
    # 쇠붙이에 비칠 방: 위는 따뜻한 빛, 옆은 어둠, 아래는 붉은 기운
    w = bpy.data.worlds.new("w")
    s.world = w
    w.use_nodes = True
    t = w.node_tree
    t.nodes.clear()
    tc = t.nodes.new("ShaderNodeTexCoord")
    sep = t.nodes.new("ShaderNodeSeparateXYZ")
    mr = t.nodes.new("ShaderNodeMapRange")
    mr.inputs[1].default_value = -1.0
    rp = t.nodes.new("ShaderNodeValToRGB")
    e = rp.color_ramp.elements
    for _ in range(3):
        e.new(0.5)
    for q, (p, c) in zip(e, [(0.0, (0.10, 0.035, 0.02)), (0.42, (0.03, 0.022, 0.025)), (0.55, (0.10, 0.09, 0.10)), (0.75, (0.42, 0.33, 0.25)), (1.0, (0.75, 0.66, 0.55))]):
        q.position = p
        q.color = (*c, 1)
    bg = t.nodes.new("ShaderNodeBackground")
    bg.inputs[1].default_value = 0.8
    out = t.nodes.new("ShaderNodeOutputWorld")
    for a, b in ((tc.outputs["Generated"], sep.inputs[0]), (sep.outputs[2], mr.inputs[0]), (mr.outputs[0], rp.inputs[0]), (rp.outputs[0], bg.inputs[0]), (bg.outputs[0], out.inputs[0])):
        t.links.new(a, b)


def area(p, power, size, color, look=(0, 0, 0)):
    l = bpy.data.lights.new("a", "AREA")
    l.energy = power
    l.size = size
    l.color = color
    o = bpy.data.objects.new("a", l)
    bpy.context.collection.objects.link(o)
    o.location = p
    o.rotation_euler = (Vector(look) - Vector(p)).to_track_quat("-Z", "Y").to_euler()
    return o


def join(id):
    """조각을 한 덩어리로 묶고, 가운데를 맞추고, 크기를 고르게 한다"""
    P = kit.PARTS
    bpy.ops.object.select_all(action="DESELECT")
    for o in P:
        o.select_set(True)
    bpy.context.view_layer.objects.active = P[0]
    if len(P) > 1:
        bpy.ops.object.join()
    o = bpy.context.view_layer.objects.active
    o.name = id
    o.data.name = id
    roll = items.ITEMS[id][1].get("roll", 0.0)
    o.data.transform(kit.R(0, roll, 0))
    c = [v.co for v in o.data.vertices]
    lo = Vector([min(q[i] for q in c) for i in range(3)])
    hi = Vector([max(q[i] for q in c) for i in range(3)])
    k = 1.2 / max(hi - lo)
    o.data.transform(Matrix.Scale(k, 4) @ Matrix.Translation(-(lo + hi) / 2))
    return o


def icon(o, id, path, size):
    v = items.ITEMS[id][1]
    az, el = math.radians(v.get("az", 24)), math.radians(v.get("el", 20))
    d = Vector((-math.sin(az) * math.cos(el), -math.cos(az) * math.cos(el), math.sin(el)))
    cd = bpy.data.cameras.new("c")
    cam = bpy.data.objects.new("c", cd)
    bpy.context.collection.objects.link(cam)
    cd.sensor_width = 36
    cd.lens = 110
    rot = (-d).to_track_quat("-Z", "Y")
    cam.rotation_euler = rot.to_euler()
    x, y = rot @ Vector((1, 0, 0)), rot @ Vector((0, 1, 0))
    pts = [q.co for q in o.data.vertices][:: max(1, len(o.data.vertices) // 6000)]
    dist = 6.0
    f = cd.lens / cd.sensor_width
    pos = d * dist
    for _ in range(4):                         # 화면에 꽉 차게: 비친 네모의 가운데와 크기를 맞춘다
        u = [(q - pos).dot(x) / -(q - pos).dot(d) * f for q in pts]
        w = [(q - pos).dot(y) / -(q - pos).dot(d) * f for q in pts]
        cu, cw = (min(u) + max(u)) / 2, (min(w) + max(w)) / 2
        pos += x * cu / f * dist + y * cw / f * dist
        s = max(max(u) - min(u), max(w) - min(w)) / 0.95
        pos += d * dist * (s - 1.0)
        dist *= s
    cam.location = pos
    s = bpy.context.scene
    s.camera = cam
    L = [area(Vector(pos) * 0.0 + (d * 1.6 + Vector((0, 0, 1.9)) - x * 1.7), 88, 1.3, (1.0, 0.84, 0.64)),      # 왼쪽 위 등불
         area(d * -1.7 + x * 1.9 + Vector((0, 0, 0.9)), 95, 0.9, (0.55, 0.72, 1.0)),                             # 오른쪽 뒤 푸른 테두리
         area(d * -1.9 - x * 1.7 + Vector((0, 0, 0.5)), 55, 0.8, (1.0, 0.42, 0.2)),                              # 왼쪽 뒤 붉은 테두리
         area(d * 2.6 + x * 1.0 - y * 0.5, 16, 2.2, (0.95, 0.9, 1.0))]
    s.render.filepath = path
    bpy.ops.render.render(write_still=True)
    for q in L + [cam]:
        bpy.data.objects.remove(q)


def bake(o, id, path):
    """무늬를 그림 한 장으로 구워 가벼운 glb 로 내보낸다: 몸(색, 거칠기와 쇠), 빛나는 것, 유리"""
    s = bpy.context.scene
    used = {p.material_index for p in o.data.polygons}
    n = sum(len(p.vertices) - 2 for p in o.data.polygons)
    if n > TRIS:
        kit.mod(o, "DECIMATE", ratio=TRIS / n)
    kit.mod(o, "TRIANGULATE")
    bpy.context.view_layer.objects.active = o
    o.select_set(True)
    bpy.ops.object.mode_set(mode="EDIT")
    bpy.ops.mesh.select_all(action="SELECT")
    bpy.ops.uv.smart_project(angle_limit=math.radians(60), island_margin=0.004)
    bpy.ops.object.mode_set(mode="OBJECT")
    img = {}
    s.cycles.samples = 12
    s.render.bake.margin = 6
    s.render.bake.use_clear = True
    for what, size in (("color", TEX), ("orm", TEX // 2)):
        im = bpy.data.images.new(id + "_" + what, size, size)
        if what == "orm":
            im.colorspace_settings.name = "Non-Color"
        img[what] = im
        for i in used:
            m = o.data.materials[i]
            g, col, ro, out = kit.MATS[m.name]
            tn = g.t.nodes.get("bake") or g.n("TexImage")
            tn.name = "bake"
            tn.image = im
            g.t.nodes.active = tn
            em = g.t.nodes.get("bakeem") or g.n("Emission")
            em.name = "bakeem"
            for l in list(em.inputs[0].links):
                g.t.links.remove(l)
            if what == "color":
                if col is not None:
                    g.t.links.new(col, em.inputs[0])
                else:
                    em.inputs[0].default_value = m["tint"]
            else:
                c = g.t.nodes.get("bakeorm") or g.n("CombineColor")
                c.name = "bakeorm"
                c.inputs[0].default_value = 1.0
                if ro is not None:
                    g.t.links.new(ro, c.inputs[1])
                else:
                    c.inputs[1].default_value = 0.5
                c.inputs[2].default_value = m.get("metal", 0.0) * 0.4      # 비출 하늘이 없는 방이라 쇠를 다 살리면 새까맣다
                g.t.links.new(c.outputs[0], em.inputs[0])
            g.t.links.new(em.outputs[0], out.inputs[0])
        bpy.ops.object.bake(type="EMIT")
        im.pack()
    # 내보낼 재질 셋으로 바꾼다
    kinds = []
    mats = {}
    remap = {}
    for i in sorted(used):
        m = o.data.materials[i]
        k = m["kind"]
        key = m.name if k == "glass" else k
        if key not in mats:
            q = bpy.data.materials.new("Art_%s_%s" % (id, key))
            q.use_nodes = True
            t = q.node_tree
            p = next(x for x in t.nodes if x.type == "BSDF_PRINCIPLED")
            if k == "glass":
                p.inputs["Base Color"].default_value = m["tint"]
                p.inputs["Alpha"].default_value = m["alpha"]
                p.inputs["Roughness"].default_value = 0.1
                q.blend_method = "BLEND"
            else:
                a = t.nodes.new("ShaderNodeTexImage")
                a.image = img["color"]
                t.links.new(a.outputs[0], p.inputs["Base Color"])
                if k == "glow":
                    t.links.new(a.outputs[0], p.inputs["Emission Color"])
                    p.inputs["Emission Strength"].default_value = 1.0
                else:
                    b = t.nodes.new("ShaderNodeTexImage")
                    b.image = img["orm"]
                    c = t.nodes.new("ShaderNodeSeparateColor")
                    t.links.new(b.outputs[0], c.inputs[0])
                    t.links.new(c.outputs[1], p.inputs["Roughness"])
                    t.links.new(c.outputs[2], p.inputs["Metallic"])
            mats[key] = len(kinds)
            kinds.append(q)
        remap[i] = mats[key]
    ids = [remap[p.material_index] for p in o.data.polygons]
    o.data.materials.clear()
    for q in kinds:
        o.data.materials.append(q)
    o.data.polygons.foreach_set("material_index", ids)
    for a in ("loc", "h"):
        o.data.attributes.remove(o.data.attributes[a])
    bpy.ops.object.select_all(action="DESELECT")
    o.select_set(True)
    bpy.ops.export_scene.gltf(filepath=path, export_format="GLB", use_selection=True, export_image_format="JPEG", export_jpeg_quality=86, export_yup=True, export_animations=False)


def main():
    a = sys.argv[1:]
    want = [x for x in a if x in items.ITEMS] or list(items.ITEMS)
    both = "--icon" not in a and "--model" not in a
    out = opt("--out", "")
    d_icon = out or os.path.join(ROOT, "images", "items")
    d_model = out or os.path.join(ROOT, "models", "items")
    size = int(opt("--size", 256))
    bpy.ops.wm.read_factory_settings(use_empty=True)
    scene(size, int(opt("--spp", 48)))
    for id in want:
        kit.reset()
        kit.materials()
        try:
            items.ITEMS[id][0]()
        except Exception:                      # 하나가 틀려도 나머지는 계속 만든다
            traceback.print_exc()
            continue
        o = join(id)
        if both or "--icon" in a:
            bpy.context.scene.cycles.samples = int(opt("--spp", 48))
            icon(o, id, os.path.join(d_icon, id + ".png"), size)
        if both or "--model" in a:
            bake(o, id, os.path.join(d_model, id + ".glb"))
        print("ART", id, len(o.data.polygons), flush=True)


main()
