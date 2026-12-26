"""장비 모형을 빚는 도구 모음 (Blender 의 파이썬, bpy 4.5).
좌표는 오른쪽 +X, 위 +Z, 보는 쪽 -Y. 각도는 도(degree). 모든 조각은 "loc" 속성에 제 좌표를 지녀서
나뭇결이나 긁힌 자국이 조각의 긴 쪽을 따라간다.
"""
import math
import random

import bmesh
import bpy
from mathutils import Euler, Matrix, Quaternion, Vector, noise

V = Vector
PARTS = []                                     # 지금 만드는 장비의 조각들
rnd = random.Random(7)


def reset():
    PARTS.clear()
    rnd.seed(7)
    for o in list(bpy.data.objects):
        bpy.data.objects.remove(o)
    for m in list(bpy.data.meshes):
        bpy.data.meshes.remove(m)


def R(x=0.0, y=0.0, z=0.0):
    return Euler((math.radians(x), math.radians(y), math.radians(z))).to_matrix().to_4x4()


# ---------------------------------------------------------------- 재질
MATS = {}


def lin(h):
    if not isinstance(h, str):
        return (*h[:3], 1.0)
    c = [int(h[i:i + 2], 16) / 255 for i in (0, 2, 4)]
    return (*[x / 12.92 if x < 0.04045 else ((x + 0.055) / 1.055) ** 2.4 for x in c], 1.0)


class G:
    """노드를 짧게 잇는다"""
    def __init__(self, name):
        self.m = bpy.data.materials.new(name)
        self.m.use_nodes = True
        self.t = self.m.node_tree
        self.t.nodes.clear()

    def n(self, kind, inp=None, **kw):
        q = self.t.nodes.new("ShaderNode" + kind)
        for k, v in kw.items():
            setattr(q, k, v)
        for k, v in (inp or {}).items():
            s = q.inputs[k]
            if isinstance(v, bpy.types.NodeSocket):
                self.t.links.new(v, s)
            else:
                s.default_value = v
        return q

    def math(self, op, a, b=0.0, clamp=False):
        return self.n("Math", {0: a, 1: b}, operation=op, use_clamp=clamp).outputs[0]

    def mix(self, f, a, b, blend="MIX"):
        q = self.n("Mix", data_type="RGBA", blend_type=blend)
        for i, v in ((0, f), (6, a), (7, b)):
            if isinstance(v, bpy.types.NodeSocket):
                self.t.links.new(v, q.inputs[i])
            else:
                q.inputs[i].default_value = v
        return q.outputs[2]

    def ramp(self, f, stops):
        q = self.n("ValToRGB", {0: f})
        e = q.color_ramp.elements
        while len(e) < len(stops):
            e.new(0.5)
        for i, (p, c) in enumerate(stops):
            e[i].position = p
            e[i].color = lin(c) if isinstance(c, str) else (c, c, c, 1)
        return q.outputs[0]


def pbr(name, c1, c2, rough=0.5, metal=0.0, scale=5.0, bump=0.15, wear=None, grime=0.75, kind="noise", spec=0.5, sss=0.0,
        glow=0.0, coat=0.0, stain=None):
    """바탕색 두 가지를 무늬로 섞고, 틈에는 때를, 모서리에는 닳은 빛을 준다"""
    g = G(name)
    at = g.n("Attribute", attribute_name="loc").outputs["Vector"]
    st = {"wood": (6, 6, 0.55), "brush": (9, 9, 0.7), "hair": (12, 12, 0.5)}.get(kind, (1, 1, 1))
    mp = g.n("Mapping", {"Vector": at, "Scale": st}).outputs[0]
    if kind == "wood":
        a = g.n("TexNoise", {"Vector": mp, "Scale": scale * 0.45, "Detail": 9.0, "Roughness": 0.65, "Distortion": 0.7}).outputs[0]
        f = g.ramp(a, [(0.3, 0.0), (0.46, 0.75), (0.52, 0.25), (0.72, 1.0)])
    elif kind == "cloth":
        w1 = g.n("TexWave", {"Vector": at, "Scale": scale * 11.0, "Distortion": 1.5}, bands_direction="Z").outputs[1]
        w2 = g.n("TexWave", {"Vector": at, "Scale": scale * 11.0, "Distortion": 1.5}, bands_direction="X").outputs[1]
        w = g.math("MULTIPLY", w1, w2)
        n = g.n("TexNoise", {"Vector": at, "Scale": scale, "Detail": 6.0}).outputs[0]
        f = g.math("ADD", g.math("MULTIPLY", w, 0.35), g.math("MULTIPLY", n, 0.75))
    elif kind == "cell":
        v = g.n("TexVoronoi", {"Vector": at, "Scale": scale}, feature="DISTANCE_TO_EDGE").outputs[0]
        f = g.ramp(v, [(0.0, 0.0), (0.12, 1.0)])
    elif kind == "hammer":
        v = g.n("TexVoronoi", {"Vector": at, "Scale": scale}, feature="SMOOTH_F1").outputs[0]
        n = g.n("TexNoise", {"Vector": at, "Scale": scale * 0.6, "Detail": 8.0}).outputs[0]
        f = g.math("ADD", g.math("MULTIPLY", v, 0.5), g.math("MULTIPLY", n, 0.6))
    else:
        n = g.n("TexNoise", {"Vector": mp, "Scale": scale, "Detail": 9.0, "Roughness": 0.62}).outputs[0]
        f = g.ramp(n, [(0.32, 0.0), (0.68, 1.0)])
    col = g.mix(f, lin(c1), lin(c2))
    ro = g.math("ADD", g.math("MULTIPLY", f, 0.22), rough - 0.11, True)
    if stain:                                  # 군데군데 녹, 곰팡이, 피
        n = g.n("TexNoise", {"Vector": at, "Scale": stain[1], "Detail": 7.0, "Roughness": 0.7}).outputs[0]
        k = g.ramp(n, [(stain[2], 0.0), (stain[2] + 0.07, 1.0)])
        col = g.mix(k, col, lin(stain[0]))
        ro = g.math("ADD", ro, g.math("MULTIPLY", k, 0.25), True)
    ao = g.n("AmbientOcclusion", {"Distance": 0.22}, samples=6).outputs[1]
    dark = g.ramp(ao, [(0.12, 1.0 - grime), (0.75, 1.0)])
    if wear:
        bv = g.n("Bevel", {"Radius": 0.022}, samples=6).outputs[0]
        nn = g.n("NewGeometry").outputs["Normal"]
        d = g.n("VectorMath", {0: bv, 1: nn}, operation="DOT_PRODUCT").outputs["Value"]
        e = g.math("MULTIPLY", g.math("SUBTRACT", 1.0, d), 7.0, True)
        e = g.math("MULTIPLY", e, g.math("MULTIPLY", ao, g.math("ADD", f, 0.45), True), True)
        col = g.mix(e, col, lin(wear))
    col = g.mix(1.0, col, dark, "MULTIPLY")
    b = g.n("Bump", {"Strength": min(1.0, bump * 3.0), "Distance": 0.03, "Height": f}).outputs[0]
    p = g.n("BsdfPrincipled", {"Base Color": col, "Roughness": ro, "Metallic": metal, "Normal": b, "Specular IOR Level": spec, "Coat Weight": coat, "Coat Roughness": 0.12})
    if sss:
        p.inputs["Subsurface Weight"].default_value = sss
        p.inputs["Subsurface Radius"].default_value = (0.09, 0.05, 0.035)
        p.inputs["Subsurface Scale"].default_value = 1.0
    if glow:
        g.t.links.new(col, p.inputs["Emission Color"])
        p.inputs["Emission Strength"].default_value = glow
    o = g.n("OutputMaterial", {"Surface": p.outputs[0]})
    g.m["kind"] = "body"
    g.m["rough"] = rough
    g.m["metal"] = metal
    g.m["glow"] = glow
    MATS[name] = (g, col, ro, o)
    return name


