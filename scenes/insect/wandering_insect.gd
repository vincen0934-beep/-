class_name WanderingInsect
extends Node2D
## 메인 화면에서 자유롭게 돌아다니는 곤충.
## bounds 안에서 목표 지점을 정하고 걸어가고, 가끔 멈춰서 쉽니다.

signal clicked(insect_node)

@export var move_speed: float = 45.0
var bounds: Rect2 = Rect2(0, 0, 800, 400)
var insect_index: int = 0

var _target: Vector2
var _rest_timer: float = 0.0
var _hop_tween: Tween
var _is_egg: bool = false   # 알은 제자리에서 흔들리기만 함
var _alert: Label

@onready var view: InsectView = $View
@onready var name_label: Label = $NameLabel


func setup(species_id: String, index: int, is_active: bool, area: Rect2) -> void:
	insect_index = index
	bounds = area
	view.species_id = species_id
	view.body_scale = 1.6 if is_active else 1.1
	move_speed = 55.0 if is_active else 40.0
	_is_egg = String(InsectDB.get_species(species_id).get("shape", "")) == "egg"
	if _is_egg:
		move_speed = 0.0
	name_label.text = ("★ " if is_active else "") + InsectDB.display_name(species_id)
	name_label.modulate = Color(1, 0.9, 0.5) if is_active else Color(1, 1, 1, 0.8)
	position = Vector2(randf_range(area.position.x, area.end.x), randf_range(area.position.y, area.end.y))
	view.rotation = randf() * TAU
	_pick_target()


func _process(delta: float) -> void:
	if _is_egg:
		view.walk(delta, 0.5)
		return
	if _rest_timer > 0.0:
		_rest_timer -= delta
		return
	var to := _target - position
	if to.length() < 6.0:
		_rest_timer = randf_range(0.5, 2.5)
		_pick_target()
		return
	view.rotation = lerp_angle(view.rotation, to.angle(), 4.0 * delta)
	var forward := Vector2.RIGHT.rotated(view.rotation)
	position += forward * move_speed * delta
	position = position.clamp(bounds.position, bounds.end)
	view.walk(delta, move_speed / 50.0)


func _pick_target() -> void:
	_target = Vector2(randf_range(bounds.position.x, bounds.end.x), randf_range(bounds.position.y, bounds.end.y))


func hit_test(point: Vector2) -> bool:
	return position.distance_to(point) < 30.0 * view.body_scale


## 클릭하면 폴짝 뛰는 반응
func hop() -> void:
	if _hop_tween and _hop_tween.is_running():
		return
	_hop_tween = create_tween()
	_hop_tween.tween_property(view, "scale", Vector2(1.25, 1.25), 0.1)
	_hop_tween.tween_property(view, "scale", Vector2.ONE, 0.15)
	_rest_timer = 0.6


## 머리 위에 "눌러서 부화!" / "진화 가능!" 같은 알림을 띄웁니다. "" 이면 숨김.
func set_alert(text: String) -> void:
	if _alert == null:
		_alert = Label.new()
		_alert.name = "AlertLabel"
		_alert.size = Vector2(160, 30)
		_alert.position = Vector2(-80, -40 - 30 * view.body_scale)
		_alert.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		_alert.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_alert.add_theme_font_size_override("font_size", 18)
		_alert.add_theme_color_override("font_color", Color(1, 0.9, 0.2))
		_alert.add_theme_color_override("font_outline_color", Color.BLACK)
		_alert.add_theme_constant_override("outline_size", 6)
		add_child(_alert)
		var y := _alert.position.y
		var tw := _alert.create_tween().set_loops()
		tw.tween_property(_alert, "position:y", y - 6, 0.5).set_trans(Tween.TRANS_SINE)
		tw.tween_property(_alert, "position:y", y, 0.5).set_trans(Tween.TRANS_SINE)
	_alert.text = text
	_alert.visible = text != ""