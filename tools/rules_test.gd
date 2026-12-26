extends SceneTree
## 규칙 시험 (화면 없음). godot --headless --path . -s res://tools/rules_test.gd
## 예전 cursed_dice/tools/ui_test.gd, balance_sim.gd 는 허세 게임 규칙만 보므로 여기서 새 규칙을 따로 본다.

var bad := 0
var n := 0


func ok(c: bool, what: String, more = "") -> void:
	n += 1
	if not c:
		bad += 1
	print(("통과  " if c else "실패  ") + what + ("" if c and str(more) == "" else "   [%s]" % str(more)))


func fresh(s := 5) -> RunState:
	var r := RunState.new()
	r.start(s)
	return r


func enc(units: Array, boss := false) -> EncounterDef:
	var e := EncounterDef.new()
	for u in units:
		e.units.append(u)
	e.boss = boss
	return e


func fight(r: RunState, units: Array, boss := false, tac := "") -> Fight:
	var f := Fight.new()
	f.setup(r.combat_stats(), enc(units, boss), 9, tac)
	for u in f.units:
		u.state = "idle"
		u.cd = 999.0
	return f


func sig(f: Fight) -> String:
	return "%d %d %d %s %s %s" % [f.result, f.steps, f.hp, f.pos, f.stats, f.rng.state]


# 게임과 같은 방식으로 시간을 쌓아 가며 돌린다
func play(r: RunState, tac: String, speed: int, frame: float) -> Fight:
	var f := Fight.new()
	f.setup(r.combat_stats(), r.encounter(), r.fight_seed(), tac)
	var ai := AutoAI.new()
	ai.setup(f)
	var acc := 0.0
	while f.result == 0 and f.time < 300.0:
		acc = minf(acc + frame * speed, 0.25)
		while acc >= Fight.DT and f.result == 0:
			acc -= Fight.DT
			f.step(ai.think())
		f.take_events()
	return f


func _initialize() -> void:
	DB.boot()
	_same()
	_bag()
	_money()
	_health()
	_boss()
	_combat()
	_sets()
	_tactics()
	_flick()
	_jabs()
	_loops()
	_save()
	_data()
	print("\n규칙 시험 %d개 중 실패 %d개" % [n, bad])
	quit(1 if bad else 0)


# 일반 몬스터의 평타
func _jabs() -> void:
	var run := func(id: String, gap: float, boss: bool, it: Dictionary, sec: float) -> Fight:
		var f := fight(fresh(), [{"e": id, "x": 0.0, "y": 0.0}], boss)
		f.pos = Vector2(0, gap + f.units[0].def.radius + Fight.HERO_R)
		f.units[0].jab_cd = 0.0
		for i in int(sec / Fight.DT):
			f.step(it)
		return f
	var idle := {"face": Vector2(0, -1)}
	var a: Fight = run.call("butcher", 0.5, false, idle, 1.5)
	var tele := a.teles.size()
	ok(a.hp == 38 and tele == 0, "평타: 붙어 있으면 바닥 예고 없이 친다 (백정 3, 방어력 1)", [a.hp, tele])
	a = run.call("butcher", 0.5, false, idle, Fight.JAB_EVERY * 2.0 + 0.5)
	ok(a.stats["taken"].get("갈고리 백정", 0) == 6, "평타: %.1f초마다 한 번" % Fight.JAB_EVERY, a.stats["taken"])
	a = run.call("crossbow", 3.0, false, idle, 1.0)
	ok(a.hp == 40, "평타: 떨어져 있으면 닿지 않는다", a.hp)
	a = run.call("butcher", 0.5, false, {"face": Vector2(0, -1), "block": true}, 1.0)
	ok(a.hp >= 39 and a.cnt["block"] == 1, "평타: 방패로 막을 수 있다", [a.hp, a.cnt["block"]])
	a = run.call("executioner", 0.5, true, idle, 3.0)
	ok(a.hp == 40, "평타: 보스는 치지 않는다", a.hp)
	var f := fight(fresh(), [{"e": "butcher", "x": 0.0, "y": 0.0}])
	f.pos = Vector2(0, 1.5)
	f.turns = 3
	f.units[0].jab_cd = 0.0
	f.step({})
	var up: bool = f.units[0].jab_t >= 0.0
	f.flick(f.units[0])
	for i in 60:
		f.step({})
	ok(up and f.hp == 40, "평타: 휘두르는 중에 튕기면 끊긴다", [up, f.hp])
	f.units[0].pos = f.pos + Vector2(0, -1.3)
	f.units[0].state = "idle"
	f.units[0].cd = 999.0
	f.units[0].jab_cd = 0.0
	for i in 60:
		f.step({})
	ok(f.hp < 40 and f.turns == 3, "평타: 왕의 무게가 센 수를 되돌리지 않는다", [f.hp, f.turns])


