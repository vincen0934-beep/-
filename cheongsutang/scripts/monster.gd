extends Node2D
## 손님 귀신. 손전등 빛이 닿는 동안에는 얼어붙는다. 빛이 꺼지면 수아에게 달려든다.
## 빛을 비추는 동안에는 옆을 스쳐 지나갈 수 있다.
## redeemable(속죄 단계)일 때 빛을 2초 동안 비춰 주면 사라진다.

const HEIGHT := 34.0

var main
var speed := 60.0
var frozen := false
var active := false
var dormant := false      # 앉아 있거나 막 나오는 중: 움직이지도 공격하지도 않는다
var redeemable := false
var redeem := 0.0
var gone := false
var wake_in := -1.0       # 0보다 크면 그 시간 뒤에 깨어난다
var eye_alpha := 0.0
var _t := 0.0
var _shake := Vector2.ZERO
var _eyes: Node2D


func _ready() -> void:
	visible = false
	_eyes = Node2D.new()
	var mat := CanvasItemMaterial.new()
	mat.light_mode = CanvasItemMaterial.LIGHT_MODE_UNSHADED
	_eyes.material = mat
	_eyes.z_index = 3
	add_child(_eyes)
	_eyes.draw.connect(_draw_eyes)


func appear() -> void:
	active = true
	visible = true


func can_kill() -> bool:
	return active and not dormant and not gone


func center() -> Vector2:
	return global_position + Vector2(0, -HEIGHT * 0.55)


func _process(delta: float) -> void:
	_t += delta
	if not active:
		return
	if wake_in > 0.0:
		wake_in -= delta
		if wake_in <= 0.0:
			dormant = false
	_shake = Vector2(randf_range(-1, 1), 0).round() if frozen and not gone else Vector2.ZERO
	if not frozen and not dormant and not gone and main.is_playing():
		var dx: float = main.player.global_position.x - global_position.x
		if absf(dx) > 1.0:
			position.x += signf(dx) * minf(speed * delta, absf(dx))
	if gone:
		modulate.a = move_toward(modulate.a, 0.0, delta * 1.5)
		position.y -= delta * 6.0
		if modulate.a <= 0.0:
			queue_free()
	elif redeemable:
		modulate = Color(1.0 + redeem, 1.0 + redeem, 1.0 + redeem, 1.0 - redeem * 0.35)
	_eyes.modulate.a = 0.0 if gone else eye_alpha
	queue_redraw()
	_eyes.queue_redraw()


func _dir() -> float:
	return 1.0 if main.player.global_position.x >= global_position.x else -1.0


func _draw() -> void:
	var f := _dir()
	var lean := 0.0 if frozen or dormant else sin(_t * 6.0)
	draw_set_transform(_shake, 0.0, Vector2(f, 1))
	var skin := Color(0.62, 0.68, 0.7)
	var burn := Color(0.15, 0.08, 0.06)
	var hair := Color(0.03, 0.03, 0.04)
	if dormant and not redeemable:
		# 벤치에 웅크려 앉은 모습
		draw_rect(Rect2(-4, -16, 8, 10), skin)
		draw_rect(Rect2(-4, -8, 9, 3), Color(0.9, 0.9, 0.88))
		draw_rect(Rect2(-5, -22, 8, 8), hair)
		draw_rect(Rect2(-2, -16, 3, 4), burn)
		draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
		return
	var s := 0 if frozen else (1 if int(_t * 5.0) % 2 == 0 else -1)
	draw_rect(Rect2(-3 + s, -10, 2, 10), skin)
	draw_rect(Rect2(1 - s, -10, 2, 10), skin)
	draw_rect(Rect2(-4 + lean, -15, 8, 6), Color(0.88, 0.88, 0.85))   # 허리에 두른 수건
	draw_rect(Rect2(-3 + lean, -27, 6, 12), skin)
	draw_rect(Rect2(-2 + lean, -24, 3, 5), burn)                        # 화상 자국
	draw_rect(Rect2(-5 + lean, -26, 2, 19), skin)                       # 늘어진 팔
	draw_rect(Rect2(3 + lean, -26, 2, 21), skin)
	draw_rect(Rect2(3 + lean, -6, 2, 2), burn)
	draw_rect(Rect2(-3 + lean, -34, 7, 7), skin)                        # 얼굴
	draw_rect(Rect2(-4 + lean, -35, 9, 3), hair)                        # 젖은 긴 머리가 얼굴을 덮는다
	draw_rect(Rect2(-4 + lean, -34, 4, 14), hair)
	draw_rect(Rect2(1 + lean, -32, 3, 9), hair)
	draw_rect(Rect2(0 + lean, -29, 3, 1), Color(0.25, 0.0, 0.0))
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)


func _draw_eyes() -> void:
	if not active or (dormant and not redeemable):
		return
	var f := _dir()
	var lean := 0.0 if frozen or dormant else sin(_t * 6.0)
	_eyes.draw_set_transform(_shake, 0.0, Vector2(f, 1))
	var c := Color(1, 1, 1) if redeemable else Color(1, 0.1, 0.1)
	_eyes.draw_rect(Rect2(0 + lean, -31, 1, 1), c)
	_eyes.draw_rect(Rect2(2 + lean, -31, 1, 1), c)
