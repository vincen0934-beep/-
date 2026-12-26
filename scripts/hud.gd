class_name Hud
extends CanvasLayer
## 화면 글자와 버튼. 규칙은 RunState 에, 진행은 main.gd 에 있고 여기서는 보여 주고 눌린 것만 전한다.

const RARITY := {"일반": Color(0.78, 0.74, 0.66), "희귀": Color(0.45, 0.72, 1.0), "영웅": Color(0.68, 0.45, 1.0), "저주": Color(0.86, 0.3, 0.45), "전설": Color(1.0, 0.66, 0.1)}
const INK := Color(0.93, 0.88, 0.79)
const DIM := Color(0.66, 0.60, 0.52)
const GOLD := Color(1.0, 0.76, 0.38)
const BAD := Color(1.0, 0.42, 0.33)
const GOOD := Color(0.55, 0.9, 0.55)
# 제작진 창: [맡은 일, 이름]
const CREDITS := [
	["만든 사람", "남준, 창빈"],
	["엔진", "Godot Engine"],
	["글꼴", "나눔고딕, 나눔명조 (네이버, SIL Open Font License)"],
]

var m                                      # main.gd
var f_text: Font
var f_bold: Font
var f_title: Font
var root: Control
var overlay: Control                       # 체력 막대, 조준점 등 직접 그리는 것
var helmet: ColorRect
var fade: ColorRect
var ring: Control                          # 도입을 건너뛰는 고리. 암전 위에도 보인다
var sub: Label
var sub_box: PanelContainer
var sub_t := 0.0
var status: PanelContainer
var hero_card: PanelContainer              # 상점에서 보이는 내 병사의 상태
var side: PanelContainer
var side_box: VBoxContainer
var strip: PanelContainer
var strip_row: HBoxContainer
var info: PanelContainer
var info_box: VBoxContainer
var modal: Control                         # 설정, 도감, 이름, 일시정지
var center: Control                        # 타이틀, 결과
var menu: TitleMenu                        # 처음 화면일 때만 있다
var bar: HBoxContainer                     # 전투 중 배속 등
var tut_box: PanelContainer                # 튜토리얼의 설명
var tut_text: Label
var sel: Array = []                        # 고른 칸
var card := -1                             # 고른 보상/상품
var hint := ""                             # 화면 아래 안내
var red := 0.0
var icons := {}
var halos := {}                                # 등급 색 -> 그림 뒤에 번지는 빛


func setup(main) -> void:
	m = main
	f_text = load("res://fonts/NanumGothic-Regular.ttf")
	f_bold = load("res://fonts/NanumGothic-Bold.ttf")
	f_title = load("res://fonts/NanumMyeongjo-ExtraBold.ttf")
	layer = 5
	helmet = ColorRect.new()
	helmet.set_anchors_preset(Control.PRESET_FULL_RECT)
	helmet.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var sm := ShaderMaterial.new()
	sm.shader = load("res://shaders/helmet.gdshader")
	helmet.material = sm
	helmet.visible = false
	add_child(helmet)
	overlay = Control.new()
	overlay.set_anchors_preset(Control.PRESET_FULL_RECT)
	overlay.mouse_filter = Control.MOUSE_FILTER_IGNORE
	overlay.draw.connect(_draw_overlay)
	add_child(overlay)
	root = Control.new()
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.theme = _theme()
	add_child(root)
	_build()
	fade = ColorRect.new()
	fade.color = Color(0, 0, 0, 1)
	fade.set_anchors_preset(Control.PRESET_FULL_RECT)
	fade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(fade)
	ring = Control.new()
	ring.set_anchors_preset(Control.PRESET_FULL_RECT)
	ring.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ring.draw.connect(_draw_ring)
	add_child(ring)
	# 자막은 암전 위에도 보인다
	sub_box = _panel(Color(0.02, 0.015, 0.015, 0.78))
	sub_box.theme = root.theme
	sub_box.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	sub_box.grow_horizontal = Control.GROW_DIRECTION_BOTH
	sub_box.grow_vertical = Control.GROW_DIRECTION_BEGIN
	sub_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	sub = _label("", 23, Color(1, 0.86, 0.66), f_title)
	sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	sub_box.add_child(sub)
	sub_box.visible = false
	add_child(sub_box)


# ================================================================ 도구
func _box(bg: Color, border := Color(0.36, 0.25, 0.15, 0.9), w := 1, pad := 12) -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color = bg
	s.border_color = border
	s.set_border_width_all(w)
	s.set_corner_radius_all(3)
	s.set_content_margin_all(pad)
	return s


func _theme() -> Theme:
	var t := Theme.new()
	t.default_font = f_text
	t.default_font_size = 16
	t.set_stylebox("normal", "Button", _box(Color(0.13, 0.085, 0.06, 0.95), Color(0.48, 0.33, 0.18), 1, 9))
	t.set_stylebox("hover", "Button", _box(Color(0.26, 0.15, 0.08, 0.98), Color(0.95, 0.65, 0.3), 1, 9))
	t.set_stylebox("pressed", "Button", _box(Color(0.38, 0.19, 0.08, 1.0), Color(1.0, 0.75, 0.4), 1, 9))
	t.set_stylebox("disabled", "Button", _box(Color(0.07, 0.06, 0.055, 0.85), Color(0.2, 0.17, 0.14), 1, 9))
	t.set_stylebox("focus", "Button", _box(Color(0, 0, 0, 0), Color(1.0, 0.8, 0.45), 1, 9))
	t.set_color("font_color", "Button", INK)
	t.set_color("font_hover_color", "Button", Color(1, 0.95, 0.85))
	t.set_color("font_disabled_color", "Button", Color(0.45, 0.41, 0.37))
	t.set_font("font", "Button", f_bold)
	t.set_stylebox("panel", "TooltipPanel", _box(Color(0.04, 0.03, 0.03, 0.97), Color(0.6, 0.42, 0.22), 1, 10))
	t.set_color("font_color", "TooltipLabel", INK)
	t.set_font_size("font_size", "TooltipLabel", 15)
	return t


func _panel(bg := Color(0.045, 0.034, 0.03, 0.93)) -> PanelContainer:
	var p := PanelContainer.new()
	p.add_theme_stylebox_override("panel", _box(bg, Color(0.36, 0.25, 0.15, 0.9), 1, 14))
	return p


func _label(s: String, size := 16, c := INK, font: Font = null, wrap := false) -> Label:
	var l := Label.new()
	l.text = s
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", c)
	if font:
		l.add_theme_font_override("font", font)
	if wrap:
		l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	return l


## 받침에 맞는 조사를 붙인다: josa("잿불", "과", "와") -> "잿불과"
static func josa(w: String, a: String, b: String) -> String:
	var c := w.unicode_at(w.length() - 1) if w != "" else 0
	if c < 0xAC00 or c > 0xD7A3:
		return w + b
	return w + (a if (c - 0xAC00) % 28 != 0 else b)


func _button(s: String, cb: Callable, on := true, size := 16) -> Button:
	var b := Button.new()
	b.text = s
	b.disabled = not on
	b.add_theme_font_size_override("font_size", size)
	b.pressed.connect(func():
		m.sfx.play("ui")
		cb.call())
	return b


func icon(dir: String, id: String) -> Texture2D:
	var k := dir + id
	if not icons.has(k):
		icons[k] = load("res://images/%s/%s.png" % [dir, id]) if ResourceLoader.exists("res://images/%s/%s.png" % [dir, id]) else null
	return icons[k]


func _clear(n: Node) -> void:
	for c in n.get_children():
		n.remove_child(c)
		c.queue_free()


func _build() -> void:
	status = _panel(Color(0.04, 0.03, 0.03, 0.82))
	status.position = Vector2(18, 16)
	root.add_child(status)
	hero_card = _panel(Color(0.045, 0.034, 0.03, 0.93))
	hero_card.custom_minimum_size.x = 270
	hero_card.visible = false
	root.add_child(hero_card)
	side = _panel()
	side.anchor_left = 1.0
	side.anchor_right = 1.0
	side.anchor_bottom = 1.0
	side.offset_left = -458
	side.offset_right = -18
	side.offset_top = 16
	side.offset_bottom = -126
	root.add_child(side)
	var sc := ScrollContainer.new()
	sc.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	side.add_child(sc)
	side_box = VBoxContainer.new()
	side_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	side_box.add_theme_constant_override("separation", 7)
	sc.add_child(side_box)
	strip = _panel(Color(0.04, 0.03, 0.03, 0.86))
	strip.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	strip.grow_horizontal = Control.GROW_DIRECTION_BOTH
	strip.grow_vertical = Control.GROW_DIRECTION_BEGIN
	strip.offset_bottom = -12
	strip.offset_top = -12
	root.add_child(strip)
	strip_row = HBoxContainer.new()
	strip_row.add_theme_constant_override("separation", 6)
	strip.add_child(strip_row)
	info = _panel()
	info.custom_minimum_size.x = 380
	root.add_child(info)
	info_box = VBoxContainer.new()
	info.add_child(info_box)
	bar = HBoxContainer.new()
	bar.anchor_left = 1.0
	bar.anchor_right = 1.0
	bar.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	bar.offset_left = -18
	bar.offset_right = -18
	bar.offset_top = 18
	root.add_child(bar)
	tut_box = _panel(Color(0.045, 0.034, 0.03, 0.95))
	tut_box.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	tut_box.grow_horizontal = Control.GROW_DIRECTION_BOTH
	tut_box.grow_vertical = Control.GROW_DIRECTION_BEGIN
	tut_box.offset_bottom = -16
	tut_box.offset_top = -16
	tut_box.custom_minimum_size.x = 620
	tut_box.visible = false
	root.add_child(tut_box)
	center = Control.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(center)
	modal = Control.new()
	modal.set_anchors_preset(Control.PRESET_FULL_RECT)
	modal.visible = false
	root.add_child(modal)


