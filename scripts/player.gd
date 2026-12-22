class_name Player
extends Node3D
## 내 몸 (Human_Tripo.blend, 걷기 동작만 Walker_White.blend). 1인칭이라 머리는 숨기고, 투구 안에서 돌아볼 때만 얼굴까지 보인다.
## follow 카메라 밑에서 걷는다 / rise 바닥을 짚고 일어난다 / sit 의자에 앉아 팔을 탁자에 얹는다 / carry 손바닥에 병사를 올리고 걷는다 / off

const EYE := 1.62
const SIT_SCALE := 1.25                    # 의자와 탁자가 커서 앉은 몸을 맞춘다
const STAND_Z := 1.01                      # 의자가 뒤에 붙었을 때 서 있는 자리
const SIT_HIPS := Vector3(0.05, 0.86, 1.54)
const PUSH_AT := Vector3(1.30, 1.55, 0.164)  # 문을 미는 손바닥이 닿는 곳 (문 기준, 쇠띠와 쇠띠 사이)
const PALM := Vector3(0.06, -0.185, -0.35)  # 병사를 올린 손바닥 (카메라 기준)

var mode := "off"
var phase := 0.0                           # 걸음 (라디안, PI 가 한 걸음)
var look_at_pos := Vector3.ZERO            # 얼굴이 보일 때 내려다보는 곳
var cam: Camera3D
var sk: Skeleton3D
var walk := {}                             # 걷기: 뼈 -> 처음 자세에서 돈 만큼, 24장
var walk_hips: Array = []
var hip_y := 0.9
var neck_y := 1.34
var mesh: MeshInstance3D
var id := {}
var rest := {}                             # 뼈 -> 처음 자세 (몸 기준)
var g := {}                                # 뼈 -> 지금 자세 (몸 기준)
var head := false
var amount := 0.0                          # 걷는 정도 0~1
var last := Vector3.ZERO
var reach := 0.0                           # 오른손바닥을 문에 댄 정도
var reach_to := 0.0
var push_on: Node3D                        # 손바닥으로 미는 문
var t := 0.0


func setup(c: Camera3D) -> void:
	cam = c
	var s: Node3D = load("res://models/player.glb").instantiate()
	add_child(s)
	sk = s.find_children("*", "Skeleton3D", true, false)[0]
	mesh = s.find_children("*", "MeshInstance3D", true, false)[0]
	mesh.extra_cull_margin = 1.0
	for i in sk.get_bone_count():
		id[sk.get_bone_name(i)] = i
	for i in mesh.mesh.get_surface_count():
		var m: StandardMaterial3D = mesh.mesh.surface_get_material(i).duplicate()
		m.roughness = 0.72
		m.metallic = 0.0
		m.rim_enabled = true                   # 가장자리에 도는 은은한 빛
		m.rim = 0.15
		m.rim_tint = 0.8
		mesh.set_surface_override_material(i, m)
	mesh.mesh = Stage.light_mesh("Player", mesh.mesh)
	_stand_rest()
	var d: Dictionary = load("res://models/player_walk.json").data
	for b in d["rot"]:
		walk[b] = d["rot"][b].map(func(q): return Quaternion(q[0], q[1], q[2], q[3]))
	walk_hips = d["hips"].map(func(v): return Vector3(v[0], v[1], v[2]))
	show_as("off")


# 팔을 벌리고 선 원본에서, 팔을 내리고 다리를 모은 "처음 자세"를 만든다. 모든 자세는 여기서부터 돈다
func _stand_rest() -> void:
	var hand: Dictionary = load("res://models/player_walk.json").data["hand"]
	var raw := {}
	for i in sk.get_bone_count():
		raw[sk.get_bone_name(i)] = sk.get_bone_global_rest(i)
	var down := {}
	for s in ["L", "R"]:
		for q in [["Arm", "Fore"], ["Fore", "Hand"], ["Thigh", "Shin"], ["Shin", "Foot"]]:
			down[q[0] + s] = Quaternion((raw[q[1] + s].origin - raw[q[0] + s].origin).normalized(), Vector3.DOWN)
		down["Twist" + s] = down["Fore" + s]
		var h: Array = hand[s]
		down["Hand" + s] = Quaternion(Vector3(h[0], h[1], h[2]).normalized(), Vector3.DOWN)
	for i in sk.get_bone_count():
		var b := sk.get_bone_name(i)
		var p := sk.get_bone_parent(i)
		var o: Vector3 = raw[b].origin
		if p >= 0:
			var pn := sk.get_bone_name(p)
			o = rest[pn] * (raw[pn].affine_inverse() * o)
		rest[b] = Transform3D(Basis(down.get(b, Quaternion.IDENTITY)) * raw[b].basis, o)
	var lift: float = raw["FootL"].origin.y - rest["FootL"].origin.y
	for b in rest:
		rest[b].origin.y += lift
	hip_y = rest["Hips"].origin.y
	neck_y = rest["Neck"].origin.y


