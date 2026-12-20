extends HBoxContainer
## 화면 위쪽의 재화 표시줄 (골드 / 먹이 / 포획망). 여러 화면에서 같이 씁니다.

@onready var gold_label: Label = %GoldLabel
@onready var food_label: Label = %FoodLabel
@onready var net_label: Label = %NetLabel


func _ready() -> void:
	GameData.changed.connect(_refresh)
	_refresh()


func _refresh() -> void:
	gold_label.text = "골드 %s" % _fmt(GameData.gold)
	food_label.text = "먹이 %d" % GameData.food
	net_label.text = "포획망 %d" % GameData.nets


static func _fmt(n: int) -> String:
	var s := str(n)
	var out := ""
	var count := 0
	for i in range(s.length() - 1, -1, -1):
		out = s[i] + out
		count += 1
		if count % 3 == 0 and i > 0:
			out = "," + out
	return out
