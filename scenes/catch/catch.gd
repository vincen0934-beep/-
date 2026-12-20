extends Control
## 곤충 잡기: 포획망 1개를 쓰면 제한 시간 동안 풀밭에 곤충이 나타납니다. 눌러서 잡으세요!

const BUG_SCENE := preload("res://scenes/catch/catch_bug.tscn")
const DURATION := 20.0
const CATCH_CHANCE := [0.95, 0.65, 0.4]   # 일반 / 희귀 / 전설

@onready var field: Control = %Field
@onready var time_label: Label = %TimeLabel
@onready var info_label: Label = %InfoLabel
@onready var start_button: Button = %StartButton
@onready var result_panel: PanelContainer = %ResultPanel

var _playing: bool = false
var _time_left: float = 0.0
var _spawn_timer: float = 0.0
var _caught: Array = []


func _ready() -> void:
	%BackButton.pressed.connect(Router.go.bind("main"))
	%ResultOkButton.pressed.connect(_close_result)
	start_button.pressed.connect(_start)
	field.gui_input.connect(_on_field_input)
	GameData.changed.connect(_refresh)
	_refresh()


func _close_result() -> void:
	result_panel.visible = false
	_refresh()


func _refresh() -> void:
	start_button.visible = not _playing
	start_button.disabled = GameData.nets <= 0
	start_button.text = "탐험 시작 (포획망 1개)" if GameData.nets > 0 else "포획망이 없어요 (상점에서 구매)"
	if not _playing:
		time_label.text = "남은 시간 -"
		info_label.text = "곤충 %d / %d 마리" % [GameData.insects.size(), GameData.MAX_INSECTS]


func _start() -> void:
	if GameData.nets <= 0:
		return
	GameData.nets -= 1
	_caught.clear()
	_playing = true
	_time_left = DURATION
	_spawn_timer = 0.3
	GameData.changed.emit()
	info_label.text = "곤충을 눌러서 잡으세요!"


func _process(delta: float) -> void:
	if not _playing:
		return
	_time_left -= delta
	time_label.text = "남은 시간 %.1f초" % maxf(_time_left, 0.0)
	_spawn_timer -= delta
	if _spawn_timer <= 0.0:
		_spawn_timer = randf_range(0.6, 1.2)
		_spawn_bug()
	if _time_left <= 0.0:
		_finish()


func _spawn_bug() -> void:
	var bug: CatchBug = BUG_SCENE.instantiate()
	field.add_child(bug)
	bug.position = Vector2(randf_range(80, field.size.x - 80), randf_range(120, field.size.y - 120))
	bug.setup(InsectDB.random_species_id())


func _on_field_input(event: InputEvent) -> void:
	if not _playing:
		return
	if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		var pos: Vector2 = event.position
		for child in field.get_children():
			if child is CatchBug and child.hit_test(pos):
				_try_catch(child)
				return
		FloatingText.spawn(field, pos, "헛손질!", Color(1, 1, 1, 0.7), 18)


func _try_catch(bug: CatchBug) -> void:
	if randf() < CATCH_CHANCE[bug.rarity]:
		bug.play_caught()
		_caught.append(bug.species_id)
		var col: Color = InsectDB.RARITY_COLORS[bug.rarity]
		FloatingText.spawn(field, bug.position, "%s 잡았다!" % InsectDB.display_name(bug.species_id), col, 24)
		info_label.text = "잡은 곤충 %d 마리" % _caught.size()
	else:
		FloatingText.spawn(field, bug.position, "놓쳤다!", Color(1, 0.5, 0.5), 22)
		bug.life = minf(bug.life, 0.3)


func _finish() -> void:
	_playing = false
	for child in field.get_children():
		if child is CatchBug:
			child.queue_free()
	var lines := PackedStringArray()
	var bonus_gold := 0
	for id in _caught:
		if GameData.add_insect(id):
			lines.append("· " + InsectDB.display_name(id))
		else:
			var g := 100 + int(InsectDB.get_species(id)["rarity"]) * 300
			bonus_gold += g
			lines.append("· %s (자리가 없어 골드 %d 로 바꿈)" % [InsectDB.display_name(id), g])
	if bonus_gold > 0:
		GameData.add_gold(bonus_gold)
	%ResultTitle.text = "탐험 끝! %d 마리 잡음" % _caught.size()
	%ResultList.text = "\n".join(lines) if lines.size() > 0 else "이번엔 한 마리도 못 잡았어요..."
	result_panel.visible = true
	GameData.save_game()
	_refresh()
