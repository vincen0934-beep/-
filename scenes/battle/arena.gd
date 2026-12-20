class_name Arena
extends Node2D
## 팔각형 케이지 경기장 (탑뷰). 위치는 이 노드의 position 이 경기장 중앙입니다.

@export var radius: float = 260.0          # 중앙에서 꼭짓점까지 거리
@export var floor_color := Color(0.9, 0.9, 0.88)
@export var left_post_color := Color(0.85, 0.15, 0.15)   # 내 쪽 기둥 (빨강)
@export var right_post_color := Color(0.15, 0.35, 0.9)   # 상대 쪽 기둥 (파랑)

var _tiles: Array = []


func _ready() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 3
	for i in 90:
		_tiles.append({"pos": Vector2(rng.randf_range(-700, 700), rng.randf_range(-420, 420)), "s": rng.randf_range(6, 16)})


## 유닛이 경기장 밖으로 못 나가게 쓰는 안쪽 반지름
func inner_radius() -> float:
	return radius * cos(PI / 8.0) - 40.0


func vertex(i: int, r: float) -> Vector2:
	var a := PI / 8.0 + TAU * i / 8.0
	return Vector2(cos(a), sin(a)) * r


func octagon(r: float) -> PackedVector2Array:
	var pts := PackedVector2Array()
	for i in 8:
		pts.append(vertex(i, r))
	return pts


func _draw() -> void:
	# 바깥 바닥 (돌 타일 + 이끼)
	draw_rect(Rect2(-800, -450, 1600, 900), Color(0.62, 0.56, 0.45))
	var tile := 64.0
	for x in range(-12, 13):
		draw_line(Vector2(x * tile, -450), Vector2(x * tile, 450), Color(0.5, 0.45, 0.36), 2.0)
	for y in range(-7, 8):
		draw_line(Vector2(-800, y * tile), Vector2(800, y * tile), Color(0.5, 0.45, 0.36), 2.0)
	for t in _tiles:
		draw_circle(t["pos"], t["s"], Color(0.4, 0.55, 0.3, 0.45))

	# 받침대 (검은 테두리)
	draw_colored_polygon(octagon(radius + 34.0), Color(0.08, 0.08, 0.09))
	# 링 바닥
	draw_colored_polygon(octagon(radius), floor_color)
	# 바닥 가운데 문양 (육각형 + 원)
	var hexa := PackedVector2Array()
	for i in 7:
		var a := TAU * i / 6.0
		hexa.append(Vector2(cos(a), sin(a)) * radius * 0.55)
	draw_polyline(hexa, Color(0.75, 0.75, 0.72), 4.0)
	draw_arc(Vector2.ZERO, radius * 0.22, 0, TAU, 48, Color(0.75, 0.75, 0.72), 4.0)
	draw_line(Vector2(-radius * 0.55, 0), Vector2(-radius * 0.22, 0), Color(0.75, 0.75, 0.72), 4.0)
	draw_line(Vector2(radius * 0.22, 0), Vector2(radius * 0.55, 0), Color(0.75, 0.75, 0.72), 4.0)

	# 철망 (테두리 띠 + 격자)
	var outer := octagon(radius + 16.0)
	var inner := octagon(radius)
	for i in 8:
		var a0 := inner[i]
		var a1 := inner[(i + 1) % 8]
		var b0 := outer[i]
		var b1 := outer[(i + 1) % 8]
		draw_colored_polygon(PackedVector2Array([a0, a1, b1, b0]), Color(0.15, 0.15, 0.17, 0.55))
		for k in 14:
			var t := k / 14.0
			var t2 := (k + 1) / 14.0
			draw_line(a0.lerp(a1, t), b0.lerp(b1, t2), Color(0.6, 0.6, 0.62, 0.6), 1.0)
			draw_line(a0.lerp(a1, t2), b0.lerp(b1, t), Color(0.6, 0.6, 0.62, 0.6), 1.0)
	var closed := outer.duplicate()
	closed.append(outer[0])
	draw_polyline(closed, Color(0.05, 0.05, 0.05), 4.0)

	# 기둥 8개 (왼쪽 2개 빨강, 오른쪽 2개 파랑)
	for i in 8:
		var p := vertex(i, radius + 8.0)
		var c := Color(0.1, 0.1, 0.1)
		if i == 3 or i == 4:
			c = left_post_color
		elif i == 0 or i == 7:
			c = right_post_color
		draw_circle(p, 15.0, Color(0.02, 0.02, 0.02))
		draw_circle(p, 11.0, c)
