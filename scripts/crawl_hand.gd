extends RefCounted
## 기어다니는 손. 지금 괴물(models/vespers.glb)의 오른손을 손목에서 잘라 손톱으로 선 모양으로 굳힌 메시를 만든다.
## 괴물 모델을 바꾸면 이 손도 저절로 따라 바뀐다. 가볍게 줄인 것은 models/light/CrawlHand.res (tools/make_light_models.gd)
## 나오는 메시의 축: 손목이 원점, 손가락이 +Y, 손등이 -Z

const CUT := 0.17                          # 손목에서 아래팔 쪽으로 남기는 길이
const FINGERS := ["index", "middle", "ring", "pinky", "thumb"]
# 마디마다 굽힘 (음수면 손등 쪽으로 든다), 넷째 값은 옆으로 벌림
const CURL := [Vector4(-0.50, 0.85, 0.62, 0.20), Vector4(-0.62, 0.92, 0.66, 0.05), Vector4(-0.52, 0.86, 0.62, -0.12), Vector4(-0.36, 0.80, 0.55, -0.34), Vector4(-0.05, 0.40, 0.45, 0.42)]

static var made: ArrayMesh


static func mesh() -> Mesh:
	var p := "res://models/light/CrawlHand.res"
	if ResourceLoader.exists(p):
		return load(p)
	if made == null:
		made = build()
	return made


static func build() -> ArrayMesh:
	var scn: Node3D = load("res://models/vespers.glb").instantiate()
	var skel: Skeleton3D = scn.find_children("*", "Skeleton3D", true, false)[0]
	var arms: MeshInstance3D = scn.find_child("VesperHands", true, false)
	var wrist := skel.find_bone("hand_R")
	var rest := {}                             # 뼈 번호 -> 쉬는 자리
	var moved := {}                            # 뼈 번호 -> 굽힌 뒤 (뼈대 공간에서의 이동)
	var o := skel.get_bone_global_rest(wrist).origin
	moved[wrist] = Transform3D.IDENTITY
	for k in 5:
		var up: Transform3D = moved[wrist]
		for j in 3:
			var b := skel.find_bone("%s_0%d_R" % [FINGERS[k], j + 1])
			rest[b] = skel.get_bone_global_rest(b).origin
			var r := Basis(Vector3.RIGHT, CURL[k][j])
			if j == 0:
				r = Basis(Vector3.FORWARD, -CURL[k].w) * r
			up = up * Transform3D(r, rest[b] - r * rest[b])
			moved[b] = up
	var fore := (skel.get_bone_global_rest(skel.find_bone("forearm_R")).origin - o).normalized()

	var a := arms.mesh.surface_get_arrays(0)
	var v: PackedVector3Array = a[Mesh.ARRAY_VERTEX]
	var nm: PackedVector3Array = a[Mesh.ARRAY_NORMAL]
	var tg: PackedFloat32Array = a[Mesh.ARRAY_TANGENT]
	var uv: PackedVector2Array = a[Mesh.ARRAY_TEX_UV]
	var col: PackedColorArray = a[Mesh.ARRAY_COLOR]
	var bones: PackedInt32Array = a[Mesh.ARRAY_BONES]
	var weights: PackedFloat32Array = a[Mesh.ARRAY_WEIGHTS]
	var per := bones.size() / v.size()
	var bind := PackedInt32Array()             # 스킨의 번호 -> 뼈 번호
	for i in arms.skin.get_bind_count():
		var b := arms.skin.get_bind_bone(i)
		bind.append(b if b >= 0 else skel.find_bone(arms.skin.get_bind_name(i)))
	var over := PackedFloat32Array()           # 자르는 면을 넘은 거리. 0 아래가 남는 쪽
	over.resize(v.size())
	for i in v.size():
		over[i] = fore.dot(v[i] - o) - CUT if v[i].x < 0.0 else 9.0

	var turn := Basis(Vector3.RIGHT, PI)       # 손가락 -Y, 손등 +Z -> 손가락 +Y, 손등 -Z
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var to := {}                               # 옛 점 (또는 잘린 모서리) -> 새 점
	var rim := []                              # 잘린 단면의 선분들
	var idx: PackedInt32Array = a[Mesh.ARRAY_INDEX]
	var count := 0
	for t in range(0, idx.size(), 3):
		if over[idx[t]] >= 0.0 and over[idx[t + 1]] >= 0.0 and over[idx[t + 2]] >= 0.0:
			continue
		var poly := []
		var edge := []
		for e in 3:
			var i := idx[t + e]
			var j := idx[t + (e + 1) % 3]
			if over[i] < 0.0:
				poly.append([i, i])
			if (over[i] < 0.0) != (over[j] < 0.0):
				var q := [mini(i, j), maxi(i, j)]
				poly.append(q)
				edge.append(q)
		for q in poly:
			if to.has(q):
				continue
			to[q] = count
			count += 1
			var f := 0.0 if q[0] == q[1] else over[q[0]] / (over[q[0]] - over[q[1]])
			var p0 := v[q[0]].lerp(v[q[1]], f)
			var n0 := nm[q[0]].lerp(nm[q[1]], f)
			var t0 := Vector3(tg[q[0] * 4], tg[q[0] * 4 + 1], tg[q[0] * 4 + 2])
			var p := Vector3.ZERO
			var n := Vector3.ZERO
			var tn := Vector3.ZERO
			var sum := 0.0
			for w in per:
				var g := weights[q[0] * per + w]
				if g <= 0.0:
					continue
				var x: Transform3D = moved.get(bind[bones[q[0] * per + w]], Transform3D.IDENTITY)      # 손가락이 아닌 뼈는 그대로 둔다
				p += x * p0 * g
				n += x.basis * n0 * g
				tn += x.basis * t0 * g
				sum += g
			tn = (turn * tn).normalized()
			st.set_normal((turn * n).normalized())
			st.set_tangent(Plane(tn, tg[q[0] * 4 + 3]))
			st.set_uv(uv[q[0]].lerp(uv[q[1]], f))
			st.set_color(col[q[0]].lerp(col[q[1]], f))
			st.add_vertex(turn * (p / sum - o))
		for e in range(1, poly.size() - 1):
			for q in [poly[0], poly[e], poly[e + 1]]:
				st.add_index(to[q])
		if edge.size() == 2:
			rim.append([v[edge[0][0]].lerp(v[edge[0][1]], over[edge[0][0]] / (over[edge[0][0]] - over[edge[0][1]])),
				v[edge[1][0]].lerp(v[edge[1][1]], over[edge[1][0]] / (over[edge[1][0]] - over[edge[1][1]]))])
	var skin: StandardMaterial3D = arms.mesh.surface_get_material(0).duplicate()
	skin.vertex_color_use_as_albedo = true
	skin.roughness = 1.0
	skin.metallic_specular = 0.3
	st.set_material(skin)
	var out := st.commit()
	_stump(out, rim, turn, o, fore)
	scn.free()
	return out