func show_as(m: String, with_head := false) -> void:
	if m != mode:
		amount = 0.0
		reach = 0.0
		reach_to = 0.0
		last = cam.position
	mode = m
	head = with_head
	visible = m != "off"
	if visible:
		update(0.0)


func sit_down(with_head := false) -> void:     # 탁자에 다 앉은 자세
	seat = Transform3D.IDENTITY
	down = 1.0
	table = 1.0
	show_as("sit", with_head)


func _process(delta: float) -> void:
	if visible:
		update(delta)


func update(delta: float) -> void:
	t += delta
	reach = move_toward(reach, reach_to, delta * 2.6)
	match mode:
		"follow", "carry":
			_follow(delta)
		"rise":
			_rise()
		"sit":
			_sit()
	_apply()


# ================================================================ 자세
func _follow(delta: float) -> void:
	var yaw := cam.global_rotation.y
	var d := cam.position - last
	d.y = 0.0
	last = cam.position
	if delta > 0.0:
		amount = lerpf(amount, clampf(d.length() / delta / 1.2, 0.0, 1.0), 1.0 - exp(-delta * 9.0))
	if mode == "carry" or drive:
		phase += d.length() * 3.6
	scale = Vector3.ONE
	rotation = Vector3(0, yaw + PI, 0)
	position = Vector3(cam.position.x, 0.0, cam.position.z) + Basis(Vector3.UP, yaw) * Vector3(0, 0, lerpf(0.13, -0.05, smoothstep(0.0, 1.0, reach)))      # 밀 때는 어깨가 앞으로 나온다
	_from_walk(amount)
	var sway := sin(t * 1.4) * 0.006
	if mode == "carry":                        # 손바닥을 위로 펴고 병사를 받친다
		var p := PALM + Vector3(0.015, -0.012, 0.075)
		_arm("R", _cam_to_me(p + Vector3(0, sway, 0)), Vector3(0.6, -0.9, 0.2), _cam_dir(Vector3(-0.22, 0.05, -1)), _cam_dir(Vector3(0, 1, 0.05)))
	elif reach > 0.0 and push_on:              # 손가락을 세우고 손바닥을 문에 붙인다. 문이 돌면 손도 문을 따라간다
		var k := smoothstep(0.0, 1.0, reach)
		var from: Vector3 = g["HandR"].origin
		var n := push_on.global_basis.z.normalized()
		var up := (Vector3.UP - push_on.global_basis.x.normalized() * 0.18).normalized()
		var to := _w(push_point() - up * 0.085 + n * 0.025)
		var me := transform.basis.orthonormalized().inverse()
		var fwd := Vector3(0, 0, 1)
		var fingers := Vector3(0, -1, 0).slerp(fwd, minf(k * 2.0, 1.0)) if k < 0.5 else fwd.slerp(me * up, k * 2.0 - 1.0)
		var palm := Vector3(1, 0, 0).slerp(Vector3(0, -1, 0), minf(k * 2.0, 1.0)) if k < 0.5 else Vector3(0, -1, 0).slerp(me * -n, k * 2.0 - 1.0)
		_arm("R", from.lerp(to, k), Vector3(-0.6, -0.8, 0.0), fingers, palm)


func push_point() -> Vector3:                  # 손바닥이 닿는 곳 (세상 자리)
	return push_on.global_transform * PUSH_AT