def shine(name, stops, power, src="h"):
    """스스로 빛나는 것: 밑에서 끝으로(h) 색이 바뀐다"""
    g = G(name)
    h = g.n("Attribute", attribute_name=src).outputs["Fac"]
    col = g.ramp(h, stops)
    em = g.n("Emission", {"Color": col, "Strength": power})
    o = g.n("OutputMaterial", {"Surface": em.outputs[0]})
    g.m["kind"] = "glow"
    MATS[name] = (g, col, None, o)
    return name


def cracks(name, stone, hot, scale, power, width=0.09):
    """갈라진 틈으로 속불이 보이는 것 (숯, 불타는 심장)"""
    g = G(name)
    at = g.n("Attribute", attribute_name="loc").outputs["Vector"]
    n = g.n("TexNoise", {"Vector": at, "Scale": scale, "Detail": 4.0}).outputs[1]
    wob = g.mix(0.16, at, n)
    v = g.n("TexVoronoi", {"Vector": wob, "Scale": scale}, feature="DISTANCE_TO_EDGE").outputs[0]
    k = g.ramp(v, [(0.0, 1.0), (width, 0.0)])
    big = g.n("TexNoise", {"Vector": at, "Scale": scale * 0.45, "Detail": 3.0}).outputs[0]
    k = g.math("MULTIPLY", k, g.ramp(big, [(0.35, 0.15), (0.55, 1.0)]))
    n2 = g.n("TexNoise", {"Vector": at, "Scale": scale * 4, "Detail": 8.0}).outputs[0]
    base = g.mix(n2, lin(stone[0]), lin(stone[1]))
    hotc = g.ramp(k, [(0.0, "000000"), (0.35, hot[0]), (0.8, hot[1]), (1.0, hot[2])])
    b = g.n("Bump", {"Strength": 0.6, "Distance": 0.03, "Height": g.math("SUBTRACT", n2, k)}).outputs[0]
    p = g.n("BsdfPrincipled", {"Base Color": base, "Roughness": 0.65, "Normal": b, "Emission Color": hotc, "Emission Strength": power})
    o = g.n("OutputMaterial", {"Surface": p.outputs[0]})
    g.m["kind"] = "glow"
    MATS[name] = (g, g.mix(1.0, base, hotc, "ADD"), None, o)
    return name


def glass(name, tint, alpha, rough=0.03, edge="ffffff"):
    """유리: 정면은 비치고 가장자리로 갈수록 빛난다"""
    g = G(name)
    lw = g.n("LayerWeight", {"Blend": 0.35})
    tr = g.n("BsdfTransparent", {"Color": (1, 1, 1, 1)}).outputs[0]
    df = g.n("BsdfPrincipled", {"Base Color": lin(tint), "Roughness": 0.15, "Specular IOR Level": 0.8, "Coat Weight": 0.6})
    a = g.n("MixShader", {0: g.math("ADD", alpha, g.math("MULTIPLY", g.math("POWER", lw.outputs[1], 3.0), 0.5), True), 1: tr, 2: df.outputs[0]}).outputs[0]
    gl = g.n("BsdfGlossy", {"Color": lin(edge), "Roughness": rough}).outputs[0]
    s = g.n("MixShader", {0: g.math("MULTIPLY", lw.outputs[0], 0.75), 1: a, 2: gl}).outputs[0]
    o = g.n("OutputMaterial", {"Surface": s})
    g.m["kind"] = "glass"
    g.m["tint"] = lin(tint)
    g.m["alpha"] = min(alpha + 0.16, 1.0)
    MATS[name] = (g, None, None, o)
    return name