# ================================================================ 자막과 암전
func say(s: String, sec := 3.2) -> void:
	sub.text = s
	sub_t = sec
	sub_box.reset_size()


func fade_to(a: float, sec := 0.6) -> void:
	var tw := create_tween()
	tw.tween_property(fade, "color:a", a, sec)
	await tw.finished


func _process(delta: float) -> void:
	if m == null:
		return
	sub_t -= delta
	# 줄바꿈이 있는 글은 한 프레임 뒤에야 높이가 정해지므로 자리를 매번 다시 잡는다
	sub_box.reset_size()
	sub_box.position = Vector2((root.size.x - sub_box.size.x) * 0.5, root.size.y - sub_box.size.y - (140.0 if strip.visible else 30.0))
	info.reset_size()
	info.position = Vector2(18, root.size.y - 132 - info.size.y)
	if hero_card.visible:                      # 상태 창 아래, 화면 왼쪽 가운데쯤
		hero_card.reset_size()
		hero_card.position = Vector2(18, maxf((root.size.y - hero_card.size.y) * 0.5, status.position.y + status.size.y + 8.0))
	sub_box.visible = sub_t > 0.0 and sub.text != "" and m.opt["subtitle"]
	sub_box.modulate.a = clampf(sub_t * 3.0, 0.0, 1.0)
	red = move_toward(red, 0.0, delta * 1.5)
	helmet.material.set_shader_parameter("red", red)
	helmet.material.set_shader_parameter("aspect", helmet.size.x / maxf(helmet.size.y, 1.0))
	overlay.queue_redraw()
	ring.visible = m.in_intro and not m.paused
	ring.queue_redraw()


# ================================================================ 화면 고르기
func refresh() -> void:
	var tb: bool = m.mode == "table"
	var fight: bool = m.mode == "fight"
	status.visible = tb or fight
	side.visible = tb
	strip.visible = tb
	bar.visible = fight
	info.visible = false
	_clear(center)
	menu = null
	_clear(bar)
	center.visible = m.mode in ["title", "result"]
	if m.mode == "title":
		_title()
	elif m.mode == "result":
		_result()
	if tb or fight:
		_status()
	_hero_card(tb and m.run != null and m.run.phase == "shop")
	tut_box.visible = fight and m.tut != m.Tut.OFF
	if tut_box.visible:
		_tutorial()
	elif fight:
		_fight_bar()
	if tb:
		_strip()
		_side()
		_info()


func _status() -> void:
	_clear(status)
	var r: RunState = m.run
	var st := r.combat_stats()
	var v := VBoxContainer.new()
	status.add_child(v)
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 14)
	h.add_child(_label(r.name, 23, INK, f_title))
	h.add_child(_label("%d막 %s" % [r.act, "보스" if r.stage >= 5 else "%d/4" % r.stage], 15, DIM))
	h.add_child(_label("조각 %d" % (r.shards - (m.fight.flick_spent if m.mode == "fight" and m.fight else 0)), 18, Color(0.62, 0.86, 1.0), f_bold))
	v.add_child(h)
	if m.mode != "fight":
		v.add_child(_label("체력 %d / %d" % [mini(r.hp, st["max_hp"]), st["max_hp"]], 17, BAD if r.hp < st["max_hp"] * 0.35 else INK, f_bold))
		v.add_child(_label("공격 %d   방어 %d   간격 %.2f초   치명 %d%%" % [st["atk"], st["armor"], st["interval"], roundi(st["crit"] * 100)], 14, DIM))
	if not r.boons.is_empty():
		var b := HFlowContainer.new()
		b.custom_minimum_size.x = 300
		for k in r.boons:
			var l := _label(DB.boons[k].name.replace("의 가호", ""), 14, DB.boons[k].color, f_bold)
			l.tooltip_text = DB.boons[k].name + "\n" + DB.boons[k].desc
			l.mouse_filter = Control.MOUSE_FILTER_STOP
			b.add_child(l)
		v.add_child(b)
	_traits(v, r)
	for id in r.sets_on():                     # 찾아낸 숨은 조합
		var sd := RunState.set_def(id)
		var l := _label("숨은 조합 · %s" % sd["name"], 14, Color(1.0, 0.66, 0.1), f_bold)
		l.tooltip_text = "%s\n%s" % [sd["name"], sd["desc"]]
		l.mouse_filter = Control.MOUSE_FILTER_STOP
		v.add_child(l)
	if r.pact and r.stage <= 5 and m.mode != "fight":
		v.add_child(_label("거래: 이번 보스전 내내 왼쪽 눈이 없다 (치명타 +15%p)", 13, Color(0.86, 0.45, 0.75)))
	status.reset_size()


## 시너지 목록: 켜진 것부터, 이름과 개수 / 다음 단계
func _traits(v: VBoxContainer, r: RunState) -> void:
	var c := Traits.count(RunState.worn(r.equip))
	var ks := c.keys().filter(func(k): return m.mode != "fight" or Traits.tier(k, c[k]) > 0)
	if ks.is_empty():
		return
	ks.sort_custom(func(a, b): return [Traits.tier(a, c[a]), c[a], a] > [Traits.tier(b, c[b]), c[b], b])
	var g := GridContainer.new()
	g.columns = 3
	g.add_theme_constant_override("h_separation", 14)
	g.add_theme_constant_override("v_separation", 0)
	for k in ks:
		var on := Traits.tier(k, c[k])
		var l := _label("%s %d/%d%s" % [Traits.LIST[k]["name"], c[k], Traits.goal(k, c[k]), " " + "◆".repeat(on) if on else ""], 14, Traits.LIST[k]["color"] if on else DIM.darkened(0.25), f_bold if on else null)
		l.tooltip_text = trait_text(k, c[k])
		l.mouse_filter = Control.MOUSE_FILTER_STOP
		g.add_child(l)
	v.add_child(g)


func trait_text(k: String, n: int) -> String:
	var s := "%s 시너지 (지금 %d)" % [Traits.LIST[k]["name"], n]
	for t in Traits.LIST[k]["tiers"]:
		s += "\n" + _fold("%s %d개: %s" % ["◆" if n >= t["n"] else "◇", t["n"], t["desc"]])
	return s


func _trait_names(id: String) -> String:
	return " · ".join(DB.item(id).traits.map(func(t): return Traits.LIST[t]["name"]))


# ---------------------------------------------------------------- 장비 칸
func _strip() -> void:
	_clear(strip_row)
	var r: RunState = m.run
	for grp in [["equip", 8, "장비"], ["store", 4, "보관함"]]:
		var v := VBoxContainer.new()
		v.add_theme_constant_override("separation", 3)
		v.add_child(_label("%s %d/%d" % [grp[2], grp[1] - r.get(grp[0]).count(""), grp[1]], 13, DIM))
		var h := HBoxContainer.new()
		h.add_theme_constant_override("separation", 5)
		v.add_child(h)
		for i in grp[1]:
			h.add_child(_slot([grp[0], i], r.get(grp[0])[i]))
		strip_row.add_child(v)
		if grp[0] == "equip":
			var gap := Control.new()
			gap.custom_minimum_size.x = 14
			strip_row.add_child(gap)
	strip.reset_size()
	strip.offset_bottom = -12


func _slot(at: Array, id: String) -> Button:
	var b := Button.new()
	b.custom_minimum_size = Vector2(62, 62)
	b.focus_mode = Control.FOCUS_NONE
	var c: Color = Color(0.25, 0.2, 0.16) if id == "" else RARITY[DB.item(id).rarity] * 0.75
	var on: bool = sel == at
	for s in ["normal", "hover", "pressed"]:
		b.add_theme_stylebox_override(s, _box(Color(0.02, 0.015, 0.014, 0.95) if s == "normal" else Color(0.14, 0.09, 0.06), GOLD if on else c, 2 if on or id != "" else 1, 3))
	if id != "":
		var t := _item_pic(id)
		b.add_child(t)
		t.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT, Control.PRESET_MODE_MINSIZE, 3)
		b.tooltip_text = _item_tip(id)
	if id != "" and at[0] == "equip" and id != RunState.KING and RunState.KING in m.run.equip:
		b.modulate = Color(0.4, 0.4, 0.45)     # 왕의 무게에 눌려 힘을 잃은 장비
	b.pressed.connect(func(): _slot_click(at))
	return b


func _pic(tex: Texture2D) -> TextureRect:
	var t := TextureRect.new()
	t.texture = tex
	t.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	t.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	t.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS      # 큰 그림을 작게 보여도 자글거리지 않게
	t.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return t


# 장비 그림: 뒤에 등급 색의 빛이 은은하게 번진다
func _item_pic(id: String) -> TextureRect:
	var c: Color = RARITY[DB.item(id).rarity]
	if not halos.has(c):
		var g := Gradient.new()
		g.offsets = PackedFloat32Array([0.0, 0.45, 1.0])
		g.colors = PackedColorArray([Color(c, 0.42), Color(c, 0.2), Color(c, 0.0)])
		halos[c] = GradientTexture2D.new()
		halos[c].gradient = g
		halos[c].width = 96
		halos[c].height = 96
		halos[c].fill = GradientTexture2D.FILL_RADIAL
		halos[c].fill_from = Vector2(0.5, 0.5)
		halos[c].fill_to = Vector2(1.0, 0.5)
	var back := _pic(halos[c])
	var t := _pic(icon("items", id))
	back.add_child(t)
	t.set_anchors_preset(Control.PRESET_FULL_RECT)
	return back


func _item_tip(id: String) -> String:
	var it := DB.item(id)
	var c := Traits.count(RunState.worn(m.run.equip) if m.run != null else [])
	var s := "%s  [%s]\n%s" % [it.name, it.rarity, _fold(it.desc)]
	for t in it.traits:
		s += "\n\n" + trait_text(t, int(c.get(t, 0)))
	return s


