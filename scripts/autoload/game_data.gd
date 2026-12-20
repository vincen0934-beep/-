extends Node
## 게임 진행 데이터 + 저장/불러오기 (오토로드: GameData)
## 모든 화면은 여기 값을 읽고, 값이 바뀌면 changed 시그널이 나갑니다.

signal changed
signal evolved(ins: Dictionary, from_id: String, to_id: String)

const SAVE_PATH := "user://save.json"
const MAX_INSECTS := 12
const OFFLINE_MAX_SECONDS := 8 * 60 * 60

var gold: int = 300
var food: int = 5
var nets: int = 3
var stage: int = 1
var insects: Array = []          # 곤충 하나 = Dictionary (new_insect 참고)
var active_index: int = 0        # 대표 곤충 (배틀에 나가는 곤충)
var offline_reward: int = 0      # 접속 안 한 동안 쌓인 골드 (메인 화면에서 팝업)
var element: String = ""         # 고른 속성 (water/earth/flying). "" = 아직 안 고름
var _keep_old_insects: bool = false  # 속성 기능 전에 만든 저장 → 속성 고를 때 곤충 유지

var _next_uid: int = 1
var _income_acc: float = 0.0
var _save_timer: float = 0.0


func _ready() -> void:
	load_game()
	if insects.is_empty():
		add_insect("beetle")


func _process(delta: float) -> void:
	# 방치형 수입: 시간이 지나면 골드가 자동으로 쌓임
	_income_acc += income_per_sec() * delta / maxf(Engine.time_scale, 0.001)
	if _income_acc >= 1.0:
		var g := int(_income_acc)
		_income_acc -= g
		add_gold(g)
	_save_timer += delta
	if _save_timer >= 10.0:
		_save_timer = 0.0
		save_game()


func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_CLOSE_REQUEST or what == NOTIFICATION_APPLICATION_PAUSED:
		save_game()


# ---------------------------------------------------------------- 속성

func has_started() -> bool:
	return element != ""


## 속성을 고르고 그 속성의 알을 받습니다. (알을 눌러서 부화 → 진화)
## (속성 기능 전에 키우던 저장이면 기존 곤충은 그대로 두고 알만 추가)
func choose_element(el: String) -> void:
	element = el
	if _keep_old_insects:
		_keep_old_insects = false
	else:
		insects.clear()  # 새 게임: 자동으로 넣어 둔 기본 곤충은 빼기
	if insects.size() >= MAX_INSECTS:
		insects.pop_back()
	var egg := new_insect(String(EvolutionData.EGGS[el]))
	egg["line"] = el
	egg["stage"] = 0
	insects.append(egg)
	active_index = insects.size() - 1
	changed.emit()
	save_game()


# ---------------------------------------------------------------- 진화
# 진화 갈래/곤충 데이터는 scripts/data/evolution_data.gd
# 곤충의 "line" = 어느 속성의 진화 줄기인지 ("" = 진화 안 하는 곤충), "stage" = 지금 몇 단계인지 (0 = 알)

func is_egg(ins: Dictionary) -> bool:
	return String(ins.get("line", "")) != "" and int(ins.get("stage", 0)) == 0


## 다음 진화 단계 정보 {"level": .., "options": [..]}. 없으면 {}
func next_evolution(ins: Dictionary) -> Dictionary:
	var line := String(ins.get("line", ""))
	if line == "" or not EvolutionData.TREE.has(line):
		return {}
	var tree: Array = EvolutionData.TREE[line]
	var st := int(ins.get("stage", 0))
	if st >= tree.size():
		return {}
	return tree[st]


## 지금 고를 수 있는 진화 후보 (레벨이 모자라면 빈 배열)
func evolution_options(ins: Dictionary) -> Array:
	var nxt := next_evolution(ins)
	if nxt.is_empty() or int(ins.get("level", 1)) < int(nxt["level"]):
		return []
	return nxt["options"]


func can_evolve(ins: Dictionary) -> bool:
	return not evolution_options(ins).is_empty()


