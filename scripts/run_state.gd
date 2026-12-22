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
## 함께 끼면 서로 받쳐 주는 장비 두 개. 둘 다 장비 칸에 있으면 켜진다 (보관함은 안 된다)
const SETS := [
	{"id": "hooked_saw", "name": "갈고리 톱니", "items": ["saw_dagger", "rusty_hook"], "desc": "톱니 단검의 출혈이 적중 2회마다 걸린다."},
	{"id": "blood_rite", "name": "피의 의식", "items": ["blood_thread", "blood_chalice"], "desc": "피 묻은 실의 회복이 4로 늘고 재사용이 1초가 된다."},
	{"id": "plague", "name": "역병", "items": ["viper_fang", "rot_censer"], "desc": "독이 1초마다 2씩 들어간다."},
	{"id": "broken_mirror", "name": "깨진 거울", "items": ["crow_feather", "glass_heart"], "desc": "치명타율이 10%p 더 늘어난다."},
	{"id": "behead", "name": "참수", "items": ["hangman_hood", "hunter_eye"], "desc": "체력 35% 이하인 일반 적에게 치명타가 터지면 그대로 목이 떨어진다."},
	{"id": "bell_ringer", "name": "종지기", "items": ["sauce_shield", "cracked_bell"], "desc": "성종이 방어 2회마다 울리고 피해가 16이 된다."},
	{"id": "penitent", "name": "고행자", "items": ["thorn_rim", "rosary"], "desc": "정확히 막을 때마다 체력 3을 회복한다 (묵주의 재사용과 따로)."},
	{"id": "hanged_shade", "name": "목매단 그림자", "items": ["gallows_rope", "shade_cloak"], "desc": "교수대 밧줄의 피해가 16, 재사용이 0.5초가 된다."},
	{"id": "pickpocket", "name": "소매치기", "items": ["shadow_knife", "old_boots"], "desc": "그림자 단도의 추가 피해가 12가 된다."},
	{"id": "blood_crown", "name": "피의 왕관", "items": ["hungry_crown", "martyr_spike"], "desc": "적을 쓰러뜨릴 때마다 체력 4를 회복한다."},
	{"id": "clock_coffin", "name": "태엽 관", "items": ["coffin_nail", "clock_heart"], "desc": "태엽 심장이 3타마다 울리고, 장의사의 못이 8까지 쌓인다."},
	{"id": "vigil", "name": "밤샘", "items": ["grave_lantern", "old_blood"], "desc": "등불의 회복이 3, 묵은 피의 회복이 10이 된다."},
	{"id": "ash_wax", "name": "잿빛 밀랍", "items": ["ash_armor", "cold_wax"], "desc": "식은 촛농의 방어가 16초 동안 간다."},
]

var name := "잿불"
var seed_value := 0
var rng := RandomNumberGenerator.new()
var hp := 40
var shards := 0
var equip: Array = []                      # 장비 이름 8칸 ("" = 빈칸)
var store: Array = []                      # 보관함 4칸
var boons: Array = []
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


func combat_stats(eq := equip) -> Dictionary:
	var s := BASE.duplicate()
	s["dmg"] = 1.0
	var fx := {}
	var mul := {"speed": 1.0, "interval": 1.0, "dodge_cd": 1.0}
	for id in eq:
		if id == "":
			continue
		var it := DB.item(id)
		for k in it.mods:
			if mul.has(k):
				mul[k] += it.mods[k]
			else:
				s[k] += it.mods[k]
		if it.effect != "":
			fx[it.effect] = it.p
	var on := sets_on(eq)
	if not on.is_empty():                      # 조합은 원래 수치를 바꾸므로 복사본을 고친다
		for k in fx:
			fx[k] = fx[k].duplicate()
	for id in on:
		match id:
			"hooked_saw": fx["bleed"]["every"] = 2
			"blood_rite": fx["leech"]["heal"] = 4; fx["leech"]["cd"] = 1.0
			"plague": fx["plague"] = {"dmg": 2, "every": 1.0}
			"broken_mirror": s["crit"] += 0.10
			"behead": fx["behead"] = {"at": 0.35}
			"bell_ringer": fx["bell"]["every"] = 2; fx["bell"]["dmg"] = 16
			"penitent": fx["penitent"] = {"heal": 3}
			"hanged_shade": fx["noose"]["dmg"] = 16; fx["noose"]["cd"] = 0.5
			"pickpocket": fx["backstab"]["dmg"] = 12
			"blood_crown": fx["feast"] = {"heal": 4}
			"clock_coffin": fx["echo"]["every"] = 3; fx["combo"]["max"] = 8
			"vigil": fx["lantern"]["heal"] = 3; fx["sip"]["heal"] = 10
			"ash_wax": fx["wax"]["time"] = 16.0
	if pact:                                   # 눈을 내준 값: 남은 눈이 더 날카롭다
		s["crit"] += 0.15
	for k in mul:
		s[k] = float(s[k]) * mul[k]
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


