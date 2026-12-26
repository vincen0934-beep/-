class_name Figure
extends Node3D
## 탁자 위 말 하나. models/figures/*.glb 의 관절 조각을 자세(pose)로 움직인다. 판정은 모른다.
## 앞은 +Z. 팔의 x 회전이 음수면 앞으로 든다.

const PARTS := ["Body", "Head", "ArmR", "ForeR", "ArmL", "ForeL", "LegR", "ShinR", "LegL", "ShinL"]
const SKIRTED := ["maid", "widow", "spinner", "knotter", "bell_ringer", "needler", "clerk"]     # 치마가 다리를 가려 미끄러지듯 움직인다

var kind := ""
var p := {}                                # 이름 -> Node3D
var base := {}                             # 이름 -> 원래 자리
var now := {}                              # 이름 -> 회전 (Vector3)
var inner: Node3D                          # 넘어지거나 구를 때 돌리는 축
var meshes: Array = []
var t := 0.0
var flash := 0.0
var flash_mat: StandardMaterial3D
var walk := 0.0                            # 걷는 속도 (0~1)
var wphase := 0.0
var hurt_a := 0.0                          # 다친 정도 (0~1): 몸이 구부정해지고 다리를 전다
var step_cb := Callable()
var cue_all: ShaderMaterial                # 보스의 공격 신호: 온몸의 붉은 빛
var cue_arm: ShaderMaterial                # 무기를 든 팔의 빛
var cue_on := false

static var cache := {}
const CrawlHand := preload("res://scripts/crawl_hand.gd")
const HAND_SCALE := 1.65


static func scene(kind: String) -> PackedScene:
	if not cache.has(kind):
		cache[kind] = load("res://models/figures/%s.glb" % kind)
	return cache[kind]


func setup(k: String) -> void:
	kind = k
	inner = Node3D.new()
	add_child(inner)
	flash_mat = StandardMaterial3D.new()
	flash_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	flash_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	flash_mat.albedo_color = Color(1, 0.8, 0.6, 0.0)
	if k == "hand":                           # 지금 괴물의 오른손을 떼어 낸 것 (scripts/crawl_hand.gd)
		var h := MeshInstance3D.new()
		h.mesh = CrawlHand.mesh()
		h.scale = Vector3.ONE * HAND_SCALE     # 손 길이 1.05 -> 병사만 한 크기
		h.position = Vector3(0, 0.28 * HAND_SCALE / 2.0, -0.35 * HAND_SCALE)
		h.rotation = Vector3(PI / 2, 0, 0)    # 손등이 위, 손가락이 앞
		inner.add_child(h)
		p["hand"] = h
	else:
		var s: Node3D = FigureKit.make(k) if k in FigureKit.KINDS else scene(k).instantiate()
		inner.add_child(s)
		for n in PARTS:
			var q: Node3D = s.find_child(n, true, false)
			if q:
				p[n] = q
				base[n] = q.position
				now[n] = Vector3.ZERO
	for m in find_children("*", "MeshInstance3D", true, false):
		meshes.append(m)
		m.extra_cull_margin = 0.5
		m.layers = 5
		if k == "hand":                         # 괴물의 살갗을 그대로 쓴다
			continue
		for i in m.mesh.get_surface_count():
			m.set_surface_override_material(i, tuned(m.mesh.surface_get_material(i)))


static var mats := {}


# 어두운 방에서도 윤곽이 읽히게 재질을 다듬는다
static var grime_tex: NoiseTexture2D

static func grime() -> NoiseTexture2D:
	if grime_tex == null:
		var n := FastNoiseLite.new()
		n.seed = 5
		n.frequency = 0.02
		n.fractal_octaves = 6
		n.fractal_gain = 0.62
		var g := Gradient.new()
		g.offsets = PackedFloat32Array([0.2, 0.45, 0.8])
		g.colors = PackedColorArray([Color(0.4, 0.33, 0.29), Color(0.82, 0.79, 0.76), Color(1, 1, 1)])
		grime_tex = NoiseTexture2D.new()
		grime_tex.width = 256
		grime_tex.height = 256
		grime_tex.seamless = true
		grime_tex.generate_mipmaps = true
		grime_tex.noise = n
		grime_tex.color_ramp = g
	return grime_tex