func _fold(d: String) -> String:
	var s := ""
	while d.length() > 30:                     # 툴팁이 옆으로 길어지지 않게
		var k := d.rfind(" ", 30)
		if k <= 0:
			break
		s += d.substr(0, k) + "\n"
		d = d.substr(k + 1)
	return s + d


func _slot_click(at: Array) -> void:
	m.sfx.play("ui")
	var r: RunState = m.run
	if r.pending != "":
		sel = at if r.get(at[0])[at[1]] != "" else []
	elif sel.is_empty():
		sel = at if r.get(at[0])[at[1]] != "" else []
	elif sel == at:
		sel = []
	else:
		var a := sel
		sel = []
		m.act("swap", [a, at])
		return
	refresh()


func _diff(lines: Array, box: VBoxContainer) -> void:
	for l in lines:
		var h := HBoxContainer.new()
		h.add_child(_label(l[0], 14, DIM))
		h.add_child(_label("%s → %s" % [l[1], l[2]], 14, GOOD if l[3] else BAD, f_bold))
		box.add_child(h)


func _effect_line(id: String, gain: bool) -> String:
	return ("얻는 효과: " if gain else "잃는 효과: ") + DB.item(id).desc


func _info() -> void:
	_clear(info_box)
	var r: RunState = m.run
	if sel.is_empty() or r.get(sel[0])[sel[1]] == "":
		info.visible = false
		return
	info.visible = true
	var id: String = r.get(sel[0])[sel[1]]
	var it := DB.item(id)
	info_box.add_child(_label("%s  · %s" % [it.name, it.rarity], 18, RARITY[it.rarity], f_bold))
	info_box.add_child(_label(it.desc, 15, INK, null, true))
	var tc := Traits.count(RunState.worn(r.equip))
	for t in it.traits:
		var n := int(tc.get(t, 0))
		var h := _label("%s %d/%d" % [Traits.LIST[t]["name"], n, Traits.goal(t, n)], 14, Traits.LIST[t]["color"], f_bold)
		h.tooltip_text = trait_text(t, n)
		h.mouse_filter = Control.MOUSE_FILTER_STOP
		info_box.add_child(h)
	if r.pending != "":                        # 새 장비와 바꾸기
		if sel[0] == "equip":
			var after := r.equip.duplicate()
			after[sel[1]] = r.pending
			_diff(r.compare(after), info_box)
			info_box.add_child(_label(_effect_line(id, false), 14, BAD, null, true))
		info_box.add_child(_button("%s 넣기 (%s 조각 %d에 판다)" % [DB.item(r.pending).name, josa(it.name, "은", "는"), r.sell_price(id)], func():
			var a := sel
			sel = []
			m.act("pending_swap", a), true, 15))
	else:
		var h := HBoxContainer.new()
		var other := "store" if sel[0] == "equip" else "equip"
		var room: bool = r.free_slot(r.get(other)) >= 0
		if sel[0] == "store" and room:
			var after := r.equip.duplicate()
			after[r.free_slot(r.equip)] = id
			_diff(r.compare(after), info_box)
		elif sel[0] == "equip":
			var after := r.equip.duplicate()
			after[sel[1]] = ""
			_diff(r.compare(after), info_box)
		h.add_child(_button("보관함으로" if sel[0] == "equip" else "장비하기", func():
			var a := sel
			sel = []
			m.act("toggle", a), room, 15))
		h.add_child(_button("팔기 (+%d)" % r.sell_price(id), func():
			var a := sel
			sel = []
			m.act("sell", a), true, 15))
		info_box.add_child(h)
		info_box.add_child(_label("다른 칸을 누르면 자리를 바꾼다." if room else "자리가 없다. 다른 칸을 누르면 맞바꾼다.", 13, DIM))


# ---------------------------------------------------------------- 오른쪽 판
func _head(s: String, small := "", codex := false) -> void:
	var h := HBoxContainer.new()
	h.add_child(_label(s, 25, GOLD, f_title, true))
	if codex:                                  # 도감은 아이템을 고를 때만 펼칠 수 있다
		var b := _button("아이템 도감", func(): show_codex(), true, 15)
		b.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		h.add_child(b)
	side_box.add_child(h)
	if small != "":
		side_box.add_child(_label(small, 15, DIM, null, true))


func _line() -> void:
	var c := ColorRect.new()
	c.color = Color(0.36, 0.25, 0.15, 0.7)
	c.custom_minimum_size.y = 1
	side_box.add_child(c)


func _side() -> void:
	_clear(side_box)
	var r: RunState = m.run
	if r.pending != "":
		_pending()
		return
	match r.phase:
		"prep", "boss_prep":
			_prep()
		"loot":
			_loot("전리품", "하나를 고른다. 고르지 않으면 조각 %d개를 받는다." % RunState.SKIP_SHARDS)
		"pact_item":
			_loot("거래의 대가로 받은 것", "희귀 장비 하나를 고른다.")
		"boon":
			_boon()
		"shop":
			_shop()
		"pact":
			_pact()


func _enemy_row(id: String, n: int, enc: EncounterDef, small := false) -> void:
	var d := DB.enemy(id)
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 10)
	var t := TextureRect.new()
	t.texture = icon("enemies", id)
	t.custom_minimum_size = Vector2(50, 60) if small else Vector2(74, 92)
	t.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	t.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	h.add_child(t)
	var v := VBoxContainer.new()
	v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	v.add_theme_constant_override("separation", 1)
	v.add_child(_label("%s%s   체력 %d" % [d.name, " x%d" % n if n > 1 else "", roundi(d.max_hp * enc.hp_mul)], 16, INK, f_bold))
	if not small:
		v.add_child(_label(d.behavior, 14, DIM, null, true))
	v.add_child(_label("위험 | " + enc.danger_text(d), 14, BAD, null, true))
	h.add_child(v)
	h.tooltip_text = d.behavior
	h.mouse_filter = Control.MOUSE_FILTER_PASS
	side_box.add_child(h)


func _enemies(enc: EncounterDef, small := false) -> void:
	var cnt := {}
	for u in enc.units:
		cnt[u["e"]] = int(cnt.get(u["e"], 0)) + 1
	for k in cnt:                              # 종류가 많으면 작은 줄로 (설명은 마우스를 올리면)
		_enemy_row(k, cnt[k], enc, small or cnt.size() > 2)
	if enc.elite_note != "":
		side_box.add_child(_label("정예 | " + enc.elite_note, 14, Color(1, 0.7, 0.35), null, true))


func _next_info() -> void:                     # 장비를 고르는 동안에도 다음 적을 볼 수 있다
	var r: RunState = m.run
	var a := r.act
	var s := r.stage + (1 if r.phase in ["loot", "shop"] or r.phase == "boon" and r.stage < 5 else 0)
	if r.phase == "boon" and r.stage >= 5:
		a += 1
		s = 1
	var id := "a%d_%s" % [a, "boss" if s >= 5 else str(s)]
	if not DB.encounters.has(id):
		return
	_line()
	var enc: EncounterDef = DB.encounters[id]
	side_box.add_child(_label("다음 적 | %s%s" % [enc.title, "  (정예를 고를 수도 있다)" if s == 3 else ""], 15, GOLD, f_bold))
	_enemies(enc, true)


const TACTIC_TEXT := {
	"charge": "이동 빠름 · 공격 간격 조금 짧음 · 방어 보통 · 구르기 없음\n적마다 첫 타에 출혈 3과 독 6초를 묻힌다. 독에 걸린 적은 공격이 20% 약해진다. 때릴 때 앞에 있는 다른 적도 30%의 피해로 함께 벤다. 큰 공격은 걸어서 피한다.",
	"guard": "이동 조금 느림 · 공격 간격 길다 · 방어 +1 · 구르기 없음\n정면 공격은 방패로 막는다. 튕겨낸 뒤 첫 공격은 적을 0.5초 기절시키고, 기절한 적에게는 치명타 확률 +20%.",
	"hunt": "이동·회피 빠름 · 공격 간격 조금 짧음 · 공격력 15% 낮음 · 방어 -1 · 구르기 가능\n쏘는 적부터 쫓고, 다음은 체력이 적은 적. 둘러싸이면 굴러서 빠진다. 공격에 붙는 장비와 잘 맞는다.",
}
const BOSS_TEXT := {
	"charge": "구를 수 없다. 첫 타에 독을 묻히면 보스의 공격이 20% 약해진다.",
	"guard": "구를 수 없다. 정확히 막은 뒤 때리면 보스가 0.5초 비틀거린다.",
	"hunt": "Space 로 구를 수 있다. 대신 맞으면 아프다.",
}


