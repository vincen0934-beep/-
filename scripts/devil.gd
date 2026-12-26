class_name Devil
extends Node3D
## 맞은편 괴물 "Vespers": 뼈대 자세, 두 팔 IK, 표정(셰이프키), 상황별 변칙 행동.
## 감정의 종류와 세기는 stage.gd 의 DevilMind 의 emo_kind / emo_step 을 읽고, "무엇을 할지"는 여기서 확률로 고른다.
## 모델은 Vespers_II_ReRig.blend 를 tools/blender_export.py 의 vespers 모드로 내보낸 models/vespers.glb.
## 손가락: 손바닥뼈(palm_*) 위에 마디 셋(*_01, *_02, *_03). 쥘수록 손바닥이 오목해지고 엄지는 손바닥 앞으로 돌아온다.
## 손톱 끝은 탁자 면을 뚫지 않고 그 위에 얹힌다 (_fingers).

const SCALE := 0.53                        # 몸집
const SEAT := Vector3(0.0, 0.26, -1.58)      # 뼈대 hips 가 놓이는 자리
const HEAD_SCALE := 0.455 / SCALE          # 몸집을 바꿔도 얼굴 크기는 그대로 (0.322 = 얼굴의 실제 크기)
const BODY := 0.38 / 0.298                # 처음 몸집에 비해 몇 배인지 (손 자리 계산용)
const TABLE_Y := 0.73
const SHAPES := ["JawOpen", "Smile", "Snarl", "Brow", "Squint", "Nostril", "EyesWide", "UpperLip"]

# 표정 묶음: 같은 감정이라도 매번 다른 얼굴이 나오게 여러 벌을 둔다
const FACES := {
	"neutral": [
		{},
		{"Smile": 0.18, "Squint": 0.2},
		{"Brow": 0.25, "Squint": 0.3},
		{"EyesWide": 0.5},
	],
	"joy": [
		{"Smile": 1.0, "EyesWide": 0.23},                                   # 활짝 웃음
		{"Smile": 0.7, "Squint": 0.6, "Brow": 0.25},                        # 비열한 웃음
		{"Smile": 1.0, "EyesWide": 1.0, "UpperLip": 0.3},                   # 광기
		{"JawOpen": 0.75, "Smile": 0.5, "EyesWide": 0.8, "UpperLip": 0.45}, # 폭소
	],
	"anger": [
		{"Snarl": 1.0, "Brow": 1.0, "Squint": 0.56, "Nostril": 1.0, "UpperLip": 0.35},               # 이를 드러냄
		{"JawOpen": 0.09, "Snarl": 0.83, "Brow": 1.0, "Squint": 0.8, "Nostril": 0.6, "UpperLip": 0.6}, # 이를 갊
		{"Brow": 1.0, "Squint": 0.7, "Nostril": 0.8, "Snarl": 0.25},                                 # 입 다물고 노려봄
		{"JawOpen": 0.75, "Smile": 0.0, "Snarl": 0.8, "Brow": 1.0, "Squint": 0.34, "Nostril": 1.0, "UpperLip": 1.0}, # 포효
	],
}
# 행동 고르기 확률 (감정, 세기 구간별). 손을 거의 안 쓰는 행동(still, sway)이 늘 섞여 있다
const ACTIONS := {
	"neutral": {"still": 4.0, "drum": 1.4, "sway": 1.6, "tilt": 1.6, "peer": 1.8, "tap_nail": 1.4, "crawl": 0.9, "steeple": 1.2, "stretch": 0.9},
	"joy_lo": {"still": 3.0, "sway": 1.6, "drum": 1.2, "tilt": 1.6, "beckon": 1.4, "cheer": 1.0, "cheer_one": 0.8, "peer": 1.4, "rub": 1.3, "wag": 1.0, "crawl": 0.8, "steeple": 1.0},
	"joy_hi": {"cheer": 4.0, "cheer_one": 1.0, "slap": 1.4, "still": 2.6, "sway": 0.8, "beckon": 1.0, "peer": 1.2, "wag": 1.0, "rub": 0.8, "pinch": 0.8},
	"anger_lo": {"still": 3.0, "heave": 2.4, "clench": 1.8, "claw": 1.6, "slam_one": 1.4, "sway": 0.6, "peer": 1.8, "tap_nail": 1.4, "knock": 1.6, "stretch": 1.2, "pinch": 0.6},
	"anger_hi": {"slam_both": 3.0, "slam_one": 2.4, "heave": 2.4, "roar": 1.6, "clench": 1.3, "still": 1.8, "claw": 0.8, "knock": 1.2, "pinch": 1.4},
}
const DURATION := {"still": 4.0, "sway": 4.6, "drum": 3.4, "tilt": 4.2, "peer": 4.6, "cheer": 4.8, "cheer_one": 3.8,
	"slap": 3.8, "beckon": 3.8, "heave": 4.4, "clench": 3.6, "claw": 3.6, "slam_one": 2.4, "slam_both": 2.6, "roar": 3.4,
	"tap_nail": 3.6, "rub": 3.4, "wag": 3.0, "crawl": 4.4, "knock": 3.0, "pinch": 4.0, "steeple": 4.8, "stretch": 4.2}
const TWO_HANDED := ["steeple"]               # 오른손이 무언가를 쥐고 있으면 하지 않는다

# 손가락 순서: 0 검지 1 중지 2 약지 3 새끼 4 엄지 (뼈 이름 palm_<이름>_L, <이름>_01_L ...)
const FINGERS := ["index", "middle", "ring", "pinky", "thumb"]
const FLEX := [Vector3(0.80, 1.10, 0.62), Vector3(0.83, 1.14, 0.64), Vector3(0.86, 1.17, 0.66), Vector3(0.90, 1.22, 0.68), Vector3(0.50, 0.42, 0.30)]
const FAN := [0.21, 0.06, -0.08, -0.25, 0.31]
const CUP := [0.0, 0.05, 0.11, 0.18, 0.0]     # 쥘수록 손바닥뼈가 손바닥 쪽으로 말린다 (새끼 쪽이 더)
# 끝마디 뿌리에서 손톱 끝까지 (뼈대 공간). 블렌더 파일에서 왼손 약지와 새끼가 오른손보다 짧게 만들어져 있어 따로 둔다
const CLAW_L := [Vector3(-0.029, -0.159, -0.12), Vector3(-0.03, -0.158, -0.121), Vector3(-0.02, -0.115, -0.085), Vector3(-0.004, -0.084, -0.052), Vector3(-0.005, -0.125, -0.036)]
const CLAW_R := [Vector3(0.01, -0.158, -0.124), Vector3(0.007, -0.158, -0.124), Vector3(0.012, -0.143, -0.132), Vector3(0.007, -0.119, -0.093), Vector3(0.003, -0.124, -0.036)]
const RELAX := [0.10, 0.17, 0.24, 0.32, 0.16]   # 힘을 뺀 손: 새끼로 갈수록 더 굽는다
const LAG := [0.85, 0.95, 1.1, 1.3, 1.0]        # 손가락마다 다른 무게
const HOLDS := {                                # hold 로 부를 때의 손 모양
	"grab": {"f": [0.1, 0.12, 0.16, 0.22, 0.2], "spread": 0.8, "oppose": 0.0, "hook": 0.55, "pitch": 0.95},
	"fist": {"f": [1.08, 1.12, 1.14, 1.16, 1.0], "spread": 0.0, "oppose": 0.8, "hook": 0.0, "pitch": 1.75},
	"open": {"f": [-0.18, -0.12, -0.1, -0.14, -0.3], "spread": 1.2, "oppose": 0.0, "hook": 0.0, "pitch": 1.2},
	"point": {"f": [0.04, 0.95, 1.04, 1.1, 0.8], "spread": 0.0, "oppose": 0.7, "hook": 0.0, "pitch": 0.75},
	"scratch": {"f": [0.1, 0.14, 0.34, 0.5, 0.3], "spread": 0.5, "oppose": 0.2, "hook": 0.5, "pitch": 0.95},
	"palm": {"f": [-0.12, -0.08, -0.08, -0.12, -0.2], "spread": 1.1, "oppose": 0.0, "hook": 0.2, "pitch": 1.1},
	"reach": {"f": [0.12, 0.16, 0.22, 0.3, 0.2], "spread": 0.7, "oppose": 0.0, "hook": 0.2, "pitch": -0.05},
	"clutch": {"f": [0.78, 0.82, 0.86, 0.9, 0.62], "spread": 0.0, "oppose": 0.6, "hook": 0.0, "pitch": 0.15},
	"show": {"f": [1.0, 1.04, 1.08, 1.1, 0.72], "spread": 0.0, "oppose": 0.6, "hook": 0.0, "pitch": 1.45, "roll": 1.35},      # 엄지를 위로, 인형을 쥐듯
	"cock": {"f": [1.0, 1.04, 1.08, 1.1, 0.72], "spread": 0.0, "oppose": 0.6, "hook": 0.0, "pitch": 2.5, "roll": 0.9},
	"spear": {"f": [0.0, 0.0, 0.02, 0.05, 0.6], "spread": -0.7, "oppose": 0.8, "hook": 0.0, "pitch": 0.95},
	"cocked": {"f": [0.95, 1.0, 1.06, 1.1, 0.7], "spread": 0.0, "oppose": 0.9, "hook": 0.0, "pitch": 0.75},      # 튕기기: 엄지에 검지를 건다
	"flick": {"f": [-0.1, 0.95, 1.04, 1.1, 0.3], "spread": 0.0, "oppose": 0.2, "hook": 0.0, "pitch": 0.75},
	"rake": {"f": [0.05, 0.08, 0.12, 0.18, 0.1], "spread": 0.9, "oppose": 0.0, "hook": 0.7, "pitch": 0.9},
}

