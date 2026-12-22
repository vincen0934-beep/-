class_name RunState
extends RefCounted
## 한 판의 모든 것: 체력, 장비, 가호, 조각, 씨앗, 진행도, 진열대와 보상 후보. 화면을 모른다.
## 보상, 구매, 선택은 모두 여기 함수로만 일어나고, 단계(phase)가 맞지 않으면 아무 일도 하지 않는다 (중복 클릭 방지).

const EQUIP := 8
const STORE := 4
const BASE := {"max_hp": 40, "atk": 6, "interval": 1.0, "armor": 1, "crit": 0.05, "speed": 3.2, "dodge_cd": 1.5}
const ACTS := 3
const HEAL_PRICE := 5
const REROLL_PRICE := 3
const SKIP_SHARDS := 4
const PACT_SHARDS := 10                   # 눈을 내주면 받는 영혼 조각
const TACTICS := {"charge": "돌격", "guard": "수비", "hunt": "사냥"}
## 나올 확률의 무게. 전설은 한 판에 볼까 말까 하다
const WEIGHT := {"일반": 1.0, "희귀": 0.55, "저주": 0.4, "영웅": 0.25, "전설": 0.02}
const KING := "king_weight"
## 장비, 시너지, 숨은 조합이 mods 로 더하는 특별한 수치 (모두 0 에서 시작해 더해진다. 쓰는 곳은 scripts/combat/fight.gd)
const EXTRA := {
	"bleed_hit": 0, "bleed_need": 0, "burst": 0.0, "burst_heal": 0, "burst_splash": 0.0,       # 출혈: 타격당, 일찍 터짐, 터지는 피해, 회복, 번짐
	"poison_hit": 0.0, "poison_dmg": 0, "poison_amp": 0.0,                                      # 독: 타격당 초, 피해, 받는 피해 증가
	"burn_hit": 0, "burn_max": 0, "burn_dmg": 0, "burn_boom": 0, "burn_atk": 0, "burn_weak": 0.0,   # 화상
	"chill_hit": 0, "chill_need": 0, "freeze_time": 0.0, "shatter": 0.0,                        # 냉기와 빙결
	"bolt_dmg": 0, "bolt_jump": 0, "bolt_fast": 0, "bolt_stun": 0.0, "bolt_chill": 0,           # 벼락
	"crit_mul": 0.0, "exec_kill": 0.0, "first_dmg": 0.0, "open_dmg": 0.0, "open_crit": 0.0,     # 마무리와 빈틈 (exec_kill 은 큰 쪽 하나)
	"ward": 0, "block_wave": 0, "echo_fast": 0, "start_fast": 0.0,                              # 보호막, 방패 파동, 태엽
	"regen": 0, "heal_add": 0, "heal_kill": 0, "revive": 0,                                     # 회복
	"soul": 0, "soul_start": 0, "low_dmg": 0.0, "low_fast": 0.0,
	"cleave": 0.0, "cleave_fx": 0, "whirl": 0.0, "whirl_fast": 0,                               # 칼바람: 함께 베기, 효과 번짐, 휩쓸기, 빨라짐
	"poison_cloud": 0, "soul_boom": 0.0, "ice_burst": 0, "heal_wave": 0}                                # 묘지, 저주
