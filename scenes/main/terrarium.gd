class_name Terrarium
extends Control
## 메인 화면 가운데의 곤충 사육장 (배경 그림 + 곤충들이 돌아다니는 공간)

const WANDER_SCENE := preload("res://scenes/insect/wandering_insect.tscn")

signal insect_clicked(index: int)

@export var margin_left_right: float = 300.0   # 좌우 UI 에 가리지 않도록 여백
@export var margin_top: float = 80.0
@export var margin_bottom: float = 180.0
var _decor: Array = []
var _insects: Array = []


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_STOP
	resized.connect(_make_decor)
	gui_input.connect(_on_gui_input)
	_make_decor()


func area_rect() -> Rect2:
	return Rect2(Vector2(margin_left_right, margin_top), size - Vector2(margin_left_right * 2.0, margin_top + margin_bottom))


func spawn_insects() -> void:
	var ids: Array = []
	for ins in GameData.insects:
		ids.append(String(ins["species"]))
	spawn_list(ids, GameData.active_index)


## 곤충 id 목록으로 사육장을 채웁니다 (타이틀 화면 장식에도 사용)
func spawn_list(species_ids: Array, highlight_index: int = -1) -> void:
	for n in _insects:
		n.queue_free()
	_insects.clear()
	var area := area_rect().grow(-30)
	for i in species_ids.size():
		var node := WANDER_SCENE.instantiate()
		add_child(node)
		node.setup(String(species_ids[i]), i, i == highlight_index, area)
		_insects.append(node)


func insect_nodes() -> Array:
	return _insects


func active_node() -> WanderingInsect:
	for n in _insects:
		if n.insect_index == GameData.active_index:
			return n
	return null


func _on_gui_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		for n in _insects:
			if n.hit_test(event.position):
				n.hop()
				insect_clicked.emit(n.insect_index)
				return


func _make_decor() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 7
	_decor.clear()
	var r := area_rect()
	for i in 60:
		_decor.append({
			"type": rng.randi_range(0, 2),
			"pos": Vector2(rng.randf_range(r.position.x, r.end.x), rng.randf_range(r.position.y, r.end.y)),
			"size": rng.randf_range(6, 18),
			"rot": rng.randf() * TAU,
		})
	queue_redraw()


func _draw() -> void:
	# 뒷배경 (연구실 느낌의 어두운 그라데이션)
	draw_rect(Rect2(Vector2.ZERO, size), Color(0.08, 0.16, 0.2))
	for i in 12:
		var y := size.y * i / 12.0
		draw_rect(Rect2(0, y, size.x, size.y / 12.0 + 1), Color(0.1, 0.22, 0.26).lerp(Color(0.05, 0.1, 0.13), i / 12.0))
	# 유리 사육장
	var r := area_rect()
	var glass := r.grow(18)
	draw_rect(glass, Color(0.6, 0.9, 1.0, 0.08))
	draw_rect(glass, Color(0.7, 0.95, 1.0, 0.45), false, 3.0)
	# 흙 바닥
	draw_rect(r, Color(0.42, 0.3, 0.18))
	draw_rect(Rect2(r.position, Vector2(r.size.x, 14)), Color(0.32, 0.22, 0.13))
	for d in _decor:
		var p: Vector2 = d["pos"]
		var sz: float = d["size"]
		match int(d["type"]):
			0:  # 풀
				for k in 4:
					var a: float = float(d["rot"]) + k * 0.5
					draw_line(p, p + Vector2(cos(a), -absf(sin(a)) - 0.5) * sz * 1.4, Color(0.35, 0.6, 0.25), 2.5)
			1:  # 돌
				draw_circle(p, sz * 0.6, Color(0.55, 0.52, 0.48))
				draw_circle(p + Vector2(-2, -2), sz * 0.35, Color(0.65, 0.62, 0.58))
			2:  # 낙엽
				draw_colored_polygon(PackedVector2Array([
					p + Vector2(-sz, 0).rotated(d["rot"]), p + Vector2(0, -sz * 0.4).rotated(d["rot"]),
					p + Vector2(sz, 0).rotated(d["rot"]), p + Vector2(0, sz * 0.4).rotated(d["rot"])]),
					Color(0.6, 0.45, 0.15, 0.8))
	# 유리 반사광
	draw_line(glass.position + Vector2(30, 10), glass.position + Vector2(120, 10), Color(1, 1, 1, 0.35), 3.0)