def materials():
    MATS.clear()
    for m in list(bpy.data.materials):
        bpy.data.materials.remove(m)
    # 쇠붙이
    pbr("steel", "8d929b", "c3c8d0", 0.3, 1.0, 4, 0.05, "f4f6ff", kind="brush")
    pbr("oldsteel", "6b6d74", "a3a5ab", 0.42, 0.95, 5, 0.1, "e6e8f0", stain=("5a3018", 3.2, 0.58))
    pbr("iron", "34353b", "5c5e66", 0.48, 0.85, 7, 0.16, "a9adb8", kind="hammer")
    pbr("black", "17171b", "303038", 0.42, 0.75, 7, 0.12, "8a90a2", kind="hammer")
    pbr("rust", "5b2c14", "9c5426", 0.82, 0.3, 6, 0.3, "b9a08c", stain=("2d1a12", 5, 0.56))
    pbr("brass", "8a5f20", "c99a45", 0.34, 1.0, 5, 0.08, "ffe3a0", stain=("3f3a22", 3, 0.62))
    pbr("gold", "b87a18", "eeb542", 0.26, 1.0, 4, 0.05, "ffe9a6")
    pbr("silver", "a4a8b2", "d8dce4", 0.27, 0.8, 5, 0.05, "ffffff", stain=("4b4a50", 3, 0.64))
    pbr("bronze", "5a3a1a", "96682f", 0.4, 1.0, 6, 0.14, "e2b56c", kind="hammer", stain=("3a5c4a", 3, 0.6))
    # 나무, 가죽, 천
    pbr("wood", "3a2110", "8a5630", 0.62, 0, 5, 0.3, "c08a55", kind="wood")
    pbr("palewood", "6e4a2a", "b98a56", 0.66, 0, 5, 0.25, "e0b985", kind="wood")
    pbr("darkwood", "1f120b", "52301b", 0.5, 0, 5, 0.3, "8d5d38", kind="wood")
    pbr("redwood", "3d120c", "7e2c1c", 0.42, 0, 5, 0.2, "b5593c", kind="wood")
    pbr("leather", "3b2012", "6d4024", 0.55, 0, 11, 0.25, "a8703f")
    pbr("darkleather", "17120f", "3a2c24", 0.45, 0, 11, 0.25, "7c6350")
    pbr("linen", "9a8768", "d3c2a0", 0.92, 0, 7, 0.2, kind="cloth")
    pbr("blackcloth", "15131a", "35303f", 0.85, 0, 6, 0.2, "5d566c", kind="cloth")
    pbr("greycloth", "4b4747", "8f8984", 0.92, 0, 6, 0.2, "b5aea6", kind="cloth")
    pbr("redcloth", "5c0a10", "a51d20", 0.8, 0, 6, 0.2, "d85a4a", kind="cloth")
    pbr("nightcloth", "0f1026", "2b2c5a", 0.6, 0, 5, 0.12, "6a6cc0", kind="cloth")
    pbr("rope", "8a6a40", "d9b67c", 0.95, 0, 14, 0.4, kind="hair")
    pbr("redthread", "6a0710", "c0202a", 0.6, 0, 14, 0.3, kind="hair")
    pbr("paper", "a5824f", "e0c892", 0.9, 0, 4, 0.12, "f3dfb0", stain=("7a5228", 2.4, 0.6))
    pbr("feather", "0b0c12", "262a3a", 0.35, 0.2, 9, 0.35, "5a6488", kind="hair", coat=0.3)
    # 몸에서 나온 것
    pbr("bone", "a98d62", "e8d9b4", 0.55, 0, 6, 0.18, "fff4d6", sss=0.12, stain=("77572f", 4, 0.62))
    pbr("tooth", "c2a563", "f4ebcf", 0.28, 0, 5, 0.06, sss=0.15, coat=0.5, kind="wood")
    pbr("flesh", "6e0c10", "b92a2a", 0.32, 0, 6, 0.18, sss=0.15, coat=0.6)
    pbr("darkflesh", "3a060a", "7c1418", 0.3, 0, 6, 0.2, sss=0.1, coat=0.7)
    pbr("skin", "a4685a", "dc9f8c", 0.5, 0, 8, 0.2, sss=0.2, coat=0.15)
    pbr("blood", "4d0205", "8f060c", 0.12, 0, 4, 0.03, grime=0.5, coat=1.0)
    pbr("redblood", "7a0308", "c40e14", 0.14, 0, 4, 0.03, grime=0.4, coat=1.0)
    pbr("eyewhite", "c9bba6", "f3ece0", 0.18, 0, 5, 0.03, sss=0.15, coat=1.0, stain=("b03028", 6, 0.62))
    # 땅과 돌
    pbr("stone", "45423f", "8a847c", 0.88, 0, 6, 0.35, "b9b3a8")
    pbr("slate", "2d3038", "5a606c", 0.7, 0, 6, 0.25, "9aa2b2")
    pbr("dirt", "1f130b", "513521", 0.97, 0, 9, 0.5)
    pbr("moss", "27401a", "6f9a34", 0.95, 0, 15, 0.5, grime=0.5)
    pbr("mold", "55714e", "b4cdaa", 0.98, 0, 22, 0.5, grime=0.4)
    pbr("ash", "4a4644", "8d8783", 0.97, 0, 7, 0.3)
    pbr("coal", "0b0a0a", "2a2624", 0.6, 0, 7, 0.4, "5d534c", kind="cell")
    # 먹을 것과 밀랍
    pbr("crust", "7a4115", "cf8a3c", 0.7, 0, 7, 0.25, "efc27c", grime=0.6)
    pbr("crumb", "d1a566", "f0d8a4", 0.95, 0, 16, 0.5)
    pbr("wax", "bfa678", "efe0ba", 0.38, 0, 3, 0.05, sss=0.35, grime=0.5, coat=0.2)
    pbr("blackwax", "0e0c10", "2c2730", 0.3, 0, 3, 0.05, "6a6076", coat=0.5)
    pbr("redwax", "6d0a0c", "b01c1a", 0.35, 0, 3, 0.05, coat=0.4)
    # 얼음과 칠
    pbr("ice", "5da6d6", "c9f0ff", 0.12, 0, 3, 0.1, "ffffff", grime=0.35, coat=1.0, glow=0.16, sss=0.2)
    pbr("deepice", "2c6fae", "7cc4ec", 0.1, 0, 3, 0.1, "eafaff", grime=0.35, coat=1.0, glow=0.12, sss=0.2)
    pbr("snow", "cfe0f0", "ffffff", 0.85, 0, 9, 0.2, grime=0.35, sss=0.3)
    pbr("porcelain", "c9c5bd", "f4f1ea", 0.2, 0, 3, 0.02, "ffffff", coat=0.8)
    pbr("redpaint", "7c0f12", "bf2620", 0.4, 0, 5, 0.1, "e9b48a", coat=0.3)
    pbr("ink", "050406", "100d12", 0.5, 0, 5, 0.02, grime=0.2)
    pbr("void", "010101", "030303", 0.9, 0, 5, 0.0, grime=0.0, spec=0.0)
    pbr("tar", "050404", "14100e", 0.1, 0, 4, 0.05, grime=0.3, coat=1.0)
    pbr("greengoo", "2f5a10", "8cc22c", 0.15, 0, 4, 0.05, coat=1.0, glow=0.25)
    pbr("bluecloud", "5c6c90", "c4d4f0", 0.95, 0, 5, 0.3, grime=0.6, glow=0.4)
    pbr("ruby", "7a0010", "e01030", 0.08, 0, 3, 0.0, grime=0.2, coat=1.0, glow=0.25)
    pbr("sapphire", "10309a", "4a8cff", 0.08, 0, 3, 0.0, grime=0.2, coat=1.0, glow=0.3)
    # 빛나는 것
    shine("flame", [(0.0, "ff4a04"), (0.16, "ff8a10"), (0.4, "ffc838"), (0.62, "ff8208"), (0.82, "ee3600"), (1.0, "a01200")], 1.15)
    shine("core", [(0.0, "ffa828"), (0.5, "ffeca0"), (1.0, "ffb428")], 1.3)
    shine("bolt", [(0.0, "ffffff"), (0.5, "cfdcff"), (1.0, "7a9cff")], 2.6)
    shine("ember", [(0.0, "ff3a06"), (0.6, "ff8a1e"), (1.0, "ffc050")], 1.8)
    shine("soul", [(0.0, "eafff0"), (0.5, "8affb0"), (1.0, "1fae5c")], 1.6)
    shine("star", [(0.0, "ffffff"), (1.0, "aab4ff")], 1.8)
    cracks("hotcoal", ("0c0a0a", "2e2623"), ("c81400", "ff4a04", "ffa830"), 3.4, 1.35)
    cracks("hotheart", ("2a0508", "6e1212"), ("c81400", "ff5206", "ffb038"), 2.6, 1.35, 0.075)
    glass("glass", "bcd8d6", 0.07)
    glass("smokeglass", "5d7f86", 0.2)
    glass("greenglass", "6f9a72", 0.16)
    glass("redglass", "d0101c", 0.62, edge="ffc8c0")
    glass("lens", "8a1a14", 0.35, edge="ffd0b0")