## 숨은 조합: 두 장비를 모두 갖고 있으면 (장비 칸이든 보관함이든) 켜진다. 게임 어디에도 힌트를 적지 않는다.
## 켜지는 순간 처음 이름이 드러난다. mods 는 위의 수치, fx 는 효과를 통째로 바꾼다.
const SETS := [
	{"id": "hooked_saw", "name": "갈고리 톱니", "items": ["saw_dagger", "rusty_hook"], "desc": "타격마다 출혈이 1 더 쌓인다.", "mods": {"bleed_hit": 1}},
	{"id": "blood_rite", "name": "피의 의식", "items": ["blood_thread", "blood_chalice"], "desc": "출혈이 터질 때마다 체력 3을 회복한다.", "mods": {"burst_heal": 3}},
	{"id": "plague", "name": "검은 죽음", "items": ["viper_fang", "rot_censer"], "desc": "독 피해가 1 늘어난다.", "mods": {"poison_dmg": 1}},
	{"id": "broken_mirror", "name": "깨진 거울", "items": ["crow_feather", "glass_heart"], "desc": "치명타율이 10%p 늘어난다.", "mods": {"crit": 0.10}},
	{"id": "behead", "name": "참수", "items": ["hangman_hood", "hunter_eye"], "desc": "체력 35% 이하인 일반 적에게 치명타가 터지면 그대로 목이 떨어진다.", "mods": {"exec_kill": 0.35}},
	{"id": "bell_ringer", "name": "종지기", "items": ["sauce_shield", "cracked_bell"], "desc": "방어 2회마다 성종이 울려 주변 적에게 피해 16을 준다.", "fx": {"bell": {"every": 2, "dmg": 16, "rad": 5.0}}},
	{"id": "penitent", "name": "고행자", "items": ["thorn_rim", "rosary"], "desc": "정확히 막을 때마다 체력 3을 회복한다.", "fx": {"penitent": {"heal": 3}}},
	{"id": "hanged_shade", "name": "목매단 그림자", "items": ["gallows_rope", "shade_cloak"], "desc": "회피에 성공하면 공격한 적에게 피해 16을 준다. 재사용 0.5초.", "fx": {"noose": {"dmg": 16, "cd": 0.5}}},
	{"id": "pickpocket", "name": "소매치기", "items": ["shadow_knife", "old_boots"], "desc": "구르고 나서 1초 안에 치는 첫 공격의 공격력이 12 늘어난다.", "fx": {"backstab": {"dmg": 12, "time": 1.0}}},
	{"id": "blood_crown", "name": "피의 왕관", "items": ["hungry_crown", "martyr_spike"], "desc": "적을 쓰러뜨릴 때마다 체력 4를 회복한다.", "mods": {"heal_kill": 4}},
	{"id": "clock_coffin", "name": "태엽 관", "items": ["coffin_nail", "clock_heart"], "desc": "한 번 더 치는 타격이 2회 빨라지고, 같은 적을 연속으로 타격할 때 공격력이 8까지 쌓인다.", "mods": {"echo_fast": 2}, "fx": {"combo": {"max": 8}}},
	{"id": "vigil", "name": "밤샘", "items": ["grave_lantern", "old_blood"], "desc": "전투를 시작할 때 체력 10을, 적을 쓰러뜨릴 때 2를 회복한다.", "mods": {"heal_kill": 2}, "fx": {"sip": {"heal": 10}}},
	{"id": "ash_wax", "name": "잿빛 밀랍", "items": ["ash_armor", "cold_wax"], "desc": "전투 시작 후 16초 동안 방어력이 3 늘어난다.", "fx": {"wax": {"time": 16.0, "armor": 3}}},
	{"id": "steam", "name": "김 서린 눈물", "items": ["frozen_tear", "ember_coal"], "desc": "얼어붙은 적에게 주는 직접 피해가 50% 늘어난다.", "mods": {"shatter": 0.5}},
	{"id": "sky_debt", "name": "하늘의 빚", "items": ["lightning_rod", "storm_bottle"], "desc": "벼락 피해가 4 늘어난다.", "mods": {"bolt_dmg": 4}},
	{"id": "witch_hunt", "name": "마녀 사냥", "items": ["tar_flask", "torch"], "desc": "타격마다 화상이 1 더 쌓이고, 화상 피해가 1 늘어난다.", "mods": {"burn_hit": 1, "burn_dmg": 1}},
	{"id": "silent_convict", "name": "말 없는 죄수", "items": ["iron_mask", "liar_tongue"], "desc": "방어력이 2 늘어난다.", "mods": {"armor": 2}},
	{"id": "both_sides", "name": "양쪽에 건 내기", "items": ["devil_coin", "saint_finger"], "desc": "직접 공격 피해가 15%, 치명타율이 8%p 늘어난다.", "mods": {"dmg": 0.15, "crit": 0.08}},
	{"id": "lost_beat", "name": "멈춘 박자", "items": ["broken_watch", "metronome"], "desc": "공격 간격이 10% 짧아진다.", "mods": {"interval": -0.10}},
	{"id": "far_side", "name": "잔의 뒷면", "items": ["skull_cup", "holy_water"], "desc": "전투 중 모든 회복이 1 늘어난다.", "mods": {"heal_add": 1}},
	{"id": "rat_feast", "name": "쥐들의 만찬", "items": ["rat_tail", "moldy_bread"], "desc": "최대 체력이 8 늘어난다.", "mods": {"max_hp": 8}},
	{"id": "winter_thunder", "name": "겨울 천둥", "items": ["snow_globe", "thunder_drum"], "desc": "벼락에 맞은 적에게 냉기 2가 쌓인다.", "mods": {"bolt_chill": 2}},
	{"id": "cold_funeral", "name": "식은 장례", "items": ["mourning_veil", "lead_heart"], "desc": "전투마다 피해를 8까지 대신 받는 보호막을 두르고 시작한다.", "mods": {"ward": 8}},
]

