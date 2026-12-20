extends Control
## 메인 화면: 가운데 사육장에서 곤충이 돌아다니고, 메뉴 버튼으로 각 화면에 들어갑니다.

const LINES := [
	"오늘도 사육장은 평화로워요.",
	"먹이를 주면 레벨이 올라요!",
	"배틀에서 이기면 골드를 많이 받아요.",
	"곤충 잡기에서 희귀한 곤충을 찾아보세요.",
	"강화로 대표 곤충을 더 강하게 만들 수 있어요.",
	"가만히 있어도 골드가 조금씩 쌓여요.",
]

@onready var terrarium: Terrarium = %Terrarium
@onready var stage_label: Label = %StageLabel
@onready var income_label: Label = %IncomeLabel
@onready var name_label: Label = %NameLabel
@onready var rarity_label: Label = %RarityLabel
@onready var level_label: Label = %LevelLabel
@onready var exp_bar: ProgressBar = %ExpBar
@onready var stats_label: Label = %StatsLabel
@onready var dialog_label: Label = %DialogLabel

var _line_timer := 0.0


func _ready() -> void:
	%FeedButton.pressed.connect(_on_feed)
	%CatchButton.pressed.connect(Router.go.bind("catch"))
	%ShopButton.pressed.connect(Router.go.bind("shop"))
	%UpgradeButton.pressed.connect(Router.go.bind("upgrade"))
	%BattleButton.pressed.connect(_on_battle)  # [진화] 알은 배틀에 못 나가게 막음
	terrarium.insect_clicked.connect(_on_insect_clicked)
	GameData.changed.connect(_refresh)
	GameData.evolved.connect(_on_evolved)  # [진화]
	# 레이아웃이 잡힌 뒤에 곤충 배치
	await get_tree().process_frame
	_respawn()
	_refresh()
	if GameData.offline_reward > 0:
		_say("자리를 비운 동안 골드 %d 을(를) 모았어요!" % GameData.offline_reward)
		GameData.offline_reward = 0


func _process(delta: float) -> void:
	_line_timer += delta
	if _line_timer > 7.0:
		_line_timer = 0.0
		dialog_label.text = LINES.pick_random()


func _refresh() -> void:
	var ins := GameData.active_insect()
	if ins.is_empty():
		return
	var sp: Dictionary = InsectDB.get_species(String(ins["species"]))
	var st := GameData.get_stats(ins)
	var rarity := int(sp["rarity"])
	name_label.text = sp["name"]
	rarity_label.text = "%s · %s 속성" % [InsectDB.RARITY_NAMES[rarity], InsectDB.element_name(InsectDB.element_of(String(ins["species"])))]
	rarity_label.modulate = InsectDB.RARITY_COLORS[rarity]
	level_label.text = "Lv. %d   (전투력 %d)" % [int(ins["level"]), int(st["power"])]
	exp_bar.max_value = GameData.exp_to_next(int(ins["level"]))
	exp_bar.value = int(ins["exp"])
	stats_label.text = "체력 %d\n공격력 %.1f\n속도 %d" % [int(st["hp"]), float(st["atk"]), int(st["speed"])]
	stage_label.text = "곤충 사육장 · Stage %d" % GameData.stage
	income_label.text = "  +%.1f 골드/초" % GameData.income_per_sec()
	%BattleButton.text = "배틀\nStage %d" % GameData.stage
	%FeedButton.text = "먹이 주기 (%d개)" % GameData.food
	# [진화] 알은 먹이를 못 먹음 + 진화 안내 문구 + 곤충 머리 위 알림
	%FeedButton.disabled = GameData.is_egg(ins)
	var nxt := GameData.next_evolution(ins)
	if GameData.is_egg(ins):
		$InfoPanel/VBox/HintLabel.text = "알을 눌러서 부화시켜 보세요!"
	elif GameData.can_evolve(ins):
		$InfoPanel/VBox/HintLabel.text = "진화할 수 있어요! 곤충을 눌러 보세요"
	elif not nxt.is_empty():
		$InfoPanel/VBox/HintLabel.text = "다음 진화: Lv.%d" % int(nxt["level"])
	else:
		$InfoPanel/VBox/HintLabel.text = "곤충을 누르면 대표 곤충이 바뀌어요"
	_update_alerts()


func _on_feed() -> void:
	var ups := GameData.feed(GameData.active_insect())
	var node := terrarium.active_node()
	if ups == -2:  # [진화] 알
		_say("알은 먹이를 못 먹어요. 알을 눌러서 부화시켜요!")
		return
	if ups < 0:
		_say("먹이가 없어요. 상점에서 사 오세요!")
		return
	if node:
		node.hop()
		FloatingText.spawn(terrarium, node.position + Vector2(0, -40), "+경험치", Color(0.6, 1, 0.6), 20)
		if ups > 0:
			FloatingText.spawn(terrarium, node.position + Vector2(0, -70), "레벨 업!", Color(1, 0.85, 0.3), 30)
	if ups > 0:
		_say("레벨이 올랐어요! 더 강해졌어요.")


func _on_insect_clicked(index: int) -> void:
	if index != GameData.active_index:
		GameData.set_active(index)
		_respawn()
		_say("%s 을(를) 대표 곤충으로 정했어요." % InsectDB.display_name(String(GameData.active_insect()["species"])))
	# [진화] 부화/진화할 수 있으면 선택 창 열기
	var ins: Dictionary = GameData.insects[index]
	if GameData.can_evolve(ins):
		EvolutionPopup.open_for(self, ins)


# ---------------------------------------------------------------- [진화] 관련

func _respawn() -> void:
	terrarium.spawn_insects()
	_update_alerts()


## 곤충 머리 위 알림 ("눌러서 부화!" / "진화 가능!")
func _update_alerts() -> void:
	for n in terrarium.insect_nodes():
		if not is_instance_valid(n) or n.is_queued_for_deletion():
			continue
		var i: int = n.insect_index
		if i < 0 or i >= GameData.insects.size():
			continue
		var ins: Dictionary = GameData.insects[i]
		if GameData.is_egg(ins):
			n.set_alert("눌러서 부화!")
		elif GameData.can_evolve(ins):
			n.set_alert("진화 가능!")
		else:
			n.set_alert("")


func _on_battle() -> void:
	if GameData.is_egg(GameData.active_insect()):
		_say("알은 배틀에 나갈 수 없어요. 먼저 알을 눌러 부화시켜요!")
		return
	Router.go("battle")


func _on_evolved(_ins: Dictionary, from_id: String, to_id: String) -> void:
	_respawn()
	var node := terrarium.active_node()
	if node:
		FloatingText.spawn(terrarium, node.position + Vector2(0, -60), "진화!", Color(1, 0.85, 0.3), 36)
	var to_name := InsectDB.display_name(to_id)
	if String(InsectDB.get_species(from_id).get("shape", "")) == "egg":
		_say("알에서 %s 이(가) 태어났어요!" % to_name)
	else:
		_say("%s 이(가) %s (으)로 진화했어요!" % [InsectDB.display_name(from_id), to_name])


func _say(text: String) -> void:
	dialog_label.text = text
	_line_timer = 0.0