var drive := false                         # 걸음을 카메라 움직임으로 센다 (연출). 아니면 main 이 phase 를 넣는다


var rise_yaw := 0.0                        # 일어날 때 바라보는 쪽


func _rise() -> void:                          # 네 발에서 일어서기까지. 카메라 높이를 따라간다
	var c := cam.position
	var k := smoothstep(0.55, 1.58, c.y)
	scale = Vector3.ONE
	rotation = Vector3(0, rise_yaw + PI, 0)
	position = Vector3(c.x, 0.0, c.z)
	var neck := Vector3(0, c.y - lerpf(0.10, EYE - neck_y, k), lerpf(-0.15, -0.13, k))
	var want := Vector3(0, lerpf(0.40, hip_y, k), lerpf(-0.60, -0.13, k))
	var dir := (neck - want).normalized()
	_rest_all()
	var tilt := Basis(Quaternion(Vector3.UP, dir))
	_put("Hips", tilt, neck - tilt * (rest["Neck"].origin - rest["Hips"].origin))
	_spine(tilt)
	_turn("Neck", tilt)
	_turn("Head", tilt)
	for s in ["L", "R"]:
		var x := 0.11 if s == "L" else -0.11
		var hz: float = g["Hips"].origin.z
		_leg(s, Vector3(x, lerpf(0.09, 0.10, k), hz + lerpf(-0.40, 0.0, k) + 0.12 * sin(k * PI) * (1.0 if s == "L" else -0.6)), Vector3(0, -0.4 * (1.0 - k), 1), lerpf(1.2, 0.0, k))
		var off := smoothstep(0.05, 0.55, k)
		var side := 1.0 if s == "L" else -1.0
		var floor_at := Vector3(side * 0.25, 0.045, 0.14 + (0.05 if s == "L" else -0.1))
		var hang := _shoulder(s) + Vector3(side * 0.04, -0.46, 0.05)
		_arm(s, floor_at.lerp(hang, off), Vector3(side * 0.5, 0.1, -1), Vector3(side * 0.12, -0.12, 1).normalized().slerp(Vector3(0, -1, 0.05).normalized(), off), Vector3(0, -1, -0.12).normalized().slerp(Vector3(-side, 0, 0), off))


# 앉은 자리는 의자가 제자리(CHAIR_IN)에 있을 때를 기준으로 만들고, 의자가 다른 데 있으면 의자째 옮긴다
var seat := Transform3D.IDENTITY           # 의자가 제자리에서 얼마나 옮겨졌는가
var down := 1.0                            # 0 의자 앞에 선 자세 ~ 1 앉은 자세
var table := 1.0                           # 0 팔걸이를 쥔 손 ~ 1 탁자에 얹은 손