var name := "잿불"
var seed_value := 0
var rng := RandomNumberGenerator.new()
var hp := 40
var shards := 0
var equip: Array = []                      # 장비 이름 8칸 ("" = 빈칸)
var store: Array = []                      # 보관함 4칸
var boons: Array = []                      # 한 판에 BOON_MAX개까지
var act := 1
var stage := 1                             # 1~4 일반전, 5 보스
var phase := "prep"                        # prep fight loot shop boon pact pact_item boss_prep boss act_end dead ending done
var tactic := "guard"
var elite := false                         # 일반전 3에서 정예를 골랐는가
var loot: Array = []
var pending := ""                          # 골랐지만 넣을 자리가 없는 장비
var boon_offer: Array = []
var shop: Array = []                       # {id, sold}
var healed := false
var rerolls := 0
var pact := false                          # 이 막의 거래를 받아들였는가
var pact_done := false
var last_gain := 0                         # 이번 승리로 얻은 조각
var last_heal := 0
var wins := 0
var seen_items := {}                       # 이번 판에 나온 적 있는 장비 (도감용)
var killed_by := ""
var duos := {}                              # 이번 판에 이미 알린 숨은 조합


func start(s: int, nm := "잿불") -> void:
	seed_value = s
	rng.seed = s
	name = nm
	hp = BASE["max_hp"]
	equip = []
	equip.resize(EQUIP)
	equip.fill("")
	store = []
	store.resize(STORE)
	store.fill("")


# ================================================================ 능력치
func max_hp() -> int:
	return int(combat_stats()["max_hp"])


# hidden = 숨은 조합까지 셈한다 (비교 화면은 숨긴다: 미리 알려 주지 않는다)
func combat_stats(eq := equip, hidden := true) -> Dictionary:
	var s := BASE.duplicate()
	s["dmg"] = 1.0
	s.merge(EXTRA)
	var fx := {}
	var mul := {"speed": 1.0, "interval": 1.0, "dodge_cd": 1.0}
	for id in worn(eq):
		var it := DB.item(id)
		_add_mods(s, mul, it.mods)
		if it.effect != "":
			fx[it.effect] = it.p
	var c := Traits.count(worn(eq))
	for k in c:
		for i in Traits.tier(k, c[k]):
			_add_mods(s, mul, Traits.LIST[k]["tiers"][i]["mods"])
	if hidden:
		for id in sets_on():
			var st := set_def(id)
			_add_mods(s, mul, st.get("mods", {}))
			fx.merge(st.get("fx", {}), true)
	if pact:                                   # 눈을 내준 값: 남은 눈이 더 날카롭다
		s["crit"] += 0.15
	for k in mul:
		s[k] = float(s[k]) * maxf(mul[k], 0.35)
	if boons.has("love"):
		s["max_hp"] += 10
	s["max_hp"] = maxi(1, int(s["max_hp"]))
	s["atk"] = maxi(1, int(s["atk"]))
	s["armor"] = int(s["armor"])
	s["effects"] = fx
	var b := {}
	for k in boons:
		b[k] = true
	s["boons"] = b
	s["hp"] = mini(hp, s["max_hp"])
	return s


func _add_mods(s: Dictionary, mul: Dictionary, mods: Dictionary) -> void:
	for k in mods:
		if mul.has(k):
			mul[k] += mods[k]
		elif k == "exec_kill":
			s[k] = maxf(s[k], mods[k])
		else:
			s[k] += mods[k]


## 실제로 힘을 내는 장비. 왕의 무게를 끼면 그것 하나뿐이다
static func worn(eq: Array) -> Array:
	return [KING] if KING in eq else eq.filter(func(id): return id != "")


func _clamp_hp() -> void:
	hp = mini(hp, max_hp())


# ================================================================ 장비
func in_battle() -> bool:
	return phase in ["fight", "boss", "dead", "ending", "done"]


func owns(id: String) -> bool:
	return equip.has(id) or store.has(id) or pending == id