func _prep() -> void:
	var r: RunState = m.run
	var enc := r.encounter()
	_head(enc.title, "보스전. 병사의 투구 안에서 직접 싸운다. 자동 전투의 전술은 적용되지 않는다." if enc.boss else "일반전 %d / 4  ·  적 %d" % [r.stage, enc.units.size()])
	if r.stage == 3:
		var h := HBoxContainer.new()
		for e in [false, true]:
			var b := _button("정예  (조각 +6, 희귀 이상 보장)" if e else "보통", func(): m.act("elite", e), true, 14)
			b.toggle_mode = true
			b.button_pressed = r.elite == e
			b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			h.add_child(b)
		side_box.add_child(h)
	_enemies(enc)
	_line()
	if not enc.boss:
		side_box.add_child(_label("전술  " + RunState.TACTICS[r.tactic], 16, GOLD, f_bold))
		if enc.units.map(func(u): return u["e"]).reduce(func(a, u): return a if u in a else a + [u], []).size() < 5:      # 적의 종류가 많으면 자리를 양보한다
			side_box.add_child(_label(TACTIC_TEXT[r.tactic], 14, DIM, null, true))
	else:
		if r.hp < r.max_hp() * 0.6:
			side_box.add_child(_label("들어갈 때 체력이 %d까지 회복된다." % ceili(r.max_hp() * 0.6), 14, GOOD, null, true))
		side_box.add_child(_label("전술  %s  ·  %s" % [RunState.TACTICS[r.tactic], BOSS_TEXT[r.tactic]], 14, GOLD, null, true))
		side_box.add_child(_label("WASD 이동 · 마우스 시점 · 왼쪽 클릭 공격 · 오른쪽 클릭 방어" + (" · Space 회피" if r.tactic == "hunt" else "") + "\n공격이 닿기 직전 0.25초 안에 막으면 피해 없이 튕겨 낸다.\nF 패링: 왼팔의 방패로 공격을 쳐낸다. %d번 쳐내면 보스의 자세가 무너지고, 다음 공격이 %d배의 치명 일격이 된다. 헛치면 무방비다.\n바닥보다 보스의 몸을 본다. 무기가 번쩍이면 곧 때린다. 붉게 빛나는 공격은 막거나 쳐낼 수 없으니 피한다." % [Fight.POSTURE, int(Fight.RIPOSTE_MUL)], 14, DIM, null, true))
	var go := _button("투구 안으로 들어간다" if enc.boss else "전투 시작", func(): m.act("start"), true, 21)
	go.custom_minimum_size.y = 50
	side_box.add_child(go)


func _card(id: String, i: int, price := -1, sold := false) -> Button:
	var it := DB.item(id)
	var b := Button.new()
	b.toggle_mode = true
	b.button_pressed = card == i
	b.disabled = sold
	b.custom_minimum_size.y = 66
	b.pressed.connect(func():
		m.sfx.play("ui")
		card = -1 if card == i else i
		refresh())
	var h := HBoxContainer.new()
	h.set_anchors_preset(Control.PRESET_FULL_RECT)
	h.offset_left = 8
	h.offset_right = -10
	h.offset_top = 4
	h.offset_bottom = -4
	h.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var t := _item_pic(id)
	t.custom_minimum_size = Vector2(62, 58)
	h.add_child(t)
	var v := VBoxContainer.new()
	v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	v.alignment = BoxContainer.ALIGNMENT_CENTER
	v.add_theme_constant_override("separation", 0)
	v.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var top := HBoxContainer.new()
	var nm := _label(it.name, 17, RARITY[it.rarity], f_bold)
	nm.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	top.add_child(nm)
	top.add_child(_label("품절" if sold else ("조각 %d" % price if price >= 0 else it.rarity), 15, DIM if price < 0 or sold else (Color(0.62, 0.86, 1.0) if m.run.shards >= price else BAD), f_bold))
	v.add_child(top)
	v.add_child(_label(it.desc, 14, INK if not sold else DIM, null, true))
	v.add_child(_label(_trait_names(id), 13, GOLD if not sold else DIM, f_bold))
	h.add_child(v)
	b.add_child(h)
	# 설명이 길면 칸을 늘린다
	v.minimum_size_changed.connect(func(): b.custom_minimum_size.y = maxf(66.0, v.get_combined_minimum_size().y + 14.0))
	return b


func _gain_note(id: String) -> void:           # 고르면 무엇이 달라지는가
	var r: RunState = m.run
	var i := r.free_slot(r.equip)
	var tc := Traits.count(RunState.worn(r.equip))
	if id == RunState.KING:
		side_box.add_child(_label("보관함에 들어간다. 이것을 끼면 다른 장비는 모두 힘을 잃는다.", 14, GOLD, null, true))
	elif i >= 0 and not RunState.KING in r.equip:
		for t in DB.item(id).traits:
			var n := int(tc.get(t, 0)) + 1
			var up := Traits.tier(t, n) > Traits.tier(t, n - 1)
			side_box.add_child(_label("%s %d → %d%s" % [Traits.LIST[t]["name"], n - 1, n, "  켜진다: " + Traits.LIST[t]["tiers"][Traits.tier(t, n) - 1]["desc"] if up else " / %d" % Traits.goal(t, n)], 14, Traits.LIST[t]["color"] if up else DIM, null, true))
	if id == RunState.KING:
		pass
	elif i >= 0:
		var after := r.equip.duplicate()
		after[i] = id
		var d := r.compare(after)
		if not d.is_empty():
			_diff(d, side_box)
	elif r.free_slot(r.store) >= 0:
		side_box.add_child(_label("장비 칸이 가득 차 보관함에 들어간다.", 14, DIM, null, true))
	else:
		side_box.add_child(_label("자리가 없다. 바꿀 칸을 고르거나 바로 팔 수 있다.", 14, GOLD, null, true))


func _loot(title: String, small: String) -> void:
	var r: RunState = m.run
	_head(title, small, true)
	if r.phase == "loot":
		side_box.add_child(_label("영혼 조각 +%d%s" % [r.last_gain, "   체력 +%d" % r.last_heal if r.last_heal > 0 else ""], 15, Color(0.62, 0.86, 1.0), f_bold))
		for s in m.last_summary:
			side_box.add_child(_label("· " + s, 14, DIM, null, true))
	for i in r.loot.size():
		side_box.add_child(_card(r.loot[i], i))
	if card >= 0 and card < r.loot.size():
		_gain_note(r.loot[card])
	var h := HBoxContainer.new()
	var k := card
	h.add_child(_button("받는다", func():
		card = -1
		m.act("loot" if r.phase == "loot" else "pact_item", k), card >= 0, 18))
	if r.phase == "loot":
		h.add_child(_button("모두 포기 (조각 +%d)" % RunState.SKIP_SHARDS, func():
			card = -1
			m.act("skip"), true, 16))
	side_box.add_child(h)
	_next_info()


func _pending() -> void:
	var r: RunState = m.run
	var it := DB.item(r.pending)
	_head("자리가 없다", "장비 8칸과 보관함 4칸이 모두 찼다. 아래에서 바꿀 칸을 고르거나, 새 장비를 팔거나, 취소한다.", true)
	var b := _card(r.pending, -5)
	b.toggle_mode = false
	b.mouse_filter = Control.MOUSE_FILTER_IGNORE
	side_box.add_child(b)
	side_box.add_child(_button("새 장비를 판다 (+%d)" % r.sell_price(it.id), func(): m.act("pending_sell"), true, 17))
	side_box.add_child(_button("취소하고 다시 고른다", func(): m.act("pending_cancel"), true, 17))
	_next_info()


func _boon() -> void:
	var r: RunState = m.run
	_head("가호", "하나를 고르면 탁자의 초 하나가 같은 색으로 켜진다. 한 판에 %d개까지 고른다 (지금 %d / %d)." % [RunState.BOON_MAX, r.boons.size(), RunState.BOON_MAX])
	if r.stage >= 5:
		side_box.add_child(_label("영혼 조각 +%d   체력 완전 회복" % r.last_gain, 15, Color(0.62, 0.86, 1.0), f_bold))
	for i in r.boon_offer.size():
		var d: BoonDef = DB.boons[r.boon_offer[i]]
		var b := _button("%s\n%s" % [d.name, d.desc], func(): m.act("boon", i), true, 16)
		b.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		b.custom_minimum_size.y = 78
		b.add_theme_color_override("font_color", d.color.lerp(INK, 0.45))
		side_box.add_child(b)
	_next_info()


func _shop() -> void:
	var r: RunState = m.run
	_head("악마의 진열대", "조각 %d개를 갖고 있다." % r.shards, true)
	for i in r.shop.size():
		side_box.add_child(_card(r.shop[i]["id"], i, DB.item(r.shop[i]["id"]).price, r.shop[i]["sold"]))
	if card >= 0 and card < r.shop.size() and not r.shop[card]["sold"]:
		_gain_note(r.shop[card]["id"])
		var k := card
		var pr := DB.item(r.shop[k]["id"]).price
		side_box.add_child(_button("산다 (조각 %d)" % pr if r.shards >= pr else "조각이 모자란다 (%d 필요)" % pr, func():
			card = -1
			m.act("buy", k), r.shards >= pr, 17))
	var h := HBoxContainer.new()
	var full: bool = r.hp >= r.max_hp()
	h.add_child(_button("체력 12 회복 (%d)" % RunState.HEAL_PRICE if not r.healed else "회복은 한 번뿐", func(): m.act("heal"), not r.healed and not full and r.shards >= RunState.HEAL_PRICE, 15))
	h.add_child(_button("진열 갱신 (%d)  남은 %d번" % [RunState.REROLL_PRICE, 2 - r.rerolls], func():
		card = -1
		m.act("reroll"), r.rerolls < 2 and r.shards >= RunState.REROLL_PRICE, 15))
	side_box.add_child(h)
	side_box.add_child(_button("자리에서 물러난다", func():
		card = -1
		m.act("leave"), true, 18))
	_next_info()


