class_name FigureKit
extends RefCounted
## 모델 파일 없이 코드로 빚는 적의 말. models/figures/*.glb 와 관절 이름이 같아 figure.gd 의 자세가 그대로 먹는다.
## 자리는 모두 바닥이 0 인 전체 기준으로 적는다 (x 오른쪽, y 위, z 앞). 조각의 원점은 관절로 옮겨진다.

const KINDS := ["candle_child", "plank_guard", "bell_ringer", "rag_doll", "needler", "cinder", "clerk"]

static var cache := {}
static var mats := {}

var piv := {}                              # 관절 이름 -> 전체 기준 자리
var st := {}                               # 관절 이름 -> {재질 이름: SurfaceTool}
var rnd := RandomNumberGenerator.new()


static func make(kind: String) -> Node3D:
	if not cache.has(kind):
		var k := FigureKit.new()
		k.rnd.seed = hash(kind)
		k.call(kind)
		cache[kind] = k.finish()
	return cache[kind].instantiate()


static func M(k: String) -> StandardMaterial3D:
	if not mats.has(k):
		# 색, 거칠기, 금속, 빛
		var v: Array = {
			"wax": [Color(0.8, 0.7, 0.52), 0.45, 0.0, 0.0], "drip": [Color(0.9, 0.83, 0.68), 0.35, 0.0, 0.0],
			"skin": [Color(0.4, 0.37, 0.34), 0.6, 0.0, 0.0], "char": [Color(0.075, 0.06, 0.055), 0.95, 0.0, 0.0],
			"linen": [Color(0.55, 0.49, 0.4), 0.95, 0.0, 0.0], "patch": [Color(0.42, 0.14, 0.12), 0.95, 0.0, 0.0],
			"black": [Color(0.05, 0.045, 0.05), 0.95, 0.0, 0.0], "leather": [Color(0.24, 0.12, 0.065), 0.7, 0.0, 0.0],
			"wood": [Color(0.33, 0.19, 0.1), 0.85, 0.0, 0.0], "wood2": [Color(0.25, 0.14, 0.075), 0.85, 0.0, 0.0],
			"iron": [Color(0.2, 0.2, 0.22), 0.5, 0.7, 0.0], "rust": [Color(0.36, 0.15, 0.07), 0.85, 0.35, 0.0],
			"brass": [Color(0.62, 0.4, 0.14), 0.35, 0.8, 0.0], "steel": [Color(0.6, 0.6, 0.63), 0.4, 0.7, 0.0],
			"thread": [Color(0.6, 0.02, 0.03), 0.6, 0.0, 0.0], "bone": [Color(0.72, 0.62, 0.45), 0.55, 0.0, 0.0],
			"paper": [Color(0.78, 0.7, 0.53), 0.9, 0.0, 0.0], "void": [Color(0.01, 0.008, 0.008), 1.0, 0.0, 0.0],
			"glow": [Color(1.0, 0.27, 0.03), 0.6, 0.0, 0.9], "flame": [Color(1.0, 0.5, 0.1), 0.6, 0.0, 1.3],
			"eye": [Color(1.0, 0.1, 0.02), 0.5, 0.0, 4.0], "pale": [Color(1.0, 0.78, 0.42), 0.5, 0.0, 3.0]}[k]
		var m := StandardMaterial3D.new()
		m.resource_name = "K_" + k
		m.albedo_color = v[0]
		m.roughness = v[1]
		m.metallic = v[2]
		m.cull_mode = BaseMaterial3D.CULL_DISABLED
		if v[3] > 0.0:
			m.emission_enabled = true
			m.emission = v[0]
			m.emission_energy_multiplier = v[3]
		mats[k] = m
	return mats[k]


# ---------------------------------------------------------------- 뼈대
func rig(hip := 0.86, sh := 1.36, shw := 0.2, neck := 1.48, knee := 0.44, elbow := 0.27, lean := 0.0, hipw := 0.1) -> void:
	piv = {"Body": Vector3(0, hip, 0), "Head": Vector3(0, neck, lean)}
	for q in [["R", -1.0], ["L", 1.0]]:
		piv["Arm" + q[0]] = Vector3(q[1] * shw, sh, lean * 0.8)
		piv["Fore" + q[0]] = Vector3(q[1] * (shw + 0.03), sh - elbow, lean * 0.8)
		piv["Leg" + q[0]] = Vector3(q[1] * hipw, hip, 0)
		piv["Shin" + q[0]] = Vector3(q[1] * hipw, knee, 0.01)