# ---------------------------------------------------------------- 조각
def _obj(name, verts, faces, mat, mx=None, smooth=35.0, locs=None, h=None):
    me = bpy.data.meshes.new(name)
    me.from_pydata([tuple(v) for v in verts], [], faces)
    me.validate()
    o = bpy.data.objects.new(name, me)
    bpy.context.collection.objects.link(o)
    bm = bmesh.new()
    bm.from_mesh(me)
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    bm.to_mesh(me)
    bm.free()
    return _done(o, mat, mx, smooth, locs, h)


def _done(o, mat, mx=None, smooth=35.0, locs=None, h=None, keep=True):
    me = o.data
    me.materials.clear()
    me.materials.append(MATS[mat][0].m)
    me.polygons.foreach_set("material_index", [0] * len(me.polygons))
    n = len(me.vertices)
    if "loc" not in me.attributes:
        a = me.attributes.new("loc", "FLOAT_VECTOR", "POINT")
        off = V((rnd.random(), rnd.random(), rnd.random())) * 9.0
        src = locs if locs and len(locs) == n else [v.co for v in me.vertices]
        a.data.foreach_set("vector", [c for p in src for c in (V(p) + off)])
    if "h" not in me.attributes:
        a = me.attributes.new("h", "FLOAT", "POINT")
        if h and len(h) == n:
            a.data.foreach_set("value", h)
        else:
            z = [v.co.z for v in me.vertices]
            lo, hi = min(z), max(z)
            a.data.foreach_set("value", [(q - lo) / max(hi - lo, 1e-6) for q in z])
    if mx is not None:
        me.transform(mx)
        if mx.determinant() < 0:
            me.flip_normals()
    if smooth is not None:
        me.shade_smooth()
        if smooth < 179:
            me.set_sharp_from_angle(angle=math.radians(smooth))
    if keep:
        PARTS.append(o)
    return o


def mod(o, kind, **kw):
    m = o.modifiers.new("m", kind)
    for k, v in kw.items():
        setattr(m, k, v)
    bpy.context.view_layer.objects.active = o
    dg = bpy.context.evaluated_depsgraph_get()
    dg.update()
    me = bpy.data.meshes.new_from_object(o.evaluated_get(dg))
    o.modifiers.clear()
    o.data = me
    return o


def T(p=(0, 0, 0), r=None, s=None):
    m = Matrix.Translation(V(p))
    if r is not None:
        m = m @ (r if isinstance(r, Matrix) else R(*r))
    if s is not None:
        s = (s, s, s) if isinstance(s, (int, float)) else s
        m = m @ Matrix.Diagonal((*s, 1.0))
    return m


def box(mat, p, size, r=None, bv=0.018, seg=2, rough=0.0):
    x, y, z = [q * 0.5 for q in size]
    vs = [V((a * x, b * y, c * z)) for a in (-1, 1) for b in (-1, 1) for c in (-1, 1)]
    fs = [(0, 1, 3, 2), (4, 6, 7, 5), (0, 4, 5, 1), (2, 3, 7, 6), (0, 2, 6, 4), (1, 5, 7, 3)]
    me = bpy.data.meshes.new("box")
    me.from_pydata(vs, [], fs)
    o = bpy.data.objects.new("box", me)
    bpy.context.collection.objects.link(o)
    if rough:
        bm = bmesh.new()
        bm.from_mesh(me)
        big = max(size)
        bmesh.ops.subdivide_edges(bm, edges=[e for e in bm.edges if e.calc_length() > big * 0.6], cuts=7, use_grid_fill=True)
        for v in bm.verts:
            v.co += noise.noise_vector(v.co * 3.7 + V((rnd.random() * 0 + p[0] * 5, p[2] * 5, 1))) * rough
        bm.to_mesh(me)
        bm.free()
    if bv:
        mod(o, "BEVEL", width=min(bv, min(size) * 0.45), segments=seg, limit_method="ANGLE", angle_limit=math.radians(40))
    ax = max(range(3), key=lambda i: size[i])
    loc = [V((v.co[(ax + 1) % 3], v.co[(ax + 2) % 3], v.co[ax])) for v in o.data.vertices]
    return _done(o, mat, T(p, r), 40, loc)


