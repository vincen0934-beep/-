class_name BoardView
extends Node3D
## Fight 의 상태와 사건을 탁자 위의 말, 바닥 예고, 실, 화살, 불꽃, 소리로 옮긴다. 판정에는 아무 영향도 주지 않는다.

const U := Stage.U

var fight: Fight
var stage: Stage
var sfx
var hero: Figure
var figs := {}                             # 적 번호 -> Figure
var teles := {}                            # 예고 번호 -> MeshInstance3D
var spikes := {}                           # 예고 번호 -> 큰 못
var bolts := {}
var ropes := {}
var knots := {}
var cracks: Array = []
var fp := false                            # 1인칭 (병사 몸은 숨긴다)
var shake := 0.0
var t := 0.0
var hero_act := ""                         # 전투 밖의 몸짓: look salute visor win tremble grip roll_in dead mimic
var act_t := 0.0
var last_pose := {}
var last_off := {}
var spin := 0.0                            # 칼바람: 한 바퀴 도는 몸 (1 에서 0 으로)
var strike_t := 0.0
var struck := {}                           # 적 번호 -> {cue, t}
var roll_a := 0.0
var hurt_ratio := 0.0
var extra := {}                            # HUD 로 넘기는 값: 홈 수, 왕관 등
var tele_sh: Shader
var mats := {}
var hand_tip := Vector3.ZERO
var texts: Array = []
var font: Font
var scars := 0
var finger_t := -1.0                       # 튕긴 뒤 악마의 손이 머무는 시간. 음수면 손이 와 있지 않다

const FINGER_STAY := 0.4

# 보스전 (1인칭): 바닥이 아니라 보스의 몸을 보고 피하게 한다
const BODY_CUES := ["thrust", "sweep", "slam"]     # 몸짓만으로 읽히는 공격
const FAINT := 0.2                         # 몸으로 읽는 공격의 바닥 표시 진하기 (1 = 예전 그대로)
const GLINT_LEAD := 0.4                    # 때리기 몇 초 전에 무기가 번쩍이는가
const RED := Color(1.0, 0.05, 0.03)        # 막을 수 없는 공격
const GOLDEN := Color(1.0, 0.82, 0.45)     # 막을 수 있는 공격

var glinted := {}                          # 적 번호 -> 이미 번쩍인 예고 번호
var red_a := {}                            # 적 번호 -> 붉은 빛의 세기
var face_red := 0.0                        # 3막: 악마 얼굴의 붉은 빛
var glints := {}                           # 적 번호 -> 무기 끝의 빛

signal said(k: String, d: Dictionary)      # 사건을 main 에 알린다


func setup(s: Stage, sound, f: Font) -> void:
	stage = s
	sfx = sound
	font = f
	tele_sh = load("res://shaders/tele.gdshader")
	mats["rope"] = Stage.mat(Color(0.75, 0.02, 0.03), 0.6, 0.0, 0.9)
	mats["rope_hot"] = Stage.mat(Color(1.0, 0.25, 0.1), 0.6, 0.0, 3.0)
	mats["nail"] = Stage.mat(Color(0.33, 0.16, 0.09), 0.7, 0.3, 0.12)
	mats["hole"] = Stage.mat(Color(0.004, 0.002, 0.002), 1.0)
	mats["ember"] = Stage.mat(Color(1.0, 0.18, 0.04), 1.0, 0.0, 1.8)
	hero = Figure.new()
	add_child(hero)
	hero.setup("soldier")
	hero.scale = Vector3.ONE * U
	hero.visible = false
	hero.step_cb = func(): sfx.play("tick_step", 4.0 if fp else 0.0)


# ---------------------------------------------------------------- 시작과 정리
func start(f: Fight, first_person: bool) -> void:
	clear()
	fight = f
	fp = first_person
	hero.visible = not fp
	hero_act = ""
	extra = {"groove": 0}
	for u in f.units:
		_spawn(u)


func clear() -> void:
	for d in [figs, teles, spikes, bolts, ropes, knots, glints]:
		for k in d:
			d[k].queue_free()
		d.clear()
	for c in cracks:
		c.queue_free()
	cracks = []
	for x in texts:
		if is_instance_valid(x):
			x.queue_free()
	texts = []
	struck = {}
	glinted = {}
	red_a = {}
	stage.devil.cue_clear()
	fight = null
	finger_t = -1.0
	stage.devil.release()
	stage.devil.hold_l = null
	stage.devil.reach = 0.0
	if stage.devil.lunge > 0.0 and stage.devil.forced_face.has("Fire"):
		stage.devil.devour_end()


func hero_at(p: Vector2, face := Vector2(0, 1)) -> void:
	hero.visible = true
	hero.position = Stage.at(p)
	hero.rotation = Vector3(0, atan2(face.x, face.y), 0)
	hero.inner.rotation = Vector3.ZERO
	hero.inner.position = Vector3.ZERO


func act(k: String) -> void:
	hero_act = k
	act_t = 0.0


func _spawn(u: Fight.Unit) -> void:
	if u.def.id == "knot":
		var k := Node3D.new()
		add_child(k)
		var b := SphereMesh.new()
		b.radius = 0.5
		b.height = 1.0
		for i in 6:
			var m := stage.put(b, mats["rope"], Vector3(cos(i * 2.2), sin(i * 1.7), sin(i * 2.2)) * 0.16, k)
			m.scale = Vector3(0.5, 0.36, 0.44)
			m.rotation = Vector3(i, i * 2, 0)
		k.scale = Vector3.ONE * U
		k.position = Stage.at(u.pos, 0.8)
		knots[u.id] = k
		return
	_crack(u)
	if u.def.id == "contract":                 # 악마 본인의 손이 싸운다
		return
	var g := Figure.new()
	add_child(g)
	g.setup(u.def.model)
	g.scale = Vector3.ONE * U * u.def.size
	g.position = Stage.at(u.pos, -3.0)
	if u.def.boss:
		g.step_cb = func():
			sfx.play("boom", -13.0, 1.5)
			shake = maxf(shake, 0.12 if fp else 0.05)
	figs[u.id] = g


# 손톱으로 긁어 낸 틈
func _crack(u: Fight.Unit) -> void:
	var root := Node3D.new()
	root.position = Stage.at(u.pos, 0.02)
	add_child(root)
	cracks.append(root)
	var w := 0.5 * u.def.size * (1.0 if not u.def.boss else 0.8)
	for i in 3:
		for hot in [true, false]:
			var st := SurfaceTool.new()
			st.begin(Mesh.PRIMITIVE_TRIANGLES)
			var L := (1.5 + 0.3 * (i % 2)) * w * 1.6
			var th := (0.11 if hot else 0.075) * w * 2.0
			var prev := []
			for k in 9:
				var a := k / 8.0
				var x := (i - 1) * 0.34 * w + sin(a * 9.0 + i * 2.0 + u.id) * 0.05 * w
				var tw := th * sin(PI * clampf(a, 0.02, 0.98))
				var z := (a - 0.5) * L * 1.6
				var y := 0.0 if hot else 0.006
				var cur := [Vector3(x - tw, y, z), Vector3(x + tw, y, z)]
				if k > 0:
					for v in [prev[0], cur[0], prev[1], prev[1], cur[0], cur[1]]:
						st.set_normal(Vector3.UP)
						st.add_vertex(v)
				prev = cur
			var m := stage.put(st.commit(), mats["ember"] if hot else mats["hole"], Vector3.ZERO, root)
			m.scale = Vector3.ONE * U
			m.rotation.y = 0.25
			m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF


# ================================================================ 매 프레임
func update(delta: float) -> void:
	t += delta
	act_t += delta
	shake = move_toward(shake, 0.0, delta * 1.6)
	if fight == null:
		_hero_idle(delta)
		return
	for e in fight.take_events():
		_event(e)
	hero.position = Stage.at(fight.pos)
	if not fp:
		_hero_pose(delta)
	_units(delta)
	stage.devil.face_glow(face_red * 0.5)
	_finger(delta)
	_teles()
	_bolts()
	_ropes()


func _hero_pose(delta: float) -> void:
	var f := fight
	hero.rotation.y = lerp_angle(hero.rotation.y, atan2(f.face.x, f.face.y), 1.0 - exp(-delta * 14.0))
	hero.walk = clampf(f.moving.length() / 3.0, 0.0, 1.2)
	hero.hurt_a = clampf(1.0 - f.hp / (f.max_hp * 0.5), 0.0, 1.0)
	strike_t = maxf(0.0, strike_t - delta)
	spin = maxf(0.0, spin - delta * 3.2)
	var want := {}
	var off := {}
	var sp := 14.0
	if f.result < 0:
		_fall(delta)
		return
	if f.swing >= 0.0:
		want = Figure.RAISE
		sp = 26.0
	elif strike_t > 0.0:
		want = Figure.SLASH
		sp = 32.0
	elif f.blocking:
		want = Figure.BLOCK
		off = Figure.BLOCK_OFF
		sp = 24.0
	elif hero_act == "win":
		want = _act_pose()
	if f.dodge_t > 0.0:                        # 구르기
		roll_a = (1.0 - f.dodge_t / Fight.DODGE_TIME) * TAU
		want = {"Body": Vector3(0.9, 0, 0), "Head": Vector3(0.5, 0, 0), "LegL": Vector3(-1.6, 0, 0), "LegR": Vector3(-1.6, 0, 0), "ShinL": Vector3(1.8, 0, 0), "ShinR": Vector3(1.8, 0, 0)}
		hero.rotation.y = atan2(f.dodge_dir.x, f.dodge_dir.y)
	else:
		roll_a = 0.0
	hero.pose(delta, want, sp, off)
	last_pose = want
	last_off = off
	hero.inner.rotation.x = roll_a
	hero.inner.rotation.y = -TAU * smoothstep(0.0, 1.0, spin)
	if roll_a > 0.0:
		hero.inner.position.y = 0.25 * sin(roll_a * 0.5) + 0.8 * (1.0 - cos(roll_a)) * 0.5
		hero.inner.position.z = -0.8 * sin(roll_a)
	else:
		hero.inner.position.z = 0.0


func _fall(delta: float) -> void:
	hero.walk = 0.0
	hero.pose(delta, {"ArmR": Vector3(-0.4, 0, -1.2), "ArmL": Vector3(-0.4, 0, 1.2), "Head": Vector3(-0.3, 0.4, 0)}, 6.0)
	hero.inner.rotation.x = move_toward(hero.inner.rotation.x, -1.5, delta * 4.0)
	hero.inner.position = hero.inner.position.lerp(Vector3(0, 0.14, 0.4), 0.15)


# 전투 밖에서의 몸짓
func _act_pose() -> Dictionary:
	match hero_act:
		"look":                                # 나를 올려다본다
			return {"Head": Vector3(-0.75, 0, 0), "Body": Vector3(-0.12, 0, 0), "ArmR": Vector3(0.0, 0, -0.1), "ForeR": Vector3(-0.35, 0, 0)}
		"salute":
			if act_t < 1.7:
				return {"ArmR": Vector3(-1.1, 0, -0.35), "ForeR": Vector3(-1.7, 0, 0), "Head": Vector3(-0.35, 0, 0)}
		"visor":                               # 투구를 내린다
			if act_t < 0.8:
				return {"Head": Vector3(-0.75, 0, 0)}
			if act_t < 1.9:
				return {"ArmL": Vector3(-2.2, 0, -0.3), "ForeL": Vector3(-1.0, 0, 0), "Head": Vector3(0.3, 0, 0)}
			return {"Head": Vector3(0.3, 0, 0)}
		"win":                                 # 첫 승리에는 떨리는 손을 움켜쥐고, 다음부터는 방패를 고쳐 쥔다
			var s := sin(t * 38.0) * 0.07
			if scars <= 0:
				return {"ArmR": Vector3(-1.0 + s, 0, 0.35), "ForeR": Vector3(-1.1 - s, 0, 0), "ArmL": Vector3(-1.0, 0, -0.5), "ForeL": Vector3(-1.0, 0, 0), "Head": Vector3(0.45, 0, 0), "Body": Vector3(0.25, 0, 0)}
			return {"ArmL": Vector3(-0.9 + 0.35 * sin(minf(act_t, 1.2) * 8.0), 0, 0), "ForeL": Vector3(-0.5, 0, 0), "Head": Vector3(0.2, 0.3, 0)}
		"mimic":                               # 방금 내가 마지막으로 쓴 자세
			return last_pose
		"held":                                # 손아귀에서 버둥거린다
			return {"ArmR": Vector3(-0.9 + sin(t * 9.0) * 0.3, 0, -0.9), "ForeR": Vector3(-0.6, 0, 0), "ArmL": Vector3(-0.9 - sin(t * 8.0) * 0.3, 0, 0.9), "ForeL": Vector3(-0.6, 0, 0), "Head": Vector3(-0.2 + sin(t * 4.0) * 0.15, sin(t * 6.0) * 0.4, 0)}
		"crouch":
			return {"Body": Vector3(1.05, 0, 0), "Head": Vector3(0.35, 0, 0), "ArmR": Vector3(-1.5, 0, -0.15), "ForeR": Vector3(0.1, 0, 0), "ArmL": Vector3(-1.5, 0, 0.15), "ForeL": Vector3(0.1, 0, 0), "LegL": Vector3(-1.35, 0, 0), "ShinL": Vector3(1.9, 0, 0), "LegR": Vector3(-0.35, 0, 0), "ShinR": Vector3(1.9, 0, 0)}
		"tossed":                              # 몸을 웅크린 채 구른다
			return {"Body": Vector3(0.7, 0, 0), "Head": Vector3(0.4, 0, 0), "ArmR": Vector3(-1.0, 0, 0), "ArmL": Vector3(-1.0, 0, 0), "LegL": Vector3(-1.2, 0, 0), "ShinL": Vector3(1.3, 0, 0), "LegR": Vector3(-0.9, 0, 0), "ShinR": Vector3(1.3, 0, 0)}
		"kneel":                               # 한쪽 무릎을 꿇고 고개를 숙였다가, 나를 올려다본다
			var up := smoothstep(0.9, 2.0, act_t)
			return {"Body": Vector3(0.30 - 0.12 * up, 0, 0), "Head": Vector3(lerpf(0.55, -0.62, up), 0, 0), "ArmR": Vector3(-0.55, 0, -0.18), "ForeR": Vector3(-0.35, 0, 0), "ArmL": Vector3(-0.85, 0, -0.1), "ForeL": Vector3(-0.55, 0, 0), "LegL": Vector3(-1.5, 0, 0.08), "ShinL": Vector3(1.5, 0, 0), "LegR": Vector3(0.12, 0, 0), "ShinR": Vector3(1.45, 0, 0)}
		"rest":
			return {"Head": Vector3(0.1, sin(t * 0.7) * 0.4, 0)}
	return {}