func finish() -> PackedScene:
	var root := Node3D.new()
	var par := {"Head": "Body", "ArmR": "Body", "ArmL": "Body", "ForeR": "ArmR", "ForeL": "ArmL", "ShinR": "LegR", "ShinL": "LegL"}
	var node := {}
	for n in ["Body", "Head", "ArmR", "ArmL", "ForeR", "ForeL", "LegR", "LegL", "ShinR", "ShinL"]:
		var mi := MeshInstance3D.new()
		mi.name = n
		var up: String = par.get(n, "")
		mi.position = piv[n] - (piv[up] if up != "" else Vector3.ZERO)
		var am := ArrayMesh.new()
		for k in st.get(n, {}):
			st[n][k].commit(am)
			am.surface_set_material(am.get_surface_count() - 1, M(k))
		mi.mesh = am
		(node[up] if up != "" else root).add_child(mi)
		mi.owner = root
		node[n] = mi
	var ps := PackedScene.new()
	ps.pack(root)
	root.free()
	return ps


func put(part: String, m: String, mesh: Mesh, at: Vector3, b := Basis.IDENTITY) -> void:
	if not st.has(part):
		st[part] = {}
	if not st[part].has(m):
		st[part][m] = SurfaceTool.new()
		st[part][m].begin(Mesh.PRIMITIVE_TRIANGLES)
	var am := ArrayMesh.new()                  # 기본 도형의 배열만 꺼내 묶는다
	am.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, mesh.surface_get_arrays(0))
	st[part][m].append_from(am, 0, Transform3D(b, at - piv[part]))


func ball(part: String, m: String, p: Vector3, r: float, s := Vector3.ONE) -> void:
	var q := SphereMesh.new()
	q.radius = r
	q.height = r * 2.0
	q.radial_segments = 14 if r > 0.05 else 7
	q.rings = 7 if r > 0.05 else 4
	put(part, m, q, p, Basis.from_scale(s))


func box(part: String, m: String, p: Vector3, size: Vector3, r := Vector3.ZERO) -> void:
	var q := BoxMesh.new()
	q.size = size
	put(part, m, q, p, Basis.from_euler(r))


func cone(part: String, m: String, a: Vector3, b: Vector3, ra: float, rb: float, seg := 9) -> void:
	var q := CylinderMesh.new()
	q.bottom_radius = ra
	q.top_radius = rb
	q.height = a.distance_to(b)
	q.radial_segments = seg
	q.rings = 1
	var d := (b - a).normalized()
	put(part, m, q, (a + b) * 0.5, Basis(Quaternion(Vector3.UP, d)) if d.y > -0.999 else Basis(Vector3.RIGHT, PI))


func tube(part: String, m: String, pts: Array, r0: float, r1: float, seg := 9) -> void:
	for i in pts.size() - 1:
		var a := lerpf(r0, r1, float(i) / (pts.size() - 1))
		var b := lerpf(r0, r1, float(i + 1) / (pts.size() - 1))
		cone(part, m, pts[i], pts[i + 1], a, b, seg)
		if i > 0:
			ball(part, m, pts[i], a * 0.99)


# 세로로 돌린 몸통: [반지름, 높이]. zk 는 앞뒤 납작함, off 는 높이에 따라 앞으로 숙는 정도
func lathe(part: String, m: String, prof: Array, c := Vector3.ZERO, zk := 0.82, seg := 16, jag := 0.0) -> void:
	var t := SurfaceTool.new()
	t.begin(Mesh.PRIMITIVE_TRIANGLES)
	var low := []
	for k in seg:
		low.append(rnd.randf_range(-jag, jag) + (jag if k % 2 else -jag))
	for i in prof.size():
		for k in seg:
			var a := TAU * k / seg
			var y: float = prof[i][1] + (low[k] if i == 0 else 0.0)
			t.add_vertex(c + Vector3(cos(a) * prof[i][0], y, sin(a) * prof[i][0] * zk))
	for i in prof.size() - 1:
		for k in seg:
			var a := i * seg + k
			var b := i * seg + (k + 1) % seg
			for v in [a, b, b + seg, a, b + seg, a + seg]:
				t.add_index(v)
	t.generate_normals()
	put(part, m, t.commit(), Vector3.ZERO)