func free_slot(arr: Array) -> int:
	return arr.find("")


func full() -> bool:
	return free_slot(equip) < 0 and free_slot(store) < 0


# 두 칸을 맞바꾼다. 자리: ["equip" 또는 "store", 번호]
func swap(a: Array, b: Array) -> bool:
	if in_battle():
		return false
	var x: Array = equip if a[0] == "equip" else store
	var y: Array = equip if b[0] == "equip" else store
	var t = x[a[1]]
	x[a[1]] = y[b[1]]
	y[b[1]] = t
	_clamp_hp()
	return true


# 장착 <-> 보관. 빈칸이 없으면 false
func toggle(from: Array) -> bool:
	if in_battle():
		return false
	var other := "store" if from[0] == "equip" else "equip"
	var i := free_slot(store if other == "store" else equip)
	if i < 0:
		return false
	return swap(from, [other, i])


func sell_price(id: String) -> int:
	return DB.item(id).price / 2


func sell(at: Array) -> bool:
	if in_battle():
		return false
	var arr: Array = equip if at[0] == "equip" else store
	if arr[at[1]] == "":
		return false
	shards += sell_price(arr[at[1]])
	arr[at[1]] = ""
	_clamp_hp()
	return true


# 새 장비를 넣는다. 자리가 없으면 pending 에 들고 있는다
func gain(id: String) -> bool:
	if owns(id):
		return false
	seen_items[id] = true
	if id == KING:                             # 끼는 순간 다른 장비가 멎으므로 보관함에 먼저 넣는다
		var k := free_slot(store)
		var e := free_slot(equip)
		if k < 0 and e >= 0:                   # 보관함이 찼으면 하나를 장비 칸으로 옮겨 자리를 낸다
			k = 0
			equip[e] = store[0]
		if k >= 0:
			store[k] = id
			_clamp_hp()
			return true
	var i := free_slot(equip)
	if i >= 0:
		equip[i] = id
		_clamp_hp()
		return true
	i = free_slot(store)
	if i >= 0:
		store[i] = id
		return true
	pending = id
	return true


# 들고 있는 장비를 이 칸의 것과 바꾼다 (밀려난 장비는 판다)
func pending_swap(at: Array) -> bool:
	if pending == "":
		return false
	var arr: Array = equip if at[0] == "equip" else store
	if arr[at[1]] != "":
		shards += sell_price(arr[at[1]])
	arr[at[1]] = pending
	pending = ""
	_clamp_hp()
	_after_pending()
	return true


func pending_sell() -> bool:
	if pending == "":
		return false
	shards += sell_price(pending)
	pending = ""
	_after_pending()
	return true


# 취소: 고르기 전으로 돌아간다. 이미 산 물건은 물린다
var pending_from := {}


func pending_cancel() -> bool:
	if pending == "":
		return false
	var id := pending
	pending = ""
	match pending_from.get("k", ""):
		"shop":
			shards += int(pending_from["cost"])
			shop[int(pending_from["i"])]["sold"] = false
	pending_from = {}
	return true


func _after_pending() -> void:
	var k: String = pending_from.get("k", "")
	pending_from = {}
	if k == "loot":
		_leave_loot()
	elif k == "pact":
		_leave_pact()


# ================================================================ 흐름
func enc_id() -> String:
	if stage >= 5:
		return "a%d_boss" % act
	return "a%d_%d%s" % [act, stage, "e" if stage == 3 and elite else ""]


func encounter() -> EncounterDef:
	return DB.encounters[enc_id()]


func fight_seed() -> int:
	return hash("%d/%d/%d/%s" % [seed_value, act, stage, elite])


func choose_elite(e: bool) -> void:
	if phase == "prep" and stage == 3:
		elite = e


func begin_fight() -> bool:
	if phase == "prep":
		phase = "fight"
		return true
	if phase == "boss_prep":
		phase = "boss"
		hp = maxi(hp, ceili(max_hp() * 0.6))       # 보스 앞에서는 적어도 60%
		return true
	return false