signal slammed(strength: float)

var g
var t := 0.0
var rng := RandomNumberGenerator.new()
var skel: Skeleton3D
var face: MeshInstance3D
var shape_idx := {}
var shape_val := {}
var eye_mat: StandardMaterial3D

var idx := {}
var parent_of: PackedInt32Array
var rest_b: Array = []                      # 뼈의 기본 방향 (뼈대 공간)
var rest_o: Array = []
var local_d := {}                           # 뼈 이름 -> 부모에 더하는 회전
var global_d := {}                          # 뼈 이름 -> 뼈대 공간 회전을 직접 지정
var now_d: Array = []
var now_o: Array = []

# 행동
var mood := "neutral"
var act := "still"
var act_t := 0.0
var act_dur := 1.0
var act_side := "R"
var act_amp := 1.0
var act_speed := 1.0
var recent: Array = []
var hit_done := false
var face_pose := {}
var face_kind := "neutral"
var face_t := 0.0
var blink_t := 2.0
var joy_a := 0.0
var anger_a := 0.0
var look := Vector2.ZERO
var lean := 0.3
var roll := 0.0
var shrug := {"L": 0.0, "R": 0.0}
var vel := {}                               # 스프링 속도 (움직임에 무게를 준다)
var hands := {}                             # L/R -> {pos, pitch, yaw, roll}
var fing := {}                              # L/R -> 손가락 상태 (_new_fingers)
var tick := {}                              # L/R -> 가끔 저절로 까딱이는 손가락 {k, t, next, amp}
var tip_at := {}                            # L/R -> 검지 손톱 끝 (세상 자리)
var beckon_one := false
var beats := 0                              # 이번 행동에서 소리를 낸 박자 수

var reach := 0.0                            # 3막 보스: 탁자 위로 몸을 내민 정도
var hold = null                             # 오른손이 갈 자리. 없으면 null
var bow := 0.0                              # 탁자 아래를 들여다보려 숙인 정도
var hold_pose := "grab"                     # HOLDS
var hold_tm := 0.09                         # 따라가는 묵직함
var hold_tip := false                       # 손목이 아니라 검지 손톱 끝을 hold 에 맞춘다
var hold_l = null                           # 3막 보스: 왼손이 짚을 자리. 없으면 null
var tell := ""                              # 말하면서 보이는 몸짓. "none" = 꼼짝 않고 숨긴다, "" = 평소처럼
var forced_face := {}                       # 연출이 정한 표정 (비어 있으면 평소대로)
var lunge := 0.0                            # 3막 보스: 얼굴을 판 위로 들이미는 정도 0~1
var lunge_to := Vector3.ZERO                # 얼굴이 닿을 곳 (세계 좌표)
var lunge_from := Vector3.ZERO              # 들이밀기 시작할 때의 얼굴 자리
var maw: DevilMaw                           # 죽음 연출: 초점 없는 눈, 송곳니, 목구멍
var eating := false                         # 잡아먹는 중
var bite_near := 0.0                        # 얼굴이 bite_at 까지 다가온 정도 0~1
var bite_at := Vector3.ZERO                 # 먹히는 사람의 눈 (세상 자리)
var bite_pt := Vector3(0, 4.87, 1.25)       # 그 눈이 놓일 머리 안의 자리 (뼈대 좌표). z 가 0.8 보다 작으면 입안이다
var bite_grab := 0.0                        # 두 손이 얼굴 양옆을 움켜쥐는 정도
var tilt := 0.0                             # 고개를 옆으로 꺾은 정도
var fang := 0.0
var hidden_face := {}                       # 잡아먹는 동안 갈아 끼운 얼굴 조각 -> 원래 재질
var fur_mat: Material
var body: MeshInstance3D
var key: OmniLight3D
var base_pos := Vector3.ZERO
var cue_mat: ShaderMaterial                # 3막 보스의 공격 신호: 손 둘레만 빛난다
var arms: MeshInstance3D


func setup(game) -> void:
	g = game
	rng.randomize()
	position = SEAT - Vector3(0, 2.35, 0) * SCALE
	base_pos = position
	scale = Vector3.ONE * SCALE
	var scn: Node3D = load("res://models/vespers.glb").instantiate()
	add_child(scn)
	skel = scn.find_children("*", "Skeleton3D", true, false)[0]
	face = scn.find_child("VesperFace", true, false)
	body = scn.find_child("VesperBody", true, false)
	body.mesh = Stage.light_mesh("VesperBody", body.mesh)
	body.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF      # 등불 밖이라 보이는 그림자가 없다
	var fur := StandardMaterial3D.new()
	fur.vertex_color_use_as_albedo = true
	fur.roughness = 0.6
	fur.metallic_specular = 0.25
	fur.cull_mode = BaseMaterial3D.CULL_DISABLED
	body.set_surface_override_material(0, fur)
	arms = scn.find_child("VesperHands", true, false)
	var skin: StandardMaterial3D = arms.mesh.surface_get_material(0).duplicate()
	skin.vertex_color_use_as_albedo = true      # 블렌더의 풍화(Weathering) 얼룩
	skin.roughness = 1.0
	skin.metallic_specular = 0.3
	arms.set_surface_override_material(0, skin)
	for m in [body, face, arms]:
		m.layers = 3                             # 2번 층: 괴물 전용 조명
		m.extra_cull_margin = 2.0
	body.layers = 2                              # 등불은 털에 닿지 않는다 (stage.gd 의 NO_LAMP)
	for s in SHAPES:
		shape_idx[s] = face.find_blend_shape_by_name(s)
		shape_val[s] = 0.0
	for s in face.mesh.get_surface_count():
		var src := face.mesh.surface_get_material(s)
		if src and src.resource_name == "F_Vitreous":
			eye_mat = src.duplicate()
			eye_mat.emission_enabled = true
			face.set_surface_override_material(s, eye_mat)
	parent_of.resize(skel.get_bone_count())
	for i in skel.get_bone_count():
		idx[skel.get_bone_name(i)] = i
		parent_of[i] = skel.get_bone_parent(i)
		var r := skel.get_bone_global_rest(i)
		rest_b.append(r.basis.orthonormalized())
		rest_o.append(r.origin)
		now_d.append(Basis.IDENTITY)
		now_o.append(r.origin)
	skel.set_bone_pose_scale(idx["head"], Vector3.ONE * HEAD_SCALE)
	# 앉은 자세: 허벅지는 앞으로, 정강이는 아래로
	for s in ["L", "R"]:
		local_d["thigh_" + s] = Basis(Vector3.RIGHT, -1.35)
		local_d["shin_" + s] = Basis(Vector3.RIGHT, 1.35)
		hands[s] = {"pos": _rest_hand(s), "pitch": 1.45, "yaw": 0.0, "roll": 0.0}
		fing[s] = _new_fingers()
		tick[s] = {"k": 1, "t": 9.0, "next": rng.randf_range(1.0, 3.0), "amp": 0.3}
		tip_at[s] = to_world(_rest_hand(s))
	# 얼굴이 어둠에 묻히지 않게 괴물에게만 닿는 약한 빛
	key = OmniLight3D.new()
	key.top_level = true
	key.position = Vector3(-0.5, 1.95, -0.35)
	key.light_color = Color(1, 0.84, 0.7)
	key.light_energy = 0.55
	key.omni_range = 2.4
	key.light_cull_mask = 2
	add_child(key)
	maw = DevilMaw.new()
	maw.setup(skel, skel.get_bone_global_rest(idx["head"]))
	_pick_action()


func _sx(s: String) -> float:
	return 1.0 if s == "L" else -1.0           # 괴물의 왼손은 화면 오른쪽


# 자세의 손 자리는 예전 작은 탁자 기준으로 맞춰져 있어서, 이 방의 큰 탁자 자리로 옮긴다
func to_world(p: Vector3) -> Vector3:
	return Vector3(p.x * 1.32, 1.14 + (p.y - TABLE_Y) * 1.4, -1.0 + (p.z + 0.52) * 1.4)