func limbs(arm: String, leg: String, r := 0.05, lr := 0.065, hand := "", fore := 0.28) -> void:
	for s in ["R", "L"]:
		var sh: Vector3 = piv["Arm" + s]
		var el: Vector3 = piv["Fore" + s]
		cone("Arm" + s, arm, sh + Vector3(0, 0.03, 0), el, r * 1.25, r, 10)
		ball("Arm" + s, arm, sh, r * 1.3)
		cone("Fore" + s, arm, el, hand_at(s, fore), r, r * 0.8, 10)
		ball("Fore" + s, arm, el, r)
		ball("Fore" + s, hand if hand != "" else arm, hand_at(s, fore), r * 1.15)
		var h: Vector3 = piv["Leg" + s]
		var k: Vector3 = piv["Shin" + s]
		cone("Leg" + s, leg, h, k, lr * 1.2, lr * 0.85, 10)
		cone("Shin" + s, leg, k, Vector3(k.x, 0.05, 0), lr * 0.85, lr * 0.65, 10)
		ball("Shin" + s, leg, Vector3(k.x, 0.04, 0.05), lr, Vector3(0.9, 0.6, 1.7))


func hand_at(s: String, fore := 0.28) -> Vector3:
	return piv["Fore" + s] - Vector3(0, fore, 0)


# ================================================================ 1막
## 촛불 아이: 머리가 타는 초. 쓰러지면 촛농이 터진다
func candle_child() -> void:
	rig(0.5, 0.92, 0.17, 1.0, 0.27, 0.2)
	lathe("Body", "wax", [[0.27, 0.3], [0.22, 0.5], [0.16, 0.75], [0.17, 0.92], [0.09, 1.02]], Vector3.ZERO, 0.9, 16, 0.05)
	for i in 9:
		var a := TAU * i / 9.0
		var y := 0.8 - 0.09 * (i % 4)
		tube("Body", "drip", [Vector3(cos(a) * 0.14, 0.96, sin(a) * 0.13), Vector3(cos(a) * 0.18, y, sin(a) * 0.165), Vector3(cos(a) * 0.2, y - 0.09, sin(a) * 0.18)], 0.018, 0.034, 6)
	lathe("Head", "wax", [[0.15, 1.0], [0.215, 1.05], [0.2, 1.3], [0.195, 1.5], [0.15, 1.53], [0.05, 1.48]], Vector3.ZERO, 0.95)
	for i in 11:
		var a := TAU * i / 11.0 + 0.2
		var y := 1.3 - 0.075 * ((i * 5) % 4)
		if absf(sin(a) - 1.0) < 0.3:
			y = 1.42
		tube("Head", "drip", [Vector3(cos(a) * 0.18, 1.52, sin(a) * 0.17), Vector3(cos(a) * 0.21, y, sin(a) * 0.2), Vector3(cos(a) * 0.215, y - 0.05, sin(a) * 0.205)], 0.022, 0.036, 6)
	for x in [-0.075, 0.075]:
		ball("Head", "void", Vector3(x, 1.27, 0.175), 0.042, Vector3(0.9, 1.4, 0.5))
		ball("Head", "glow", Vector3(x, 1.26, 0.192), 0.014)
	ball("Head", "void", Vector3(0, 1.14, 0.19), 0.05, Vector3(0.7, 1.1, 0.4))
	cone("Head", "void", Vector3(0, 1.48, 0), Vector3(0.01, 1.6, 0), 0.012, 0.009, 5)
	ball("Head", "glow", Vector3(0.01, 1.64, 0), 0.062, Vector3(1, 1.25, 1))
	cone("Head", "flame", Vector3(0.01, 1.64, 0), Vector3(0.03, 1.88, 0), 0.055, 0.002, 9)
	limbs("wax", "wax", 0.036, 0.05, "drip", 0.2)