# 전투가 끝났다. 한 전투에 한 번만 먹힌다. spent = 전투 중에 쓴 조각 (튕기기)
func finish_fight(won: bool, hp_left: int, killer := "", spent := 0) -> bool:
	if not phase in ["fight", "boss"]:
		return false
	shards = maxi(0, shards - spent)
	hp = clampi(hp_left, 0, max_hp())
	if not won or hp <= 0:
		hp = 0
		phase = "dead"
		killed_by = killer
		return true
	wins += 1
	if phase == "boss":
		if act >= ACTS:
			phase = "ending"
			return true
		hp = max_hp()
		last_gain = 15
		shards += last_gain
		if boons.size() < BOON_MAX:
			_offer_boons()
			phase = "boon"
		else:
			_after_boon()
		return true
	last_heal = ceili(max_hp() * 0.15) + (5 if boons.has("mercy") else 0)
	last_heal = mini(last_heal, max_hp() - hp)
	hp += last_heal
	last_gain = rng.randi_range(6, 9) + (3 if boons.has("greed") else 0) + (6 if elite and stage == 3 else 0)
	shards += last_gain
	loot = _draw(3, elite and stage == 3)
	phase = "loot"
	return true


# 갖고 있지 않은 장비를 서로 다르게 n 개. rare = 희귀 이상 하나 보장
func _draw(n: int, rare := false, only := "") -> Array:
	var pool := []
	for id in DB.items:
		if not owns(id) and (only == "" or DB.item(id).rarity == only):
			pool.append(id)
	var out := []
	if rare:
		out.append_array(_pick(pool.filter(func(x): return DB.item(x).rarity in ["희귀", "저주", "영웅"])))
	while out.size() < n:
		var got := _pick(pool.filter(func(x): return not out.has(x)))
		if got.is_empty():
			break
		out.append_array(got)
	for x in out:
		seen_items[x] = true
	return out


func _pick(rest: Array) -> Array:             # 등급의 무게에 따라 하나 (없으면 빈 목록)
	var total := 0.0
	for x in rest:
		total += WEIGHT[DB.item(x).rarity]
	var k := rng.randf() * total
	for x in rest:
		k -= WEIGHT[DB.item(x).rarity]
		if k <= 0.0:
			return [x]
	return rest.slice(-1)


func take_loot(i: int) -> bool:
	if phase != "loot" or pending != "" or i < 0 or i >= loot.size():
		return false
	pending_from = {"k": "loot"}
	if not gain(loot[i]):
		return false
	if pending == "":
		_after_pending()
	return true


func skip_loot() -> bool:
	if phase != "loot" or pending != "":
		return false
	shards += SKIP_SHARDS
	_leave_loot()
	return true


func _leave_loot() -> void:
	loot = []
	match stage:
		2:
			if boons.size() < BOON_MAX:
				_offer_boons()
				phase = "boon"
			else:
				_after_boon()
		4:
			_open_shop()
		_:
			_next_stage()


func _offer_boons() -> void:
	var pool := DB.boons.keys().filter(func(b): return not boons.has(b))
	boon_offer = []
	while boon_offer.size() < 3 and not pool.is_empty():
		var k := rng.randi() % pool.size()
		boon_offer.append(pool[k])
		pool.remove_at(k)


func take_boon(i: int) -> bool:
	if phase != "boon" or i < 0 or i >= boon_offer.size() or boons.size() >= BOON_MAX:
		return false
	var b: String = boon_offer[i]
	boons.append(b)
	boon_offer = []
	if b == "love":
		hp = mini(hp + 10, max_hp())
	_after_boon()
	return true


func _after_boon() -> void:
	if stage >= 5:                             # 보스를 이긴 뒤: 다음 막
		act += 1
		stage = 1
		elite = false
		pact = false
		pact_done = false
		hp = max_hp()
		phase = "prep"
	else:
		_open_shop()


func _open_shop() -> void:
	healed = false
	rerolls = 0
	_stock()
	phase = "shop"


func _stock() -> void:
	shop = []
	for id in _draw(4):
		shop.append({"id": id, "sold": false})


func buy(i: int) -> bool:
	if phase != "shop" or pending != "" or i < 0 or i >= shop.size() or shop[i]["sold"]:
		return false
	var it := DB.item(shop[i]["id"])
	if shards < it.price or owns(it.id):
		return false
	shards -= it.price
	shop[i]["sold"] = true
	pending_from = {"k": "shop", "i": i, "cost": it.price}
	gain(it.id)
	if pending == "":
		pending_from = {}
	return true


func buy_heal() -> bool:
	if phase != "shop" or healed or shards < HEAL_PRICE or hp >= max_hp() or pending != "":
		return false
	shards -= HEAL_PRICE
	healed = true
	hp = mini(hp + 12, max_hp())
	return true