func from_world(p: Vector3) -> Vector3:
	return Vector3(p.x / 1.32, (p.y - 1.14) / 1.4 + TABLE_Y, (p.z + 1.0) / 1.4 - 0.52)


func _rest_hand(s: String) -> Vector3:
	return Vector3(_sx(s) * 0.33 * lerpf(1.0, BODY, 0.7), TABLE_Y + 0.05 * BODY, -0.52)


## 3막 보스의 공격 신호. s: L/R 손, amount: 세기 (0 이면 끔), c: 빛깔, p: 빛날 자리
func cue_glow(s: String, amount: float, c: Color, p: Vector3) -> void:
	if cue_mat == null:
		if amount <= 0.0:
			return
		cue_mat = Figure.cue_mat()
		cue_mat.set_shader_parameter("near", 0.34)
		cue_mat.set_shader_parameter("base", 0.35)
		arms.material_overlay = cue_mat
	var k := "" if s == "L" else "_b"
	cue_mat.set_shader_parameter("amount" + k, amount)
	cue_mat.set_shader_parameter("col" + k, c)
	cue_mat.set_shader_parameter("at" + ("_a" if s == "L" else "_b"), p)


func face_glow(amount: float) -> void:     # 3페이지: 불을 뿜기 전에 얼굴이 붉어진다
	if eating:
		return
	if amount <= 0.01:
		face.material_overlay = null
		return
	if face.material_overlay == null:
		face.material_overlay = Figure.cue_mat()
	face.material_overlay.set_shader_parameter("amount", amount)


func cue_clear() -> void:
	if not eating:
		face.material_overlay = null
	if cue_mat:
		arms.material_overlay = null
		cue_mat = null


# 오른손을 p 로 부른다. pose 는 HOLDS, tip 이면 검지 손톱 끝이 p 에 닿는다
func hold_at(p: Vector3, pose := "grab", tm := 0.09, tip := false) -> void:
	hold = p
	hold_pose = pose
	hold_tm = tm
	hold_tip = tip


func release() -> void:
	hold = null
	hold_pose = "grab"
	hold_tm = 0.09
	hold_tip = false


func _new_fingers() -> Dictionary:
	return {"f": RELAX.duplicate(), "g": RELAX.duplicate(), "lift": [0.0, 0.0, 0.0, 0.0, 0.0], "fix": [0.0, 0.0, 0.0, 0.0, 0.0], "spread": 0.2, "oppose": 0.1, "hook": 0.15, "plant": 1.0, "cup": 0.0}


# 끝마디 뿌리에서 손톱 끝까지
static func claw_of(k: int, s: String) -> Vector3:
	return CLAW_L[k] if s == "L" else CLAW_R[k]


# 박자에 맞춰 한 번씩만 소리를 낸다 (i: 지금까지 몇 번째 박자인지)
func _beat(i: int, n: String, vol := 0.0, pitch := 1.0) -> void:
	if i <= beats:
		return
	beats = i
	if g.mode != "title" and g.has_run and tell == "":
		g.sfx.play(n, vol, pitch * rng.randf_range(0.93, 1.07))


# 오른손에 쥔 것의 자리와 방향. 위(Y)는 엄지 쪽
func grip() -> Transform3D:
	var h: int = idx["hand_R"]
	var b: Basis = now_d[h]
	var up := (b * Vector3.RIGHT).normalized()
	var z := Vector3.BACK if absf(up.z) < 0.8 else Vector3.DOWN
	z = (z - up * z.dot(up)).normalized()
	return Transform3D(Basis(up.cross(z), up, z), skel.global_transform * (now_o[h] + b * Vector3(0.0, -0.36, -0.13)))


func head_world() -> Vector3:
	return skel.global_transform * (now_o[idx["head"]] + now_d[idx["head"]] * Vector3(0, 0.15, 0.4))


# 거짓말 버릇(mind.gd 의 TELLS) 을 시작한다. 정해진 몸짓만 하고 다른 행동은 섞지 않는다
func set_tell(k: String) -> void:
	if k == tell:
		return
	tell = k
	_pick_action()


# ================================================================ 행동 고르기
func _mood_now() -> String:
	if g.mode == "title" or g.emo_step <= 0:
		return "neutral"
	return g.emo_kind + ("_hi" if g.emo_step >= 4 else "_lo")


func _pick_action() -> void:
	if tell != "":
		start_action(tell if tell in ["drum", "tilt", "claw"] else "still")
		return
	var table: Dictionary = ACTIONS[mood]
	var total := 0.0
	var w := {}
	for a in table:
		# 방금 한 행동은 잘 안 고른다
		w[a] = float(table[a]) * (0.08 if recent.has(a) else 1.0)
		total += w[a]
	var r := rng.randf() * total
	for a in w:
		r -= w[a]
		if r <= 0.0:
			start_action(a)
			return
	start_action("still")


func start_action(a: String) -> void:
	if hold != null and a in TWO_HANDED:
		a = "still"
	act = a
	beats = 0
	act_t = 0.0
	act_dur = float(DURATION[a]) * rng.randf_range(0.9, 1.3)
	act_side = "L" if rng.randf() < 0.5 or hold != null else "R"
	act_amp = rng.randf_range(0.7, 1.2)
	act_speed = rng.randf_range(0.85, 1.1)
	hit_done = false
	beckon_one = rng.randf() < 0.5
	recent.append(a)
	if recent.size() > 2:
		recent.pop_front()
	_pick_face()
	_voice(a)


# 행동에 어울리는 목소리
func _voice(a: String) -> void:
	if g.mode == "title" or not g.has_run or tell != "":
		return
	if a == "roar":
		g.sfx.say("growl", 0.0, rng.randf_range(0.92, 1.05))
	elif a == "heave":
		g.sfx.say("breath", 0.0, rng.randf_range(0.9, 1.05))
	elif a == "slam_both" or a == "clench":
		g.sfx.say("growl", -6.0, rng.randf_range(1.0, 1.12))
	elif a in ["cheer", "cheer_one", "slap", "beckon"] and rng.randf() < 0.75:
		g.sfx.say("chuckle", 0.0, rng.randf_range(0.94, 1.05))
	if a == "claw":                          # 손톱이 나무를 긁는 소리
		g.sfx.play_later("claw", 0.5, 0.0, rng.randf_range(0.85, 1.0))
	elif a in ["peer", "tilt", "sway", "heave"] and rng.randf() < 0.6:
		g.sfx.play_later("creak", 0.6, 0.0, rng.randf_range(0.75, 1.0))      # 몸무게에 의자가 삐걱


func _pick_face() -> void:
	if tell != "":                               # 속마음을 숨긴 얼굴. "grin" 만 이를 드러낸다
		face_kind = "neutral"
		face_pose = {"Smile": 1.0, "EyesWide": 0.35, "UpperLip": 0.35} if tell == "grin" else {}
		face_t = 3.0
		return
	face_kind = "neutral" if mood == "neutral" else mood.get_slice("_", 0)
	var list: Array = FACES[face_kind]
	var k := rng.randi() % list.size()
	# 크게 벌린 입(마지막 표정)은 감정이 셀 때만
	if k == 3 and mood.ends_with("_lo"):
		k = rng.randi() % 3
	if act == "roar" or act == "slap":
		k = 3
	face_pose = list[k]
	face_t = rng.randf_range(2.4, 5.0)


# ================================================================ 매 프레임
func update(delta: float, look_target: Vector3) -> void:
	t += delta
	var lv := float(g.emo_step) / 5.0
	joy_a = move_toward(joy_a, lv if g.emo_kind == "joy" else 0.0, delta * 1.4)
	anger_a = move_toward(anger_a, lv if g.emo_kind == "anger" else 0.0, delta * 1.4)
	var m := _mood_now()
	act_t += delta
	if m != mood:
		mood = m
		_pick_action()                           # 상황이 바뀌면 바로 반응
	elif act_t >= act_dur:
		_pick_action()
	face_t -= delta
	if face_t <= 0.0:
		_pick_face()                             # 몸은 그대로인데 표정만 바뀌기도 한다
	_pose(delta, look_target)
	if not eating:                               # 잡아먹을 때의 자리는 _pose 가 정한다
		position = base_pos + (lunge_to - lunge_from) * lunge if lunge > 0.0 else base_pos
	_update_face(delta)
	if eating:
		var hd: Basis = now_d[idx["head"]] * Basis.from_scale(Vector3.ONE * HEAD_SCALE)
		maw.update(delta, shape_val["JawOpen"], fang, Transform3D(hd, now_o[idx["head"]] - hd * rest_o[idx["head"]]).affine_inverse())
		body.visible = bite_near < 1.0 or bite_pt.z > 0.85      # 입안에서는 털이 목구멍을 뚫고 보이지 않게


