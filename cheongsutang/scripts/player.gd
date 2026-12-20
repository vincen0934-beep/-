extends Node2D
## 주인공 수아 (청수탕 마감 알바생). 옆에서 본 도트 캐릭터. 위치는 발 밑 기준.

var facing := 1
var walking := false
var aim := Vector2.RIGHT
var ghostly := false     # 진실을 안 뒤에는 몸이 반투명해진다
var _anim := 0.0


func _process(delta: float) -> void:
	_anim = _anim + delta * 8.0 if walking else 0.0
	modulate.a = 0.55 + 0.1 * sin(Time.get_ticks_msec() / 300.0) if ghostly else 1.0
	queue_redraw()


func hand_pos() -> Vector2:
	return global_position + Vector2(3 * facing, -14)


func _draw() -> void:
	var step := 0
	if walking:
		step = 1 if int(_anim) % 2 == 0 else -1
	var hair := Color(0.08, 0.06, 0.06)
	draw_set_transform(Vector2.ZERO, 0.0, Vector2(facing, 1))
	# 다리 + 슬리퍼
	draw_rect(Rect2(-3, -7 + mini(step, 0), 2, 7 - absi(mini(step, 0))), Color(0.2, 0.22, 0.3))
	draw_rect(Rect2(1, -7 + mini(-step, 0), 2, 7 - absi(mini(-step, 0))), Color(0.16, 0.18, 0.25))
	draw_rect(Rect2(-3, -1, 3, 1), Color(0.3, 0.5, 0.8))
	draw_rect(Rect2(1, -1, 3, 1), Color(0.3, 0.5, 0.8))
	# 민트색 티셔츠 + 앞치마
	draw_rect(Rect2(-3, -16, 7, 9), Color(0.55, 0.8, 0.75))
	draw_rect(Rect2(-1, -13, 5, 7), Color(0.92, 0.9, 0.85))
	# 머리 (긴 생머리)
	draw_rect(Rect2(-3, -22, 6, 6), Color(0.93, 0.78, 0.66))
	draw_rect(Rect2(-4, -23, 7, 2), hair)
	draw_rect(Rect2(-4, -22, 2, 9), hair)
	draw_rect(Rect2(1, -20, 1, 1), Color(0.1, 0.1, 0.1))
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
	var hand := Vector2(3 * facing, -14)
	draw_line(Vector2(0, -14), hand, Color(0.93, 0.78, 0.66), 2.0)
	draw_line(hand, hand + aim * 5.0, Color(0.25, 0.25, 0.28), 2.0)