def _frame(d, up=None):
    d = V(d).normalized()
    up = V(up) if up is not None else (V((0, 1, 0)) if abs(d.y) < 0.95 else V((1, 0, 0)))
    x = up.cross(d).normalized()
    return x, d.cross(x).normalized(), d


def catmull(pts, n=6, closed=False):
    P = [V(p) for p in pts]
    if len(P) < 3:
        return [P[0].lerp(P[-1], i / n) for i in range(n + 1)]
    out = []
    m = len(P)
    for i in range(m if closed else m - 1):
        q = [P[(i + k) % m] if closed else P[max(0, min(m - 1, i + k))] for k in (-1, 0, 1, 2)]
        for k in range(n):
            t = k / n
            out.append(0.5 * (2 * q[1] + (q[2] - q[0]) * t + (2 * q[0] - 5 * q[1] + 4 * q[2] - q[3]) * t * t + (3 * q[1] - q[0] - 3 * q[2] + q[3]) * t ** 3))
    if not closed:
        out.append(P[-1])
    return out


def _radii(r, n):
    if isinstance(r, (int, float)):
        return [r] * n
    r = list(r)
    out = []
    for i in range(n):
        f = i / max(n - 1, 1) * (len(r) - 1)
        k = min(int(f), len(r) - 2)
        t = f - k
        t = t * t * (3 - 2 * t)
        out.append(r[k] * (1 - t) + r[k + 1] * t)
    return out


def tube(mat, pts, r, seg=12, n=6, closed=False, flat=1.0, up=None, twist=0.0, cap=True, smooth=60, raw=False, bump=None):
    """길을 따라 뻗는 관. r 은 하나이거나 길을 따라 바뀌는 목록. flat 은 납작한 정도"""
    path = [V(p) for p in pts] if raw else catmull(pts, n, closed)
    m = len(path)
    rs = _radii(r, m)
    vs, loc, hs, fs = [], [], [], []
    prev = None
    ln = 0.0
    for i, p in enumerate(path):
        a = path[(i - 1) % m] if closed or i > 0 else p
        b = path[(i + 1) % m] if closed or i < m - 1 else p
        d = (b - a).normalized()
        if prev is None:
            x, y, _ = _frame(d, up)
        else:
            x = (prev - d * prev.dot(d)).normalized()
            y = d.cross(x)
        prev = x
        if i:
            ln += (p - path[i - 1]).length
        tw = twist * i / m
        for k in range(seg):
            t = math.tau * k / seg
            q = V((math.cos(t), math.sin(t) * flat, 0))
            c, s = math.cos(tw), math.sin(tw)
            q = V((q.x * c - q.y * s, q.x * s + q.y * c, 0)) * rs[i]
            if bump:
                q *= 1 + bump(ln, t)
            vs.append(p + x * q.x + y * q.y)
            loc.append(V((q.x, q.y, ln)))
            hs.append(i / max(m - 1, 1))
    for i in range(m if closed else m - 1):
        j = (i + 1) % m
        for k in range(seg):
            l = (k + 1) % seg
            fs.append((i * seg + k, i * seg + l, j * seg + l, j * seg + k))
    if cap and not closed:
        for i, s in ((0, -1), (m - 1, 1)):
            d = (path[1] - path[0]).normalized() if i == 0 else (path[-1] - path[-2]).normalized()
            vs.append(path[i] + d * s * rs[i] * 0.45 * min(1.0, flat + 0.2))
            loc.append(loc[i * seg] * 1.0)
            hs.append(i / max(m - 1, 1))
            c = len(vs) - 1
            for k in range(seg):
                fs.append((c, i * seg + k, i * seg + (k + 1) % seg))
    return _obj("tube", vs, fs, mat, None, smooth, loc, hs)


def rope(mat, pts, r, n=8, turns=9.0, strands=3, closed=False, seg=8):
    """세 가닥으로 꼰 줄"""
    path = catmull(pts, n, closed)
    m = len(path)
    fr = []
    prev = None
    for i, p in enumerate(path):
        a = path[(i - 1) % m] if closed or i > 0 else p
        b = path[(i + 1) % m] if closed or i < m - 1 else p
        d = (b - a).normalized()
        x = _frame(d)[0] if prev is None else (prev - d * prev.dot(d)).normalized()
        prev = x
        fr.append((x, d.cross(x)))
    for s in range(strands):
        q = []
        for i, p in enumerate(path):
            t = math.tau * (s / strands + turns * i / m)
            q.append(p + (fr[i][0] * math.cos(t) + fr[i][1] * math.sin(t)) * r * 0.52)
        tube(mat, q, r * 0.56, seg, closed=closed, raw=True)


def cyl(mat, a, b, ra, rb=None, seg=32, bv=0.012, smooth=40):
    """a 에서 b 로 뻗는 기둥이나 뿔"""
    rb = ra if rb is None else rb
    a, b = V(a), V(b)
    h = (b - a).length
    bv = min(bv, h * 0.3)
    pr = [(0, 0), (max(ra - bv, 0), 0), (ra, bv), (rb, h - bv), (max(rb - bv, 0), h), (0, h)]
    if rb < 0.004:
        pr = [(0, 0), (max(ra - bv, 0), 0), (ra, bv), (0, h)]
    x, y, z = _frame(b - a)
    m = Matrix((x, y, z)).transposed().to_4x4()
    m.translation = a
    return lathe(mat, pr, mx=m, seg=seg, smooth=smooth)