# 뼈대의 쉬는 자세 좌표로 적은 머리의 한 점이 지금 세상 어디에 있는가
func head_point(p: Vector3) -> Vector3:
	var h: int = idx["head"]
	return skel.global_transform * (now_o[h] + now_d[h] * ((p - rest_o[h]) * HEAD_SCALE))


# 죽음 연출의 시작: 눈의 초점이 사라지고 입안이 열린다. 다가오기, 턱, 송곳니는 main.gd 의 _devour 가 움직인다
func devour(eye: Vector3) -> void:
	eating = true
	bite_at = eye
	bite_near = 0.0
	bite_pt = Vector3(0, 4.87, 1.25)
	bite_grab = 0.0
	tilt = 0.0
	fang = 0.0
	forced_face = {"EyesWide": 0.4}
	maw.visible = true
	for s in face.mesh.get_surface_count():
		var src := face.mesh.surface_get_material(s)
		if src and maw.skins.has(src.resource_name):
			hidden_face[s] = face.get_surface_override_material(s)
			face.set_surface_override_material(s, maw.skins[src.resource_name])
	face.material_overlay = maw.gore
	fur_mat = body.get_surface_override_material(0)
	body.set_surface_override_material(0, maw.fur)


func devour_end() -> void:
	lunge = 0.0
	forced_face = {}
	position = base_pos
	if not eating:
		return
	eating = false
	act_t = act_dur                             # 멈춰 있던 몸짓을 다시 고른다
	tilt = 0.0
	bite_near = 0.0
	bite_grab = 0.0
	hold_l = null
	release()
	maw.visible = false
	body.visible = true
	body.set_surface_override_material(0, fur_mat)
	face.material_overlay = null
	for s in hidden_face:
		face.set_surface_override_material(s, hidden_face[s])
	hidden_face = {}


# 0 -> 1 -> 0 으로 부드럽게 들어갔다 나오는 값
func _env(fade := 0.7) -> float:
	return smoothstep(0.0, fade, act_t) * (1.0 - smoothstep(act_dur - fade, act_dur, act_t))


# _env 와 같지만 손가락마다 차례로 시작하고 차례로 끝난다 (n: 몇 번째)
func _wave(n: float, gap := 0.13, fade := 0.55) -> float:
	return smoothstep(0.0, fade, act_t - 0.15 - n * gap) * (1.0 - smoothstep(act_dur - fade - 0.45, act_dur - 0.45, act_t - n * gap * 0.7))


# 무거운 것이 움직이듯 천천히 출발해 천천히 멈추는 스프링 (tm 이 클수록 묵직하다)
func _damp(key: String, cur, to, tm: float, delta: float):
	var w := 2.0 / tm
	var x := w * delta
	var ex := 1.0 / (1.0 + x + 0.48 * x * x + 0.235 * x * x * x)
	var diff = cur - to
	var ve = vel.get(key, diff * 0.0)
	var tmp = (ve + diff * w) * delta
	vel[key] = (ve - tmp * w) * ex
	return to + (diff + tmp) * ex


