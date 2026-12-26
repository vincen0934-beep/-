class_name Fight
extends RefCounted
## 전투 판정. 화면을 모른다. 1/60초씩 step(의도) 를 부르면 진행된다.
## 일반전의 자동 병사(auto_ai.gd)와 보스전의 플레이어 입력(main.gd)이 똑같은 "의도"를 넣고 똑같은 코드로 판정받는다.
## 자리: x 오른쪽, y 플레이어 쪽. 단위는 병사 기준 1 m. 전투별 횟수(cnt)는 이 인스턴스에만 있다.

const DT := 1.0 / 60.0
const HALF := Vector2(8.0, 6.6)
const CRIT_MUL := 1.8                      # 치명타는 기본 공격의 1.8배
## 전술별 몸놀림. 곱하기는 기본값에, armor 와 cleave(앞의 다른 적도 함께 베는 비율)는 더하기
const TAC := {
	"charge": {"speed": 1.15, "interval": 0.9, "atk": 1.0, "armor": 0, "dodge": 1.0, "cleave": 0.3},
	"guard": {"speed": 0.9, "interval": 1.2, "atk": 1.0, "armor": 1, "dodge": 1.0, "cleave": 0.0},
	"hunt": {"speed": 1.15, "interval": 0.92, "atk": 0.85, "armor": -1, "dodge": 1.35, "cleave": 0.0},
}
const BLEED_EVERY := 2.0                   # 출혈: 쌓여 있는 동안 2초마다 피해 1
const BLEED_BURST := 10                    # 10이 쌓이면 한 번 터지고
const BLEED_MAX := 15                      # 15가 되면 더 크게 터지고 처음부터 다시 쌓인다
const BURST_BASE := 5.0                    # 터지는 피해 = 5 + 최대 체력의 5% (많아야 14)
const BURST_HP := 0.05
const BURST_HP_MAX := 14.0
const BURST_BOSS := 0.7                    # 보스에게는 터지는 피해가 30% 덜 들어간다
const BURST_BIG := 1.5                     # 15에서 터질 때의 배수
const CHARGE_BLEED := 3                    # 돌격 첫 타: 출혈 3, 독 6초
const BURN_MAX := 5                        # 화상: 1초마다 (쌓인 수 x 0.4, 올림) 피해. 4초 동안 더 쌓이지 않으면 꺼진다
const BURN_TIME := 4.0
const CHILL_MAX := 6                       # 냉기가 이만큼 쌓이면 얼어붙는다
const FREEZE := 0.8
const FREEZE_CD := 4.0                     # 녹은 뒤 다시 냉기가 쌓이기까지 (보스는 2배)
const BOLT_EVERY := 5
const ECHO_EVERY := 7                      # 시너지로만 켜졌을 때. 태엽 심장은 5
const SOUL_MAX := 6
const POISON_TIME := 6.0
const POISON_EVERY := 1.5
const POISON_CUT := 0.8                    # 독에 걸린 적의 공격은 80% 로
const STUN_TIME := 0.5
const STUN_CRIT := 0.2
const HERO_R := 0.35
const REACH := 1.55                        # 칼끝이 닿는 거리 (적 반지름은 따로 더한다)
const SWING := 0.16                        # 휘두르기 시작부터 맞을 때까지
const BLOCK_CUT := 0.7
const PARRY := 0.25
const DODGE_INV := 0.25
const DODGE_TIME := 0.32
const DODGE_SPEED := 9.0
const BUFFER := 0.15
const MAX_WIND := 2                        # 동시에 공격을 준비하는 적의 수 (피할 틈을 남긴다). 적이 5, 8마리를 넘으면 하나씩 는다
const WHIRL_EVERY := 7                     # 칼바람: 몇 타마다 몸을 돌려 휩쓰는가
const WHIRL_RAD := 3.0
const CLEAVE_ANG := 100.0
# 패링 (투구 안 보스전): 왼팔의 방패를 휘둘러 쳐낸다. 빗나가면 되돌아올 때까지 무방비다
const SWAT_UP := 0.10                      # 팔을 당기는 시간. 아직 쳐내지 못한다
const SWAT_ON := 0.24                      # 쳐낼 수 있는 시간
const SWAT_ALL := 0.72                     # 팔이 제자리로 돌아올 때까지
const POSTURE := 2                         # 보스를 이만큼 패링하면 자세가 무너진다
const BROKEN_TIME := 3.2                   # 무너져 있는 시간
const RIPOSTE_MUL := 3.0                   # 치명 일격: 무너진 적에게 넣는 첫 공격
const JAB_EVERY := 1.6                     # 평타: 붙은 적이 이 간격으로 짧게 친다 (바닥 예고 없음, 방패로 막힌다)
const JAB_GAP := 1.5                       # 여럿이 붙어도 평타는 번갈아 친다: 누가 친 뒤 다음 평타까지
const JAB_WIND := 0.25                     # 팔을 들고 나서 맞을 때까지
const JAB_REACH := 1.15                    # 몸과 몸 사이가 이보다 가까울 때
const FLICK_MAX := 2                       # 악마의 손가락(튕기기): 일반전 한 번에 쓸 수 있는 횟수
const FLICK_FREE := 1                      # 그중 공짜인 횟수
const FLICK_COST := 5                      # 그다음부터 드는 영혼 조각 (전투가 끝날 때 RunState 가 뺀다)
const FLICK_STUN := 0.5
const FLICK_PUSH := 2.2                    # 병사 반대쪽으로 밀려나는 거리
const FLICK_SLOW := 0.4                    # 강한 공격을 준비하는 동안의 전투 속도 (튕길 수 있을 때만)
const STRONG_DMG := 10                     # 강한 공격 = 방어 불가이거나 기본 피해가 이만큼 이상


class Unit:
	var id := 0
	var def: EnemyDef
	var name := ""
	var pos := Vector2.ZERO
	var face := Vector2(0, 1)
	var hp := 1
	var max_hp := 1
	var state := "enter"                   # enter idle wind recover open dash dead
	var st := 0.0                          # 지금 상태로 남은 시간
	var total := 1.0
	var cd := 0.6
	var atk := {}
	var last := ""
	var bleed := 0                         # 쌓인 출혈
	var bleed_tick := 0.0
	var poison := 0.0                      # 독: 길고 약하다. 걸린 동안 이 적의 공격이 약해진다
	var poison_tick := 0.0
	var burn := 0                          # 쌓인 화상
	var burn_t := 0.0
	var burn_tick := 0.0
	var chill := 0                         # 쌓인 냉기
	var chill_cd := 0.0
	var ice := 0.0                         # 얼어 있는 남은 시간
	var stun := 0.0                        # 기절: 아무것도 못 하고 치명타를 더 잘 맞는다
	var marked := false                    # 돌격: 첫 타를 이미 맞았다
	var phase := 1                         # 보스 페이지
	var link: Unit = null                  # 보스의 다른 부분: 맞으면 본체 체력이 준다
	var hits := 0                          # 되받아치기용
	var posture := 0                       # 패링당한 횟수. POSTURE 가 되면 무너진다
	var forced := ""                       # 다음에 반드시 쓸 공격
	var jab_cd := 0.8                      # 다음 평타까지
	var jab_t := -1.0                      # 평타를 휘두르는 중. 음수면 아님
	var hidden := false                    # 뛰어올라 때릴 수 없음
	var side := 1.0
	var fast := 0.0                        # 서기의 재촉: 공격 준비와 간격이 짧아지는 남은 시간

	func alive() -> bool:
		return state != "dead"

	func touchable() -> bool:
		return state != "dead" and state != "enter" and not hidden


class Tele:                                # 바닥에 그려지는 공격 예고
	var id := 0
	var shape := "line"
	var pos := Vector2.ZERO
	var dir := Vector2(0, 1)
	var len := 1.0
	var wid := 1.0
	var rad := 1.0
	var ang := 45.0
	var t := 0.0
	var dur := 1.0
	var dmg := 0
	var unblock := false
	var owner: Unit
	var atk := {}
	var last := true                       # 이 예고가 끝나면 주인의 준비도 끝난다
	var dodged := false                    # 이 공격을 보고 회피를 눌렀는가
	var order := 0
	var wall = null

	func covers(p: Vector2, r := HERO_R) -> bool:
		var d := p - pos
		match shape:
			"circle":
				return d.length() <= rad + r * 0.5
			"arc":
				if d.length() > rad + r:
					return false
				return d.length() < 0.5 or absf(rad_to_deg(dir.angle_to(d))) <= ang
		var a := d.dot(dir)
		return a >= -r and a <= len + r and absf(d.cross(dir)) <= wid * 0.5 + r


class Bolt:
	var id := 0
	var pos := Vector2.ZERO
	var dir := Vector2.ZERO
	var left := 14.0
	var dmg := 0
	var owner: Unit
	var name := ""
	var dodged := false
	var tail := false                      # 부채로 쏜 것 중 둘째부터 (한 번의 공격으로 센다)


class Wall:                                # 길을 막는 실
	var id := 0
	var a := Vector2.ZERO
	var b := Vector2.ZERO
	var life := 6.0
	var knot: Unit
	var owner: Unit
	var dmg := 0
	var atk := {}
	var tight := false
	var cage := false