func _tumble(a: float) -> void:                # 발이 아니라 몸 가운데를 축으로 구른다
	hero.inner.rotation = Vector3(a, 0, 0)
	hero.inner.position = Vector3(0, 0.5 + 0.4 * absf(cos(a)), 0) - hero.inner.basis * Vector3(0, 0.9, 0)


var kneel_a := 0.0


func _knee_drop() -> float:                    # 무릎이 바닥에 닿으려면 내려갈 높이
	var y := 0.0
	var n: Node3D = hero.p["ShinR"]
	while n != hero.inner:
		y += hero.base[n.name].y if hero.base.has(n.name) else n.position.y
		n = n.get_parent()
	return maxf(0.0, y - 0.09)


func _hero_idle(delta: float) -> void:
	if not hero.visible:
		return
	hero.walk = 0.0
	hero.hurt_a = hurt_ratio
	if hero_act == "dead":
		_fall(delta)
		return
	hero.pose(delta, _act_pose(), 9.0, last_off if hero_act == "mimic" else {})
	if hero_act == "held":
		_held()
		return
	kneel_a = lerpf(kneel_a, 1.0 if hero_act in ["kneel", "crouch"] else 0.0, 1.0 - exp(-delta * 9.0))
	if hero_act == "tossed":
		return
	hero.inner.rotation = hero.inner.rotation.move_toward(Vector3.ZERO, delta * 6.0)
	hero.inner.position = Vector3(0, -_knee_drop() * kneel_a, 0)


# ---------------------------------------------------------------- 적
func _units(delta: float) -> void:
	face_red = 0.0
	for u in fight.units:
		if u.def.id in ["contract", "contract_r"]:   # 1페이지 왼손, 2페이지부터 오른손도
			_devil_hand(u, delta, "L" if u.def.id == "contract" else "R")
			continue
		if u.def.id == "devil_face":
			_devil_face(u, delta)
			continue
		if not figs.has(u.id):
			if not u.def.fixed or knots.has(u.id) or not u.alive():
				if knots.has(u.id):
					if not u.alive():
						knots[u.id].queue_free()
						knots.erase(u.id)
					else:
						knots[u.id].scale = Vector3.ONE * U * (1.0 + 0.12 * sin(t * 5.0))
				continue
			_spawn(u)
			continue
		var g: Figure = figs[u.id]
		if u.state == "dead":
			if u.def.boss:                     # 때리기 직전에 쓰러져도 빛이 남지 않게
				_boss_glow(u, g, delta)
			g.walk = 0.0
			g.pose(delta, {"ArmR": Vector3(-0.3, 0, -1.3), "ArmL": Vector3(-0.3, 0, 1.3), "Head": Vector3(-0.5, 0.5, 0)}, 5.0)
			g.inner.rotation.x = move_toward(g.inner.rotation.x, -1.5, delta * (2.2 if u.def.boss else 5.0))
			g.position.y = move_toward(g.position.y, Stage.FLOOR - 1.2 * U * g.scale.y / U, delta * 0.012 * u.def.size)
			if g.position.y < Stage.FLOOR - 0.9 * g.scale.y:
				g.visible = false
			continue
		var to := Stage.at(u.pos)
		var moved := Vector2(to.x - g.position.x, to.z - g.position.z).length() / maxf(delta, 0.001) / U
		g.position.x = lerpf(g.position.x, to.x, 0.5)
		g.position.z = lerpf(g.position.z, to.z, 0.5)
		g.rotation.y = lerp_angle(g.rotation.y, atan2(u.face.x, u.face.y), 1.0 - exp(-delta * 12.0))
		g.walk = clampf(moved / 2.2, 0.0, 1.0) if u.state == "idle" else 0.0
		var want := {}
		var sp := 11.0 if not u.def.boss else 8.0
		match u.state:
			"enter":
				var k := 1.0 - clampf(u.st / u.total, 0.0, 1.0)
				g.position.y = Stage.FLOOR - (1.0 - smoothstep(0.1, 0.95, k)) * 1.9 * g.scale.y
				want = {"ArmR": Vector3(-2.7 + k * 1.6, 0, -0.3), "ArmL": Vector3(-2.7 + k * 1.6, 0, 0.3), "Body": Vector3(0.5, sin(t * 9.0) * 0.1, 0)}
			"wind":
				g.position.y = Stage.FLOOR
				want = Figure.wind_pose(u.atk.get("cue", ""), 1.0 - clampf(u.st / u.total, 0.0, 1.0))
				sp = 14.0
				if u.def.boss:
					var nx := next_hit(u)
					if nx:
						want = Figure.boss_pose(nx.atk["cue"], nx.t / nx.dur, nx.dur - nx.t)
						if nx.dur - nx.t < Figure.SWING_LEAD:
							sp = 30.0
						if _lefty(u, nx.atk["cue"]):
							want = Figure.mirror(want)
			"open":
				want = Figure.open_pose(t)
			_:
				g.position.y = Stage.FLOOR
		if u.jab_t >= 0.0:                     # 평타: 짧게 팔을 든다
			want = Figure.wind_pose(_jab_cue(u), 1.0)
			sp = 20.0
		if struck.has(u.id):
			struck[u.id]["t"] -= delta
			if struck[u.id]["t"] > 0.0:
				want = Figure.strike_pose(struck[u.id]["cue"])
				if _lefty(u, struck[u.id]["cue"]):
					want = Figure.mirror(want)
				sp = 30.0
			else:
				struck.erase(u.id)
		g.hurt_a = clampf(1.0 - u.hp / (u.max_hp * 0.4), 0.0, 0.7)
		g.pose(delta, want, sp)
		if u.def.boss:
			_boss_glow(u, g, delta)


# ---------------------------------------------------------------- 보스의 공격 신호
## 몸짓으로 읽는 공격인가. 이어지는 공격(seq)의 직선들은 바닥의 무늬를 보고 피해야 하므로 뺀다
static func by_body(te: Fight.Tele) -> bool:
	if not te.atk.get("cue", "") in BODY_CUES:
		return false
	return te.atk["shape"] in ["line", "arc", "circle"] or te.atk["shape"] == "seq" and te.shape != "line"


