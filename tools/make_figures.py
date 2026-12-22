# 탁자 위 말(병사, 적, 보스)과 장비 모형을 만든다.
# 실행: blender -b --python tools/make_figures.py -- <프로젝트 폴더> [이름...]
#   models/figures/<이름>.glb   images/enemies/<이름>.png   models/items.glb   images/items/<이름>.png
# 단위: 병사의 1 m. 앞쪽은 -Y (Godot 에서 +Z). 관절마다 따로 떨어진 조각이라 코드로 움직인다:
#   Root > Body > Head, ArmR > ForeR, ArmL > ForeL     Root > LegL > ShinL, LegR > ShinR
import bpy, bmesh, math, os, random, sys
from mathutils import Vector, Matrix, noise, Euler

A = sys.argv[sys.argv.index("--") + 1:]
PROJ, ONLY = A[0], A[1:]
bpy.ops.wm.read_factory_settings(use_empty=True)
S = bpy.context.scene
MATS = {}


def mat(name, col, rough=0.7, metal=0.0, glow=0.0):
    if name not in MATS:
        m = bpy.data.materials.new(name)
        m.use_nodes = True
        p = m.node_tree.nodes["Principled BSDF"]
        p.inputs['Base Color'].default_value = (*col, 1)
        p.inputs['Roughness'].default_value = rough
        p.inputs['Metallic'].default_value = metal
        if glow:
            p.inputs['Emission'].default_value = (*col, 1)
            p.inputs['Emission Strength'].default_value = glow
        m.diffuse_color = (*col, 1)
        MATS[name] = m
    return MATS[name]


STEEL = lambda: mat("Steel", (.36, .36, .37), .42, .75)
RUST = lambda: mat("Rust", (.23, .085, .035), .85, .35)
IRON = lambda: mat("Iron", (.07, .07, .08), .5, .8)
BRASS = lambda: mat("Brass", (.5, .3, .09), .35, .85)
EMBER = lambda: mat("EmberCloth", (.62, .12, .02), .85)
RAG = lambda: mat("Rag", (.13, .1, .075), .95)
BLACK = lambda: mat("BlackCloth", (.025, .022, .024), .95)
LEATHER = lambda: mat("Leather", (.13, .055, .025), .7)
WOOD = lambda: mat("Wood", (.2, .1, .045), .8)
WAX = lambda: mat("WaxSkin", (.55, .42, .3), .5)
GREY = lambda: mat("GreySkin", (.27, .25, .23), .6)
BONE = lambda: mat("Bone", (.62, .52, .36), .55)
BLOOD = lambda: mat("Blood", (.2, .008, .006), .25)
VOID = lambda: mat("Void", (.004, .003, .003), 1.0)
EYE = lambda: mat("GlowRed", (1, .1, .02), .5, 0, 6)
EYEW = lambda: mat("GlowPale", (1, .75, .4), .5, 0, 4)
THREAD = lambda: mat("RedThread", (.45, .01, .02), .6)
LINEN = lambda: mat("Linen", (.42, .37, .3), .95)
GLASS = lambda: mat("GlassRed", (.7, .05, .04), .08, .1)


