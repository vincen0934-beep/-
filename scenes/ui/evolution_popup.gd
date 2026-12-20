class_name EvolutionPopup
extends Control
## 부화/진화 선택 창. 사용법: EvolutionPopup.open_for(self, 곤충)
## 고를 수 있는 곤충은 GameData.evolution_options() (데이터: scripts/data/evolution_data.gd)

signal evolved(to_id: String)

const SCENE_PATH := "res://scenes/ui/evolution_popup.tscn"

var _ins: Dictionary
var _views: Array = []


static func open_for(parent: Node, ins: Dictionary) -> EvolutionPopup:
	var p: EvolutionPopup = (load(SCENE_PATH) as PackedScene).instantiate()
	parent.add_child(p)
	p.setup(ins)
	return p


func _ready() -> void:
	%CancelButton.pressed.connect(queue_free)


func setup(ins: Dictionary) -> void:
	_ins = ins
	var egg := GameData.is_egg(ins)
	%TitleLabel.text = "알에서 무엇이 태어날까요?" if egg else "어떤 곤충으로 진화할까요?"
	for id in GameData.evolution_options(ins):
		%Options.add_child(_make_card(String(id), egg))


func _make_card(id: String, egg: bool) -> Control:
	var sp: Dictionary = InsectDB.get_species(id)
	var color := InsectDB.element_color(InsectDB.element_of(id))

	var card := PanelContainer.new()
	card.custom_minimum_size = Vector2(300, 400)
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.06, 0.1, 0.13, 0.95)
	sb.border_color = color
	sb.set_border_width_all(3)
	sb.set_corner_radius_all(16)
	sb.set_content_margin_all(16)
	card.add_theme_stylebox_override("panel", sb)

	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 8)
	card.add_child(vb)

	var holder := Control.new()
	holder.custom_minimum_size = Vector2(0, 160)
	holder.clip_contents = true
	vb.add_child(holder)
	var view := InsectView.new()
	view.species_id = id
	view.body_scale = 2.2
	holder.add_child(view)
	_views.append(view)

	var name_label := Label.new()
	name_label.text = String(sp["name"])
	name_label.add_theme_font_size_override("font_size", 28)
	name_label.add_theme_color_override("font_color", InsectDB.RARITY_COLORS[int(sp["rarity"])])
	name_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	vb.add_child(name_label)

	var stats := Label.new()
	stats.text = "체력 %d · 공격 %d · 속도 %d" % [int(sp["hp"]), int(sp["atk"]), int(sp["speed"])]
	stats.add_theme_font_size_override("font_size", 16)
	stats.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	vb.add_child(stats)

	var desc := Label.new()
	desc.text = String(sp.get("desc", ""))
	desc.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	desc.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	desc.size_flags_vertical = Control.SIZE_EXPAND_FILL
	vb.add_child(desc)

	var btn := Button.new()
	btn.text = "이걸로 부화!" if egg else "이걸로 진화!"
	btn.custom_minimum_size = Vector2(0, 50)
	btn.pressed.connect(_on_pick.bind(id))
	vb.add_child(btn)
	return card


func _process(delta: float) -> void:
	for v: InsectView in _views:
		var parent := v.get_parent() as Control
		v.position = parent.size / 2.0
		v.rotation += delta * 0.4
		v.walk(delta, 0.6)


func _on_pick(id: String) -> void:
	GameData.evolve(_ins, id)
	evolved.emit(id)
	queue_free()
