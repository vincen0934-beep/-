extends Control
## 강화: 내 곤충 목록에서 골라서 능력치 강화 / 먹이 주기 / 대표 설정 / 방생

const UPGRADES := [
	{"key": "atk_lv", "name": "공격력 강화"},
	{"key": "hp_lv", "name": "체력 강화"},
	{"key": "spd_lv", "name": "속도 강화"},
]

@onready var insect_list: ItemList = %InsectList
@onready var preview_view: InsectView = %PreviewView
@onready var preview_area: Control = %PreviewArea
@onready var title_label: Label = %TitleLabel
@onready var stats_label: Label = %StatsLabel
@onready var upgrade_box: VBoxContainer = %UpgradeBox
@onready var message_label: Label = %MessageLabel

var selected: int = 0


func _ready() -> void:
	%BackButton.pressed.connect(Router.go.bind("main"))
	%FeedButton.pressed.connect(_feed)
	%EvolveButton.pressed.connect(_evolve)
	%ActiveButton.pressed.connect(_make_active)
	%ReleaseButton.pressed.connect(_release)
	insect_list.item_selected.connect(_on_select)
	for up in UPGRADES:
		var btn := Button.new()
		btn.pressed.connect(_upgrade.bind(up["key"]))
		upgrade_box.add_child(btn)
	selected = GameData.active_index
	GameData.changed.connect(_refresh)
	_refresh()


func _process(delta: float) -> void:
	preview_view.position = preview_area.size / 2.0
	preview_view.rotation += delta * 0.6
	preview_view.walk(delta, 0.6)


func _current() -> Dictionary:
	selected = clampi(selected, 0, GameData.insects.size() - 1)
	return GameData.insects[selected]


func _refresh() -> void:
	insect_list.clear()
	for i in GameData.insects.size():
		var item: Dictionary = GameData.insects[i]
		var item_sp: Dictionary = InsectDB.get_species(String(item["species"]))
		var star := "★ " if i == GameData.active_index else ""
		insect_list.add_item("%s%s  Lv.%d" % [star, item_sp["name"], int(item["level"])])
		insect_list.set_item_custom_fg_color(i, InsectDB.RARITY_COLORS[int(item_sp["rarity"])])
	var ins := _current()
	insect_list.select(selected)
	var sp: Dictionary = InsectDB.get_species(String(ins["species"]))
	var st := GameData.get_stats(ins)
	preview_view.species_id = String(ins["species"])
	preview_view.body_scale = 3.0
	title_label.text = "%s  [%s · %s]  Lv.%d" % [sp["name"], InsectDB.RARITY_NAMES[int(sp["rarity"])], InsectDB.element_name(String(sp.get("element", "earth"))), int(ins["level"])]
	stats_label.text = "전투력 %d\n체력 %d   공격력 %.1f   속도 %d\n경험치 %d / %d" % [
		int(st["power"]), int(st["hp"]), float(st["atk"]), int(st["speed"]),
		int(ins["exp"]), GameData.exp_to_next(int(ins["level"]))]
	for i in UPGRADES.size():
		var key: String = UPGRADES[i]["key"]
		var btn: Button = upgrade_box.get_child(i)
		var cost := GameData.upgrade_cost(ins, key)
		btn.text = "%s  +%d  (골드 %d)" % [UPGRADES[i]["name"], int(ins[key]), cost]
		btn.disabled = GameData.gold < cost
	%FeedButton.text = "먹이 주기 (남은 먹이 %d)" % GameData.food
	%ActiveButton.disabled = selected == GameData.active_index
	var nxt := GameData.next_evolution(ins)
	%EvolveButton.disabled = not GameData.can_evolve(ins)
	if GameData.is_egg(ins):
		%EvolveButton.text = "부화시키기"
	elif nxt.is_empty():
		%EvolveButton.text = "진화 (더 이상 없음)"
	else:
		%EvolveButton.text = "진화하기 (Lv.%d 부터)" % int(nxt["level"])
	%ReleaseButton.disabled = GameData.insects.size() <= 1
	%ReleaseButton.text = "방생하기 (골드 +%d)" % GameData.release_value(ins)


func _on_select(index: int) -> void:
	selected = index
	_refresh()


func _upgrade(key: String) -> void:
	if GameData.try_upgrade(_current(), key):
		message_label.text = "강화 성공!"
	else:
		message_label.text = "골드가 부족해요."


func _feed() -> void:
	var ups := GameData.feed(_current())
	if ups == -2:
		message_label.text = "알은 먹이를 못 먹어요. 부화시켜 주세요!"
	elif ups < 0:
		message_label.text = "먹이가 없어요."
	elif ups > 0:
		message_label.text = "레벨 업!"
	else:
		message_label.text = "냠냠! 경험치 +6"


func _evolve() -> void:
	var popup := EvolutionPopup.open_for(self, _current())
	popup.evolved.connect(func(_id: String): message_label.text = "진화 성공!")


func _make_active() -> void:
	GameData.set_active(selected)
	message_label.text = "대표 곤충으로 정했어요. 배틀에 이 곤충이 나가요."


func _release() -> void:
	var ins := _current()
	var value := GameData.release_value(ins)
	GameData.remove_insect(selected)
	GameData.add_gold(value)
	message_label.text = "자연으로 돌려보냈어요. 골드 +%d" % value
	GameData.save_game()
