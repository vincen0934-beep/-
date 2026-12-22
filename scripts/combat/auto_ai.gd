class_name AutoAI
extends RefCounted
## 일반전에서 병사를 움직이는 머리. 화면 입력을 전혀 보지 않고 Fight 만 보고 "의도"를 만든다.
## 완벽하지 않다: 예고마다 한 번씩 알아챘는지(react), 정확히 막을지(sharp) 를 굴린다. 난수는 Fight 의 것을 써서 같은 씨앗이면 늘 같다.

const REACT := {"charge": 0.75, "guard": 0.88, "hunt": 0.84}
const SHARP := {"charge": 0.3, "guard": 0.4, "hunt": 0.3}     # 정확히 막을 확률

var f: Fight
var seen := {}
var react := 0.84
var sharp := 0.3
var tac := ""


func setup(fight: Fight) -> void:
	f = fight
	react = REACT.get(f.tactic, 0.84)
	sharp = SHARP.get(f.tactic, 0.3)


func _note(id: int) -> Dictionary:
	if not seen.has(id):
		seen[id] = {"see": f.rng.randf() < react, "sharp": f.rng.randf() < sharp, "late": f.rng.randf_range(0.2, 0.45)}
	return seen[id]


func think() -> Dictionary:
	if f.tactic != tac:                        # 전투 중에 전술이 바뀌었다
		tac = f.tactic
		if REACT.has(tac):
			react = REACT[tac]
			sharp = SHARP[tac]
	var it := {"move": Vector2.ZERO, "face": f.face, "attack": false, "block": false, "dodge": Vector2.ZERO}
	var tg := _target()
	if tg != null:
		it["face"] = tg.pos - f.pos
	for z in f.fires:                          # 타는 바닥에서는 먼저 빠져나온다
		if z.covers(f.pos, 0.4):
			if z.shape == "line" and z.wid >= 6.0:     # 판의 절반: 반대쪽으로
				it["move"] = Vector2(-signf(z.pos.x + z.dir.x * 0.0) if z.pos.x != 0.0 else 1.0, 0.0)
				if f.can_roll() and f.dodge_cd <= 0.0:
					it["dodge"] = it["move"]
				return it
			if _evade(it, z, 0.3):
				return it
	if _defend(it):
		return it
	if tg == null:
		it["move"] = (Vector2(0, 3) - f.pos).limit_length(1.0) * 0.4
		return it
	var d := tg.pos - f.pos
	var gap := d.length() - tg.def.radius
	# 사냥: 포위되면 빈 방향으로 빠져나온다
	if f.tactic == "hunt":
		var close := f.foes().filter(func(u): return u.touchable() and u.pos.distance_to(f.pos) < 2.0)
		if close.size() >= 2 and f.atk_cd > 0.5:
			it["move"] = _open_way(close)
			return it
	if f.tactic == "guard" and gap > 3.5 and not tg.def.ranged and f.counter_t <= 0.0:
		it["move"] = d.normalized() * 0.55         # 서두르지 않고 다가온다
		return it
	if gap > Fight.REACH - 0.25:
		it["move"] = _path(tg.pos)
	elif gap < 0.5:
		it["move"] = -d.normalized() * 0.3
	if gap <= Fight.REACH - 0.05:
		it["attack"] = f.atk_cd <= 0.0 and f.swing < 0.0
	return it


# ---------------------------------------------------------------- 표적
func _target() -> Fight.Unit:
	var best: Fight.Unit = null
	var bv := 1e9
	for u in f.units:
		if not u.touchable() or u.def.fixed:
			continue
		var v := u.pos.distance_to(f.pos)
		if f.tactic == "hunt":
			v = u.hp + v * 0.5 - (500.0 if u.def.ranged else 0.0)
		elif f.tactic == "charge":
			v -= 0.8 if u.id == f.cnt["combo_id"] else 0.0
		else:
			v -= 1.5 if u.state == "open" else 0.0
		if v < bv:
			bv = v
			best = u
	# 실이 가로막았거나 매듭이 적을 지키면 매듭부터
	for w in f.walls:
		if best == null or w.owner.def.special == "knotshield" or _crosses(w, f.pos, best.pos) or w.life < 3.0 and f.pos.distance_to(w.knot.pos) < 3.5:
			return w.knot
	return best