static func tuned(src: Material) -> Material:
	if src == null:
		return null
	var key := src.resource_name
	if key.begins_with("Art_"):                # 무늬를 구워 넣은 장비 (tools/item_art): 그대로 쓰되 어두운 방에서 살짝 떠 보이게만
		if not mats.has(key):
			mats[key] = _art(src)
		return mats[key]
	if key == "" or not mats.has(key):
		var m: StandardMaterial3D = src.duplicate()
		m.vertex_color_use_as_albedo = true
		m.cull_mode = BaseMaterial3D.CULL_DISABLED
		if m.metallic > 0.0:                   # 비출 하늘이 없어 금속이 새까매지는 것을 막는다
			m.metallic *= 0.45
			m.albedo_color = m.albedo_color.lightened(0.12)
		if not m.emission_enabled:
			m.emission_enabled = true
			m.emission = m.albedo_color
			m.emission_energy_multiplier = 0.07
		m.albedo_texture = grime()             # 가까이서 봐도 밋밋하지 않게 때와 긁힌 자국을 얹는다
		m.uv1_triplanar = true
		m.uv1_scale = Vector3.ONE * 0.9
		if key == "":
			return m
		mats[key] = m
	return mats[key]


static func _art(src: StandardMaterial3D) -> StandardMaterial3D:
	var m: StandardMaterial3D = src.duplicate()
	if m.emission_enabled:                     # 불꽃, 번개
		m.emission_energy_multiplier = 1.4
	elif m.albedo_texture:
		m.emission_enabled = true
		m.emission_texture = m.albedo_texture
		m.emission = Color.WHITE
		m.emission_energy_multiplier = 0.06
	return m


func hit_flash(c := Color(1, 0.8, 0.6)) -> void:
	flash = 0.75
	flash_mat.albedo_color = Color(c.r, c.g, c.b, flash)
	for m in meshes:
		m.material_overlay = flash_mat


## 보스의 공격 신호. red: 막을 수 없는 공격의 붉은 빛 (0~1), glint: 때리기 직전의 번쩍임 (0~1), arm: 무기를 든 관절
func cue_glow(red: float, glint: float, arm: String, c: Color) -> void:
	if flash > 0.0:                           # 맞아서 번쩍이는 동안은 양보한다
		return
	if red <= 0.01 and glint <= 0.01:
		if cue_on:
			cue_on = false
			for m in meshes:
				m.material_overlay = null
		return
	if cue_all == null:
		cue_all = cue_mat()
		cue_arm = cue_mat()
	cue_all.set_shader_parameter("amount", red * 0.7)
	cue_all.set_shader_parameter("base", 0.2)
	cue_arm.set_shader_parameter("amount", red * 1.1 + glint * 1.1)
	cue_arm.set_shader_parameter("base", 0.35 + 0.4 * glint)
	cue_arm.set_shader_parameter("col", c)
	cue_on = true
	var held: Node3D = p.get(arm)
	for m in meshes:
		m.material_overlay = cue_arm if held and (m == held or held.is_ancestor_of(m)) else cue_all


static func cue_mat() -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = load("res://shaders/cue.gdshader")
	return m


## 무기 끝의 세상 자리: 팔뚝 조각에서 앞으로 가장 멀리 나온 곳
func weapon_tip(arm: String) -> Vector3:
	var held: Node3D = p.get(arm)
	if held == null:
		return global_position + Vector3.UP * global_basis.get_scale().y * 1.4
	if not tips.has(arm):
		var pts: Array = []
		var far := -INF
		for m in meshes:
			if m == held or held.is_ancestor_of(m):
				var to: Transform3D = held.global_transform.affine_inverse() * m.global_transform
				for v in m.mesh.get_faces():
					pts.append(to * v)
					far = maxf(far, pts[-1].z)
		var sum := Vector3.ZERO
		var n := 0
		for v in pts:
			if v.z > far - 0.06:
				sum += v
				n += 1
		tips[arm] = sum / maxi(n, 1)
	return held.global_transform * (tips[arm] as Vector3)


var tips := {}                             # 관절 -> 무기 끝 (관절 기준)


# ---------------------------------------------------------------- 자세
static func rest(armed := true) -> Dictionary:
	return {"ArmR": Vector3(-0.25, 0, -0.12), "ForeR": Vector3(-0.75 if armed else -0.3, 0, 0), "ArmL": Vector3(-0.3, 0, 0.15), "ForeL": Vector3(-0.35, 0, 0)}