# 악마의 손가락: 튕기기
func _flick() -> void:
	var r := fresh()
	var f := fight(r, [{"e": "hammerer", "x": 0.0, "y": 0.0}])
	var u: Fight.Unit = f.units[0]
	f.pos = Vector2(0, 2.0)
	f._begin(u, u.def.attacks[0])
	for i in 12:
		f.step({})
	var ready: bool = u.state == "wind" and f.teles.size() == 1 and f.pace() == Fight.FLICK_SLOW
	var y0 := u.pos.y
	var hp0 := f.hp
	ok(f.flick(u) and ready and f.teles.is_empty() and u.state == "open", "튕기기: 준비하던 공격과 바닥 예고가 사라진다", [ready, f.teles.size(), u.state])
	ok(is_equal_approx(y0 - u.pos.y, Fight.FLICK_PUSH), "튕기기: 병사 반대쪽으로 밀려난다", y0 - u.pos.y)
	var n := 0
	while u.stun > 0.0 and n < 600:
		f.step({})
		n += 1
		if u.stun > 0.0 and u.state != "open":
			n = 9999
	ok(absf(n * Fight.DT - Fight.FLICK_STUN) < 0.03, "튕기기: %.1f초 동안 기절해 아무것도 못 한다" % Fight.FLICK_STUN, n * Fight.DT)
	u.cd = 999.0
	u.jab_cd = 999.0
	for i in 180:
		f.step({})
	ok(f.hp == hp0 and f.take_events().filter(func(e): return e["k"] == "boom").is_empty(), "튕기기: 끊긴 공격은 나중에도 터지지 않는다", [hp0, f.hp])
	# 실을 잣는 중에 끊으면 실이 걸리지 않고, 이어지는 공격도 남지 않는다
	var w := fight(r, [{"e": "spinner", "x": 0.0, "y": -3.0}])
	w._begin(w.units[0], w.units[0].def.attacks[0])
	w.step({})
	w.flick(w.units[0])
	w.units[0].cd = 999.0
	for i in 90:
		w.step({})
	ok(w.walls.is_empty(), "튕기기: 실 조이기도 끊긴다", w.walls.size())
	# 횟수와 조각
	f = fight(r, [{"e": "butcher", "x": 0.0, "y": 0.0}])
	u = f.units[0]
	f.purse = Fight.FLICK_COST - 1
	var first := f.flick(u)
	ok(first and f.flick_spent == 0 and not f.flick_ready() and not f.flick(u) and f.flicks == 1, "튕기기: 첫 번째는 무료, 조각이 모자라면 두 번째는 안 된다", [first, f.flick_spent, f.flicks])
	f._begin(u, u.def.attacks[1])
	ok(Fight.strong(u.atk) and f.pace() == 1.0, "튕기기: 쓸 수 없으면 강한 공격에도 느려지지 않는다")
	f.purse = 99
	ok(f.flick(u) and f.flick_spent == Fight.FLICK_COST and not f.flick(u) and f.flicks == Fight.FLICK_MAX, "튕기기: 두 번째는 조각 %d개, 세 번째는 없다" % Fight.FLICK_COST, [f.flick_spent, f.flicks])
	# 튜토리얼의 연습
	var dr := fight(r, [{"e": "hammerer", "x": 0.0, "y": 0.0}])
	dr.drill = true
	for i in 3:
		dr.flick(dr.units[0])
	dr.units[0].pos = Vector2.ZERO
	dr.units[0].stun = 0.0
	dr.pos = Vector2(0, 1.5)
	dr._begin(dr.units[0], dr.units[0].def.attacks[0])
	dr.hp = 1
	for i in 120:
		dr.step({})
	ok(dr.flicks == 0 and dr.flick_spent == 0 and dr.result == 0 and dr.hp == dr.max_hp and dr.stats["taken"].size() > 0, "연습: 튕기기가 줄지 않고, 맞아도 쓰러지지 않는다", [dr.flicks, dr.result, dr.hp, dr.stats["taken"]])
	# 쓸 수 없는 대상
	var b := fight(r, [{"e": "executioner", "x": 0.0, "y": -3.0}], true)
	ok(not b.flick(b.units[0]) and b.flicks == 0 and b.pace() == 1.0, "튕기기: 보스전에서는 쓸 수 없다")
	var c := fight(r, [{"e": "executioner", "x": 0.0, "y": -3.0}, {"e": "knot", "x": 2.0, "y": 0.0}, {"e": "lancer", "x": -2.0, "y": 0.0}])
	c.units[2].state = "enter"
	ok(not c.flick(c.units[0]) and not c.flick(c.units[1]) and not c.flick(c.units[2]) and not c.flick(null) and c.flicks == 0, "튕기기: 보스, 매듭, 아직 올라오는 적에게는 쓸 수 없다")
	# 조각은 전투가 끝날 때 나간다. 도중에 나가면 전투 전으로 돌아가고 조각도 그대로다
	var s := fresh()
	s.shards = 7
	s.begin_fight()
	ok(int(s.to_dict()["shards"]) == 7 and s.to_dict()["phase"] == "prep", "튕기기: 전투 도중의 저장에는 조각이 그대로 남는다")
	s.finish_fight(true, 30, "", Fight.FLICK_COST)
	ok(s.shards == 7 - Fight.FLICK_COST + s.last_gain, "튕기기: 조각은 전투가 끝날 때 한 번 빠진다", [s.shards, s.last_gain])
	var strongs := []
	for id in DB.enemies:
		if not DB.enemy(id).boss:
			for a in DB.enemy(id).attacks:
				if Fight.strong(a):
					strongs.append("%s/%s" % [id, a["id"]])
	strongs.sort()
	ok(strongs == ["armor/riposte", "armor/thrust", "butcher/chop", "cinder/smash", "hammerer/hammer", "knotter/thread", "spinner/thread"], "강한 공격: 방어 불가이거나 기본 피해 10 이상", strongs)


func _same() -> void:
	var diff := []
	for tac in ["guard", "charge", "hunt"]:
		for at in [[1, 1], [1, 2], [1, 4], [2, 3], [3, 4]]:
			var r := fresh(31)
			r.act = at[0]
			r.stage = at[1]
			var a := sig(play(r, tac, 1, 1.0 / 60.0))
			for v in [[2, 1.0 / 60.0], [1, 1.0 / 144.0], [2, 1.0 / 30.0]]:
				if sig(play(r, tac, v[0], v[1])) != a:
					diff.append([tac, at, v])
	ok(diff.is_empty(), "같은 씨앗과 전술이면 1배속, 2배속, 다른 프레임에서도 결과가 같다 (15개 전투 x 4)", diff)
	var r1 := fresh(31)
	var r2 := fresh(32)
	ok(sig(play(r1, "guard", 1, 1.0 / 60)) != sig(play(r2, "guard", 1, 1.0 / 60)), "씨앗이 다르면 전투도 다르다")
	ok(sig(play(r1, "guard", 1, 1.0 / 60)) != sig(play(r1, "hunt", 1, 1.0 / 60)), "전술이 다르면 전투도 다르다")


func fill(r: RunState) -> void:
	r.equip = ["saw_dagger", "blood_thread", "sauce_shield", "cracked_bell", "old_boots", "hunter_eye", "ash_armor", "coffin_nail"]
	r.store = ["hungry_crown", "gallows_rope", "liar_tongue", "whetstone"]


func _bag() -> void:
	var how := {"sell": 0, "swap": 0, "cancel": 0, "skip": 0}
	for k in how:
		var r := fresh()
		fill(r)
		r.phase = "fight"
		r.finish_fight(true, 30)
		var s := r.shards
		if k == "skip":
			how[k] = int(r.skip_loot() and r.phase == "prep" and r.stage == 2 and r.shards == s + 4)
			continue
		r.take_loot(0)
		var id := r.pending
		var held := id != "" and r.phase == "loot"
		match k:
			"sell":
				r.pending_sell()
				how[k] = int(held and r.phase == "prep" and r.shards == s + r.sell_price(id) and not r.owns(id))
			"swap":
				r.pending_swap(["store", 3])
				how[k] = int(held and r.phase == "prep" and r.store[3] == id and r.shards == s + r.sell_price("whetstone"))
			"cancel":
				r.pending_cancel()
				how[k] = int(held and r.phase == "loot" and r.shards == s and r.skip_loot() and r.phase == "prep")
	ok(how.values().min() == 1, "8+4칸이 가득 차도 팔기, 교체, 취소, 포기로 보상 화면을 나갈 수 있다", how)
	var r := fresh()
	r.phase = "fight"
	ok(r.finish_fight(true, 30) and not r.finish_fight(true, 30), "한 전투의 보상은 한 번만")
	ok(r.take_loot(0) and not r.take_loot(1) and not r.skip_loot(), "보상을 두 번 누르면 두 번째는 무시된다")
	var q := fresh()
	ok(q.gain("old_boots") and not q.gain("old_boots") and q.equip.count("old_boots") == 1, "같은 장비를 겹쳐 가질 수 없다")
	q.phase = "fight"
	ok(not q.swap(["equip", 0], ["equip", 1]) and not q.sell(["equip", 0]), "전투 중에는 장비를 바꾸거나 팔 수 없다")
	var dup := 0
	for s in 300:
		var z := fresh(s)
		fill(z)
		z.store = ["", "", "", ""]
		z.phase = "fight"
		z.finish_fight(true, 30)
		for id in z.loot:
			if z.owns(id) or z.loot.count(id) > 1:
				dup += 1
	ok(dup == 0, "보상 후보에 가진 장비나 같은 장비가 겹쳐 나오지 않는다 (300판)", dup)