var rng := RandomNumberGenerator.new()
var time := 0.0
var steps := 0
var result := 0                            # 0 진행 / 1 승리 / -1 패배
var units: Array[Unit] = []
var teles: Array[Tele] = []
var bolts: Array[Bolt] = []
var walls: Array[Wall] = []
var fires: Array[Tele] = []                # 바닥에 남아 타는 곳 (3막 보스의 불바다)
var sched: Array = []                      # 나중에 할 일 {t, call}
var events: Array = []                     # 화면과 소리가 가져가는 사건
var next_id := 1
var boss_fight := false
var foe_dmg := 1.0
var purse := 0                             # 이 전투에서 쓸 수 있는 영혼 조각 (main 이 넣는다)
var flicks := 0                            # 튕긴 횟수
var flick_spent := 0                       # 전투가 끝나면 낼 영혼 조각
var drill := false                         # 튜토리얼: 아무도 죽지 않고, 튕기기 횟수가 줄지 않는다
var practice := false                      # 보스 등장 전 시험 시간: 적이 없어도 끝나지 않는다

# ---- 병사
var pos := Vector2(0, 4.2)
var face := Vector2(0, -1)
var hp := 40
var max_hp := 40
var atk := 6
var interval := 1.0
var armor := 1
var crit := 0.05
var speed := 3.2
var dodge_cd_max := 1.5
var dmg_mul := 1.0
var tactic := ""
var stun_ready := false                    # 수비: 튕겨낸 뒤 첫 공격이 적을 기절시킨다
var has := {}                              # 효과 이름 -> 수치
var boons := {}
var x := {}                                # 장비와 시너지가 더한 수치 (RunState.EXTRA)
var ward := 0                              # 보호막: 피해를 대신 받는다
var soul := 0                              # 묘지: 이 전투 동안 얻은 공격력
var turns := 0                             # 왕의 무게: 이어서 넘긴 공격 수
var king := false                          # 왕이 깨어났다
var revived := false
var regen_t := 0.0

var atk_cd := 0.0
var swing := -1.0
var buf_atk := 0.0
var buf_dodge := 0.0
var dodge_t := 0.0
var dodge_dir := Vector2.ZERO
var dodge_cd := 0.0
var inv := 0.0
var blocking := false
var block_t := 0.0
var parry_ok := true
var swat := -1.0                           # 패링을 휘두른 뒤 지난 시간. 음수면 아님
var swat_hit := false                      # 쳐냈다: 바로 공격으로 이어갈 수 있다
var buf_swat := 0.0
var riposte: Unit = null                   # 자세가 무너져 치명 일격을 기다리는 적
var jab_gap := 0.0
var lower_t := 9.0                         # 방패를 내린 뒤 지난 시간
var moving := Vector2.ZERO
var slow_t := 0.0
var counter_t := 0.0                       # 막은 직후 반격할 수 있는 시간
var revenge_t := 0.0
var silence := false
var cnt := {"hit": 0, "block": 0, "combo": 0, "combo_id": -1, "patience": false}
var cds := {}                              # 효과별 재사용 대기
var hunger_t := 0.0
var shade_t := 0.0                         # 그림자 망토: 구른 뒤 빨라지는 시간
var backstab_t := 0.0                      # 그림자 단도: 구른 뒤 다음 한 방
var stats := {"taken": {}, "blocked": 0, "bleed": 0, "reflect": 0, "bell": 0, "heal": 0, "dodged": 0, "dealt": 0, "parry": 0, "swat": 0, "riposte": 0, "hunger": 0, "poison": 0, "stun": 0, "echo": 0, "burst": 0, "burn": 0, "bolt": 0, "warded": 0, "cleave": 0, "wave": 0}


# st: RunState.combat_stats()
func setup(st: Dictionary, enc: EncounterDef, seed_value: int, tac := "") -> void:
	rng.seed = seed_value
	hp = st["hp"]
	max_hp = st["max_hp"]
	atk = st["atk"]
	armor = st["armor"]
	crit = st["crit"]
	interval = st["interval"]
	speed = st["speed"]
	dodge_cd_max = st["dodge_cd"]
	dmg_mul = st["dmg"]
	has = st["effects"]
	boons = st["boons"]
	x = {}
	for k in RunState.EXTRA:
		x[k] = st.get(k, 0)
	ward = int(x["ward"])
	soul = int(x["soul_start"])
	boss_fight = enc.boss
	foe_dmg = enc.dmg_mul
	tactic = tac                               # 처음 고른 전술은 보스전(1인칭)에도 그대로
	for u in enc.units:
		var n := add_unit(DB.enemy(u["e"]), Vector2(u["x"], u["y"]))
		n.max_hp = roundi(n.max_hp * enc.hp_mul)
		n.hp = n.max_hp
	if has.has("sip"):
		heal(int(has["sip"]["heal"]))


func add_unit(def: EnemyDef, p: Vector2) -> Unit:
	var u := Unit.new()
	u.id = _id()
	u.def = def
	u.name = def.name
	u.pos = p
	u.hp = def.max_hp
	u.max_hp = def.max_hp
	u.state = "idle" if def.fixed else "enter"
	u.st = 1.4 + 0.35 * units.size()
	u.total = u.st
	u.cd = 0.3 + 0.7 * units.size() + rng.randf() * 0.4
	u.side = 1.0 if rng.randf() < 0.5 else -1.0
	if def.special == "weaver":
		u.forced = "thread"
		u.cd = 0.1
	units.append(u)
	return u


func _id() -> int:
	next_id += 1
	return next_id


func ev(k: String, d := {}) -> void:
	d["k"] = k
	events.append(d)


func take_events() -> Array:
	var e := events
	events = []
	return e


func foes() -> Array:                      # 살아 있는 적 (매듭 빼고)
	return units.filter(func(u): return u.alive() and not u.def.fixed)


func later(t: float, c: Callable) -> void:
	sched.append({"t": time + t, "c": c})


# ================================================================ 한 걸음
## 의도: move(방향, 길이 0~1) face(방향) attack block dodge(방향, 0이면 안 함)
func step(it: Dictionary) -> void:
	if result != 0:
		return
	time += DT
	steps += 1
	var due := sched.filter(func(s): return s["t"] <= time)
	if not due.is_empty():
		sched = sched.filter(func(s): return s["t"] > time)
		for s in due:
			s["c"].call()
	_step_hero(it)
	for u in units.duplicate():
		if u.alive():
			_step_unit(u)
	_step_teles()
	_step_bolts()
	_step_walls()
	_step_dots()
	_step_fires()
	if drill:
		hp = max_hp
		for u in units:
			u.hp = u.max_hp
	# 동시에 쓰러지면 패배
	if hp <= 0:
		result = -1
		ev("dead")
	elif foes().is_empty() and not practice:
		result = 1
		teles.clear()
		bolts.clear()
		walls.clear()
		fires.clear()
		sched.clear()
		ev("win")


# ================================================================ 악마의 손가락: 튕기기 (일반전만)
## 난수를 쓰지 않는다. 한 번도 튕기지 않으면 전투는 이 기능이 없을 때와 똑같이 흘러간다
func flick_left() -> int:
	return maxi(0, FLICK_MAX - flicks)


func flick_cost() -> int:
	return 0 if flicks < FLICK_FREE else FLICK_COST


func flick_ready() -> bool:                    # 횟수와 조각이 남아 있는가
	return not boss_fight and not practice and result == 0 and flick_left() > 0 and purse - flick_spent >= flick_cost()


func flickable(u: Unit) -> bool:               # 튕길 수 있는 대상인가
	return not boss_fight and u != null and u.touchable() and not u.def.fixed and not u.def.boss


func can_flick(u: Unit) -> bool:
	return flick_ready() and flickable(u)


func flick(u: Unit) -> bool:
	if not can_flick(u):
		return false
	if not drill:
		flick_spent += flick_cost()
		flicks += 1
	var from := u.pos
	var d := u.pos - pos
	var dir := d.normalized() if d.length() > 0.01 else face
	u.pos = (u.pos + dir * FLICK_PUSH).clamp(-HALF + Vector2.ONE * u.def.radius, HALF - Vector2.ONE * u.def.radius)
	u.pos.y = minf(u.pos.y, u.def.reach_max)
	var cut := u.state == "wind"
	_cancel(u)
	u.stun = maxf(u.stun, FLICK_STUN)
	if u.state != "open" or u.st < FLICK_STUN:
		_open(u, FLICK_STUN)
	ev("flick", {"u": u.id, "from": from, "pos": u.pos, "dir": dir, "cut": cut})
	return true


static func strong(a: Dictionary) -> bool:
	return a.get("unblock", false) or int(a.get("dmg", 0)) >= STRONG_DMG


## 화면이 전투를 흘려보내는 빠르기. 걸음 수만 달라지고 판정은 그대로다
func pace() -> float:
	if flick_ready() and units.any(func(u): return u.state == "wind" and strong(u.atk) and flickable(u)):
		return FLICK_SLOW
	return 1.0


# ================================================================ 병사
func tac(k: String, base = 1.0):
	return TAC[tactic][k] if TAC.has(tactic) else base


func speed_now() -> float:
	return speed * tac("speed")


func dodge_max_now() -> float:
	return dodge_cd_max * tac("dodge")