func _pose(delta: float, look_target: Vector3) -> void:
	var e := _env()
	var at := act_t * act_speed
	var lean_to := 0.32 + anger_a * 0.12 - joy_a * 0.08 + sin(t * 0.37) * 0.03
	var roll_to := sin(t * 0.5) * 0.05
	var pitch_add := sin(t * 0.33) * 0.04
	var twist := sin(t * 0.29) * 0.05
	var rise := 0.0                              # 상체가 통째로 들썩이는 높이 (손은 책상에 그대로)
	var bob := sin(t * 0.9) * 0.035              # 숨쉬기 (어깨)
	var up := {"L": bob, "R": bob}
	var weight := 0.42                           # 손 스프링의 묵직함
	var tg := {}
	for s in ["L", "R"]:
		var p := _rest_hand(s)
		p.x += sin(t * 0.6 + _sx(s)) * 0.004
		tg[s] = {"pos": p, "pitch": 1.45 + bob * 0.5, "yaw": _sx(s) * -0.06 + sin(t * 0.41 + _sx(s)) * 0.03, "roll": 0.0}
	var a: Dictionary = tg[act_side]
	var side := _sx(act_side)
	var ft := {"L": _new_fingers(), "R": _new_fingers()}
	for s in ft:                                 # 가만히 있어도 손가락이 조금씩 산다
		var fd: Dictionary = ft[s]
		for k in 5:
			fd["f"][k] += sin(t * 0.7 + k * 1.3 + _sx(s)) * 0.03 + sin(t * 1.73 + k * 2.1) * 0.015
		fd["spread"] += sin(t * 0.47 + _sx(s) * 0.8) * 0.12
		fd["hook"] += anger_a * 0.35 + bob
	var fa: Dictionary = ft[act_side]
	var ftm := 0.2                               # 손가락 스프링

	match act:
		"sway":                                  # 손이 아주 조금만 좌우로
			for s in tg:
				tg[s]["pos"].x += sin(at * 1.1) * 0.022 * act_amp * e
				tg[s]["yaw"] += sin(at * 1.1) * 0.10 * e
				ft[s]["spread"] += 0.5 * sin(at * 1.1 + _sx(s)) * e
		"drum":
			a["pos"].y += 0.012 * e
			fa["hook"] += 0.3 * e
			fa["spread"] += 0.3 * e
			for k in 4:                          # 새끼부터 검지까지 또르르: 천천히 들고 빠르게 떨어뜨린다
				var c := fposmod(at * 1.05 - (3 - k) * 0.12, 1.0)
				fa["lift"][k] = 0.5 * act_amp * e * smoothstep(0.0, 0.34, c) * (1.0 - smoothstep(0.38, 0.47, c))
			a["roll"] = sin(at * 1.05 * TAU) * 0.035 * e
			if hold != null:                      # 건너편 절벽 위에서, 잘 보이게
				a["pos"] = a["pos"].lerp(Vector3(side * 0.50, 0.955, -0.27), e)
		"tilt":
			roll_to += side * (0.24 * act_amp if tell == "" else 0.36) * e
			fa["lift"][0] = 0.55 * _wave(0.0) * (0.75 + 0.25 * sin(at * 2.2))     # 생각하듯 검지만 들고 있다
			fa["lift"][1] = 0.14 * _wave(1.0)
		"peer":
			lean_to += 0.16 * e
			pitch_add += 0.08 * e
			roll_to += side * 0.12 * e
			for s in ft:                         # 몸을 내밀며 손톱으로 탁자를 지그시 짚는다
				ft[s]["hook"] += 0.55 * e
				ft[s]["spread"] += 0.6 * e
				tg[s]["pos"].y += 0.03 * e
		"cheer":                                 # 만세: 두 팔을 천천히 펼쳐 들고 그대로 군림하듯 멈춘다
			weight = 0.6
			for s in tg:
				var drift := sin(at * 1.1 + _sx(s) * 0.4)
				tg[s]["pos"] = tg[s]["pos"].lerp(Vector3(_sx(s) * 0.50, 1.12 + drift * 0.012, -0.58), e)
				tg[s]["pitch"] = lerp(1.45, 2.95, e)
				tg[s]["yaw"] = _sx(s) * -0.3 * e
				ft[s]["plant"] = 1.0 - e
				ft[s]["spread"] = lerpf(0.2, 1.25, _wave(2.0))
				ft[s]["hook"] = 0.12
				for k in 5:                      # 오므린 손이 새끼부터 활짝 펴지고, 물결처럼 일렁인다
					var open := _wave(4 - k if k < 4 else 2, 0.16)
					ft[s]["f"][k] = lerpf(RELAX[k] + 0.45 * e, -0.06 + 0.13 * sin(at * 2.0 - k * 0.75 + _sx(s) * 0.5), open)
				up[s] += 0.2 * e
			lean_to -= 0.05 * e
			pitch_add -= 0.06 * e
		"cheer_one":                             # 한 손을 천천히 들어 올려 멈춘다
			weight = 0.55
			a["pos"] = a["pos"].lerp(Vector3(side * 0.47, 1.12, -0.56), e)
			a["pitch"] = lerp(1.45, 2.95, e)
			fa["plant"] = 1.0 - e
			fa["spread"] = lerpf(0.2, 0.9, e)
			for k in 5:                          # 펼친 손을 새끼부터 하나씩 접어 움켜쥔다
				var sh := smoothstep(0.0, 0.5, act_t - 1.35 - (3 - k if k < 4 else 4) * 0.17) * (1.0 - smoothstep(act_dur - 0.8, act_dur - 0.2, act_t))
				fa["f"][k] = lerpf(lerpf(RELAX[k], -0.05, e), 1.08, sh)
				fa["spread"] -= 0.18 * sh
				fa["oppose"] += 0.14 * sh
			up[act_side] += 0.2 * e
			roll_to -= side * 0.08 * e
		"slap":                                  # 낮게 웃으며 책상을 느리고 무겁게 두드린다
			weight = 0.16
			for s in tg:
				var hit: float = pow(max(0.0, sin(at * 2.6 + _sx(s) * 1.57)), 2.0)
				tg[s]["pos"].y += hit * 0.10 * act_amp * e
				tg[s]["pitch"] += hit * 0.22 * e          # 손목이 먼저 오르고 손가락은 늘어져 따라온다
				ft[s]["plant"] = 1.0 - minf(1.0, hit * 3.0) * e
				ft[s]["spread"] = lerpf(0.2, 0.85, e)
				ft[s]["hook"] = 0.05
				for k in 5:
					ft[s]["f"][k] = lerpf(RELAX[k], -0.05 + 0.22 * hit, e)
			pitch_add += (-0.06 + sin(at * 2.6) * 0.03) * e
			rise = abs(sin(at * 2.6)) * 0.008 * e
		"beckon":                                # 덤벼 보라는 손짓
			weight = 0.5
			a["pos"] = a["pos"].lerp(Vector3(side * 0.30, 0.86, -0.46), e)
			a["pitch"] = lerp(1.45, 1.75 + 0.12 * sin(at * 2.6), e)
			a["roll"] = 2.75 * e                 # 손바닥을 위로 뒤집는다
			fa["plant"] = 1.0 - e
			fa["hook"] = 0.1
			fa["spread"] = 0.35 * e
			for k in 5:
				var c := 0.5 + 0.5 * sin(at * 2.6 - (3 - k) * 0.42)      # 새끼부터 차례로 까딱
				var to_f := 0.12 + 0.75 * c * c
				if beckon_one:                   # 검지 하나로만
					to_f = 0.05 + 0.85 * pow(0.5 + 0.5 * sin(at * 2.6), 2.0) if k == 0 else 1.05
				if k == 4:
					to_f = 0.75 if beckon_one else 0.15
				fa["f"][k] = lerpf(RELAX[k], to_f, _wave(3 - k if k < 4 else 1, 0.1))
			roll_to += side * 0.15 * e
		"heave":                                 # 분을 못 이겨 어깨가 들썩
			var h: float = pow(abs(sin(at * 1.9)), 1.6) * e * act_amp
			for s in up:
				up[s] += h * 0.6
			rise = h * 0.05
			lean_to += h * 0.05 + 0.04 * e
			pitch_add += 0.1 * e
			for s in tg:
				tg[s]["pos"].y += (0.02 + h * 0.01) * e
				ft[s]["hook"] += (0.42 + 0.22 * h) * e      # 숨을 몰아쉴 때마다 손톱이 탁자를 파고든다
				ft[s]["spread"] += (0.5 - 0.35 * h) * e
		"clench":                                # 주먹을 쥐고 부들부들
			for s in tg:
				tg[s]["pos"].y += lerpf(0.15, 0.09, smoothstep(1.3, 1.8, act_t)) * _env(0.3)      # 먼저 손목을 들고, 그 아래로 손가락을 말아 넣는다
				weight = 0.28
				tg[s]["pos"] += Vector3(sin(t * 31.0 + _sx(s)), absf(sin(t * 27.0)), 0) * 0.0025 * e
				ft[s]["plant"] = 1.0 - e
				ft[s]["oppose"] = 0.9 * _wave(4.0)
				ft[s]["hook"] = 0.0
				ft[s]["spread"] = 0.2 * (1.0 - e)
				for k in 5:                      # 새끼부터 말아 쥐고 엄지로 덮는다. 꽉 쥔 손가락이 떨린다
					var c := _wave((3 - k if k < 4 else 4) + 2.0, 0.12, 0.5)
					ft[s]["f"][k] = lerpf(RELAX[k], 1.12 + 0.03 * sin(t * 34.0 + k * 1.9), c)
			lean_to += 0.08 * e
			pitch_add += 0.1 * e
		"claw":                                  # 손톱으로 책상을 긁는다
			var d := smoothstep(0.1, 0.85, act_t / act_dur)
			a["pos"] += Vector3(-side * 0.05, 0.012, lerp(0.16, -0.02, d) * e)
			if hold != null:
				a["pos"] = a["pos"].lerp(Vector3(side * 0.50, 0.95, lerpf(-0.18, -0.36, d)), e)
			a["pos"].y += 0.02 * e
			a["pitch"] -= 0.12 * e
			fa["spread"] = lerpf(0.2, lerpf(1.1, 0.1, d), e)       # 활짝 벌려 박고, 긁으며 오므린다
			fa["hook"] = lerpf(0.15, lerpf(0.35, 1.0, d), e)
			for k in 4:                          # 손톱이 나뭇결에 걸려 하나씩 튄다
				fa["lift"][k] = 0.09 * e * maxf(0.0, sin(at * 9.0 + k * 2.3)) * smoothstep(0.2, 0.3, act_t / act_dur) * (1.0 - smoothstep(0.75, 0.85, act_t / act_dur))
			roll_to -= side * 0.1 * e
		"roar":
			lean_to += 0.08 * e
			pitch_add += (-0.22 + sin(t * 23.0) * 0.012) * e
			for s in tg:
				up[s] += 0.25 * e
				tg[s]["pos"] += Vector3(_sx(s) * 0.05, 0.0, 0.05) * e
				tg[s]["pos"].y += 0.045 * e
				ft[s]["spread"] = lerpf(0.2, 1.3, e)
				ft[s]["hook"] = lerpf(0.15, 1.05 + 0.06 * sin(t * 23.0), e)
		"tap_nail":                              # 검지 손톱 하나로 탁, 탁. 기다리기 지루하다는 듯
			var c := fposmod(at * 1.9, 1.0)
			a["pos"].y += 0.012 * e
			fa["hook"] += 0.35 * e
			fa["lift"][0] = 0.62 * e * smoothstep(0.0, 0.6, c) * (1.0 - smoothstep(0.62, 0.7, c))   # 천천히 들고 단번에
			for k in [1, 2, 3]:
				fa["f"][k] += (0.18 + 0.06 * k) * e                 # 나머지는 살짝 말아 둔다
			fa["lift"][1] = 0.08 * fa["lift"][0]
			a["roll"] = -side * 0.06 * e
			if e > 0.5:
				_beat(int(at * 1.9 + 0.32), "tick_step", 9.0, 1.6)
		"rub":                                   # 엄지로 손가락 끝을 비빈다. 탐욕스러운 손짓
			weight = 0.5
			a["pos"] = a["pos"].lerp(Vector3(side * 0.30, 0.86, -0.47), e)
			a["pitch"] = lerp(1.45, 1.95, e)
			a["roll"] = 1.25 * e                 # 엄지가 위로
			fa["plant"] = 1.0 - e
			fa["spread"] = 0.15
			fa["hook"] = 0.05
			fa["oppose"] = lerpf(0.1, 1.0, e)
			var rb := sin(at * 9.0)
			fa["f"][0] = lerpf(RELAX[0], 0.58 + 0.05 * rb, e)
			fa["f"][1] = lerpf(RELAX[1], 0.66 - 0.04 * rb, e)
			fa["f"][2] = lerpf(RELAX[2], 0.95, e)
			fa["f"][3] = lerpf(RELAX[3], 1.05, e)
			fa["f"][4] = lerpf(RELAX[4], 0.45 + 0.28 * rb, e)    # 엄지가 검지와 중지 끝을 오간다
			roll_to += side * 0.06 * e
		"wag":                                   # 검지를 세우고 좌우로 까딱. 안 되지, 하는 듯
			weight = 0.45
			a["pos"] = a["pos"].lerp(Vector3(side * 0.28, 0.98, -0.50), e)
			a["pitch"] = lerp(1.45, 2.75, e)
			a["roll"] = 0.25 * e
			a["yaw"] += sin(at * 6.2) * 0.32 * smoothstep(0.6, 1.0, act_t) * e
			fa["plant"] = 1.0 - e
			fa["spread"] = 0.0
			fa["hook"] = 0.0
			fa["oppose"] = 0.8 * e
			var to_f := [-0.05, 1.05, 1.12, 1.16, 0.85]
			for k in 5:
				fa["f"][k] = lerpf(RELAX[k], to_f[k], _wave(0.0 if k == 0 else 3.0 - k * 0.5, 0.1))
			roll_to -= side * 0.08 * e
			pitch_add -= 0.04 * e
		"crawl":                                 # 손가락 끝으로 탁자 위를 기어 다가왔다가 돌아간다
			weight = 0.6
			var go := smoothstep(0.0, 0.45, act_t / act_dur) * (1.0 - smoothstep(0.6, 1.0, act_t / act_dur))
			a["pos"] += Vector3(-side * 0.04, 0.035, 0.2) * go
			a["pitch"] -= 0.15 * e
			fa["hook"] = lerpf(0.15, 0.75, e)
			fa["spread"] = lerpf(0.2, 0.75, e)
			fa["cup"] = 0.5 * e
			for k in 5:                          # 다리처럼 하나씩 번갈아 든다
				fa["lift"][k] = 0.32 * e * maxf(0.0, sin(at * 7.0 + [0.0, 3.1, 1.6, 4.7, 2.3][k]))
			if go > 0.05 and go < 0.95:
				_beat(int(at * 7.0 / PI), "tick_step", 2.0, 2.2)
		"knock":                                 # 주먹 마디로 탁자를 똑, 똑, 똑
			weight = 0.2
			var fist := _wave(0.0, 0.0, 0.45)
			var r := clampf((act_t - 0.85) / 1.25, 0.0, 1.0)
			var hit := 0.0
			if r > 0.0 and r < 1.0:
				hit = pow(maxf(0.0, sin(r * 3.0 * PI)), 0.7)
				_beat(int(r * 3.0 + 0.5), "slam", -18.0, 1.9)
			a["pos"].y += (0.075 + 0.07 * hit) * fist
			a["pos"].z += 0.03 * fist
			a["pitch"] += 0.25 * fist
			fa["plant"] = 1.0 - fist
			fa["oppose"] = 0.9 * fist
			fa["hook"] = 0.0
			fa["spread"] = 0.0
			fa["cup"] = 0.6 * fist
			for k in 5:
				fa["f"][k] = lerpf(RELAX[k], 1.12, clampf(fist * 1.4 - (3 - k if k < 4 else 3) * 0.1, 0.0, 1.0))
			lean_to += 0.05 * e
		"pinch":                                 # 엄지와 검지로 무언가를 짓누르듯 천천히 오므린다
			weight = 0.55
			var sq := smoothstep(0.9, act_dur - 0.9, act_t)
			var shake := sin(t * 33.0) * 0.02 * sq
			a["pos"] = a["pos"].lerp(Vector3(side * 0.20, 0.97, -0.38), e)
			a["pitch"] = lerp(1.45, 2.05, e)
			a["roll"] = 1.35 * e
			fa["plant"] = 1.0 - e
			fa["spread"] = lerpf(0.2, 0.9 * (1.0 - sq), e)
			fa["hook"] = 0.0
			fa["oppose"] = lerpf(0.1, 1.1, e)
			fa["f"][0] = lerpf(RELAX[0], lerpf(0.05, 0.62, sq) + shake, e)
			fa["f"][4] = lerpf(RELAX[4], lerpf(0.05, 0.55, sq) + shake, e)
			for k in [1, 2, 3]:
				fa["f"][k] = lerpf(RELAX[k], 1.1, _wave(4.0 - k, 0.12))
			lean_to += 0.06 * sq * e
			pitch_add += 0.05 * sq * e
		"steeple":                               # 두 손 끝을 맞대고 손가락으로 서로를 톡톡
			weight = 0.6
			lean_to += 0.05 * e
			for s in tg:
				var sxs := _sx(s)
				tg[s]["pos"] = tg[s]["pos"].lerp(Vector3(sxs * 0.10, TABLE_Y + 0.17, -0.47), e)
				tg[s]["pitch"] = lerp(1.45, 2.45, e)
				tg[s]["yaw"] = lerpf(tg[s]["yaw"], sxs * 0.55, e)
				tg[s]["roll"] = -1.3 * e         # 손바닥이 서로 마주 본다
				ft[s]["plant"] = 1.0 - e
				ft[s]["spread"] = lerpf(0.2, 0.55, e)
				ft[s]["hook"] = 0.0
				ft[s]["oppose"] = 0.3 * e
				for k in 5:
					var tp := maxf(0.0, sin(at * 3.4 - k * 0.9)) if k < 4 else 0.0
					ft[s]["f"][k] = lerpf(RELAX[k], 0.18 + 0.32 * tp * smoothstep(1.2, 1.8, act_t), e)
			pitch_add += 0.06 * e
		"stretch":                               # 손가락을 활짝 젖혔다가 하나씩 갈고리처럼 말아 쥔다
			weight = 0.4
			for s in tg:
				var sxs := _sx(s)
				var ph := act_t - (0.0 if s == act_side else 0.35)
				tg[s]["pos"].y += 0.06 * e
				tg[s]["pitch"] = lerp(1.45, 1.2, e)
				ft[s]["plant"] = 1.0 - e
				var wide := smoothstep(0.2, 0.9, ph) * (1.0 - smoothstep(1.6, 2.1, ph))
				ft[s]["spread"] = lerpf(0.2, 1.45, wide * e)
				ft[s]["cup"] = -0.4 * wide
				for k in 5:                      # 새끼부터 하나씩 굽어 손톱을 세운다
					var c := smoothstep(0.0, 0.3, ph - 1.7 - (3 - k if k < 4 else 4) * 0.14) * (1.0 - smoothstep(act_dur - 0.9, act_dur - 0.3, act_t))
					ft[s]["f"][k] = lerpf(lerpf(RELAX[k], -0.25, wide), 0.55, c * e)
					ft[s]["lift"][k] = 0.0
				ft[s]["hook"] = lerpf(0.15, 1.1, smoothstep(1.8, 2.6, ph) * e)
				tg[s]["roll"] = sxs * 0.0
				up[s] += 0.05 * wide * e
		"slam_one", "slam_both":
			# 들어올림 -> 잠깐 멈춤 -> 내려침
			var both := act == "slam_both"
			var lift := smoothstep(0.0, 1.0, act_t)
			weight = 0.3
			if act_t > 1.35:                     # 치켜든 채 노려보다가 단번에
				lift = 1.0 - clamp((act_t - 1.35) / 0.08, 0.0, 1.0)
				weight = 0.045
			for s in tg:
				if not both and s != act_side:
					continue
				tg[s]["pos"] = tg[s]["pos"].lerp(Vector3(_sx(s) * 0.36, 1.17, -0.56), lift)
				tg[s]["pitch"] = lerp(1.45, 2.4, lift)
				var fist := smoothstep(0.0, 0.6, act_t) * (1.0 - smoothstep(1.75, 2.45, act_t))
				ft[s]["plant"] = 1.0 - fist
				ft[s]["oppose"] = 0.9 * fist
				ft[s]["hook"] = 0.15 * (1.0 - fist)
				ft[s]["spread"] = lerpf(0.9 if act_t > 1.5 else 0.2, 0.0, fist)
				for k in 5:
					ft[s]["f"][k] = lerpf(RELAX[k], 1.12, clampf(fist * 1.5 - (3 - k if k < 4 else 3) * 0.13, 0.0, 1.0))
				ftm = 0.13
				up[s] += 0.25 * lift
			lean_to += -0.1 * lift + (0.14 if act_t > 1.4 else 0.0) * (1.0 - smoothstep(1.6, act_dur, act_t))
			if act_t > 1.47 and not hit_done:
				hit_done = true
				slammed.emit(0.55 if both else 0.35)

	if anger_a > 0.7:                            # 극도의 분노: 온몸이 떨린다
		lean_to += rng.randf_range(-1, 1) * 0.006
		roll_to += rng.randf_range(-1, 1) * 0.012
	if g.devil_talk_t > 3.0:
		pitch_add += sin(t * 2.4) * 0.03

	# 말할 때는 쉬던 손이 말을 거든다
	if hold == null and g.devil_talk_t > 2.6 and act in ["still", "sway", "peer", "tilt"]:
		var beat := sin(t * 3.1) * 0.6 + sin(t * 4.7 + 1.0) * 0.4
		a["pos"] += Vector3(-side * 0.03, 0.10 + 0.022 * beat, 0.05)
		a["pitch"] += 0.22 + 0.12 * beat
		a["roll"] = 1.0 + 0.18 * sin(t * 1.9)
		fa["plant"] = 0.0
		fa["spread"] = 0.65 + 0.3 * beat
		fa["hook"] = 0.1
		for k in 5:
			fa["lift"][k] = 0.0
			fa["f"][k] = 0.1 + k * 0.07 + 0.14 * sin(t * 3.1 - k * 0.55)
		weight = 0.5

	# 정해진 자리로 부른 손은 다른 손동작보다 우선
	if hold != null:
		var hp: Dictionary = HOLDS[hold_pose]
		var to_h: Vector3 = hold
		if hold_tip:                             # 손톱 끝이 그 자리에 오도록 손목을 물린다
			to_h -= tip_at["R"] - to_world(hands["R"]["pos"])
		tg["R"] = {"pos": from_world(to_h), "pitch": hp["pitch"], "yaw": 0.0, "roll": hp.get("roll", 0.0)}
		var fr: Dictionary = ft["R"]
		fr["f"] = hp["f"].duplicate()
		fr["lift"] = [0.0, 0.0, 0.0, 0.0, 0.0]
		for key in ["spread", "oppose", "hook"]:
			fr[key] = hp[key]
		fr["plant"] = 0.0
		if hold_pose == "grab":                  # 먹이를 앞에 둔 손가락이 꿈틀거린다
			for k in 5:
				fr["f"][k] += 0.14 * sin(t * 3.4 - k * 0.8)
		ftm = 0.12
		lean_to += 0.06 + reach * 0.42 + bow * 0.30
	if hold_l != null:
		tg["L"] = {"pos": from_world(hold_l), "pitch": 1.45, "yaw": 0.0, "roll": 0.0}
		if hold == null:
			lean_to += 0.06 + reach * 0.42
	if eating and bite_grab > 0.0:               # 두 손이 양옆에서 얼굴을 움켜쥐러 온다
		var gp: Dictionary = HOLDS["rake"]
		for s in tg:
			var gx := _sx(s)
			var from: Vector3 = tg[s]["pos"]
			tg[s]["pos"] = from.lerp(from_world(bite_at + Vector3(gx * 0.27, -0.10, -0.26)), bite_grab)
			tg[s]["pitch"] = lerpf(1.45, 0.35, bite_grab)
			tg[s]["yaw"] = gx * 0.35 * bite_grab
			tg[s]["roll"] = -0.5 * bite_grab
			for key2 in ["spread", "oppose", "hook"]:
				ft[s][key2] = gp[key2]
			ft[s]["f"] = gp["f"].duplicate()
			ft[s]["plant"] = 1.0 - bite_grab
		weight = 0.12
		ftm = 0.1

	position.z = SEAT.z + reach * 0.42
	position.y = _damp("y", position.y, SEAT.y - 2.35 * SCALE + rise, 0.12, delta)
	lean = _damp("lean", lean, lean_to, 0.18 if act.begins_with("slam") and act_t > 1.35 else 0.55, delta)
	roll = _damp("roll", roll, roll_to, 0.5, delta)
	for s in hands:
		var hd: Dictionary = hands[s]
		var ball := smoothstep(0.25, 0.9, float(fing[s]["f"][1]))     # 말아 쥔 만큼 손목이 높아야 주먹이 탁자 위에 놓인다
		if hold == null or s == "L" or (hold as Vector3).z > -1.15:      # 탁자 뒤로 넘어간 손은 아래로 내려갈 수 있다
			tg[s]["pos"].y = maxf(tg[s]["pos"].y, TABLE_Y + 0.045 + (0.058 if s == "L" else 0.076) * ball)      # 왼손은 약지와 새끼가 짧아 주먹이 낮다
		var wt := hold_tm if hold != null and s == "R" else (0.09 if hold_l != null and s == "L" else weight)
		for key in hd:
			hd[key] = _damp(s + key, hd[key], tg[s][key], wt, delta)
		_move_fingers(s, ft[s], ftm, delta)
		shrug[s] = _damp("sh" + s, shrug[s], up[s], 0.2, delta)

	# --- 몸통
	local_d["spine"] = Basis.from_euler(Vector3(lean * 0.55, twist, 0))
	local_d["chest"] = Basis.from_euler(Vector3(lean * 0.45, twist, sin(t * 0.43) * 0.02))
	local_d["neck"] = Basis(Vector3.RIGHT, 0.12)
	for s in ["L", "R"]:
		local_d["clavicle_" + s] = Basis(Vector3.BACK, _sx(s) * shrug[s])
	# --- 머리: 플레이어를 보다가 가끔 다른 곳으로. 크게 웃으면 젖히고 화나면 숙여 노려본다
	if eating:                                  # 다가오기 전의 자리에서 본 방향이라야 가까워져도 고개가 흔들리지 않는다
		position = base_pos
	var to := look_target - head_world()
	var want := Vector2(clamp(atan2(to.x, to.z), -0.6, 0.6) + sin(t * 0.21) * 0.12,
		clamp(-atan2(to.y, Vector2(to.x, to.z).length()), -0.35, 0.5))
	if tell == "avert":                         # 휙 고개를 돌려 눈을 피한다
		want = Vector2(_sx(act_side) * 0.72, 0.12)
	look = _damp("look", look, want, 0.16 if tell == "avert" else 0.45, delta)
	var pitch := look.y + pitch_add - joy_a * 0.1 + anger_a * 0.12
	if mood == "joy_hi":
		pitch += sin(t * 3.0) * 0.025
	global_d["head"] = Basis.from_euler(Vector3(pitch, look.x, roll + tilt))
	# --- 팔과 손가락
	_forward()
	if eating:
		position = base_pos + (bite_at - head_point(bite_pt)) * bite_near
	var inv := skel.global_transform.affine_inverse()
	for s in ["L", "R"]:
		_solve_arm(s, inv * to_world(Vector3(hands[s]["pos"])))
		_forward()
		_fingers(s, inv, delta)
	_forward()
	_apply()