## 이 적이 몸으로 때리는 공격 가운데 가장 먼저 닿을 것. 없으면 null
func next_hit(u: Fight.Unit) -> Fight.Tele:
	var best: Fight.Tele = null
	for te in fight.teles:
		if te.owner == u and te.wall == null and te.atk.get("cue", "") in BODY_CUES and (best == null or te.dur - te.t < best.dur - best.t):
			best = te
	return best


func _cue_now(u: Fight.Unit) -> String:
	var nx := next_hit(u)
	return nx.atk["cue"] if nx else u.atk.get("cue", "")


func _boss_glow(u: Fight.Unit, g: Figure, delta: float) -> void:
	var arm := "ForeL" if _lefty(u, _cue_now(u)) else "ForeR"
	var a := _signal(u, delta, g.weapon_tip(arm))
	g.cue_glow(a[0], a[1], arm, a[2])


# 못 박는 자의 큰 못은 왼손에 있다: 찌르기는 왼손, 망치질은 오른손
func _lefty(u: Fight.Unit, cue: String) -> bool:
	return u.def.model == "executioner" and cue == "thrust"


## 막을 수 없는 공격이면 붉어지고, 때리기 직전이면 무기 끝(tip)이 소리와 함께 번쩍인다. [붉은 빛, 번쩍임, 빛깔]
## ember: 붉은 동안 무기 끝에 미리 머금는 약한 빛 (손이 머리 위로 들려 안 보이는 3막 보스)
func _signal(u: Fight.Unit, delta: float, tip: Vector3, ember := 0.0) -> Array:
	var winding: bool = u.state == "wind"
	var nx := next_hit(u) if winding else null
	var unblock: bool = nx.unblock if nx else u.atk.get("unblock", false)
	var red: float = move_toward(red_a.get(u.id, 0.0), 1.0 if winding and unblock else 0.0, delta * (3.5 if winding else 5.0))
	red_a[u.id] = red
	var flare := 0.0
	if nx:
		var left := nx.dur - nx.t
		if left <= GLINT_LEAD:
			if glinted.get(u.id, -1) != nx.id:
				glinted[u.id] = nx.id
				sfx.play("glint_red" if unblock else "glint")
			var x := 1.0 - left / GLINT_LEAD
			flare = smoothstep(0.0, 0.12, x) * lerpf(1.0, 0.25, smoothstep(0.2, 1.0, x))
	var c := RED if unblock else GOLDEN
	_glint(u.id, tip, maxf(flare, ember * red), c)
	return [red * (0.8 + 0.2 * sin(t * 11.0)), flare, c]


# 치켜든 무기가 화면 밖에 있으면 빛을 화면 가장자리로 끌어온다. 보스를 등지고 있으면 그대로 둔다
func _in_view(p: Vector3) -> Vector3:
	var c := stage.cam
	if not fp or c.is_position_behind(p):
		return p
	var sz := get_viewport().get_visible_rect().size
	var at := c.unproject_position(p)
	var to := at.clamp(sz * Vector2(0.14, 0.24), sz * Vector2(0.86, 0.8))
	if to == at:
		return p
	return c.project_position(to, maxf((p - c.global_position).dot(-c.global_basis.z), 4.0 * U))


func _glint(id: int, tip: Vector3, flare: float, c: Color) -> void:
	if flare <= 0.0:
		if glints.has(id):
			glints[id].visible = false
		return
	if not glints.has(id):
		var sm := ShaderMaterial.new()
		sm.shader = load("res://shaders/glint.gdshader")
		var q := QuadMesh.new()
		q.size = Vector2.ONE * 3.4 * U
		var m := stage.put(q, sm, Vector3.ZERO, self)
		m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		m.extra_cull_margin = 1.0
		var o := OmniLight3D.new()
		o.omni_range = 4.0 * U
		m.add_child(o)
		glints[id] = m
	var g: MeshInstance3D = glints[id]
	g.visible = true
	g.position = _in_view(tip)
	var far := g.position.distance_to(stage.cam.global_position) / (4.0 * U)     # 멀리 있어도 작아지지 않게
	g.scale = Vector3.ONE * (0.55 + 0.45 * flare) * clampf(far, 1.0, 3.0)
	g.material_override.set_shader_parameter("amount", flare * 1.15)
	g.material_override.set_shader_parameter("col", c)
	g.get_child(0).light_color = c
	g.get_child(0).light_energy = 0.6 * flare


# 평타의 몸짓: 그 적이 가까이서 쓰는 공격과 같은 팔을 쓴다
func _jab_cue(u: Fight.Unit) -> String:
	var c: String = u.def.attacks[-1].get("cue", "claw") if not u.def.attacks.is_empty() else "claw"
	return c if c in ["thrust", "claw", "sweep"] else "sweep"


# 튕기기: 악마의 오른손이 적 앞으로 내려와 검지를 엄지에 건다. 튕기는 것은 "flick" 사건에서
func finger_down(u: Fight.Unit) -> void:
	var d := stage.devil
	finger_t = 9.0
	d.hold_at(Stage.at(u.pos - Vector2(0, 1.7), 1.5 * u.def.size), "cocked", 0.035, true)
	sfx.play("swing", 2.0, 0.6)


func _finger(delta: float) -> void:
	if finger_t < 0.0:
		return
	var d := stage.devil
	finger_t -= delta
	if finger_t < 0.0:
		d.release()
		d.reach = 0.0


# 3막: 실제 악마의 오른손을 판정 자리로 끌어온다
# 3페이지: 악마가 얼굴을 판 끝까지 들이민다. 불을 뿜을 때 입을 찢어지게 벌린다
func _devil_face(u: Fight.Unit, delta: float) -> void:
	var d := stage.devil
	if not u.alive() or u.state == "dead":
		d.lunge = move_toward(d.lunge, 0.0, delta * 0.8)
		if d.lunge <= 0.0 and d.forced_face.has("Fire"):
			d.devour_end()
		return
	if not d.forced_face.has("Fire"):
		d.lunge_from = d.head_world()
		d.lunge = 0.0
	d.lunge_to = Stage.at(u.pos, 1.6)
	var k := 1.0 - clampf(u.st / u.total, 0.0, 1.0) if u.state == "enter" else 1.0
	d.lunge = maxf(d.lunge, smoothstep(0.0, 1.0, k))
	var fire: bool = u.state == "wind" and u.atk.get("fire", false)
	var open := 1.0 if fire else 0.35
	d.forced_face = {"Fire": 1.0, "JawOpen": open, "Snarl": 0.7, "EyesWide": 1.0, "Nostril": 1.0, "UpperLip": open}
	face_red = maxf(face_red, _signal(u, delta, d.head_world())[0])
	if fire and randf() < delta * 30.0:        # 입에서 불똥이 튄다
		burst(u.pos + Vector2(randf_range(-0.6, 0.6), 0.6), 1.2, Color(1, 0.55, 0.1), 3, true)