def lathe(mat, prof, p=(0, 0, 0), r=None, seg=40, s=None, mx=None, smooth=35, round_=0, warp=None):
    """[반지름, 높이] 를 돌린다. round_ 이면 옆선을 매끈하게 잇는다. warp(점, 각, 높이비) 로 일그러뜨린다"""
    pr = [V((q[0], q[1], 0)) for q in prof]
    if round_:
        pr = [V((max(q.x, 0), q.y, 0)) for q in catmull(pr, round_)]
    vs, fs, idx = [], [], []
    lo, hi = min(q.y for q in pr), max(q.y for q in pr)
    for q in pr:
        if q.x < 1e-5:
            idx.append([len(vs)] * seg)
            vs.append(V((0, 0, q.y)))
        else:
            idx.append([len(vs) + k for k in range(seg)])
            for k in range(seg):
                t = math.tau * k / seg
                v = V((math.cos(t) * q.x, math.sin(t) * q.x, q.y))
                vs.append(warp(v, t, (q.y - lo) / max(hi - lo, 1e-6)) if warp else v)
    for i in range(len(pr) - 1):
        for k in range(seg):
            l = (k + 1) % seg
            f = []
            for v in (idx[i][k], idx[i][l], idx[i + 1][l], idx[i + 1][k]):
                if v not in f:
                    f.append(v)
            if len(f) > 2:
                fs.append(tuple(f))
    return _obj("lathe", vs, fs, mat, mx if mx is not None else T(p, r, s), smooth)


def ball(mat, p, r, s=None, rot=None, rough=0.0, freq=2.0, sub=3, smooth=180, seed=0.0):
    """공. rough 만큼 울퉁불퉁하게"""
    me = bpy.data.meshes.new("ball")
    bm = bmesh.new()
    bmesh.ops.create_icosphere(bm, subdivisions=sub, radius=1.0)
    if rough:
        for v in bm.verts:
            v.co *= 1 + rough * noise.fractal(v.co * freq + V((seed, seed * 2, 0)), 1.0, 2.0, 4)
    bm.to_mesh(me)
    bm.free()
    o = bpy.data.objects.new("ball", me)
    bpy.context.collection.objects.link(o)
    s = s or (1, 1, 1)
    me.transform(Matrix.Diagonal((r * s[0], r * s[1], r * s[2], 1)))
    return _done(o, mat, T(p, rot), smooth)


def rock(mat, p, r, s=(1, 1, 1), rot=None, seed=0, cuts=9):
    """깎인 덩어리: 공을 평면 여럿으로 잘라 낸다 (숯, 돌, 얼음)"""
    q = random.Random(seed)
    me = bpy.data.meshes.new("rock")
    bm = bmesh.new()
    bmesh.ops.create_icosphere(bm, subdivisions=3, radius=1.0)
    for _ in range(cuts):
        d = V((q.gauss(0, 1), q.gauss(0, 1), q.gauss(0, 1))).normalized()
        k = q.uniform(0.6, 0.86)
        for v in bm.verts:
            e = v.co.dot(d) - k
            if e > 0:
                v.co -= d * e
    bmesh.ops.remove_doubles(bm, verts=bm.verts, dist=0.02)
    bm.to_mesh(me)
    bm.free()
    o = bpy.data.objects.new("rock", me)
    bpy.context.collection.objects.link(o)
    me.transform(Matrix.Diagonal((r * s[0], r * s[1], r * s[2], 1)))
    return _done(o, mat, T(p, rot), 22)


def ring(mat, p, r, w, rot=None, s=None, seg=48, k=12, flat=1.0):
    vs, fs, loc = [], [], []
    for i in range(seg):
        a = math.tau * i / seg
        for j in range(k):
            b = math.tau * j / k
            q = r + math.cos(b) * w
            vs.append(V((math.cos(a) * q, math.sin(a) * q, math.sin(b) * w * flat)))
            loc.append(V((math.cos(b) * w, math.sin(b) * w, a * r)))
            fs.append((i * k + j, ((i + 1) % seg) * k + j, ((i + 1) % seg) * k + (j + 1) % k, i * k + (j + 1) % k))
    return _obj("ring", vs, fs, mat, T(p, rot, s), 180, loc)


def plate(mat, pts, t, p=(0, 0, 0), r=None, bv=0.012, seg=2, bend=None, grid=0, smooth=35, round_=0):
    """XZ 평면의 외곽선에 두께 t 를 준다. bend(점) 로 휜다"""
    P = [V((q[0], 0, q[1])) for q in pts]
    if round_:
        P = catmull(P, round_, True)
    me = bpy.data.meshes.new("plate")
    bm = bmesh.new()
    f = bm.faces.new([bm.verts.new(q + V((0, -t / 2, 0))) for q in P])
    e = bmesh.ops.extrude_face_region(bm, geom=[f])
    bmesh.ops.translate(bm, vec=(0, t, 0), verts=[v for v in e["geom"] if isinstance(v, bmesh.types.BMVert)])
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    if grid:
        xs = [q.x for q in P]
        zs = [q.z for q in P]
        for ax, a, b in ((0, min(xs), max(xs)), (2, min(zs), max(zs))):
            for i in range(1, grid):
                no = V((0, 0, 0))
                no[ax] = 1
                co = V((0, 0, 0))
                co[ax] = a + (b - a) * i / grid
                bmesh.ops.bisect_plane(bm, geom=bm.verts[:] + bm.edges[:] + bm.faces[:], plane_co=co, plane_no=no, dist=1e-5)
    bm.to_mesh(me)
    bm.free()
    o = bpy.data.objects.new("plate", me)
    bpy.context.collection.objects.link(o)
    if bv:
        mod(o, "BEVEL", width=min(bv, t * 0.45), segments=seg, limit_method="ANGLE", angle_limit=math.radians(50))
    loc = [v.co.copy() for v in o.data.vertices]
    if bend:
        for v in o.data.vertices:
            v.co = bend(v.co.copy())
    return _done(o, mat, T(p, r), smooth, loc)


