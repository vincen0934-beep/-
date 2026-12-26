class_name DevilMaw
extends BoneAttachment3D
## 졌을 때 잡아먹는 얼굴: 초점 없는 눈알, 턱이 빠지며 돋는 송곳니, 침, 목구멍. 평소에는 숨어 있다.
## 머리뼈에 붙어 있고, 자리는 모두 뼈대의 쉬는 자세 좌표(얼굴 앞 +Z)로 적는다. 언제 무엇을 할지는 main.gd 의 _devour 가 정한다.

const EYE := Vector3(0.162, 5.32, 0.776)   # 왼눈 (오른눈은 x 를 뒤집는다)
const EYE_R := 0.0765
const FANGS := 11                          # 한 줄의 송곳니 수
const DROOL := 5

var eyes := {}                             # 1 / -1 -> 눈알
var eye_mat: ShaderMaterial
var throat_mat: ShaderMaterial
var fangs: MultiMeshInstance3D
var drool: MultiMeshInstance3D
var shape: Array = []                      # 송곳니마다 [x 자리, 길이, 굵기, 기울기, 안쪽으로 들어간 정도, 위쪽인지]
var skins := {}                            # 얼굴 조각 이름 -> 잡아먹는 동안의 재질
var gore: ShaderMaterial                   # 얼굴에 덧씌우는 때와 피
var fur: ShaderMaterial
var t := 0.0


func setup(skel: Skeleton3D, rest: Transform3D) -> void:
	skel.add_child(self)
	bone_name = "head"
	var root := Node3D.new()
	root.transform = rest.affine_inverse()
	add_child(root)
	var rng := RandomNumberGenerator.new()
	rng.seed = 13
	eye_mat = ShaderMaterial.new()
	eye_mat.shader = load("res://shaders/ghost_eye.gdshader")
	var ball := SphereMesh.new()
	ball.radius = EYE_R
	ball.height = EYE_R * 2.0
	ball.radial_segments = 40
	ball.rings = 20
	for s in [1, -1]:
		eyes[s] = _mesh(ball, eye_mat, root)
		eyes[s].position = EYE * Vector3(s, 1, 1)
	# 목구멍
	throat_mat = ShaderMaterial.new()
	throat_mat.shader = load("res://shaders/throat.gdshader")
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var seg := 32
	var deep := 72
	for i in deep + 1:
		for k in seg + 1:
			var a := TAU * k / seg
			st.add_vertex(Vector3(cos(a), sin(a), float(i) / deep))
	for i in deep:
		for k in seg:
			var q := i * (seg + 1) + k
			for v in [q, q + 1, q + seg + 1, q + 1, q + seg + 2, q + seg + 1]:
				st.add_index(v)
	var tube := _mesh(st.commit(), throat_mat, root)
	tube.custom_aabb = AABB(Vector3(-0.4, 4.3, -1.0), Vector3(0.8, 1.0, 2.0))
	# 송곳니
	var cone := CylinderMesh.new()
	cone.top_radius = 0.0
	cone.bottom_radius = 0.5
	cone.height = 1.0
	cone.radial_segments = 9
	cone.rings = 1
	var bone := _rot(Color(0.44, 0.35, 0.20), Color(0.10, 0.02, 0.01), 0.42, 0.45)
	bone.set_shader_parameter("head_inv", Transform3D(Basis.from_scale(Vector3(0.03, 0.12, 0.03)), Vector3(0, 4.9, 0.8)))      # 무늬가 이 하나의 크기에 맞게
	fangs = _many(cone, bone, FANGS * 4, root)
	for row in 2:
		for up in [true, false]:
			for i in FANGS:
				var x := lerpf(-0.138, 0.138, (i + rng.randf_range(0.25, 0.75)) / FANGS)
				var big := 1.0 if row == 0 else 0.72
				shape.append([x, rng.randf_range(0.07, 0.15) * big, rng.randf_range(0.022, 0.034), rng.randf_range(-0.22, 0.22), (0.018 if up else -0.030) + row * (0.055 if up else 0.022), up])
	# 위아래 이 사이로 늘어지는 침
	var string := CylinderMesh.new()
	string.top_radius = 0.5
	string.bottom_radius = 0.5
	string.height = 1.0
	string.radial_segments = 6
	string.rings = 1
	var spit := StandardMaterial3D.new()
	spit.albedo_color = Color(0.55, 0.32, 0.28, 0.5)
	spit.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	spit.roughness = 0.08
	spit.metallic_specular = 0.9
	drool = _many(string, spit, DROOL, root)
	visible = false
	# 갈아 끼울 재질
	var none := StandardMaterial3D.new()
	none.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	none.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	none.albedo_color = Color(0, 0, 0, 0)
	skins = {"F_Vitreous": none, "F_Mouth": none,
		"F_Enamel": _rot(Color(0.50, 0.42, 0.27), Color(0.10, 0.02, 0.01), 0.45, 0.5),
		"F_Gingiva": _rot(Color(0.20, 0.02, 0.02), Color(0.05, 0.005, 0.008), 0.45, 0.5),
		"F_Tongue": _rot(Color(0.24, 0.025, 0.025), Color(0.07, 0.006, 0.012), 0.45, 0.68)}
	gore = ShaderMaterial.new()
	gore.shader = load("res://shaders/gore.gdshader")
	fur = ShaderMaterial.new()
	fur.shader = load("res://shaders/fur_bite.gdshader")