# 상점: 지금 병사의 모습과 능력치 (회복할지 고를 수 있게)
func _hero_card(on: bool) -> void:
	_clear(hero_card)
	hero_card.visible = on
	if not on:
		return
	var r: RunState = m.run
	var st := r.combat_stats()
	var mx := int(st["max_hp"])
	var hp := mini(r.hp, mx)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 6)
	hero_card.add_child(v)
	v.add_child(_label(r.name, 24, GOLD, f_title))
	var pic := TextureRect.new()
	pic.texture = icon("enemies", "soldier")
	pic.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	pic.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	pic.custom_minimum_size = Vector2(240, 96)
	if hp < mx * 0.35:
		pic.modulate = Color(1, 0.6, 0.55)            # 다쳤으면 붉게
	v.add_child(pic)
	# 체력 막대
	var low := hp < mx * 0.35
	var bar_bg := ColorRect.new()
	bar_bg.color = Color(0.12, 0.08, 0.07)
	bar_bg.custom_minimum_size = Vector2(250, 22)
	var fill := ColorRect.new()
	fill.color = Color(0.95, 0.45, 0.15) if low else Color(0.35, 0.8, 0.4)
	fill.size = Vector2(250.0 * clampf(float(hp) / maxf(mx, 1), 0.0, 1.0), 22)
	bar_bg.add_child(fill)
	var num := _label("%d / %d" % [hp, mx], 17, Color.WHITE, f_bold)
	num.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	num.size = Vector2(250, 22)
	bar_bg.add_child(num)
	v.add_child(_label("남은 체력", 15, DIM))
	v.add_child(bar_bg)
	if hp < mx:
		v.add_child(_label("%d 잃었다" % (mx - hp), 14, BAD if low else DIM))
	var g := GridContainer.new()
	g.columns = 2
	g.add_theme_constant_override("h_separation", 18)
	for q in [["공격력", "%d" % st["atk"]], ["방어", "%d" % st["armor"]], ["치명타 확률", "%d%%" % roundi(st["crit"] * 100)], ["치명타 피해", "공격의 %.1f배" % (Fight.CRIT_MUL + st["crit_mul"] + (float(st["effects"]["headsman"]["mul"]) if st["effects"].has("headsman") else 0.0))], ["공격 간격", "%.2f초" % st["interval"]]]:
		g.add_child(_label(q[0], 16, DIM))
		g.add_child(_label(q[1], 18, INK, f_bold))
	v.add_child(g)
	hero_card.reset_size()


func _pact() -> void:
	var r: RunState = m.run
	_head("거래", "악마가 %s의 이름을 부른다." % r.name)
	side_box.add_child(_label("\"저 녀석, 한쪽 눈은 없어도 싸울 수 있겠지?\"", 19, Color(1, 0.8, 0.6), f_title, true))
	side_box.add_child(_label("얻는 것 | 지금 희귀 장비 하나를 골라 갖고, 영혼 조각 %d개를 받는다. 이 막이 끝날 때까지 치명타율이 15%%p 오른다." % RunState.PACT_SHARDS, 15, GOOD, null, true))
	side_box.add_child(_label("치르는 것 | %d막 보스전(1인칭) 내내 왼쪽 눈이 없다. 시야의 왼쪽 절반이 어둠에 가려진다." % r.act, 15, BAD, null, true))
	side_box.add_child(_label("거절해도 아무 일도 일어나지 않는다. 시간 제한은 없다.", 14, DIM, null, true))
	var h := HBoxContainer.new()
	h.add_child(_button("받아들인다", func(): m.act("pact", true), true, 18))
	h.add_child(_button("거절한다", func(): m.act("pact", false), true, 18))
	side_box.add_child(h)


# ---------------------------------------------------------------- 전투 중
func _fight_bar() -> void:
	var f: Fight = m.fight
	if f != null and not f.boss_fight:         # 튕기기: 남은 횟수와 값. 쓸 수 없으면 흐려진다
		var c := _button("튕기기 %d/%d  %s" % [f.flick_left(), Fight.FLICK_MAX, flick_price(f)], func(): say("적에게 마우스를 올리고 왼쪽 클릭하면 튕긴다.", 3.0), f.flick_ready(), 16)
		c.focus_mode = Control.FOCUS_NONE
		c.tooltip_text = "적을 밀치고 %.1f초 기절시킨다. 준비하던 공격은 끊긴다.\n전투마다 %d번. 첫 번째는 무료, 다음은 영혼 조각 %d개 (전투가 끝날 때 낸다)." % [Fight.FLICK_STUN, Fight.FLICK_MAX, Fight.FLICK_COST]
		bar.add_child(c)
	bar.add_child(_label("휠: 가까이 보기", 14, DIM))
	for k in [1, 2]:
		var b := _button("%d배속" % k, func(): m.act("speed", k), true, 16)
		b.toggle_mode = true
		b.button_pressed = m.speed == k
		b.focus_mode = Control.FOCUS_NONE
		bar.add_child(b)
	bar.reset_size()


## 튜토리얼: 아래에 설명, 오른쪽 위에 작은 건너뛰기
func _tutorial() -> void:
	var skip := _button("튜토리얼 건너뛰기", func(): m.act("tutorial_skip"), true, 13)
	skip.focus_mode = Control.FOCUS_NONE
	bar.add_child(skip)
	bar.reset_size()
	var T = m.Tut
	var c: Array = {
		T.HELLO: ["병사는 혼자서 싸운다", "움직이고, 때리고, 막는 것은 병사가 알아서 한다.\n너는 위험한 순간에 악마의 손가락으로 적을 튕겨 병사를 돕는다.", "해 본다"],
		T.WAIT: ["적을 지켜본다", "적이 크게 때리려고 하면 머리 위에 붉은 ! 가 뜬다.", ""],
		T.CLICK: ["지금이다!", "붉은 ! 가 떴다. 테두리가 다 차면 때린다.\n적에게 마우스를 올리고 왼쪽 클릭으로 튕긴다. (지금은 기다려 준다)", ""],
		T.DID: ["공격이 끊겼다", "튕긴 적은 뒤로 밀려나 잠깐 기절한다. 그 틈에 병사가 때린다.", ""],
		T.TRY: ["이번에는 직접 맞춰 본다", "시간이 멈추지 않는다. 붉은 ! 가 뜨면 테두리가 다 차기 전에 적을 클릭한다.", ""],
		T.GOOD: ["잘했다", "바로 그 순간이다.", ""],
		T.END: ["이것만 기억한다", "· 붉은 ! 는 아주 아픈 공격이다. 뜨면 시간이 느려지니 그때 튕긴다.\n· 주황 ! 는 약한 공격이다. 병사가 힘들어 보일 때만 튕긴다.\n· 전투마다 %d번 쓸 수 있다. 첫 번째는 무료, 두 번째는 영혼 조각 %d개.\n· 남은 횟수는 전투 중 오른쪽 위에 보인다." % [Fight.FLICK_MAX, Fight.FLICK_COST], "싸우러 간다"],
	}[m.tut]
	_clear(tut_box)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 8)
	tut_box.add_child(v)
	v.add_child(_label(c[0], 24, GOLD, f_title))
	tut_text = _label(c[1], 17, INK, null, true)
	v.add_child(tut_text)
	if c[2] != "":
		var b := _button(c[2], func(): m.act("tutorial_next"), true, 19)
		b.focus_mode = Control.FOCUS_NONE
		v.add_child(b)


func tut_note(s: String) -> void:
	tut_text.text = s


func flick_price(f: Fight) -> String:
	if f.flick_left() <= 0:
		return "다 썼다"
	return "무료" if f.flick_cost() == 0 else "조각 %d" % f.flick_cost()


# 공격을 준비하는 적의 머리 위: 보통은 주황 느낌표, 강한 공격은 크고 붉은 마름모. 테두리가 다 차면 때린다
func _warn(p: Vector2, u: Fight.Unit) -> void:
	var big := Fight.strong(u.atk)
	var r := 23.0 + 2.5 * sin(m.t * 12.0) if big else 18.0
	var c := Color(1, 0.12, 0.2) if big else Color(1, 0.62, 0.15)
	p.y = maxf(p.y - r - 8.0, 90.0)            # 가까이 볼 때 화면 위로 나가지 않게
	if big:
		var q := PackedVector2Array([p + Vector2(0, -r - 5), p + Vector2(r + 5, 0), p + Vector2(0, r + 5), p + Vector2(-r - 5, 0)])
		overlay.draw_colored_polygon(q, Color(0.16, 0, 0.02, 0.9))
		q.append(q[0])
		overlay.draw_polyline(q, c, 4.0, true)
	else:
		overlay.draw_circle(p, r, Color(0.08, 0.04, 0, 0.85))
	overlay.draw_arc(p, r - 3.0, -PI / 2, -PI / 2 + TAU * clampf(1.0 - u.st / maxf(u.total, 0.01), 0.0, 1.0), 32, c, 4.0, true)
	if m.fight.can_flick(u) and m.tut != m.Tut.DID and (big or m.run.act == 1 and m.run.stage == 1):      # 언제 누르는지 알려 준다. 약한 공격은 첫 전투에서만
		_str(p - Vector2(0, r + 12), "클릭!", 19 if big else 15, Color(1, 0.95, 0.6), f_bold, true)
	_str(p + Vector2(0, 11 if big else 9), "!", 30 if big else 25, Color(1, 0.9, 0.85) if big else c, f_bold, true)


# 마우스를 올린 적: 튕길 수 있으면 금색, 없으면 회색
func _flick_mark(cam: Camera3D, f: Fight) -> void:
	var u: Fight.Unit = m.flick_u if m.flick_u != null else m.flick_hover()
	if u == null and m.tut in [m.Tut.CLICK, m.Tut.TRY] and f.units[0].state == "wind":      # 튜토리얼: 누를 적을 먼저 가리킨다
		u = f.units[0]
	if u == null:
		return
	var on := f.can_flick(u)
	var c := GOLD if on else Color(0.6, 0.57, 0.53, 0.8)
	var pts := PackedVector2Array()
	for i in 33:
		pts.append(cam.unproject_position(Stage.at(u.pos + Vector2.from_angle(TAU * i / 32.0) * (u.def.radius + 0.45), 0.05)))
	overlay.draw_polyline(pts, Color(0, 0, 0, 0.7), 6.0, true)
	overlay.draw_polyline(pts, c, 3.0, true)
	var low := pts[0]
	for q in pts:
		if q.y > low.y:
			low = q
	_str(low + Vector2(0, 20), "튕기기 · %s" % flick_price(f) if on or f.flick_left() <= 0 else "조각이 모자란다 (%d)" % f.flick_cost(), 15, c, f_bold, true)


# ================================================================ 타이틀, 결과
func _title() -> void:
	menu = TitleMenu.new()
	center.add_child(menu)
	menu.setup()
	menu.chosen.connect(_chosen)