# 잘린 손목을 살로 막는다. 가운데가 조금 패여 있다
static func _stump(out: ArrayMesh, rim: Array, turn: Basis, o: Vector3, fore: Vector3) -> void:
	var mid := Vector3.ZERO
	for q in rim:
		mid += (q[0] + q[1]) / (2.0 * rim.size())
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for q in rim:
		var ring := []
		for s: float in [1.0, 0.72, 0.4]:
			var sink := fore * 0.035 * (1.0 - s)
			ring.append([mid.lerp(q[0], s) - sink, mid.lerp(q[1], s) - sink])
		var tris := []
		for r in 2:
			var c := Color(0.16, 0.012, 0.008) if r == 0 else Color(0.075, 0.004, 0.003)
			tris.append([c, ring[r][0], ring[r][1], ring[r + 1][1]])
			tris.append([c, ring[r][0], ring[r + 1][1], ring[r + 1][0]])
		tris.append([Color(0.42, 0.33, 0.22), ring[2][0], ring[2][1], mid - fore * 0.01])      # 뼈
		for x in tris:
			st.set_color(x[0])
			st.set_normal(turn * fore)
			for p: Vector3 in x.slice(1):
				st.add_vertex(turn * (p - o))
	st.index()
	var m := StandardMaterial3D.new()
	m.vertex_color_use_as_albedo = true
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	m.roughness = 0.35
	st.set_material(m)
	st.commit(out)