func shop(s := 4) -> RunState:
	var r := fresh(s)
	r.stage = 4
	r.phase = "fight"
	r.finish_fight(true, 20)
	r.skip_loot()
	return r


func _money() -> void:
	var r := shop()
	r.shards = 2
	var before := JSON.stringify(r.to_dict())
	ok(r.phase == "shop" and not r.buy(0) and not r.buy_heal() and not r.reroll() and JSON.stringify(r.to_dict()) == before, "조각이 모자라면 구매, 회복, 갱신이 모두 막히고 상태가 그대로다")
	r.shards = 100
	ok(r.buy(0) and r.shards == 100 - DB.item(r.equip[0]).price, "구매하면 값만큼 줄어든다")
	var s := r.shards
	ok(not r.buy(0) and r.shards == s, "이미 산 물건은 다시 살 수 없다")
	ok(r.buy_heal() and not r.buy_heal(), "상점 회복은 한 번뿐")
	ok(r.reroll() and r.reroll() and not r.reroll(), "진열 갱신은 두 번까지")
	r.hp = r.max_hp()
	r.healed = false
	ok(not r.buy_heal(), "체력이 가득하면 회복을 살 수 없다")
	var f := shop()
	fill(f)
	f.shop[0] = {"id": "lead_heart", "sold": false}
	f.shards = 50
	f.buy(0)
	ok(f.pending == "lead_heart" and not f.leave_shop() and f.pending_cancel() and f.shards == 50 and not f.shop[0]["sold"] and f.leave_shop(), "가득 찬 채로 산 물건을 취소하면 값이 돌아오고 상점을 나갈 수 있다")
	ok(f.phase == "boss_prep", "일반전 4 뒤 상점을 나가면 보스 준비")


func _health() -> void:
	var r := fresh()
	r.gain("lead_heart")
	ok(r.max_hp() == 48 and r.hp == 40, "납 심장은 최대 체력만 늘린다", [r.max_hp(), r.hp])
	r.hp = 48
	for i in 5:
		r.toggle(["equip", 0])
		r.toggle(["store", 0])
	ok(r.hp == 40, "장비를 뺐다 끼워도 체력이 회복되지 않는다", r.hp)
	var q := fresh()
	q.gain("glass_heart")
	ok(q.max_hp() == 30 and q.hp == 30, "유리 심장은 최대 체력을 줄이고 현재 체력도 맞춘다", [q.max_hp(), q.hp])
	q.sell(["equip", 0])
	ok(q.max_hp() == 40 and q.hp == 30, "유리 심장을 팔아도 체력이 채워지지 않는다", [q.max_hp(), q.hp])
	var l := fresh()
	l.phase = "boon"
	l.stage = 2
	l.boon_offer = ["love", "greed", "mercy"]
	l.take_boon(0)
	ok(l.max_hp() == 50, "사랑의 가호를 받으면 기본 최대 체력이 50", l.max_hp())
	ok(l.hp == 50 and not l.boon_offer.has("love"), "사랑의 가호는 늘어난 10만큼 체력도 준다", l.hp)


func _boss() -> void:
	var r := fresh()
	fill(r)
	r.boons = ["love", "patience"]
	r.stage = 5
	r.phase = "boss_prep"
	r.hp = 45
	r.shards = 17
	var eq := r.equip.duplicate()
	r.begin_fight()
	ok(r.hp == mini(45, r.max_hp()) and r.equip == eq and r.boons == ["love", "patience"] and r.shards == 17, "보스전에 들어가도 체력, 장비, 가호, 조각이 그대로다")
	var a := Fight.new()
	a.setup(r.combat_stats(), r.encounter(), 1)
	a.cnt["block"] = 2
	a.cnt["hit"] = 2
	a.cnt["patience"] = true
	var b := Fight.new()
	b.setup(r.combat_stats(), r.encounter(), 1)
	ok(b.cnt["block"] == 0 and b.cnt["hit"] == 0 and not b.cnt["patience"] and b.has.has("bell") and b.max_hp == r.max_hp(), "전투별 횟수만 새로 시작한다")
	r.tactic = "charge"
	var c := Fight.new()
	c.setup(r.combat_stats(), r.encounter(), 1, r.tactic)
	ok(c.tactic == "charge" and not c.can_roll(), "처음 고른 전술은 보스전에도 그대로 간다")
	var w := fresh()
	w.stage = 5
	w.phase = "boss_prep"
	w.hp = 6
	w.begin_fight()
	ok(w.hp == 24, "보스 앞에서는 적어도 최대 체력의 60%", w.hp)
	w.finish_fight(true, 3)
	var s := w.shards
	ok(w.hp == 40 and s == 15 and w.phase == "boon", "보스를 이기면 완전 회복과 조각 15, 가호")
	w.take_boon(0)
	ok(w.act == 2 and w.stage == 1 and w.phase == "prep", "다음 막으로 넘어간다")
	w.boons = ["love", "greed", "mercy"]
	w.stage = 5
	w.phase = "boss"
	w.finish_fight(true, 3)
	ok(w.act == 3 and w.stage == 1 and w.phase == "prep" and w.boons.size() == RunState.BOON_MAX, "가호 셋을 다 고른 뒤에는 보스를 이겨도 가호를 묻지 않고 다음 막으로 간다")
	w.stage = 2
	w.phase = "loot"
	w.loot = []
	w.skip_loot()
	ok(w.phase == "shop" and w.boon_offer.is_empty(), "가호 셋을 다 고른 뒤에는 바로 상점이 열린다")