## 문짝 든 시종: 떼어 낸 문 뒤에 숨는다
func plank_guard() -> void:
	rig(0.78, 1.24, 0.26, 1.34, 0.4, 0.27, 0.08, 0.12)
	lathe("Body", "leather", [[0.31, 0.42], [0.27, 0.72], [0.24, 0.98]], Vector3.ZERO, 0.85, 18, 0.05)
	lathe("Body", "skin", [[0.24, 0.86], [0.29, 1.05], [0.28, 1.24], [0.12, 1.38]], Vector3(0, 0, 0.03), 0.8)
	tube("Body", "iron", [Vector3(-0.24, 1.32, 0.02), Vector3(0.0, 1.05, 0.28), Vector3(0.24, 0.9, 0.1)], 0.026, 0.026, 6)
	ball("Head", "skin", Vector3(0, 1.45, 0.1), 0.135, Vector3(0.95, 1.05, 1.0))
	lathe("Head", "rust", [[0.17, 1.44], [0.165, 1.52], [0.12, 1.61], [0.02, 1.64]], Vector3(0, 0, 0.09), 1.0)
	box("Head", "iron", Vector3(0, 1.43, 0.23), Vector3(0.03, 0.17, 0.02))
	for x in [-0.05, 0.05]:
		ball("Head", "void", Vector3(x, 1.44, 0.215), 0.03)
		ball("Head", "pale", Vector3(x, 1.44, 0.238), 0.011)
	limbs("skin", "leather", 0.068, 0.085, "", 0.28)
	var q := hand_at("L")                      # 쉬는 자세에서 문이 곧게 서도록 팔 기울기만큼 미리 눕힌다
	var up := Vector3(0, 0, 1)
	var r := Basis(Vector3.RIGHT, 0.65)
	for i in 4:
		box("ForeL", "wood" if i % 2 else "wood2", q + r * Vector3(-0.4 + i * 0.175, 0.02, 0.09 + 0.012 * (i % 3)), Vector3(0.165, 1.16 - 0.07 * ((i * 3) % 4), 0.05), Vector3(0.65, 0, 0))
	for y in [-0.3, 0.34]:
		box("ForeL", "iron", q + r * Vector3(-0.14, y, 0.13), Vector3(0.72, 0.075, 0.022), Vector3(0.65, 0, 0))
		for i in 4:
			ball("ForeL", "rust", q + r * Vector3(-0.4 + i * 0.175, y, 0.145), 0.022)
	ball("ForeL", "brass", q + r * Vector3(0.1, 0.03, 0.15), 0.035)
	q = hand_at("R")
	cone("ForeR", "wood", q - up * 0.14, q + up * 0.5, 0.03, 0.055)
	for i in 8:
		var a := i * 2.4
		var c := q + up * (0.3 + 0.022 * i)
		cone("ForeR", "rust", c, c + Vector3(cos(a), sin(a), 0) * 0.12, 0.014, 0.003, 5)


## 종 치는 시종: 머리가 종. 종을 울려 다친 동료를 일으킨다
func bell_ringer() -> void:
	rig(0.8, 1.26, 0.23, 1.36, 0.42, 0.27, 0.04)
	lathe("Body", "black", [[0.36, 0.12], [0.3, 0.45], [0.2, 0.9], [0.24, 1.2], [0.1, 1.38]], Vector3.ZERO, 0.88, 20, 0.05)
	tube("Body", "brass", [Vector3(-0.17, 1.3, 0.12), Vector3(0, 1.02, 0.25), Vector3(0.17, 1.3, 0.12)], 0.016, 0.016, 6)
	for i in 3:
		lathe("Body", "brass", [[0.055, 0.0], [0.045, 0.03], [0.032, 0.09], [0.0, 0.1]], Vector3(-0.09 + 0.09 * i, 0.98 - 0.05 * (i % 2), 0.25), 1.0, 9)
	lathe("Head", "brass", [[0.275, 1.32], [0.25, 1.36], [0.2, 1.46], [0.18, 1.62], [0.15, 1.72], [0.03, 1.77]], Vector3(0, 0, 0.03), 1.0, 20)
	lathe("Head", "rust", [[0.262, 1.4], [0.247, 1.43]], Vector3(0, 0, 0.03), 1.0, 20)
	ball("Head", "void", Vector3(0, 1.52, 0.18), 0.075, Vector3(1.4, 0.6, 0.6))
	for x in [-0.045, 0.045]:
		ball("Head", "pale", Vector3(x, 1.52, 0.225), 0.014)
	tube("Head", "brass", [Vector3(-0.05, 1.75, 0.03), Vector3(-0.05, 1.84, 0.03), Vector3(0.05, 1.84, 0.03), Vector3(0.05, 1.75, 0.03)], 0.016, 0.016, 6)
	cone("Head", "iron", Vector3(0, 1.36, 0.03), Vector3(0.03, 1.22, 0.06), 0.014, 0.014, 6)
	ball("Head", "iron", Vector3(0.03, 1.21, 0.06), 0.04)
	limbs("black", "black", 0.055, 0.065, "skin")
	var q := hand_at("R")
	var f := Vector3(0, 0, 1)
	cone("ForeR", "wood", q - f * 0.35, q + f * 0.75, 0.024, 0.024)
	tube("ForeR", "iron", [q + f * 0.75, q + f * 0.86 + Vector3(0, -0.06, 0), q + f * 0.8 + Vector3(0, -0.16, 0)], 0.018, 0.014, 6)
	lathe("ForeR", "brass", [[0.15, -0.46], [0.12, -0.42], [0.09, -0.3], [0.07, -0.2], [0.0, -0.16]], q + f * 0.8, 1.0, 14)


