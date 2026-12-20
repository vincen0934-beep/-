extends Control
## 배틀 화면: 팔각형 케이지 안에서 내 대표 곤충 vs 상대 곤충 자동 전투.

const UNIT_SCENE := preload("res://scenes/battle/battle_unit.tscn")

@onready var arena: Arena = %Arena
@onready var units: Node2D = %Units
@onready var effects: Node2D = %Effects
@onready var countdown_label: Label = %CountdownLabel
@onready var result_panel: PanelContainer = %ResultPanel

var player: BattleUnit
var enemy: BattleUnit
var _speed: int = 1
var _finished: bool = false
var _won: bool = false


func _ready() -> void:
	if GameData.is_egg(GameData.active_insect()):  # 알은 배틀에 못 나감 → 메인으로
		Router.go.call_deferred("main")
		return
	%BackButton.pressed.connect(Router.go.bind("main"))
	%SpeedButton.pressed.connect(_toggle_speed)
	%HomeButton.pressed.connect(Router.go.bind("main"))
	%AgainButton.pressed.connect(Router.go.bind("battle"))
	%StageLabel.text = "배틀 · Stage %d" % GameData.stage

	player = _spawn(GameData.active_insect(), 0, Vector2(-170, 0))
	enemy = _spawn(GameData.make_enemy(GameData.stage), 1, Vector2(170, 0))
	player.target = enemy
	enemy.target = player
	%PlayerName.text = player.display_name
	%EnemyName.text = enemy.display_name
	%PlayerName.modulate = InsectDB.element_color(player.element).lerp(Color.WHITE, 0.3)
	%EnemyName.modulate = InsectDB.element_color(enemy.element).lerp(Color.WHITE, 0.3)
	_update_hp()
	_countdown()


func _spawn(ins: Dictionary, team: int, pos: Vector2) -> BattleUnit:
	var u: BattleUnit = UNIT_SCENE.instantiate()
	units.add_child(u)
	u.setup(ins, team)
	u.position = pos
	u.arena_radius = arena.inner_radius()
	u.hit.connect(_on_hit)
	u.died.connect(_on_died)
	return u


func _countdown() -> void:
	for t in ["3", "2", "1", "싸워라!"]:
		countdown_label.text = t
		countdown_label.scale = Vector2(1.4, 1.4)
		countdown_label.pivot_offset = countdown_label.size / 2
		var tw := create_tween()
		tw.tween_property(countdown_label, "scale", Vector2.ONE, 0.3)
		await get_tree().create_timer(0.6).timeout
	countdown_label.visible = false
	player.fighting = true
	enemy.fighting = true


func _on_hit(unit: BattleUnit, amount: float, crit: bool, effective: float) -> void:
	var col := Color(1, 0.9, 0.3) if crit else Color.WHITE
	var txt := ("치명타! %d" if crit else "%d") % int(amount)
	FloatingText.spawn(effects, unit.position + Vector2(0, -60), txt, col, 30 if crit else 24)
	if effective > 1.0:
		FloatingText.spawn(effects, unit.position + Vector2(0, -95), "효과가 굉장해!", Color(1, 0.5, 0.3), 18)
	elif effective < 1.0:
		FloatingText.spawn(effects, unit.position + Vector2(0, -95), "효과가 별로...", Color(0.7, 0.7, 0.8), 16)
	_update_hp()


func _update_hp() -> void:
	%PlayerHp.max_value = player.max_hp
	%PlayerHp.value = player.hp
	%EnemyHp.max_value = enemy.max_hp
	%EnemyHp.value = enemy.hp


func _on_died(unit: BattleUnit) -> void:
	if _finished:
		return
	_finished = true
	_won = unit == enemy
	player.fighting = false
	enemy.fighting = false
	await get_tree().create_timer(1.0).timeout
	_show_result()


func _show_result() -> void:
	Engine.time_scale = 1.0
	var reward := GameData.battle_reward(GameData.stage, _won)
	GameData.add_gold(reward)
	var ins := GameData.active_insect()
	var ups := GameData.give_exp(ins, (8 + GameData.stage * 2) if _won else 3)
	if _won:
		GameData.stage += 1
		%ResultLabel.text = "승리!"
		%ResultLabel.modulate = Color(1, 0.85, 0.3)
		%AgainButton.text = "다음 스테이지"
	else:
		%ResultLabel.text = "패배..."
		%ResultLabel.modulate = Color(0.7, 0.7, 0.9)
		%AgainButton.text = "다시 도전"
	%RewardLabel.text = "골드 +%d" % reward + ("\n레벨 업!" if ups > 0 else "")
	GameData.save_game()
	result_panel.visible = true


func _toggle_speed() -> void:
	_speed = 2 if _speed == 1 else (3 if _speed == 2 else 1)
	Engine.time_scale = float(_speed)
	%SpeedButton.text = "속도 x%d" % _speed


func _exit_tree() -> void:
	Engine.time_scale = 1.0