func _chosen(id: String) -> void:
	m.sfx.play("ui")
	match id:
		"start":
			m.act("play")
		"new_game":
			m.act("new_intro")
		"settings":
			show_settings()
		"credits":
			show_credits()
		"quit":
			m.act("quit")


func _result() -> void:
	var r: RunState = m.run
	var p := _panel()
	p.set_anchors_preset(Control.PRESET_CENTER_RIGHT)      # 쓰러진 병사를 가리지 않게 오른쪽에
	p.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	p.grow_vertical = Control.GROW_DIRECTION_BOTH
	p.offset_right = -40
	p.offset_left = -40
	p.custom_minimum_size.x = 500
	center.add_child(p)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 9)
	p.add_child(v)
	var won: bool = r.phase == "done"
	v.add_child(_label("%s 함께 문을 나섰다" % josa(r.name, "과", "와") if m.ending == "together" else ("혼자 문을 나섰다" if won else "%s의 불이 꺼졌다" % r.name), 34, GOLD if won else BAD, f_title))
	if not won:
		v.add_child(_label("%d막 %s에서 쓰러졌다%s" % [r.act, "보스전" if r.stage >= 5 else "일반전 %d" % r.stage, ". 마지막 일격: " + r.killed_by if r.killed_by != "" else ""], 17, INK, null, true))
	v.add_child(_label("이긴 전투 %d   남은 조각 %d" % [r.wins, r.shards], 16, DIM))
	var names := r.equip.filter(func(x): return x != "").map(func(x): return DB.item(x).name)
	v.add_child(_label("장비 | " + (", ".join(names) if not names.is_empty() else "없음"), 15, DIM, null, true))
	var bn := r.boons.map(func(x): return DB.boons[x].name)
	v.add_child(_label("가호 | " + (", ".join(bn) if not bn.is_empty() else "없음"), 15, DIM, null, true))
	for s in m.last_summary:
		v.add_child(_label("· " + s, 15, INK, null, true))
	v.add_child(_label("씨앗 %d" % r.seed_value, 13, DIM))
	var h := HBoxContainer.new()
	h.add_child(_button("다시 병사를 받는다", func(): m.act("new"), true, 19))
	h.add_child(_button("처음 화면으로", func(): m.act("title"), true, 19))
	v.add_child(h)


# ================================================================ 창 (설정, 도감, 이름, 일시정지)
func _open_modal(title: String, w := 560) -> VBoxContainer:
	_clear(modal)
	modal.visible = true
	if menu:
		menu.wake(false)
	var dim := ColorRect.new()
	dim.color = Color(0, 0, 0, 0.6)
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	modal.add_child(dim)
	var p := _panel(Color(0.05, 0.037, 0.032, 0.98))
	p.set_anchors_preset(Control.PRESET_CENTER)
	p.grow_horizontal = Control.GROW_DIRECTION_BOTH
	p.grow_vertical = Control.GROW_DIRECTION_BOTH
	p.custom_minimum_size.x = w
	modal.add_child(p)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 10)
	p.add_child(v)
	v.add_child(_label(title, 28, GOLD, f_title))
	return v


func close_modal() -> void:
	_clear(modal)
	modal.visible = false
	if menu:
		menu.wake(true)


func show_name() -> void:
	var v := _open_modal("이 병사의 이름은")
	var e := LineEdit.new()
	e.text = "잿불"
	e.max_length = 8
	e.add_theme_font_size_override("font_size", 24)
	v.add_child(e)
	var h := HBoxContainer.new()
	var ok := func():
		if modal.visible:
			var n := e.text.strip_edges()
			close_modal()
			m.act("name", n if n != "" else "잿불")
	h.add_child(_button("이렇게 부른다", ok, true, 19))
	h.add_child(_button("그냥 '잿불'", func():
		e.text = "잿불"
		ok.call(), true, 19))
	v.add_child(h)
	e.text_submitted.connect(func(_t): ok.call())
	e.grab_focus()
	e.select_all()


## 이름을 붙인 뒤: 이 병사가 끝까지 싸울 방식을 고른다
func show_tactic() -> void:
	var v := _open_modal("%s 어떻게 싸우나" % josa(m.run.name, "은", "는"), 640)
	v.add_child(_label("한 번 고르면 이번 판이 끝날 때까지 바꿀 수 없다. 보스전에서도 같다.", 15, DIM, null, true))
	for k in RunState.TACTICS:
		var b := _button(RunState.TACTICS[k], func():
			if modal.visible:
				close_modal()
				m.act("pick_tactic", k), true, 21)
		v.add_child(b)
		v.add_child(_label(TACTIC_TEXT[k], 14, DIM, null, true))


func show_pause() -> void:
	var v := _open_modal("멈춤", 420)
	v.add_child(_button("계속하기", func(): m.act("resume"), true, 20))
	v.add_child(_button("설정", func(): show_settings(true), true, 20))
	if m.mode == "table" and not m.busy:
		v.add_child(_button("튜토리얼 다시 보기", func(): m.act("tutorial"), true, 20))
	if m.can_skip():
		v.add_child(_button("연출 건너뛰기", func(): m.act("skip_scene"), true, 20))
	v.add_child(_button("저장하고 처음 화면으로", func(): m.act("title"), true, 20))
	if m.mode in ["fight", "boss"] and m.tut == m.Tut.OFF:
		v.add_child(_label("전투 중에 나가면 이 전투는 처음부터 다시 한다.", 14, DIM, null, true))


func show_settings(from_pause := false) -> void:
	var v := _open_modal("설정", 600)
	# 화면: 해상도, 전체화면
	var rh := HBoxContainer.new()
	var rl := _label("해상도", 17)
	rl.custom_minimum_size.x = 170
	rh.add_child(rl)
	var ob := OptionButton.new()
	ob.add_theme_font_size_override("font_size", 17)
	ob.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	for i in m.RESOLUTIONS.size():
		ob.add_item(String(m.RESOLUTIONS[i]).replace("x", " × "), i)
		if m.RESOLUTIONS[i] == m.opt["res"]:
			ob.select(i)
	ob.disabled = m.opt["fullscreen"]
	ob.item_selected.connect(func(i): m.set_opt("res", m.RESOLUTIONS[i]))
	rh.add_child(ob)
	v.add_child(rh)
	rh.visible = not m.web                     # 웹에서는 브라우저 창 크기를 따른다
	var qh := HBoxContainer.new()
	var ql := _label("화질", 17)
	ql.custom_minimum_size.x = 170
	qh.add_child(ql)
	var qb := OptionButton.new()
	qb.add_theme_font_size_override("font_size", 17)
	qb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	for k in m.QUALITY:
		qb.add_item(m.QUALITY[k])
		if k == m.opt["quality"]:
			qb.select(qb.item_count - 1)
	qb.item_selected.connect(func(i): m.set_opt("quality", m.QUALITY.keys()[i]))
	qh.add_child(qb)
	v.add_child(qh)
	var fs := CheckButton.new()
	fs.text = "전체화면"
	fs.add_theme_font_size_override("font_size", 17)
	if m.web:                                  # 브라우저에서 Esc 로 전체화면이 풀렸을 수 있다
		m.opt["fullscreen"] = DisplayServer.window_get_mode() == DisplayServer.WINDOW_MODE_FULLSCREEN
	fs.button_pressed = m.opt["fullscreen"]
	fs.toggled.connect(func(x):
		m.set_opt("fullscreen", x)
		ob.disabled = x)
	v.add_child(fs)
	for s in [["mouse", "마우스 감도", 0.2, 3.0], ["bright", "밝기", 0.6, 1.8], ["master", "전체 볼륨", 0.0, 1.0], ["sfx", "효과음", 0.0, 1.0], ["music", "음악", 0.0, 1.0]]:
		var h := HBoxContainer.new()
		var l := _label(s[1], 17)
		l.custom_minimum_size.x = 170
		h.add_child(l)
		var sl := HSlider.new()
		sl.min_value = s[2]
		sl.max_value = s[3]
		sl.step = 0.05
		sl.value = m.opt[s[0]]
		sl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		sl.custom_minimum_size.y = 30
		var n := _label("%d%%" % roundi(sl.value * 100), 16, DIM)
		n.custom_minimum_size.x = 56
		sl.value_changed.connect(func(x):
			n.text = "%d%%" % roundi(x * 100)
			m.set_opt(s[0], x))
		h.add_child(sl)
		h.add_child(n)
		v.add_child(h)
	for s in [["shake", "화면 흔들림"], ["bob", "머리 흔들림"], ["subtitle", "자막"], ["show_fps", "초당 프레임 표시"]]:
		var c := CheckButton.new()
		c.text = s[1]
		c.add_theme_font_size_override("font_size", 17)
		c.button_pressed = m.opt[s[0]]
		c.toggled.connect(func(x): m.set_opt(s[0], x))
		v.add_child(c)
	v.add_child(_button("닫기", func():
		if from_pause:
			show_pause()
		else:
			close_modal(), true, 19))


func show_credits() -> void:
	var v := _open_modal("제작진", 560)
	for c in CREDITS:
		v.add_child(_label(c[0], 15, DIM, f_bold))
		v.add_child(_label(c[1], 19, INK, null, true))
	v.add_child(_button("닫기", close_modal, true, 19))


const CODEX := ["아이템", "시너지", "몬스터", "기록"]
const UNSEEN := "아직 한 번도 보지 못했다."