## 구르기는 사냥만 할 수 있다 (전술이 없는 시험용 전투는 모두 가능)
func can_roll() -> bool:
	return tactic == "hunt" or tactic == ""


func armor_now() -> int:
	var a := armor + int(tac("armor", 0))
	if has.has("wax") and time < float(has["wax"]["time"]):
		a += int(has["wax"]["armor"])
	if king:
		a += int(has["king"]["armor"])
	return a


func interval_now() -> float:
	var k := 1.0 - float(has["shade"]["mul"]) if has.has("shade") and shade_t > 0.0 else 1.0
	if king:
		k *= 1.0 - float(has["king"]["fast"])
	if x["start_fast"] > 0.0 and time < 8.0:
		k *= 1.0 - float(x["start_fast"])
	if x["low_fast"] > 0.0 and low():
		k *= 1.0 - float(x["low_fast"])
	return maxf(0.3, _interval() * tac("interval") * k)


func low() -> bool:
	return hp <= max_hp * 0.5


func _interval() -> float:
	if has.has("penance") and hp <= max_hp * float(has["penance"]["at"]):
		return interval * (1.0 - float(has["penance"]["mul"]))
	return interval


func _step_hero(it: Dictionary) -> void:
	for k in cds:
		cds[k] = maxf(0.0, cds[k] - DT)
	atk_cd = maxf(0.0, atk_cd - DT)
	dodge_cd = maxf(0.0, dodge_cd - DT)
	shade_t = maxf(0.0, shade_t - DT)
	backstab_t = maxf(0.0, backstab_t - DT)
	inv = maxf(0.0, inv - DT)
	revenge_t = maxf(0.0, revenge_t - DT)
	counter_t = maxf(0.0, counter_t - DT)
	lower_t += DT
	jab_gap = maxf(0.0, jab_gap - DT)
	buf_atk = BUFFER if it.get("attack", false) else maxf(0.0, buf_atk - DT)
	buf_swat = BUFFER if it.get("parry", false) else maxf(0.0, buf_swat - DT)
	if riposte != null and (not riposte.alive() or riposte.state != "open"):
		riposte = null
	var dd: Vector2 = it.get("dodge", Vector2.ZERO)
	if dd != Vector2.ZERO:
		buf_dodge = BUFFER
		dodge_dir = dd.normalized()
	else:
		buf_dodge = maxf(0.0, buf_dodge - DT)
	var f: Vector2 = it.get("face", face)
	if f.length() > 0.01 and dodge_t <= 0.0:
		face = f.normalized()
	# --- 회피
	if buf_dodge > 0.0 and dodge_cd <= 0.0 and dodge_t <= 0.0 and can_roll():
		buf_dodge = 0.0
		swing = -1.0
		swat = -1.0
		_lower()
		dodge_t = DODGE_TIME
		dodge_cd = dodge_max_now()
		if has.has("shade"):
			shade_t = float(has["shade"]["time"])
		if has.has("backstab"):
			backstab_t = float(has["backstab"]["time"])
		inv = DODGE_INV
		for te in teles:                       # 위협을 보고 굴렀다면, 맞지 않았을 때 회피 성공
			if te.covers(pos, 0.5):
				te.dodged = true
		for b in bolts:
			var d := pos - b.pos
			if d.dot(b.dir) > 0.0 and d.length() < 6.0 and absf(d.cross(b.dir)) < 0.9:
				b.dodged = true
		ev("roll", {"dir": dodge_dir})
	if dodge_t > 0.0:
		dodge_t -= DT
		_move(dodge_dir * DODGE_SPEED * DT * clampf(dodge_t / DODGE_TIME * 1.5, 0.3, 1.0))
		moving = Vector2.ZERO
		return
	# --- 휘두르는 중
	if swing >= 0.0:
		swing -= DT
		if swing < 0.0:
			_strike()
	# --- 패링
	if swat >= 0.0:
		swat += DT
		if swat >= SWAT_ALL or swat_hit and buf_atk > 0.0 and atk_cd <= 0.0:
			swat = -1.0
	if buf_swat > 0.0 and swat < 0.0 and swing < 0.0:
		buf_swat = 0.0
		swat = 0.0
		swat_hit = false
		_lower()
		ev("swat")
	# --- 방어
	var want: bool = it.get("block", false) and swing < 0.0 and swat < 0.0
	if want and not blocking:
		blocking = true
		block_t = 0.0
		parry_ok = lower_t > 0.3               # 방패를 연타해도 정확한 방어가 이어지지 않게
		ev("raise")
	elif not want and blocking:
		_lower()
	if blocking:
		block_t += DT
	# --- 공격
	if buf_atk > 0.0 and atk_cd <= 0.0 and swing < 0.0 and swat < 0.0 and not blocking:
		buf_atk = 0.0
		swing = SWING
		atk_cd = interval_now()
		ev("swing")
	# --- 이동
	var mv: Vector2 = it.get("move", Vector2.ZERO)
	mv = mv.limit_length(1.0)
	var sp := speed_now() * (0.45 if blocking or swat >= 0.0 else (0.55 if swing >= 0.0 else 1.0))
	moving = mv * sp
	_move(moving * DT)


func _lower() -> void:
	if blocking:
		blocking = false
		lower_t = 0.0


func _move(d: Vector2) -> void:
	var old := pos
	pos += d
	for u in units:                            # 적의 몸을 밀고 지나가지 못한다
		if u.touchable():
			var v := pos - u.pos
			var m := u.def.radius + HERO_R
			if v.length() < m and dodge_t <= 0.0:
				pos = u.pos + (v.normalized() if v.length() > 0.001 else Vector2(0, 1)) * m
	for w in walls:
		_wall_stop(w, old)
	pos = pos.clamp(-HALF + Vector2.ONE * HERO_R, HALF - Vector2.ONE * HERO_R)


func _wall_stop(w: Wall, old: Vector2) -> void:
	var ab := w.b - w.a
	var n := ab.orthogonal().normalized()
	var s0 := (old - w.a).dot(n)
	var s1 := (pos - w.a).dot(n)
	var t := (pos - w.a).dot(ab) / ab.length_squared()
	if t < -0.02 or t > 1.02:
		return
	var side := 1.0 if s0 >= 0.0 else -1.0
	if s1 * side < 0.32:
		pos += n * (side * 0.32 - s1)


func target_at(dir: Vector2) -> Unit:
	var best: Unit = null
	var bv := 99.0
	for u in units:
		if not u.touchable():
			continue
		var d := u.pos - pos
		var gap := d.length() - u.def.radius
		if gap > REACH:
			continue
		var a := absf(rad_to_deg(dir.angle_to(d))) if d.length() > 0.3 else 0.0
		if a > 60.0:
			continue
		var v := gap + a * 0.02
		if v < bv:
			bv = v
			best = u
	return best