func _sit() -> void:
	var k := smoothstep(0.0, 1.0, down)
	var sc := lerpf(1.0, SIT_SCALE, k)
	scale = Vector3.ONE * sc
	rotation = Vector3(0, PI, 0)
	var hips := Vector3(SIT_HIPS.x, hip_y, STAND_Z + 0.13).lerp(SIT_HIPS, k) + Vector3(0, 0, -0.06 * sin(k * PI))
	position = Vector3(hips.x, hips.y - hip_y * sc, hips.z)
	var br := sin(t * 1.25)
	var bend := sin(k * PI) * 0.13               # 앉을 때 윗몸을 숙였다가 편다
	_rest_all()
	_put("Hips", Basis(Vector3.RIGHT, -0.05 * k + bend * 0.5), Vector3(0, hip_y, 0))
	_spine(Basis(Vector3.RIGHT, (0.09 + br * 0.007) * k + bend))
	_turn("Neck", Basis(Vector3.RIGHT, 0.12 * k + bend * 0.6 + br * 0.005))
	var hb := Basis(Vector3.RIGHT, 0.2)
	if head:                                   # 투구 안의 나를 내려다보는 내 얼굴
		var h: Vector3 = transform.affine_inverse() * look_at_pos - rest["Head"].origin
		hb = Basis.from_euler(Vector3(clampf(atan2(-h.y, Vector2(h.x, h.z).length()), -0.2, 0.75), clampf(atan2(h.x, h.z), -0.7, 0.7), 0))
	_turn("Head", hb)
	for s in ["L", "R"]:
		var side := -1.0 if s == "L" else 1.0      # 세상 기준: 내 왼쪽이 -X
		var foot := Vector3(hips.x + side * 0.12, 0.03, STAND_Z + 0.10).lerp(Vector3(SIT_HIPS.x + side * 0.17, 0.05, 1.03), k)
		_leg(s, _w(foot), Vector3(-side * 0.1 * k, 0.6 * k, 1), 0.0)
		var rest_w := Vector3(-0.44, 1.205 + br * 0.002, 1.06) if s == "L" else Vector3(0.46, 1.205 - br * 0.002, 1.10)
		var arm_w := Vector3(side * 0.40, 1.01, 1.36)
		var hang: Vector3 = transform * (_shoulder(s) + Vector3(-side * 0.03, -0.46, 0.04))
		var kt := smoothstep(0.0, 1.0, table)
		var ka := smoothstep(0.25, 0.9, down)
		var w := hang.lerp(arm_w, ka).lerp(rest_w, kt) + Vector3(0, 0.10 * sin(kt * PI), 0)
		var fingers := Vector3(0, -1, 0.05).slerp(Vector3(0.06 * -side, -0.25, 1).normalized(), ka).slerp(Vector3(0.10 if s == "L" else -0.16, -0.09, 1).normalized(), kt)
		var palm := Vector3(side, 0, 0).slerp(Vector3(0, -1, -0.2).normalized(), maxf(ka, kt))
		_arm(s, _w(w), Vector3(-side * 0.9, -0.5, -0.4), fingers, palm)
	transform = seat * transform


# ================================================================ 뼈
func _w(p: Vector3) -> Vector3:                # 세상 자리 -> 몸 기준
	return transform.affine_inverse() * p


func _cam_to_me(p: Vector3) -> Vector3:
	return _w(cam.transform * p)


func _cam_dir(d: Vector3) -> Vector3:
	return (transform.basis.orthonormalized().inverse() * (cam.transform.basis * d)).normalized()


func _rest_all() -> void:
	for b in rest:
		g[b] = rest[b]


func _from_walk(k: float) -> void:             # 걷기 동작을 읽어 서 있는 자세와 섞는다
	var f := fposmod(phase / TAU, 1.0) * walk_hips.size()
	var i0 := int(f) % walk_hips.size()
	var i1 := (i0 + 1) % walk_hips.size()
	var d := func(b: String) -> Basis:
		return Basis(Quaternion.IDENTITY.slerp((walk[b][i0] as Quaternion).slerp(walk[b][i1], f - floorf(f)), k))
	_rest_all()
	_put("Hips", d.call("Hips"), rest["Hips"].origin + (walk_hips[i0] as Vector3).lerp(walk_hips[i1], f - floorf(f)) * k)
	_spine(d.call("Spine"))
	_turn("Neck", d.call("Neck"))
	_turn("Head", d.call("Head"))
	for s in ["L", "R"]:
		_turn("Arm" + s, Basis(Vector3.BACK, 0.07 if s == "L" else -0.07) * d.call("Arm" + s))      # 팔이 몸통에 파묻히지 않게 조금 벌린다
		_turn("Fore" + s, Basis(Vector3.RIGHT, -0.16) * d.call("Fore" + s))
		_turn("Twist" + s, Basis(Vector3.RIGHT, -0.16) * d.call("Fore" + s))
		_turn("Hand" + s, Basis(Vector3.RIGHT, -0.12) * d.call("Hand" + s))
		_turn("Thigh" + s, d.call("Thigh" + s))
		_turn("Shin" + s, d.call("Shin" + s))
		_turn("Foot" + s, d.call("Foot" + s))


func _parent(b: String) -> String:
	return sk.get_bone_name(sk.get_bone_parent(id[b]))


func _put(b: String, r: Basis, at: Vector3) -> void:
	g[b] = Transform3D(r * rest[b].basis, at)


# 부모에 붙은 채 r 만큼 돌린다 (r 은 처음 자세에서 몸 기준으로 얼마나 돌았는가)
func _turn(b: String, r: Basis) -> void:
	var p := _parent(b)
	_put(b, r, g[p] * (rest[p].affine_inverse() * rest[b].origin))