func _devil_hand(u: Fight.Unit, delta: float, side := "L") -> void:
	var d := stage.devil
	if not u.alive():
		if side == "L":
			d.hold_l = null
		else:
			d.release()
		d.reach = move_toward(d.reach, 0.0, delta)
		_glint(u.id, Vector3.ZERO, 0.0, RED)
		d.cue_glow(side, 0.0, RED, Vector3.ZERO)
		return
	d.reach = move_toward(d.reach, 0.35, delta * 0.8)
	var h := 0.9
	var p := u.pos - u.face * 1.0                  # 손목은 손끝보다 뒤에
	var k := 1.0 - clampf(u.st / maxf(u.total, 0.01), 0.0, 1.0)
	if u.state == "wind":
		var nx := next_hit(u)
		var left := 9.0
		if nx:                                         # 이어지는 공격은 한 대마다 다시 든다
			k = nx.t / nx.dur
			left = nx.dur - nx.t
		match u.atk.get("cue", ""):
			"slam":
				h = lerpf(1.0, 6.5, smoothstep(0.0, 0.5, k))
				if left < 0.1:
					h = 1.2
				if nx and nx.shape == "circle":
					p = u.pos.lerp(nx.pos, smoothstep(0.3, 0.8, k)) - Vector2(0, 0.8)
			"thrust":
				p -= u.face * 2.6 * smoothstep(0.0, 0.6, k)
				h = lerpf(1.0, 2.4, smoothstep(0.0, 0.6, k))
			"sweep":
				p += u.face.orthogonal() * 3.6 * smoothstep(0.0, 0.6, k)
				h = lerpf(1.0, 2.0, smoothstep(0.0, 0.6, k))
			_:
				h = 1.6 + sin(k * 22.0) * 0.4
	if struck.has(u.id):
		struck[u.id]["t"] -= delta
		var cue: String = struck[u.id]["cue"]
		if cue == "thrust":
			p += u.face * 3.2
		elif cue == "sweep":
			p -= u.face.orthogonal() * 2.6
		if struck[u.id]["t"] <= 0.0:
			struck.erase(u.id)
	if u.state == "enter":
		h = lerpf(5.0, 0.9, k)
	var w := Stage.at(p, h)
	var sig := _signal(u, delta, d.to_world(d.hands[side]["pos"]) + Vector3(0, 0.02, 0.05), 0.45)
	face_red = maxf(face_red, sig[0])                  # 손이 머리 위로 들려 안 보여도 얼굴이 붉어진다
	d.cue_glow(side, sig[0] * 0.8 + sig[1] * 0.6, sig[2], d.to_world(d.hands[side]["pos"]))
	if side == "L":
		hand_tip = w
		d.hold_l = w if d.hold_l == null else (d.hold_l as Vector3).lerp(w, 1.0 - exp(-delta * 16.0))
	else:
		w = Stage.at(p, maxf(0.05, h - 0.8))
		d.hold_tm = 0.09
		d.hold_tip = true                              # 손톱 끝으로 서고, 손톱 끝으로 친다
		var cues := {"slam": "fist" if h > 1.3 else "palm", "thrust": "spear", "sweep": "rake"}
		if struck.has(u.id):
			d.hold_pose = {"slam": "palm", "thrust": "spear", "sweep": "rake"}.get(struck[u.id]["cue"], "grab")
		else:
			d.hold_pose = cues.get(u.atk.get("cue", ""), "grab") if u.state == "wind" else "grab"
		d.hold = w if d.hold == null else (d.hold as Vector3).lerp(w, 1.0 - exp(-delta * 16.0))


# ---------------------------------------------------------------- 예고
func _teles() -> void:
	var live := {}
	var first := {}
	for te in fight.teles:                         # 차례로 터지는 것 중 다음 것
		if te.atk["shape"] in ["nails", "needles"]:
			first[te.owner.id] = mini(first.get(te.owner.id, 99), te.order)
	for te in fight.fires:                         # 타고 있는 바닥: 꽉 찬 채 일렁인다
		live[te.id] = true
		if not teles.has(te.id):
			_add_tele(te)
		var fm: MeshInstance3D = teles[te.id]
		var fs: ShaderMaterial = fm.material_override
		fs.set_shader_parameter("fill", 0.75 + 0.2 * sin(t * 9.0 + te.id))
		fs.set_shader_parameter("glow", 0.8 + 0.2 * sin(t * 13.0))
		_place(fm, te)
		if randf() < get_process_delta_time() * 14.0:
			var c := te.pos + (te.dir * te.len * randf() + te.dir.orthogonal() * te.wid * randf_range(-0.5, 0.5) if te.shape == "line" else Vector2.from_angle(randf() * TAU) * te.rad * randf())
			burst(c, 0.3, Color(1, 0.45 + randf() * 0.3, 0.05), 3, true)
	for te in fight.teles:
		live[te.id] = true
		if not teles.has(te.id):
			_add_tele(te)
		var m: MeshInstance3D = teles[te.id]
		var sm: ShaderMaterial = m.material_override
		sm.set_shader_parameter("fill", te.t / te.dur)
		if te.atk["shape"] in ["nails", "needles"]:
			var on: bool = te.order == first[te.owner.id]
			sm.set_shader_parameter("glow", 1.0 if on else 0.25)
			sm.set_shader_parameter("fill", clampf(1.0 - (te.dur - te.t) / 1.0, 0.0, 1.0))
			if spikes.has(te.id):
				var n: Node3D = spikes[te.id]
				n.position.y = lerpf(n.position.y, Stage.FLOOR, 0.25)
				n.get_child(2).light_energy = (1.6 + sin(t * 14.0) * 0.5) if on else 0.15
		_place(m, te)
	for k in teles.keys():
		if not live.has(k):
			teles[k].queue_free()
			teles.erase(k)
			if spikes.has(k):
				spikes[k].queue_free()
				spikes.erase(k)


func _place(m: MeshInstance3D, te: Fight.Tele) -> void:
	var c := te.pos
	if te.shape == "line":
		c += te.dir * te.len * 0.5
	m.position = Stage.at(c, 0.03)
	m.rotation.y = atan2(-te.dir.x, -te.dir.y)


