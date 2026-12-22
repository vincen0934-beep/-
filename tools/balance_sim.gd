extends SceneTree
## 화면 없이 여러 판을 돌려 수치를 본다.
## godot --headless --path . -s res://tools/balance_sim.gd -- <판수> [guard|charge|hunt|mix] [each]
## mix: 판마다 하나를 골라 끝까지. each: 일반전마다 세 전술을 같은 조건으로 모두 돌려 본다
## 일반전 결과는 게임과 똑같은 자동 병사다. 보스전은 "사람 대신 피하는 봇"이라 실제 플레이 결과가 아니다.

var tbl := {}


func rec(k: String, won: bool, t: float, lost: int) -> void:
	if not tbl.has(k):
		tbl[k] = {"n": 0, "w": 0, "t": 0.0, "lost": 0, "tmax": 0.0, "tmin": 999.0}
	var r: Dictionary = tbl[k]
	r["n"] += 1
	r["w"] += int(won)
	r["t"] += t
	r["lost"] += lost
	r["tmax"] = maxf(r["tmax"], t)
	r["tmin"] = minf(r["tmin"], t)


static func run_fight(rs: RunState, tac: String) -> Fight:
	var f := Fight.new()
	f.setup(rs.combat_stats(), rs.encounter(), rs.fight_seed(), tac)
	var ai := AutoAI.new()
	ai.setup(f)
	if f.boss_fight:
		ai.react = 0.9
	while f.result == 0 and f.time < 400.0:
		f.step(ai.think())
	return f


func _initialize() -> void:
	DB.boot()
	var a := OS.get_cmdline_user_args()
	var n := int(a[0]) if a.size() > 0 else 200
	var tac: String = a[1] if a.size() > 1 else "mix"
	var each := a.size() > 2 and a[2] == "each"
	var ends := {}
	var full := 0
	var taken := {}
	for k in n:
		var r := RandomNumberGenerator.new()
		r.seed = k * 7 + 3
		var rs := RunState.new()
		rs.start(k * 101 + 5)
		var guard := 0
		while not rs.phase in ["dead", "ending"] and guard < 300:
			guard += 1
			match rs.phase:
				"prep", "boss_prep":
					if rs.stage == 3:
						rs.choose_elite(r.randf() < 0.5)
					if rs.act == 1 and rs.stage == 1:            # 판을 시작할 때 한 번 고른다
						rs.tactic = tac if tac != "mix" else ["guard", "charge", "hunt"][r.randi() % 3]
					var t: String = rs.tactic
					var id := rs.enc_id()
					rs.begin_fight()
					var h0 := rs.hp
					var f := run_fight(rs, t)
					rec(id, f.result == 1, f.time, h0 - f.hp)
					if rs.phase == "fight":
						rec("tactic " + t, f.result == 1, f.time, h0 - f.hp)
					else:
						rec("%s %s" % [id, t], f.result == 1, f.time, h0 - f.hp)
					if each and not f.boss_fight:      # 같은 판, 같은 씨앗으로 세 전술을 모두 본다
						for q in ["charge", "guard", "hunt"]:
							var g := run_fight(rs, q)
							rec("%s %s" % [id, q], g.result == 1, g.time, h0 - g.hp)
					for q in f.stats["taken"]:
						taken[q] = int(taken.get(q, 0)) + int(f.stats["taken"][q])
					rs.finish_fight(f.result == 1, f.hp)
				"loot":
					if rs.loot.is_empty():
						rs.skip_loot()
					else:
						rs.take_loot(r.randi() % rs.loot.size())
						if rs.pending != "":
							rs.pending_sell()
				"boon":
					rs.take_boon(r.randi() % rs.boon_offer.size())
				"shop":
					if rs.hp < rs.max_hp() * 0.75:
						rs.buy_heal()
					for i in rs.shop.size():
						if rs.buy(i) and rs.pending != "":
							rs.pending_cancel()
					rs.leave_shop()
				"pact":
					rs.answer_pact(r.randf() < 0.5)
				"pact_item":
					rs.take_pact(0)
					if rs.pending != "":
						rs.pending_sell()
		var e := "%s %s" % [rs.enc_id(), rs.phase]
		ends[e] = int(ends.get(e, 0)) + 1
	var ks := tbl.keys()
	ks.sort()
	for k in ks:
		var r: Dictionary = tbl[k]
		print("%-14s n=%4d 승 %3d%%  시간 %5.1f (%.0f~%.0f)  잃은 체력 %5.1f" % [k, r["n"], 100 * r["w"] / r["n"], r["t"] / r["n"], r["tmin"], r["tmax"], float(r["lost"]) / r["n"]])
	print("끝난 곳 ", ends)
	print("피해 준 적 ", taken)
	quit()