# ================================================================ 2막
## 누더기 인형: 단추 눈, 꿰맨 입. 떼로 달려든다
func rag_doll() -> void:
	rig(0.52, 0.94, 0.17, 1.02, 0.28, 0.2)
	lathe("Body", "linen", [[0.12, 0.44], [0.2, 0.55], [0.19, 0.75], [0.15, 0.93], [0.07, 1.03]], Vector3.ZERO, 0.8)
	lathe("Body", "patch", [[0.3, 0.32], [0.22, 0.52], [0.165, 0.68]], Vector3.ZERO, 0.85, 18, 0.045)
	for i in 5:
		box("Body", "thread", Vector3(0, 0.7 + i * 0.05, 0.158 - 0.01 * i), Vector3(0.075, 0.012, 0.012), Vector3(0, 0, 0.5 if i % 2 else -0.5))
	ball("Head", "linen", Vector3(0, 1.25, 0.02), 0.235, Vector3(1.05, 0.95, 0.92))
	for x in [-0.09, 0.09]:
		var c := Vector3(x, 1.28, 0.215)
		cone("Head", "void" if x < 0.0 else "thread", c, c + Vector3(x * 0.3, 0, 0.03), 0.055 if x < 0.0 else 0.042, 0.05 if x < 0.0 else 0.038, 12)
		for s in [-1, 1]:
			box("Head", "linen", c + Vector3(x * 0.3, 0, 0.034), Vector3(0.05, 0.008, 0.008), Vector3(0, 0, s * 0.8))
	for i in 7:
		box("Head", "thread", Vector3(-0.09 + i * 0.03, 1.14 - 0.012 * (3 - absi(i - 3)), 0.2 + 0.004 * (3 - absi(i - 3))), Vector3(0.008, 0.045, 0.012))
	box("Head", "void", Vector3(0, 1.133, 0.205), Vector3(0.2, 0.01, 0.012))
	for i in 15:                               # 실로 만든 머리카락
		var a := TAU * i / 15.0
		if sin(a) > 0.75:
			continue
		var c := Vector3(cos(a) * 0.17, 1.42, sin(a) * 0.15)
		tube("Head", "thread", [Vector3(0, 1.47, 0), c, Vector3(cos(a) * 0.27, 1.3, sin(a) * 0.24), Vector3(cos(a) * 0.28, 1.02 + 0.05 * (i % 3), sin(a) * 0.24)], 0.026, 0.016, 5)
	limbs("linen", "linen", 0.045, 0.055, "patch", 0.2)
	for p in ["ArmR", "ArmL", "LegR", "LegL"]:
		ball(p, "patch", piv[p] - Vector3(0, 0.1, 0), 0.056, Vector3(1, 0.5, 1))
	var q := hand_at("R", 0.2)
	cone("ForeR", "steel", q - Vector3(0, 0, 0.12), q + Vector3(0, 0, 0.68), 0.022, 0.002, 7)