func _add_tele(te: Fight.Tele) -> void:
	var pm := PlaneMesh.new()
	var sz := Vector2(te.wid, te.len) if te.shape == "line" else Vector2.ONE * te.rad * 2.0
	if te.atk["shape"] == "bolt":
		sz = Vector2(0.5, te.len)
	pm.size = sz * U
	var sm := ShaderMaterial.new()
	sm.shader = tele_sh
	sm.set_shader_parameter("shape", {"line": 0, "circle": 1, "arc": 2}[te.shape])
	sm.set_shader_parameter("size", sz)
	sm.set_shader_parameter("ang", te.ang)
	if fp and te.owner.def.boss and by_body(te):
		sm.set_shader_parameter("faint", FAINT)
	sm.set_shader_parameter("unblock", 1.0 if te.unblock else 0.0)
	sm.set_shader_parameter("col", Color(1.0, 0.5, 0.02) if te.atk.get("fire", false) else (Color(1.0, 0.06, 0.10) if te.unblock else Color(1.0, 0.42, 0.08)))
	var m := stage.put(pm, sm, Vector3.ZERO, self)
	m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	teles[te.id] = m
	if te.atk["shape"] in ["nails", "cage", "needles"]:
		var big := 1.0 if te.atk["shape"] != "needles" else 0.45
		var n := Node3D.new()
		n.scale = Vector3.ONE * U * big
		n.position = Stage.at(te.pos, 9.0)
		add_child(n)
		stage.put(Stage.cyl(0.3, 0.03, 3.4, 8), mats["nail"], Vector3(0, 1.6, 0), n)
		stage.put(Stage.cyl(0.62, 0.55, 0.25, 8), mats["nail"], Vector3(0, 3.4, 0), n)
		var o := OmniLight3D.new()
		o.light_color = Color(1, 0.3, 0.1)
		o.omni_range = 0.3
		o.position = Vector3(0, 2.0, 0)
		o.light_energy = 0.2
		n.add_child(o)
		n.rotation = Vector3(0.12, te.order * 2.0, 0.08)
		spikes[te.id] = n


func _bolts() -> void:
	var live := {}
	for b in fight.bolts:
		live[b.id] = true
		if not bolts.has(b.id):
			var m := stage.put(Stage.cyl(0.03, 0.03, 0.9, 6), mats["rope_hot"], Vector3.ZERO, self)
			m.scale = Vector3.ONE * U
			bolts[b.id] = m
		bolts[b.id].position = Stage.at(b.pos, 1.05)
		bolts[b.id].rotation = Vector3(PI / 2, atan2(b.dir.x, b.dir.y), 0)
	for k in bolts.keys():
		if not live.has(k):
			bolts[k].queue_free()
			bolts.erase(k)


func _ropes() -> void:
	var live := {}
	for w in fight.walls:
		live[w.id] = true
		if not ropes.has(w.id):
			var r := Node3D.new()
			add_child(r)
			for i in 4:
				var s := stage.put(Stage.cyl(0.035, 0.035, 1.0, 6), mats["rope"], Vector3.ZERO, r)
				s.set_meta("h", 0.35 + 0.38 * i)
			ropes[w.id] = r
		var a := Stage.at(w.a)
		var b := Stage.at(w.b)
		for s in ropes[w.id].get_children():
			var h: float = s.get_meta("h") * U
			var j := sin(t * (60.0 if w.tight else 3.0) + h * 900.0) * (0.0012 if w.tight else 0.0004)
			var d := b - a
			s.position = (a + b) * 0.5 + Vector3(0, h + j, 0)
			s.basis = Basis(Quaternion(Vector3.UP, d.normalized())).scaled_local(Vector3(U, d.length(), U))
			s.material_override = mats["rope_hot"] if w.tight else mats["rope"]
	for k in ropes.keys():
		if not live.has(k):
			ropes[k].queue_free()
			ropes.erase(k)