func evolve(ins: Dictionary, to_id: String) -> void:
	if not evolution_options(ins).has(to_id):
		return
	var from_id := String(ins["species"])
	ins["species"] = to_id
	ins["stage"] = int(ins.get("stage", 0)) + 1
	evolved.emit(ins, from_id, to_id)
	changed.emit()
	save_game()


# ---------------------------------------------------------------- 곤충

func new_insect(species_id: String, level: int = 1) -> Dictionary:
	var ins := {
		"uid": _next_uid, "species": species_id, "level": level, "exp": 0,
		"atk_lv": 0, "hp_lv": 0, "spd_lv": 0, "line": "", "stage": 0,
	}
	_next_uid += 1
	return ins


## 곤충을 추가합니다. 자리가 꽉 찼으면 false.
func add_insect(species_id: String) -> bool:
	if insects.size() >= MAX_INSECTS:
		return false
	insects.append(new_insect(species_id))
	changed.emit()
	return true


func remove_insect(index: int) -> void:
	if insects.size() <= 1 or index < 0 or index >= insects.size():
		return
	insects.remove_at(index)
	active_index = clampi(active_index, 0, insects.size() - 1)
	if index < active_index:
		active_index -= 1
	changed.emit()


func active_insect() -> Dictionary:
	if insects.is_empty():
		return {}
	active_index = clampi(active_index, 0, insects.size() - 1)
	return insects[active_index]


func set_active(index: int) -> void:
	if index >= 0 and index < insects.size():
		active_index = index
		changed.emit()


func exp_to_next(level: int) -> int:
	return 10 + level * 6


func give_exp(ins: Dictionary, amount: int) -> int:
	## 경험치를 주고, 레벨업한 횟수를 돌려줍니다.
	if is_egg(ins):  # 알은 경험치를 못 받음
		return 0
	var ups := 0
	ins["exp"] = int(ins["exp"]) + amount
	while int(ins["exp"]) >= exp_to_next(int(ins["level"])):
		ins["exp"] = int(ins["exp"]) - exp_to_next(int(ins["level"]))
		ins["level"] = int(ins["level"]) + 1
		ups += 1
	changed.emit()
	return ups


func feed(ins: Dictionary) -> int:
	## 먹이 1개 = 경험치 6. 먹이가 없으면 -1.
	if is_egg(ins):  # 알은 먹이를 못 먹음 (먹이도 안 줄어듦)
		return -2
	if food <= 0:
		return -1
	food -= 1
	return give_exp(ins, 6)


## 곤충의 최종 능력치 (종류 기본값 + 레벨 + 강화)
func get_stats(ins: Dictionary) -> Dictionary:
	var sp: Dictionary = InsectDB.get_species(String(ins.get("species", "beetle")))
	var lv := int(ins.get("level", 1))
	var hp_lv := int(ins.get("hp_lv", 0))
	var atk_lv := int(ins.get("atk_lv", 0))
	var spd_lv := int(ins.get("spd_lv", 0))
	var evo := 1.0 + 0.2 * maxi(0, int(ins.get("stage", 0)) - 1)  # 진화 단계 보너스
	var stats := {
		"hp": float(sp["hp"]) * (1.0 + 0.12 * (lv - 1)) * (1.0 + 0.15 * hp_lv) * evo,
		"atk": float(sp["atk"]) * (1.0 + 0.10 * (lv - 1)) * (1.0 + 0.15 * atk_lv) * evo,
		"speed": float(sp["speed"]) * (1.0 + 0.05 * spd_lv),
		"atk_interval": float(sp["atk_interval"]) / (1.0 + 0.06 * spd_lv),
		"range": float(sp["range"]),
	}
	stats["power"] = int(stats["hp"] * 0.4 + stats["atk"] / stats["atk_interval"] * 4.0 + stats["speed"] * 0.2)
	return stats


## 강화 비용 (key = "atk_lv" / "hp_lv" / "spd_lv")
func upgrade_cost(ins: Dictionary, key: String) -> int:
	return int(60.0 * pow(1.45, int(ins.get(key, 0))))