# 뼈대 공간에서 각 뼈의 회전과 위치를 부모부터 차례로 계산
func _forward() -> void:
	for i in parent_of.size():
		var p := parent_of[i]
		var nm := skel.get_bone_name(i)
		var pd: Basis = now_d[p] if p >= 0 else Basis.IDENTITY
		if p >= 0:
			now_o[i] = now_o[p] + pd * (rest_o[i] - rest_o[p])
		if global_d.has(nm):
			now_d[i] = global_d[nm]
		else:
			now_d[i] = pd * local_d[nm] if local_d.has(nm) else pd


func _apply() -> void:
	for i in parent_of.size():
		var p := parent_of[i]
		var gb: Basis = now_d[i] * rest_b[i]
		if p >= 0:
			gb = (now_d[p] * rest_b[p]).inverse() * gb
		skel.set_bone_pose_rotation(i, gb.get_rotation_quaternion())


# 목표 손 모양을 손가락마다 다른 무게로 따라간다. 끝마디는 첫마디보다 조금 늦다
func _move_fingers(s: String, to: Dictionary, tm: float, delta: float) -> void:
	var fd: Dictionary = fing[s]
	var tk: Dictionary = tick[s]
	tk["t"] += delta
	tk["next"] -= delta
	if tk["next"] <= 0.0:                        # 가끔 한 손가락이 저절로 들렸다 톡 떨어진다
		tk["next"] = rng.randf_range(1.6, 5.0) * (0.6 if anger_a > 0.5 else 1.0)
		tk["t"] = 0.0
		tk["k"] = rng.randi() % 5
		tk["amp"] = rng.randf_range(0.12, 0.4)
	for k in 5:
		var lag: float = tm * LAG[k]
		fd["f"][k] = _damp(s + "f%d" % k, fd["f"][k], to["f"][k], lag, delta)
		fd["g"][k] = _damp(s + "g%d" % k, fd["g"][k], fd["f"][k], lag * 0.6, delta)
		var up: float = to["lift"][k]
		if to["plant"] > 0.5:
			var c: float = tk["t"] / 0.55 - absf(k - tk["k"]) * 0.12
			var near: float = [1.0, 0.3, 0.0, 0.0, 0.0][absi(k - tk["k"])]      # 옆 손가락도 조금 딸려 온다
			up = maxf(up, tk["amp"] * near * smoothstep(0.0, 0.55, c) * (1.0 - smoothstep(0.72, 0.95, c)))
		fd["lift"][k] = _damp(s + "l%d" % k, fd["lift"][k], up, 0.06, delta)
	for key in ["spread", "oppose", "hook", "plant", "cup"]:
		fd[key] = _damp(s + key, fd[key], to[key], tm * 1.2, delta)