func _strike() -> void:
	var u := target_at(face)
	if u == null:
		ev("miss")
		return
	var body := main_of(u)                     # 출혈, 독, 화상, 냉기는 본체 하나에 쌓인다
	var a := atk + soul
	if body.burn > 0:
		a += int(x["burn_atk"])
	if revenge_t > 0.0:
		a += 3
	if boons.has("courage") and foes().size() == 1:
		a += 2
	if has.has("combo"):
		cnt["combo"] = mini(int(cnt["combo"]) + 1, int(has["combo"]["max"])) if cnt["combo_id"] == u.id else 0
		cnt["combo_id"] = u.id
		a += int(cnt["combo"])
	if has.has("hook") and body.bleed > 0:
		a += int(has["hook"]["dmg"])
	if has.has("backstab") and backstab_t > 0.0:
		backstab_t = 0.0
		a += int(has["backstab"]["dmg"])
	var m := dmg_mul
	if has.has("martyr") and hp <= max_hp * float(has["martyr"]["at"]):
		m += float(has["martyr"]["mul"])
	if has.has("execute") and u.hp <= u.max_hp * float(has["execute"]["at"]):
		m += float(has["execute"]["mul"])
	if low():
		m += float(x["low_dmg"])
	if u.hp >= u.max_hp:
		m += float(x["first_dmg"])
	if body.ice > 0.0:
		m += float(x["shatter"])
	if u.state == "open":
		m += float(x["open_dmg"])
	var fatal := riposte != null and main_of(riposte) == body
	if fatal:                                  # 치명 일격
		m *= RIPOSTE_MUL
	if king:
		m *= float(has["king"]["atk"])
	var d := maxi(1, roundi(a * m * tac("atk")))
	var stun_hit := stun_ready and counter_t > 0.0 and not u.def.fixed
	stun_ready = false
	var cr := rng.randf() < crit + (STUN_CRIT if u.stun > 0.0 or stun_hit else 0.0) + (float(x["open_crit"]) if u.state == "open" else 0.0) + (float(has["king"]["crit"]) if king else 0.0)
	if fatal:                                  # 치명 일격은 늘 같은 배수다. 치명타까지 곱해지면 한 방에 보스가 너무 많이 닳는다
		cr = false
	elif silence:
		silence = false
		cr = true
	if cr:
		d = roundi(d * (CRIT_MUL + float(x["crit_mul"]) + (float(has["headsman"]["mul"]) if has.has("headsman") else 0.0)))
	d = maxi(1, d - u.def.armor)
	if u.def.special == "shield" and u.state != "open" and u.stun <= 0.0:
		d = maxi(1, roundi(d * 0.5))           # 문짝 뒤에 숨어 있다. 헛친 뒤에 드러난다
		ev("guarded", {"u": u.id, "pos": u.pos})
	if fatal:
		for e in [riposte, body]:                # 맞고 나서도 잠깐 더 비틀거린다
			e.st = minf(e.st, 1.6)
		riposte = null
		inv = maxf(inv, 0.5)
		stats["riposte"] += 1
		ev("riposte", {"u": u.id, "pos": u.pos})
	var bleeding := body.bleed > 0
	var behead := cr and not u.def.boss and not u.def.fixed and u.hp <= u.max_hp * float(x["exec_kill"])
	var dealt := _damage(u, u.hp if behead else d, "direct")
	ev("hit", {"u": u.id, "dmg": dealt, "crit": cr, "pos": u.pos})
	cnt["hit"] += 1
	_sweep(u, d)
	var ec := echo_every()
	if ec > 0 and int(cnt["hit"]) % ec == 0 and u.alive():
		var e := _damage(u, maxi(1, roundi(d * 0.5)), "echo")      # 태엽이 한 번 더 친다
		ev("hit", {"u": u.id, "dmg": e, "crit": false, "pos": u.pos})
	if has.has("venom") and cr and u.alive() and not u.def.fixed:
		add_poison(u, float(has["venom"]["time"]))
	if has.has("leech") and bleeding and _ready("leech"):
		cds["leech"] = float(has["leech"]["cd"])
		heal(int(has["leech"]["heal"]))
	if x["poison_hit"] > 0.0 and u.alive() and not u.def.fixed:
		add_poison(u, float(x["poison_hit"]))
	add_burn(u, int(x["burn_hit"]))
	add_chill(u, int(x["chill_hit"]))
	add_bleed(u, int(x["bleed_hit"]))
	if x["bolt_dmg"] > 0 and int(cnt["hit"]) % bolt_every() == 0:
		_lightning(u)
	if tactic == "charge" and not u.marked and u.alive() and not u.def.fixed:
		u.marked = true                        # 돌격: 적마다 첫 타에 출혈과 독
		add_bleed(u, CHARGE_BLEED)
		add_poison(u, POISON_TIME)
	if stun_hit and u.alive() and not (u.def.boss and u.state == "wind"):
		if not u.def.boss:                     # 보스는 준비 중인 큰 공격까지 끊지는 못한다
			_cancel(u)
		u.stun = STUN_TIME
		stats["stun"] += 1
		if u.state != "open" or u.st < STUN_TIME:
			_open(u, STUN_TIME)
		ev("stun", {"u": u.id, "pos": u.pos})
	if u.def.special == "riposte" and u.alive():
		u.hits += 1
		if u.hits >= 4 and u.state in ["idle", "recover", "open"]:
			u.hits = 0
			u.forced = "riposte"
			u.state = "idle"
			u.cd = 0.0


# 칼바람: 앞에 있는 다른 적도 함께 베고, 몇 타마다 한 바퀴 돌며 휩쓴다
func _sweep(u: Unit, d: int) -> void:
	var cl := float(x["cleave"]) + float(tac("cleave", 0.0))
	if cl > 0.0:
		for e in _around(pos, REACH + 0.7, u):
			if absf(rad_to_deg(face.angle_to(e.pos - pos))) <= CLEAVE_ANG:
				_area(e, maxi(1, roundi(d * cl) - e.def.armor), "cleave")
				if e.alive() and x["cleave_fx"] > 0:
					add_burn(e, mini(1, int(x["burn_hit"])))
					add_chill(e, mini(1, int(x["chill_hit"])))
					add_bleed(e, mini(1, int(x["bleed_hit"])))
	if x["whirl"] > 0.0 and int(cnt["hit"]) % maxi(3, WHIRL_EVERY - int(x["whirl_fast"])) == 0:
		ev("whirl", {"pos": pos, "rad": WHIRL_RAD})
		for e in _around(pos, WHIRL_RAD, null):
			_area(e, maxi(1, roundi(d * float(x["whirl"])) - e.def.armor), "cleave")


# 살아 있고 때릴 수 있는 적 (몸 끝까지의 거리로 잰다). 보스의 다른 부분은 본체만 센다
func _around(at: Vector2, rad: float, but: Unit) -> Array:
	return foes().filter(func(e): return e != but and e.link == null and e.touchable() and e.pos.distance_to(at) - e.def.radius <= rad)


func _area(e: Unit, d: int, kind: String) -> void:
	if e.alive():
		var n := _damage(e, d, kind)
		ev("splash", {"u": e.id, "dmg": n, "pos": e.pos})


func echo_every() -> int:                      # 태엽: 몇 타마다 한 번 더 치는가 (0 = 없음)
	if not has.has("echo") and x["echo_fast"] <= 0:
		return 0
	return maxi(2, (int(has["echo"]["every"]) if has.has("echo") else ECHO_EVERY) - int(x["echo_fast"]))


func bolt_every() -> int:
	return maxi(2, BOLT_EVERY - int(x["bolt_fast"]))


func bleed_at(big := false) -> int:            # 터지는 자리
	return maxi(3, (BLEED_MAX if big else BLEED_BURST) - int(x["bleed_need"]))


func main_of(u: Unit) -> Unit:                 # 보스의 손과 얼굴에 걸린 것은 본체에 쌓인다
	return u.link if u.link != null else u


## 출혈은 쌓인다. 10에서 한 번, 15에서 더 크게 터진다. can_burst 가 아니면 터지기 직전까지만 (번진 출혈이 끝없이 이어지지 않게)
func add_bleed(u: Unit, n: int, can_burst := true) -> void:
	u = main_of(u)
	if n <= 0 or not u.alive() or u.def.fixed:
		return
	if u.bleed <= 0:
		u.bleed_tick = BLEED_EVERY
	ev("bleed", {"u": u.id})
	for i in n:
		if not can_burst and u.bleed + 1 in [bleed_at(), bleed_at(true)]:
			return
		u.bleed += 1
		if u.bleed == bleed_at():
			_burst(u, 1.0)
		elif u.bleed >= bleed_at(true):
			u.bleed = 0
			_burst(u, BURST_BIG)
		if not u.alive():
			return


func burst_dmg(u: Unit, k: float) -> int:
	return roundi((BURST_BASE + minf(u.max_hp * BURST_HP, BURST_HP_MAX)) * k * (1.0 + float(x["burst"])) * (BURST_BOSS if u.def.boss else 1.0))


func _burst(u: Unit, k: float) -> void:
	var at := u.pos
	var d := _damage(u, burst_dmg(u, k), "burst")
	ev("burst", {"u": u.id, "dmg": d, "pos": at, "big": k > 1.0})
	if x["burst_heal"] > 0:
		heal(int(x["burst_heal"]))
	if x["burst_splash"] > 0.0:
		for e in _near(at, 4.0, u):
			var s := _damage(e, maxi(1, roundi(d * float(x["burst_splash"]))), "burst")
			ev("splash", {"u": e.id, "dmg": s, "pos": e.pos})
			add_bleed(e, 4, false)


func _near(at: Vector2, rad: float, but: Unit) -> Array:      # 가까운 순서로
	var out := foes().filter(func(e): return e != but and e.link == null and e.touchable() and e.pos.distance_to(at) <= rad)
	out.sort_custom(func(p, q): return p.pos.distance_squared_to(at) < q.pos.distance_squared_to(at))
	return out


func add_burn(u: Unit, n: int) -> void:
	u = main_of(u)
	if n <= 0 or not u.alive() or u.def.fixed:
		return
	if u.burn <= 0:
		u.burn_tick = 1.0
		ev("ignite", {"u": u.id, "pos": u.pos})
	u.burn = mini(u.burn + n, BURN_MAX + int(x["burn_max"]))
	u.burn_t = BURN_TIME


func add_chill(u: Unit, n: int) -> void:
	u = main_of(u)
	if n <= 0 or not u.alive() or u.def.fixed or u.ice > 0.0 or u.chill_cd > 0.0:
		return
	u.chill += n
	if u.chill < CHILL_MAX - int(x["chill_need"]):
		return
	u.chill = 0
	var t := FREEZE + float(x["freeze_time"])
	u.ice = t
	u.chill_cd = t + FREEZE_CD * (2.0 if u.def.boss else 1.0)
	_stun(u, t)
	ev("freeze", {"u": u.id, "pos": u.pos})
	if x["ice_burst"] > 0:                     # 얼음이 깨지며 주변까지 식힌다
		ev("nova", {"pos": u.pos, "rad": 3.5, "kind": "ice"})
		for e in _around(u.pos, 3.5, u):
			_area(e, int(x["ice_burst"]), "wave")
			add_chill(e, 2)


func _stun(u: Unit, t: float) -> void:         # 보스는 준비 중인 큰 공격까지 끊지는 못한다
	u.stun = maxf(u.stun, t)
	if u.def.boss and u.state != "idle" and u.state != "recover":
		return
	if u.state in ["enter", "dash"]:
		return
	if u.state != "open" or u.st < t:
		_cancel(u)
		_open(u, t)