class Part:
    """한 관절에 붙는 조각. 좌표는 모두 전체 기준으로 넣고, 마지막에 원점을 관절로 옮긴다."""
    def __init__(self, name, pivot, parent=None):
        self.name, self.pivot, self.parent = name, Vector(pivot), parent
        self.bm = bmesh.new()
        self.mats = []

    def mi(self, m):
        if m not in self.mats:
            self.mats.append(m)
        return self.mats.index(m)

    def add(self, verts, faces, m, smooth=True):
        i = self.mi(m)
        vs = [self.bm.verts.new(v) for v in verts]
        for f in faces:
            try:
                q = self.bm.faces.new([vs[k] for k in f])
                q.material_index, q.smooth = i, smooth
            except ValueError:
                pass

    # 점을 따라가는 관
    def tube(self, pts, rad, m, n=10, cap=True, flat=1.0, jag=0.0, seed=0):
        pts = [Vector(p) for p in pts]
        if not isinstance(rad, (list, tuple)):
            rad = [rad] * len(pts)
        rnd = random.Random(seed)
        V, F = [], []
        up = Vector((0, 1, 0)) if abs((pts[-1] - pts[0]).normalized().y) < .8 else Vector((1, 0, 0))
        for i, p in enumerate(pts):
            d = (pts[min(i + 1, len(pts) - 1)] - pts[max(i - 1, 0)]).normalized()
            x = d.cross(up).normalized()
            y = x.cross(d).normalized()
            for k in range(n):
                a = math.tau * k / n
                q = p + (x * math.cos(a) + y * math.sin(a) * flat) * rad[i]
                if jag and i == 0:
                    q -= d * rnd.uniform(-jag, jag)
                V.append(q)
        for i in range(len(pts) - 1):
            for k in range(n):
                a, b = i * n + k, i * n + (k + 1) % n
                F.append((a, b, b + n, a + n))
        if cap:
            F.append(tuple(range(n))[::-1])
            F.append(tuple(range((len(pts) - 1) * n, len(pts) * n)))
        self.add(V, F, m)

    # 세로축 회전체: prof = [(반지름, 높이)...]
    def lathe(self, c, prof, m, n=18, sq=(1, 1), rot=None):
        V, F = [], []
        R = Euler(rot).to_matrix() if rot else None
        for r, z in prof:
            for k in range(n):
                a = math.tau * k / n
                q = Vector((math.cos(a) * r * sq[0], math.sin(a) * r * sq[1], z))
                V.append(Vector(c) + (R @ q if R else q))
        for i in range(len(prof) - 1):
            for k in range(n):
                a, b = i * n + k, i * n + (k + 1) % n
                F.append((a, b, b + n, a + n))
        F.append(tuple(range(n))[::-1])
        F.append(tuple(range((len(prof) - 1) * n, len(prof) * n)))
        self.add(V, F, m)

    def box(self, c, size, m, rot=(0, 0, 0), bev=.012, taper=1.0):
        t = bmesh.new()
        bmesh.ops.create_cube(t, size=1)
        for v in t.verts:
            k = taper if v.co.z > 0 else 1
            v.co = Vector((v.co.x * size[0] * k, v.co.y * size[1] * k, v.co.z * size[2]))
        if bev:
            bmesh.ops.bevel(t, geom=t.edges[:], offset=min(bev, min(size) * .4), segments=2, profile=.5, affect='EDGES')
        R = Euler(rot).to_matrix()
        t.verts.index_update()
        self.add([Vector(c) + R @ v.co for v in t.verts], [[v.index for v in f.verts] for f in t.faces], m)
        t.free()

    def ball(self, c, r, m, sz=(1, 1, 1), n=12, lump=0.0):
        t = bmesh.new()
        bmesh.ops.create_uvsphere(t, u_segments=n, v_segments=max(6, n * 2 // 3), radius=1)
        t.verts.index_update()
        V = []
        for v in t.verts:
            q = Vector((v.co.x * sz[0], v.co.y * sz[1], v.co.z * sz[2])) * r
            if lump:
                q *= 1 + lump * noise.noise((q + Vector(c)) * 5 / max(r, .1) * .3)
            V.append(Vector(c) + q)
        self.add(V, [[v.index for v in f.verts] for f in t.faces], m)
        t.free()

    # 너덜너덜한 천 자락 (위가 좁은 치마 모양)
    def skirt(self, c, r0, r1, z0, z1, m, n=26, sq=.8, seed=1, tear=.16):
        rnd = random.Random(seed)
        V, F = [], []
        L = 6
        ph = [rnd.uniform(-1, 1) for _ in range(n)]
        for i in range(L):
            t = i / (L - 1)
            for k in range(n):
                a = math.tau * k / n
                fold = 1 + .09 * t * math.sin(k * math.tau / n * 7 + seed)
                r = (r0 + (r1 - r0) * t ** .85) * fold
                z = z0 + (z1 - z0) * t + (ph[k] * tear * abs(z1 - z0) if i == L - 1 else 0)
                V.append(Vector(c) + Vector((math.cos(a) * r, math.sin(a) * r * sq, z)))
        for i in range(L - 1):
            for k in range(n):
                a, b = i * n + k, i * n + (k + 1) % n
                F.append((a, a + n, b + n, b))
        self.add(V, F, m)

    def nail(self, base, tip, r, m=None):
        b, t = Vector(base), Vector(tip)
        m = m or RUST()
        self.tube([b, b.lerp(t, .75), t], [r, r * .85, r * .08], m, 6)
        d = (t - b).normalized()
        self.tube([b - d * r * .9, b], [r * 2.3, r * 2.1], m, 8)

    def finish(self, rough=.012, grime=True):
        me = bpy.data.meshes.new(self.name)
        self.bm.verts.ensure_lookup_table()
        for v in self.bm.verts:                         # 손으로 깎은 듯한 거친 면
            v.co += noise.noise_vector(v.co * 7.0) * rough
        self.bm.normal_update()
        bmesh.ops.recalc_face_normals(self.bm, faces=self.bm.faces[:])
        for v in self.bm.verts:
            v.co -= self.pivot
        self.bm.to_mesh(me)
        self.bm.free()
        for m in self.mats:
            me.materials.append(m)
        me.use_auto_smooth = True
        me.auto_smooth_angle = math.radians(50)
        ob = bpy.data.objects.new(self.name, me)
        S.collection.objects.link(ob)
        ob.location = self.pivot - (self.parent.pivot if self.parent else Vector())
        if self.parent:
            ob.parent = self.parent.ob
        self.ob = ob
        # 때와 닳음: 오목한 곳은 어둡고 모서리는 밝다
        if grime and len(me.polygons):
            ca = me.color_attributes.new(name="Col", type='BYTE_COLOR', domain='CORNER')
            val = []
            for v in me.vertices:
                val.append(1.0)
            bm = bmesh.new(); bm.from_mesh(me); bm.verts.ensure_lookup_table()
            for v in bm.verts:
                c, k = 0.0, 0
                for e in v.link_edges:
                    d = (e.other_vert(v).co - v.co)
                    if d.length > 1e-6:
                        c += v.normal.dot(d.normalized()); k += 1
                c = c / max(k, 1)
                g = .74 - c * .75 + .32 * noise.noise((v.co + self.pivot) * 6) + .16 * noise.noise((v.co + self.pivot) * 23)
                val[v.index] = max(.25, min(1.0, g))
            bm.free()
            for l in me.loops:
                x = val[l.vertex_index]
                ca.data[l.index].color = (x, x, x, 1)
        return self


class Fig:
    """관절 조각 묶음을 한꺼번에 준비하는 사람 꼴."""
    def __init__(self, hip=.86, sh=1.36, shw=.24, hipw=.1, neck=1.48, elbow=.27, knee=.42, lean=0.0):
        self.P = {}
        p = self.P
        p["Root"] = Part("Root", (0, 0, 0))
        p["Body"] = Part("Body", (0, 0, hip), p["Root"])
        p["Head"] = Part("Head", (0, -lean, neck), p["Body"])
        for s, x in (("R", -1), ("L", 1)):               # 앞(-Y)을 볼 때 오른손은 -X
            p["Arm" + s] = Part("Arm" + s, (x * shw, -lean * .8, sh), p["Body"])
            p["Fore" + s] = Part("Fore" + s, (x * (shw + .03), -lean * .8, sh - elbow), p["Arm" + s])
            p["Leg" + s] = Part("Leg" + s, (x * hipw, 0, hip), p["Root"])
            p["Shin" + s] = Part("Shin" + s, (x * hipw, -.01, hip - knee), p["Leg" + s])

    def __getitem__(self, k):
        return self.P[k]

    def hand(self, s, fore=.25):
        q = self.P["Fore" + s].pivot
        return Vector((q.x, q.y, q.z - fore))

    def limbs(self, arm, leg, ra=.055, rl=.075, fore=.25, boots=None, hands=None):
        p = self.P
        for s in "RL":
            a, f = p["Arm" + s].pivot, p["Fore" + s].pivot
            h = self.hand(s, fore)
            p["Arm" + s].tube([a + Vector((0, 0, .03)), a.lerp(f, .4), f], [ra * 1.2, ra * 1.12, ra * .85], arm, 9)
            p["Fore" + s].tube([f, f.lerp(h, .3), h], [ra * .9, ra * 1.0, ra * .65], arm, 9)
            p["Fore" + s].ball(h, ra * .95, hands or arm, (1, 1, 1.15), 9)
            l, k = p["Leg" + s].pivot, p["Shin" + s].pivot
            ft = Vector((k.x, k.y, .05))
            p["Leg" + s].tube([l, l.lerp(k, .4), k], [rl * 1.25, rl * 1.15, rl * .8], leg, 9)
            p["Shin" + s].tube([k, k.lerp(ft, .35), ft], [rl * .85, rl * .95, rl * .6], boots or leg, 9)
            p["Shin" + s].ball(ft + Vector((0, -.055, -.01)), rl * .95, boots or leg, (.85, 1.75, .62), 9)

    def finish(self, rough=.012):
        order = ["Root", "Body", "Head", "ArmR", "ForeR", "ArmL", "ForeL", "LegR", "ShinR", "LegL", "ShinL"]
        for k in order + [k for k in self.P if k not in order]:
            q = self.P[k]
            if len(q.bm.verts) == 0:
                e = bpy.data.objects.new(k, None)
                S.collection.objects.link(e)
                e.location = q.pivot - (q.parent.pivot if q.parent else Vector())
                if q.parent:
                    e.parent = q.parent.ob
                q.ob = e
                q.bm.free()
            else:
                q.finish(rough)


# ================================================================ 병사 '잿불'
def sword(p, h, L=.72, m=None, w=.055, guard=.2):
    m = m or STEEL()
    p.tube([h + Vector((0, .12, 0)), h + Vector((0, -.07, 0))], .021, LEATHER(), 8)
    p.ball(h + Vector((0, .15, 0)), .034, BRASS(), n=8)
    p.box(h + Vector((0, -.085, 0)), (guard, .035, .035), BRASS() if guard < .3 else IRON())
    y = h.y - .1
    V = []
    for t, ww in ((0, 1), (.45, .92), (.85, .8), (1, 0.02)):
        for x, z in ((-1, 0), (0, .28), (1, 0), (0, -.28)):
            V.append((h.x + x * w * ww * .5 * 0 + z * w * ww * .6, y - L * t, h.z + x * w * ww * .62))
    F = [(i * 4 + k, i * 4 + (k + 1) % 4, i * 4 + 4 + (k + 1) % 4, i * 4 + 4 + k) for i in range(3) for k in range(4)] + [(3, 2, 1, 0)]
    p.add(V, F, m, False)


def soldier():
    f = Fig()
    st, cl, le = STEEL(), EMBER(), LEATHER()
    b = f["Body"]
    b.tube([(0, 0, .8), (0, 0, .95), (0, -.01, 1.15), (0, 0, 1.34), (0, 0, 1.44)], [.15, .165, .2, .19, .09], RAG(), 14, flat=.72)
    b.tube([(0, -.01, 1.0), (0, -.015, 1.14), (0, -.01, 1.33), (0, 0, 1.4)], [.185, .215, .2, .13], st, 14, flat=.76)     # 흉갑
    b.box((0, -.165, 1.18), (.018, .02, .26), st)
    b.tube([(0, 0, .9), (0, 0, .96)], [.178, .176], le, 14, flat=.75)
    b.box((0, -.135, .93), (.07, .025, .06), BRASS())
    b.skirt((0, 0, 0), .17, .25, .92, .62, cl, 22, .8, 3, .3)
    b.tube([(0, 0, 1.38), (0, -.01, 1.44), (0, 0, 1.49)], [.15, .165, .12], cl, 12, flat=.95)                             # 목도리
    b.tube([(.09, .1, 1.42), (.15, .2, 1.3), (.13, .27, 1.1), (.18, .3, .92)], [.035, .06, .065, .04], cl, 6, flat=.35)
    h = f["Head"]
    h.lathe((0, 0, 1.45), [(.118, .0), (.128, .05), (.133, .12), (.13, .2), (.112, .255), (.06, .285), (.01, .295)], st, 18, (1, 1.08))
    h.box((0, -.132, 1.585), (.17, .03, .022), VOID(), bev=.004)
    h.box((0, -.143, 1.57), (.02, .03, .2), BRASS(), bev=.005)
    h.box((0, -.136, 1.612), (.19, .02, .016), BRASS(), bev=.004)
    for x in (-.05, .05):
        h.ball((x, -.141, 1.585), .011, EYEW(), n=6)
        for z in (1.5, 1.525):
            h.ball((x, -.137, z), .008, VOID(), n=6)
    h.tube([(0, .02, 1.73), (0, .1, 1.78), (0, .19, 1.7), (0, .23, 1.55)], [.025, .045, .04, .012], cl, 6, flat=.6)       # 깃
    f.limbs(RAG(), RAG(), .054, .072, boots=le, hands=le)
    for s, x in (("R", -1), ("L", 1)):
        a = f["Arm" + s].pivot
        f["Arm" + s].ball(a + Vector((x * .02, 0, .02)), .098, st, (1, 1, .82), 12)
        k = f["Shin" + s].pivot
        f["Shin" + s].ball(k + Vector((0, -.055, 0)), .058, st, (1, .7, 1), 9)
        q = f["Fore" + s].pivot
        f["Fore" + s].tube([q + Vector((0, 0, -.06)), q + Vector((0, 0, -.2))], [.062, .052], st, 9)
    sword(f["ForeR"], f.hand("R"))
    sh = f["ForeL"]                                       # 방패: 가운데 세 개의 홈
    c = f.hand("L") + Vector((.03, -.09, .04))
    n = 18
    V = [c + Vector((0, -.055, 0))]
    out = [(math.sin(a) * .235, .26 * math.cos(a) if math.cos(a) > 0 else .36 * math.cos(a)) for a in [math.tau * k / n for k in range(n)]]
    for y, k in ((-.05, .5), (-.028, .9), (0, 1.0), (.02, .98)):
        V += [c + Vector((x * k, y, z * k)) for x, z in out]
    F = [(0, 1 + (k + 1) % n, 1 + k) for k in range(n)]
    F += [(1 + i * n + k, 1 + i * n + (k + 1) % n, 1 + (i + 1) * n + (k + 1) % n, 1 + (i + 1) * n + k) for i in range(3) for k in range(n)]
    F.append(tuple(1 + 3 * n + k for k in range(n)))
    sh.add(V, F, WOOD())
    rim = [c + Vector((x, -.004, z)) for x, z in out]
    sh.tube(rim + rim[:1], .017, st, 6, False)
    sh.box(c + Vector((0, -.052, -.02)), (.05, .02, .5), cl, bev=.004)
    for i in (-1, 0, 1):
        sh.ball(c + Vector((i * .085, -.06, .06)), .027, BRASS(), (1, .5, 1), 9)
        sh.ball(c + Vector((i * .085, -.07, .06)), .017, VOID(), (1, .5, 1), 8)
    return f


# ================================================================ 1막
def lancer():
    f = Fig(shw=.2, lean=.06, neck=1.42, sh=1.32)
    b = f["Body"]
    b.tube([(0, .02, .8), (0, .03, 1.0), (0, 0, 1.2), (0, -.05, 1.36), (0, -.06, 1.42)], [.12, .11, .16, .14, .06], WAX(), 12, flat=.7)
    for i in range(4):
        b.tube([(-.14, -.03, 1.1 + i * .055), (0, -.125 - i * .006, 1.08 + i * .055), (.14, -.03, 1.1 + i * .055)], .012, WAX(), 6)
    b.skirt((0, 0, 0), .13, .22, .9, .5, RAG(), 20, .8, 5, .5)
    h = f["Head"]
    h.ball((0, -.08, 1.52), .105, WAX(), (.88, 1, 1.15), lump=.25)
    h.lathe((0, -.07, 1.56), [(.235, -.01), (.23, .012), (.125, .035), (.11, .1), (.05, .15), (.005, .16)], RUST(), 18)
    h.ball((0, -.165, 1.47), .04, VOID(), (1, .5, 1.3), 8)
    for x in (-.042, .042):
        h.ball((x, -.165, 1.535), .013, EYE(), n=6)
    f.limbs(WAX(), WAX(), .04, .052)
    f["ArmL"].ball(f["ArmL"].pivot, .09, RUST(), (1, 1, .7), 10)
    q = f.hand("R")
    p = f["ForeR"]
    p.tube([q + Vector((0, .75, 0)), q + Vector((0, -1.0, 0))], .021, WOOD(), 8)
    p.tube([q + Vector((0, -.98, 0)), q + Vector((0, -1.05, 0)), q + Vector((0, -1.13, 0)), q + Vector((0, -1.42, 0))], [.03, .035, .062, .004], RUST(), 6, flat=.4)
    p.tube([q + Vector((0, -.9, .01)), q + Vector((.02, -.93, -.12)), q + Vector((0, -.95, -.2))], [.03, .025, .008], BLOOD(), 6, flat=.4)
    return f


def starved():
    f = Fig(hip=.62, sh=1.0, shw=.2, neck=1.04, knee=.3, lean=.16, elbow=.32)
    b = f["Body"]
    b.tube([(0, .05, .56), (0, .08, .76), (0, .02, .95), (0, -.1, 1.06), (0, -.16, 1.08)], [.1, .09, .17, .15, .07], GREY(), 12, flat=.8)
    for i in range(5):
        b.ball((0, .14 - i * .055, .7 + i * .085), .03, GREY(), n=7)
    b.skirt((0, .03, 0), .11, .19, .66, .38, RAG(), 18, .8, 9, .6)
    h = f["Head"]
    h.ball((0, -.24, 1.1), .125, GREY(), (.85, 1, .95), lump=.3)
    h.ball((0, -.335, 1.03), .07, VOID(), (.95, .6, 1.2), 9)
    for i in range(7):
        a = -1 + i / 3
        for z, d in ((1.095, -.05), (.965, .045)):
            h.nail((a * .055, -.36 + abs(a) * .02, z), (a * .05, -.37, z + d), .009, BONE())
    for x in (-.05, .05):
        h.ball((x, -.335, 1.14), .015, EYEW(), n=6)
    f.limbs(GREY(), GREY(), .04, .05, fore=.36)
    for s in "RL":
        q = f.hand(s, .36)
        for k in (-1, 0, 1):
            f["Fore" + s].tube([q + Vector((k * .025, 0, 0)), q + Vector((k * .05, -.05, -.07)), q + Vector((k * .06, -.13, -.1))], [.018, .014, .003], BONE(), 5)
    return f


def crossbow():
    f = Fig(shw=.2)
    b = f["Body"]
    b.tube([(0, 0, .8), (0, 0, 1.1), (0, 0, 1.33), (0, 0, 1.44)], [.14, .17, .17, .08], BLACK(), 12, flat=.75)
    b.skirt((0, 0, 0), .15, .28, .95, .3, BLACK(), 22, .85, 11, .3)
    b.skirt((0, 0, 0), .11, .28, 1.46, 1.08, LEATHER(), 20, .8, 12, .3)
    h = f["Head"]
    h.ball((0, .01, 1.56), .15, LEATHER(), (.95, 1.05, 1.1), lump=.2)
    h.ball((0, -.09, 1.54), .098, VOID(), (.9, .8, 1.1))
    h.ball((.03, -.165, 1.56), .017, EYE(), n=6)
    h.tube([(0, .1, 1.66), (0, .22, 1.62), (0, .3, 1.5)], [.08, .05, .01], LEATHER(), 8)
    f.limbs(BLACK(), BLACK(), .048, .06, hands=WAX())
    q = f.hand("R") + Vector((.05, 0, .02))
    p = f["ForeR"]
    p.box(q + Vector((0, -.16, 0)), (.05, .62, .06), WOOD())
    p.tube([q + Vector((-.34, -.27, 0)), q + Vector((-.2, -.4, 0)), q + Vector((0, -.44, 0)), q + Vector((.2, -.4, 0)), q + Vector((.34, -.27, 0))], [.012, .02, .028, .02, .012], IRON(), 7)
    p.tube([q + Vector((-.34, -.27, .01)), q + Vector((0, .0, .04)), q + Vector((.34, -.27, .01))], .006, LINEN(), 5)
    p.nail(q + Vector((0, .02, .045)), q + Vector((0, -.55, .045)), .013)
    return f


def butcher():
    f = Fig(hip=.8, sh=1.5, shw=.36, hipw=.17, neck=1.62, elbow=.34, knee=.4, lean=.05)
    b = f["Body"]
    b.tube([(0, 0, .72), (0, -.05, .95), (0, -.07, 1.2), (0, -.02, 1.48), (0, 0, 1.64)], [.26, .4, .4, .32, .12], WAX(), 16, flat=.85)
    b.skirt((0, -.03, 0), .4, .43, 1.02, .45, LEATHER(), 24, .88, 21, .2)
    b.box((0, -.4, 1.12), (.42, .035, .56), LEATHER(), (.05, 0, 0))
    b.ball((.08, -.42, 1.05), .13, BLOOD(), (1, .16, 1.4), lump=.5)
    b.tube([(-.3, .05, 1.62), (-.12, -.33, 1.35)], .022, IRON(), 6)
    b.tube([(.3, .05, 1.62), (.12, -.33, 1.35)], .022, IRON(), 6)
    h = f["Head"]
    h.ball((0, -.07, 1.74), .16, LINEN(), (.95, 1, 1.1), lump=.25)
    for x in (-.06, .06):
        h.ball((x, -.215, 1.77), .03, VOID(), n=8)
        h.ball((x, -.23, 1.77), .012, EYE(), n=6)
    h.tube([(-.08, -.2, 1.65), (0, -.235, 1.64), (.08, -.2, 1.65)], .01, THREAD(), 5)
    for i in range(5):
        h.nail((-.12 + i * .06, .02 - abs(i - 2) * .02, 1.95), (-.09 + i * .045, -.03, 1.8), .013)
    f.limbs(WAX(), LEATHER(), .088, .115, fore=.3)
    q = f.hand("R", .3)
    p = f["ForeR"]
    p.tube([q + Vector((0, .16, 0)), q + Vector((0, -.2, 0))], .032, WOOD(), 8)
    p.box(q + Vector((0, -.5, -.07)), (.03, .6, .32), RUST(), bev=.01)
    p.box(q + Vector((0, -.5, -.225)), (.012, .59, .05), STEEL(), bev=.004)
    q = f.hand("L", .3)
    f["ForeL"].tube([q, q + Vector((0, -.05, -.2)), q + Vector((0, .02, -.36)), q + Vector((0, -.09, -.38))], [.018, .018, .018, .004], IRON(), 6)
    return f


def _servant(seed):
    f = Fig(hip=.74, sh=1.2, shw=.24, neck=1.3, lean=.1)
    b = f["Body"]
    b.tube([(0, .02, .7), (0, .04, .95), (0, -.02, 1.16), (0, -.08, 1.31)], [.16, .18, .22, .1], GREY(), 12, flat=.8)
    b.skirt((0, 0, 0), .19, .27, .92, .42, LEATHER(), 22, .85, seed, .3)
    b.skirt((0, -.05, 0), .11, .27, 1.34, 1.06, BLACK(), 20, .85, seed + 1, .3)
    h = f["Head"]
    h.ball((0, -.13, 1.42), .13, BLACK(), (.95, 1.05, 1.15), lump=.2)
    h.ball((0, -.22, 1.4), .075, VOID(), (.95, .7, 1.1))
    f.limbs(GREY(), LEATHER(), .055, .07)
    return f


def nailer():
    f = _servant(31)
    h = f["Head"]
    for i in range(7):
        a = math.tau * i / 7
        h.nail((math.cos(a) * .15, -.13 + math.sin(a) * .15, 1.6), (math.cos(a) * .07, -.13 + math.sin(a) * .07, 1.48), .014)
    for x in (-.035, .035):
        h.ball((x, -.285, 1.42), .013, EYE(), n=6)
    q = f.hand("R")
    f["ForeR"].nail(q + Vector((0, .3, 0)), q + Vector((0, -1.05, 0)), .05)
    return f


def hammerer():
    f = _servant(41)
    h = f["Head"]
    h.lathe((0, -.13, 1.45), [(.15, -.02), (.16, .04), (.15, .1), (.1, .17), (.02, .19)], IRON(), 14)      # 종 모양 투구
    h.ball((0, -.285, 1.41), .018, EYEW(), n=6)
    q = f.hand("R")
    p = f["ForeR"]
    p.tube([q + Vector((0, .25, 0)), q + Vector((0, -.75, 0))], .028, WOOD(), 8)
    p.box(q + Vector((0, -.78, 0)), (.24, .24, .46), IRON(), bev=.03)
    p.box(q + Vector((0, -.78, .24)), (.27, .27, .05), RUST())
    p.box(q + Vector((0, -.78, -.24)), (.27, .27, .05), RUST())
    return f


# 못 박는 자: 거대한 사형집행인
def executioner():
    f = Fig(hip=.8, sh=1.52, shw=.4, hipw=.16, neck=1.58, elbow=.38, knee=.42, lean=.12)
    b = f["Body"]
    b.tube([(0, .02, .74), (0, .02, .95), (0, .0, 1.2), (0, -.05, 1.45), (0, -.08, 1.62)], [.24, .27, .36, .4, .15], GREY(), 18, flat=.72)
    for i in range(4):
        for x in (-1, 1):
            b.tube([(x * .3, -.1, 1.08 + i * .07), (x * .13, -.27 - i * .01, 1.05 + i * .075), (x * .02, -.27 - i * .01, 1.08 + i * .075)], .017, GREY(), 6)
    b.skirt((0, 0, 0), .27, .37, 1.0, .3, BLACK(), 30, .85, 51, .35)
    b.box((0, -.27, .72), (.34, .04, .68), LEATHER(), (-.06, 0, 0), taper=.8)
    b.ball((.05, -.3, .7), .12, BLOOD(), (1, .16, 1.9), lump=.5)
    b.tube([(-.3, 0, .97), (0, -.27, .93), (.3, 0, .97), (0, .24, 1.0), (-.3, 0, .97)], .035, IRON(), 8, False)
    for i in range(9):                                     # 허리춤의 못
        a = math.pi * (i + .5) / 9
        b.nail((math.cos(a) * -.31, -math.sin(a) * .29, .97), (math.cos(a) * -.33, -math.sin(a) * .31, .73), .014)
    for i in range(6):                                     # 등과 어깨에 박힌 못
        x = -.3 + i * .12
        b.nail((x * 1.25, .24 + .06 * (i % 2), 1.72 + .05 * (i % 3)), (x, .06, 1.48), .022)
    h = f["Head"]
    h.ball((0, -.16, 1.72), .17, BLACK(), (.92, 1, 1.18), 16, lump=.15)
    h.tube([(0, -.12, 1.86), (0, -.06, 2.0), (0, .02, 2.12)], [.11, .06, .01], BLACK(), 10)
    h.box((0, -.315, 1.71), (.24, .03, .17), RUST(), (.1, 0, 0))
    h.box((0, -.325, 1.735), (.2, .03, .02), VOID(), (.1, 0, 0), bev=.003)
    for x in (-.055, .055):
        h.ball((x, -.338, 1.735), .015, EYE(), n=8)
    for x, z in ((-.1, 1.65), (.1, 1.65), (-.1, 1.78), (.1, 1.78), (0, 1.64)):
        h.nail((x, -.37, z), (x, -.3, z), .012)
    b.skirt((0, -.1, 0), .12, .34, 1.66, 1.38, BLACK(), 26, .8, 53, .35)
    f.limbs(GREY(), BLACK(), .092, .1, fore=.34, boots=IRON())
    for s, x in (("R", -1), ("L", 1)):
        a = f["Arm" + s].pivot
        f["Arm" + s].ball(a + Vector((x * .03, 0, .03)), .15, RUST(), (1, 1, .8), 14, .2)
        for k in range(3):
            f["Arm" + s].nail(a + Vector((x * (.08 + k * .05), 0, .25 - k * .05)), a + Vector((x * .06, 0, .08)), .018)
        q = f["Fore" + s].pivot
        f["Fore" + s].tube([q + Vector((0, 0, -.08)), q + Vector((0, 0, -.28))], [.1, .085], RUST(), 10)
    q = f.hand("R", .34)
    p = f["ForeR"]
    p.tube([q + Vector((0, .3, 0)), q + Vector((0, -.82, 0))], .035, WOOD(), 9)
    p.box(q + Vector((0, -.86, 0)), (.3, .3, .56), IRON(), bev=.035)
    for z in (-.29, .29):
        p.box(q + Vector((0, -.86, z)), (.34, .34, .06), RUST(), bev=.02)
    p.ball(q + Vector((.03, -.86, -.31)), .13, BLOOD(), (1, 1, .16), lump=.5)
    q = f.hand("L", .34)
    f["ForeL"].nail(q + Vector((0, .32, 0)), q + Vector((0, -1.25, 0)), .058)
    return f


# ================================================================ 2막
def spinner():                                             # 실 잣는 아이
    f = Fig(hip=.5, sh=.86, shw=.16, neck=.92, knee=.24, elbow=.22, hipw=.08)
    b = f["Body"]
    b.tube([(0, 0, .46), (0, 0, .7), (0, 0, .9)], [.13, .15, .07], LINEN(), 12, flat=.85)
    b.skirt((0, 0, 0), .13, .32, .72, .12, LINEN(), 24, 1, 61, .15)
    for i in range(6):
        b.tube([(.14, .03, .84 - i * .03), (0, -.15 - i * .004, .82 - i * .035), (-.14, .03, .84 - i * .03), (0, .14, .83 - i * .03), (.14, .03, .84 - i * .03)], .009, THREAD(), 5, False)
    h = f["Head"]                                          # 머리 대신 실패
    h.lathe((0, 0, .93), [(.17, 0), (.17, .035), (.09, .05), (.13, .12), (.15, .19), (.13, .26), (.09, .32), (.17, .335), (.17, .37)], WOOD(), 18)
    for i in range(12):
        z = 1.0 + i * .018
        r = .13 + .03 * math.sin(i / 11 * math.pi)
        h.tube([(math.cos(a) * r, math.sin(a) * r, z + a * .002) for a in [math.tau * k / 12 for k in range(13)]], .011, THREAD(), 5, False)
    for x in (-.05, .05):
        h.nail((x, -.2, 1.13), (x, -.13, 1.12), .018, BRASS())
    f.limbs(LINEN(), BLACK(), .035, .045, fore=.22, hands=WAX())
    q = f.hand("R", .22)
    f["ForeR"].tube([q + Vector((0, .1, 0)), q + Vector((0, -.12, 0)), q + Vector((0, -.2, 0)), q + Vector((0, -.5, 0))], [.012, .06, .02, .003], BONE(), 8)
    return f


def _maid(hip, sh, neck, shw, seed, veil):
    f = Fig(hip=hip, sh=sh, shw=shw, neck=neck, elbow=.3, knee=.45)
    b = f["Body"]
    b.tube([(0, 0, hip - .08), (0, 0, hip + .12), (0, 0, sh - .08), (0, 0, neck - .02)], [.13, .1, .16, .05], BLACK(), 14, flat=.75)
    b.skirt((0, 0, 0), .11, .42, hip + .12, .02, BLACK(), 34, 1, seed, .04)
    b.skirt((0, 0, 0), .105, .3, hip + .1, hip - .4, LINEN() if not veil else BLACK(), 28, 1, seed + 1, .25)
    for i in range(5):
        z = hip + .16 + i * .05
        b.tube([(-.07, -.11 - i * .006, z), (.07, -.11 - i * .006, z + .04)], .007, THREAD(), 5)
        b.tube([(.07, -.11 - i * .006, z), (-.07, -.11 - i * .006, z + .04)], .007, THREAD(), 5)
    return f


def maid():                                                # 바늘 시녀
    f = _maid(.88, 1.34, 1.47, .19, 71, False)
    h = f["Head"]
    h.ball((0, 0, 1.56), .1, LINEN(), (.85, .95, 1.2), 12)
    h.ball((0, .04, 1.62), .1, BLACK(), (1, 1, 1), 12)
    h.nail((-.05, -.12, 1.57), (-.045, .02, 1.57), .012, STEEL())
    h.nail((.05, -.12, 1.57), (.045, .02, 1.57), .012, STEEL())
    h.tube([(-.05, -.088, 1.49), (0, -.1, 1.485), (.05, -.088, 1.49)], .006, THREAD(), 5)
    f.limbs(BLACK(), BLACK(), .036, .05, hands=LINEN())
    q = f.hand("R")
    f["ForeR"].tube([q + Vector((0, .22, 0)), q + Vector((0, .1, 0)), q + Vector((0, -1.2, 0))], [.026, .024, .003], STEEL(), 8, flat=.6)
    f["ForeR"].tube([q + Vector((0, .2, 0)), q + Vector((.12, .3, -.2)), q + Vector((.03, .2, -.5))], .007, THREAD(), 5)
    return f


def knotter():                                             # 정예: 매듭 늙은이
    f = Fig(hip=.7, sh=1.24, shw=.3, neck=1.28, lean=.22, elbow=.4)
    b = f["Body"]
    b.tube([(0, .05, .66), (0, .1, .95), (0, .02, 1.2), (0, -.14, 1.3)], [.22, .27, .28, .1], LINEN(), 14, flat=.85)
    b.ball((0, .16, 1.22), .24, LINEN(), (1.1, .8, .8), lump=.4)
    b.skirt((0, .02, 0), .25, .4, .95, .06, BLACK(), 28, .95, 81, .12)
    for i in range(16):
        a = i * 2.4
        b.ball((math.cos(a) * .27, .06 + math.sin(a) * .24, .8 + i * .027), .036, THREAD(), n=7)
    h = f["Head"]
    h.ball((0, -.28, 1.36), .125, LINEN(), (.9, 1, 1.15), lump=.3)
    h.tube([(math.cos(a) * .12, -.28 + math.sin(a) * .13, 1.37 + .03 * math.sin(a * 2)) for a in [math.tau * k / 12 for k in range(13)]], .02, THREAD(), 6, False)
    h.ball((0, -.395, 1.31), .04, VOID(), (1.2, .6, 1), 8)
    f.limbs(LINEN(), BLACK(), .055, .07, fore=.42, hands=GREY())
    q = f.hand("R", .42)
    f["ForeR"].tube([q + Vector((0, .2, 0)), q + Vector((0, -1.0, 0))], .03, BONE(), 8)
    f["ForeR"].tube([q + Vector((0, -.95, 0)), q + Vector((0, -1.12, .16)), q + Vector((0, -1.3, 0)), q + Vector((0, -1.2, -.18))], [.03, .035, .025, .003], STEEL(), 7)
    return f


def widow():                                               # 실을 꿰는 과부
    f = _maid(.92, 1.42, 1.54, .22, 91, True)
    b = f["Body"]
    b.skirt((0, .03, 0), .07, .34, 1.6, 1.0, BLACK(), 30, .9, 93, .2)
    for s in (-1, 1):                                      # 등에서 뻗은 거미 같은 팔과 바늘
        for k in range(3):
            z = 1.42 - k * .1
            a = Vector((s * .1, .12, z))
            e = Vector((s * (.55 + .07 * k), .22, z + .34 - k * .2))
            t = Vector((s * (.72 + .1 * k), -.22, z - .12 - k * .24))
            b.tube([a, a.lerp(e, .55) + Vector((0, 0, .05)), e], [.03, .026, .022], GREY(), 7)
            b.tube([e, t], [.022, .014], GREY(), 7)
            b.nail(t + (e - t).normalized() * .05, t + (t - e).normalized() * .45, .011, STEEL())
    h = f["Head"]
    h.ball((0, -.01, 1.66), .105, WAX(), (.82, .95, 1.25), 14)
    h.skirt((0, .02, 0), .06, .2, 1.8, 1.36, BLACK(), 26, 1, 95, .3)
    for x in (-.035, .035):
        h.ball((x, -.108, 1.68), .02, VOID(), (1, .5, 1.4), 8)
        h.ball((x, -.118, 1.68), .008, EYE(), n=6)
    h.tube([(-.06, -.1, 1.6), (0, -.115, 1.585), (.06, -.1, 1.6)], .007, THREAD(), 5)
    for i in range(5):
        h.nail((-.12 + i * .06, .06, 1.95 - abs(i - 2) * .03), (-.05 + i * .025, .02, 1.76), .01, STEEL())
    f.limbs(BLACK(), BLACK(), .036, .05, fore=.3, hands=WAX())
    q = f.hand("R", .3)
    f["ForeR"].tube([q + Vector((0, .35, 0)), q + Vector((0, .2, 0)), q + Vector((0, -1.35, 0))], [.03, .034, .003], STEEL(), 8, flat=.6)
    f["ForeR"].tube([q + Vector((0, .33, 0)), q + Vector((.2, .4, -.3)), q + Vector((.05, .2, -.7))], .008, THREAD(), 5)
    q = f.hand("L", .3)
    f["ForeL"].lathe(q + Vector((0, 0, -.16)), [(.11, 0), (.11, .025), (.07, .035), (.07, .15), (.11, .16), (.11, .185)], WOOD(), 14)
    f["ForeL"].lathe(q + Vector((0, 0, -.125)), [(.085, 0), (.1, .05), (.085, .105)], THREAD(), 14)
    return f


# ================================================================ 3막
def armor():                                               # 정예: 앞서 버려진 병사
    f = Fig(hip=.92, sh=1.5, shw=.3, hipw=.12, neck=1.62, elbow=.32, knee=.45)
    st = IRON()
    b = f["Body"]
    b.tube([(0, 0, .85), (0, 0, 1.0), (0, -.02, 1.25), (0, 0, 1.48), (0, 0, 1.6)], [.17, .18, .27, .25, .1], st, 16, flat=.78)
    b.skirt((0, 0, 0), .2, .32, 1.0, .5, BLACK(), 26, .85, 101, .5)
    b.ball((.06, -.2, 1.3), .07, VOID(), (1, .5, 1.2))
    for i in range(3):
        b.nail((-.12 + i * .1, -.32, 1.38 - i * .1), (-.1 + i * .1, -.12, 1.34 - i * .1), .015)
    h = f["Head"]
    h.lathe((0, 0, 1.58), [(.13, 0), (.14, .06), (.145, .14), (.14, .22), (.12, .28), (.05, .32), (.01, .33)], st, 18, (1, 1.1))
    h.box((0, -.145, 1.73), (.19, .03, .024), VOID(), bev=.004)
    h.box((0, -.155, 1.7), (.02, .03, .22), RUST(), bev=.005)
    h.ball((-.05, -.155, 1.73), .012, EYE(), n=6)
    f.limbs(BLACK(), BLACK(), .066, .085, boots=st, hands=st, fore=.3)
    for s, x in (("R", -1), ("L", 1)):
        f["Arm" + s].ball(f["Arm" + s].pivot + Vector((x * .03, 0, .02)), .13, st, (1, 1, .85), 14)
    sword(f["ForeR"], f.hand("R", .3), 1.15, RUST(), .09, .34)
    return f


FIGS = dict(soldier=soldier, lancer=lancer, starved=starved, crossbow=crossbow, butcher=butcher, nailer=nailer, hammerer=hammerer,
            executioner=executioner, spinner=spinner, maid=maid, knotter=knotter, widow=widow, armor=armor)


# ================================================================ 장비 (크기 약 1)
def item(name):
    p = Part(name, (0, 0, 0))
    V = Vector
    if name == "saw_dagger":
        p.tube([(0, .5, 0), (0, .2, 0)], .06, LEATHER()); p.box((0, .17, 0), (.34, .06, .09), IRON())
        p.box((0, -.18, 0), (.15, .66, .035), RUST(), bev=.01, taper=.8)
        for i in range(8):
            p.nail((.06, .1 - i * .085, 0), (.17, .07 - i * .085, 0), .03, STEEL())
        p.nail((0, -.45, 0), (0, -.68, 0), .06, RUST())
    elif name == "blood_thread":
        p.lathe((0, 0, -.35), [(.32, 0), (.32, .07), (.14, .09), (.14, .6), (.32, .62), (.32, .7)], WOOD())
        for i in range(12):
            r = .24 + .02 * (i % 2)
            p.tube([(math.cos(a) * r, math.sin(a) * r, -.24 + i * .042) for a in [math.tau * k / 16 for k in range(17)]], .025, THREAD(), 6, False)
        p.nail((.2, .3, .2), (-.2, -.6, -.1), .025, STEEL())
    elif name == "sauce_shield":
        p.lathe((0, 0, -.08), [(.2, 0), (.3, .02), (.5, .14), (.55, .2), (.52, .2), (.3, .07), (.05, .05)], LINEN(), 24)
        p.lathe((0, 0, -.02), [(.18, 0), (.2, .03), (.06, .09), (.01, .1)], BRASS())
    elif name == "cracked_bell":
        p.lathe((0, 0, -.4), [(.42, 0), (.4, .06), (.3, .22), (.25, .45), (.2, .6), (.08, .68), (.02, .69)], BRASS(), 24)
        p.tube([(-.1, 0, .28), (0, 0, .42), (.1, 0, .28)], .035, IRON(), 6, False)
        p.tube([(.05, -.42, -.4), (.02, -.35, -.2), (.09, -.3, -.02), (.04, -.24, .1)], [.03, .022, .018, .004], VOID(), 5)
        p.ball((0, 0, -.42), .09, IRON())
    elif name == "old_boots":
        for x in (-.2, .2):
            p.tube([(x, .12, .4), (x, .1, .05), (x, .06, -.2), (x, .02, -.3)], [.16, .13, .14, .15], LEATHER())
            p.ball((x, -.15, -.27), .16, LEATHER(), (.9, 1.7, .7))
            p.box((x, -.08, -.38), (.24, .56, .05), BLACK())
    elif name == "hunter_eye":
        p.ball((0, 0, 0), .4, BONE(), n=20); p.ball((0, -.3, 0), .19, RUST(), (1, .6, 1)); p.ball((0, -.38, 0), .1, VOID(), (.45, .5, 1.2))
        p.tube([(0, .35, 0), (.1, .55, -.1), (0, .7, -.2)], [.1, .06, .02], BLOOD())
        p.lathe((0, 0, -.42), [(.24, 0), (.26, .08), (.3, .12), (.28, .14)], BRASS())
    elif name == "ash_armor":
        p.tube([(0, 0, -.4), (0, 0, -.1), (0, 0, .2), (0, 0, .38)], [.3, .36, .4, .22], IRON(), 16, flat=.65)
        for x in (-.42, .42):
            p.ball((x, 0, .25), .17, IRON(), (1, 1, .8))
        p.box((0, -.26, 0), (.04, .05, .6), GREY())
    elif name == "coffin_nail":
        p.nail((0, .1, .55), (0, -.1, -.65), .1, IRON()); p.tube([(-.13, 0, .1), (0, -.14, .05), (.13, 0, .1), (0, .14, .13), (-.13, 0, .1)], .03, LINEN(), 6, False)
    elif name == "hungry_crown":
        p.lathe((0, 0, -.2), [(.42, 0), (.44, .1), (.43, .2), (.38, .2), (.37, 0)], BRASS(), 24)
        for i in range(8):
            a = math.tau * i / 8
            p.nail((math.cos(a) * .41, math.sin(a) * .41, 0), (math.cos(a) * .47, math.sin(a) * .47, .42), .05, BONE())
            p.ball((math.cos(a + .4) * .43, math.sin(a + .4) * .43, -.09), .05, BLOOD())
    elif name == "lead_heart":
        p.ball((-.16, 0, .14), .27, IRON()); p.ball((.16, 0, .14), .27, IRON()); p.tube([(0, 0, -.5), (0, 0, -.1), (0, 0, .1)], [.02, .27, .36], IRON(), 14, flat=.72)
        p.nail((.2, -.4, .4), (.02, 0, .05), .04)
    elif name == "whetstone":
        p.box((0, 0, 0), (.4, .8, .22), GREY(), (0, 0, .3), .05); p.box((0, 0, .13), (.3, .7, .02), STEEL(), (0, 0, .3))
    elif name == "gallows_rope":
        p.tube([(math.cos(a) * .3, 0, math.sin(a) * .34 - .15) for a in [math.tau * k / 20 for k in range(21)]], .045, LINEN(), 7, False)
        p.tube([(0, 0, .18), (0, 0, .5)], .09, LINEN()); p.tube([(0, 0, .5), (.03, 0, .75)], .045, LINEN())
        for i in range(5):
            p.tube([(-.1, 0, .22 + i * .06), (0, -.1, .22 + i * .06), (.1, 0, .22 + i * .06)], .03, WOOD(), 5)
    elif name == "broken_compass":
        p.lathe((0, 0, -.1), [(.42, 0), (.45, .06), (.45, .14), (.4, .16), (.38, .1), (.01, .1)], BRASS(), 24)
        p.lathe((0, 0, .0), [(.37, 0), (.37, .01), (.01, .012)], LINEN(), 24)
        p.box((.03, .05, .05), (.07, .5, .025), BLOOD(), (0, 0, .6), taper=.6); p.ball((0, 0, .06), .05, IRON())
    elif name == "penance_chain":
        for i in range(6):
            c = V((-.45 + i * .18, 0, .22 - abs(i - 2.5) * -.09 - .3))
            pts = []
            for k in range(13):
                a = math.tau * k / 12
                q = V((math.cos(a) * .14, math.sin(a) * .09, 0))
                pts.append(c + (q if i % 2 else V((q.x, 0, q.y))))
            p.tube(pts, .032, IRON(), 6, False)
        p.nail((.55, 0, .4), (.5, 0, -.35), .04)
    elif name == "old_blood":
        p.lathe((0, 0, -.45), [(.22, 0), (.28, .05), (.28, .45), (.1, .6), (.09, .75), (.12, .77)], BLOOD(), 20)
        p.lathe((0, 0, .3), [(.08, 0), (.09, .13)], WOOD(), 12); p.tube([(-.12, 0, .2), (0, -.12, .2), (.12, 0, .2), (0, .12, .2), (-.12, 0, .2)], .02, LINEN(), 5, False)
    elif name == "cold_wax":
        p.lathe((0, 0, -.4), [(.42, 0), (.36, .06), (.22, .1), (.2, .5), (.17, .55), (.02, .5)], BONE(), 18)
        for i in range(6):
            a = i * 1.05
            p.tube([(math.cos(a) * .19, math.sin(a) * .19, .12), (math.cos(a) * .23, math.sin(a) * .23, -.1 - .04 * (i % 3))], [.04, .055], BONE(), 7)
        p.tube([(0, 0, .1), (.02, 0, .24)], .014, VOID(), 5)
    elif name == "liar_tongue":
        p.tube([(0, .5, .1), (0, .2, .15), (0, -.1, .1), (.03, -.4, -.05), (.06, -.55, -.2)], [.1, .2, .22, .19, .06], BLOOD(), 12, flat=.4)
        p.nail((.02, -.1, .5), (.02, -.1, -.3), .05)
    elif name == "glass_heart":
        with bpy.data.libraries.load(PROPS) as (a, b):
            b.objects = ["Heart"]
        o = b.objects[0]
        vs = [v.co.copy() for v in o.data.vertices]
        c = sum(vs, V()) / len(vs)
        k = .5 / max((v - c).length for v in vs)
        p.add([(v - c) * k for v in vs], [list(q.vertices) for q in o.data.polygons], GLASS())
    p.finish(.006)
    return p.ob


ITEMS = ["saw_dagger", "blood_thread", "sauce_shield", "cracked_bell", "old_boots", "hunter_eye", "ash_armor", "coffin_nail", "hungry_crown",
         "glass_heart", "lead_heart", "whetstone", "gallows_rope", "broken_compass", "penance_chain", "old_blood", "cold_wax", "liar_tongue"]
PROPS = os.path.join(os.environ["USERPROFILE"], "Documents", "Codex", "2026-12-20", "you-are-a-professional-anime-character", "outputs", "horror_props.blend")


def wipe():
    for o in list(bpy.data.objects):
        bpy.data.objects.remove(o, do_unlink=True)


def export(path):
    bpy.ops.object.select_all(action='SELECT')
    bpy.ops.export_scene.gltf(filepath=path, export_format='GLB', use_selection=True, export_apply=False, export_colors=True,
                              export_yup=True, export_animations=False, export_cameras=False, export_lights=False)


def photo(path, c, dist, res, pos):
    """투명 배경 초상"""
    S.render.engine = 'BLENDER_EEVEE'
    S.render.film_transparent = True
    S.view_settings.view_transform = 'Standard'
    S.render.resolution_x, S.render.resolution_y = res
    if not S.world:
        S.world = bpy.data.worlds.new("W")
        S.world.use_nodes = True
        S.world.node_tree.nodes["Background"].inputs[0].default_value = (.05, .06, .08, 1)
    for n, e, col, at in (("K", 160, (1, .72, .45), (-2, -3, 3.4)), ("R", 260, (.9, .2, .1), (2.2, 2.5, 2.5)), ("F", 30, (.6, .7, 1), (3, -2.5, .8))):
        l = bpy.data.lights.new(n, 'AREA'); l.energy, l.color, l.size = e * (dist / 4) ** 2, col, 1.2
        o = bpy.data.objects.new(n, l); S.collection.objects.link(o)
        o.location = Vector(c) + Vector(at) * dist / 4
        o.rotation_euler = (Vector(c) - o.location).to_track_quat('-Z', 'Y').to_euler()
    cam = bpy.data.cameras.new("C"); cam.lens = 60
    co = bpy.data.objects.new("C", cam); S.collection.objects.link(co)
    co.location = Vector(c) + Vector(pos).normalized() * dist
    co.rotation_euler = (Vector(c) - co.location).to_track_quat('-Z', 'Y').to_euler()
    S.camera = co
    S.render.filepath = path
    bpy.ops.render.render(write_still=True)


# 의자에 축 늘어진 내 몸 (실제 크기, 의자 바닥 가운데가 원점, 앞쪽 +Y)
def my_body():
    p = Part("MyBody", (0, 0, 0))
    coat, skin, hair = mat("Coat", (.07, .06, .065), .95), mat("DeadSkin", (.36, .29, .25), .6), mat("Hair", (.02, .014, .01), .8)
    p.tube([(0, -.02, .98), (0, -.12, 1.15), (0, -.14, 1.35), (0, -.08, 1.55), (0, .0, 1.66)], [.2, .19, .23, .25, .1], coat, 20, flat=.72)
    p.tube([(0, -.02, 1.62), (0, .06, 1.7)], [.075, .07], skin, 12)
    p.ball((0, .16, 1.7), .145, skin, (.82, 1.05, 1.0), 20)
    p.ball((0, .12, 1.745), .16, hair, (.9, 1.05, .9), 20, .25)
    for i in range(16):
        x = -.12 + i * .016
        p.tube([(x, .2, 1.8), (x * 1.1, .3, 1.72), (x * 1.15, .3 + .02 * (i % 3), 1.55 - .02 * (i % 4))], [.02, .017, .003], hair, 5)
    p.tube([(-.2, -.02, 1.6), (0, .06, 1.63), (.2, -.02, 1.6)], [.07, .09, .07], coat, 10)
    for s in (-1, 1):
        p.tube([(s * .24, -.07, 1.55), (s * .34, .08, 1.3), (s * .33, .16, 1.2), (s * .33, .42, 1.19), (s * .32, .6, 1.19)], [.095, .085, .075, .065, .055], coat, 12)
        p.tube([(s * .11, -.02, 1.03), (s * .15, .3, 1.02), (s * .16, .42, .96), (s * .16, .45, .6), (s * .16, .44, .1)], [.12, .11, .095, .08, .06], coat, 12)
        p.ball((s * .16, .5, .06), .075, LEATHER(), (.9, 1.9, .8))
    p.finish(.012)


for k, fn in FIGS.items():
    if ONLY and k not in ONLY:
        continue
    wipe()
    f = fn()
    f.finish(.012 if k != "executioner" else .02)
    export(os.path.join(PROJ, "models", "figures", k + ".glb"))
    n = sum(len(o.data.polygons) for o in bpy.data.objects if o.type == 'MESH')
    # 초상용 자세
    for nm, r in (("ArmR", (-.5, 0, .15)), ("ForeR", (-.7, 0, 0)), ("ArmL", (-.35, 0, -.25)), ("ForeL", (-.8, 0, 0))):
        o = bpy.data.objects.get(nm)
        if o:
            o.rotation_euler = r
    top = f["Head"].pivot.z + .22
    photo(os.path.join(PROJ, "images", "enemies", k + ".png"), (0, -.1, top * .55), top * 2.05 + .5, (300, 380), (-.55, -1, .45))
    print("FIG", k, n)

if not ONLY or "items" in ONLY:
    wipe()
    obs = [item(k) for k in ITEMS]
    export(os.path.join(PROJ, "models", "items.glb"))
    for o in obs:
        o.hide_render = True
    for k, o in zip(ITEMS, obs):
        o.hide_render = False
        photo(os.path.join(PROJ, "images", "items", k + ".png"), (0, 0, 0), 3.3, (160, 160), (-.5, -1, .8))
        o.hide_render = True
        for q in [q for q in bpy.data.objects if q.type in ('LIGHT', 'CAMERA')]:
            bpy.data.objects.remove(q, do_unlink=True)
    print("ITEMS", len(obs))