# ================================================================ 사건 -> 소리와 불꽃
func _event(e: Dictionary) -> void:
	var g: Figure = figs.get(e.get("u", -1))
	match e["k"]:
		"swing":
			sfx.play("swing", 6.0 if fp else 0.0)
		"hit":
			strike_t = 0.18
			sfx.play("slash", 3.0 if e["crit"] else 0.0, 0.85 if e["crit"] else 1.0)
			_flash(e["u"])
			burst(e["pos"], 1.1, Color(0.5, 0.02, 0.01), 12 if e["crit"] else 7)
			text(e["pos"], "%d!" % e["dmg"] if e["crit"] else str(e["dmg"]), Color(1, 0.85, 0.3) if e["crit"] else Color(1, 0.95, 0.88), 1.3 if e["crit"] else 1.0)
		"miss":
			strike_t = 0.18
		"raise":
			sfx.play("equip", -10.0)
		"roll":
			sfx.play("roll", 3.0 if fp else 0.0)
			burst(fight.pos, 0.2, Color(0.35, 0.28, 0.2), 6)
		"block":
			sfx.play("clang")
			shake = maxf(shake, 0.25)
			burst(fight.pos + fight.face * 0.6, 1.1, Color(1, 0.7, 0.3), 8, true)
		"swat":
			sfx.play("swing", 4.0, 0.8)
		"swatted":                             # 왼팔 패링이 들어갔다
			sfx.play("parry", 5.0, 0.86)
			sfx.play("clang", 0.0, 0.7)
			shake = maxf(shake, 0.7)
			burst(fight.pos + fight.face * 0.8 + fight.face.orthogonal() * 0.25, 1.35, Color(1, 0.62, 0.22), 44, true, 0.24)
			if not e["broke"]:
				text(fight.pos + fight.face * 1.4, "패링", Color(1, 0.92, 0.55), 1.5)
		"broken":
			sfx.play("boom", 2.0, 0.6)
			sfx.play_later("toll", 0.1, 0.0, 0.7)
			shake = maxf(shake, 0.9)
			ring(e["pos"], 2.4, Color(1, 0.8, 0.35))
			text(e["pos"], "자세가 무너졌다", Color(1, 0.8, 0.3), 1.8)
		"riposte":
			sfx.play("spike", 3.0, 0.65)
			sfx.play("flesh", 5.0, 0.7)
			sfx.play_later("boom", 0.05, 0.0, 0.8)
			shake = maxf(shake, 1.0)
			burst(e["pos"], 1.2, Color(0.6, 0.02, 0.01), 40)
			text(e["pos"] + Vector2(-1.3, 0.5), "치명 일격", Color(1, 0.3, 0.15), 1.8)
		"parry":
			sfx.play("parry")
			shake = maxf(shake, 0.2)
			burst(fight.pos + fight.face * 0.7, 1.2, Color(1, 0.95, 0.7), 18, true)
			text(fight.pos + fight.face, "튕겨냄", Color(1, 0.95, 0.6), 1.1)
		"hurt":
			sfx.play("flesh")
			shake = maxf(shake, 0.3 + 0.03 * e["dmg"])
			hero.hit_flash(Color(1, 0.1, 0.05))
			burst(fight.pos, 1.0, Color(0.6, 0.03, 0.02), 10)
			if not fp:
				text(fight.pos, "-%d" % e["dmg"], Color(1, 0.25, 0.18), 1.2)
		"gnaw":
			if not fp:
				text(fight.pos, "-%d" % e["dmg"], Color(0.7, 0.4, 0.8), 0.9)
		"patience":
			sfx.play("mend", 3.0, 1.4)
			stage.boon_flare("patience")
			text(fight.pos, "무효", Color(0.6, 0.8, 1), 1.1)
		"dodged":
			sfx.play("swing", 6.0, 1.5)
			if not fp:
				text(fight.pos, "회피", Color(0.8, 0.9, 1), 1.0)
			stage.boon_flare("silence")
		"heal":
			sfx.play("mend")
			text(fight.pos, "+%d" % e["n"], Color(0.5, 1, 0.55), 1.0)
		"reflect":
			_flash(e["u"])
			text(e["pos"], str(e["dmg"]), Color(0.7, 0.85, 1), 0.9)
		"splash":
			_flash(e["u"])
			text(e["pos"], str(e["dmg"]), Color(1, 0.8, 0.35), 1.2)
		"bell":
			sfx.play("holy")
			ring(fight.pos, 5.0, Color(1, 0.8, 0.35))
		"groove":
			extra["groove"] = e["n"]
		"bleed":
			sfx.play("flesh", -8.0, 1.4)
		"burst":                               # 쌓인 출혈이 터진다
			sfx.play("flesh", 4.0, 0.6)
			shake = maxf(shake, 0.35 if e["big"] else 0.2)
			ring(e["pos"], 1.6 if e["big"] else 1.1, Color(0.9, 0.03, 0.02))
			burst(e["pos"], 1.1, Color(0.65, 0.0, 0.0), 34 if e["big"] else 20)
			text(e["pos"] + Vector2(0, -0.5), "출혈 %d!" % e["dmg"], Color(1, 0.12, 0.08), 1.6 if e["big"] else 1.35)
		"ignite":
			burst(e["pos"], 0.7, Color(1, 0.45, 0.05), 8, true)
		"freeze":
			sfx.play("clang", -2.0, 1.7)
			burst(e["pos"], 1.0, Color(0.6, 0.85, 1.0), 18, true)
			text(e["pos"], "빙결", Color(0.65, 0.9, 1), 1.2)
		"zap":
			_flash(e["u"])
			sfx.play("spike", -3.0, 1.8)
			for i in 5:                            # 위에서 내리꽂히는 불꽃 줄기
				burst(e["pos"], 0.4 + 0.7 * i, Color(0.75, 0.8, 1.0), 4, true)
			text(e["pos"], str(e["dmg"]), Color(0.8, 0.85, 1), 1.1)
		"ward":
			sfx.play("clang", -8.0, 1.4)
			text(fight.pos, "보호막 -%d" % e["n"], Color(0.7, 0.85, 1), 1.0)
		"whirl":                               # 칼바람: 한 바퀴 휩쓸기
			sfx.play("swing", 6.0, 0.7)
			shake = maxf(shake, 0.2)
			spin = 1.0
			ring(e["pos"], e["rad"], Color(0.55, 1.0, 0.9))
			ring(e["pos"], e["rad"] * 0.6, Color(0.8, 1.0, 0.95))
		"nova":
			var nc: Color = {"ice": Color(0.6, 0.88, 1.0), "poison": Color(0.45, 0.85, 0.2), "soul": Color(0.55, 0.85, 0.7), "holy": Color(1.0, 0.88, 0.5)}[e["kind"]]
			sfx.play({"ice": "clang", "poison": "flesh", "soul": "swing", "holy": "holy"}[e["kind"]], -4.0, 1.3 if e["kind"] == "ice" else 0.7)
			ring(e["pos"], e["rad"], nc)
			burst(e["pos"], 0.8, nc, 22, true)
		"chant":
			sfx.play("toll", 0.0, 1.2 if e["heal"] else 0.8)
			ring(e["pos"], minf(e["rad"], 6.0), Color(1, 0.8, 0.35) if e["heal"] else Color(1, 0.25, 0.15))
		"mended":
			text(e["pos"], "+%d" % e["n"], Color(1, 0.75, 0.45), 1.0)
			burst(e["pos"], 1.0, Color(1, 0.8, 0.35), 8, true)
		"hasted":
			text(e["pos"], "재촉", Color(1, 0.4, 0.25), 1.0)
		"guarded":
			sfx.play("clang", -7.0, 0.8)
			burst(e["pos"], 1.0, Color(0.4, 0.25, 0.12), 5)
		"wave":
			ring(fight.pos, 3.5, Color(0.75, 0.8, 0.9))
		"revive":
			sfx.play("holy")
			ring(fight.pos, 2.5, Color(1, 0.9, 0.6))
			text(fight.pos, "아직이다", Color(1, 0.92, 0.65), 1.6)
		"turn":
			text(fight.pos, "%d / 5" % e["n"], Color(1, 0.8, 0.25), 1.1)
		"king":
			sfx.play("holy", 4.0, 0.7)
			sfx.play("boom", 0.0, 0.8)
			shake = maxf(shake, 0.7)
			hero.hit_flash(Color(1, 0.8, 0.2))
			ring(fight.pos, 5.0, Color(1, 0.78, 0.2))
			burst(fight.pos, 1.2, Color(1, 0.75, 0.2), 40, true)
			text(fight.pos, "왕이 깨어났다", Color(1, 0.82, 0.25), 1.8)
		"drip":
			var pc := Color(0.25, 0.55, 0.1) if e.get("poison", false) else (Color(1, 0.45, 0.05) if e.get("burn", false) else Color(0.5, 0.0, 0.0))
			burst(e["pos"], 0.8, pc, 4)
			text(e["pos"], str(e["dmg"]), Color(0.5, 0.9, 0.25) if e.get("poison", false) else (Color(1, 0.6, 0.2) if e.get("burn", false) else Color(0.9, 0.12, 0.1)), 0.8)
		"poison":
			sfx.play("flesh", -12.0, 0.7)
		"stun":
			sfx.play("clang", -4.0, 0.7)
			shake = maxf(shake, 0.2)
			text(e["pos"], "기절", Color(1, 0.95, 0.55), 1.1)
		"jab":
			struck[e["u"]] = {"cue": _jab_cue(fight.units.filter(func(u): return u.id == e["u"])[0]), "t": 0.2}
			sfx.play("swing", -2.0, 1.35)
		"flick":
			var d := stage.devil
			d.hold_at(d.to_world(d.hands["R"]["pos"]), "flick", 0.035)      # 손목은 그대로 두고 손가락만 편다
			finger_t = FINGER_STAY
			sfx.play("slam", -6.0, 1.7)
			sfx.play("tumble", -2.0, 1.3)
			shake = maxf(shake, 0.3)
			_flash(e["u"])
			burst(e["from"], 1.1, Color(1, 0.75, 0.35), 16, true)
			ring(e["from"], 1.3, Color(1, 0.6, 0.25))
			text(e["pos"] + Vector2(0, -1.5), "공격 끊음!" if e["cut"] else "튕!", Color(1, 0.8, 0.35), 1.1)
		"switch":
			text(fight.pos + Vector2(0, -0.6), {"charge": "돌격!", "guard": "수비!", "hunt": "사냥!"}[e["tac"]], Color(1, 0.85, 0.4), 1.2)
		"die":
			if e["u"] in knots:
				burst(e["pos"], 0.8, Color(0.8, 0.02, 0.02), 14)
			else:
				sfx.play("tumble", 0.0, 0.8)
				burst(e["pos"], 0.8, Color(0.25, 0.18, 0.12), 16)
		"cut":
			sfx.play("snip", 3.0)
		"wall":
			sfx.play("thread")
		"tight":
			sfx.play("thread", 4.0, 1.35)
		"ready":
			sfx.play("crawl", -4.0)
		"wind":
			if e["boss"]:
				sfx.play("creak", 9.0, 0.7)
				if e["cue"] == "thrust":
					sfx.play_later("spike", 0.15, -5.0, 0.6)
			else:
				sfx.play("creak", -2.0, 1.3)
		"toll":
			sfx.play("toll", 2.0 if fp else -5.0, 1.0 if fp else 1.35)
			shake = maxf(shake, 0.06)
		"plant":
			sfx.play_later("spike", 0.12 + 0.22 * e["i"], 0.0, 0.85)
		"shoot":
			sfx.play("shoot")
		"stick":
			sfx.play("spike", -8.0, 1.5)
		"boom":
			struck[e["u"]] = {"cue": e["cue"], "t": 0.35}
			var big: bool = e["boss"]
			if e["shape"] == "circle":
				sfx.play("boom", 2.0 if big else -5.0, 1.0 if big else 1.4)
				shake = maxf(shake, 0.8 if big else 0.25)
				ring(e["pos"], e["rad"], Color(1, 0.35, 0.12))
				burst(e["pos"], 0.2, Color(0.3, 0.2, 0.13), 24)
			else:
				sfx.play("spike" if e["cue"] == "thrust" else "swing", 2.0 if big else -3.0, 0.8 if big else 1.2)
				if big:
					shake = maxf(shake, 0.3)
		"open":
			if g and fp and fight.riposte == null:
				text(fight.units.filter(func(u): return u.id == e["u"])[0].pos, "빈틈", Color(1, 0.9, 0.5), 1.4)
		"half":
			sfx.say("growl", 0.0, 0.8, true)
			shake = maxf(shake, 0.6)
			if fp:
				text(fight.pos + fight.face * 2.0, "%d페이지" % e.get("phase", 2), Color(1, 0.45, 0.2), 1.6)
		"fire":
			sfx.play("boom", 0.0, 0.7)
			burst(e["pos"], 0.6, Color(1, 0.5, 0.05), 20, true)
	said.emit(e["k"], e)