func _combat() -> void:
	var r := fresh()
	r.equip[1] = "cracked_bell"
	for boss in [false, true]:
		var name := "보스전" if boss else "일반전"
		var f := fight(r, [{"e": "nailer" if boss else "butcher", "x": 0.0, "y": 3.0}], boss)
		f.pos = Vector2(0, 4.6)
		f.armor = 50
		var got := []
		for i in 6:
			f.step({"block": true, "face": Vector2(0, -1)})
			f.take_events()
			f.hurt(5, f.units[0], "시험", f.units[0].pos, false, true)
			got.append(f.take_events().filter(func(e): return e["k"] == "bell").size())
		ok(got == [0, 0, 1, 0, 0, 1], name + ": 금 간 종은 세 번째 막기에 한 번만 울린다", got)
	# 막기, 정확한 막기, 회피, 막을 수 없는 공격
	var p := fresh()
	var f := fight(p, [{"e": "butcher", "x": 0.0, "y": 3.0}])
	f.pos = Vector2(0, 4.6)
	f.step({"block": true, "face": Vector2(0, -1)})
	ok(f.hurt(20, f.units[0], "시험", f.units[0].pos, false, true) == "parry" and f.hp == 40, "들어 올린 직후 막으면 피해가 없다")
	for i in 30:
		f.step({"block": true, "face": Vector2(0, -1)})
	ok(f.hurt(20, f.units[0], "시험", f.units[0].pos, false, true) == "block" and f.hp == 35, "늦게 막으면 70% 줄고 방어력이 빠진다 (20 → 5)", f.hp)
	ok(f.hurt(20, f.units[0], "시험", f.units[0].pos, true, true) == "hit" and f.hp == 16, "방어 불가 공격은 방패를 뚫는다", f.hp)
	ok(f.hurt(2, f.units[0], "시험", f.pos + Vector2(0, 2), false, true) == "hit", "등 뒤에서 온 공격은 막히지 않는다")
	f.step({"dodge": Vector2(1, 0)})
	ok(f.hurt(20, f.units[0], "시험", f.units[0].pos, true, true) == "dodge", "구르는 동안에는 맞지 않는다")
	# 함께 쓰러지면 패배
	var d := fight(p, [{"e": "starved", "x": 0.0, "y": 3.0}])
	d.hp = 0
	d._damage(d.units[0], 999, "direct")
	d.step({})
	ok(d.result == -1, "동시에 쓰러지면 패배")


func _tactics() -> void:
	var p := fresh()
	# 돌격: 적마다 첫 타에만 출혈과 독
	var f := fight(p, [{"e": "starved", "x": 0.0, "y": 3.2}], false, "charge")
	f.pos = Vector2(0, 4.2)
	f.crit = 0.0
	f._strike()
	var u: Fight.Unit = f.units[0]
	var first := [u.bleed, u.poison]
	f._strike()
	ok(first == [Fight.CHARGE_BLEED, Fight.POISON_TIME] and u.bleed == Fight.CHARGE_BLEED and u.bleed > 0, "돌격: 첫 타에만 출혈과 독이 걸린다", first)
	# 독에 걸린 적의 공격은 약해진다
	f.armor = 0
	var h := f.hp
	f.hurt(10, u, "시험", u.pos, true, true)
	ok(h - f.hp == 8, "독에 걸린 적의 공격은 80%%로 줄어든다 (10 → 8)", h - f.hp)
	# 수비: 튕겨낸 뒤 첫 공격이 0.5초 기절
	var g := fight(p, [{"e": "starved", "x": 0.0, "y": 3.2}], false, "guard")
	g.pos = Vector2(0, 4.2)
	g.step({"block": true, "face": Vector2(0, -1)})
	var gu: Fight.Unit = g.units[0]
	var r := g.hurt(5, gu, "시험", gu.pos, false, true)
	g.step({"face": Vector2(0, -1)})
	g._strike()
	ok(r == "parry" and gu.stun > 0.0 and gu.state == "open", "수비: 튕겨낸 뒤 첫 공격이 적을 기절시킨다", [r, gu.stun, gu.state])
	g._strike()
	ok(g.stats["stun"] == 1, "기절은 튕겨낼 때마다 한 번만", g.stats["stun"])
	_swats(p)
	_boss_cues()
	var bb := fight(p, [{"e": "executioner", "x": 0.0, "y": 0.0}], true)
	var nb := fight(p, [{"e": "butcher", "x": 0.0, "y": 0.0}], false)
	bb.units[0].max_hp = 200
	nb.units[0].max_hp = 200
	ok(bb.burst_dmg(bb.units[0], 1.0) == roundi(15 * 0.7) and nb.burst_dmg(nb.units[0], 1.0) == 15, "출혈이 터지는 피해는 보스에게만 30% 줄어든다", [bb.burst_dmg(bb.units[0], 1.0), nb.burst_dmg(nb.units[0], 1.0)])
	# 구르기는 사냥만
	var rolled := []
	for t in ["charge", "guard", "hunt"]:
		var s := fight(p, [{"e": "starved", "x": 0.0, "y": 3.2}], false, t)
		s.step({"dodge": Vector2(1, 0)})
		rolled.append(s.dodge_t > 0.0)
	ok(rolled == [false, false, true], "구르기는 사냥만 할 수 있다", rolled)
	# 보스의 새 공격: 끝까지 이어지고 빈틈이나 추스름으로 끝난다
	var bad_atk := []
	for bid in ["executioner", "widow", "contract", "contract_r", "devil_face"]:
		for at in DB.enemy(bid).attacks:
			if at["shape"] != "seq":
				continue
			var bf := fight(p, [{"e": bid, "x": 0.0, "y": -3.0}], true, "guard")
			bf.armor = 0
			bf.pos = Vector2(0, -0.8)
			var bu: Fight.Unit = bf.units[0]
			bu.cd = 0.0
			bu.forced = at["id"]
			var h0 := bf.hp
			var seen := 0
			for i in 600:
				bf.step({})
				seen = maxi(seen, bf.teles.size())
				if bu.state in ["recover", "open", "idle"] and bf.time > 0.5:
					break
			if not bu.state in ["recover", "open", "idle"] or seen == 0 or bf.hp >= h0:
				bad_atk.append([bid, at["id"], bu.state, seen, h0 - bf.hp])
	ok(bad_atk.is_empty(), "보스의 이어지는 공격은 가만히 있으면 맞고, 끝나면 빈틈이나 추스름이 온다", bad_atk)
	# 보스 페이지
	var ex := fight(p, [{"e": "executioner", "x": 0.0, "y": -3.0}], true, "guard")
	var eu: Fight.Unit = ex.units[0]
	ex._damage(eu, eu.max_hp / 2 + 1, "direct")
	ok(eu.phase == 2 and eu.forced == "nails", "1막 보스: 체력 절반에서 2페이지, 못 폭발로 연다", [eu.phase, eu.forced])
	var cf := fight(p, [{"e": "contract", "x": 0.0, "y": -3.0}], true, "guard")
	var cu: Fight.Unit = cf.units[0]
	var n0 := cf.units.size()
	cf._damage(cu, int(cu.max_hp * 0.35), "direct")
	var right: Array = cf.units.filter(func(x): return x.def.id == "contract_r")
	var h1 := cu.hp
	if not right.is_empty():
		cf._damage(right[0], 10, "direct")
	ok(cu.phase == 2 and right.size() == 1 and right[0].link == cu and cu.hp == h1 - 10, "3막 보스: 2/3 에서 오른손이 들어오고, 오른손을 때려도 본체 체력이 준다", [cu.phase, right.size(), cu.hp, h1])
	cf._damage(cu, int(cu.max_hp * 0.34), "direct")
	var face: Array = cf.units.filter(func(x): return x.def.id == "devil_face")
	ok(cu.phase == 3 and face.size() == 1 and face[0].forced == "inferno", "3막 보스: 1/3 에서 얼굴이 내려와 불바다로 연다", [cu.phase, face.size()])
	cf._damage(cu, 9999, "direct")
	cf.step({})
	ok(cf.result == 1 and cf.units.all(func(x): return not x.alive()), "본체가 쓰러지면 손과 얼굴도 함께 쓰러지고 이긴다", cf.result)
	# 불바다: 서 있으면 1초마다 탄다
	var fz := fight(p, [{"e": "devil_face", "x": 0.0, "y": -5.4}], true, "guard")
	fz.armor = 0
	var fu: Fight.Unit = fz.units[0]
	var zt := fz._tele(fu, {"shape": "seq", "dmg": 1, "zone": 3.0}, "circle", fz.pos, 1.0)
	zt.rad = 2.0
	fz.teles.erase(zt)
	fz._resolve(zt)
	var hz := fz.hp
	for i in int(2.2 / Fight.DT):
		fz.step({})
	ok(fz.fires.size() == 1 and hz - fz.hp >= 2, "불바다 위에 서 있으면 1초마다 피해를 받는다", [fz.fires.size(), hz - fz.hp])


