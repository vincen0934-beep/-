class_name TitleMenu
extends Control
## 처음 화면. 그림은 images/menu/ 에 있고, 자리는 모두 배경 그림(1669x942)의 픽셀 좌표다.
## 배경은 높이에 맞춰 오른쪽에 붙인다. 그림 왼쪽이 검어서 넓은 화면에서는 검은색이 이어진다.

const ART := Vector2(1669, 942)
const OVER := 1.006                        # 그림 가장자리의 검은 줄을 화면 밖으로 민다
const DIR := "res://images/menu/"
const SLIDE := 10.0                        # 고른 글자가 오른쪽으로 나오는 거리
# 제목 그림에서 글자와 밑줄을 따로 잘라 쓴다: [그림에서 자를 곳, 화면에서의 자리]
const TITLE := [Rect2(57, 200, 2060, 310), Rect2(116, 168.5, 495, 74.4)]
const RULE := [Rect2(57, 524, 2098, 54), Rect2(98, 256.5, 522, 13.4)]
# 글자 그림마다 밝기가 달라서, 고르면 모두 "게임 시작" 의 밝기가 되도록 [평소, 골랐을 때] 를 곱한다
const ITEMS := {
	"start": ["게임 시작", 307, [0.5, 1.0]],
	"new_game": ["새게임", 365, [0.7, 1.42]],
	"codex": ["도감", 421, [0.7, 1.42]],
	"settings": ["설정", 478, [1.0, 2.0]],
	"credits": ["제작진", 535, [1.0, 2.05]],
	"quit": ["게임 종료", 741, [1.0, 1.87]],
}

signal chosen(id: String)

var bg: TextureRect
var title: TextureRect
var rule: TextureRect
var items := {}                            # id -> Button
var words := {}                            # id -> 글자 그림
var lit := {}                              # id -> 0 평소 .. 1 고름
var last := "start"                        # 마지막에 고른 것
var note: Label                            # 이어서 할 판이 있을 때 게임 시작 옆에 적는 말
var door := 0.0
var age := 0.0


func setup(going_on: String) -> void:
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	mouse_filter = MOUSE_FILTER_IGNORE
	var black := ColorRect.new()
	black.color = Color.BLACK
	black.set_anchors_preset(PRESET_FULL_RECT)
	black.mouse_filter = MOUSE_FILTER_IGNORE
	add_child(black)
	bg = _pic(self, load(DIR + "background.png"))
	var sm := ShaderMaterial.new()
	sm.shader = load("res://shaders/menu.gdshader")
	bg.material = sm
	title = _pic(self, _cut(TITLE[0]))
	rule = _pic(self, _cut(RULE[0]))
	for id in ITEMS:
		var b := Button.new()
		b.accessibility_name = ITEMS[id][0]
		for s in ["normal", "hover", "pressed", "disabled", "focus", "hover_pressed"]:
			b.add_theme_stylebox_override(s, StyleBoxEmpty.new())
		b.mouse_default_cursor_shape = CURSOR_POINTING_HAND
		b.mouse_entered.connect(_pick.bind(id))
		b.focus_entered.connect(func(): last = id)
		b.pressed.connect(func(): chosen.emit(id))
		add_child(b)
		items[id] = b
		words[id] = _pic(b, load(DIR + id + ".png"))
		lit[id] = 0.0
	note = Label.new()
	note.text = going_on
	note.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	note.mouse_filter = MOUSE_FILTER_IGNORE
	note.add_theme_color_override("font_color", Color(0.62, 0.56, 0.48))
	items["start"].add_child(note)
	resized.connect(_place)
	_place()
	wake(true)


## 위에 창이 열려 있는 동안에는 키보드로 뒤의 글자가 눌리지 않게 한다
func wake(on: bool) -> void:
	for id in items:
		items[id].focus_mode = FOCUS_ALL if on else FOCUS_NONE
	if on and is_inside_tree():
		items[last].grab_focus()


func _pick(id: String) -> void:
	if items[id].focus_mode != FOCUS_NONE:
		items[id].grab_focus()


func _pic(to: Control, tex: Texture2D) -> TextureRect:
	var r := TextureRect.new()
	r.texture = tex
	r.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	r.texture_filter = TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	r.mouse_filter = MOUSE_FILTER_IGNORE
	to.add_child(r)
	return r


func _cut(r: Rect2) -> AtlasTexture:
	var a := AtlasTexture.new()
	a.atlas = load(DIR + "title.png")
	a.region = r
	return a


func _place() -> void:
	var k := size.y / ART.y
	bg.size = ART * k * OVER
	bg.position = Vector2(size.x - ART.x * k * (1.0 + OVER) * 0.5, (size.y - bg.size.y) * 0.5)
	title.position = TITLE[1].position * k
	title.size = TITLE[1].size * k
	rule.position = RULE[1].position * k
	rule.size = RULE[1].size * k
	for id in items:
		items[id].position = Vector2(124, ITEMS[id][1]) * k
		items[id].size = Vector2(230, 50) * k
		words[id].size = words[id].texture.get_size() * k
	note.add_theme_font_size_override("font_size", roundi(20 * k))
	note.position.y = 0.0
	note.size = Vector2(0, 50 * k)
	if note.text != "":                        # 적힌 말까지 눌린다
		items["start"].size.x = (186.0 + SLIDE) * k + note.get_combined_minimum_size().x


func _process(delta: float) -> void:
	age += delta
	var k := size.y / ART.y
	var ease_in := 1.0 - exp(-delta * 12.0)
	for id in items:
		var b: Button = items[id]
		lit[id] = lerpf(lit[id], 1.0 if b.has_focus() else 0.0, ease_in)
		var v: Array = ITEMS[id][2]
		var a: float = lerpf(v[0], v[1], lit[id]) * (0.8 if b.button_pressed else 1.0)
		words[id].self_modulate = Color(a, a, a)
		words[id].position.x = SLIDE * k * lit[id]
	note.position.x = (186.0 + SLIDE * lit["start"]) * k
	note.modulate.a = 0.55 + 0.45 * lit["start"]
	# 게임으로 들어가는 글자를 고르면 문틈이 밝아진다
	door = lerpf(door, maxf(lit["start"], lit["new_game"]), 1.0 - exp(-delta * 4.0))
	bg.material.set_shader_parameter("door", door)
	# 처음에 제목이 떠오르고 밑줄이 왼쪽부터 그어진다
	title.modulate.a = smoothstep(0.3, 1.6, age)
	var w := smoothstep(0.8, 2.0, age)
	var cut: Rect2 = RULE[0]
	rule.texture.region = Rect2(cut.position, Vector2(maxf(cut.size.x * w, 1.0), cut.size.y))
	rule.size.x = RULE[1].size.x * k * w
