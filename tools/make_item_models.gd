extends SceneTree
## 둘째 묶음 장비의 모형을 만들어 models/items/<이름>.glb 로 저장한다 (Blender 없이 Godot 만으로).
## godot --headless --path . -s res://tools/make_item_models.gd [-- 이름...]     그다음 --import, tools/make_item_icons.gd 로 그림을 찍는다
## 크기는 약 1, 위쪽이 +Y, 보는 쪽이 +Z.

const TAU16 := TAU / 16.0
var root3: Node3D
var mats := {}


func mat(name: String, c: Color, rough := 0.7, metal := 0.0, glow := 0.0) -> StandardMaterial3D:
	if not mats.has(name):
		var m := StandardMaterial3D.new()
		m.resource_name = "I2_" + name
		m.albedo_color = c
		m.roughness = rough
		m.metallic = metal
		m.cull_mode = BaseMaterial3D.CULL_DISABLED
		if glow > 0.0:
			m.emission_enabled = true
			m.emission = c
			m.emission_energy_multiplier = glow
		if c.a < 1.0:
			m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		mats[name] = m
	return mats[name]


func M(k: String) -> StandardMaterial3D:
	match k:
		"steel": return mat(k, Color(0.62, 0.63, 0.66), 0.35, 0.6)
		"iron": return mat(k, Color(0.3, 0.3, 0.33), 0.5, 0.6)
		"rust": return mat(k, Color(0.5, 0.28, 0.17), 0.85, 0.2)
		"brass": return mat(k, Color(0.78, 0.58, 0.28), 0.35, 0.6)
		"gold": return mat(k, Color(1.0, 0.76, 0.25), 0.25, 0.6)
		"wood": return mat(k, Color(0.47, 0.33, 0.21), 0.85)
		"dark": return mat(k, Color(0.12, 0.1, 0.1), 0.8)
		"bone": return mat(k, Color(0.85, 0.78, 0.64), 0.6)
		"linen": return mat(k, Color(0.7, 0.65, 0.56), 0.95)
		"blood": return mat(k, Color(0.55, 0.05, 0.05), 0.25)
		"red": return mat(k, Color(0.72, 0.1, 0.1), 0.6)
		"skin": return mat(k, Color(0.72, 0.5, 0.46), 0.6)
		"moss": return mat(k, Color(0.36, 0.5, 0.2), 0.95)
		"bread": return mat(k, Color(0.68, 0.46, 0.25), 0.9)
		"ice": return mat(k, Color(0.62, 0.85, 1.0), 0.1, 0.0, 0.25)
		"snow": return mat(k, Color(0.92, 0.95, 1.0), 0.8)
		"glass": return mat(k, Color(0.7, 0.85, 0.9, 0.35), 0.05)
		"fire": return mat(k, Color(0.95, 0.33, 0.05), 0.9, 0.0, 0.45)
		"flame": return mat(k, Color(1.0, 0.72, 0.2), 0.9, 0.0, 0.5)
		"spark": return mat(k, Color(0.55, 0.68, 1.0), 0.6, 0.0, 0.6)
		"stone": return mat(k, Color(0.45, 0.43, 0.42), 0.95)
		"dirt": return mat(k, Color(0.27, 0.19, 0.13), 1.0)
		"veil": return mat(k, Color(0.16, 0.14, 0.18), 0.95)
		"ash": return mat(k, Color(0.5, 0.48, 0.47), 0.95)
	return mat("white", Color.WHITE)


func add(mesh: Mesh, m: String, p := Vector3.ZERO, r := Vector3.ZERO, s := Vector3.ONE) -> void:
	var n := MeshInstance3D.new()
	var am := ArrayMesh.new()                  # glTF 로 나가도록 삼각형으로 굳힌다
	am.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, mesh.surface_get_arrays(0))
	am.surface_set_material(0, M(m))
	n.mesh = am
	n.position = p
	n.rotation = r
	n.scale = s
	root3.add_child(n)
	n.owner = root3


func ball(m: String, p: Vector3, r: float, s := Vector3.ONE) -> void:
	var q := SphereMesh.new()
	q.radius = r
	q.height = r * 2.0
	q.radial_segments = 20
	q.rings = 10
	add(q, m, p, Vector3.ZERO, s)


func box(m: String, p: Vector3, size: Vector3, r := Vector3.ZERO) -> void:
	var q := BoxMesh.new()
	q.size = size
	add(q, m, p, r)


func cone(m: String, a: Vector3, b: Vector3, ra: float, rb: float, seg := 14) -> void:      # a 에서 b 로 뻗는 원기둥
	var q := CylinderMesh.new()
	q.bottom_radius = ra
	q.top_radius = rb
	q.height = a.distance_to(b)
	q.radial_segments = seg
	q.rings = 1
	var d := (b - a).normalized()
	var rot := Basis(Quaternion(Vector3.UP, d)) if d.dot(Vector3.UP) > -0.999 else Basis(Vector3.RIGHT, PI)
	add(q, m, (a + b) * 0.5, rot.get_euler())


func tube(m: String, pts: Array, r: float, r2 := -1.0) -> void:
	for i in pts.size() - 1:
		var k0 := float(i) / (pts.size() - 1)
		var k1 := float(i + 1) / (pts.size() - 1)
		var e := r if r2 < 0.0 else r2
		cone(m, pts[i], pts[i + 1], lerpf(r, e, k0), lerpf(r, e, k1), 9)
		if i > 0:
			ball(m, pts[i], lerpf(r, e, k0))


func ring(m: String, p: Vector3, r: float, w: float, rot := Vector3.ZERO, s := Vector3.ONE) -> void:
	var q := TorusMesh.new()
	q.inner_radius = r - w
	q.outer_radius = r + w
	q.rings = 28
	q.ring_segments = 10
	add(q, m, p, rot, s)


func lathe(m: String, prof: Array, p := Vector3.ZERO, seg := 24) -> void:      # [반지름, 높이] 를 돌린다
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in prof.size() - 1:
		for k in seg:
			var a := TAU * k / seg
			var b := TAU * (k + 1) / seg
			var v := []
			for q in [[i, a], [i, b], [i + 1, b], [i + 1, a]]:
				v.append(Vector3(cos(q[1]) * prof[q[0]][0], prof[q[0]][1], sin(q[1]) * prof[q[0]][0]))
			for t in [0, 1, 2, 0, 2, 3]:
				st.add_vertex(v[t])
	st.index()
	st.generate_normals()
	add(st.commit(), m, p)


func bottle(liquid: String, h := 0.55, w := 0.3) -> void:
	lathe("glass", [[0.0, -0.45], [w, -0.45], [w + 0.02, -0.4], [w, -0.45 + h], [0.11, 0.3], [0.1, 0.45], [0.13, 0.47]])
	lathe(liquid, [[0.0, -0.42], [w - 0.03, -0.42], [w - 0.03, -0.5 + h], [0.0, -0.5 + h]])
	cone("wood", Vector3(0, 0.4, 0), Vector3(0, 0.56, 0), 0.085, 0.1)


func flame(p: Vector3, k := 1.0) -> void:
	lathe("fire", [[0.0, -0.05 * k], [0.13 * k, 0.05 * k], [0.12 * k, 0.17 * k], [0.05 * k, 0.32 * k], [0.0, 0.46 * k]], p)
	lathe("flame", [[0.0, -0.02 * k], [0.15 * k, 0.03 * k], [0.09 * k, 0.12 * k], [0.0, 0.25 * k]], p + Vector3(0, -0.01, 0.04 * k))