func _lightning(u: Unit) -> void:
	var hit := [u] if u.alive() and not u.def.fixed else []
	hit.append_array(_near(u.pos, 7.0, main_of(u)).slice(0, int(x["bolt_jump"])))
	for e in hit:
		var d := _damage(e, int(x["bolt_dmg"]), "bolt")
		ev("zap", {"u": e.id, "dmg": d, "pos": e.pos})
		if e.alive():
			add_chill(e, int(x["bolt_chill"]))
			if x["bolt_stun"] > 0.0 and not e.def.boss:
				_stun(e, float(x["bolt_stun"]))


func add_poison(u: Unit, t: float) -> void:
	u = main_of(u)
	if u.poison <= 0.0:
		u.poison_tick = POISON_EVERY
	u.poison = maxf(u.poison, t)
	ev("poison", {"u": u.id})


func _ready(k: String) -> bool:
	return float(cds.get(k, 0.0)) <= 0.0


# 모든 피해가 지나가는 곳. direct 가 아닌 피해는 적중 효과를 다시 일으키지 않는다
func _damage(u: Unit, d: int, kind: String) -> int:
	if not u.alive():
		return 0
	if u.link != null:                         # 손이나 얼굴을 쳐도 계약의 주인 하나의 체력이 준다
		return _damage(u.link, d, kind)
	if u.def.special == "knotshield" and walls.any(func(w): return w.owner == u and w.knot.alive()):
		d = maxi(1, int(ceil(d * 0.5)))
	var amp := (float(has["rot"]["mul"]) if has.has("rot") else 0.0) + float(x["poison_amp"])
	if amp > 0.0 and u.poison > 0.0:           # 독에 걸린 적은 모든 피해를 더 받는다
		d = int(ceil(d * (1.0 + amp)))
	d = mini(d, u.hp)
	u.hp -= d
	stats["dealt"] += d
	if kind in stats:
		stats[kind] += d
	if u.hp <= 0:
		_kill(u)
	elif u.def.boss:
		while u.phase - 1 < u.def.phases.size() and u.hp <= u.max_hp * u.def.phases[u.phase - 1]:
			u.phase += 1
			_phase(u)
	return d


## 다음 페이지: 그 페이지를 여는 공격을 바로 쓰고, 몸의 다른 부분이 들어온다
func _phase(u: Unit) -> void:
	for a in u.def.attacks:
		if int(a.get("start", 0)) == u.phase:
			u.forced = a["id"]
	for sp in u.def.spawns:
		if int(sp["phase"]) != u.phase:
			continue
		var n := add_unit(DB.enemy(sp["e"]), Vector2(sp["x"], sp["y"]))
		n.link = u
		n.phase = u.phase
		n.max_hp = u.max_hp
		n.hp = u.hp
		for a in n.def.attacks:
			if int(a.get("start", 0)) == u.phase:
				n.forced = a["id"]
	for p in units:
		if p.link == u:
			p.phase = u.phase
	ev("half", {"u": u.id, "phase": u.phase})


func boss_main() -> Unit:                      # 체력 막대에 보일 본체
	for u in units:
		if u.def.boss and u.link == null:
			return u
	return null


func _kill(u: Unit) -> void:
	u.state = "dead"
	u.hidden = false
	ev("die", {"u": u.id, "pos": u.pos})
	if not u.def.fixed and u.link == null:
		_on_kill(u)
	teles = teles.filter(func(t): return t.owner != u)
	fires = fires.filter(func(t): return t.owner != u)
	if u.def.special == "burst":               # 촛불 아이: 쓰러진 자리에서 촛농이 터진다
		var a: Dictionary = u.def.attacks[0].duplicate()
		a.merge({"id": "burst", "shape": "circle", "rad": 1.5, "fire": true, "cue": "fire"}, true)
		_tele(u, a, "circle", u.pos, 0.9).last = false
	for p in units:                            # 본체가 쓰러지면 다른 부분도 함께
		if p.link == u and p.alive():
			p.hp = 0
			_kill(p)
	if u.def.fixed:                            # 매듭을 끊었다
		for w in walls.duplicate():
			if w.knot == u:
				_drop_wall(w)
				ev("cut", {"pos": u.pos})
				if w.owner.alive():
					if w.cage:
						return
					_cancel(w.owner)
					_open(w.owner, float(w.atk.get("open", 1.5)))
		return
	for w in walls.duplicate():
		if w.owner == u:
			_drop_wall(w)


func _on_kill(u: Unit) -> void:
	if has.has("spread") and u.bleed > 0:     # 피의 성배: 피가 옆으로 번진다
		for e in foes():
			if e != u and e.alive() and not e.def.fixed and e.pos.distance_to(u.pos) <= float(has["spread"]["rad"]):
				add_bleed(e, int(has["spread"]["add"]), false)
		heal(int(has["spread"]["heal"]))
	if has.has("lantern"):
		heal(int(has["lantern"]["heal"]))
	if x["heal_kill"] > 0:
		heal(int(x["heal_kill"]))
	if x["soul"] > 0:
		soul = mini(soul + int(x["soul"]), maxi(SOUL_MAX, soul))
	if x["poison_cloud"] > 0 and u.poison > 0.0:
		ev("nova", {"pos": u.pos, "rad": 4.0, "kind": "poison"})
		for e in _around(u.pos, 4.0, u):
			_area(e, int(x["poison_cloud"]), "wave")
			if e.alive():
				add_poison(e, POISON_TIME)
	if x["soul_boom"] > 0.0:
		ev("nova", {"pos": u.pos, "rad": 4.0, "kind": "soul"})
		for e in _around(u.pos, 4.0, u):
			_area(e, 4 + roundi(soul * float(x["soul_boom"])), "wave")
	if x["burn_boom"] > 0 and u.burn > 0:      # 불타던 적이 터진다. 이어서 터질 수 있지만 쓰러진 적은 다시 터지지 않는다
		ev("fire", {"pos": u.pos})
		for e in _near(u.pos, 4.0, u):
			if e.alive():
				var d := _damage(e, int(x["burn_boom"]), "burn")
				ev("splash", {"u": e.id, "dmg": d, "pos": e.pos})
				add_burn(e, 3)


func _drop_wall(w: Wall) -> void:
	walls.erase(w)
	teles = teles.filter(func(t): return t.wall != w)
	if w.knot.alive():
		w.knot.state = "dead"
		ev("unknot", {"u": w.knot.id})


func _cancel(u: Unit) -> void:
	teles = teles.filter(func(t): return t.owner != u or t.wall != null)
	u.hidden = false


func _open(u: Unit, t: float) -> void:         # 빈틈
	u.state = "open"
	u.st = t
	u.total = t
	ev("open", {"u": u.id, "t": t})


func heal(n: int) -> void:
	n += int(x["heal_add"])
	var h := mini(n, max_hp - hp)
	if h > 0:
		hp += h
		stats["heal"] += h
		ev("heal", {"n": h})
		if x["heal_wave"] > 0 and _ready("holy"):
			cds["holy"] = 1.0
			ev("nova", {"pos": pos, "rad": 3.5, "kind": "holy"})
			for e in _around(pos, 3.5, null):
				_area(e, 3 + h * int(x["heal_wave"]), "wave")


# 병사가 맞는다. 돌려주는 값: hit / block / parry / dodge / void
func hurt(raw: int, u: Unit, name: String, from: Vector2, unblock: bool, melee: bool) -> String:
	if inv > 0.0:
		_dodged(u)
		return "dodge"
	var to := from - pos
	var front := to.length() < 0.3 or absf(rad_to_deg(face.angle_to(to))) <= 75.0
	if u != null and main_of(u).poison > 0.0:
		raw = maxi(1, int(raw * POISON_CUT))
	if u != null and x["burn_weak"] > 0.0 and main_of(u).burn > 0:
		raw = maxi(1, int(raw * (1.0 - float(x["burn_weak"]))))
	if swat >= SWAT_UP and swat <= SWAT_UP + SWAT_ON and front and not unblock:
		swat_hit = true
		stats["swat"] += 1
		_turned(raw, u, melee)
		if melee and u != null and u.alive() and u.def.boss:
			_unbalance(u)
		ev("swatted", {"from": from, "broke": riposte != null and riposte == u})
		return "parry"
	if blocking and front and not unblock:
		if block_t <= PARRY and parry_ok:
			ev("parry", {"from": from})
			_turned(raw, u, melee)
			return "parry"
		var cut := maxi(1, roundi(raw * (1.0 - BLOCK_CUT)) - armor_now())
		stats["blocked"] += raw - cut
		counter_t = 1.0
		if tactic == "guard":
			atk_cd = 0.0
		ev("block", {"from": from})
		_take(cut, name)
		_on_block(u, melee)
		return "block"
	if not _take(maxi(1, raw - armor_now()), name):
		return "void"
	turns = 0                                  # 왕의 무게: 맞으면 처음부터 다시 센다
	return "hit"


# 피해 없이 튕겨냈다 (직전에 막기와 패링이 함께 쓴다)
func _turned(raw: int, u: Unit, melee: bool) -> void:
	stats["blocked"] += raw
	stats["parry"] += 1
	counter_t = 1.5
	atk_cd = 0.0                               # 바로 반격할 수 있다
	if tactic == "guard":
		stun_ready = true                      # 되받아친 첫 공격이 적을 기절시킨다
	if has.has("thorn") and u != null and u.alive():
		var td := _damage(u, int(has["thorn"]["dmg"]), "reflect")
		ev("reflect", {"u": u.id, "dmg": td, "pos": u.pos})
	if has.has("penitent"):
		heal(int(has["penitent"]["heal"]))
	_on_block(u, melee)