func _shoulder(s: String) -> Vector3:
	return g["Clav" + s] * (rest["Clav" + s].affine_inverse() * rest["Arm" + s].origin)


# 허리부터 가슴까지 세 마디가 나눠 굽는다. r 은 가슴의 회전
func _spine(r: Basis) -> void:
	var a: Quaternion = (g["Hips"].basis * rest["Hips"].basis.inverse()).get_rotation_quaternion()
	var c := r.get_rotation_quaternion()
	_turn("Waist", Basis(a.slerp(c, 0.35)))
	_turn("Spine", Basis(a.slerp(c, 0.7)))
	_turn("Chest", r)
	for s in ["L", "R"]:
		_turn("Clav" + s, r)


# 두 마디를 구부려 끝을 to 에 놓는다. bend: 가운데 관절이 향할 쪽, hinge: 접히는 쪽이 앞(+1)인지 뒤(-1)인지
func _limb(a: String, b: String, c: String, to: Vector3, bend: Vector3, hinge: float) -> void:
	var p := _parent(a)
	var o: Vector3 = g[p] * (rest[p].affine_inverse() * rest[a].origin)
	var l1: float = rest[a].origin.distance_to(rest[b].origin)
	var l2: float = rest[b].origin.distance_to(rest[c].origin)
	var v := to - o
	var d := clampf(v.length(), absf(l1 - l2) + 0.02, l1 + l2 - 0.004)
	var n := v.normalized()
	var side := (bend - n * bend.dot(n)).normalized()
	var x := (l1 * l1 - l2 * l2 + d * d) / (2.0 * d)
	var mid := o + n * x + side * sqrt(maxf(0.0, l1 * l1 - x * x))
	var end := o + n * d
	for q in [[a, mid - o], [b, end - mid]]:
		var y: Vector3 = -(q[1] as Vector3).normalized()
		var z := side * hinge
		z = (z - y * z.dot(y)).normalized()
		_turn(q[0], Basis(y.cross(z), y, z))


func _arm(s: String, to: Vector3, elbow: Vector3, fingers: Vector3, palm: Vector3) -> void:
	_limb("Arm" + s, "Fore" + s, "Hand" + s, to, elbow, -1.0)
	var p0 := Vector3(-1, 0, 0) if s == "L" else Vector3(1, 0, 0)
	var f0 := Vector3.DOWN
	var f := fingers.normalized()
	var p := (palm - f * palm.dot(f)).normalized()
	var r := Basis(f, p, f.cross(p)) * Basis(f0, p0, f0.cross(p0)).inverse()
	# 손목만 비틀리지 않게 아래팔이 절반쯤 함께 돈다
	var rf: Basis = g["Fore" + s].basis * rest["Fore" + s].basis.inverse()
	var ax := -rf.y.normalized()
	var q := (r * rf.inverse()).get_rotation_quaternion()
	var tw := wrapf(2.0 * atan2(Vector3(q.x, q.y, q.z).dot(ax), q.w), -PI, PI)
	_turn("Fore" + s, Basis(ax, tw * 0.3) * rf)
	_turn("Twist" + s, Basis(ax, tw * 0.75) * rf)
	_turn("Hand" + s, r)


func _leg(s: String, to: Vector3, knee: Vector3, toe: float) -> void:
	_limb("Thigh" + s, "Shin" + s, "Foot" + s, to, knee, 1.0)
	_turn("Foot" + s, Basis(Vector3.RIGHT, toe))


func _apply() -> void:
	for i in sk.get_bone_count():
		var b := sk.get_bone_name(i)
		var p := sk.get_bone_parent(i)
		var l: Transform3D = g[b] if p < 0 else (g[sk.get_bone_name(p)] as Transform3D).affine_inverse() * g[b]
		sk.set_bone_pose_position(i, l.origin)
		sk.set_bone_pose_rotation(i, l.basis.get_rotation_quaternion())
		sk.set_bone_pose_scale(i, Vector3.ONE * (0.001 if b == "Head" and not head else 1.0))
