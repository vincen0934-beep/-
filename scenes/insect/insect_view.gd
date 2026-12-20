class_name InsectView
extends Node2D
## 곤충을 탑뷰(위에서 본 모습)로 그려주는 노드. 오른쪽(+X)을 바라보게 그립니다.
## 나중에 그림(스프라이트)이 생기면 이 노드 대신 Sprite2D / AnimatedSprite2D 를 쓰면 됩니다.

@export var species_id: String = "beetle":
	set(value):
		species_id = value
		queue_redraw()

@export var body_scale: float = 1.0:
	set(value):
		body_scale = value
		queue_redraw()

var walk_phase: float = 0.0


## 걸을 때마다 호출하면 다리가 움직입니다.
func walk(delta: float, amount: float = 1.0) -> void:
	walk_phase += delta * 14.0 * amount
	queue_redraw()


func _draw() -> void:
	var sp: Dictionary = InsectDB.get_species(species_id)
	var s: float = 16.0 * body_scale * float(sp.get("size", 1.0))
	var col: Color = sp["color"]
	var acc: Color = sp["accent"]
	var leg_col := col.darkened(0.55)
	var shape: String = sp["shape"]

	# 그림자
	_ellipse(Vector2(2, 5), Vector2(1.5 * s, 0.9 * s), Color(0, 0, 0, 0.25))

	match shape:
		"ant":
			_legs(s, leg_col, 0.9, 1.0)
			_ellipse(Vector2(-0.85 * s, 0), Vector2(0.55 * s, 0.42 * s), col)
			_ellipse(Vector2(0.0, 0), Vector2(0.3 * s, 0.22 * s), col.lightened(0.1))
			_ellipse(Vector2(0.6 * s, 0), Vector2(0.32 * s, 0.3 * s), acc)
			_antennae(s, leg_col, 0.85)
		"ladybug":
			_legs(s, leg_col, 0.6, 0.7)
			_ellipse(Vector2(-0.1 * s, 0), Vector2(0.85 * s, 0.78 * s), col)
			draw_line(Vector2(-0.9 * s, 0), Vector2(0.55 * s, 0), acc, 2.0)
			for p in [Vector2(-0.4, -0.4), Vector2(-0.4, 0.4), Vector2(0.1, -0.35), Vector2(0.1, 0.35), Vector2(-0.75, 0)]:
				draw_circle(p * s, 0.14 * s, acc)
			_ellipse(Vector2(0.7 * s, 0), Vector2(0.25 * s, 0.4 * s), acc)
			draw_circle(Vector2(0.75 * s, -0.2 * s), 0.08 * s, Color.WHITE)
			draw_circle(Vector2(0.75 * s, 0.2 * s), 0.08 * s, Color.WHITE)
		"mantis":
			_legs(s, leg_col, 0.8, 1.3)
			_ellipse(Vector2(-0.9 * s, 0), Vector2(0.9 * s, 0.32 * s), col)
			_ellipse(Vector2(0.35 * s, 0), Vector2(0.5 * s, 0.14 * s), col.lightened(0.1))
			# 앞다리(낫)
			var swing := sin(walk_phase * 0.5) * 0.1 * s
			for side: float in [-1.0, 1.0]:
				var a := Vector2(0.6 * s, side * 0.12 * s)
				var b := Vector2(1.05 * s + swing, side * 0.45 * s)
				var c := Vector2(1.35 * s + swing, side * 0.15 * s)
				draw_line(a, b, acc, 0.16 * s)
				draw_line(b, c, acc, 0.12 * s)
			draw_colored_polygon(PackedVector2Array([
				Vector2(0.85 * s, 0), Vector2(1.15 * s, -0.32 * s), Vector2(1.3 * s, 0), Vector2(1.15 * s, 0.32 * s)]), col.lightened(0.15))
			draw_circle(Vector2(1.12 * s, -0.26 * s), 0.09 * s, Color(0.9, 0.9, 0.3))
			draw_circle(Vector2(1.12 * s, 0.26 * s), 0.09 * s, Color(0.9, 0.9, 0.3))
		"grasshopper":
			_legs(s, leg_col, 0.6, 0.9)
			# 큰 뒷다리
			for side: float in [-1.0, 1.0]:
				var k := Vector2(-0.3 * s, side * 0.7 * s)
				draw_line(Vector2(0.0, side * 0.2 * s), k, acc, 0.18 * s)
				draw_line(k, Vector2(-1.4 * s, side * 0.45 * s), acc, 0.1 * s)
			_ellipse(Vector2(-0.4 * s, 0), Vector2(1.1 * s, 0.34 * s), col)
			_ellipse(Vector2(0.75 * s, 0), Vector2(0.35 * s, 0.3 * s), col.lightened(0.15))
			_antennae(s, leg_col, 1.3)
		"stag":
			_legs(s, leg_col, 1.0, 1.0)
			_ellipse(Vector2(-0.55 * s, 0), Vector2(0.8 * s, 0.6 * s), col)
			draw_line(Vector2(-1.3 * s, 0), Vector2(0.2 * s, 0), col.lightened(0.2), 1.5)
			_ellipse(Vector2(0.35 * s, 0), Vector2(0.3 * s, 0.45 * s), col.lightened(0.08))
			_ellipse(Vector2(0.75 * s, 0), Vector2(0.25 * s, 0.38 * s), col.darkened(0.2))
			# 큰턱
			for side: float in [-1.0, 1.0]:
				var p0 := Vector2(0.9 * s, side * 0.25 * s)
				var p1 := Vector2(1.45 * s, side * 0.5 * s)
				var p2 := Vector2(1.85 * s, side * 0.15 * s)
				draw_polyline(PackedVector2Array([p0, p1, p2]), acc, 0.16 * s)
				draw_line(p1, p1 + Vector2(0.1 * s, -side * 0.2 * s), acc, 0.1 * s)
		"diving":  # 물방개 / 물장군
			_legs(s, leg_col, 0.8, 0.8)
			for side: float in [-1.0, 1.0]:
				var paddle: float = sin(walk_phase * 0.7 + (PI if side > 0 else 0.0)) * 0.25 * s
				draw_line(Vector2(-0.6 * s, side * 0.3 * s), Vector2(-1.3 * s + paddle, side * 1.0 * s), leg_col, 0.16 * s)
			_ellipse(Vector2(-0.2 * s, 0), Vector2(1.05 * s, 0.72 * s), acc)
			_ellipse(Vector2(-0.2 * s, 0), Vector2(0.95 * s, 0.62 * s), col)
			draw_line(Vector2(-1.1 * s, 0), Vector2(0.4 * s, 0), col.darkened(0.4), 1.5)
			_ellipse(Vector2(-0.5 * s, -0.3 * s), Vector2(0.35 * s, 0.1 * s), Color(1, 1, 1, 0.2))
			_ellipse(Vector2(0.8 * s, 0), Vector2(0.28 * s, 0.4 * s), col.darkened(0.25))
			if species_id == "giant_water_bug":
				for side: float in [-1.0, 1.0]:
					draw_polyline(PackedVector2Array([Vector2(0.9 * s, side * 0.3 * s), Vector2(1.4 * s, side * 0.55 * s), Vector2(1.7 * s, side * 0.3 * s)]), acc, 0.15 * s)
		"strider":
			_legs(s, leg_col, 0.7, 2.0)
			_ellipse(Vector2(-0.3 * s, 0), Vector2(0.9 * s, 0.2 * s), col)
			_ellipse(Vector2(0.65 * s, 0), Vector2(0.2 * s, 0.16 * s), acc)
			_antennae(s, leg_col, 0.8)
		"dragonfly":
			var flap: float = 0.75 + 0.25 * sin(walk_phase * 3.0)
			for side: float in [-1.0, 1.0]:
				_wing(Vector2(0.2 * s, 0), Vector2(0.1 * s, side * 1.5 * s * flap), 0.28 * s, acc)
				_wing(Vector2(-0.1 * s, 0), Vector2(-0.35 * s, side * 1.35 * s * flap), 0.26 * s, acc)
			_ellipse(Vector2(-1.2 * s, 0), Vector2(1.0 * s, 0.13 * s), col)
			_ellipse(Vector2(0.05 * s, 0), Vector2(0.35 * s, 0.22 * s), col.darkened(0.2))
			draw_circle(Vector2(0.55 * s, -0.17 * s), 0.2 * s, Color(0.3, 0.6, 0.35))
			draw_circle(Vector2(0.55 * s, 0.17 * s), 0.2 * s, Color(0.3, 0.6, 0.35))
		"butterfly":
			var flap2: float = 0.55 + 0.45 * absf(sin(walk_phase * 1.5))
			for side: float in [-1.0, 1.0]:
				_ellipse(Vector2(0.15 * s, side * 0.75 * s * flap2), Vector2(0.6 * s, 0.75 * s * flap2), acc)
				_ellipse(Vector2(-0.45 * s, side * 0.6 * s * flap2), Vector2(0.45 * s, 0.55 * s * flap2), acc.darkened(0.15))
				draw_circle(Vector2(0.25 * s, side * 1.0 * s * flap2), 0.15 * s, col)
				draw_circle(Vector2(-0.55 * s, side * 0.8 * s * flap2), 0.12 * s, Color(0.3, 0.5, 0.9))
			_ellipse(Vector2(-0.2 * s, 0), Vector2(0.75 * s, 0.13 * s), col)
			draw_circle(Vector2(0.6 * s, 0), 0.15 * s, col)
			_antennae(s, col, 1.0)
		"egg":  # 알 (진화 시작점)
			var wob: float = sin(walk_phase * 0.4) * 0.08
			var pts := PackedVector2Array()
			for i in 28:
				var a: float = TAU * i / 28.0
				var rx: float = (0.75 if cos(a) > 0.0 else 0.62) * s
				pts.append(Vector2(cos(a) * rx * 1.25, sin(a) * 0.62 * s).rotated(wob))
			draw_colored_polygon(pts, col)
			for p: Vector2 in [Vector2(-0.3, -0.2), Vector2(0.25, 0.25), Vector2(0.5, -0.15), Vector2(-0.55, 0.2)]:
				draw_circle((p * s).rotated(wob), 0.11 * s, acc)
			_ellipse(Vector2(-0.25 * s, -0.3 * s), Vector2(0.25 * s, 0.08 * s), Color(1, 1, 1, 0.45))
		"larva":  # 애벌레/유충
			for k in 6:
				var x: float = (0.75 - 0.32 * k) * s
				var y: float = sin(walk_phase * 0.8 - k * 0.9) * 0.12 * s
				var r: float = (0.34 - 0.025 * k) * s
				draw_circle(Vector2(x, y), r, col.darkened(0.08 * (k % 2)))
			draw_circle(Vector2(0.95 * s, 0), 0.26 * s, acc)
			draw_circle(Vector2(1.05 * s, -0.12 * s), 0.05 * s, Color.BLACK)
			draw_circle(Vector2(1.05 * s, 0.12 * s), 0.05 * s, Color.BLACK)
		"hornet":  # 장수말벌
			_legs(s, leg_col, 0.8, 0.9)
			var flap3: float = 0.8 + 0.2 * sin(walk_phase * 3.0)
			for side: float in [-1.0, 1.0]:
				_wing(Vector2(0.15 * s, 0), Vector2(-0.6 * s, side * 1.2 * s * flap3), 0.3 * s, Color(0.9, 0.95, 1, 0.45))
			_ellipse(Vector2(-0.75 * s, 0), Vector2(0.7 * s, 0.42 * s), col)
			for k in 3:
				var sx: float = (-0.35 - 0.3 * k) * s
				draw_line(Vector2(sx, -0.38 * s), Vector2(sx, 0.38 * s), acc, 0.12 * s)
			draw_colored_polygon(PackedVector2Array([Vector2(-1.4 * s, -0.08 * s), Vector2(-1.7 * s, 0), Vector2(-1.4 * s, 0.08 * s)]), acc)
			_ellipse(Vector2(0.15 * s, 0), Vector2(0.3 * s, 0.28 * s), acc.lightened(0.15))
			_ellipse(Vector2(0.6 * s, 0), Vector2(0.28 * s, 0.32 * s), col.darkened(0.1))
			draw_circle(Vector2(0.7 * s, -0.17 * s), 0.09 * s, acc)
			draw_circle(Vector2(0.7 * s, 0.17 * s), 0.09 * s, acc)
		_:  # beetle
			_legs(s, leg_col, 1.0, 1.0)
			_ellipse(Vector2(-0.5 * s, 0), Vector2(0.9 * s, 0.68 * s), col)
			draw_line(Vector2(-1.35 * s, 0), Vector2(0.3 * s, 0), col.darkened(0.4), 1.5)
			# 등껍질 반사광
			_ellipse(Vector2(-0.7 * s, -0.3 * s), Vector2(0.35 * s, 0.12 * s), Color(1, 1, 1, 0.18))
			_ellipse(Vector2(0.5 * s, 0), Vector2(0.38 * s, 0.48 * s), acc)
			# 뿔
			draw_colored_polygon(PackedVector2Array([
				Vector2(0.7 * s, -0.12 * s), Vector2(1.75 * s, -0.05 * s), Vector2(1.9 * s, -0.25 * s),
				Vector2(1.95 * s, 0.08 * s), Vector2(0.7 * s, 0.12 * s)]), acc)