func _loops() -> void:
	var r := fresh()
	r.equip = ["saw_dagger", "blood_thread", "sauce_shield", "cracked_bell", "gallows_rope", "", "", ""]
	r.boons = ["silence", "revenge"]
	var f := fight(r, [{"e": "nailer", "x": 0.0, "y": 3.2}, {"e": "nailer", "x": 1.5, "y": 3.2}], true)
	f.pos = Vector2(0, 4.6)
	f.hp = 20
	var hits: int = 0
	for i in 60 * 6:
		f.step({"attack": true, "face": Vector2(0, -1)})
		hits += f.take_events().filter(func(e): return e["k"] == "hit").size()
	ok(f.cnt["hit"] == hits and hits <= 7, "출혈 피해는 적중 횟수를 늘리지 않는다", [f.cnt["hit"], hits])
	ok(f.stats["bleed"] > 0 and f.stats["heal"] <= 2 * 3 + 2 + 2, "출혈 회복은 재사용 시간마다 한 번뿐이다", f.stats)
	var e0 := f.events.size()
	f.step({"block": true, "face": Vector2(0, -1)})
	f.take_events()
	var foe: Fight.Unit = f.foes()[0]
	f.hurt(9, foe, "시험", f.pos + Vector2(0, -1), false, true)
	var evs := f.take_events()
	ok(evs.filter(func(e): return e["k"] == "reflect").size() == 1 and evs.size() < 10, "반사는 한 번만 일어나고 다시 반사를 부르지 않는다", evs.map(func(e): return e["k"]))
	# 모든 장비와 가호를 다 켜고 모든 전투를 돌려도 사건이 쏟아지거나 끝나지 않는 전투가 없다
	var worst := 0
	var stuck := []
	for id in DB.encounters:
		var z := fresh(3)
		z.equip = DB.items.keys().filter(func(q): return q != "king_weight")
		z.boons = DB.boons.keys()
		var g := Fight.new()
		var st := z.combat_stats()
		st["hp"] = st["max_hp"]
		g.setup(st, DB.encounters[id], 4, "guard")
		var ai := AutoAI.new()
		ai.setup(g)
		while g.result == 0 and g.time < 240.0:
			g.step(ai.think())
			worst = maxi(worst, g.take_events().size())
		if g.result == 0:
			stuck.append(id)
	ok(worst < 120 and stuck.is_empty(), "장비 84개와 가호 7개를 모두 켠 채 모든 전투가 끝난다", [worst, stuck])


func _save() -> void:
	var wrong := []
	for s in 40:
		var r := fresh(s)
		var rnd := RandomNumberGenerator.new()
		rnd.seed = s
		var g := 0
		while not r.phase in ["dead", "ending"] and g < 200:
			g += 1
			var c := RunState.new()
			c.from_dict(JSON.parse_string(JSON.stringify(r.to_dict())))
			for q in [r, c]:                    # 저장본과 원본이 같은 선택에 같은 결과를 낸다
				match q.phase:
					"prep", "boss_prep":
						q.begin_fight()
						q.finish_fight(true, q.hp - 2 if q.hp > 5 else 5)
					"loot":
						q.take_loot(0)
						q.pending_sell()
					"boon":
						q.take_boon(0)
					"shop":
						q.buy(1)
						q.pending_cancel()
						q.reroll()
						q.leave_shop()
					"pact":
						q.answer_pact(s % 2 == 0)
					"pact_item":
						q.take_pact(0)
						q.pending_sell()
			if JSON.stringify(r.to_dict()) != JSON.stringify(c.to_dict()):
				wrong.append([s, r.enc_id(), r.phase])
				break
			r = c
	ok(wrong.is_empty(), "전투 사이마다 저장하고 불러와도 이후 보상과 진열이 같다 (40판, 3막 끝까지)", wrong.slice(0, 3))


func _data() -> void:
	var miss := []
	for id in DB.items:
		if not ResourceLoader.exists("res://images/items/%s.png" % id):
			miss.append(id)
	for id in DB.enemies:
		if id != "knot" and not ResourceLoader.exists("res://images/enemies/%s.png" % id):
			miss.append(id)
	for id in DB.encounters:
		var e: EncounterDef = DB.encounters[id]
		for u in e.units:
			var t := e.danger_text(DB.enemy(u["e"]))
			if t == "" or t.contains("{"):
				miss.append([id, t])
	for id in DB.enemies:
		for a in DB.enemy(id).attacks:
			if float(a["wind"]) < 0.5:
				miss.append(["예고가 너무 짧음", id, a["id"], a["wind"]])
	ok(miss.is_empty(), "모든 장비와 적에 그림, 위험 설명, 0.5초 이상의 예고가 있다", miss)
	ok(Hud.josa("잿불", "과", "와") == "잿불과" and Hud.josa("도토리", "과", "와") == "도토리와" and Hud.josa("Kai", "이", "가") == "Kai가", "이름에 맞는 조사")