def blade(mat, secs, t, mid=0.0, n=5, p=(0, 0, 0), r=None, edge=0.12, up=None, smooth=28, fuller=0.0):
    """날: secs 는 [(x, z, 반너비)] 로 등줄기를 따라간다. 가운데가 두껍고 가장자리가 얇다. mid 는 두꺼운 줄의 치우침(-1..1)"""
    c = catmull([(q[0], 0, q[1]) for q in secs], n)
    w = _radii([q[2] for q in secs], len(c))
    vs, fs, loc = [], [], []
    ln = 0.0
    for i, q in enumerate(c):
        d = (c[min(i + 1, len(c) - 1)] - c[max(i - 1, 0)]).normalized()
        x = V((d.z, 0, -d.x))
        ww = max(w[i], 0.002)
        th = t * 0.5 * min(1.0, ww / max(max(w) * 0.6, 1e-5)) ** 0.5
        if i:
            ln += (q - c[i - 1]).length
        if fuller:
            sec = [(-1, 0), (-0.45, -1), (-fuller, -1), (0, -0.35), (fuller, -1), (0.45, -1), (1, 0), (0.45, 1), (fuller, 1), (0, 0.35), (-fuller, 1), (-0.45, 1)]
        else:
            sec = [(-1, 0), (mid - 0.1, -1), (mid + 0.1, -1), (1, 0), (mid + 0.1, 1), (mid - 0.1, 1)]
        for a, b in sec:
            vs.append(q + x * a * ww + V((0, b * th, 0)))
            loc.append(V((a * ww, b * th, ln)))
    k = len(sec)
    for i in range(len(c) - 1):
        for j in range(k):
            fs.append((i * k + j, i * k + (j + 1) % k, (i + 1) * k + (j + 1) % k, (i + 1) * k + j))
    fs.append(tuple(range(k)))
    fs.append(tuple((len(c) - 1) * k + j for j in range(k)))
    return _obj("blade", vs, fs, mat, T(p, r), smooth, loc)


def surf(mat, fn, nu, nv, thick=0.02, closed=False, sub=1, smooth=180, p=(0, 0, 0), r=None):
    """fn(u, v) -> 점. 천이나 가죽처럼 얇은 것"""
    vs = [V(fn(i / (nu if closed else nu - 1), j / (nv - 1))) for i in range(nu) for j in range(nv)]
    fs = []
    for i in range(nu if closed else nu - 1):
        l = (i + 1) % nu
        for j in range(nv - 1):
            fs.append((i * nv + j, l * nv + j, l * nv + j + 1, i * nv + j + 1))
    me = bpy.data.meshes.new("surf")
    me.from_pydata([tuple(v) for v in vs], [], fs)
    o = bpy.data.objects.new("surf", me)
    bpy.context.collection.objects.link(o)
    if thick:
        mod(o, "SOLIDIFY", thickness=thick, offset=0.0)
    if sub:
        mod(o, "SUBSURF", levels=sub, render_levels=sub)
    bm = bmesh.new()
    bm.from_mesh(o.data)
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    bm.to_mesh(o.data)
    bm.free()
    return _done(o, mat, T(p, r), smooth)


def meld(mat, make, cut=None, vox=0.022, soft=4, rough=0.0, freq=4.0, mx=None):
    """조각들을 찰흙처럼 한 덩어리로 붙이고, cut 의 조각만큼 파낸 뒤 매끈하게 다듬는다 (해골, 심장, 빵)"""
    def collect(fn):
        n = len(PARTS)
        fn()
        q = PARTS[n:]
        del PARTS[n:]
        bm = bmesh.new()
        for o in q:
            bm.from_mesh(o.data)
        me = bpy.data.meshes.new("meld")
        bm.to_mesh(me)
        bm.free()
        for o in q:
            bpy.data.objects.remove(o)
        a = bpy.data.objects.new("meld", me)
        bpy.context.collection.objects.link(a)
        me.materials.clear()
        for k in ("loc", "h"):
            if k in me.attributes:
                me.attributes.remove(me.attributes[k])
        return mod(a, "REMESH", mode="VOXEL", voxel_size=vox)
    o = collect(make)
    if cut:
        c = collect(cut)
        mod(o, "BOOLEAN", operation="DIFFERENCE", object=c, solver="EXACT")
        bpy.data.objects.remove(c)
        mod(o, "REMESH", mode="VOXEL", voxel_size=vox)
    if soft:
        mod(o, "SMOOTH", factor=0.5, iterations=soft)
    if rough:
        for v in o.data.vertices:
            v.co += v.normal * rough * noise.fractal(v.co * freq, 1.0, 2.0, 4)
    return _done(o, mat, mx, 180)


def studs(mat, pts, r, d=(0, -1, 0), flat=0.55):
    for p in pts:
        x, y, z = _frame(d)
        m = Matrix((x, y, z)).transposed().to_4x4()
        m.translation = V(p)
        lathe(mat, [(0, flat), (0.5, flat * 0.86), (0.86, flat * 0.5), (1, 0), (1, -0.4)], mx=m @ Matrix.Scale(r, 4), seg=14, smooth=180)


def chain(mat, pts, size, w=None, n=10):
    """길을 따라 고리를 번갈아 눕혀 잇는다"""
    w = w or size * 0.24
    c = catmull(pts, 24)
    step = size * 1.42
    ln, k, last = 0.0, 0, 0.0
    for i in range(1, len(c)):
        ln += (c[i] - c[i - 1]).length
        if ln - last >= step * (0.5 if k == 0 else 1.0):
            last = ln
            d = (c[min(i + 1, len(c) - 1)] - c[i - 1]).normalized()
            x, y, z = _frame(d)
            m = Matrix((x, y, z)).transposed().to_4x4()
            m.translation = c[i]
            m = m @ R(0, 0, 90 * (k % 2) + 20) @ R(90, 0, 0)
            path = []
            for a in range(20):
                t = math.tau * a / 20
                path.append(m @ V((math.cos(t) * size * 0.58, math.sin(t) * size * 0.98, 0)))
            tube(mat, path, w, 8, closed=True, raw=True)
            k += 1


def drips(mat, pts, r, ln=0.14):
    """흘러내린 방울: pts 의 자리마다 길이를 달리해서"""
    for i, p in enumerate(pts):
        p = V(p)
        k = ln * (0.55 + 0.9 * ((i * 0.618) % 1.0))
        tube(mat, [p + V((0, 0, 0.02)), p - V((0, 0, k * 0.6)), p - V((0, 0, k))], [r * 0.9, r * 0.5, r * 0.75], 10)
        ball(mat, p - V((0, 0, k + r * 0.2)), r * 0.85, (1, 1, 1.25), sub=2)


