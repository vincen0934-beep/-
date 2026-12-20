class_name BattleUnit
extends Node2D
## 배틀에 나오는 곤충 한 마리. 상대에게 다가가서 사거리 안이면 자동으로 공격합니다.

signal died(unit: BattleUnit)
signal hit(unit: BattleUnit, amount: float, crit: bool, effective: float)

var team: int = 0                  # 0 = 나, 1 = 상대
var display_name: String = ""
var element: String = "earth"
var max_hp: float = 100.0
var hp: float = 100.0
var atk: float = 10.0
var move_speed: float = 60.0
var atk_range: float = 45.0
var atk_interval: float = 1.0
var crit_chance: float = 0.12

var target: BattleUnit
var arena_radius: float = 200.0    # 경기장 중앙(0,0) 기준
var fighting: bool = false
var dead: bool = false

var _cooldown: float = 0.6
var _busy: bool = false
var _strafe_dir: float = 1.0
var _strafe_timer: float = 0.0

@onready var view: InsectView = $View


func setup(ins: Dictionary, team_id: int) -> void:
	var st := GameData.get_stats(ins)
	team = team_id
	view.species_id = String(ins["species"])
	view.body_scale = 1.5
	element = InsectDB.element_of(view.species_id)
	display_name = "%s Lv.%d [%s]" % [InsectDB.display_name(view.species_id), int(ins["level"]), InsectDB.element_name(element)]
	max_hp = st["hp"]
	hp = max_hp
	atk = st["atk"]
	move_speed = st["speed"]
	atk_range = st["range"] + 20.0
	atk_interval = st["atk_interval"]
	view.rotation = 0.0 if team == 0 else PI


func _process(delta: float) -> void:
	queue_redraw()
	if dead or not fighting or target == null or target.dead:
		return
	var to := target.position - position
	var dist := to.length()
	view.rotation = lerp_angle(view.rotation, to.angle(), 10.0 * delta)
	if _busy:
		return
	if dist > atk_range:
		position += to.normalized() * move_speed * delta
		view.walk(delta, move_speed / 60.0)
	else:
		# 사거리 안: 옆으로 빙빙 돌면서 틈을 노림
		_strafe_timer -= delta
		if _strafe_timer <= 0.0:
			_strafe_dir = -1.0 if randf() < 0.5 else 1.0
			_strafe_timer = randf_range(0.6, 1.5)
		position += to.normalized().orthogonal() * _strafe_dir * move_speed * 0.4 * delta
		if dist < atk_range * 0.6:
			position -= to.normalized() * move_speed * 0.5 * delta
		view.walk(delta, 0.5)
	_cooldown -= delta
	if _cooldown <= 0.0 and dist <= atk_range + 8.0:
		_attack()
	# 경기장 안에 머물기
	if position.length() > arena_radius:
		position = position.normalized() * arena_radius


func _attack() -> void:
	_busy = true
	_cooldown = atk_interval * randf_range(0.9, 1.1)
	var dir := (target.position - position).normalized()
	var start := position
	var tw := create_tween()
	tw.tween_property(self, "position", start + dir * 22.0, 0.08).set_ease(Tween.EASE_OUT)
	tw.tween_callback(_deal_damage)
	tw.tween_property(self, "position", start, 0.16)
	tw.tween_callback(func(): _busy = false)


func _deal_damage() -> void:
	if target == null or target.dead:
		return
	var crit := randf() < crit_chance
	var mult := InsectDB.element_multiplier(element, target.element)
	var dmg := atk * randf_range(0.85, 1.15) * (1.8 if crit else 1.0) * mult
	target.take_damage(dmg, crit, (target.position - position).normalized(), mult)


func take_damage(amount: float, crit: bool, from_dir: Vector2, effective: float = 1.0) -> void:
	if dead:
		return
	hp = maxf(0.0, hp - amount)
	hit.emit(self, amount, crit, effective)
	# 맞으면 빨갛게 번쩍 + 살짝 밀림
	view.modulate = Color(2.0, 0.6, 0.6)
	var tw := create_tween()
	tw.tween_property(view, "modulate", Color.WHITE, 0.2)
	position += from_dir * (14.0 if crit else 7.0)
	if hp <= 0.0:
		_die()


func _die() -> void:
	dead = true
	fighting = false
	var tw := create_tween().set_parallel(true)
	tw.tween_property(view, "rotation", view.rotation + PI * 1.5, 0.6)
	tw.tween_property(view, "scale", Vector2(0.6, 0.6), 0.6)
	tw.tween_property(self, "modulate:a", 0.35, 0.6)
	died.emit(self)


func _draw() -> void:
	# 머리 위 체력바
	var w := 70.0
	var y := -52.0
	draw_rect(Rect2(-w / 2 - 2, y - 2, w + 4, 12), Color(0, 0, 0, 0.7))
	var ratio := hp / max_hp if max_hp > 0 else 0.0
	var col := Color(0.3, 0.9, 0.4) if team == 0 else Color(0.95, 0.35, 0.3)
	draw_rect(Rect2(-w / 2, y, w * ratio, 8), col)