# 시너지, 출혈, 왕의 무게, 숨은 조합
func _sets() -> void:
	_traits()
	_stacks()
	_king()
	_crowd()
	_new_foes()
	var r := fresh()
	r.equip[0] = "sauce_shield"
	r.store[2] = "cracked_bell"
	ok(r.sets_on() == ["bell_ringer"], "숨은 조합: 하나가 보관함에 있어도 켜진다", r.sets_on())
	var f := fight(r, [{"e": "butcher", "x": 0.0, "y": 3.0}])
	f.pos = Vector2(0, 4.6)
	f.armor = 50
	var got := []
	for i in 4:
		f.step({"block": true, "face": Vector2(0, -1)})
		f.take_events()
		f.hurt(5, f.units[0], "시험", f.units[0].pos, false, true)
		got.append(f.take_events().filter(func(e): return e["k"] == "bell").size())
	ok(got == [0, 1, 0, 1], "숨은 조합 종지기: 두 번째 막기마다 종이 울린다", got)
	ok(int(DB.item("cracked_bell").p["every"]) == 3, "성종 원본은 그대로 3회", DB.item("cracked_bell").p)
	r.store[2] = ""
	ok(r.sets_on().is_empty(), "하나만 있으면 켜지지 않는다")
	var wrong := []
	for st in RunState.SETS:
		for id in st["items"]:
			if not DB.items.has(id):
				wrong.append(id)
			elif DB.item(id).desc.contains(st["name"]):
				wrong.append([id, st["name"]])
		for k in st.get("mods", {}):
			if not (RunState.EXTRA.has(k) or RunState.BASE.has(k) or k == "dmg"):
				wrong.append(k)
	ok(wrong.is_empty(), "숨은 조합의 장비가 모두 있고, 설명에 이름이 새지 않는다", wrong)
	var hid := fresh()
	hid.equip[0] = "crow_feather"
	var after := hid.equip.duplicate()
	after[1] = "glass_heart"
	ok(hid.compare(after).any(func(x): return x[0] == "치명타율" and x[2] == "55%"), "비교 화면은 숨은 조합을 미리 셈하지 않는다", hid.compare(after))
	# 썩은 향로: 독에 걸린 적은 25% 더 받는다
	var q := fresh()
	q.equip[0] = "rot_censer"
	var g := fight(q, [{"e": "butcher", "x": 0.0, "y": 3.0}])
	var u: Fight.Unit = g.units[0]
	var hp0 := u.hp
	g._damage(u, 8, "test")
	var plain := hp0 - u.hp
	g.add_poison(u, 6.0)
	hp0 = u.hp
	g._damage(u, 8, "test")
	ok(plain == 8 and hp0 - u.hp == 10, "썩은 향로: 독 걸린 적은 피해 8 → 10", [plain, hp0 - u.hp])
	# 묘지기 등불 1 + 숨은 조합 밤샘 2
	var l := fresh()
	l.hp = 20
	l.equip[0] = "grave_lantern"
	l.equip[1] = "old_blood"
	var h := fight(l, [{"e": "starved", "x": 0.0, "y": 3.0}, {"e": "starved", "x": 2.0, "y": 3.0}])
	var before := h.hp
	h._damage(h.units[0], 999, "test")
	ok(h.hp - before == 3, "숨은 조합 밤샘: 적을 쓰러뜨리면 3 회복", h.hp - before)
	# 그림자 망토: 구른 뒤 공격 간격이 짧아진다
	var c := fresh()
	c.equip[0] = "shade_cloak"
	var k := fight(c, [{"e": "butcher", "x": 0.0, "y": 3.0}], false, "hunt")
	var i0 := k.interval_now()
	k.step({"dodge": Vector2(1, 0)})
	ok(k.interval_now() < i0 * 0.7, "그림자 망토: 구른 직후 공격 간격 40% 감소", [i0, k.interval_now()])
	# 사냥 구르기 대기는 2초 (일반전·보스전, 직접 조작·오토 모두 같은 값)
	for boss in [false, true]:
		var z := fight(fresh(), [{"e": "butcher", "x": 0.0, "y": 3.0}], boss, "hunt")
		ok(is_equal_approx(z.dodge_max_now(), 2.025), "사냥 구르기 재사용 약 2초 (%s)" % ("보스전" if boss else "일반전"), z.dodge_max_now())
	# 거래: 보스전 전에 치명타 +15%p, 조각 +10
	var p := fresh()
	p.phase = "pact"
	var s0 := p.shards
	var c0: float = p.combat_stats()["crit"]
	p.answer_pact(true)
	ok(p.shards == s0 + RunState.PACT_SHARDS and is_equal_approx(p.combat_stats()["crit"], c0 + 0.15), "거래를 받으면 조각 10개와 치명타 +15%p", [p.shards, p.combat_stats()["crit"]])


func _traits() -> void:
	var c := Traits.count(DB.items.keys())
	var wrong := []
	var tops := {}
	for id in DB.items:
		for k in DB.item(id).mods:
			if not (RunState.EXTRA.has(k) or RunState.BASE.has(k) or k == "dmg"):
				wrong.append([id, k])
		for t in DB.item(id).traits:
			if not Traits.LIST.has(t):
				wrong.append([id, t])
		if DB.item(id).traits.is_empty():
			wrong.append(id)
	for t in Traits.LIST:
		var top: int = Traits.LIST[t]["tiers"][-1]["n"]
		tops[top] = true
		if int(c.get(t, 0)) < top or top > RunState.EQUIP:
			wrong.append([t, c.get(t, 0), top])
		for q in Traits.LIST[t]["tiers"]:
			for k in q["mods"]:
				if not (RunState.EXTRA.has(k) or RunState.BASE.has(k) or k == "dmg"):
					wrong.append([t, k])
	ok(wrong.is_empty() and DB.items.size() == 85, "장비 85개 모두 계열이 있고, 모든 시너지를 끝까지 켤 수 있다", [DB.items.size(), wrong])
	ok([1, 4, 5, 6].all(func(n): return tops.has(n)), "시너지마다 끝 단계의 개수가 다르다 (1, 4, 5, 6)", tops.keys())
	var r := fresh()
	r.equip[0] = "tower_door"
	var a0: int = r.combat_stats()["armor"]
	r.store[0] = "iron_mask"
	var a1: int = r.combat_stats()["armor"]
	r.swap(["store", 0], ["equip", 1])
	ok(a0 == 2 and a1 == 2 and r.combat_stats()["armor"] == 3, "시너지는 장비 칸에 낀 것만 센다", [a0, a1, r.combat_stats()["armor"]])