## 바늘 뿌리는 시녀: 머리가 바늘꽂이
func needler() -> void:
	rig(0.92, 1.4, 0.17, 1.54, 0.46, 0.28)
	lathe("Body", "black", [[0.42, 0.06], [0.33, 0.45], [0.15, 0.92], [0.19, 1.2], [0.16, 1.42], [0.06, 1.55]], Vector3.ZERO, 0.88, 22, 0.05)
	lathe("Body", "linen", [[0.24, 0.42], [0.2, 0.7], [0.158, 0.95]], Vector3(0, 0, 0.045), 0.92, 12, 0.06)
	for i in 5:
		box("Body", "thread", Vector3(0, 1.0 + i * 0.08, 0.155 + 0.012 * sin(i * 1.0)), Vector3(0.13, 0.012, 0.012), Vector3(0, 0, 0.6 if i % 2 else -0.6))
	lathe("Head", "linen", [[0.07, 1.5], [0.1, 1.58], [0.17, 1.62]], Vector3.ZERO, 1.0)
	ball("Head", "patch", Vector3(0, 1.74, 0), 0.185, Vector3(1.05, 0.88, 1.0))
	for i in 6:
		var a := TAU * i / 6.0
		tube("Head", "thread", [Vector3(0, 1.905, 0), Vector3(cos(a) * 0.15, 1.84, sin(a) * 0.14), Vector3(cos(a) * 0.197, 1.73, sin(a) * 0.19), Vector3(cos(a) * 0.14, 1.61, sin(a) * 0.13)], 0.01, 0.01, 5)
	for i in 22:                               # 사방에 꽂힌 바늘
		var y := 0.15 + 0.85 * float(i) / 22.0
		var a := i * 2.4
		var d := Vector3(cos(a) * sqrt(1.0 - y * y), y, sin(a) * sqrt(1.0 - y * y))
		var c := Vector3(0, 1.74, 0)
		cone("Head", "steel", c + d * 0.13, c + d * (0.34 + 0.05 * (i % 3)), 0.007, 0.006, 5)
		ball("Head", "bone" if i % 3 else "eye", c + d * (0.35 + 0.05 * (i % 3)), 0.02)
	for x in [-0.07, 0.07]:
		ball("Head", "void", Vector3(x, 1.72, 0.165), 0.036, Vector3(1.2, 0.7, 0.6))
		ball("Head", "eye", Vector3(x, 1.72, 0.186), 0.011)
	limbs("black", "black", 0.042, 0.055, "linen", 0.3)
	for s in ["R", "L"]:                       # 손가락 사이마다 바늘
		var q := hand_at(s, 0.3)
		for i in 5:
			var a := (i - 2) * 0.32
			cone("Fore" + s, "steel", q, q + Vector3(sin(a) * 0.46, -0.05, cos(a) * 0.46), 0.011, 0.002, 5)


# ================================================================ 3막
## 타다 남은 신자: 속에서 아직 타고 있다. 디딘 자리에 불이 남는다
func cinder() -> void:
	rig(0.84, 1.34, 0.25, 1.46, 0.43, 0.3, 0.06, 0.11)
	lathe("Body", "char", [[0.3, 0.4], [0.22, 0.72], [0.16, 0.92]], Vector3.ZERO, 0.85, 18, 0.09)
	lathe("Body", "char", [[0.15, 0.78], [0.2, 1.0], [0.26, 1.22], [0.22, 1.38], [0.09, 1.48]], Vector3(0, 0, 0.02), 0.78)
	ball("Body", "glow", Vector3(0, 1.12, 0.09), 0.13, Vector3(1.0, 1.35, 0.9))      # 갈라진 가슴 속의 불
	for i in 4:
		for s in [-1.0, 1.0]:
			tube("Body", "char", [Vector3(s * 0.2, 1.3 - i * 0.09, 0.08), Vector3(s * 0.13, 1.27 - i * 0.09, 0.2), Vector3(s * 0.015, 1.24 - i * 0.09, 0.225)], 0.024, 0.017, 6)
	ball("Head", "char", Vector3(0, 1.59, 0.07), 0.14, Vector3(0.9, 1.15, 1.0))
	for x in [-0.05, 0.05]:
		ball("Head", "flame", Vector3(x, 1.62, 0.185), 0.026, Vector3(1.1, 0.7, 0.6))
	ball("Head", "glow", Vector3(0, 1.5, 0.17), 0.045, Vector3(1.0, 1.4, 0.7))
	for i in 5:
		box("Head", "bone", Vector3(-0.036 + i * 0.018, 1.535, 0.205), Vector3(0.012, 0.024, 0.01))
	for p in [[Vector3(0, 1.7, 0.05), 0.3, 0.085], [Vector3(-0.07, 1.66, 0.02), 0.2, 0.06], [Vector3(0.08, 1.66, 0.03), 0.22, 0.06]]:
		cone("Head", "glow", p[0], p[0] + Vector3(p[0].x * 0.4, p[1], -0.09), p[2], 0.004, 8)
		cone("Head", "flame", p[0] + Vector3(0, 0, 0.02), p[0] + Vector3(p[0].x * 0.3, p[1] * 0.68, -0.03), p[2] * 0.72, 0.003, 8)
	limbs("char", "char", 0.06, 0.07, "glow", 0.32)
	for s in ["R", "L"]:
		var x := -1.0 if s == "R" else 1.0
		for i in 3:
			cone("Arm" + s, "glow", piv["Arm" + s] + Vector3(0, 0.03, -0.03 * i), piv["Arm" + s] + Vector3(x * 0.07, 0.24 - 0.05 * i, -0.05 * i), 0.045, 0.003, 7)
		for i in 3:
			ball("Fore" + s, "glow", piv["Fore" + s] + Vector3(x * 0.035, -0.07 - 0.08 * i, 0.03), 0.025, Vector3(0.7, 1.6, 0.8))
		var q := hand_at(s, 0.32)
		for i in 4:
			tube("Fore" + s, "char", [q, q + Vector3((i - 1.5) * 0.045, -0.09, 0.05), q + Vector3((i - 1.5) * 0.055, -0.19, 0.13)], 0.024, 0.004, 5)


