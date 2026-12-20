extends Control
## 속성(알) 선택 화면: 물 / 땅 / 비행 알 중 하나를 고르면 그 알을 받고 메인으로.
## 알을 누르면 부화 → 레벨이 오르면 진화 (scripts/data/evolution_data.gd)

const ORDER := ["water", "earth", "flying"]

var _views: Array = []


func _ready() -> void:
	%BackButton.pressed.connect(Router.go.bind("title"))
	for el in ORDER:
		%Cards.add_child(_make_card(el))


func _make_card(el: String) -> Control:
	var info: Dictionary = InsectDB.ELEMENTS[el]
	var color: Color = info["color"]
	var starter := String(EvolutionData.EGGS[el])

	var card := PanelContainer.new()
	card.custom_minimum_size = Vector2(340, 460)
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.06, 0.1, 0.13, 0.9)
	sb.border_color = color
	sb.set_border_width_all(3)
	sb.set_corner_radius_all(16)
	sb.set_content_margin_all(16)
	card.add_theme_stylebox_override("panel", sb)

	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 10)
	card.add_child(vb)

	var name_label := Label.new()
	name_label.text = "%s 속성" % String(info["name"])
	name_label.add_theme_font_size_override("font_size", 36)
	name_label.add_theme_color_override("font_color", color)
	name_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	vb.add_child(name_label)

	var holder := Control.new()
	holder.custom_minimum_size = Vector2(0, 170)
	holder.clip_contents = true
	vb.add_child(holder)
	var view := InsectView.new()
	view.species_id = starter
	view.body_scale = 2.4
	holder.add_child(view)
	_views.append(view)

	var starter_label := Label.new()
	var first: Array = EvolutionData.TREE[el][0]["options"]
	var names: Array = first.map(func(id): return InsectDB.display_name(String(id)))
	starter_label.text = "%s\n부화하면: %s" % [InsectDB.display_name(starter), " / ".join(PackedStringArray(names))]
	starter_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	vb.add_child(starter_label)

	var desc := Label.new()
	desc.text = String(info["desc"])
	desc.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	desc.add_theme_font_size_override("font_size", 17)
	desc.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	desc.size_flags_vertical = Control.SIZE_EXPAND_FILL
	vb.add_child(desc)

	var btn := Button.new()
	btn.text = "이 알로 시작"
	btn.custom_minimum_size = Vector2(0, 54)
	btn.pressed.connect(_on_choose.bind(el))
	vb.add_child(btn)
	return card


func _process(delta: float) -> void:
	for v: InsectView in _views:
		var parent := v.get_parent() as Control
		v.position = parent.size / 2.0
		v.rotation += delta * 0.4
		v.walk(delta, 0.6)


func _on_choose(el: String) -> void:
	GameData.choose_element(el)
	Router.go("main")