# 공격 준비 자세 (k: 0~1 준비가 얼마나 됐는가) 와 휘두른 자세
static func wind_pose(cue: String, k: float) -> Dictionary:
	var e := smoothstep(0.0, 0.6, k)
	match cue:
		"thrust":
			return {"Body": Vector3(0.05, -0.75, 0) * e, "Head": Vector3(0, 0.6, 0) * e, "ArmR": Vector3(0.95 * e, 0, -0.35 * e), "ForeR": Vector3(-0.95 * e, 0, 0), "ArmL": Vector3(-1.1 * e, 0, 0.1), "ForeL": Vector3(-0.3, 0, 0), "LegL": Vector3(-0.35, 0, 0) * e, "LegR": Vector3(0.45, 0, 0) * e}
		"claw":
			return {"Body": Vector3(-0.35 * e, 0, 0), "Head": Vector3(0.3 * e, 0, 0), "ArmR": Vector3(-2.7 * e, 0, -0.5 * e), "ForeR": Vector3(-0.5, 0, 0), "ArmL": Vector3(-2.7 * e, 0, 0.5 * e), "ForeL": Vector3(-0.5, 0, 0), "ShinL": Vector3(0.4 * e, 0, 0), "ShinR": Vector3(0.4 * e, 0, 0)}
		"aim":
			return {"Body": Vector3(0.1, 0.15, 0) * e, "Head": Vector3(0.15, 0, 0) * e, "ArmR": Vector3(-1.0 * e, 0, 0), "ForeR": Vector3(-0.6 + 1.6 * e, 0, 0), "ArmL": Vector3(-1.1 * e, 0.5 * e, 0), "ForeL": Vector3(-0.4, 0, 0)}
		"sweep":
			return {"Body": Vector3(0.1, -1.15, 0) * e, "Head": Vector3(0, 0.9, 0) * e, "ArmR": Vector3(-0.9 * e, 0, -1.0 * e), "ForeR": Vector3(0.5 * e, 0, 0), "ArmL": Vector3(-0.6 * e, 0, 0.6 * e)}
		"slam":
			return {"Body": Vector3(-0.32 * e, 0, 0), "Head": Vector3(0.35 * e, 0, 0), "ArmR": Vector3(-2.75 * e, 0, 0.15 * e), "ForeR": Vector3(-0.3 * e, 0, 0), "ArmL": Vector3(-2.3 * e, 0, -0.25 * e), "ForeL": Vector3(-0.6 * e, 0, 0), "LegL": Vector3(-0.3, 0, 0) * e, "LegR": Vector3(0.3, 0, 0) * e}
		"plant":
			return {"Body": Vector3(0.75 * e, 0, 0), "Head": Vector3(-0.4 * e, 0, 0), "ArmR": Vector3((-1.4 + 0.9 * sin(k * 28.0)) * e, 0, 0), "ForeR": Vector3(0.4, 0, 0), "ArmL": Vector3(-0.5 * e, 0, 0.2), "ForeL": Vector3(0.3, 0, 0), "ShinL": Vector3(0.5, 0, 0) * e, "ShinR": Vector3(0.5, 0, 0) * e, "LegL": Vector3(-0.5, 0, 0) * e, "LegR": Vector3(-0.3, 0, 0) * e}
		"weave":
			var w := sin(k * 22.0) * 0.5 * e
			return {"Body": Vector3(0.1, w * 0.3, 0), "Head": Vector3(-0.2 * e, 0, w * 0.4), "ArmR": Vector3(-1.5 * e + w, 0, -0.5 * e), "ForeR": Vector3(-0.5, 0, 0), "ArmL": Vector3(-1.5 * e - w, 0, 0.5 * e), "ForeL": Vector3(-0.5, 0, 0)}
	return {}