func _stacks() -> void:
	var r := fresh()
	r.equip[0] = "saw_dagger"
	var f := fight(r, [{"e": "executioner", "x": 0.0, "y": 3.0}], true)
	f.pos = Vector2(0, 4.6)
	f.crit = 0.0
	var u: Fight.Unit = f.units[0]
	u.max_hp = 999
	u.hp = 999
	var at := []
	for i in 30:
		f._strike()
		for e in f.take_events():
			if e["k"] == "burst":
				at.append([i + 1, e["dmg"]])
	ok(at.map(func(x): return x[0]) == [10, 15, 25, 30] and at[1][1] > at[0][1], "출혈: 10번째 타격에 터지고 15번째에 더 크게 터진 뒤 다시 쌓인다", at)
	var g := fight(r, [{"e": "butcher", "x": 0.0, "y": -3.0}])
	g.add_bleed(g.units[0], 1)
	var h0: int = g.units[0].hp
	for i in int(6.1 / Fight.DT):
		g.step({})
	ok(h0 - g.units[0].hp == 3, "출혈은 2초마다 1씩 깎는다 (6초에 3)", h0 - g.units[0].hp)
	# 피바다: 번진 출혈은 이어서 터지지 않는다
	var q := fresh()
	q.equip = ["saw_dagger", "rusty_hook", "blood_thread", "bone_saw", "skull_cup", "old_blood", "", ""]
	var k := fight(q, [{"e": "butcher", "x": 0.0, "y": 3.0}, {"e": "butcher", "x": 1.5, "y": 3.0}])
	k.units[1].bleed = 7
	k.add_bleed(k.units[0], 8)
	var n: int = k.take_events().filter(func(e): return e["k"] == "burst").size()
	ok(n == 1 and k.units[1].hp < k.units[1].max_hp and k.units[1].bleed == 7, "피바다: 8에 터지고 옆 적도 다치지만, 번진 출혈은 이어서 터지지 않는다", [n, k.units[1].bleed])
	# 얼리기와 화상
	var z := fight(fresh(), [{"e": "butcher", "x": 0.0, "y": 3.0}])
	z.add_chill(z.units[0], 6)
	var iced: bool = z.units[0].ice > 0.0 and z.units[0].state == "open"
	z.add_chill(z.units[0], 6)
	ok(iced and z.units[0].chill == 0, "냉기 6에 얼어붙고, 바로 다시 얼지는 않는다")
	z.add_burn(z.units[0], 9)
	h0 = z.units[0].hp
	for i in int(5.0 / Fight.DT):
		z.step({})
	ok(h0 - z.units[0].hp in [6, 8] and z.units[0].burn == 0, "화상은 5까지 쌓이고 4초 뒤 꺼진다", [h0 - z.units[0].hp, z.units[0].burn])
	# 보호막과 되살아남
	var w := fresh()
	w.equip[0] = "iron_mask"
	w.equip[1] = "saint_finger"
	var y := fight(w, [{"e": "butcher", "x": 0.0, "y": 3.0}])
	y.armor = 0
	y.hurt(8, y.units[0], "시험", y.units[0].pos, true, true)
	ok(y.hp == 37 and y.ward == 0, "보호막 5가 먼저 받는다", [y.hp, y.ward])
	y.hurt(99, y.units[0], "시험", y.units[0].pos, true, true)
	var back := y.hp
	y.inv = 0.0
	y.hurt(99, y.units[0], "시험", y.units[0].pos, true, true)
	ok(back == 6 and y.hp == 0, "성인의 손가락뼈는 한 번만 살린다", [back, y.hp])


func _king() -> void:
	var r := fresh()
	r.equip[0] = "whetstone"
	r.gain("king_weight")
	ok(r.store[0] == "king_weight" and r.combat_stats()["atk"] == 8, "왕의 무게는 보관함에 들어와 끼기 전에는 아무 일도 없다", r.store)
	r.swap(["store", 0], ["equip", 1])
	ok(r.combat_stats()["atk"] == 6 and r.combat_stats()["effects"].keys() == ["king"], "왕의 무게를 끼면 다른 장비는 힘을 잃는다", r.combat_stats()["effects"])
	var f := fight(r, [{"e": "butcher", "x": 0.0, "y": 3.0}])
	for i in 4:
		f._survived()
	f.hurt(3, f.units[0], "시험", f.units[0].pos, true, true)
	var t0 := f.turns
	for i in 5:
		f._survived()
	ok(t0 == 0 and f.king, "맞으면 처음부터 세고, 5번 이어서 넘기면 왕이 깨어난다", [t0, f.king])
	var seen := 0
	var hero := 0
	for s in 2000:
		var z := fresh(s)
		var got := z._draw(4)
		seen += int("king_weight" in got)
		hero += got.filter(func(q): return DB.item(q).rarity == "영웅").size()
	ok(hero > 250 and hero < 650, "영웅 장비는 진열 한 칸에 3~8%쯤 나온다", "8000칸 중 %d" % hero)
	ok(seen > 0 and seen < 20, "왕의 무게는 진열 1000번에 몇 번만 나온다", "2000번 중 %d" % seen)


func _crowd() -> void:
	# 칼바람: 앞에 있는 적을 함께 베고, 뒤에 있는 적은 놓친다
	var r := fresh()
	r.equip = ["moon_sickle", "feather_fan", "", "", "", "", "", ""]
	var f := fight(r, [{"e": "butcher", "x": 0.0, "y": 3.0}, {"e": "butcher", "x": 1.4, "y": 3.2}, {"e": "butcher", "x": 0.0, "y": 6.0}])
	f.crit = 0.0
	f._strike()
	var lost := f.units.map(func(u): return u.max_hp - u.hp)
	ok(lost[0] == 6 and lost[1] > 0 and lost[1] < 6 and lost[2] == 0, "칼바람: 앞의 다른 적도 함께 베고 뒤는 베지 않는다", lost)
	# 휩쓸기: 7타마다 뒤까지
	r.equip[2] = "mill_blade"
	f = fight(r, [{"e": "butcher", "x": 0.0, "y": 3.0}, {"e": "butcher", "x": 0.0, "y": 6.0}])
	f.crit = 0.0
	var at := []
	for i in 14:
		f._strike()
		if f.take_events().any(func(e): return e["k"] == "whirl"):
			at.append(i + 1)
	ok(at == [7, 14] and f.units[1].hp < f.units[1].max_hp, "휩쓸기: 7타마다 주변 모두를 친다", at)
	# 쓰러질 때 번지는 피해는 끝없이 이어지지 않고 모두 쓰러지면 이긴다
	var g := fight(fresh(), [{"e": "rag_doll", "x": 0.0, "y": 3.0}, {"e": "rag_doll", "x": 1.0, "y": 3.0}, {"e": "rag_doll", "x": 2.0, "y": 3.0}, {"e": "butcher", "x": 3.0, "y": 3.0}])
	g.x["soul_boom"] = 1.0
	g.x["poison_cloud"] = 6
	g.x["burn_boom"] = 8
	for u in g.units:
		u.poison = 6.0
		u.burn = 5
	g._damage(g.units[0], 99, "direct")
	ok(g.units.filter(func(u): return u.alive()).size() == 1 and g.units[3].hp < g.units[3].max_hp, "번지는 피해: 인형 셋이 이어서 쓰러지고 백정은 버틴다", g.units[3].hp)
	var z := fight(fresh(), [{"e": "butcher", "x": 0.0, "y": 3.0}, {"e": "butcher", "x": 1.5, "y": 3.0}])
	z.x["ice_burst"] = 6
	z.units[1].chill = 4
	z.add_chill(z.units[0], 6)
	ok(z.units[1].ice > 0.0 and z.units[0].hp < z.units[0].max_hp, "냉기 폭발은 옆 적을 이어서 얼리고 한 번씩만 돈다", z.units.map(func(u): return u.max_hp - u.hp))
	z.x["heal_wave"] = 2
	z.hp = 10
	var h1: int = z.units[0].hp
	z.heal(4)
	z.heal(4)
	ok(h1 - z.units[0].hp == 11, "성가의 물결: 회복 4에 피해 11, 재사용 1초", h1 - z.units[0].hp)