# 도감: 그림, 이름, 시너지만 보이고 설명은 마우스를 올리면 뜬다. 한 번도 못 본 것은 ??? 로 남는다
func show_codex(tab := 0) -> void:
	var v := _open_modal("도감", 940)
	var top := HBoxContainer.new()
	for i in CODEX.size():
		var b := _button(CODEX[i], func(): show_codex(i), true, 17)
		b.toggle_mode = true
		b.button_pressed = i == tab
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		top.add_child(b)
	v.add_child(top)
	var sc := ScrollContainer.new()
	sc.custom_minimum_size.y = 440
	sc.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	v.add_child(sc)
	var box := VBoxContainer.new()
	box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	sc.add_child(box)
	var me: Dictionary = m.meta
	match tab:
		0:
			var seen: Dictionary = me["items"].duplicate()
			if m.run != null:                  # 지금 눈앞에 놓인 것도 본 것이다
				seen.merge(m.run.seen_items)
			box.add_child(_label("본 아이템  %d / %d" % [DB.items.keys().filter(func(x): return seen.has(x)).size(), DB.items.size()], 17, GOLD, f_bold))
			var g := _grid(box, 7)
			for r in RARITY:
				for id in DB.items:
					var it := DB.item(id)
					if it.rarity == r:
						g.add_child(_tile("items", id, it.name, RARITY[r], _trait_names(id), _item_tip(id)) if seen.has(id) else _tile("", "", "???", DIM, "", UNSEEN))
		1:
			for k in Traits.LIST:
				if k == "king" and not me["items"].has(RunState.KING):
					continue
				box.add_child(_label(Traits.LIST[k]["name"], 16, Traits.LIST[k]["color"], f_bold))
				for t in Traits.LIST[k]["tiers"]:
					box.add_child(_label("%d개 | %s" % [t["n"], t["desc"]], 15, INK, null, true))
		2:
			var ids := DB.enemies.keys().filter(func(x): return x != "knot")
			box.add_child(_label("마주친 몬스터  %d / %d" % [ids.filter(func(x): return me["enemies"].has(x)).size(), ids.size()], 17, GOLD, f_bold))
			var g := _grid(box, 7)
			for id in ids:
				var d := DB.enemy(id)
				g.add_child(_tile("enemies", id, d.name, INK, "", d.name + "\n" + _fold(d.behavior)) if me["enemies"].has(id) else _tile("", "", "???", DIM, "", UNSEEN))
		3:
			if not me["duos"].is_empty():      # 찾아낸 것만. 몇 개가 더 있는지도 적지 않는다
				box.add_child(_label("찾아낸 숨은 조합", 17, GOLD, f_bold))
				for id in me["duos"]:
					var st := RunState.set_def(id)
					if not st.is_empty():
						box.add_child(_label("%s (%s + %s) | %s" % [st["name"], DB.item(st["items"][0]).name, DB.item(st["items"][1]).name, st["desc"]], 15, INK, null, true))
			box.add_child(_label("들은 말  %d" % me["lines"].size(), 17, GOLD, f_bold))
			for s in me["lines"]:
				box.add_child(_label("\"%s\"" % s, 15, INK, null, true))
	v.add_child(_button("닫기", close_modal, true, 19))


func _grid(box: VBoxContainer, n: int) -> GridContainer:
	var g := GridContainer.new()
	g.columns = n
	g.add_theme_constant_override("h_separation", 8)
	g.add_theme_constant_override("v_separation", 8)
	box.add_child(g)
	return g


func _tile(dir: String, id: String, title: String, c: Color, sub: String, tip: String) -> Control:
	var p := _panel(Color(0.1, 0.07, 0.06, 0.9) if dir != "" else Color(0.03, 0.025, 0.025, 0.9))
	p.custom_minimum_size = Vector2(120, 150)
	p.tooltip_text = tip
	p.mouse_filter = Control.MOUSE_FILTER_PASS     # 휠은 목록으로 넘긴다
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 2)
	v.mouse_filter = Control.MOUSE_FILTER_IGNORE
	p.add_child(v)
	if dir != "":
		var t := _item_pic(id) if dir == "items" else _pic(icon(dir, id))
		t.custom_minimum_size = Vector2(0, 76)
		v.add_child(t)
	else:
		v.alignment = BoxContainer.ALIGNMENT_CENTER
	for q in [[title, 14 if dir != "" else 24, c, f_bold], [sub, 12, GOLD, null]]:
		if q[0] == "":
			continue
		var l := _label(q[0], q[1], q[2], q[3], true)
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		l.mouse_filter = Control.MOUSE_FILTER_IGNORE
		v.add_child(l)
	return p


# ================================================================ 직접 그리는 것
func _hp_bar(p: Vector2, w: float, h: float, a: float, c: Color) -> void:
	overlay.draw_rect(Rect2(p - Vector2(2, 2), Vector2(w + 4, h + 4)), Color(0, 0, 0, 0.75))
	overlay.draw_rect(Rect2(p, Vector2(w, h)), Color(0.12, 0.08, 0.07, 0.9))
	overlay.draw_rect(Rect2(p, Vector2(w * clampf(a, 0.0, 1.0), h)), c)


func _str(p: Vector2, s: String, size: int, c: Color, font: Font = null, centered := false) -> void:
	var f := font if font else f_bold
	if centered:
		p.x -= f.get_string_size(s, HORIZONTAL_ALIGNMENT_LEFT, -1, size).x * 0.5
	overlay.draw_string_outline(f, p, s, HORIZONTAL_ALIGNMENT_LEFT, -1, size, 5, Color(0, 0, 0, 0.85))
	overlay.draw_string(f, p, s, HORIZONTAL_ALIGNMENT_LEFT, -1, size, c)


# 오른쪽 아래의 고리: 스페이스를 누르고 있는 만큼 위에서부터 시계 방향으로 채워진다
func _draw_ring() -> void:
	var c := ring.size - Vector2(62, 62)
	var a: float = clampf(m.skip_hold / m.SKIP_SEC, 0.0, 1.0)
	var on := 1.0 if a > 0.0 else 0.45
	ring.draw_arc(c, 24.0, 0.0, TAU, 64, Color(1, 0.92, 0.8, 0.22 * on), 9.0, true)
	if a > 0.0:
		ring.draw_arc(c, 24.0, -PI * 0.5, -PI * 0.5 + TAU * a, maxi(3, ceili(64 * a)), Color(1.0, 0.8, 0.45), 9.0, true)
	var s := "스페이스를 길게 눌러 건너뛰기"
	var w := f_text.get_string_size(s, HORIZONTAL_ALIGNMENT_LEFT, -1, 15).x
	ring.draw_string(f_text, c + Vector2(-44.0 - w, 5), s, HORIZONTAL_ALIGNMENT_LEFT, -1, 15, Color(1, 0.92, 0.8, 0.8 * on))


func _draw_overlay() -> void:
	if m == null:
		return
	var sz := overlay.size
	if m.opt["show_fps"]:
		_str(Vector2(sz.x * 0.5, 20), "%d fps" % Engine.get_frames_per_second(), 15, INK, f_bold, true)
	if m.free_mouse() and not m.paused:
		_str(Vector2(sz.x * 0.5, sz.y * 0.56), "화면을 클릭하면 마우스로 둘러볼 수 있다", 21, Color(1, 0.92, 0.78), f_bold, true)
	if hint != "":
		_str(Vector2(sz.x * 0.5, sz.y * 0.64), hint, 21, Color(1, 0.92, 0.78), f_bold, true)
	if m.mode == "walk":
		overlay.draw_circle(sz * 0.5, 2.0, Color(1, 1, 1, 0.55))
	var f: Fight = m.fight
	if f == null:
		return
	if m.mode == "boss" and m.run.pact:        # 거래로 내준 왼쪽 눈: 시야의 왼쪽 절반이 어둡다
		_one_eye(sz)
	if m.mode == "fight":
		var cam: Camera3D = m.stage.cam
		for u in f.units:
			if not u.alive() or u.state == "enter" or u.def.fixed:
				continue
			var q := Stage.at(u.pos, 2.25 * u.def.size)
			if cam.is_position_behind(q):
				continue
			var s := cam.unproject_position(q)
			_hp_bar(s - Vector2(26, 0), 52, 5, float(u.hp) / u.max_hp, Color(0.8, 0.15, 0.1))
			_marks(s + Vector2(30, 7), u, f, 13)
			if u.state == "wind":
				_warn(s, u)
			if u.stun > 0.0:
				_str(s - Vector2(0, 8), "기절", 13, Color(1, 0.95, 0.55), f_bold, true)
			elif u.state == "open":
				_str(s - Vector2(0, 8), "빈틈", 13, GOLD, f_bold, true)
		_flick_mark(cam, f)
		var hs := cam.unproject_position(Stage.at(f.pos + Vector2(0, 0.9), 0.0))
		_hp_bar(hs - Vector2(34, 0), 68, 7, float(f.hp) / f.max_hp, Color(0.35, 0.85, 0.4) if f.hp > f.max_hp * 0.35 else Color(0.95, 0.55, 0.15))
		_str(hs + Vector2(0, 21), "%d%s" % [f.hp, " +%d" % f.ward if f.ward > 0 else ""], 15, INK, f_bold, true)
		_effects(Vector2(24, sz.y - 40), f)
		if f.tactic != "":
			_str(Vector2(24, sz.y - 66), "전술 %s" % RunState.TACTICS[f.tactic], 15, GOLD, f_bold)
	elif m.mode in ["boss", "practice"]:
		_boss_hud(sz, f)