static func strike_pose(cue: String) -> Dictionary:
	match cue:
		"thrust":
			return {"Body": Vector3(0.38, 0.35, 0), "Head": Vector3(-0.25, -0.3, 0), "ArmR": Vector3(-1.25, 0, 0.1), "ForeR": Vector3(0.95, 0, 0), "ArmL": Vector3(0.6, 0, 0.3), "ForeL": Vector3(-0.4, 0, 0), "LegL": Vector3(-0.7, 0, 0), "LegR": Vector3(0.6, 0, 0)}
		"claw":
			return {"Body": Vector3(0.7, 0, 0), "Head": Vector3(-0.4, 0, 0), "ArmR": Vector3(-0.9, 0, 0.4), "ForeR": Vector3(-0.1, 0, 0), "ArmL": Vector3(-0.9, 0, -0.4), "ForeL": Vector3(-0.1, 0, 0), "LegL": Vector3(-0.6, 0, 0), "LegR": Vector3(0.4, 0, 0)}
		"aim":
			return {"Body": Vector3(-0.12, 0, 0), "ArmR": Vector3(-1.2, 0, 0), "ForeR": Vector3(0.95, 0, 0), "ArmL": Vector3(-0.9, 0.4, 0), "ForeL": Vector3(-0.4, 0, 0)}
		"sweep":
			return {"Body": Vector3(0.25, 1.1, 0), "Head": Vector3(0, -0.7, 0), "ArmR": Vector3(-1.1, 0, -0.5), "ForeR": Vector3(0.9, 0, 0), "ArmL": Vector3(0.4, 0, 0.5)}
		"slam", "plant":
			return {"Body": Vector3(0.75, 0, 0), "Head": Vector3(-0.5, 0, 0), "ArmR": Vector3(-0.95, 0, 0.2), "ForeR": Vector3(0.45, 0, 0), "ArmL": Vector3(-0.9, 0, -0.2), "ForeL": Vector3(-0.2, 0, 0), "LegL": Vector3(-0.8, 0, 0), "ShinL": Vector3(0.7, 0, 0), "LegR": Vector3(0.4, 0, 0)}
		"weave":
			return {"ArmR": Vector3(-1.2, 0, -1.2), "ArmL": Vector3(-1.2, 0, 1.2), "Head": Vector3(-0.2, 0, 0)}
	return rest()


## 보스의 준비 자세: 바닥을 보지 않아도 무엇이 올지 읽히게 크게 벌린다. left 는 때리기까지 남은 시간(초)
const BOSS_WIND := {
	"thrust": {"Body": Vector3(-0.05, -0.55, 0), "Head": Vector3(0, 0.4, 0), "ArmR": Vector3(0.35, 0, -0.25), "ArmL": Vector3(-0.35, 0, 0), "LegL": Vector3(-0.35, 0, 0), "ShinL": Vector3(0.35, 0, 0), "LegR": Vector3(0.25, 0, 0)},
	"sweep": {"Body": Vector3(0.1, -0.55, -0.12), "Head": Vector3(0, 0.35, 0), "ArmR": Vector3(-0.35, 0, -0.45), "ForeR": Vector3(0.45, 0, 0), "ArmL": Vector3(-0.5, 0, 0.3), "LegL": Vector3(-0.45, 0, 0), "ShinL": Vector3(0.4, 0, 0), "LegR": Vector3(0.35, 0, 0)},
	"slam": {"Body": Vector3(-0.08, 0, 0), "Head": Vector3(0.1, 0, 0), "ArmR": Vector3(0.2, 0, 0), "ArmL": Vector3(-0.35, 0, 0), "LegL": Vector3(-0.4, 0, 0), "ShinL": Vector3(0.45, 0, 0), "LegR": Vector3(0.2, 0, 0)},
}

static func boss_pose(cue: String, k: float, left: float) -> Dictionary:
	if BOSS_WIND.has(cue) and left < SWING_LEAD:         # 몸이 때리는 순간과 맞게 조금 먼저 휘두른다
		return strike_pose(cue)
	var want := wind_pose(cue, k)
	if BOSS_WIND.has(cue):
		var e := smoothstep(0.0, 0.6, k)
		var coil := 0.18 * smoothstep(0.45, 0.2, left)     # 번쩍인 뒤 한 번 더 감는다
		var more: Dictionary = BOSS_WIND[cue]
		for n in more:
			want[n] = want.get(n, Vector3.ZERO) + more[n] * (e + coil)
	return want


const SWING_LEAD := 0.07


# 왼손잡이로 뒤집는다
static func mirror(want: Dictionary) -> Dictionary:
	var out := {}
	for n in want:
		var v: Vector3 = want[n]
		var q: String = n
		if n.ends_with("R"):
			q = n.trim_suffix("R") + "L"
		elif n.ends_with("L"):
			q = n.trim_suffix("L") + "R"
		out[q] = Vector3(v.x, -v.y, -v.z)
	return out


static func open_pose(t: float) -> Dictionary:           # 비틀거리는 빈틈
	return {"Body": Vector3(0.5, sin(t * 3.0) * 0.12, sin(t * 4.1) * 0.12), "Head": Vector3(0.5, 0, sin(t * 3.3) * 0.25), "ArmR": Vector3(-0.35, 0, -0.1), "ForeR": Vector3(0.1, 0, 0), "ArmL": Vector3(-0.3, 0, 0.2), "ForeL": Vector3(-0.1, 0, 0), "LegL": Vector3(-0.3, 0, 0), "ShinL": Vector3(0.5, 0, 0), "LegR": Vector3(0.1, 0, 0), "ShinR": Vector3(0.35, 0, 0)}