func _flash(id: int) -> void:
	if figs.has(id):
		figs[id].hit_flash()


func burst(p: Vector2, h: float, c: Color, n: int, spark := false, size := 1.0) -> void:
	var e := CPUParticles3D.new()
	var q := BoxMesh.new()
	q.size = Vector3.ONE * 0.09 * U * size
	var m := Stage.mat(c, 0.8, 0.0, 4.0 if spark else 0.25)
	q.material = m
	e.mesh = q
	e.amount = n
	e.one_shot = true
	e.explosiveness = 0.95
	e.lifetime = 0.55
	e.direction = Vector3.UP
	e.spread = 75.0
	e.initial_velocity_min = 1.5 * U
	e.initial_velocity_max = 5.0 * U
	e.gravity = Vector3(0, -11.0 * U, 0)
	e.scale_amount_min = 0.5
	e.scale_amount_max = 1.5
	e.position = Stage.at(p, h)
	add_child(e)
	e.emitting = true
	get_tree().create_timer(1.2).timeout.connect(e.queue_free)


func ring(p: Vector2, r: float, c: Color) -> void:
	var tm := TorusMesh.new()
	tm.inner_radius = 0.95
	tm.outer_radius = 1.0
	tm.rings = 40
	tm.ring_segments = 6
	var m := Stage.mat(c, 1.0, 0.0, 2.5)
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	var mi := stage.put(tm, m, Stage.at(p, 0.1), self)
	mi.scale = Vector3.ONE * U * 0.3
	var tw := mi.create_tween().set_parallel()
	tw.tween_property(mi, "scale", Vector3(r, 1.0, r) * U, 0.35).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_CUBIC)
	tw.tween_property(m, "albedo_color:a", 0.0, 0.4)
	tw.chain().tween_callback(mi.queue_free)


func text(p: Vector2, s: String, c: Color, k := 1.0) -> void:
	var l := Label3D.new()
	l.text = s
	l.font = font
	l.font_size = 64
	l.outline_size = 18
	l.modulate = c
	l.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	l.no_depth_test = true
	l.fixed_size = true
	l.pixel_size = 0.00062 * k
	l.position = Stage.at(p, 2.1 if not fp else 1.6) + Vector3(randf_range(-0.01, 0.01), 0, 0)
	add_child(l)
	texts.append(l)
	if texts.size() > 40:
		texts = texts.filter(func(x): return is_instance_valid(x))
	var tw := l.create_tween().set_parallel()
	tw.tween_property(l, "position:y", l.position.y + (0.05 if not fp else 0.02), 0.8)
	tw.tween_property(l, "modulate:a", 0.0, 0.35).set_delay(0.5)
	tw.tween_property(l, "outline_modulate:a", 0.0, 0.35).set_delay(0.5)
	tw.chain().tween_callback(l.queue_free)


## 악마가 던진 병사가 나무 위를 두 번 구르고, 떨어진 검을 주워 나를 올려다본다
# 악마의 손에 쥐인 채 끌려 나온다
func hold_hero() -> void:
	clear()
	hero_at(Vector2(0, 1.5))
	act("held")


func _held() -> void:
	var gr := stage.devil.grip()
	hero.quaternion = gr.basis.get_rotation_quaternion()
	hero.position = gr.origin - gr.basis.y * -0.012       # 어깨 위가 손 밖으로 나온다
	hero.inner.rotation = Vector3(0, sin(t * 5.0) * 0.12, sin(t * 7.3) * 0.08)


# 쥐고 있던 자리에서 던져져 탁자에 떨어지고, 구르고, 나를 보며 무릎을 꿇는다
func toss_in(sec := 3.4) -> void:
	if hero_act != "held":
		hold_hero()
		_held()
	hero_act = "tossed"
	var from := hero.position
	var a := Stage.at(Vector2(0, -2.5))
	var b := Stage.at(Vector2(0, 1.5))
	var q0 := hero.quaternion
	hero.inner.rotation = Vector3.ZERO
	var tw := hero.create_tween()
	tw.tween_method(func(k: float):
		var p := from.lerp(a, k)
		hero.quaternion = q0.slerp(Quaternion.IDENTITY, minf(1.0, k * 3.0))
		p.y = lerpf(from.y, a.y, k * k) + sin(k * PI) * 0.12
		hero.position = p
		_tumble(k * 9.0), 0.0, 1.0, sec * 0.22)
	tw.tween_callback(func(): sfx.play("tumble"); shake = 0.15)
	tw.tween_method(func(k: float):
		var p := a.lerp(b, k)
		p.y = Stage.FLOOR + absf(sin(k * PI * 2.0)) * 0.035 * (1.0 - k) + 0.02 * (1.0 - k)
		hero.position = p
		_tumble(9.0 + (4.0 * PI - 9.0 + 2.0 * PI) * k), 0.0, 1.0, sec * 0.38)
	tw.tween_callback(func():
		hero.inner.rotation = Vector3.ZERO
		hero.position = b
		act("crouch")                          # 엎드린 채 숨을 고른다
		sfx.play("equip"))
	tw.tween_interval(sec * 0.16)
	tw.tween_callback(func(): act("kneel"); sfx.play("lock", -10.0))