# 전투가 끝났다. 한 전투에 한 번만 먹힌다
func finish_fight(won: bool, hp_left: int, killer := "") -> bool:
	if not phase in ["fight", "boss"]:
		return false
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
		_offer_boons()
		phase = "boon"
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
		var r := pool.filter(func(x): return DB.item(x).rarity != "일반")
		if not r.is_empty():
			out.append(r[rng.randi() % r.size()])
	while out.size() < n:
		var rest := pool.filter(func(x): return not out.has(x))
		if rest.is_empty():
			break
		var total := 0.0
		for x in rest:
			total += {"일반": 1.0, "희귀": 0.55, "저주": 0.4}[DB.item(x).rarity]
		var k := rng.randf() * total
		var pick: String = rest[-1]
		for x in rest:
			k -= {"일반": 1.0, "희귀": 0.55, "저주": 0.4}[DB.item(x).rarity]
			if k <= 0.0:
				pick = x
				break
		out.append(pick)
	for x in out:
		seen_items[x] = true
	return out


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
			_offer_boons()
			phase = "boon"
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
	if phase != "boon" or i < 0 or i >= boon_offer.size():
		return false
	var b: String = boon_offer[i]
	boons.append(b)
	boon_offer = []
	if b == "love":
		hp = mini(hp + 10, max_hp())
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
	return true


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
const KEYS := ["name", "seed_value", "hp", "shards", "equip", "store", "boons", "act", "stage", "phase", "tactic", "elite", "loot", "pending",
	"pending_from", "boon_offer", "shop", "healed", "rerolls", "pact", "pact_done", "last_gain", "last_heal", "wins", "seen_items", "killed_by"]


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
	var a := combat_stats()
	var b := combat_stats(eq_after)
	var out := []
	for p in [["max_hp", "최대 체력", "%d"], ["atk", "공격력", "%d"], ["armor", "방어력", "%d"], ["interval", "공격 간격", "%.2f초"], ["dodge_cd", "회피 대기", "%.2f초"]]:
		if not is_equal_approx(float(a[p[0]]), float(b[p[0]])):
			out.append([p[1], p[2] % a[p[0]], p[2] % b[p[0]], (float(b[p[0]]) > float(a[p[0]])) != (p[0] in ["interval", "dodge_cd"])])
	for p in [["crit", "치명타율"], ["dmg", "피해 배율"], ["speed", "이동 속도"]]:
		if not is_equal_approx(a[p[0]], b[p[0]]):
			var k := 100.0 if p[0] != "speed" else 100.0 / BASE["speed"]
			out.append([p[1], "%d%%" % roundi(a[p[0]] * k), "%d%%" % roundi(b[p[0]] * k), b[p[0]] > a[p[0]]])
	return out


# ================================================================ 조합
func sets_on(eq := equip) -> Array:
	var out := []
	for st in SETS:
		if st["items"].all(func(i): return i in eq):
			out.append(st["id"])
	return out


static func set_def(id: String) -> Dictionary:
	for st in SETS:
		if st["id"] == id:
			return st
	return {}


static func sets_with(item_id: String) -> Array:
	return SETS.filter(func(st): return item_id in st["items"])
