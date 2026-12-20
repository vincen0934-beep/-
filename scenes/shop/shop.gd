extends Control
## 상점: ITEMS 에 항목을 추가하면 자동으로 버튼이 생깁니다.
## give 에 쓸 수 있는 키: food, nets, exp(대표 곤충 경험치), egg(랜덤 곤충, 값 = 희귀 보너스)

const ITEMS := [
	{"name": "먹이 꾸러미", "desc": "먹이 5개", "price": 100, "give": {"food": 5}},
	{"name": "큰 먹이 상자", "desc": "먹이 30개", "price": 500, "give": {"food": 30}},
	{"name": "포획망", "desc": "곤충 잡기 1회", "price": 150, "give": {"nets": 1}},
	{"name": "포획망 묶음", "desc": "곤충 잡기 5회", "price": 650, "give": {"nets": 5}},
	{"name": "황금 수액", "desc": "대표 곤충 경험치 +60", "price": 400, "give": {"exp": 60}},
	{"name": "신비한 알", "desc": "랜덤 곤충 1마리 (희귀 확률 UP)", "price": 1200, "give": {"egg": 2.0}},
]

@onready var item_box: VBoxContainer = %ItemBox
@onready var message_label: Label = %MessageLabel


func _ready() -> void:
	%BackButton.pressed.connect(Router.go.bind("main"))
	for item in ITEMS:
		item_box.add_child(_make_row(item))
	GameData.changed.connect(_refresh)
	_refresh()


func _make_row(item: Dictionary) -> Control:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 16)
	var name_label := Label.new()
	name_label.text = item["name"]
	name_label.custom_minimum_size = Vector2(200, 0)
	name_label.add_theme_font_size_override("font_size", 24)
	var desc := Label.new()
	desc.text = item["desc"]
	desc.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	desc.modulate = Color(1, 1, 1, 0.75)
	var btn := Button.new()
	btn.text = "골드 %d" % int(item["price"])
	btn.custom_minimum_size = Vector2(160, 0)
	btn.set_meta("price", int(item["price"]))
	btn.pressed.connect(_buy.bind(item))
	row.add_child(name_label)
	row.add_child(desc)
	row.add_child(btn)
	return row


func _refresh() -> void:
	for row in item_box.get_children():
		var btn: Button = row.get_child(2)
		btn.disabled = GameData.gold < int(btn.get_meta("price"))


func _buy(item: Dictionary) -> void:
	if not GameData.spend_gold(int(item["price"])):
		message_label.text = "골드가 부족해요."
		return
	var give: Dictionary = item["give"]
	var msg := "%s 구매 완료!" % item["name"]
	if give.has("food"):
		GameData.food += int(give["food"])
	if give.has("nets"):
		GameData.nets += int(give["nets"])
	if give.has("exp"):
		if GameData.give_exp(GameData.active_insect(), int(give["exp"])) > 0:
			msg += " 레벨 업!"
	if give.has("egg"):
		var id := InsectDB.random_species_id(float(give["egg"]))
		if GameData.add_insect(id):
			msg = "알에서 %s 이(가) 태어났어요!" % InsectDB.display_name(id)
		else:
			GameData.add_gold(int(item["price"]))
			msg = "곤충 자리가 꽉 찼어요. 골드를 돌려드렸어요."
	GameData.changed.emit()
	GameData.save_game()
	message_label.text = msg