func _rot(clean: Color, foul: Color, amount: float, rough: float) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = load("res://shaders/rot.gdshader")
	m.set_shader_parameter("clean", clean)
	m.set_shader_parameter("foul", foul)
	m.set_shader_parameter("amount", amount)
	m.set_shader_parameter("rough", rough)
	return m


func _mesh(m: Mesh, mat: Material, to: Node3D) -> MeshInstance3D:
	var n := MeshInstance3D.new()
	n.mesh = m
	n.material_override = mat
	n.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	n.layers = 3                             # 괴물 전용 조명도 받는다
	to.add_child(n)
	return n


func _many(m: Mesh, mat: Material, count: int, to: Node3D) -> MultiMeshInstance3D:
	var n := MultiMeshInstance3D.new()
	n.multimesh = MultiMesh.new()
	n.multimesh.transform_format = MultiMesh.TRANSFORM_3D
	n.multimesh.mesh = m
	n.multimesh.instance_count = count
	n.material_override = mat
	n.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	n.layers = 3
	n.custom_aabb = AABB(Vector3(-0.4, 4.3, 0.3), Vector3(0.8, 1.0, 0.8))
	to.add_child(n)
	return n


# 잇몸의 자리. 아래쪽은 턱을 따라 내려가며 입꼬리로 갈수록 덜 내려간다 (모델의 JawOpen 과 같은 모양)
static func gum(x: float, up: bool, jaw: float) -> Vector3:
	var k := clampf(x / 0.15, -1.0, 1.0)
	var z := 0.812 - 0.055 * k * k
	if up:
		return Vector3(x, 5.045, z)
	return Vector3(x + x * 0.45 * jaw, 4.955 - 0.228 * jaw * (1.0 - 0.9 * k * k), z - 0.044 * jaw)


# jaw: 턱, fang: 송곳니가 돋은 정도 0~1, head_inv: 뼈대 자리를 머리의 쉬는 자세 자리로
func update(delta: float, jaw: float, fang: float, head_inv: Transform3D) -> void:
	t += delta
	throat_mat.set_shader_parameter("jaw", jaw)
	throat_mat.set_shader_parameter("beat", t)
	fur.set_shader_parameter("jaw", jaw)
	gore.set_shader_parameter("blood", fang)
	for m in [gore, fur, skins["F_Enamel"], skins["F_Gingiva"], skins["F_Tongue"]]:
		m.set_shader_parameter("head_inv", head_inv)
	# 두 눈이 서로 다른 허공을 본다. 느리게 떠돌다 가끔 파르르 떨린다
	for s in eyes:
		var shiver := sin(t * 43.0) * 0.02 * smoothstep(0.75, 1.0, sin(t * 2.3 + s))
		var yaw: float = s * 0.20 + 0.10 * sin(t * 0.9 + s * 1.7) + shiver
		var pit := (-0.16 if s > 0 else 0.05) + 0.07 * sin(t * 0.7 + s * 2.1)
		eyes[s].basis = Basis.from_euler(Vector3(pit, yaw, 0))
	for i in shape.size():
		var f: Array = shape[i]
		var up: bool = f[5]
		var g := gum(f[0], up, jaw) - Vector3(0, 0, f[4])
		var ln: float = maxf(0.0005, f[1] * fang)
		var dir := (Vector3(f[3] * 0.5 - f[0] * 0.8, -1.0 if up else 1.0, -0.16)).normalized()
		var b := Basis(Quaternion(Vector3.UP, dir)) * Basis.from_scale(Vector3(f[2], ln, f[2]))
		fangs.multimesh.set_instance_transform(i, Transform3D(b, g + dir * ln * 0.42))
	for i in DROOL:
		var x := lerpf(-0.10, 0.10, float(i) / (DROOL - 1)) + 0.012 * sin(i * 7.0)
		var a := gum(x, true, jaw) + Vector3(0, -0.06, -0.01)
		var c := gum(x * 0.8, false, jaw) + Vector3(0, 0.05, -0.01)
		var broke := smoothstep(0.75 + i * 0.13, 1.0 + i * 0.13, jaw)      # 크게 벌리면 하나씩 끊어져 매달린다
		c = c.lerp(a + Vector3(0, -0.05 - 0.02 * i, 0), broke)
		var v := c - a
		var ln := maxf(0.001, v.length()) if jaw > 0.12 else 0.0005
		var w := lerpf(0.0045, 0.002, clampf(jaw, 0.0, 1.0))
		var b := Basis(Quaternion(Vector3.UP, v.normalized() if v.length() > 0.001 else Vector3.DOWN)) * Basis.from_scale(Vector3(w, ln, w))
		drool.multimesh.set_instance_transform(i, Transform3D(b, (a + c) * 0.5))
