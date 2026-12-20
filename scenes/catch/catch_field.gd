extends Control
## 곤충 잡기 배경 (풀밭)

var _grass: Array = []


func _ready() -> void:
	resized.connect(_build)
	_build()


func _build() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 11
	_grass.clear()
	for i in 220:
		_grass.append(Vector2(rng.randf() * size.x, rng.randf() * size.y))
	queue_redraw()


func _draw() -> void:
	draw_rect(Rect2(Vector2.ZERO, size), Color(0.3, 0.52, 0.22))
	for i in 6:
		draw_circle(Vector2(size.x * (i * 0.19 + 0.05), size.y * (0.3 + 0.4 * (i % 2))), 120.0, Color(0.34, 0.58, 0.25))
	for p in _grass:
		var c := Color(0.22, 0.42, 0.15)
		draw_line(p, p + Vector2(-5, -14), c, 2.0)
		draw_line(p, p + Vector2(0, -18), c, 2.0)
		draw_line(p, p + Vector2(5, -14), c, 2.0)
	for i in 10:
		var fp := Vector2(size.x * fmod(i * 0.37, 1.0), size.y * fmod(i * 0.61 + 0.1, 1.0))
		draw_circle(fp, 6.0, Color(1, 0.95, 0.5))
		draw_circle(fp, 3.0, Color(1, 0.6, 0.2))
