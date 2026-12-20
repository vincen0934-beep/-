class_name FloatingText
extends RefCounted
## 화면에 숫자/글자가 떠올랐다 사라지는 효과. FloatingText.spawn(부모, 위치, "글자", 색)


static func spawn(parent: Node, pos: Vector2, text: String, color: Color = Color.WHITE, size: int = 26) -> void:
	var label := Label.new()
	label.text = text
	label.add_theme_font_size_override("font_size", size)
	label.add_theme_color_override("font_color", color)
	label.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.9))
	label.add_theme_constant_override("outline_size", 6)
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.size = Vector2(200, 40)
	label.position = pos - Vector2(100, 20)
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	label.z_index = 50
	parent.add_child(label)
	var tw := label.create_tween()
	tw.set_parallel(true)
	tw.tween_property(label, "position:y", label.position.y - 50.0, 0.8).set_ease(Tween.EASE_OUT)
	tw.tween_property(label, "modulate:a", 0.0, 0.8).set_delay(0.3)
	tw.chain().tween_callback(label.queue_free)