func _table_top(p: Vector3) -> float:          # 판은 테두리보다 조금 낮다
	return lerpf(1.103, 1.144, maxf(smoothstep(0.53, 0.6, absf(p.x)), smoothstep(-0.88, -0.95, p.z)))


# 뼈대 공간에서 손가락을 굽힌다. 첫마디 각도는 손톱과 마디가 탁자를 뚫지 않는 데까지만,
# plant 만큼은 손톱 끝이 탁자에 닿는 각도로 맞춘다
func _fingers(s: String, inv: Transform3D, delta: float) -> void:
	var fd: Dictionary = fing[s]
	var sx := _sx(s)
	var h: int = idx["hand_" + s]
	var dh: Basis = now_d[h]
	var rise: float = (vel.get(s + "pos", Vector3.ZERO) as Vector3).y
	var drag := clampf(rise * 0.35, -0.3, 0.3) * clampf(dh.y.y + 1.0, 0.0, 1.0)     # 손이 오르면 손가락이 처진다
	var to_w := skel.global_transform
	var palm_down := smoothstep(0.0, 0.4, (dh * Vector3.BACK).y)      # 손등이 위일 때만 탁자를 짚는다
	for k in 5:
		var nm: String = FINGERS[k]
		var pb: int = idx["palm_%s_%s" % [nm, s]]
		var ids := [idx["%s_01_%s" % [nm, s]], idx["%s_02_%s" % [nm, s]], idx["%s_03_%s" % [nm, s]]]
		var f: float = fd["f"][k]
		var gr: float = fd["g"][k]
		var hook: float = fd["hook"] * (1.0 if k < 4 else 0.4)
		var a1: float = f * FLEX[k].x - hook * 0.35 + drag
		var a2: float = maxf(-0.12, gr * FLEX[k].y + hook * 0.62)
		var a3: float = maxf(-0.15, gr * FLEX[k].z + hook * 0.4)
		var fan: float = fd["spread"] * FAN[k] * (1.0 - 0.85 * clampf(f, 0.0, 1.0))
		var in2 := 0.0
		var rp: Basis                            # 손바닥뼈
		if k == 4:                               # 엄지는 뿌리째 손바닥 앞으로 돌아와 가로질러 덮는다
			fan -= 0.5 * f + 0.36 * fd["oppose"]
			in2 = -0.29 * gr
			rp = Basis(Vector3.UP, -sx * (0.42 * fd["oppose"] + 0.12 * clampf(f, 0.0, 1.0)))
		else:                                    # 벌림의 일부와 손바닥의 오목함은 손바닥뼈가 맡는다
			rp = Basis(Vector3.FORWARD, fan * sx * 0.35) * Basis(Vector3.RIGHT, CUP[k] * (clampf(f, 0.0, 1.2) + fd["cup"]))
			fan *= 0.65
		local_d["palm_%s_%s" % [nm, s]] = rp
		var r2 := Basis(Vector3.FORWARD, in2 * sx) * Basis(Vector3.RIGHT, a2)
		var claw: Vector3 = claw_of(k, s)
		var r3 := Basis(Vector3.RIGHT, a3)
		var dp := dh * rp
		var base := dp * Basis(Vector3.FORWARD, fan * sx)
		var root: Vector3 = now_o[h] + dh * (rest_o[pb] - rest_o[h]) + dp * (rest_o[ids[0]] - rest_o[pb])
		var p1: Vector3 = rest_o[ids[1]] - rest_o[ids[0]]
		var p2: Vector3 = p1 + r2 * (rest_o[ids[2]] - rest_o[ids[1]])
		var p3: Vector3 = p2 + r2 * r3 * claw
		var up := base.inverse() * Vector3.UP    # 첫마디 축(X)은 그대로이므로 높이는 a 의 사인 곡선이다
		# 말아 쥔 손가락과 높이 든 손은 탁자를 따지지 않는다 (주먹은 _pose 에서 손목을 들어 준다)
		var near := (1.0 - (smoothstep(0.85, 1.05, f) if k < 4 else smoothstep(0.1, 0.5, maxf(f - 0.16, fd["oppose"] - 0.1)))) * (1.0 - smoothstep(1.4, 1.65, (to_w * now_o[h]).y)) * palm_down * smoothstep(-1.2, -1.1, (to_w * now_o[h]).z)
		var free := a1
		for q: Vector3 in [p3, p1, p2]:
			var w := to_w * (root + base * (Basis(Vector3.RIGHT, free) * q))
			var top := (inv * Vector3(w.x, _table_top(w), w.z)).y + (0.045 if q != p3 else 0.0)
			var ca := up.y * q.y + up.z * q.z
			var cb := up.z * q.y - up.y * q.z
			var half := acos(clampf((top - root.y - up.x * q.x) / maxf(0.0001, sqrt(ca * ca + cb * cb)), -1.0, 1.0))
			var d := wrapf(free - atan2(cb, ca), -0.5 * PI, 1.5 * PI)
			var low := free - d - half               # 이 각도와
			var high := free - d + half              # 이 각도 사이에서만 탁자 위에 있다
			if q == p3:
				var gap := high - a1
				if gap > 0.0:                        # 짚은 손: 손톱 끝이 닿을 때까지 내린다. 너무 멀면 서서히 포기
					a1 += gap * clampf(fd["plant"], 0.0, 1.0) * (1.0 - smoothstep(1.3, 2.0, gap))
			a1 = clampf(a1, low, high)
		# 탁자 때문에 고친 각도는 한순간에 튀지 않게 따라간다
		fd["fix"][k] = move_toward(fd["fix"][k], (a1 - free) * near, delta * 18.0)
		a1 = free + fd["fix"][k]
		a1 -= fd["lift"][k]
		local_d["%s_01_%s" % [nm, s]] = Basis(Vector3.FORWARD, fan * sx) * Basis(Vector3.RIGHT, a1)
		local_d["%s_02_%s" % [nm, s]] = r2
		local_d["%s_03_%s" % [nm, s]] = r3
		if k == 0:
			tip_at[s] = to_w * (root + base * (Basis(Vector3.RIGHT, a1) * p3))