func _new_foes() -> void:
	# 문짝: 헛친 뒤에만 온전히 맞는다
	var f := fight(fresh(), [{"e": "plank_guard", "x": 0.0, "y": 3.0}])
	f.crit = 0.0
	f._strike()
	var a: int = f.units[0].max_hp - f.units[0].hp
	f._open(f.units[0], 1.0)
	f._strike()
	ok(a == 3 and f.units[0].max_hp - f.units[0].hp == 9, "문짝 든 시종: 직접 공격은 절반, 빈틈에는 온전히", [a, f.units[0].max_hp - f.units[0].hp])
	# 종: 다친 동료를 되돌리고, 기절시키면 끊긴다
	for cut in [false, true]:
		var g := fight(fresh(), [{"e": "bell_ringer", "x": 0.0, "y": -5.0}, {"e": "butcher", "x": 4.0, "y": -5.0}])
		g.units[1].hp = 40
		g.units[0].cd = 0.0
		for i in int(2.3 / Fight.DT):
			g.step({})
			if cut and i == 30:
				g._stun(g.units[0], 0.5)
		ok(g.units[1].hp == (40 if cut else 65), "치유의 종: " + ("기절시키면 끊긴다" if cut else "다친 동료의 체력을 25% 되돌린다"), g.units[1].hp)
	var c := fight(fresh(), [{"e": "clerk", "x": 0.0, "y": -5.0}, {"e": "butcher", "x": 4.0, "y": -5.0}])
	c.units[0].forced = "urge"
	c.units[0].cd = 0.0
	for i in int(2.0 / Fight.DT):
		c.step({})
	ok(c.units[1].fast > 0.0 and is_equal_approx(c._rage(c.units[1]), 0.7), "계약 서기: 동료의 공격이 30% 빨라진다", c.units[1].fast)
	# 촛불 아이: 쓰러진 자리에서 터진다
	var b := fight(fresh(), [{"e": "candle_child", "x": 0.0, "y": 3.2}, {"e": "butcher", "x": 0.0, "y": -5.0}])
	b._damage(b.units[0], 99, "direct")
	for i in int(1.0 / Fight.DT):
		b.step({})
	ok(b.stats["taken"].has("촛불 아이"), "촛불 아이: 쓰러진 자리에 서 있으면 촛농에 덴다", b.stats["taken"])
	# 바늘 부채: 다섯 갈래지만 한 번의 공격으로 센다
	var k := fresh()
	k.equip[0] = "king_weight"
	var n := fight(k, [{"e": "needler", "x": -6.0, "y": -5.0}])
	n.units[0].cd = 0.0
	n.pos = Vector2(1, 2)
	var shots := 0
	for i in int(2.6 / Fight.DT):
		n.inv = 1.0
		n.step({})
		shots += n.take_events().filter(func(e): return e["k"] == "shoot").size()
	ok(shots == 5 and n.turns == 1, "바늘 부채: 다섯 갈래를 넘겨도 왕의 무게는 한 번으로 센다", [shots, n.turns])
	# 여럿이 덤벼도 한꺼번에 공격을 준비하는 수는 정해져 있다
	var e := DB.encounters["a3_3e"] as EncounterDef
	var m := Fight.new()
	m.setup(fresh().combat_stats(), e, 3, "guard")
	m.hp = 99999
	m.max_hp = 99999
	var top := 0
	for i in 60 * 30:
		m.step({})
		top = maxi(top, m._winding())
	ok(e.units.size() >= 8 and top <= 4, "정예전은 8마리 이상, 동시에 공격을 준비하는 적은 넷까지", [e.units.size(), top])


# 1인칭 패링: 당기는 동안은 못 쳐내고, 두 번 쳐내면 자세가 무너져 다음 공격이 치명 일격이 된다
func _swats(p: RunState) -> void:
	var g := fight(p, [{"e": "executioner", "x": 0.0, "y": 0.0}], true)
	g.pos = Vector2(0, 2.0)
	var u: Fight.Unit = g.units[0]
	var up := {"parry": true, "face": Vector2(0, -1)}
	var hold := {"face": Vector2(0, -1)}
	u.state = "recover"
	u.st = 99.0
	g.step(up)
	var early := g.hurt(5, u, "시험", u.pos, false, true)
	while g.swat < Fight.SWAT_UP:
		g.step(hold)
	var red := g.hurt(5, u, "시험", u.pos, true, true)
	var h := g.hp
	var hit := g.hurt(5, u, "시험", u.pos, false, true)
	ok(early == "hit" and red == "hit" and hit == "parry" and g.hp == h and u.posture == 1, "패링: 팔을 당기는 동안과 방어 불가 공격은 못 쳐내고, 휘두르는 순간에는 피해가 없다", [early, red, hit, u.posture])
	while g.swat >= 0.0 and g.swat < Fight.SWAT_UP + Fight.SWAT_ON + 0.05:
		g.step(hold)
	ok(g.swat > 0.0 and g.hurt(5, u, "시험", u.pos, false, true) == "hit", "패링: 헛친 뒤 팔을 거두는 동안은 맞는다")
	while g.swat >= 0.0:
		g.step(hold)
	g.step(up)
	while g.swat < Fight.SWAT_UP:
		g.step(hold)
	g.hurt(5, u, "시험", u.pos, false, true)
	ok(g.riposte == u and u.state == "open" and u.st > 3.0 and u.posture == 0, "패링 두 번이면 보스의 자세가 무너진다", [u.state, u.st])
	g.crit = 9.0                               # 치명타가 겹치지 않는다
	g.stun_ready = false
	var b := u.hp
	g._strike()
	var big := b - u.hp
	b = u.hp
	g.crit = -9.0
	g._strike()
	ok(g.stats["riposte"] == 1 and big == (b - u.hp) * 3 and g.riposte == null, "무너진 보스에게 넣는 첫 공격만 치명 일격이다", [big, b - u.hp])


# 보스의 공격마다 몸으로 읽는 것(바닥을 흐리게)과 바닥에서 터지는 것(그대로)이 맞게 갈린다
func _boss_cues() -> void:
	var faint := {}
	for q in ["executioner", "widow", "contract", "contract_r", "devil_face"]:
		for a in DB.enemy(q).attacks:
			var te := Fight.Tele.new()
			for st in a.get("steps", [{}]):
				te.atk = a.duplicate()
				te.atk.merge(st, true)
				te.shape = st.get("k", {"line": "line", "arc": "arc"}.get(a["shape"], "circle"))
				if BoardView.by_body(te):
					faint[a["id"]] = true
	var want := ["nail", "hammer", "triple", "late", "chain", "sweep", "leap", "grab"]
	ok(faint.size() == want.size() and want.all(func(x): return faint.has(x)), "보스: 찌르기, 휩쓸기, 내려찍기만 바닥 예고가 흐리다", faint.keys())