# 패링이 쌓이면 보스의 자세가 무너지고, 다음 한 방이 치명 일격이 된다
func _unbalance(u: Unit) -> void:
	var body := main_of(u)
	body.posture += 1
	if body.posture < POSTURE:
		ev("posture", {"u": u.id, "n": body.posture})
		return
	body.posture = 0
	for e in [u, body]:
		if e.def.fixed or not e.alive():
			continue
		_cancel(e)
		_open(e, BROKEN_TIME)
	riposte = u
	ev("broken", {"u": u.id, "pos": u.pos})


# 적의 공격 하나를 맞지 않고 넘겼다
func _survived() -> void:
	if not has.has("king") or king:
		return
	turns += 1
	ev("turn", {"n": turns})
	if turns >= int(has["king"]["turns"]):
		king = true
		atk_cd = 0.0
		ev("king")
		heal(int(has["king"]["heal"]))


func _take(d: int, name: String) -> bool:
	if boons.has("patience") and not cnt["patience"]:
		cnt["patience"] = true
		ev("patience")
		return false
	if ward > 0:                               # 보호막이 먼저 받는다
		var w := mini(ward, d)
		ward -= w
		d -= w
		stats["warded"] += w
		ev("ward", {"n": w, "left": ward})
		if d <= 0:
			return true
	hp = maxi(0, hp - d)
	if hp <= 0 and x["revive"] > 0 and not revived:
		revived = true
		hp = mini(int(x["revive"]), max_hp)
		inv = maxf(inv, 1.0)
		ev("revive")
	stats["taken"][name] = int(stats["taken"].get(name, 0)) + d
	if boons.has("revenge"):
		revenge_t = 3.0
	ev("hurt", {"dmg": d, "src": name})
	return true


func _on_block(u: Unit, _melee: bool) -> void:
	cnt["block"] += 1
	if has.has("rosary") and _ready("rosary"):
		cds["rosary"] = float(has["rosary"]["cd"])
		heal(int(has["rosary"]["heal"]))
	if has.has("reflect") and u != null and u.alive() and _ready("reflect"):
		cds["reflect"] = float(has["reflect"]["cd"])
		var d := _damage(u, int(has["reflect"]["dmg"]), "reflect")
		ev("reflect", {"u": u.id, "dmg": d, "pos": u.pos})
	if x["block_wave"] > 0 and _ready("wave"):
		cds["wave"] = 1.0
		ev("wave")
		for e in foes():
			if e.link == null and e.touchable() and e.pos.distance_to(pos) - e.def.radius <= 3.5:
				var d := _damage(e, maxi(1, armor_now() * int(x["block_wave"])), "reflect")
				ev("splash", {"u": e.id, "dmg": d, "pos": e.pos})
	if has.has("bell"):
		var every := int(has["bell"]["every"])
		ev("groove", {"n": int(cnt["block"]) % every if int(cnt["block"]) % every else every})
		if int(cnt["block"]) % every == 0:
			ev("bell")
			for e in foes():
				if e.touchable() and e.pos.distance_to(pos) - e.def.radius <= float(has["bell"]["rad"]):
					var d := _damage(e, int(has["bell"]["dmg"]), "bell")
					ev("splash", {"u": e.id, "dmg": d, "pos": e.pos})


func _dodged(u: Unit) -> void:
	stats["dodged"] += 1
	ev("dodged")
	if boons.has("silence"):
		silence = true
	if has.has("noose") and u != null and u.alive() and _ready("noose"):
		cds["noose"] = float(has["noose"]["cd"])
		var d := _damage(u, int(has["noose"]["dmg"]), "reflect")
		ev("reflect", {"u": u.id, "dmg": d, "pos": u.pos})


# ================================================================ 적
func _rage(u: Unit) -> float:
	var k := 1.0 - 0.1 * (u.phase - 1)        # 페이지가 넘어갈수록 준비와 간격이 짧아진다
	if not u.def.spawns.is_empty():            # 몸이 늘어나는 보스는 빨라지는 대신 손이 늘어난다
		k = 1.0
	if u.link != null:                         # 나중에 들어온 부분은 한 박자 느리다
		k = 1.4
	if u.fast > 0.0:
		k *= 0.7
	return k * (0.7 if u.def.special == "rage" and u.hp <= u.max_hp / 2 else 1.0)


func _step_unit(u: Unit) -> void:
	u.st -= DT
	u.stun = maxf(0.0, u.stun - DT)
	u.fast = maxf(0.0, u.fast - DT)
	u.ice = maxf(0.0, u.ice - DT)
	u.chill_cd = maxf(0.0, u.chill_cd - DT)
	if u.def.fixed:
		return
	u.jab_cd = maxf(0.0, u.jab_cd - DT)
	if u.state != "idle":                      # 준비 공격을 시작했거나 기절하면 평타는 끊긴다
		u.jab_t = -1.0
	match u.state:
		"enter":
			if u.st <= 0.0:
				u.state = "idle"
				ev("ready", {"u": u.id})
		"idle":
			u.cd -= DT
			_think(u)
			_jab(u)
		"wind":
			if u.atk.get("track_now", 0.0) > 0.0:
				u.atk["track_now"] -= DT
				_face(u, 3.0)
				for te in teles:
					if te.owner == u and te.shape in ["line", "arc"] and te.wall == null:
						te.dir = u.face
		"dash":
			var goal: Vector2 = u.atk["to"]
			u.pos = u.pos.move_toward(goal, 26.0 * DT)
			if u.pos.distance_to(goal) < 0.05 or u.st <= 0.0:
				_after(u, u.atk.get("hit", false))
		"recover", "open":
			if u.st <= 0.0:
				u.state = "idle"
				u.cd = float(u.atk.get("cd", 1.0)) * _rage(u) * rng.randf_range(0.85, 1.2)
	u.pos = u.pos.clamp(-HALF + Vector2.ONE * u.def.radius, HALF - Vector2.ONE * u.def.radius)
	u.pos.y = minf(u.pos.y, u.def.reach_max)


func _face(u: Unit, rate := 7.0) -> void:
	var d := pos - u.pos
	if d.length() > 0.05:
		u.face = Vector2.from_angle(rotate_toward(u.face.angle(), d.angle(), rate * DT))


func max_wind() -> int:
	var n := foes().size()
	return MAX_WIND + int(n >= 5) + int(n >= 8)


func _winding() -> int:
	var n := 0
	for u in units:
		if u.state == "wind":
			n += 1
	return n


## 여러 부분으로 된 보스: 2페이지까지는 한 번에 한 부분만, 3페이지는 둘까지 공격을 준비한다
func _group_ok(u: Unit) -> bool:
	var main := u.link if u.link != null else u
	if main.def.spawns.is_empty():
		return true
	var n := 0
	for o in units:
		if o != u and (o == main or o.link == main) and o.state == "wind":
			n += 1
	return n < (1 if main.phase < 3 else 2)


func _think(u: Unit) -> void:
	_face(u)
	var d := pos - u.pos
	var dist := d.length()
	if u.cd <= 0.0 and _winding() < max_wind() and _group_ok(u):
		var a := _pick(u, dist)
		if not a.is_empty():
			_begin(u, a)
			return
	# --- 움직임
	var v := Vector2.ZERO
	var near := 0.9 + u.def.radius + HERO_R
	if u.def.keep > 0.0:
		if dist < u.def.keep - 1.0:
			v = -d.normalized() * 0.35
			if absf(u.pos.x) > HALF.x - 1.0 or absf(u.pos.y) > HALF.y - 1.0:
				v = d.normalized().orthogonal() * u.side     # 구석에 몰리면 옆으로
		elif dist > u.def.keep + 1.5:
			v = d.normalized()
		else:
			v = d.normalized().orthogonal() * u.side * 0.4
	elif dist > near:
		v = d.normalized()
	else:
		v = d.normalized().orthogonal() * u.side * 0.25
	for o in units:                            # 서로 겹치지 않게
		if o != u and o.touchable() and not o.def.fixed:
			var s := u.pos - o.pos
			var m := u.def.radius + o.def.radius + 0.5
			if s.length() < m and s.length() > 0.01:
				v += s.normalized() * (m - s.length()) * 1.6
	u.pos += v.limit_length(1.0) * u.def.speed * DT


## 평타: 예고가 있는 공격 사이사이, 붙어 있으면 약하게 친다
func _jab(u: Unit) -> void:
	if u.def.jab <= 0 or u.def.boss or u.state != "idle":
		return
	var gap := u.pos.distance_to(pos) - u.def.radius - HERO_R
	if u.jab_t < 0.0:
		if u.jab_cd <= 0.0 and jab_gap <= 0.0 and gap <= JAB_REACH:
			jab_gap = JAB_GAP
			u.jab_t = JAB_WIND
			u.jab_cd = JAB_EVERY
		return
	u.jab_t -= DT
	if u.jab_t >= 0.0:
		return
	u.jab_t = -1.0
	ev("jab", {"u": u.id})
	if gap > JAB_REACH + 0.3 or inv > 0.0:     # 물러났거나 구르는 중이면 빗나간다. 회피 성공으로 치지는 않는다
		return
	var n := turns                             # 왕의 무게는 예고가 있는 공격만 센다
	hurt(maxi(1, roundi(u.def.jab * foe_dmg)), u, u.name, u.pos, false, true)
	turns = n