func try_upgrade(ins: Dictionary, key: String) -> bool:
	var cost := upgrade_cost(ins, key)
	if not spend_gold(cost):
		return false
	ins[key] = int(ins.get(key, 0)) + 1
	changed.emit()
	return true


func release_value(ins: Dictionary) -> int:
	var sp: Dictionary = InsectDB.get_species(String(ins["species"]))
	return 40 + int(ins["level"]) * 15 + int(sp["rarity"]) * 200


# ---------------------------------------------------------------- 배틀

## 스테이지에 맞는 적 곤충을 만듭니다.
func make_enemy(for_stage: int) -> Dictionary:
	var sp_id := InsectDB.random_species_id(minf(for_stage * 0.05, 1.5))
	var e := new_insect(sp_id, maxi(1, for_stage + randi_range(-1, 1)))
	_next_uid -= 1  # 적은 내 곤충이 아니므로 uid 를 쓰지 않음
	var up := int(for_stage / 3.0)
	e["atk_lv"] = up
	e["hp_lv"] = up
	e["spd_lv"] = int(up / 2.0)
	return e


func battle_reward(for_stage: int, won: bool) -> int:
	return (60 + for_stage * 35) if won else (10 + for_stage * 5)


# ---------------------------------------------------------------- 재화

func income_per_sec() -> float:
	var lv := int(active_insect().get("level", 1))
	return 1.0 + (stage - 1) * 0.6 + lv * 0.2


func add_gold(amount: int) -> void:
	gold += amount
	changed.emit()


func spend_gold(amount: int) -> bool:
	if gold < amount:
		return false
	gold -= amount
	changed.emit()
	return true


# ---------------------------------------------------------------- 저장

func save_game() -> void:
	var data := {
		"gold": gold, "food": food, "nets": nets, "stage": stage,
		"insects": insects, "active_index": active_index, "next_uid": _next_uid, "element": element,
		"time": Time.get_unix_time_from_system(),
	}
	var f := FileAccess.open(SAVE_PATH, FileAccess.WRITE)
	if f:
		f.store_string(JSON.stringify(data))


func load_game() -> void:
	if not FileAccess.file_exists(SAVE_PATH):
		return
	var f := FileAccess.open(SAVE_PATH, FileAccess.READ)
	if f == null:
		return
	var parsed: Variant = JSON.parse_string(f.get_as_text())
	if typeof(parsed) != TYPE_DICTIONARY:
		return
	var d: Dictionary = parsed
	gold = int(d.get("gold", gold))
	food = int(d.get("food", food))
	nets = int(d.get("nets", nets))
	stage = int(d.get("stage", stage))
	active_index = int(d.get("active_index", 0))
	_next_uid = int(d.get("next_uid", 1))
	element = String(d.get("element", ""))
	insects.clear()
	for raw in d.get("insects", []):
		if typeof(raw) != TYPE_DICTIONARY:
			continue
		insects.append({
			"uid": int(raw.get("uid", 0)), "species": String(raw.get("species", "beetle")),
			"level": int(raw.get("level", 1)), "exp": int(raw.get("exp", 0)),
			"atk_lv": int(raw.get("atk_lv", 0)), "hp_lv": int(raw.get("hp_lv", 0)),
			"spd_lv": int(raw.get("spd_lv", 0)),
			"line": String(raw.get("line", "")), "stage": int(raw.get("stage", 0)),
		})
	_keep_old_insects = element == "" and not insects.is_empty()
	# 오프라인 보상 (최대 8시간, 절반 효율)
	var elapsed := Time.get_unix_time_from_system() - float(d.get("time", Time.get_unix_time_from_system()))
	elapsed = clampf(elapsed, 0.0, OFFLINE_MAX_SECONDS)
	if elapsed > 60.0:
		offline_reward = int(income_per_sec() * elapsed * 0.5)
		gold += offline_reward


func reset_save() -> void:
	DirAccess.remove_absolute(ProjectSettings.globalize_path(SAVE_PATH))
	gold = 300; food = 5; nets = 3; stage = 1
	insects.clear(); active_index = 0; _next_uid = 1
	element = ""; offline_reward = 0; _keep_old_insects = false
	add_insect("beetle")