func bolt(p: Vector3, k := 1.0) -> void:
	tube("spark", [p + Vector3(0.1, 0.42, 0) * k, p + Vector3(-0.08, 0.12, 0) * k, p + Vector3(0.07, 0.08, 0) * k, p + Vector3(-0.1, -0.32, 0) * k], 0.045 * k, 0.012 * k)


func skull(p: Vector3, k := 1.0) -> void:
	ball("bone", p, 0.3 * k, Vector3(0.92, 1.0, 1.08))
	box("bone", p + Vector3(0, -0.27, 0.1) * k, Vector3(0.3, 0.2, 0.3) * k)
	for s in [-1.0, 1.0]:
		ball("dark", p + Vector3(s * 0.12, -0.03, 0.27) * k, 0.082 * k)
	cone("dark", p + Vector3(0, -0.17, 0.31) * k, p + Vector3(0, -0.07, 0.33) * k, 0.045 * k, 0.005 * k, 4)
	for i in 5:
		box("dark", p + Vector3(-0.1 + 0.05 * i, -0.31, 0.255) * k, Vector3(0.012, 0.1, 0.01) * k)


func build(id: String) -> void:
	match id:
		"duke_sword":
			box("steel", Vector3(0, 0.3, 0), Vector3(0.17, 1.0, 0.035))
			cone("steel", Vector3(0, 0.79, 0), Vector3(0, 1.0, 0), 0.085, 0.002, 4)
			box("blood", Vector3(0, 0.34, 0), Vector3(0.05, 0.92, 0.045))
			for s in [-1.0, 1.0]:
				tube("gold", [Vector3(0, -0.2, 0), Vector3(s * 0.2, -0.18, 0), Vector3(s * 0.33, -0.08, 0), Vector3(s * 0.36, 0.06, 0)], 0.045, 0.012)
				for i in 3:
					cone("steel", Vector3(s * 0.07, 0.05 + i * 0.22, 0), Vector3(s * 0.17, 0.12 + i * 0.22, 0), 0.04, 0.003, 4)
			ball("blood", Vector3(0, -0.2, 0.04), 0.075)
			cone("dark", Vector3(0, -0.24, 0), Vector3(0, -0.56, 0), 0.038, 0.044)
			ball("gold", Vector3(0, -0.61, 0), 0.075)
		"plague_beak":
			ball("dark", Vector3(0, 0.15, -0.05), 0.36, Vector3(0.95, 1.1, 0.95))
			tube("linen", [Vector3(0, 0.12, 0.2), Vector3(0, 0.05, 0.5), Vector3(0, -0.12, 0.78), Vector3(0, -0.34, 0.95)], 0.2, 0.012)
			for s in [-1.0, 1.0]:
				ring("brass", Vector3(s * 0.17, 0.27, 0.24), 0.095, 0.026, Vector3(PI / 2 - 0.15, 0, -s * 0.5))
				ball("spark" if s > 9 else "moss", Vector3(s * 0.17, 0.27, 0.235), 0.085, Vector3(1, 1, 0.5))
				for i in 4:
					ball("brass", Vector3(s * (0.19 - i * 0.025), 0.06 - i * 0.03, 0.27 + i * 0.13), 0.02)
			lathe("dark", [[0.62, 0.42], [0.6, 0.45], [0.3, 0.47], [0.28, 0.78], [0.0, 0.8]], Vector3(0, 0, -0.05))
			ring("red", Vector3(0, 0.5, -0.05), 0.3, 0.03)
		"burning_heart":
			ball("blood", Vector3(-0.15, 0.08, 0), 0.3, Vector3(1, 1.1, 0.8))
			ball("blood", Vector3(0.17, 0.05, 0), 0.27, Vector3(1, 1.1, 0.8))
			lathe("blood", [[0.02, -0.55], [0.2, -0.36], [0.38, -0.1], [0.4, 0.02]])
			tube("red", [Vector3(-0.08, 0.3, 0), Vector3(-0.1, 0.5, 0), Vector3(0.02, 0.62, 0)], 0.075, 0.06)
			tube("red", [Vector3(0.12, 0.28, 0), Vector3(0.2, 0.46, 0)], 0.06, 0.05)
			for q in [[Vector3(-0.1, -0.1, 0.3), Vector3(0.1, 0.12, 0.3)], [Vector3(0.1, 0.12, 0.29), Vector3(0.02, -0.3, 0.25)], [Vector3(-0.3, 0.12, 0.22), Vector3(-0.1, -0.1, 0.3)]]:
				tube("flame", q, 0.022, 0.012)
			flame(Vector3(-0.1, 0.36, 0), 1.3)
			flame(Vector3(0.22, 0.3, 0.02), 0.95)
			flame(Vector3(-0.32, 0.2, 0), 0.8)
		"winter_crown":
			ring("steel", Vector3(0, -0.2, 0), 0.44, 0.045)
			ring("snow", Vector3(0, -0.12, 0), 0.44, 0.035)
			for i in 10:
				var a := TAU * i / 10.0
				var h := 0.75 if i % 2 == 0 else 0.42
				var d := Vector3(cos(a), 0, sin(a))
				cone("ice", d * 0.44 + Vector3(0, -0.18, 0), d * 0.55 + Vector3(0, h - 0.18, 0), 0.085, 0.003, 5)
				cone("snow", d * 0.45 + Vector3(0, -0.18, 0), d.rotated(Vector3.UP, 0.2) * 0.56 + Vector3(0, h * 0.45 - 0.18, 0), 0.045, 0.002, 5)
			ball("spark", Vector3(0, -0.14, 0.47), 0.085)
		"sky_spear":
			cone("dark", Vector3(-0.55, -0.75, 0), Vector3(0.25, 0.35, 0), 0.032, 0.036)
			var d := Vector3(0.8, 1.1, 0).normalized()
			var o := Vector3(0.25, 0.35, 0)
			cone("steel", o, o + d * 0.18, 0.05, 0.13, 4)
			cone("steel", o + d * 0.18, o + d * 0.72, 0.13, 0.002, 4)
			ring("gold", o, 0.06, 0.03, Vector3(0, 0, -0.63))
			for s in [-1.0, 1.0]:
				var n := d.rotated(Vector3.BACK, s * PI / 2)
				tube("spark", [o + n * 0.05, o + n * 0.22 + d * 0.12, o + n * 0.14 + d * 0.24, o + n * 0.3 + d * 0.42], 0.035, 0.006)
				tube("spark", [o - d * 0.3 + n * 0.04, o - d * 0.42 + n * 0.14, o - d * 0.5 + n * 0.06, o - d * 0.68 + n * 0.13], 0.022, 0.005)
		"guillotine":
			var st := SurfaceTool.new()               # 비스듬한 날
			st.begin(Mesh.PRIMITIVE_TRIANGLES)
			var f := [Vector3(-0.42, 0.42, 0.03), Vector3(0.42, 0.42, 0.03), Vector3(0.42, -0.1, 0.03), Vector3(-0.42, -0.5, 0.03)]
			for t in [0, 1, 2, 0, 2, 3]:
				st.add_vertex(f[t])
			for t in [0, 2, 1, 0, 3, 2]:
				st.add_vertex(f[t] * Vector3(1, 1, -1))
			for i in 4:
				var a: Vector3 = f[i]
				var b: Vector3 = f[(i + 1) % 4]
				for v in [a, a * Vector3(1, 1, -1), b, b, a * Vector3(1, 1, -1), b * Vector3(1, 1, -1)]:
					st.add_vertex(v)
			st.generate_normals()
			add(st.commit(), "steel")
			tube("blood", [Vector3(-0.41, -0.48, 0.012), Vector3(0.41, -0.09, 0.012)], 0.035)
			for i in 4:
				cone("blood", Vector3(-0.32 + i * 0.17, -0.42 + i * 0.08, 0.03), Vector3(-0.32 + i * 0.17, -0.58 + i * 0.09, 0.03), 0.026, 0.012)
			box("wood", Vector3(0, 0.5, 0), Vector3(1.0, 0.2, 0.15))
			for x in [-0.3, 0.3]:
				ball("iron", Vector3(x, 0.5, 0.08), 0.045)
			tube("linen", [Vector3(-0.1, 0.58, 0), Vector3(-0.07, 0.74, 0), Vector3(0.07, 0.74, 0), Vector3(0.1, 0.58, 0)], 0.028)
		"last_bastion":
			for i in 5:
				box("iron" if i % 2 else "steel", Vector3(-0.36 + i * 0.18, 0.0 - 0.03 * absi(i - 2), -0.03 * absi(i - 2)), Vector3(0.175, 1.15, 0.07), Vector3(0, (i - 2) * 0.12, 0))
				if i % 2 == 0:                    # 성벽의 총안
					box("steel", Vector3(-0.36 + i * 0.18, 0.64 - 0.03 * absi(i - 2), -0.03 * absi(i - 2)), Vector3(0.175, 0.16, 0.07), Vector3(0, (i - 2) * 0.12, 0))
			for y in [-0.36, 0.36]:
				box("gold", Vector3(0, y, 0.045), Vector3(0.9, 0.07, 0.04))
			lathe("gold", [[0.0, 0.0], [0.17, 0.0], [0.13, 0.06], [0.0, 0.09]], Vector3.ZERO)
			box("gold", Vector3(0, 0, 0.06), Vector3(0.1, 0.5, 0.05))
			box("gold", Vector3(0, 0.06, 0.06), Vector3(0.36, 0.1, 0.05))
			ball("spark", Vector3(0, 0.06, 0.1), 0.06)
		"night_veil":
			for i in 13:
				var a := -2.5 + i * 0.42
				var w := 0.055 * sin(i * 2.1)
				tube("veil" if i % 2 else "dark", [Vector3(cos(a) * 0.12, 0.6, sin(a) * 0.1), Vector3(cos(a) * 0.3, 0.38, sin(a) * 0.22), Vector3(cos(a) * (0.34 + w), 0.0, sin(a) * 0.27), Vector3(cos(a) * (0.5 + w), -0.62 + 0.05 * (i % 3), sin(a) * 0.38)], 0.09, 0.1)
			ball("dark", Vector3(0, 0.55, -0.02), 0.2, Vector3(1.1, 1.05, 0.95))
			for i in 9:
				var a := 0.1 + i * 0.37
				ball("snow", Vector3(cos(a) * (0.42 + 0.03 * (i % 3)), -0.05 - 0.1 * (i % 5), sin(a) * 0.36 + 0.03), 0.022)
			ring("steel", Vector3(0, 0.4, 0.27), 0.06, 0.02, Vector3(PI / 2, 0, 0))
			ball("spark", Vector3(0, 0.4, 0.28), 0.045)
		"grand_clock":
			box("wood", Vector3(0, -0.1, 0), Vector3(0.52, 1.1, 0.28))
			box("dark", Vector3(0, -0.24, 0.13), Vector3(0.32, 0.6, 0.05))
			box("wood", Vector3(0, -0.68, 0), Vector3(0.64, 0.12, 0.36))
			box("wood", Vector3(0, 0.47, 0), Vector3(0.64, 0.08, 0.36))
			cone("wood", Vector3(0, 0.5, 0), Vector3(0, 0.76, 0), 0.32, 0.02, 4)
			cone("linen", Vector3(0, 0.24, 0.13), Vector3(0, 0.24, 0.17), 0.2, 0.2, 24)
			ring("gold", Vector3(0, 0.24, 0.17), 0.21, 0.025, Vector3(PI / 2, 0, 0))
			for i in 12:
				var a := TAU * i / 12.0
				box("dark", Vector3(cos(a) * 0.16, 0.24 + sin(a) * 0.16, 0.175), Vector3(0.035, 0.012, 0.01), Vector3(0, 0, a))
			box("red", Vector3(0.03, 0.29, 0.182), Vector3(0.02, 0.15, 0.012), Vector3(0, 0, -0.5))
			box("red", Vector3(-0.04, 0.255, 0.182), Vector3(0.1, 0.02, 0.012), Vector3(0, 0, -0.3))
			tube("gold", [Vector3(0, -0.02, 0.17), Vector3(0.07, -0.4, 0.17)], 0.014)
			cone("gold", Vector3(0.07, -0.42, 0.155), Vector3(0.07, -0.42, 0.195), 0.09, 0.09, 18)
		"saint_grail":
			lathe("gold", [[0.0, -0.62], [0.32, -0.6], [0.3, -0.54], [0.08, -0.46], [0.055, -0.28], [0.1, -0.22], [0.055, -0.16], [0.12, -0.06], [0.36, 0.1], [0.43, 0.36], [0.44, 0.5], [0.41, 0.5], [0.39, 0.34], [0.0, 0.32]])
			lathe("ice", [[0.0, 0.43], [0.41, 0.42]])
			ring("snow", Vector3(0, 0.5, 0), 0.43, 0.022)
			for i in 6:
				var a := TAU * i / 6.0
				ball("spark" if i % 2 else "blood", Vector3(cos(a) * 0.41, 0.24, sin(a) * 0.41), 0.045)
			for q in [[Vector3(0.34, 0.5, 0.3), 0.07], [Vector3(0.4, 0.2, 0.27), 0.055]]:      # 넘쳐 흐르는 눈물
				ball("ice", q[0], q[1])
				cone("ice", q[0], q[0] + Vector3(0, q[1] * 2.4, 0), q[1] * 0.85, 0.002)
		"grave_scepter":
			cone("dark", Vector3(-0.3, -0.8, 0), Vector3(0.1, 0.2, 0), 0.036, 0.045)
			for k in [0.15, 0.5, 0.85]:
				ring("gold", Vector3(-0.3, -0.8, 0).lerp(Vector3(0.1, 0.2, 0), k), 0.045, 0.02, Vector3(0, 0, -0.38))
			ball("bone", Vector3(0.18, 0.43, 0), 0.2, Vector3(0.95, 1.05, 1.05))
			box("bone", Vector3(0.14, 0.25, 0.08), Vector3(0.2, 0.12, 0.18), Vector3(0, 0, -0.2))
			for x in [0.1, 0.25]:
				ball("dark", Vector3(x, 0.42, 0.175), 0.055)
				ball("moss", Vector3(x, 0.42, 0.21), 0.026)
			ring("gold", Vector3(0.21, 0.56, 0), 0.165, 0.025, Vector3(0, 0, -0.2))
			for i in 7:
				var a := TAU * i / 7.0
				var c := Vector3(0.21 + cos(a) * 0.165, 0.57 - cos(a) * 0.03, sin(a) * 0.165)
				cone("gold", c, c + Vector3(cos(a) * 0.05 + 0.03, 0.2, sin(a) * 0.05), 0.035, 0.003, 5)
		"devil_contract":
			for i in 7:
				box("linen", Vector3(0, 0.45 - i * 0.145, 0.03 * sin(i * 1.1)), Vector3(0.72 - 0.02 * (i % 2), 0.15, 0.02), Vector3(0.2 * cos(i * 1.1), 0, 0))
				for k in 2:
					if i < 5:
						box("blood", Vector3(-0.04 * k, 0.485 - i * 0.145 - k * 0.06, 0.03 * sin(i * 1.1) + 0.016), Vector3(0.5 - 0.1 * ((i + k) % 3), 0.018, 0.012), Vector3(0.2 * cos(i * 1.1), 0, 0))
			for y in [0.56, -0.54]:
				cone("wood", Vector3(-0.44, y, 0), Vector3(0.44, y, 0), 0.055, 0.055)
				for s in [-1.0, 1.0]:
					ball("gold", Vector3(s * 0.47, y, 0), 0.07)
			cone("red", Vector3(0.18, -0.34, 0.0), Vector3(0.18, -0.34, 0.07), 0.13, 0.12, 14)
			for s in [-1.0, 1.0]:                     # 인장 위의 뿔
				cone("dark", Vector3(0.18 + s * 0.035, -0.34, 0.07), Vector3(0.18 + s * 0.085, -0.25, 0.085), 0.024, 0.003, 5)
			ball("dark", Vector3(0.18, -0.36, 0.07), 0.05, Vector3(1, 1.1, 0.4))
		"giant_axe":
			cone("wood", Vector3(-0.42, -0.85, 0), Vector3(0.16, 0.56, 0), 0.045, 0.05)
			var up := Vector3(0.58, 1.41, 0).normalized()
			var rt := Vector3(up.y, -up.x, 0)
			var o := Vector3(0.05, 0.3, 0)
			for s in [-1.0, 1.0]:
				for i in 9:                           # 부채꼴로 벌어진 날
					var a := (i - 4) * 0.19
					var d: Vector3 = (rt * s).rotated(Vector3.BACK, a)
					cone("steel", o + d * 0.06, o + d * 0.5, 0.045, 0.075, 4)
					cone("ice", o + d * 0.49, o + d * 0.56, 0.075, 0.03, 4)
				tube("spark", [o + rt * s * 0.12 + Vector3(0, 0, 0.07), o + rt * s * 0.22 + up * 0.08 + Vector3(0, 0, 0.07), o + rt * s * 0.28 - up * 0.04 + Vector3(0, 0, 0.07), o + rt * s * 0.4 + up * 0.03 + Vector3(0, 0, 0.07)], 0.018, 0.006)
			ball("gold", o, 0.11)
			cone("iron", o + up * 0.24, o + up * 0.5, 0.055, 0.003, 6)
		"moon_sickle":
			var blade := func(k: float, w: float) -> Vector3:      # 초승달 날: 안쪽 호와 바깥쪽 호
				var a := lerpf(-0.5, 2.7, k)
				var r := 0.5 + w * 0.17 * sin(k * PI)
				return Vector3(cos(a) * r + 0.02, sin(a) * r + 0.12, 0)
			for i in 16:
				var k := i / 16.0
				var c: Vector3 = (blade.call(k, 0.5) + blade.call(k + 1.0 / 16.0, 0.5)) * 0.5
				var d: Vector3 = blade.call(k + 1.0 / 16.0, 0.5) - blade.call(k, 0.5)
				box("steel", c, Vector3(d.length() * 1.25, 0.03 + 0.16 * sin((k + 0.03) * PI), 0.035), Vector3(0, 0, atan2(d.y, d.x)))
			tube("dark", [Vector3(0.46, -0.1, 0), Vector3(0.4, -0.35, 0), Vector3(0.42, -0.68, 0)], 0.05, 0.06)
			ring("brass", Vector3(0.455, -0.13, 0), 0.055, 0.022)
			ball("bone", Vector3(0.42, -0.72, 0), 0.075)
		"mill_blade":
			box("wood", Vector3(0, 0.05, 0), Vector3(0.08, 1.35, 0.07), Vector3(0, 0, -0.5))
			for i in 6:
				var c := Vector3(0.0, -0.32 + i * 0.19, 0)
				box("wood", c.rotated(Vector3.BACK, -0.5) + Vector3(0, 0.05, 0.02), Vector3(0.52 - 0.02 * i, 0.035, 0.035), Vector3(0, 0, -0.5))
			for i in 5:
				if i == 2:
					continue
				for x in [-0.14, 0.14]:
					var c := Vector3(x, -0.225 + i * 0.19, -0.01)
					box("linen", c.rotated(Vector3.BACK, -0.5) + Vector3(0, 0.05, 0), Vector3(0.22, 0.17 if x < 0.0 else 0.13, 0.012), Vector3(0.1, 0.1, -0.5 + x * 0.4))
			cone("iron", Vector3(-0.32, -0.53, -0.09), Vector3(-0.32, -0.53, 0.12), 0.1, 0.1)
		"bone_top":
			lathe("bone", [[0.0, -0.6], [0.05, -0.5], [0.22, -0.25], [0.44, 0.02], [0.46, 0.12], [0.36, 0.2], [0.1, 0.24], [0.07, 0.32], [0.06, 0.5], [0.0, 0.52]])
			for q in [[0.462, 0.08], [0.345, -0.11], [0.235, -0.24]]:
				ring("blood", Vector3(0, q[1], 0), q[0], 0.018)
			cone("iron", Vector3(0, -0.5, 0), Vector3(0, -0.72, 0), 0.05, 0.004)
			for i in 6:
				ball("dark", Vector3(cos(i * TAU / 6) * 0.3, 0.21, sin(i * TAU / 6) * 0.3), 0.035, Vector3(1, 0.4, 1))
		"feather_fan":
			for i in 9:
				var a := (i - 4) * 0.26
				var d := Vector3(sin(a), cos(a), 0)
				var o := Vector3(0, -0.45, 0.012 * (i - 4))
				cone("bone", o, o + d * 0.98, 0.014, 0.004, 5)
				for k in 5:
					var w := [0.13, 0.17, 0.18, 0.15, 0.08][k] as float
					box("dark" if k != 1 else "veil", o + d * (0.42 + k * 0.125), Vector3(w, 0.14, 0.01), Vector3(0, 0.12, -a))
			cone("red", Vector3(0, -0.45, -0.08), Vector3(0, -0.45, 0.08), 0.06, 0.06)
			tube("red", [Vector3(0, -0.47, 0.06), Vector3(0.05, -0.6, 0.08), Vector3(0.02, -0.76, 0.06)], 0.022, 0.035)
		"fire_whip":
			cone("dark", Vector3(-0.35, -0.6, 0), Vector3(-0.18, -0.2, 0), 0.06, 0.05)
			ring("brass", Vector3(-0.17, -0.18, 0), 0.055, 0.022, Vector3(0, 0, -0.4))
			var pts := []
			for i in 22:
				var k := i / 21.0
				var a := -2.0 + k * 7.6
				pts.append(Vector3(cos(a) * (0.48 - k * 0.3) + 0.06, sin(a) * (0.48 - k * 0.3) + 0.24, k * 0.14))
			pts.insert(0, Vector3(-0.18, -0.2, 0))
			tube("rust", pts, 0.042, 0.014)
			for i in range(2, 22, 2):
				flame(pts[i], 0.42)
		"saw_wheel":
			lathe("steel", [[0.09, -0.02], [0.47, -0.016], [0.47, 0.016], [0.09, 0.02]], Vector3.ZERO, 32)
			for i in 18:
				var a := TAU * i / 18.0
				var d := Vector3(cos(a), 0, sin(a))
				cone("steel", d * 0.44, d.rotated(Vector3.UP, -0.13) * 0.66, 0.075, 0.004, 4)
			for i in 6:
				var a := TAU * i / 6.0
				ball("dark", Vector3(cos(a) * 0.28, 0.0, sin(a) * 0.28), 0.055, Vector3(1, 0.5, 1))
			ring("rust", Vector3(0, 0.0, 0), 0.12, 0.035)
			for i in 5:
				ball("blood", Vector3(cos(i * 0.32) * 0.5, 0.012, sin(i * 0.32) * 0.5), 0.075, Vector3(1.2, 0.18, 1))
		"grave_shovel":
			cone("wood", Vector3(-0.35, -0.45, 0), Vector3(0.24, 0.38, 0), 0.04, 0.036)
			tube("wood", [Vector3(-0.35, -0.45, 0), Vector3(-0.5, -0.5, 0)], 0.036)
			tube("wood", [Vector3(-0.35, -0.45, 0), Vector3(-0.3, -0.6, 0)], 0.036)
			cone("rust", Vector3(-0.53, -0.5, 0), Vector3(-0.29, -0.67, 0), 0.036, 0.036)
			for i in 6:
				var k := i / 5.0
				var w: float = [0.34, 0.38, 0.38, 0.34, 0.25, 0.1][i]
				box("iron", Vector3(0.24 + k * 0.29, 0.38 + k * 0.41, -0.03 * sin(k * PI)), Vector3(w, 0.12, 0.03), Vector3(0, 0, -0.615))
			ball("dirt", Vector3(0.4, 0.6, 0.05), 0.15, Vector3(1.1, 0.9, 0.45))
			ball("dirt", Vector3(0.48, 0.5, 0.04), 0.09, Vector3(1.1, 0.9, 0.5))
		"spiked_flail":
			cone("wood", Vector3(-0.5, -0.65, 0), Vector3(-0.22, 0.3, 0), 0.05, 0.045)
			ring("iron", Vector3(-0.22, 0.3, 0), 0.05, 0.025)
			var ch := [Vector3(-0.21, 0.38, 0), Vector3(-0.1, 0.5, 0), Vector3(0.05, 0.52, 0), Vector3(0.18, 0.44, 0), Vector3(0.25, 0.3, 0)]
			for i in ch.size():
				ring("steel", ch[i], 0.06, 0.018, Vector3(PI / 2 if i % 2 else 0.2, 0, 0.6))
			ball("iron", Vector3(0.28, 0.0, 0), 0.23)
			for i in 20:
				var y := 1.0 - 2.0 * (i + 0.5) / 20.0
				var d := Vector3(cos(i * 2.4) * sqrt(1.0 - y * y), y, sin(i * 2.4) * sqrt(1.0 - y * y))
				cone("steel", Vector3(0.28, 0, 0) + d * 0.2, Vector3(0.28, 0, 0) + d * 0.38, 0.045, 0.003, 6)
		"bone_saw":
			box("steel", Vector3(0.1, 0, 0), Vector3(0.95, 0.24, 0.03))
			for i in 15:
				cone("steel", Vector3(-0.34 + i * 0.063, -0.11, 0), Vector3(-0.36 + i * 0.063, -0.2, 0), 0.03, 0.002, 4)
			box("blood", Vector3(0.32, -0.06, 0.004), Vector3(0.4, 0.13, 0.034))
			box("iron", Vector3(0.1, 0.13, 0), Vector3(0.95, 0.05, 0.06))
			tube("bone", [Vector3(-0.38, 0.1, 0), Vector3(-0.62, 0.12, 0), Vector3(-0.74, -0.04, 0), Vector3(-0.62, -0.18, 0), Vector3(-0.4, -0.12, 0)], 0.055)
		"leech_jar":
			bottle("blood", 0.62, 0.34)
			for i in 4:
				var a := i * 1.5 + 0.6
				var p := Vector3(cos(a) * 0.35, -0.3 + i * 0.12, sin(a) * 0.35)
				tube("dark", [p, p + Vector3(0.02, 0.1, 0.03), p + Vector3(-0.04, 0.2, 0.0)], 0.045, 0.02)
		"red_shears":
			for s in [-1.0, 1.0]:
				cone("steel", Vector3(s * 0.02, 0.02, s * 0.015), Vector3(-s * 0.16, 0.66, s * 0.015), 0.065, 0.008, 4)
				cone("blood", Vector3(-s * 0.075, 0.34, s * 0.02), Vector3(-s * 0.163, 0.665, s * 0.02), 0.045, 0.01, 4)
				tube("red", [Vector3(0, 0, s * 0.015), Vector3(s * 0.12, -0.22, 0)], 0.05)
				ring("red", Vector3(s * 0.2, -0.42, 0), 0.17, 0.045, Vector3(PI / 2, 0, 0), Vector3(1, 1, 1.25))
			ball("brass", Vector3(0, 0.02, 0.05), 0.05)
		"rat_tail":
			var pts := []
			for i in 15:
				var a := i * 0.62
				pts.append(Vector3(cos(a) * (0.42 - i * 0.02), 0.25 - i * 0.05, sin(a) * (0.42 - i * 0.02)))
			tube("skin", pts, 0.07, 0.012)
			ring("brass", pts[0], 0.09, 0.025, Vector3(0.4, 0.3, 1.2))
			for i in 3:
				ball("linen", pts[0] + Vector3(-0.05 + 0.06 * i, 0.09, 0.02), 0.06)
		"fly_jar":
			lathe("glass", [[0.0, -0.45], [0.36, -0.45], [0.38, -0.38], [0.38, 0.15], [0.3, 0.28], [0.3, 0.36]])
			lathe("linen", [[0.0, 0.42], [0.31, 0.4], [0.33, 0.33], [0.4, 0.24]])
			ring("rust", Vector3(0, 0.33, 0), 0.32, 0.02)
			lathe("moss", [[0.0, -0.43], [0.34, -0.43], [0.3, -0.33], [0.0, -0.3]])
			for i in 14:
				var a := i * 2.4
				var p := Vector3(cos(a) * (0.12 + 0.022 * (i % 8)), -0.22 + 0.034 * i, sin(a) * (0.12 + 0.022 * (i % 8)))
				ball("dark", p, 0.036, Vector3(1, 0.8, 1.4))
				box("snow", p + Vector3(0, 0.03, 0), Vector3(0.09, 0.006, 0.035), Vector3(0.3, a, 0.3))
		"moldy_bread":
			ball("bread", Vector3.ZERO, 0.5, Vector3(1.05, 0.6, 0.72))
			for i in 3:
				box("linen", Vector3(-0.24 + i * 0.24, 0.27 - 0.03 * absf(i - 1), 0.05), Vector3(0.05, 0.05, 0.42), Vector3(0, 0.4, 0))
			for i in 9:
				var a := i * 2.4
				ball("moss", Vector3(cos(a) * 0.36, 0.16 - 0.03 * (i % 4), sin(a) * 0.24 + 0.05), 0.07 + 0.014 * (i % 3), Vector3(1.2, 0.6, 1))
		"ember_coal":
			for i in 7:
				var a := i * 2.4
				var p := Vector3(cos(a) * 0.055 * i, -0.18 + 0.05 * (i % 3), sin(a) * 0.055 * i)
				var q := SphereMesh.new()
				q.radius = 0.25
				q.height = 0.42
				q.radial_segments = 6
				q.rings = 3
				add(q, "dark", p, Vector3(i, i * 1.7, i * 0.6))
				add(q, "fire", p + Vector3(0, 0.015, 0), Vector3(i + 0.5, i * 1.7, i * 0.6 + 0.4), Vector3.ONE * 0.95)
			flame(Vector3(0.02, 0.1, 0.02), 0.8)
		"torch":
			tube("wood", [Vector3(0.22, -0.75, 0), Vector3(0.0, 0.05, 0)], 0.05, 0.075)
			for i in 4:
				ring("linen", Vector3(-0.01 - i * 0.015, 0.0 + i * 0.07, 0), 0.085, 0.04, Vector3(0, 0, 0.25))
			ring("iron", Vector3(0.015, -0.06, 0), 0.09, 0.03, Vector3(0, 0, 0.25))
			flame(Vector3(-0.05, 0.27, 0), 1.35)
		"tar_flask":
			lathe("stone", [[0.0, -0.45], [0.24, -0.45], [0.38, -0.25], [0.36, 0.0], [0.14, 0.2], [0.12, 0.36], [0.17, 0.4], [0.1, 0.4]])
			for i in 5:
				var a := i * 1.3
				tube("dark", [Vector3(cos(a) * 0.14, 0.41, sin(a) * 0.14), Vector3(cos(a) * 0.17, 0.2, sin(a) * 0.17), Vector3(cos(a) * 0.37, 0.0 - 0.06 * (i % 3), sin(a) * 0.37)], 0.045, 0.06)
			ball("dark", Vector3(0, 0.4, 0), 0.13, Vector3(1, 0.5, 1))
			tube("linen", [Vector3(0, 0.4, 0), Vector3(0.06, 0.58, 0.05)], 0.035)
			flame(Vector3(0.06, 0.6, 0.05), 0.4)
		"ash_veil", "mourning_veil":
			var c := "ash" if id == "ash_veil" else "veil"
			lathe(c, [[0.0, 0.5], [0.2, 0.46], [0.3, 0.3], [0.32, 0.05], [0.4, -0.25], [0.5, -0.5]], Vector3.ZERO, 26)
			for i in 13:                           # 주름
				var a := TAU * i / 13
				tube(c, [Vector3(cos(a) * 0.3, 0.28, sin(a) * 0.3), Vector3(cos(a) * 0.34, 0.03, sin(a) * 0.34), Vector3(cos(a) * 0.52, -0.52, sin(a) * 0.52)], 0.02, 0.05)
			if id == "ash_veil":
				for i in 9:
					ball("fire", Vector3(cos(i * 0.7) * 0.53, -0.5 + 0.04 * (i % 3), sin(i * 0.7) * 0.53), 0.035)
			else:
				ring("brass", Vector3(0, 0.33, 0), 0.3, 0.025)
				ball("blood", Vector3(0, 0.33, 0.32), 0.06)
		"cinder_ring":
			ring("iron", Vector3(0, -0.12, 0), 0.36, 0.07, Vector3(PI / 2, 0, 0))
			lathe("iron", [[0.0, 0.18], [0.16, 0.2], [0.22, 0.34], [0.17, 0.34]])
			ball("fire", Vector3(0, 0.36, 0), 0.17, Vector3(1, 0.9, 1))
			for i in 4:
				var a := TAU * i / 4 + 0.4
				cone("iron", Vector3(cos(a) * 0.2, 0.28, sin(a) * 0.2), Vector3(cos(a) * 0.1, 0.52, sin(a) * 0.1), 0.035, 0.008)
		"ice_shard":
			cone("ice", Vector3(0, 0.1, 0), Vector3(0, -0.72, 0), 0.15, 0.005, 6)
			cone("ice", Vector3(0, 0.1, 0), Vector3(0, 0.2, 0), 0.15, 0.07, 6)
			cone("wood", Vector3(0, 0.14, 0), Vector3(0, 0.6, 0), 0.07, 0.09)
			ring("iron", Vector3(0, 0.17, 0), 0.085, 0.025)
			for i in 3:
				cone("ice", Vector3(0, -0.05 - i * 0.1, 0), Vector3(cos(i * 2.1) * 0.27, 0.05 - i * 0.1, sin(i * 2.1) * 0.27), 0.05, 0.004, 5)
		"frozen_tear":
			lathe("ice", [[0.0, -0.42], [0.2, -0.38], [0.31, -0.2], [0.27, 0.02], [0.13, 0.27], [0.0, 0.56]], Vector3.ZERO, 9)
			ball("snow", Vector3(0.05, -0.12, 0.16), 0.1)
			ring("steel", Vector3(0, 0.6, 0), 0.08, 0.02, Vector3(PI / 2, 0, 0))
		"winter_key":
			cone("steel", Vector3(0, 0.22, 0), Vector3(0, -0.66, 0), 0.05, 0.045)
			for i in 6:
				var a := TAU * i / 6
				tube("ice", [Vector3(0, 0.4, 0), Vector3(cos(a) * 0.3, 0.4 + sin(a) * 0.3, 0)], 0.035, 0.02)
				tube("ice", [Vector3(cos(a + 0.25) * 0.28, 0.4 + sin(a + 0.25) * 0.28, 0), Vector3(cos(a) * 0.18, 0.4 + sin(a) * 0.18, 0), Vector3(cos(a - 0.25) * 0.28, 0.4 + sin(a - 0.25) * 0.28, 0)], 0.02)
			ring("steel", Vector3(0, 0.4, 0), 0.31, 0.03, Vector3(PI / 2, 0, 0))
			for q in [[-0.6, 0.24], [-0.46, 0.17]]:
				box("steel", Vector3(q[1] * 0.5, q[0], 0), Vector3(q[1], 0.08, 0.07))
		"snow_globe":
			lathe("wood", [[0.0, -0.5], [0.4, -0.5], [0.42, -0.4], [0.32, -0.28], [0.0, -0.28]])
			ring("brass", Vector3(0, -0.29, 0), 0.31, 0.03)
			ball("glass", Vector3(0, 0.05, 0), 0.42)
			lathe("snow", [[0.33, -0.2], [0.25, -0.13], [0.0, -0.1]])
			box("dark", Vector3(0, 0.0, 0), Vector3(0.2, 0.2, 0.18))
			box("red", Vector3(0, 0.02, 0.092), Vector3(0.05, 0.08, 0.01))
			cone("snow", Vector3(0, 0.08, 0), Vector3(0, 0.27, 0), 0.19, 0.0, 4)
			for i in 12:
				ball("snow", Vector3(cos(i * 2.4) * 0.27, -0.03 + 0.03 * i, sin(i * 2.4) * 0.24), 0.02)
		"white_mask":
			ball("snow", Vector3.ZERO, 0.45, Vector3(0.8, 1.12, 0.42))
			for s in [-1.0, 1.0]:
				ball("dark", Vector3(s * 0.15, 0.09, 0.15), 0.09, Vector3(1.2, 0.6, 0.6))
				tube("ice", [Vector3(s * 0.17, 0.02, 0.185), Vector3(s * 0.18, -0.22, 0.16)], 0.02, 0.005)
			cone("snow", Vector3(0, -0.1, 0.19), Vector3(0, 0.1, 0.17), 0.06, 0.02, 6)
			ball("dark", Vector3(0, -0.24, 0.15), 0.08, Vector3(1.6, 0.35, 0.5))
			for i in 7:
				cone("ice", Vector3(-0.24 + i * 0.08, -0.4 - 0.04 * (3 - absi(i - 3)), 0.03), Vector3(-0.24 + i * 0.08, -0.55 - 0.07 * (i % 3), 0.03), 0.035, 0.002, 5)
		"tuning_fork":
			for s in [-1.0, 1.0]:
				cone("steel", Vector3(s * 0.15, -0.02, 0), Vector3(s * 0.15, 0.65, 0), 0.05, 0.05)
			tube("steel", [Vector3(-0.15, 0, 0), Vector3(-0.1, -0.12, 0), Vector3(0, -0.17, 0), Vector3(0.1, -0.12, 0), Vector3(0.15, 0, 0)], 0.05)
			cone("steel", Vector3(0, -0.17, 0), Vector3(0, -0.58, 0), 0.05, 0.04)
			ball("brass", Vector3(0, -0.6, 0), 0.075)
			bolt(Vector3(0, 0.45, 0), 0.5)
		"lightning_rod":
			lathe("stone", [[0.0, -0.6], [0.32, -0.6], [0.28, -0.46], [0.0, -0.44]])
			cone("iron", Vector3(0, -0.46, 0), Vector3(0, 0.42, 0), 0.045, 0.035)
			cone("brass", Vector3(0, 0.42, 0), Vector3(0, 0.76, 0), 0.05, 0.002)
			ball("brass", Vector3(0, 0.42, 0), 0.09)
			ball("glass", Vector3(0, 0.02, 0), 0.13)
			bolt(Vector3(0.24, 0.34, 0), 0.8)
			bolt(Vector3(-0.22, 0.2, 0.05), 0.55)
		"storm_bottle":
			lathe("glass", [[0.0, -0.45], [0.32, -0.45], [0.38, -0.3], [0.36, 0.0], [0.12, 0.24], [0.11, 0.42], [0.14, 0.44]])
			for i in 6:
				ball("ash", Vector3(cos(i * 1.1) * 0.15, 0.0 + 0.03 * (i % 2), sin(i * 1.1) * 0.12), 0.12, Vector3(1.1, 0.7, 1))
			bolt(Vector3(0.02, -0.2, 0.08), 0.6)
			cone("wood", Vector3(0, 0.36, 0), Vector3(0, 0.55, 0), 0.09, 0.11)
		"thunder_drum":
			lathe("red", [[0.36, -0.3], [0.44, -0.12], [0.44, 0.12], [0.36, 0.3]])
			for s in [-1.0, 1.0]:
				lathe("linen", [[0.0, s * 0.31], [0.35, s * 0.31], [0.37, s * 0.27]])
				ring("brass", Vector3(0, s * 0.28, 0), 0.37, 0.03)
			for i in 10:
				var a := TAU * i / 10
				tube("linen", [Vector3(cos(a) * 0.38, 0.28, sin(a) * 0.38), Vector3(cos(a + 0.3) * 0.455, 0.0, sin(a + 0.3) * 0.455), Vector3(cos(a) * 0.38, -0.28, sin(a) * 0.38)], 0.014)
			tube("wood", [Vector3(-0.35, 0.38, 0.1), Vector3(0.3, 0.42, 0.25)], 0.03)
			ball("bone", Vector3(0.3, 0.42, 0.25), 0.075)
			bolt(Vector3(0.05, 0.62, -0.05), 0.6)
		"broken_watch":
			var up := Vector3(PI / 2, 0, 0)
			cone("brass", Vector3(0, -0.08, -0.06), Vector3(0, -0.08, 0.05), 0.42, 0.42, 28)
			cone("bone", Vector3(0, -0.08, 0.05), Vector3(0, -0.08, 0.065), 0.36, 0.36, 28)
			ring("brass", Vector3(0, -0.08, 0.06), 0.39, 0.04, up)
			for i in 12:
				var a := TAU * i / 12
				box("dark", Vector3(cos(a) * 0.3, -0.08 + sin(a) * 0.3, 0.07), Vector3(0.07, 0.02, 0.01), Vector3(0, 0, a))
			tube("dark", [Vector3(0, -0.08, 0.08), Vector3(-0.12, 0.08, 0.08)], 0.018)
			tube("dark", [Vector3(0, -0.08, 0.08), Vector3(0.03, 0.17, 0.08)], 0.013)
			for q in [[Vector3(0.3, 0.12, 0.085), Vector3(0.05, -0.12, 0.085)], [Vector3(0.05, -0.12, 0.085), Vector3(-0.08, -0.36, 0.085)], [Vector3(0.05, -0.12, 0.085), Vector3(0.26, -0.25, 0.085)]]:
				tube("ice", q, 0.01)
			cone("brass", Vector3(0, 0.32, 0), Vector3(0, 0.44, 0), 0.05, 0.06)
			ring("brass", Vector3(0, 0.54, 0), 0.1, 0.02, up)
		"metronome":
			var q := CylinderMesh.new()
			q.bottom_radius = 0.42
			q.top_radius = 0.17
			q.height = 0.95
			q.radial_segments = 4
			q.rings = 1
			add(q, "wood", Vector3(0, 0, 0), Vector3(0, PI / 4, 0))
			box("brass", Vector3(0, 0.0, 0.215), Vector3(0.2, 0.7, 0.02), Vector3(-0.19, 0, 0))
			box("wood", Vector3(0, -0.5, 0), Vector3(0.72, 0.08, 0.72))
			tube("steel", [Vector3(0, -0.3, 0.31), Vector3(0.3, 0.56, 0.2)], 0.016)
			box("iron", Vector3(0.17, 0.2, 0.245), Vector3(0.14, 0.1, 0.05), Vector3(0, 0, -0.33))
		"skull_cup":
			lathe("brass", [[0.0, -0.6], [0.25, -0.6], [0.22, -0.54], [0.06, -0.48], [0.06, -0.3], [0.16, -0.24]])
			skull(Vector3(0, 0.08, 0), 1.15)
			lathe("brass", [[0.27, 0.27], [0.31, 0.3], [0.31, 0.42], [0.27, 0.42], [0.25, 0.32]])
			cone("blood", Vector3(0, 0.36, 0), Vector3(0, 0.385, 0), 0.27, 0.27, 24)
		"grave_dirt":
			lathe("dirt", [[0.55, -0.3], [0.45, -0.16], [0.26, 0.0], [0.0, 0.08]], Vector3.ZERO, 11)
			for i in 12:
				ball("dirt", Vector3(cos(i * 2.4) * (0.2 + 0.03 * i), -0.18 + 0.03 * (i % 4), sin(i * 2.4) * (0.2 + 0.025 * i)), 0.08)
			box("stone", Vector3(0, 0.2, -0.05), Vector3(0.32, 0.5, 0.09), Vector3(-0.12, 0, 0.12))
			cone("stone", Vector3(-0.028, 0.44, -0.127), Vector3(-0.04, 0.44, -0.035), 0.16, 0.16, 20)
			tube("bone", [Vector3(0.22, -0.12, 0.3), Vector3(0.44, 0.02, 0.24)], 0.035)
			ball("bone", Vector3(0.46, 0.04, 0.24), 0.055)
		"holy_water":
			bottle("ice", 0.55, 0.27)
			box("gold", Vector3(0, -0.16, 0.3), Vector3(0.055, 0.32, 0.03))
			box("gold", Vector3(0, -0.1, 0.3), Vector3(0.2, 0.055, 0.03))
			ring("gold", Vector3(0, 0.33, 0), 0.115, 0.02)
		"saint_finger":
			lathe("gold", [[0.0, -0.6], [0.28, -0.6], [0.24, -0.5], [0.12, -0.42], [0.15, -0.34]])
			tube("bone", [Vector3(0, -0.36, 0), Vector3(0, -0.02, 0.02)], 0.075, 0.06)
			ball("bone", Vector3(0, 0.0, 0.02), 0.085)
			tube("bone", [Vector3(0, 0.02, 0.02), Vector3(0.01, 0.27, 0.07)], 0.06, 0.05)
			ball("bone", Vector3(0.01, 0.29, 0.075), 0.068)
			tube("bone", [Vector3(0.01, 0.3, 0.08), Vector3(0.015, 0.5, 0.15)], 0.05, 0.022)
			ring("gold", Vector3(0, -0.13, 0.01), 0.085, 0.025)
			ring("gold", Vector3(0, 0.62, 0), 0.2, 0.018, Vector3(0.35, 0, 0))
		"iron_mask":
			lathe("iron", [[0.0, 0.5], [0.24, 0.45], [0.35, 0.25], [0.35, -0.1], [0.26, -0.42], [0.2, -0.46]])
			for s in [-1.0, 1.0]:
				box("dark", Vector3(s * 0.14, 0.12, 0.315), Vector3(0.17, 0.055, 0.06), Vector3(0, s * 0.42, 0))
				ring("rust", Vector3(s * 0.37, -0.05, 0), 0.07, 0.022, Vector3(0, 0, PI / 2))
			for i in 5:
				box("dark", Vector3(-0.12 + 0.06 * i, -0.2, 0.32 - 0.015 * absi(i - 2)), Vector3(0.022, 0.2, 0.04))
			box("rust", Vector3(0, 0.24, 0.34), Vector3(0.6, 0.05, 0.05))
			box("rust", Vector3(0, 0.02, 0.35), Vector3(0.045, 0.42, 0.05))
			for i in 6:
				ball("steel", Vector3(-0.25 + 0.1 * i, 0.24, 0.37 - 0.02 * absf(i - 2.5)), 0.022)
		"tower_door":
			for i in 5:
				box("wood", Vector3(-0.32 + i * 0.16, 0.02 * (i % 2) - (0.12 if i == 4 else 0.0), 0), Vector3(0.15, 1.0 - (0.3 if i == 4 else 0.0), 0.09))
			for y in [-0.28, 0.24]:
				box("iron", Vector3(-0.02, y, 0.05), Vector3(0.78, 0.09, 0.05))
				for i in 5:
					ball("steel", Vector3(-0.32 + i * 0.16, y, 0.085), 0.026)
			ring("brass", Vector3(0.16, -0.03, 0.09), 0.09, 0.02, Vector3(PI / 2, 0, 0))
			cone("steel", Vector3(0.05, 0.05, 0.05), Vector3(-0.2, 0.12, 0.42), 0.02, 0.02)
			cone("linen", Vector3(-0.17, 0.11, 0.38), Vector3(-0.23, 0.13, 0.47), 0.05, 0.03, 4)
		"smoke_vial":
			ball("stone", Vector3(0, -0.22, 0), 0.32)
			ring("iron", Vector3(0, -0.22, 0), 0.32, 0.025, Vector3(0, 0, 0.3))
			cone("iron", Vector3(0, 0.05, 0), Vector3(0, 0.16, 0), 0.1, 0.12)
			tube("linen", [Vector3(0, 0.15, 0), Vector3(0.06, 0.26, 0)], 0.025)
			ball("fire", Vector3(0.06, 0.27, 0), 0.04)
			for i in 6:
				ball("ash", Vector3(0.05 + sin(i * 1.4) * 0.13, 0.32 + 0.075 * i, cos(i * 1.9) * 0.1), 0.075 + 0.018 * i)
		"devil_coin":
			cone("gold", Vector3(0, 0, -0.045), Vector3(0, 0, 0.045), 0.46, 0.46, 32)
			ring("gold", Vector3(0, 0, 0.045), 0.42, 0.03, Vector3(PI / 2, 0, 0))
			ball("blood", Vector3(0, -0.06, 0.03), 0.2, Vector3(0.85, 1.05, 0.35))
			for s in [-1.0, 1.0]:
				tube("blood", [Vector3(s * 0.11, 0.08, 0.05), Vector3(s * 0.24, 0.17, 0.06), Vector3(s * 0.22, 0.32, 0.07)], 0.05, 0.008)
				ball("flame", Vector3(s * 0.075, -0.03, 0.1), 0.032, Vector3(1.4, 0.7, 0.7))
			cone("blood", Vector3(0, -0.2, 0.05), Vector3(0, -0.36, 0.06), 0.06, 0.004)
		"black_candle":
			lathe("brass", [[0.0, -0.6], [0.38, -0.6], [0.4, -0.52], [0.3, -0.52], [0.0, -0.54]])
			cone("dark", Vector3(0, -0.56, 0), Vector3(0, 0.12, 0), 0.17, 0.15, 18)
			for i in 7:
				var a := i * 0.9
				tube("dark", [Vector3(cos(a) * 0.14, 0.11, sin(a) * 0.14), Vector3(cos(a) * 0.18, -0.12 - 0.09 * (i % 4), sin(a) * 0.18)], 0.03, 0.045)
			tube("bone", [Vector3(0, 0.1, 0), Vector3(0.01, 0.22, 0)], 0.012)
			flame(Vector3(0.01, 0.22, 0), 0.85)
		"king_weight":
			lathe("gold", [[0.34, -0.22], [0.42, -0.22], [0.44, -0.14], [0.42, 0.04], [0.37, 0.04], [0.34, -0.22]], Vector3.ZERO, 32)
			for y in [-0.2, 0.03]:
				ring("gold", Vector3(0, y, 0), 0.41, 0.04)
			for i in 8:
				var a := TAU * i / 8 + PI / 8
				var big := i % 2 == 0
				var h := 0.52 if big else 0.34
				cone("gold", Vector3(cos(a) * 0.4, 0.0, sin(a) * 0.4), Vector3(cos(a) * 0.48, h, sin(a) * 0.48), 0.11, 0.015, 4)
				ball("gold", Vector3(cos(a) * 0.485, h + 0.03, sin(a) * 0.485), 0.05)
				ball("blood", Vector3(cos(a) * 0.44, -0.09, sin(a) * 0.44), 0.065 if big else 0.045)
			for i in 5:                            # 무게: 왕관에 매달린 쇠사슬과 추
				ring("iron", Vector3(0.12 * (i % 2) * 0.2, -0.27 - 0.085 * i, 0.4), 0.06, 0.018, Vector3(PI / 2, 0, 0) if i % 2 else Vector3(PI / 2, PI / 2, 0))
			lathe("iron", [[0.0, -0.98], [0.2, -0.98], [0.23, -0.9], [0.15, -0.7], [0.06, -0.66]], Vector3(0, 0, 0.4))
		_:
			push_error("모형이 없다: " + id)