def tongue(p, k=1.0, lean=0.0, mat="flame", tw=1.0, fat=1.0):
    """불꽃 한 갈래"""
    p = V(p)
    c = []
    for i in range(7):
        t = i / 6
        c.append(p + V((math.sin(t * 3.6 * tw + lean) * 0.055 * t + lean * 0.12 * t * t, math.cos(t * 3.0 * tw) * 0.02 * t, t * 0.62)) * k)
    tube(mat, c, [q * k * fat for q in (0.055, 0.125, 0.14, 0.11, 0.07, 0.034, 0.004)], 14, n=4, smooth=180)


def flame(p, k=1.0, side=True):
    p = V(p)
    tongue(p, k, 0.25)
    if side:
        tongue(p + V((-0.075, -0.01, 0.0)) * k, k * 0.6, -0.9, tw=1.3)
        tongue(p + V((0.08, 0.0, 0.01)) * k, k * 0.68, 1.0, tw=-1.1)
    tongue(p + V((0.0, -0.1, 0.01)) * k, k * 0.5, 0.2, "core", fat=0.85)


def bolt(pts, r):
    """번개: 꺾인 길"""
    n = len(pts)
    P = [V(p) for p in pts]
    for i in range(n - 1):
        a, b = P[i], P[i + 1]
        ra = r * (1 - 0.85 * i / (n - 1))
        rb = r * (1 - 0.85 * (i + 1) / (n - 1))
        d = (b - a).normalized() * ra * 0.4
        tube("bolt", [a - d * (i > 0), b + d * (i < n - 2)], [ra, rb], 6, n=2, flat=0.7, smooth=30)


def cork(p, r, h):
    x, y, z = p
    lathe("palewood", [(0, 0), (r * 0.86, 0), (r, h * 0.55), (r * 1.06, h * 0.94), (r * 0.98, h), (0, h)], p, seg=24)


def skull(p, k=1.0, r=None, jaw=True, mat="bone", eyes=None):
    """해골. 앞은 -Y"""
    m = T(p, r, k)

    def make():
        ball("bone", (0, 0.07, 0.13), 0.33, (0.84, 1.06, 0.94))
        ball("bone", (0, -0.1, 0.07), 0.25, (0.94, 0.86, 0.85))
        for s in (-1, 1):
            tube("bone", [(s * 0.1, -0.24, -0.13), (s * 0.165, -0.24, -0.075), (s * 0.225, -0.14, -0.05), (s * 0.25, 0.04, -0.02)], [0.05, 0.05, 0.042, 0.03])
            tube("bone", [(s * 0.02, -0.315, 0.1), (s * 0.12, -0.31, 0.135), (s * 0.205, -0.23, 0.085), (s * 0.215, -0.19, 0.0)], [0.04, 0.045, 0.04, 0.035])
        tube("bone", [(0, -0.31, 0.12), (0, -0.33, 0.02)], [0.04, 0.026])
        box("bone", (0, -0.15, -0.12), (0.25, 0.26, 0.2), bv=0.08)
        ball("bone", (0, -0.17, -0.19), 0.14, (1.05, 0.95, 0.5))
        if jaw:
            tube("bone", [(-0.215, 0.05, -0.04), (-0.205, -0.02, -0.24), (-0.12, -0.2, -0.36), (0, -0.265, -0.375), (0.12, -0.2, -0.36), (0.205, -0.02, -0.24), (0.215, 0.05, -0.04)], [0.035, 0.055, 0.065, 0.072, 0.065, 0.055, 0.035])
            ball("bone", (0, -0.25, -0.39), 0.07, (1.3, 0.8, 0.8))

    def cut():
        for s in (-1, 1):
            ball("bone", (s * 0.115, -0.33, 0.035), 0.1, (0.95, 1.15, 0.86), R(0, s * -14, 0))
            tube("bone", [(s * 0.014, -0.36, -0.03), (s * 0.045, -0.36, -0.1)], [0.012, 0.036])
            ball("bone", (s * 0.31, -0.1, 0.04), 0.09, (0.5, 1, 1))
    n = len(PARTS)
    meld(mat, make, cut, 0.017, 3, 0.006, 7)
    for s in (-1, 1):
        ball("void", (s * 0.112, -0.255, 0.035), 0.078, (1, 0.6, 0.85))
        if eyes:
            ball(eyes, (s * 0.112, -0.305, 0.035), 0.028, sub=2)
    ball("void", (0, -0.275, -0.065), 0.035, (0.9, 0.5, 1.2))
    for i in range(6):
        x = (i - 2.5) * 0.037
        for z, h in ((-0.235, 0.075), (-0.302, 0.065))[: 2 if jaw else 1]:
            box("tooth", (x, -0.292 + abs(x) * 0.5, z), (0.034, 0.04, h), (0, 0, x * 160), bv=0.013)
    for o in PARTS[n:]:
        o.data.transform(m)


def place(n, mx):
    """n 번째 조각부터 모두 옮긴다"""
    for o in PARTS[n:]:
        o.data.transform(mx)
        if mx.determinant() < 0:
            o.data.flip_normals()


def splat(mat, p, r, d=(0, -1, 0), seed=0, t=0.02):
    """납작하게 튄 얼룩"""
    q = random.Random(seed)
    P = []
    n = 18
    arms = set(q.sample(range(n), 4))
    for i in range(n):
        a = math.tau * i / n
        k = r * (q.uniform(1.1, 1.45) if i in arms else q.uniform(0.72, 0.9))
        P.append((math.cos(a) * k, math.sin(a) * k))
    m = V(d).normalized().to_track_quat("-Y", "Z").to_matrix().to_4x4()
    plate(mat, P, t, r=Matrix.Translation(V(p)) @ m, bv=t * 0.45, round_=3, smooth=80)
    for i in range(3):
        a = q.uniform(0, math.tau)
        ball(mat, Matrix.Translation(V(p)) @ m @ V((math.cos(a) * r * 1.45, 0, math.sin(a) * r * 1.45)), r * q.uniform(0.1, 0.18), (1, 0.6, 1), sub=2)