func _solve_arm(s: String, target: Vector3) -> void:
	var u: int = idx["upper_" + s]
	var f: int = idx["forearm_" + s]
	var h: int = idx["hand_" + s]
	var shoulder: Vector3 = now_o[u]
	var ru: Vector3 = rest_o[f] - rest_o[u]
	var rl: Vector3 = rest_o[h] - rest_o[f]
	var l1 := ru.length()
	var l2 := rl.length()
	var to := target - shoulder
	var dist: float = clamp(to.length(), 0.3, l1 + l2 - 0.01)
	var dir := to.normalized()
	var along := (l1 * l1 - l2 * l2 + dist * dist) / (2.0 * dist)
	var hgt := sqrt(max(l1 * l1 - along * along, 0.0))
	var pole := Vector3(_sx(s), -0.7, -0.4)
	var perp := (pole - dir * pole.dot(dir)).normalized()
	var elbow := shoulder + dir * along + perp * hgt
	var wrist := shoulder + dir * dist
	global_d["upper_" + s] = Basis(Quaternion(ru.normalized(), (elbow - shoulder).normalized()))
	var hd: Dictionary = hands[s]
	var tw: float = _sx(s) * float(hd["roll"])
	var fore := (wrist - elbow).normalized()
	global_d["forearm_" + s] = Basis(-fore, tw * 0.5) * Basis(Quaternion(rl.normalized(), fore))    # 뒤집을 때 아래팔도 함께 돈다
	var rise: float = (vel.get(s + "pos", Vector3.ZERO) as Vector3).y
	var pitch := float(hd["pitch"]) - clampf(rise * 0.3, -0.3, 0.3)                                 # 손목이 움직임을 뒤따른다
	global_d["hand_" + s] = Basis(Vector3.UP, hd["yaw"]) * Basis(Vector3.RIGHT, -pitch) * Basis(Vector3.UP, tw)


# ================================================================ 표정
func _update_face(delta: float) -> void:
	var gain := 1.0
	if face_kind == "joy":
		gain = clamp(0.45 + joy_a * 0.75, 0.0, 1.0)
	elif face_kind == "anger":
		gain = clamp(0.5 + anger_a * 0.7, 0.0, 1.0)
	var want := {}
	for s in SHAPES:
		want[s] = float(face_pose.get(s, 0.0)) * gain
	if not forced_face.is_empty():
		for s in SHAPES:
			want[s] = float(forced_face.get(s, 0.0))
	if face_kind == "joy" and want["JawOpen"] > 0.3 and not eating:
		want["JawOpen"] *= 0.72 + 0.28 * sin(t * 6.0)     # 껄껄 웃는 턱
	if face_kind == "anger":
		want["Snarl"] *= 0.9 + 0.1 * sin(t * 9.0)       # 일그러진 채 씰룩
		want["Nostril"] *= 0.7 + 0.3 * sin(t * 5.0)
	if g.devil_talk_t > 2.6 and g.devil_talk != "" and not eating:       # 말하는 입
		want["JawOpen"] = max(want["JawOpen"], 0.12 + 0.16 * abs(sin(t * 6.0)) * (0.6 + 0.4 * sin(t * 3.7)))
	blink_t -= delta
	if blink_t < 0.0:
		blink_t = rng.randf_range(1.8, 5.0)
	var blink := blink_t < 0.12 and forced_face.is_empty()
	for s in SHAPES:
		var sp := 4.5 if forced_face.is_empty() else 14.0
		var v: float = want[s]
		if blink and (s == "Squint" or s == "EyesWide"):
			v = 1.0 if s == "Squint" else 0.0
			sp = 40.0
		shape_val[s] = lerp(shape_val[s], v, clamp(delta * sp, 0.0, 1.0))
		if shape_idx[s] >= 0:
			face.set_blend_shape_value(shape_idx[s], shape_val[s])
	if eye_mat:
		eye_mat.emission = Color(0.9, 0.42, 0.08).lerp(Color(1, 0.03, 0.01), anger_a)
		eye_mat.emission_energy_multiplier = 0.04 + anger_a * 0.7 + joy_a * 0.12 + lunge * 3.0