func _crosses(w: Fight.Wall, p: Vector2, q: Vector2) -> bool:
	return Geometry2D.segment_intersects_segment(w.a, w.b, p, q) != null


func _path(to: Vector2) -> Vector2:
	return (to - f.pos).normalized()


func _open_way(close: Array) -> Vector2:
	var best := Vector2.ZERO
	var bv := -1e9
	for i in 12:
		var d := Vector2.from_angle(TAU * i / 12.0)
		var p := f.pos + d * 2.5
		var v := 0.0
		for u in close:
			v += p.distance_to(u.pos)
		if absf(p.x) > Fight.HALF.x - 0.6 or absf(p.y) > Fight.HALF.y - 0.6:
			v -= 6.0
		if v > bv:
			bv = v
			best = d
	return best


# ---------------------------------------------------------------- 막기와 피하기
func _defend(it: Dictionary) -> bool:
	var th: Fight.Tele = null
	for t in f.teles:
		if not t.covers(f.pos, 0.55):
			continue
		if not _note(t.id)["see"]:
			continue
		if th == null or t.dur - t.t < th.dur - th.t:
			th = t
	if th == null:
		return _defend_bolt(it)
	var n: Dictionary = _note(th.id)
	var left := th.dur - th.t
	var big: bool = th.unblock or th.dmg >= 8
	var bolt: bool = th.atk["shape"] == "bolt"
	match f.tactic:
		"charge":
			if not big:
				return false
			return _evade(it, th, left)
		"guard":
			if th.unblock:
				return _evade(it, th, left)
			if bolt:
				return false                       # 날아올 때 막는다
			if left < (0.2 if n["sharp"] else 0.25 + n["late"]):
				it["block"] = true
				it["face"] = th.owner.pos - f.pos
				return true
			return false
	if bolt and left > 0.25:
		return false
	return _evade(it, th, left)


func _defend_bolt(it: Dictionary) -> bool:
	for b in f.bolts:
		var d := f.pos - b.pos
		if d.dot(b.dir) <= 0.0 or absf(d.cross(b.dir)) > 0.7:
			continue
		if not _note(b.id)["see"]:
			continue
		var eta := d.length() / 15.0
		if f.tactic == "guard" and eta < (0.2 if _note(b.id)["sharp"] else 0.5):
			it["block"] = true
			it["face"] = b.pos - f.pos
			return true
		if f.tactic == "hunt" and eta < 0.28 and f.dodge_cd <= 0.0:
			it["dodge"] = b.dir.orthogonal() * (1.0 if d.cross(b.dir) < 0.0 else -1.0)
			return true
	return false


# 예고 범위 밖으로 가장 짧게 나가는 길. 걸어서 될 때는 걷고 모자라면 구른다
func _evade(it: Dictionary, t: Fight.Tele, left: float) -> bool:
	var best := Vector2.ZERO
	var need := 1e9
	for i in 16:
		var d := Vector2.from_angle(TAU * i / 16.0)
		for k in 14:
			var r := 0.35 * (k + 1)
			var p := f.pos + d * r
			if absf(p.x) > Fight.HALF.x - 0.4 or absf(p.y) > Fight.HALF.y - 0.4:
				break
			if f.walls.any(func(w): return _crosses(w, f.pos, p)):
				break
			if not t.covers(p, 0.45):
				if r < need:
					need = r
					best = d
				break
	if best == Vector2.ZERO:
		if not t.unblock:
			it["block"] = left < 0.5
			return left < 0.5
		# 갇혔다: 매듭을 끊는다
		for w in f.walls:
			var k := w.knot.pos - f.pos
			it["face"] = k
			it["move"] = k.normalized()
			it["attack"] = f.target_at(k) != null
			return true
		if f.dodge_cd <= 0.0 and left < 0.15:
			it["dodge"] = Vector2(0, 1)
		return true
	if need / f.speed_now() + 0.12 < left:
		if need / f.speed_now() + (0.25 if f.tactic == "hunt" else 0.45) > left or f.target_at(f.face) == null:
			it["move"] = best
			return true
		return false                               # 아직 시간이 있으니 한 번 더 때린다
	if f.dodge_cd <= 0.0 and left < 0.34:
		it["dodge"] = best
		return true
	it["move"] = best
	if not t.unblock and left < 0.3 and f.dodge_cd > 0.0:
		it["block"] = true
		it["face"] = t.owner.pos - f.pos
	return true