## 매 프레임. pose 에 없는 관절은 쉬는 자세로, speed 는 자세를 따라가는 빠르기
func pose(delta: float, want: Dictionary, speed := 12.0, off := {}) -> void:
	t += delta
	if flash > 0.0:
		flash = maxf(0.0, flash - delta * 4.5)
		flash_mat.albedo_color.a = flash
		if flash <= 0.0:
			for m in meshes:
				m.material_overlay = null
	if kind == "hand":
		_pose_hand(want)
		return
	var full := rest()
	full.merge(want, true)
	var breath := sin(t * 2.1) * 0.025
	full["Body"] = full.get("Body", Vector3.ZERO) + Vector3(breath + hurt_a * 0.38, 0, hurt_a * 0.12)
	full["Head"] = full.get("Head", Vector3.ZERO) + Vector3(hurt_a * 0.15 - breath, 0, 0)
	if hurt_a > 0.0:
		full["ArmL"] = full["ArmL"] + Vector3(-0.5, 0, -0.35) * hurt_a
	if walk > 0.02:
		var old := wphase
		wphase += delta * (5.0 + 5.0 * walk)
		if step_cb.is_valid() and floorf(old / PI) != floorf(wphase / PI):
			step_cb.call()
		var s := sin(wphase) * 0.65 * walk
		var limp := 1.0 - hurt_a * 0.6
		full["LegR"] = full.get("LegR", Vector3.ZERO) + Vector3(s * limp, 0, 0)
		full["LegL"] = full.get("LegL", Vector3.ZERO) + Vector3(-s, 0, 0)
		full["ShinR"] = full.get("ShinR", Vector3.ZERO) + Vector3(maxf(0.0, cos(wphase)) * 0.7 * walk * limp, 0, 0)
		full["ShinL"] = full.get("ShinL", Vector3.ZERO) + Vector3(maxf(0.0, -cos(wphase)) * 0.7 * walk, 0, 0)
	var k := 1.0 - exp(-delta * speed)
	for n in p:
		now[n] = now[n].lerp(full.get(n, Vector3.ZERO), k)
		p[n].rotation = now[n]
		p[n].position = p[n].position.lerp(base[n] + off.get(n, Vector3.ZERO), k)
	inner.position.y = lerpf(inner.position.y, absf(sin(wphase)) * 0.05 * walk if not kind in SKIRTED else sin(t * 1.7) * 0.02, k)


func _pose_hand(want: Dictionary) -> void:
	var h: Node3D = p["hand"]
	var c := sin(t * 17.0) * walk
	var up := 0.0
	if want.has("ArmR") and want["ArmR"].x < -2.0:         # 덮치기 전에 벌떡 선다
		up = 1.0
	h.position.y = lerpf(h.position.y, 0.28 + 0.5 * up + absf(c) * 0.1, 0.2)
	h.rotation = h.rotation.lerp(Vector3(PI / 2 - 0.7 * up + c * 0.08, c * 0.12, sin(t * 11.0) * 0.12 * walk), 0.2)


# 방패를 앞으로 든 자세 (조각의 자리도 함께 옮긴다)
const BLOCK := {"Body": Vector3(0.22, 0.25, 0), "Head": Vector3(0.1, -0.2, 0), "ArmL": Vector3(-0.75, 0, -0.25), "ForeL": Vector3(0.35, 0, 0), "ArmR": Vector3(0.35, 0, -0.3), "ForeR": Vector3(-1.1, 0, 0), "LegL": Vector3(-0.4, 0, 0), "ShinL": Vector3(0.4, 0, 0), "LegR": Vector3(0.3, 0, 0), "ShinR": Vector3(0.3, 0, 0)}
const BLOCK_OFF := {"ArmL": Vector3(-0.1, 0.16, 0.16)}
const RAISE := {"Body": Vector3(-0.1, -0.45, 0), "ArmR": Vector3(-2.6, 0, -0.35), "ForeR": Vector3(-0.7, 0, 0), "ArmL": Vector3(-0.8, 0, 0), "ForeL": Vector3(-0.1, 0, 0)}
const SLASH := {"Body": Vector3(0.35, 0.55, 0), "Head": Vector3(-0.1, -0.4, 0), "ArmR": Vector3(-0.75, 0, 0.45), "ForeR": Vector3(0.5, 0, 0), "ArmL": Vector3(0.2, 0, 0.3), "LegL": Vector3(-0.5, 0, 0), "LegR": Vector3(0.4, 0, 0)}