const IDS := ["bone_saw", "leech_jar", "red_shears", "rat_tail", "fly_jar", "moldy_bread", "ember_coal", "torch", "tar_flask", "ash_veil", "cinder_ring",
	"ice_shard", "frozen_tear", "winter_key", "snow_globe", "white_mask", "tuning_fork", "lightning_rod", "storm_bottle", "thunder_drum", "broken_watch",
	"metronome", "skull_cup", "grave_dirt", "mourning_veil", "holy_water", "saint_finger", "iron_mask", "tower_door", "smoke_vial", "devil_coin", "black_candle", "king_weight",
	"moon_sickle", "mill_blade", "bone_top", "feather_fan", "fire_whip", "saw_wheel", "grave_shovel", "spiked_flail",
	"duke_sword", "plague_beak", "burning_heart", "winter_crown", "sky_spear", "guillotine", "last_bastion", "night_veil", "grand_clock", "saint_grail", "grave_scepter", "devil_contract", "giant_axe"]


func _initialize() -> void:
	for id in IDS:
		if not OS.get_cmdline_user_args().is_empty() and not id in OS.get_cmdline_user_args():
			continue
		root3 = Node3D.new()
		root3.name = id
		build(id)
		merge()
		var st := GLTFState.new()
		var doc := GLTFDocument.new()
		doc.append_from_scene(root3, st)
		doc.write_to_filesystem(st, "res://models/items/%s.glb" % id)
		root3.free()
	print("MODELS ", IDS.size())
	quit()


# 같은 재질끼리 한 덩어리로 묶는다 (탁자 위에서 그리는 횟수를 줄인다)
func merge() -> void:
	var by := {}
	for n in root3.get_children():
		var m: Material = n.mesh.surface_get_material(0)
		if not by.has(m):
			by[m] = SurfaceTool.new()
			by[m].begin(Mesh.PRIMITIVE_TRIANGLES)
		by[m].append_from(n.mesh, 0, n.transform)
		n.free()
	var am := ArrayMesh.new()
	for m in by:
		by[m].index()
		by[m].commit(am)
		am.surface_set_material(am.get_surface_count() - 1, m)
	var o := MeshInstance3D.new()
	o.name = "Mesh"
	o.mesh = am
	root3.add_child(o)
	o.owner = root3