func _pick(u: Unit, dist: float) -> Dictionary:
	if u.forced != "":
		for a in u.def.attacks:
			if a["id"] == u.forced:
				u.forced = ""
				return a
	var list := []
	var total := 0.0
	for a in u.def.attacks:
		var gap := dist - u.def.radius * 0.5
		if float(a["w"]) <= 0.0 or gap < float(a.get("min", 0.0)) or gap > float(a.get("max", 9.0)) or int(a.get("phase", 1)) > u.phase:
			continue
		if a["shape"] == "thread" and (walls.size() > 0 or absf(pos.y - u.pos.y) + absf(pos.x - u.pos.x) < 2.5):
			continue
		if a["shape"] == "chant" and _chant_on(u, a).is_empty():
			continue
		var w := float(a["w"]) * (0.35 if u.last == a["id"] else 1.0)
		list.append([a, w])
		total += w
	var r := rng.randf() * total
	for l in list:
		r -= l[1]
		if r <= 0.0:
			return l[0]
	return {}


func _tele(u: Unit, a: Dictionary, shape: String, p: Vector2, dur: float) -> Tele:
	var t := Tele.new()
	t.id = _id()
	t.shape = shape
	t.pos = p
	t.dir = u.face
	t.len = float(a.get("len", 1.0))
	t.wid = float(a.get("wid", 1.0))
	t.rad = float(a.get("rad", 1.0))
	t.ang = float(a.get("ang", 45.0))
	t.dur = dur
	t.dmg = roundi(int(a["dmg"]) * foe_dmg * (1.0 + 0.08 * (u.phase - 1)))
	t.unblock = a.get("unblock", false)
	t.owner = u
	t.atk = a
	teles.append(t)
	return t


func _begin(u: Unit, def: Dictionary) -> void:
	var a := def.duplicate()
	var wind := float(a["wind"]) * _rage(u)
	u.atk = a
	u.last = a["id"]
	u.state = "wind"
	u.st = wind
	u.total = wind
	a["track_now"] = float(a.get("track", 0.0))
	var d := pos - u.pos
	if d.length() > 0.05:
		u.face = d.normalized()
	for b in a.get("bells", []):
		later(float(b), func(): if u.state == "wind": ev("toll", {"u": u.id, "pos": u.pos}))
	match a["shape"]:
		"line", "arc", "dash", "bolt":
			_tele(u, a, "line" if a["shape"] != "arc" else "arc", u.pos, wind)
		"circle":
			_tele(u, a, "circle", u.pos + d.limit_length(float(a.get("max", 4.0)) + 0.5), wind)
			u.hidden = a.get("jump", false)
		"needles":
			var n := int(a["count"])
			var gap := float(a["gap"])
			u.st = wind + gap * (n - 1)
			u.total = u.st
			for i in n:
				later(gap * i + 0.001, _drop_needle.bind(u, a, i, n, wind))
		"nails":
			_nails(u, a)
		"fan":                                 # 화살 여러 개를 부채처럼
			a["shape"] = "bolt"
			var n := int(a["count"])
			for i in n:
				var t := _tele(u, a, "line", u.pos, wind)
				t.dir = u.face.rotated(deg_to_rad(float(a["gap"]) * (i - (n - 1) * 0.5)))
				t.order = i
		"chant":
			later(wind, _chant.bind(u, a))
		"thread":
			pass
		"cage":
			_cage(u, a)
		"seq":
			_seq(u, a, wind)
	if a["shape"] == "thread":
		later(wind, _weave.bind(u, a))
	ev("wind", {"u": u.id, "cue": a.get("cue", ""), "t": u.total, "boss": u.def.boss, "pos": u.pos})


# 외침이 닿는 동료: 종은 다친 동료만, 재촉은 아직 빨라지지 않은 동료만
func _chant_on(u: Unit, a: Dictionary) -> Array:
	return foes().filter(func(e): return e != u and not e.def.boss and e.touchable() and e.pos.distance_to(u.pos) <= float(a["rad"]) and (e.hp < e.max_hp * 0.85 if a.has("heal") else e.fast <= 0.0))


func _chant(u: Unit, a: Dictionary) -> void:   # 끝까지 두면 동료를 돕는다. 쓰러뜨리거나 기절시키면 끊긴다
	if u.state != "wind" or u.atk != a:
		return
	ev("chant", {"u": u.id, "pos": u.pos, "rad": float(a["rad"]), "heal": a.has("heal")})
	for e in _chant_on(u, a):
		if a.has("heal"):
			var h := mini(roundi(e.max_hp * float(a["heal"])), e.max_hp - e.hp)
			e.hp += h
			ev("mended", {"u": e.id, "n": h, "pos": e.pos})
		else:
			e.fast = float(a["haste"])
			ev("hasted", {"u": e.id, "pos": e.pos})
	_open(u, float(a["open"]))


func _drop_needle(u: Unit, a: Dictionary, i: int, n: int, wind: float) -> void:
	if u.state != "wind" or u.atk != a:
		return
	var t := _tele(u, a, "circle", pos, wind)
	t.last = i == n - 1
	t.order = i


# 못을 차례로 박는다. 다음에 터질 못의 바깥이나, 이미 터진 자리가 늘 안전하다
func _nails(u: Unit, a: Dictionary) -> void:
	var n := int(a["count"])
	var spots := []
	var base := rng.randf() * TAU
	for i in n:
		var q := Vector2.from_angle(base + TAU * i / n) * 3.6
		spots.append(Vector2(q.x * 1.25, q.y * 0.9))
	spots.sort_custom(func(x, y): return x.distance_squared_to(pos) < y.distance_squared_to(pos))
	for i in n:
		var t := _tele(u, a, "circle", spots[i], float(a["wind"]) + float(a["gap"]) * i)
		t.order = i
		t.last = i == n - 1
		ev("plant", {"pos": spots[i], "i": i})
	u.st = float(a["wind"]) + float(a["gap"]) * (n - 1)
	u.total = u.st


# 이어지는 공격: steps 의 예고를 정해진 때에 하나씩 깐다. 깔 때의 병사 위치를 본다.
# step: at(시작), dur(예고 길이), k(line/arc/circle), from(self/hero/col/half), rot(도), dx, off, flip, leap, 그 밖의 값은 공격 값을 덮는다
func _seq(u: Unit, a: Dictionary, wind: float) -> void:
	var k := wind / maxf(float(a["wind"]), 0.01)   # 분노하면 전체가 빨라진다
	a["side"] = 1.0 if pos.x >= 0.0 else -1.0
	var steps: Array = a["steps"]
	var end := 0.0
	var last := 0
	for i in steps.size():
		var e := (float(steps[i]["at"]) + float(steps[i]["dur"])) * k
		if e >= end:
			end = e
			last = i
	u.st = end
	u.total = end
	for i in steps.size():
		later(float(steps[i]["at"]) * k + 0.001, _seq_step.bind(u, a, i, k, i == last))


func _seq_step(u: Unit, a: Dictionary, i: int, k: float, last: bool) -> void:
	if u.state != "wind" or u.atk != a or not u.alive():
		return
	var st: Dictionary = a["steps"][i]
	var m := a.duplicate()
	m.erase("steps")
	m.merge(st, true)
	var shape: String = st.get("k", "line")
	var rot := deg_to_rad(float(st.get("rot", 0.0)))
	var to_hero := (pos - u.pos).normalized() if pos.distance_to(u.pos) > 0.05 else u.face
	var p := u.pos
	var dir := to_hero.rotated(rot)
	match st.get("from", "self"):
		"self":
			_face(u, 30.0)
			p = u.pos + dir * float(st.get("off", 0.0))
		"hero":                                    # 병사 자리를 가운데로
			dir = Vector2(0, 1).rotated(rot)
			p = pos - dir * float(m.get("len", 1.0)) * 0.5 if shape == "line" else pos
		"col":                                     # 판을 세로로 가르는 줄
			dir = Vector2(0, 1)
			p = Vector2(clampf(pos.x + float(st.get("dx", 0.0)), -HALF.x, HALF.x), -HALF.y)
			m["len"] = HALF.y * 2.0
		"half":                                    # 판의 절반
			var side: float = a["side"] * (-1.0 if st.get("flip", false) else 1.0)
			dir = Vector2(0, 1)
			p = Vector2(side * HALF.x * 0.5, -HALF.y)
			m["len"] = HALF.y * 2.0
			m["wid"] = HALF.x
	var t := _tele(u, m, shape, p, float(st["dur"]) * k)
	t.dir = dir
	t.last = last
	t.order = i
	if st.get("from", "self") != "self":
		ev("plant", {"pos": p if shape != "line" else p + dir * t.len * 0.5, "i": 0})


func _add_wall(u: Unit, a: Dictionary, p: Vector2, q: Vector2, at: float, cage := false) -> Wall:
	var w := Wall.new()
	w.id = _id()
	w.a = p
	w.b = q
	w.life = float(a.get("life", 99.0))
	w.owner = u
	w.dmg = int(a["dmg"])
	w.atk = a
	w.cage = cage
	w.knot = add_unit(DB.enemy("knot"), p.lerp(q, at))
	walls.append(w)
	ev("wall", {"id": w.id, "pos": w.knot.pos})
	return w