func reroll() -> bool:
	if phase != "shop" or rerolls >= 2 or shards < REROLL_PRICE or pending != "":
		return false
	shards -= REROLL_PRICE
	rerolls += 1
	_stock()
	return true


func leave_shop() -> bool:
	if phase != "shop" or pending != "":
		return false
	shop = []
	_next_stage()
	return true


func _next_stage() -> void:
	stage += 1
	if stage == 3 and not pact_done:
		phase = "pact"
	elif stage >= 5:
		phase = "boss_prep"
	else:
		phase = "prep"


# ---------------------------------------------------------------- 악마의 거래
func answer_pact(yes: bool) -> bool:
	if phase != "pact":
		return false
	pact_done = true
	if not yes:
		phase = "prep"
		return true
	pact = true
	shards += PACT_SHARDS
	loot = _draw(3, false, "희귀")
	if loot.is_empty():
		loot = _draw(3)
	phase = "pact_item"
	if loot.is_empty():
		phase = "prep"
	return true


func take_pact(i: int) -> bool:
	if phase != "pact_item" or pending != "" or i < 0 or i >= loot.size():
		return false
	pending_from = {"k": "pact"}
	if not gain(loot[i]):
		return false
	if pending == "":
		_after_pending()
	return true


func _leave_pact() -> void:
	loot = []
	phase = "prep"


# ================================================================ 저장
const BOON_MAX := 3                         # 한 판에 고를 수 있는 가호. 탁자 앞의 초도 이만큼 서 있다
const KEYS := ["name", "seed_value", "hp", "shards", "equip", "store", "boons", "act", "stage", "phase", "tactic", "elite", "loot", "pending",
	"pending_from", "boon_offer", "shop", "healed", "rerolls", "pact", "pact_done", "last_gain", "last_heal", "wins", "seen_items", "killed_by", "duos"]


func to_dict() -> Dictionary:
	var d := {"v": 1, "rng_seed": str(rng.seed), "rng_state": str(rng.state)}
	for k in KEYS:
		d[k] = get(k)
	# 전투 도중에는 전투 직전 상태로 저장한다
	if phase == "fight":
		d["phase"] = "prep"
	elif phase == "boss":
		d["phase"] = "boss_prep"
	return d


func from_dict(d: Dictionary) -> void:
	for k in KEYS:
		if d.has(k):
			var v = d[k]
			if get(k) is int:
				v = int(v)
			set(k, v)
	for s in shop:
		s["sold"] = bool(s["sold"])
	for k in ["i", "cost"]:
		if pending_from.has(k):
			pending_from[k] = int(pending_from[k])
	rng.seed = d["rng_seed"].to_int()
	rng.state = d["rng_state"].to_int()


# ================================================================ 비교 (장비를 바꾸면 무엇이 달라지는가)
func compare(eq_after: Array) -> Array:
	var a := combat_stats(equip, false)
	var b := combat_stats(eq_after, false)
	var out := []
	for p in [["max_hp", "최대 체력", "%d"], ["atk", "공격력", "%d"], ["armor", "방어력", "%d"], ["interval", "공격 간격", "%.2f초"], ["dodge_cd", "회피 대기", "%.2f초"]]:
		if not is_equal_approx(float(a[p[0]]), float(b[p[0]])):
			out.append([p[1], p[2] % a[p[0]], p[2] % b[p[0]], (float(b[p[0]]) > float(a[p[0]])) != (p[0] in ["interval", "dodge_cd"])])
	for p in [["crit", "치명타율"], ["dmg", "피해 배율"], ["speed", "이동 속도"]]:
		if not is_equal_approx(a[p[0]], b[p[0]]):
			var k := 100.0 if p[0] != "speed" else 100.0 / BASE["speed"]
			out.append([p[1], "%d%%" % roundi(a[p[0]] * k), "%d%%" % roundi(b[p[0]] * k), b[p[0]] > a[p[0]]])
	return out


# ================================================================ 숨은 조합
## 두 장비를 모두 갖고 있으면 켜진다 (장비 칸, 보관함 모두)
func sets_on() -> Array:
	if KING in equip:
		return []
	return SETS.filter(func(st): return st["items"].all(func(i): return i in equip or i in store)).map(func(st): return st["id"])


static func set_def(id: String) -> Dictionary:
	for st in SETS:
		if st["id"] == id:
			return st
	return {}