func _legs(s: float, c: Color, spread: float, length: float) -> void:
	for i in 3:
		var x: float = (-0.45 + 0.45 * i) * s * spread
		for side: float in [-1.0, 1.0]:
			var phase: float = walk_phase + i * 2.1 + (PI if side > 0 else 0.0)
			var swing: float = sin(phase) * 0.28 * s
			var hip := Vector2(x, side * 0.25 * s)
			var knee := Vector2(x + swing * 0.5 + (0.15 * s * (i - 1)), side * 0.75 * s * length)
			var foot := Vector2(x + swing + (0.35 * s * (i - 1)), side * 1.05 * s * length)
			draw_polyline(PackedVector2Array([hip, knee, foot]), c, maxf(1.5, 0.09 * s))


func _wing(base: Vector2, tip: Vector2, width: float, color: Color) -> void:
	var dir := (tip - base).normalized().orthogonal() * width
	draw_colored_polygon(PackedVector2Array([base, base.lerp(tip, 0.5) + dir, tip, base.lerp(tip, 0.5) - dir * 0.6]), color)
	draw_line(base, tip, Color(0.2, 0.2, 0.2, 0.5), 1.0)


func _antennae(s: float, c: Color, length: float) -> void:
	for side: float in [-1.0, 1.0]:
		var base := Vector2(0.85 * s, side * 0.1 * s)
		var mid := base + Vector2(0.4 * s, side * 0.3 * s) * length
		var tip := mid + Vector2(0.4 * s, side * 0.05 * s) * length
		draw_polyline(PackedVector2Array([base, mid, tip]), c, 1.5)


func _ellipse(center: Vector2, radius: Vector2, color: Color) -> void:
	var pts := PackedVector2Array()
	for i in 24:
		var a: float = TAU * i / 24.0
		pts.append(center + Vector2(cos(a) * radius.x, sin(a) * radius.y))
	draw_colored_polygon(pts, color)