func _weave(u: Unit, a: Dictionary) -> void:
	if u.state != "wind" or u.atk != a:
		return
	var d := pos - u.pos
	var n := d.normalized().orthogonal()
	var c := u.pos + d * 0.55
	var span := float(a["span"])
	_add_wall(u, a, c - n * span, c + n * span, rng.randf_range(0.38, 0.62))
	u.state = "recover"
	u.st = float(a["rest"])


func _cage(u: Unit, a: Dictionary) -> void:
	var c := pos.clamp(-HALF + Vector2.ONE * 3.0, HALF - Vector2.ONE * 3.0)
	var pts := []
	for i in 3:
		pts.append(c + Vector2.from_angle(PI / 2 + TAU * i / 3) * 4.0)
	for i in 3:
		_add_wall(u, a, pts[i], pts[(i + 1) % 3], 0.5, true)
	_tele(u, a, "circle", c, float(a["wind"]))


func _step_teles() -> void:
	for t in teles.duplicate():
		if not teles.has(t):
			continue
		t.t += DT
		if t.t < t.dur:
			continue
		teles.erase(t)
		_resolve(t)


func _resolve(t: Tele) -> void:
	var u := t.owner
	var a := t.atk
	if a["shape"] == "bolt":
		var b := Bolt.new()
		b.id = _id()
		b.pos = u.pos + t.dir * 0.6
		b.dir = t.dir
		b.dmg = t.dmg
		b.owner = u
		b.name = u.name
		b.dodged = t.dodged and not t.covers(pos)
		b.tail = t.order > 0
		bolts.append(b)
		ev("shoot", {"pos": u.pos})
		_after(u, true)
		return
	if float(a.get("zone", 0.0)) > 0.0:           # 예고가 끝난 자리가 한동안 불바다로 남는다
		var z := Tele.new()
		z.id = _id()
		z.shape = t.shape
		z.pos = t.pos
		z.dir = t.dir
		z.len = t.len
		z.wid = t.wid
		z.rad = t.rad
		z.ang = t.ang
		z.dur = float(a["zone"])
		z.dmg = maxi(1, roundi(float(a.get("burn", 3)) * foe_dmg))
		z.unblock = true
		z.owner = u
		z.atk = a
		z.last = false
		fires.append(z)
		ev("fire", {"pos": t.pos})
	if a.get("leap", false) and u.alive():        # 내려찍은 자리로 몸이 옮겨 온다
		u.pos = t.pos.clamp(-HALF + Vector2.ONE * u.def.radius, HALF - Vector2.ONE * u.def.radius)
		u.pos.y = minf(u.pos.y, u.def.reach_max)
	ev("boom", {"id": a.get("id", ""), "shape": t.shape, "pos": t.pos, "dir": t.dir, "len": t.len, "wid": t.wid, "rad": t.rad, "u": u.id, "cue": a.get("cue", ""), "boss": u.def.boss})
	var r := "miss"
	if t.covers(pos):
		var from := u.pos if t.shape != "circle" and t.wall == null else t.pos
		r = hurt(t.dmg, u, u.name, from, t.unblock, true)
	elif t.dodged:
		_dodged(u)
	if t.wall != null:                         # 조여든 실
		_drop_wall(t.wall)
		return
	if t.last and r != "hit":
		_survived()
	if not t.last or not u.alive() or riposte == u:      # 자세가 무너졌으면 빈틈을 줄이지 않는다
		return
	if a["shape"] == "cage":
		for w in walls.duplicate():
			if w.owner == u:
				_drop_wall(w)
	if a["shape"] == "dash":
		u.state = "dash"
		u.st = 0.4
		a["to"] = (u.pos + t.dir * t.len).clamp(-HALF + Vector2.ONE, HALF - Vector2.ONE)
		a["hit"] = r == "hit" or r == "block"
		return
	_after(u, r == "hit" or r == "block")


# 공격이 끝난 뒤: 맞혔으면 짧게 추스르고, 빗나갔거나 튕겨 나갔으면 빈틈이 난다
func _after(u: Unit, landed: bool) -> void:
	if not u.alive():
		return
	u.hidden = false
	if landed:
		u.state = "recover"
		u.st = float(u.atk.get("rest", 0.6)) * _rage(u)
		u.total = u.st
	else:
		_open(u, float(u.atk.get("open", 1.0)))


func _step_bolts() -> void:
	for b in bolts.duplicate():
		b.pos += b.dir * 15.0 * DT
		b.left -= 15.0 * DT
		if b.pos.distance_to(pos) < 0.5:
			if inv > 0.0:
				if not b.dodged:
					b.dodged = true
				continue
			bolts.erase(b)
			if hurt(b.dmg, b.owner, b.name, b.pos - b.dir * 2.0, false, false) != "hit" and not b.tail:
				_survived()
		elif b.left <= 0.0 or absf(b.pos.x) > HALF.x + 0.5 or absf(b.pos.y) > HALF.y + 0.5:
			bolts.erase(b)
			ev("stick", {"pos": b.pos})
			if not b.tail:
				_survived()
			if b.dodged:
				_dodged(b.owner)


func _step_walls() -> void:
	for w in walls.duplicate():
		if w.cage:
			continue
		w.life -= DT
		if w.life <= 1.2 and not w.tight:
			w.tight = true
			var t := _tele(w.owner, w.atk, "line", w.a, 1.2)
			t.dir = (w.b - w.a).normalized()
			t.len = w.a.distance_to(w.b)
			t.wid = 3.4
			t.wall = w
			t.last = false
			ev("tight", {"pos": w.knot.pos})


func _step_fires() -> void:
	for z in fires.duplicate():
		z.t += DT
		if z.t >= z.dur or not z.owner.alive():
			fires.erase(z)
			continue
		z.order += 1                           # 1초마다 한 번 태운다
		if z.order % int(round(1.0 / DT)) == 0 and z.covers(pos):
			hurt(z.dmg, z.owner, "불바다", z.pos, true, false)


func _step_dots() -> void:
	for u in units:
		if u.bleed > 0 and u.alive():
			u.bleed_tick -= DT
			if u.bleed_tick <= 0.0001:
				u.bleed_tick += BLEED_EVERY
				var d := _damage(u, 1, "bleed")
				ev("drip", {"u": u.id, "dmg": d, "pos": u.pos})
		if u.burn > 0 and u.alive():
			u.burn_t -= DT
			u.burn_tick -= DT
			if u.burn_tick <= 0.0001:
				u.burn_tick += 1.0
				var d := _damage(u, ceili(u.burn * 0.4) + int(x["burn_dmg"]), "burn")
				ev("drip", {"u": u.id, "dmg": d, "pos": u.pos, "burn": true})
			if u.burn_t <= 0.0:
				u.burn = 0
		if u.poison > 0.0 and u.alive():
			u.poison -= DT
			u.poison_tick -= DT
			if u.poison_tick <= 0.0001:
				u.poison_tick += POISON_EVERY
				var d := _damage(u, 1 + int(x["poison_dmg"]), "poison")
				ev("drip", {"u": u.id, "dmg": d, "pos": u.pos, "poison": true})
	if x["regen"] > 0:
		regen_t += DT
		if regen_t >= 5.0:
			regen_t = 0.0
			heal(int(x["regen"]))
	if has.has("hunger"):
		hunger_t += DT
		if hunger_t >= float(has["hunger"]["every"]):
			hunger_t = 0.0
			var c := mini(int(has["hunger"]["cost"]), hp - 1)
			if c > 0:
				hp -= c
				stats["hunger"] += c
				ev("gnaw", {"dmg": c})


# ================================================================ 기록
## 중요한 항목만 많아야 3개
func summary() -> Array:
	var out := []
	for k in stats["taken"]:
		out.append([int(stats["taken"][k]) * 1.2, "%s에게 받은 피해 %d" % [k, stats["taken"][k]]])
	for p in [["blocked", "방패로 막은 피해 %d"], ["bleed", "출혈 피해 %d"], ["poison", "독 피해 %d"], ["burst", "출혈이 터진 피해 %d"], ["burn", "불에 탄 피해 %d"], ["bolt", "벼락 피해 %d"], ["cleave", "칼바람 피해 %d"], ["wave", "번져 나간 피해 %d"], ["warded", "보호막이 받은 피해 %d"], ["reflect", "되돌려 준 피해 %d"], ["bell", "종소리 피해 %d"], ["heal", "전투 중 회복 %d"], ["hunger", "왕관이 갉아먹은 체력 %d"]]:
		if stats[p[0]] > 0:
			out.append([stats[p[0]], p[1] % stats[p[0]]])
	if stats["dodged"] > 0:
		out.append([stats["dodged"] * 3, "공격을 회피한 횟수 %d" % stats["dodged"]])
	if stats["swat"] > 0:
		out.append([stats["swat"] * 8, "패링 %d번, 치명 일격 %d번" % [stats["swat"], stats["riposte"]]])
	if out.is_empty():
		out.append([0, "상처 하나 없이 이겼다"])
	out.sort_custom(func(a, b): return a[0] > b[0])
	return out.slice(0, 3).map(func(x): return x[1])