## 계약 서기: 깃펜과 끝없는 계약서. 재촉해서 동료를 빠르게 한다
func clerk() -> void:
	rig(0.98, 1.5, 0.19, 1.62, 0.5, 0.3, 0.05)
	lathe("Body", "black", [[0.34, 0.04], [0.26, 0.5], [0.17, 1.0], [0.21, 1.32], [0.17, 1.52], [0.06, 1.63]], Vector3.ZERO, 0.85, 20, 0.05)
	lathe("Body", "patch", [[0.235, 1.38], [0.2, 1.5], [0.1, 1.6]], Vector3(0, 0, 0.01), 0.88, 16, 0.03)
	for i in 6:                                # 목에서 발끝까지 늘어진 계약서
		box("Body", "paper", Vector3(0.02 * sin(i * 1.3), 1.34 - i * 0.19, 0.2 + 0.018 * i + 0.012 * sin(i * 2.0)), Vector3(0.2, 0.196, 0.012), Vector3(-0.1 + 0.1 * sin(i * 2.0), 0, 0))
		for k in 3:
			box("Body", "void", Vector3(0.02 * sin(i * 1.3), 1.39 - i * 0.19 - k * 0.05, 0.212 + 0.018 * i + 0.012 * sin(i * 2.0)), Vector3(0.14 - 0.03 * (k % 2), 0.01, 0.01))
	ball("Body", "eye", Vector3(0.05, 0.42, 0.3), 0.035, Vector3(1, 1, 0.4))
	lathe("Head", "bone", [[0.05, 1.56], [0.1, 1.64], [0.13, 1.78], [0.12, 1.9], [0.05, 1.96]], Vector3(0, 0, 0.05), 1.0)
	for x in [-0.052, 0.052]:
		ball("Head", "void", Vector3(x, 1.79, 0.155), 0.036, Vector3(0.95, 1.2, 0.6))
		ball("Head", "eye", Vector3(x, 1.785, 0.175), 0.012)
	ball("Head", "void", Vector3(0, 1.66, 0.14), 0.03, Vector3(1.6, 0.4, 0.6))
	for s in [-1.0, 1.0]:                      # 뿔 대신 솟은 깃펜
		cone("Head", "black", Vector3(s * 0.08, 1.9, 0.03), Vector3(s * 0.2, 2.2, -0.08), 0.03, 0.004, 7)
	lathe("Head", "black", [[0.17, 1.84], [0.155, 1.88], [0.145, 1.98], [0.0, 1.99]], Vector3(0, 0, 0.045), 1.0)
	limbs("black", "black", 0.042, 0.055, "bone", 0.32)
	var q := hand_at("R", 0.32)
	cone("ForeR", "bone", q - Vector3(0, 0, 0.1), q + Vector3(0, 0, 0.34), 0.014, 0.003, 6)
	for i in 7:
		box("ForeR", "patch", q + Vector3(0, 0.02 + 0.01 * i, -0.08 - i * 0.055), Vector3(0.012, 0.1 + 0.035 * minf(i, 6 - i), 0.07), Vector3(0.5, 0, 0))
	q = hand_at("L", 0.32)
	box("ForeL", "leather", q + Vector3(0, -0.02, 0.1), Vector3(0.3, 0.05, 0.36))
	box("ForeL", "paper", q + Vector3(0, 0.02, 0.1), Vector3(0.27, 0.035, 0.33))