# 적에게 쌓인 것: 출혈 (터지는 자리까지), 독, 화상, 냉기
func _marks(p: Vector2, u: Fight.Unit, f: Fight, size: int) -> void:
	var out := []
	if u.bleed > 0:
		out.append(["%d/%d" % [u.bleed, f.bleed_at(u.bleed >= f.bleed_at())], Color(1, 0.2, 0.15)])
	if u.poison > 0.0:
		out.append(["독", Color(0.5, 0.9, 0.25)])
	if u.burn > 0:
		out.append(["%d" % u.burn, Color(1, 0.6, 0.15)])
	if u.fast > 0.0:
		out.append(["재촉", Color(1, 0.4, 0.25)])
	if u.ice > 0.0:
		out.append(["빙결", Color(0.6, 0.88, 1)])
	elif u.chill > 0:
		out.append(["%d" % u.chill, Color(0.6, 0.85, 1)])
	for o in out:
		overlay.draw_circle(p + Vector2(4, -size * 0.35), size * 0.3, Color(0, 0, 0, 0.8))
		overlay.draw_circle(p + Vector2(4, -size * 0.35), size * 0.22, o[1])
		_str(p + Vector2(size * 0.75, 0), o[0], size, o[1])
		p.x += size * 1.1 + f_bold.get_string_size(o[0], HORIZONTAL_ALIGNMENT_LEFT, -1, size).x + 4


# 핵심 장비가 발동까지 얼마나 남았는가
func _effects(p: Vector2, f: Fight) -> void:
	var x := p.x
	var out := []
	if f.has.has("bell"):
		out.append(["종", int(f.cnt["block"]) % int(f.has["bell"]["every"]), int(f.has["bell"]["every"]), Color(1, 0.8, 0.35)])
	if f.has.has("king"):
		out.append(["왕" if not f.king else "왕이 깨어났다", int(f.has["king"]["turns"]) if f.king else f.turns, int(f.has["king"]["turns"]), Color(1, 0.8, 0.2)])
	if f.x["bolt_dmg"] > 0:
		out.append(["벼락", int(f.cnt["hit"]) % f.bolt_every(), f.bolt_every(), Color(0.75, 0.8, 1)])
	if f.echo_every() > 0:
		out.append(["태엽", int(f.cnt["hit"]) % f.echo_every(), f.echo_every(), Color(0.9, 0.72, 0.4)])
	if f.x["soul"] > 0 or f.x["soul_start"] > 0:
		out.append(["영혼", f.soul, maxi(Fight.SOUL_MAX, f.soul), Color(0.55, 0.85, 0.7)])
	if f.has.has("combo"):
		out.append(["못", int(f.cnt["combo"]), int(f.has["combo"]["max"]), Color(0.8, 0.8, 0.85)])
	if f.boons.has("patience"):
		out.append(["인내", 0 if f.cnt["patience"] else 1, 1, Color(0.5, 0.75, 1)])
	if f.boons.has("silence"):
		out.append(["침묵", int(f.silence), 1, Color(0.75, 0.6, 1)])
	if f.boons.has("revenge"):
		out.append(["복수", int(f.revenge_t > 0.0), 1, Color(1, 0.35, 0.15)])
	for o in out:
		_str(Vector2(x, p.y), o[0], 15, o[3])
		x += f_bold.get_string_size(o[0], HORIZONTAL_ALIGNMENT_LEFT, -1, 15).x + 8
		for i in o[2]:
			overlay.draw_circle(Vector2(x + 5, p.y - 5), 6.0, Color(0, 0, 0, 0.8))
			overlay.draw_circle(Vector2(x + 5, p.y - 5), 4.5, o[3] if i < o[1] else Color(0.2, 0.17, 0.15))
			x += 14
		x += 14


func _boss_hud(sz: Vector2, f: Fight) -> void:
	# 병사 체력과 회피
	# 투구 테두리에 가리지 않게 안쪽으로, 크게
	var p := Vector2(72, sz.y - 118)
	_str(p + Vector2(0, -10), m.run.name, 22, Color(0.95, 0.88, 0.75), f_title)
	_hp_bar(p, 380, 30, float(f.hp) / f.max_hp, Color(0.35, 0.8, 0.4) if f.hp > f.max_hp * 0.35 else Color(0.95, 0.45, 0.15))
	_str(p + Vector2(190, 23), "%d / %d%s" % [f.hp, f.max_hp, "  +%d" % f.ward if f.ward > 0 else ""], 24, Color.WHITE, f_bold, true)
	var c := p + Vector2(420, 15)
	if f.can_roll():
		overlay.draw_circle(c, 21, Color(0, 0, 0, 0.7))
		var k := 1.0 - f.dodge_cd / maxf(f.dodge_max_now(), 0.01)
		overlay.draw_arc(c, 17, -PI / 2, -PI / 2 + TAU * k, 32, Color(0.6, 0.85, 1) if k >= 1.0 else Color(0.4, 0.5, 0.6), 5.0, true)
		_str(c + Vector2(28, 8), "회피", 20, INK if k >= 1.0 else DIM)
	elif f.tactic != "":
		_str(c + Vector2(-14, 8), RunState.TACTICS[f.tactic], 20, GOLD, f_bold)
	_effects(Vector2(72, sz.y - 62), f)
	# 조준점: 닿는 거리에 들어오면 밝아진다
	var mid := sz * 0.5
	var tg := f.target_at(f.face)
	overlay.draw_arc(mid, 6 if tg == null else 9, 0, TAU, 20, Color(1, 1, 1, 0.45) if tg == null else Color(1, 0.7, 0.3, 0.95), 1.5, true)
	if m.mode == "practice":
		var y := 176.0
		overlay.draw_rect(Rect2(64, y - 62, 356, 210), Color(0.02, 0.015, 0.015, 0.72))
		_str(Vector2(80, y - 34), "움직여 본다. 아직 아무것도 나오지 않는다", 17, GOLD)
		for q in [["move", "WASD 이동"], ["attack", "왼쪽 클릭 공격"], ["block", "오른쪽 클릭 방어"], ["parry", "F 패링 (왼팔의 방패로 쳐낸다)"], ["dodge", "Space 회피"]]:
			if q[0] == "dodge" and not f.can_roll():
				continue
			var done: bool = m.tried.has(q[0])
			_str(Vector2(80, y), q[1] + ("  완료" if done else ""), 17, GOOD if done else INK)
			y += 26
		_str(Vector2(80, y + 8), "Enter: 준비됐다", 16, DIM)
		return
	for u in f.units:
		if not u.def.boss:
			continue
		if u.link != null:                     # 몸의 다른 부분: 막대는 본체 하나, 화살표만
			if u.alive():
				_arrow(sz, f, u.pos, u.state == "wind")
			continue
		var w := minf(620.0, sz.x * 0.55)
		var b := Vector2((sz.x - w) * 0.5, 52)
		var title := u.name + ("   %d / %d 페이지" % [u.phase, u.def.phases.size() + 1] if not u.def.phases.is_empty() else "")
		_str(Vector2(sz.x * 0.5, 42), title, 28, Color(1, 0.75, 0.55), f_title, true)
		_hp_bar(b, w, 20, float(u.hp) / u.max_hp, Color(0.78, 0.1, 0.07))
		for ph in u.def.phases:                # 페이지가 바뀌는 자리
			overlay.draw_line(b + Vector2(w * ph, -3), b + Vector2(w * ph, 23), Color(1, 0.85, 0.5, 0.9), 3.0)
		_str(Vector2(sz.x * 0.5, b.y + 16), "%d / %d" % [maxi(0, u.hp), u.max_hp], 17, Color.WHITE, f_bold, true)
		if not u.alive():
			continue
		for i in Fight.POSTURE:                # 자세: 패링할 때마다 하나씩 금이 간다
			var q := Vector2(sz.x * 0.5 + (i - (Fight.POSTURE - 1) * 0.5) * 30.0, 112)
			var on: bool = i < u.posture or f.riposte != null
			overlay.draw_colored_polygon(PackedVector2Array([q + Vector2(0, -8), q + Vector2(11, 0), q + Vector2(0, 8), q + Vector2(-11, 0)]), Color(1, 0.75, 0.25) if on else Color(0, 0, 0, 0.6))
			overlay.draw_polyline(PackedVector2Array([q + Vector2(0, -8), q + Vector2(11, 0), q + Vector2(0, 8), q + Vector2(-11, 0), q + Vector2(0, -8)]), Color(1, 0.8, 0.4, 0.9), 1.5, true)
		if f.riposte != null:
			_str(sz * 0.5 + Vector2(0, 84), "왼쪽 클릭: 치명 일격" if f.target_at(f.face) != null else "다가가서 치명 일격", 20, Color(1, 0.8, 0.35), f_bold, true)
		_marks(b + Vector2(w + 12, 17), u, f, 18)
		var gap := maxf(0.0, u.pos.distance_to(f.pos) - u.def.radius)
		_str(Vector2(sz.x * 0.5, 96), "%.1f보" % gap + ("  닿는다" if gap <= Fight.REACH else ""), 17, GOLD if gap <= Fight.REACH else DIM, f_bold, true)
		# 시야 밖의 위협: 어느 쪽인지 화살표로
		_arrow(sz, f, u.pos, u.state == "wind")


func _one_eye(sz: Vector2) -> void:
	var a := sz.x * 0.44
	var b := sz.x * 0.54
	overlay.draw_rect(Rect2(0, 0, a, sz.y), Color(0, 0, 0, 1))
	var dark := Color(0, 0, 0, 1)
	var clear := Color(0, 0, 0, 0)
	overlay.draw_polygon(PackedVector2Array([Vector2(a, 0), Vector2(b, 0), Vector2(b, sz.y), Vector2(a, sz.y)]),
		PackedColorArray([dark, clear, clear, dark]))


func _arrow(sz: Vector2, f: Fight, at: Vector2, hot: bool) -> void:
	var a := f.face.angle_to(at - f.pos)
	if absf(a) < deg_to_rad(38):
		return
	var s := 1.0 if a > 0.0 else -1.0
	var p := Vector2(sz.x * 0.5 + s * sz.x * 0.33, sz.y * 0.5)
	var c := Color(1, 0.3, 0.15, 0.95) if hot else Color(1, 0.85, 0.6, 0.45)
	overlay.draw_colored_polygon(PackedVector2Array([p + Vector2(s * 22, 0), p + Vector2(-s * 6, -16), p + Vector2(-s * 6, 16)]), c)
