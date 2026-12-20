extends Node2D
## 청수탕: 마지막 마감 - 횡스크롤 손전등 공포게임
## 마감 알바생 수아가 정전된 목욕탕에서 마감 체크리스트를 끝내며 진실에 다가간다.
## 손님 귀신들은 손전등 빛이 닿는 동안에만 멈춘다.

const PlayerScript := preload("res://scripts/player.gd")
const MonsterScript := preload("res://scripts/monster.gd")

# 도망 엔딩을 볼 때마다 1씩 늘어난다 (게임을 다시 시작해도 유지, 프로그램을 끄면 초기화)
static var loop_count := 0

# ---------------------------------------------------------------- 구역 데이터
# 모든 구역은 왼쪽(x=14)에서 들어온다. exit: 다음 구역으로 가는 문 위치.
# objs: 상호작용 물체 {kind, x, hold(누르고 있는 시간)}
# spawns: 시간이 지나면 들어온 문으로 귀신이 들어온다 {delay, speed}
const ZONES := [
	{"name": "카운터", "theme": "lobby", "len": 470, "exit": 456, "steam": false,
		"objs": [{"kind": "ledger", "x": 230, "hold": 1.0}, {"kind": "note", "x": 150, "hold": 0.3}],
		"battery": 360, "spawns": []},
	{"name": "남탕 탈의실", "theme": "locker", "len": 780, "exit": 766, "steam": false,
		"objs": [{"kind": "basket", "x": 70, "hold": 0.4}, {"kind": "mirror", "x": 600, "hold": 0.4}],
		"lockers": [150, 480], "battery": 540, "spawns": [{"delay": 12.0, "speed": 54.0}]},
	{"name": "온탕 · 냉탕", "theme": "bath", "len": 940, "exit": 926, "steam": true,
		"objs": [{"kind": "fan", "x": 80, "hold": 0.5}, {"kind": "valve_hot", "x": 270, "hold": 1.5},
			{"kind": "valve_cold", "x": 660, "hold": 1.5}, {"kind": "bed", "x": 800, "hold": 0.5}],
		"shower": [390, 510], "battery": 450, "spawns": [{"delay": 16.0, "speed": 56.0}]},
	{"name": "사우나", "theme": "sauna", "len": 520, "exit": 14, "steam": true,
		"objs": [{"kind": "hourglass", "x": 280, "hold": 0.4}, {"kind": "paper", "x": 480, "hold": 0.8}],
		"battery": -1, "spawns": [], "timer": 40.0},
	{"name": "보일러실", "theme": "boiler", "len": 660, "exit": -1, "steam": false,
		"objs": [{"kind": "clock", "x": 300, "hold": 0.3}, {"kind": "boiler", "x": 560, "hold": 2.5}],
		"battery": 200, "spawns": [{"delay": 5.0, "speed": 60.0}, {"delay": 20.0, "speed": 64.0}]},
	{"name": "탈의실", "theme": "final", "len": 660, "exit": 640, "steam": false,
		"objs": [{"kind": "lockdoor", "x": 330, "hold": 1.2}],
		"battery": 120, "spawns": [{"delay": 6.0, "speed": 58.0}]},
]

const TASKS := ["ledger", "locker", "drain", "sauna", "boiler"]
const TASK_NAMES := {"ledger": "카운터 장부 정리", "locker": "탈의실 사물함 확인", "drain": "탕 물 빼기",
	"sauna": "사우나 점검", "boiler": "보일러 끄기"}

const ZOOM := 4.0
const WALK_SPEED := 52.0
const RUN_SPEED := 92.0
const BACKPEDAL := 0.6
const FLASH_RANGE := 150.0
const FLASH_HALF_ANGLE := 0.36
const STEAM_RANGE := 85.0          # 김이 서린 곳: 짧고
const STEAM_HALF_ANGLE := 0.62     # 넓게 퍼진다
const BATTERY_DRAIN := 2.2
const BATTERY_PICKUP := 35.0
const CATCH_DIST := 6.0
const CEIL_Y := -72.0
const REDEEM_TIME := 2.0

const WHISPERS := ["문 열어...", "불 좀 비춰 줘...", "너 거기 있는 거 알아.", "수아야...", "왜 잠갔어?", "뜨거워... 뜨거워...", "나가게 해 줘."]
const THANKS := ["...밝다.", "...이제 보여.", "...고마워.", "...집에 갈 수 있겠다."]

enum State { TITLE, STORY, PLAYING, TRANSITION, END, LOST }
var state: int = State.TITLE

var zone_i := 0
var zone: Dictionary
var zone_len := 470.0
var exit_x := 0.0
var battery := 100.0
var stamina := 100.0
var flashlight_on := true
var flicker_off := false
var elapsed := 0.0
var zone_time := 0.0
var use_mouse := false
var tasks := {}
var drained := 0
var pieces := 0
var fan_on := false
var locker_target := 17
var sauna_timer := -1.0
var truth_known := false
var door_opened := false
var emerge_left := 0
var _cp := {}                 # 구역 시작 시점 저장 (재도전용)

var player: PlayerScript
var flashlight: PointLight2D
var cone_tex: Texture2D
var steam_tex: Texture2D
var cam: Camera2D
var level: Node2D
var bg: Node2D
var steam_node: Node2D
var monsters: Array = []
var pending_spawns: Array = []
var objs: Array = []
var pickups: Array = []
var lamps: Array = []
var lockers: Array = []

var _flicker_t := 0.0
var _heart_t := 0.0
var _step_t := 0.0
var _msg_t := 0.0
var _whisper_t := 4.0
var _hold_t := 0.0
var _emerge_t := 0.0
var _was_lit := {}
var _story_pages: Array = []
var _story_i := 0
var _story_done: Callable
var _shake := 0.0
var _danger := 0.0
var _amb_t := 8.0
var _mirror_t := 0.0
var _mirror_armed := true
var _scare_t := 0.0
var _type_chars := 0.0

# UI
var ui_font: SystemFont
var zone_label: Label
var battery_label: Label
var battery_bar: ProgressBar
var stamina_bar: ProgressBar
var checklist_label: Label
var timer_label: Label
var prompt_label: Label
var hold_bar: ProgressBar
var msg_label: Label
var whisper_label: Label
var overlay: ColorRect
var overlay_label: Label
var fade: ColorRect
var flash_rect: ColorRect
var post_fx: ColorRect
var scare_rect: TextureRect

var sfx := {}
var ambient_player: AudioStreamPlayer


func _ready() -> void:
	randomize()
	for t in TASKS:
		tasks[t] = false
	_setup_input()

	var dark := CanvasModulate.new()
	dark.color = Color(0.07, 0.07, 0.09)
	add_child(dark)
	level = Node2D.new()
	add_child(level)

	player = PlayerScript.new()
	player.z_index = 2
	add_child(player)
	cone_tex = _make_cone_texture(256, FLASH_HALF_ANGLE)
	steam_tex = _make_cone_texture(256, STEAM_HALF_ANGLE)
	flashlight = PointLight2D.new()
	flashlight.texture = cone_tex
	flashlight.energy = 1.5
	flashlight.color = Color(1.0, 0.95, 0.8)
	add_child(flashlight)
	var glow := PointLight2D.new()
	glow.texture = _make_radial_texture(64)
	glow.texture_scale = 0.9
	glow.energy = 0.35
	glow.position = Vector2(0, -12)
	player.add_child(glow)

	cam = Camera2D.new()
	cam.zoom = Vector2(ZOOM, ZOOM)
	cam.position_smoothing_enabled = true
	cam.position_smoothing_speed = 6.0
	add_child(cam)
	cam.make_current()

	ui_font = SystemFont.new()
	ui_font.font_names = PackedStringArray(["Malgun Gothic", "맑은 고딕", "Apple SD Gothic Neo",
		"Noto Sans CJK KR", "Noto Sans KR", "NanumGothic", "sans-serif"])
	_build_ui()
	_setup_sounds()
	_build_zone(0)
	_show_title()


# ---------------------------------------------------------------- 입력
func _setup_input() -> void:
	_add_keys("move_left", [KEY_A, KEY_LEFT])
	_add_keys("move_right", [KEY_D, KEY_RIGHT])
	_add_keys("interact", [KEY_W, KEY_UP, KEY_E])
	_add_keys("run", [KEY_SHIFT])
	_add_keys("toggle_light", [KEY_F])
	_add_keys("aim_back", [KEY_Q])
	_add_keys("restart", [KEY_R])
	_add_keys("start", [KEY_SPACE, KEY_ENTER])
	var mb := InputEventMouseButton.new()
	mb.button_index = MOUSE_BUTTON_LEFT
	InputMap.action_add_event("toggle_light", mb)


func _add_keys(action: String, keys: Array) -> void:
	if not InputMap.has_action(action):
		InputMap.add_action(action)
	for k in keys:
		var ev := InputEventKey.new()
		ev.physical_keycode = k
		InputMap.action_add_event(action, ev)


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventMouseMotion:
		use_mouse = true
	if event.is_action_pressed("restart"):
		get_tree().reload_current_scene()
		return
	if event is InputEventKey and event.pressed and event.physical_keycode == KEY_ESCAPE:
		get_tree().quit()
		return
	var advance := event.is_action_pressed("start") or event.is_action_pressed("toggle_light")
	match state:
		State.TITLE:
			if advance:
				_story(_intro_pages(), _begin_play)
		State.STORY:
			if advance:
				_next_page()
		State.PLAYING:
			if event.is_action_pressed("toggle_light") and battery > 0.0:
				flashlight_on = not flashlight_on
				play_sfx("click")
		State.LOST:
			if event.is_action_pressed("start"):
				_retry_zone()
		State.END:
			if event.is_action_pressed("start"):
				get_tree().reload_current_scene()


# ---------------------------------------------------------------- 이야기 화면
func _intro_pages() -> Array:
	var first := "청수탕. 동네에서 제일 오래된 목욕탕.\n나는 이곳의 마감 알바생, 수아다."
	if loop_count > 0:
		first = "청수탕. 오늘도 마감 시간이다.\n...왜인지 아까도 이 장부를 본 것 같다."
	return [first,
		"카운터에 사장님 쪽지가 붙어 있다.\n\n'자정 넘으면 불 끄고, 탕에 누가 있어도 말 걸지 마.'",
		"11시 47분.\n보일러실 쪽에서 '쿵' 하는 소리와 함께 불이 전부 나갔다.\n\n손전등 하나로 마감 체크리스트를 끝내고 나가야 한다."]


func _story(pages: Array, done: Callable) -> void:
	state = State.STORY
	player.walking = false
	_story_pages = pages
	_story_i = 0
	_story_done = done
	_show_overlay(pages[0] + "\n\n\n[Space] 계속")
	_type_chars = 0.0
	overlay_label.visible_characters = 0


func _next_page() -> void:
	# 글자가 다 나오기 전이면 먼저 전부 보여 준다
	if overlay_label.visible_characters != -1 and overlay_label.visible_characters < overlay_label.get_total_character_count():
		overlay_label.visible_characters = -1
		return
	_story_i += 1
	if _story_i < _story_pages.size():
		play_sfx("step", -10.0)
		_show_overlay(_story_pages[_story_i] + "\n\n\n[Space] 계속")
		_type_chars = 0.0
		overlay_label.visible_characters = 0
	else:
		overlay.visible = false
		_story_done.call()


func _begin_play() -> void:
	state = State.PLAYING
	show_message("마감 시작. 먼저 카운터 장부부터 정리하자.", 4.0)


# ---------------------------------------------------------------- 구역 만들기
func _build_zone(i: int) -> void:
	zone_i = i
	zone = ZONES[i]
	zone_len = zone["len"]
	exit_x = zone["exit"]
	for c in level.get_children():
		c.queue_free()
	monsters.clear()
	pending_spawns.clear()
	objs.clear()
	pickups.clear()
	lamps.clear()
	lockers.clear()
	_was_lit.clear()
	zone_time = 0.0
	_hold_t = 0.0
	fan_on = false
	sauna_timer = -1.0
	emerge_left = 0

	for o in zone["objs"]:
		var d: Dictionary = o.duplicate()
		d["done"] = false
		objs.append(d)
	if zone.has("lockers"):
		locker_target = 11 + randi() % 12
		var lx: float = zone["lockers"][0]
		for n in 12:
			lockers.append({"x": lx + n * 28.0, "num": 11 + n, "done": false})
		for l in lockers:
			objs.append({"kind": "locker", "x": l["x"], "hold": 0.6, "done": false, "num": l["num"]})
	if zone["battery"] > 0:
		_spawn_pickup(zone["battery"])

	bg = Node2D.new()
	bg.z_index = -5
	level.add_child(bg)
	bg.draw.connect(_draw_zone.bind(bg))

	# 조명
	if zone["theme"] == "boiler":
		var red := PointLight2D.new()
		red.texture = _make_radial_texture(128)
		red.texture_scale = 2.0
		red.energy = 0.7
		red.color = Color(1.0, 0.3, 0.1)
		red.position = Vector2(560, -24)
		red.set_meta("flicker", false)
		level.add_child(red)
		lamps.append(red)
	else:
		var x := 60.0
		while x < zone_len - 30.0:
			var roll := randf()
			if roll > 0.25:
				var l := PointLight2D.new()
				l.texture = _make_radial_texture(64)
				l.texture_scale = 1.6
				l.energy = 0.4
				l.color = Color(1.0, 0.85, 0.6) if zone["theme"] in ["sauna", "lobby"] else Color(0.8, 0.9, 1.0)
				l.position = Vector2(x, CEIL_Y + 6)
				l.set_meta("flicker", roll < 0.55)
				level.add_child(l)
				lamps.append(l)
			x += randf_range(80.0, 120.0)

	# 김(수증기)
	steam_node = null
	if zone["steam"]:
		steam_node = Node2D.new()
		steam_node.z_index = 4
		level.add_child(steam_node)
		var puffs := []
		for k in int(zone_len / 12):
			puffs.append(Vector3(randf() * zone_len, randf_range(-56, -12), randf_range(7, 14)))
		steam_node.set_meta("puffs", puffs)
		steam_node.draw.connect(_draw_steam.bind(steam_node))

	# 귀신 예약
	for s in zone["spawns"]:
		pending_spawns.append({"x": 14.0, "delay": s["delay"], "speed": s["speed"]})
	if zone["theme"] in ["locker", "final"]:
		for k in loop_count:
			pending_spawns.append({"x": 14.0, "delay": 24.0 + k * 9.0, "speed": 60.0})
	if zone["theme"] == "sauna":
		var b = _spawn_monster(120.0, 62.0)
		b.dormant = true
		sauna_timer = zone["timer"]

	player.position = Vector2(26, 0)
	player.facing = 1
	cam.limit_left = -40
	cam.limit_right = int(zone_len) + 40
	cam.position = Vector2(player.position.x, -40)
	cam.reset_smoothing()
	zone_label.text = zone["name"]

	_cp = {"pieces": pieces, "tasks": tasks.duplicate(), "drained": drained, "battery": battery}


func _retry_zone() -> void:
	pieces = _cp["pieces"]
	tasks = _cp["tasks"].duplicate()
	drained = _cp["drained"]
	battery = maxf(_cp["battery"], 60.0)
	flashlight_on = true
	door_opened = false
	overlay.visible = false
	_build_zone(zone_i)
	ambient_player.play()
	state = State.PLAYING
	show_message("%s. 다시." % zone["name"], 2.0)


func _spawn_monster(x: float, spd: float):
	var m := MonsterScript.new()
	m.main = self
	m.speed = spd
	m.position = Vector2(x, 0)
	m.z_index = 1
	if door_opened:
		m.redeemable = true
	level.add_child(m)
	m.appear()
	monsters.append(m)
	return m


func _spawn_pickup(x: float) -> void:
	var p := Node2D.new()
	p.position = Vector2(x, -2)
	level.add_child(p)
	p.draw.connect(func():
		p.draw_rect(Rect2(-2, -5, 4, 5), Color(0.2, 0.85, 0.35))
		p.draw_rect(Rect2(-1, -6, 2, 1), Color(0.8, 0.8, 0.8)))
	var l := PointLight2D.new()
	l.texture = _make_radial_texture(32)
	l.texture_scale = 0.6
	l.energy = 0.6
	l.color = Color(0.3, 1.0, 0.4)
	l.position = Vector2(0, -3)
	p.add_child(l)
	pickups.append(p)


# ---------------------------------------------------------------- 그리기
func _txt(c: CanvasItem, pos: Vector2, s: String, size: int, col: Color, w: float = -1) -> void:
	c.draw_string(ui_font, pos, s, HORIZONTAL_ALIGNMENT_CENTER if w > 0 else HORIZONTAL_ALIGNMENT_LEFT, w, size, col)


func _draw_zone(c: Node2D) -> void:
	var L := zone_len
	var th: String = zone["theme"]
	var wall := Color(0.78, 0.82, 0.84)
	var lower := Color(0.6, 0.72, 0.78)
	match th:
		"lobby":
			wall = Color(0.74, 0.68, 0.58)
			lower = Color(0.45, 0.32, 0.22)
		"sauna":
			wall = Color(0.62, 0.45, 0.28)
			lower = Color(0.5, 0.35, 0.2)
		"boiler":
			wall = Color(0.35, 0.34, 0.33)
			lower = Color(0.25, 0.24, 0.23)
		"final":
			wall = Color(0.6, 0.62, 0.62)
			lower = Color(0.45, 0.5, 0.52)
	c.draw_rect(Rect2(-400, -300, L + 800, 300 + CEIL_Y), Color(0.05, 0.05, 0.06))
	c.draw_rect(Rect2(-400, 6, L + 800, 200), Color(0.04, 0.04, 0.05))
	c.draw_rect(Rect2(0, CEIL_Y, L, -CEIL_Y), wall)
	c.draw_rect(Rect2(0, CEIL_Y, L, 5), wall * 0.7)
	c.draw_rect(Rect2(0, -18, L, 18), lower)
	c.draw_rect(Rect2(0, 0, L, 6), lower * 0.6)
	# 벽 무늬: 타일 / 나무판자
	if th in ["locker", "bath", "final"]:
		var gx := 0.0
		while gx < L:
			c.draw_rect(Rect2(gx, CEIL_Y + 5, 1, -CEIL_Y - 5), wall * 0.88)
			gx += 10.0
		var gy := CEIL_Y + 15
		while gy < 0:
			c.draw_rect(Rect2(0, gy, L, 1), wall * 0.88)
			gy += 10.0
	elif th in ["sauna", "lobby"]:
		var gx2 := 0.0
		while gx2 < L:
			c.draw_rect(Rect2(gx2, CEIL_Y + 5, 1, -CEIL_Y - 23), wall * 0.8)
			gx2 += 16.0
	else:
		for k in 4:
			c.draw_rect(Rect2(0, -60 + k * 6, L, 3), Color(0.25, 0.22, 0.2))   # 배관
	c.draw_rect(Rect2(-40, CEIL_Y, 40, 80), Color(0.1, 0.1, 0.11))
	c.draw_rect(Rect2(L, CEIL_Y, 40, 80), Color(0.1, 0.1, 0.11))
	for l in lamps:
		if th != "boiler":
			c.draw_rect(Rect2(l.position.x - 8, CEIL_Y + 5, 16, 2), Color(0.9, 0.9, 0.95))
	# 들어온 문
	_draw_door(c, 14.0, Color(0.5, 0.45, 0.4))
	match th:
		"lobby": _draw_lobby(c)
		"locker": _draw_locker(c)
		"bath": _draw_bath(c)
		"sauna": _draw_sauna(c)
		"boiler": _draw_boiler(c)
		"final": _draw_final(c)
	if exit_x > 20.0 and th != "final":
		_draw_door(c, exit_x, Color(0.55, 0.5, 0.42))


func _draw_door(c: Node2D, x: float, col: Color) -> void:
	c.draw_rect(Rect2(x - 9, -31, 18, 31), Color(0.15, 0.12, 0.1))
	c.draw_rect(Rect2(x - 8, -30, 16, 30), col)
	c.draw_rect(Rect2(x + 4, -15, 2, 2), Color(0.8, 0.75, 0.5))


func _draw_lobby(c: Node2D) -> void:
	# 신발장, 카운터, 간판
	for k in 4:
		c.draw_rect(Rect2(40 + k * 14, -40, 12, 36), Color(0.4, 0.3, 0.2))
		c.draw_rect(Rect2(42 + k * 14, -36, 8, 2), Color(0.8, 0.8, 0.7))
	c.draw_rect(Rect2(190, -22, 90, 22), Color(0.45, 0.3, 0.18))
	c.draw_rect(Rect2(186, -24, 98, 3), Color(0.6, 0.45, 0.3))
	c.draw_rect(Rect2(220, -27, 14, 3), Color(0.9, 0.88, 0.8))   # 장부
	c.draw_rect(Rect2(145, -48, 10, 12), Color(0.95, 0.92, 0.6)) # 쪽지
	c.draw_rect(Rect2(200, -66, 70, 16), Color(0.15, 0.25, 0.45))
	_txt(c, Vector2(200, -54), "청 수 탕", 10, Color(0.9, 0.9, 0.8), 70)
	c.draw_rect(Rect2(320, -56, 30, 22), Color(0.9, 0.9, 0.85))
	_txt(c, Vector2(320, -47), "입욕료", 6, Color(0.2, 0.2, 0.2), 30)
	_txt(c, Vector2(320, -39), "6,000원", 6, Color(0.6, 0.1, 0.1), 30)
	_txt(c, Vector2(exit_x - 12, -35), "남탕", 6, Color(0.2, 0.3, 0.6), 24)


func _draw_locker(c: Node2D) -> void:
	for l in lockers:
		var x: float = l["x"]
		c.draw_rect(Rect2(x - 12, -58, 24, 54), Color(0.45, 0.55, 0.65))
		c.draw_rect(Rect2(x - 12, -58, 24, 54), Color(0.25, 0.3, 0.38), false, 1.0)
		c.draw_rect(Rect2(x - 12, -31, 24, 1), Color(0.25, 0.3, 0.38))
		_txt(c, Vector2(x - 12, -50), str(l["num"]), 6, Color(0.95, 0.95, 0.9), 24)
		if l["done"]:
			c.draw_rect(Rect2(x - 10, -56, 20, 24), Color(0.05, 0.05, 0.05))
	c.draw_rect(Rect2(60, -18, 24, 6), Color(0.5, 0.35, 0.2))     # 열쇠 바구니
	c.draw_rect(Rect2(500, -12, 60, 4), Color(0.55, 0.4, 0.25))   # 평상
	# 김 서린 거울 (수아는 비치지 않는다)
	c.draw_rect(Rect2(580, -60, 40, 34), Color(0.2, 0.2, 0.2))
	c.draw_rect(Rect2(582, -58, 36, 30), Color(0.7, 0.78, 0.8))
	_txt(c, Vector2(582, -40), "문 열어", 8, Color(0.5, 0.1, 0.1), 36)
	if _mirror_t > 0.0:
		# 거울 속에만 보이는 사람 (현실에는 아무도 없다)
		var mx := 600.0 + sin(_mirror_t * 7.0) * 2.0
		c.draw_rect(Rect2(mx - 3, -50, 6, 22), Color(0.12, 0.12, 0.14))
		c.draw_rect(Rect2(mx - 3, -55, 6, 6), Color(0.75, 0.78, 0.8))
		c.draw_rect(Rect2(mx - 4, -56, 8, 2), Color(0.02, 0.02, 0.02))
		c.draw_rect(Rect2(mx - 4, -55, 3, 9), Color(0.02, 0.02, 0.02))


func _draw_bath(c: Node2D) -> void:
	c.draw_rect(Rect2(70, -46, 20, 14), Color(0.3, 0.3, 0.3))     # 환풍기 스위치
	c.draw_rect(Rect2(76, -42, 8, 6), Color(0.1, 0.8, 0.2) if fan_on else Color(0.6, 0.1, 0.1))
	c.draw_circle(Vector2(80, -62), 7.0, Color(0.2, 0.2, 0.22))
	# 온탕
	c.draw_rect(Rect2(190, -22, 160, 22), Color(0.6, 0.75, 0.8))
	c.draw_rect(Rect2(192, -20 + (14 if _drained("valve_hot") else 0), 156, 18 - (14 if _drained("valve_hot") else 0)), Color(0.35, 0.55, 0.7))
	_txt(c, Vector2(190, -26), "온탕 42℃", 6, Color(0.7, 0.2, 0.1), 160)
	c.draw_rect(Rect2(266, -14, 8, 6), Color(0.7, 0.6, 0.2))
	# 거꾸로 흐르는 샤워기
	var sh: Array = zone["shower"]
	var sx: float = sh[0]
	while sx < sh[1]:
		c.draw_rect(Rect2(sx, -50, 2, 30), Color(0.6, 0.6, 0.62))
		c.draw_rect(Rect2(sx - 2, -52, 6, 3), Color(0.7, 0.7, 0.72))
		for k in 5:
			var yy := -20.0 - fmod(Time.get_ticks_msec() / 40.0 + k * 9.0 + sx, 40.0)
			c.draw_rect(Rect2(sx + 4, yy, 1, 3), Color(0.6, 0.8, 1.0, 0.8))
		sx += 30.0
	# 냉탕
	c.draw_rect(Rect2(570, -22, 160, 22), Color(0.6, 0.75, 0.8))
	c.draw_rect(Rect2(572, -20 + (14 if _drained("valve_cold") else 0), 156, 18 - (14 if _drained("valve_cold") else 0)), Color(0.25, 0.45, 0.65))
	_txt(c, Vector2(570, -26), "냉탕 18℃", 6, Color(0.1, 0.3, 0.7), 160)
	c.draw_rect(Rect2(656, -14, 8, 6), Color(0.7, 0.6, 0.2))
	# 때밀이 침대
	c.draw_rect(Rect2(780, -14, 44, 4), Color(0.85, 0.85, 0.85))
	c.draw_rect(Rect2(784, -10, 3, 10), Color(0.5, 0.5, 0.5))
	c.draw_rect(Rect2(817, -10, 3, 10), Color(0.5, 0.5, 0.5))
	c.draw_rect(Rect2(788, -18, 30, 4), Color(0.95, 0.95, 0.9))
	_txt(c, Vector2(exit_x - 14, -35), "사우나", 6, Color(0.5, 0.25, 0.1), 28)


func _drained(kind: String) -> bool:
	for o in objs:
		if o["kind"] == kind:
			return o["done"]
	return false


func _draw_sauna(c: Node2D) -> void:
	for k in 3:
		c.draw_rect(Rect2(60, -10 - k * 10, zone_len - 140, 3), Color(0.55, 0.38, 0.22))
	c.draw_rect(Rect2(440, -24, 30, 24), Color(0.25, 0.25, 0.25))   # 난로
	c.draw_rect(Rect2(442, -28, 26, 6), Color(0.45, 0.4, 0.38))
	c.draw_rect(Rect2(272, -56, 16, 20), Color(0.35, 0.22, 0.1))   # 모래시계
	c.draw_colored_polygon(PackedVector2Array([Vector2(274, -54), Vector2(286, -54), Vector2(280, -46)]), Color(0.95, 0.85, 0.5))
	c.draw_colored_polygon(PackedVector2Array([Vector2(280, -46), Vector2(274, -38), Vector2(286, -38)]), Color(0.95, 0.85, 0.5))
	c.draw_rect(Rect2(470, -10, 12, 3), Color(0.85, 0.8, 0.7))    # 신문 조각


func _draw_boiler(c: Node2D) -> void:
	c.draw_rect(Rect2(520, -60, 80, 60), Color(0.3, 0.28, 0.26))
	c.draw_rect(Rect2(530, -50, 26, 20), Color(0.6, 0.2, 0.05) if not tasks["boiler"] else Color(0.1, 0.1, 0.1))
	c.draw_rect(Rect2(570, -46, 16, 16), Color(0.2, 0.2, 0.2))
	c.draw_rect(Rect2(540, -66, 8, 8), Color(0.25, 0.25, 0.25))
	for k in 6:   # 그을음
		c.draw_rect(Rect2(400 + k * 30, -70, 26, 40 - k * 4), Color(0.08, 0.07, 0.07, 0.7))
	c.draw_circle(Vector2(300, -52), 7.0, Color(0.85, 0.85, 0.8))   # 11시 47분에 멈춘 시계
	c.draw_line(Vector2(300, -52), Vector2(298, -56), Color.BLACK, 1.0)
	c.draw_line(Vector2(300, -52), Vector2(296, -50), Color.BLACK, 1.0)


func _draw_final(c: Node2D) -> void:
	for k in 5:
		c.draw_rect(Rect2(80 + k * 30, -58, 24, 54), Color(0.35, 0.4, 0.45))
	# 밖에서 잠긴 탈의실 문
	c.draw_rect(Rect2(312, -40, 36, 40), Color(0.15, 0.1, 0.08))
	if door_opened:
		c.draw_rect(Rect2(314, -38, 32, 38), Color(0.0, 0.0, 0.0))
	else:
		c.draw_rect(Rect2(314, -38, 32, 38), Color(0.5, 0.3, 0.18))
		c.draw_line(Vector2(314, -24), Vector2(346, -16), Color(0.6, 0.6, 0.6), 1.0)
		c.draw_line(Vector2(314, -16), Vector2(346, -24), Color(0.6, 0.6, 0.6), 1.0)
		c.draw_rect(Rect2(327, -22, 6, 6), Color(0.75, 0.65, 0.3))
	_txt(c, Vector2(312, -44), "탈의실", 6, Color(0.2, 0.2, 0.2), 36)
	# 정문 (유리문)
	c.draw_rect(Rect2(exit_x - 12, -44, 24, 44), Color(0.35, 0.5, 0.6, 0.9))
	c.draw_rect(Rect2(exit_x - 12, -44, 24, 44), Color(0.2, 0.2, 0.2), false, 2.0)
	_txt(c, Vector2(exit_x - 14, -48), "정문", 6, Color(0.2, 0.2, 0.2), 28)


func _draw_steam(n: Node2D) -> void:
	if fan_on:
		return
	var tsec := Time.get_ticks_msec() / 1000.0
	for p in n.get_meta("puffs"):
		var x: float = fmod(p.x + tsec * 4.0 + sin(tsec + p.y) * 6.0, zone_len)
		n.draw_circle(Vector2(x, p.y + sin(tsec * 0.7 + p.x) * 3.0), p.z, Color(0.9, 0.92, 0.95, 0.07))


# ---------------------------------------------------------------- 텍스처
func _make_cone_texture(size: int, half_angle: float) -> ImageTexture:
	var img := Image.create(size, size, false, Image.FORMAT_RGBA8)
	var c := Vector2(size / 2.0, size / 2.0)
	var r := size / 2.0
	for y in size:
		for x in size:
			var d := Vector2(x + 0.5, y + 0.5) - c
			var dist := d.length()
			var a := 0.0
			if dist < r and d.x > 0.0:
				var ang := absf(d.angle())
				if ang < half_angle:
					var edge := clampf((half_angle - ang) / 0.1, 0.0, 1.0)
					a = edge * pow(1.0 - dist / r, 0.45)
			img.set_pixel(x, y, Color(1, 1, 1, a))
	return ImageTexture.create_from_image(img)


func _make_radial_texture(size: int) -> GradientTexture2D:
	var g := Gradient.new()
	g.set_color(0, Color(1, 1, 1, 1))
	g.set_color(1, Color(1, 1, 1, 0))
	var tex := GradientTexture2D.new()
	tex.gradient = g
	tex.width = size
	tex.height = size
	tex.fill = GradientTexture2D.FILL_RADIAL
	tex.fill_from = Vector2(0.5, 0.5)
	tex.fill_to = Vector2(0.5, 0.0)
	return tex


# ---------------------------------------------------------------- 진행
func is_playing() -> bool:
	return state == State.PLAYING


func in_steam() -> bool:
	return zone.get("steam", false) and not fan_on


func light_range() -> float:
	return STEAM_RANGE if in_steam() else FLASH_RANGE


func light_half_angle() -> float:
	return STEAM_HALF_ANGLE if in_steam() else FLASH_HALF_ANGLE


func _physics_process(delta: float) -> void:
	_update_aim()
	_update_lamps(delta)
	if steam_node:
		steam_node.queue_redraw()
	if zone["theme"] in ["bath", "locker"]:
		bg.queue_redraw()
	cam.position = Vector2(player.position.x, -40)
	_update_effects(delta)
	if state != State.PLAYING:
		player.walking = false
		_update_ui()
		return

	elapsed += delta
	zone_time += delta
	_update_movement(delta)
	_update_interact(delta)
	_update_spawns(delta)
	_update_battery(delta)
	_update_monsters(delta)
	if state != State.PLAYING:
		return
	_update_pickups()
	_update_heartbeat(delta)
	_update_whisper(delta)
	_update_sauna(delta)

	_msg_t -= delta
	if _msg_t <= 0.0:
		msg_label.modulate.a = move_toward(msg_label.modulate.a, 0.0, delta * 1.5)
	_update_ui()


func _update_aim() -> void:
	var hand := player.hand_pos()
	var aim := Vector2(player.facing, 0)
	if use_mouse:
		var to := get_global_mouse_position() - hand
		if to.length() > 2.0:
			aim = to.normalized()
	elif Input.is_action_pressed("aim_back"):
		aim = Vector2(-player.facing, 0)
	var ang := aim.angle()
	if aim.x >= 0.0:
		ang = clampf(ang, -0.87, 0.87)
	else:
		ang = clampf(wrapf(ang, 0.0, TAU), PI - 0.87, PI + 0.87)
	aim = Vector2.from_angle(ang)
	player.aim = aim
	if use_mouse and state == State.PLAYING:
		player.facing = 1 if aim.x >= 0.0 else -1
	flashlight.global_position = hand
	flashlight.rotation = aim.angle()
	flashlight.texture = steam_tex if in_steam() else cone_tex
	flashlight.texture_scale = light_range() / 128.0


func _update_movement(delta: float) -> void:
	var dir := Input.get_axis("move_left", "move_right")
	if _hold_t > 0.0:
		dir = 0.0
	var speed := WALK_SPEED
	var running := Input.is_action_pressed("run") and dir != 0.0 and stamina > 0.0
	if running:
		speed = RUN_SPEED
		stamina = maxf(stamina - 32.0 * delta, 0.0)
	else:
		stamina = minf(stamina + 14.0 * delta, 100.0)
	if dir != 0.0:
		if not use_mouse and not Input.is_action_pressed("aim_back"):
			player.facing = 1 if dir > 0.0 else -1
		if signf(dir) != float(player.facing):
			speed *= BACKPEDAL
	player.position.x = clampf(player.position.x + dir * speed * delta, 4.0, zone_len - 4.0)
	player.walking = dir != 0.0
	if dir != 0.0:
		_step_t -= delta * (1.6 if running else 1.0)
		if _step_t <= 0.0:
			_step_t = 0.32
			play_sfx("step", -6.0 if running else -14.0)


# ---------------------------------------------------------------- 상호작용
func _near_target() -> Variant:
	var px := player.position.x
	var best = null
	var best_d := 11.0
	for o in objs:
		if o["done"] and o["kind"] != "mirror":
			continue
		var d := absf(px - float(o["x"]))
		if d < best_d:
			best_d = d
			best = o
	if best == null and exit_x > 0.0 and absf(px - exit_x) < 12.0:
		return {"kind": "exit", "x": exit_x, "hold": 0.4, "done": false}
	return best


func _prompt_for(o: Dictionary) -> String:
	match o["kind"]:
		"ledger": return "[W] 장부 정리하기"
		"note": return "[W] 사장님 쪽지 읽기"
		"basket": return "[W] 사물함 열쇠 바구니 보기"
		"locker": return "[W] %d번 사물함 열기" % o["num"]
		"mirror": return "[W] 거울 보기"
		"fan": return "[W] 환풍기 켜기 (김이 걷히지만 시끄럽다)"
		"valve_hot": return "[W 길게] 온탕 물 빼기"
		"valve_cold": return "[W 길게] 냉탕 물 빼기"
		"bed": return "[W] 때밀이 침대 살펴보기"
		"hourglass": return "[W] 모래시계 보기"
		"paper": return "[W] 바닥의 종이 줍기"
		"clock": return "[W] 시계 보기"
		"boiler": return "[W 길게] 보일러 끄기"
		"lockdoor": return "[W 길게] 탈의실 문 열기"
		"exit":
			if zone["theme"] == "final":
				return "[W] 정문으로 나가기 (도망친다)"
			return "[W] 다음 구역으로" if _zone_cleared() else "[W] 문 (마감할 일이 남았다)"
	return ""


func _update_interact(delta: float) -> void:
	var o = _near_target()
	prompt_label.text = "" if o == null else _prompt_for(o)
	if o == null or not Input.is_action_pressed("interact"):
		_hold_t = 0.0
		hold_bar.visible = false
		return
	if _hold_t < 0.0:
		return   # 버튼을 뗄 때까지 대기
	_hold_t += delta
	var need: float = o["hold"]
	hold_bar.visible = need > 0.5
	hold_bar.value = _hold_t / need * 100.0
	if _hold_t >= need:
		_hold_t = -1.0
		hold_bar.visible = false
		_use(o)


func _zone_cleared() -> bool:
	match zone["theme"]:
		"lobby": return tasks["ledger"]
		"locker": return tasks["locker"]
		"bath": return tasks["drain"]
		"sauna": return tasks["sauna"]
	return true


func _use(o: Dictionary) -> void:
	var k: String = o["kind"]
	if k != "exit" and k != "mirror":
		o["done"] = true
	match k:
		"note":
			show_message("'자정 넘으면 불 끄고, 탕에 누가 있어도 말 걸지 마.' ...누구한테 쓴 쪽지일까.", 4.0)
		"ledger":
			tasks["ledger"] = true
			pieces += 1
			play_sfx("fuse")
			var extra := " 손님 수가 어제보다 하나 늘어 있다." if loop_count > 0 else ""
			show_message("장부 정리 완료. 직원 칸이 전부 '수아'다. 30년 치가... 장부 사이에 신문 조각이 끼어 있다. (%d/4)%s" % [pieces, extra], 5.0)
			_spawn_later(14.0, 50.0, 3.0, "정문 쪽에서 맨발로 걷는 소리가 들린다...")
			# 신발장 문들이 한꺼번에 쾅 닫히고 불이 잠깐 전부 나간다
			play_sfx("slam")
			_shake = 5.0
			for l in lamps:
				l.enabled = false
			flicker_off = true
			_flicker_t = 0.8
		"basket":
			show_message("열쇠 바구니에 %d번 열쇠만 없다. 손님은 아무도 없는데." % locker_target, 4.0)
		"locker":
			for l in lockers:
				if l["num"] == o["num"]:
					l["done"] = true
			bg.queue_redraw()
			play_sfx("door", -6.0)
			if o["num"] == locker_target:
				tasks["locker"] = true
				pieces += 1
				play_sfx("fuse")
				show_message("%d번 사물함: 까맣게 탄 가방. ...내가 매일 들고 다니는 가방과 똑같다. 안에 신문 조각. (%d/4)" % [o["num"], pieces], 5.0)
			elif randf() < 0.25:
				battery = minf(battery + BATTERY_PICKUP, 100.0)
				play_sfx("pickup")
				show_message("%d번 사물함: 누가 두고 간 건전지. (+35%%)" % o["num"], 2.5)
			else:
				var lines := ["녹은 플라스틱 바가지.", "젖은 수건이 아직 따뜻하다.", "아이 고무신 한 짝.", "비어 있다. 안쪽에 손톱자국이 있다.", "1994년 목욕탕 회원증."]
				show_message("%d번 사물함: %s" % [o["num"], lines[randi() % lines.size()]], 3.0)
		"mirror":
			var lines2 := ["거울에 내가 비치지 않는다. ...김 때문이겠지.", "글씨를 닦았는데, 뒤에서 누가 다시 쓰고 있다.", "거울 속 탈의실에는 사람들이 가득하다."]
			show_message(lines2[randi() % lines2.size()], 3.5)
		"fan":
			fan_on = true
			play_sfx("fan")
			for m in monsters:
				m.speed *= 1.35
			for s in pending_spawns:
				s["delay"] = minf(s["delay"], zone_time + 2.0)
			show_message("환풍기가 굉음을 내며 돈다. 김이 걷힌다. ...탕 전체가 이쪽을 돌아봤다.", 4.0)
			bg.queue_redraw()
		"valve_hot", "valve_cold":
			drained += 1
			play_sfx("drain")
			if drained >= 2:
				tasks["drain"] = true
			if k == "valve_cold":
				show_message("냉탕 물이 빠진다. ...바닥에 누가 앉아 있었다. (탕 물 빼기 %d/2)" % drained, 4.0)
				play_sfx("scare_small")
				_shake = 6.0
				var m = _spawn_monster(600.0, 52.0)
				m.dormant = true
				m.wake_in = 1.5
			else:
				show_message("온탕 물이 빠지는 소리. (탕 물 빼기 %d/2)" % drained, 2.5)
		"bed":
			show_message("빈 침대에서 때 미는 소리가 났다. 수건 아래 모양이... 아까와 다르다.", 3.5)
			play_sfx("scrub")
		"hourglass":
			show_message("아무도 뒤집지 않았는데 모래가 흐른다. 눈금은 11시 47분에 멈춰 있다.", 4.0)
		"paper":
			tasks["sauna"] = true
			pieces += 1
			play_sfx("fuse")
			show_message("신문 조각 (%d/4). ...벤치에 앉아 있던 손님이 고개를 든다. 나가야 한다!" % pieces, 4.0)
			for m in monsters:
				if m.dormant:
					m.dormant = false
					play_sfx("scare_small")
					jumpscare(0.2)
		"clock":
			show_message("시계가 11시 47분에 멈춰 있다. 불이 나간 시각이다.", 3.0)
		"boiler":
			tasks["boiler"] = true
			pieces += 1
			play_sfx("power")
			_reveal()
		"lockdoor":
			_open_final_door()
		"exit":
			_use_exit()


func _use_exit() -> void:
	if zone["theme"] == "final":
		_flee_ending()
		return
	if not _zone_cleared():
		play_sfx("locked")
		var need := {"lobby": "카운터 장부부터 정리해야 한다.", "locker": "사물함 확인이 남았다. 이 문은 밖에서 잠겨 있다.",
			"bath": "탕 물을 다 빼야 한다. (%d/2)" % drained, "sauna": "사우나 점검이 남았다."}
		show_message(need.get(zone["theme"], "아직 할 일이 남았다."), 2.5)
		return
	if zone["theme"] == "locker":
		show_message("열쇠는... 내 앞치마 주머니에 있었다. 언제부터?", 2.5)
	_go_to(zone_i + 1)


func _go_to(i: int) -> void:
	state = State.TRANSITION
	play_sfx("door")
	var tw := create_tween()
	tw.tween_property(fade, "color:a", 1.0, 0.5)
	tw.tween_callback(func(): _build_zone(i))
	tw.tween_interval(0.5)
	tw.tween_property(fade, "color:a", 0.0, 0.6)
	tw.tween_callback(func():
		state = State.PLAYING
		_zone_intro())


func _zone_intro() -> void:
	match zone["theme"]:
		"locker": show_message("남탕 탈의실. 사물함을 확인해야 한다. 열쇠 바구니부터 보자.", 3.5)
		"bath": show_message("김이 자욱하다. 손전등 빛이 짧게 퍼진다. 온탕과 냉탕 물을 빼야 한다.", 4.0)
		"sauna": show_message("모래시계가 흐르기 시작했다. 다 떨어지기 전에 나가야 한다.", 4.0)
		"boiler": show_message("보일러실. 시커멓게 그을려 있다. 보일러를 꺼야 한다.", 3.5)
		"final": show_message("탈의실 문을 열어 빛을 비춰 줄 것인가. 정문으로 도망칠 것인가.", 6.0)


func _spawn_later(delay: float, spd: float, _unused: float, msg: String) -> void:
	pending_spawns.append({"x": 14.0, "delay": zone_time + delay, "speed": spd, "msg": msg})


# ---------------------------------------------------------------- 반전과 엔딩
func _reveal() -> void:
	for m in monsters:
		m.gone = true
	monsters.clear()
	pending_spawns.clear()
	truth_known = true
	ambient_player.stop()
	_story([
		"보일러가 멈췄다. 보일러 뒤에서 마지막 신문 조각을 찾았다.\n네 조각을 맞추자 기사가 읽힌다.",
		"〈1994년 12월 21일〉 동네 목욕탕 화재\n\n탈의실에 갇힌 손님 6명 사망. 탈의실 문은 밖에서 잠겨 있었다.\n보일러실에서 발견된 마감 직원 김수아(19)는 사장 김 씨의 딸.",
		"사진 속 얼굴은... 나다.\n\n손전등을 내 손에 비춰 본다.\n빛이 손을 그대로 통과한다.",
		"기억이 돌아온다.\n\n빨리 퇴근하고 싶어서 마감 전에 보일러를 세게 틀었다.\n손님들이 늦게 나가지 못하게, 탈의실 문을 밖에서 잠갔다.",
		"보일러가 터졌다. 정전된 어둠 속에서 손전등을 가진 사람은 나 하나였다.\n나는 혼자 도망치다가, 여기서 죽었다.",
		"그들이 30년 동안 나를 쫓은 이유.\n그들이 빛 앞에서 멈추는 이유.\n\n그날 밤 그들이 바란 건, 이 빛이었다.",
		"탈의실 문 열쇠는 30년 동안 내 주머니에 있었다.",
	], func():
		player.ghostly = true
		ambient_player.play()
		_go_to(5))


func _open_final_door() -> void:
	door_opened = true
	play_sfx("slam")
	bg.queue_redraw()
	for m in monsters:
		m.redeemable = true
	emerge_left = 6
	_emerge_t = 0.5
	show_message("문을 열었다. 어둠 속에서 손님들이 걸어 나온다. 한 명씩, 빛을 비춰 주자.", 5.0)


func _update_final(delta: float) -> void:
	if not door_opened:
		return
	if emerge_left > 0:
		_emerge_t -= delta
		if _emerge_t <= 0.0:
			_emerge_t = 2.2
			emerge_left -= 1
			var m = _spawn_monster(330.0, 40.0)
			m.dormant = true
			m.wake_in = 1.2
	elif monsters.is_empty() and pending_spawns.is_empty():
		_atone_ending()


func _atone_ending() -> void:
	state = State.END
	ambient_player.stop()
	play_sfx("win")
	_story([
		"마지막 손님이 빛 속으로 사라졌다.\n\n'...고마워.'",
		"정문이 열리고, 늙은 사장님이 들어온다.\n매일 밤처럼 텅 빈 카운터를 보며 혼잣말을 한다.\n\n'수아야, 오늘도 마감 고마워.'",
		"\"...아빠.\"\n\n처음으로, 아버지가 나를 본다.",
		"나는 손전등을 껐다.\n\n\n— 속죄 엔딩 —\n\n클리어 시간 %.0f초" % elapsed,
	], func():
		state = State.END
		_show_overlay("청수탕: 마지막 마감\n\n— 속죄 엔딩 —\n\n플레이해 주셔서 고맙습니다.\n\n[Space] 처음부터"))
	state = State.STORY


func _flee_ending() -> void:
	loop_count += 1
	ambient_player.stop()
	play_sfx("slam")
	_story([
		"정문을 밀고 밖으로 뛰쳐나왔다.\n차가운 공기...",
		"...카운터.\n시계는 11시 47분. 다시 마감 시간이다.",
		"장부를 펼친다. 손님 수가 하나 늘어 있다.\n\n\n— 도망 엔딩 —\n\n(다시 하면 손님 귀신이 한 명 늘어납니다. 지금까지 %d번 도망쳤다.)" % loop_count,
	], func():
		state = State.END
		_show_overlay("— 도망 엔딩 —\n\n탈의실 문을 열어 주면 다른 결말을 볼 수 있다.\n\n[Space] 다시 마감 시작"))


# ---------------------------------------------------------------- 귀신
func _update_spawns(_delta: float) -> void:
	for s in pending_spawns.duplicate():
		if zone_time >= s["delay"] and absf(player.position.x - s["x"]) > 70.0:
			pending_spawns.erase(s)
			_spawn_monster(s["x"], s["speed"])
			play_sfx("slam")
			show_message(s.get("msg", "뒤쪽에서 문이 열리는 소리가 났다..."), 3.0)


func _update_battery(delta: float) -> void:
	if flashlight_on and battery > 0.0:
		battery = maxf(battery - BATTERY_DRAIN * delta, 0.0)
		if battery <= 0.0:
			flashlight_on = false
			show_message("배터리가 다 됐다...", 3.0)
			play_sfx("click")
	var in_shower: bool = zone["theme"] == "bath" and player.position.x > zone["shower"][0] - 20 and player.position.x < zone["shower"][1] + 20
	if (battery < 20.0 or in_shower) and flashlight_on:
		_flicker_t -= delta
		if _flicker_t <= 0.0:
			if flicker_off:
				flicker_off = false
				_flicker_t = randf_range(0.3, 1.2) if in_shower else randf_range(0.25, 1.4) * (battery / 20.0) + 0.15
			else:
				flicker_off = true
				_flicker_t = randf_range(0.08, 0.25) if in_shower else randf_range(0.05, 0.2)
	else:
		flicker_off = false
	flashlight.enabled = light_active()
	flashlight.energy = 1.5 if battery >= 20.0 else 1.0 + battery / 40.0


func light_active() -> bool:
	return flashlight_on and not flicker_off and battery > 0.0 and state != State.LOST


func is_monster_lit(m) -> bool:
	if not light_active():
		return false
	var origin := player.hand_pos()
	var to: Vector2 = m.center() - origin
	var d := to.length()
	if absf(to.x) < 4.0:
		return true
	if d > light_range() + 6.0:
		return false
	var tol: float = light_half_angle() + atan2(10.0, maxf(d, 1.0))
	return absf(wrapf(to.angle() - player.aim.angle(), -PI, PI)) <= tol


func _update_monsters(delta: float) -> void:
	for m in monsters.duplicate():
		if m.gone:
			continue
		var lit := is_monster_lit(m)
		m.frozen = lit
		if lit and not _was_lit.get(m, false):
			play_sfx("freeze", -8.0)
		_was_lit[m] = lit
		var d: float = absf(m.position.x - player.position.x)
		m.eye_alpha = 0.0 if lit else clampf(1.0 - d / 200.0, 0.15, 1.0)
		if m.redeemable and lit:
			m.redeem += delta / REDEEM_TIME
			if m.redeem >= 1.0:
				m.gone = true
				monsters.erase(m)
				play_sfx("fade")
				_whisper(THANKS[randi() % THANKS.size()], Color(0.85, 0.9, 1.0))
				continue
		if d < CATCH_DIST and not lit and m.can_kill():
			_lose()
			return
	_update_final(delta)


func _update_whisper(delta: float) -> void:
	_whisper_t -= delta
	whisper_label.modulate.a = move_toward(whisper_label.modulate.a, 0.0, delta * 0.6)
	if _whisper_t > 0.0:
		return
	_whisper_t = randf_range(3.0, 6.0)
	for m in monsters:
		if not m.dormant and absf(m.position.x - player.position.x) < 130.0:
			if m.redeemable:
				_whisper(["...이쪽이야.", "불 비춰 줘...", "...수아야."][randi() % 3], Color(0.85, 0.85, 0.95))
			else:
				_whisper(WHISPERS[randi() % WHISPERS.size()], Color(0.9, 0.15, 0.15))
			return


func _whisper(t: String, col: Color) -> void:
	whisper_label.text = t
	whisper_label.add_theme_color_override("font_color", col)
	whisper_label.modulate.a = 1.0
	play_sfx("whisper", -10.0)


func _update_sauna(delta: float) -> void:
	if sauna_timer < 0.0:
		timer_label.text = ""
		return
	sauna_timer -= delta
	timer_label.text = "모래시계  %d초" % int(ceil(sauna_timer))
	if sauna_timer <= 0.0:
		sauna_timer = -1.0
		_lose("모래가 다 떨어졌다. 사우나 문이 열리지 않는다.\n뜨거운 김 속에서 누군가 등 뒤에 앉는다.")


func _update_pickups() -> void:
	for p in pickups.duplicate():
		if absf(p.position.x - player.position.x) < 6.0:
			pickups.erase(p)
			p.queue_free()
			battery = minf(battery + BATTERY_PICKUP, 100.0)
			show_message("바닥에 떨어진 건전지를 주웠다. (+%d%%)" % int(BATTERY_PICKUP), 2.0)
			play_sfx("pickup")


func _update_lamps(delta: float) -> void:
	for l in lamps:
		if l.get_meta("flicker"):
			if randf() < delta * 3.0:
				l.enabled = not l.enabled
			elif not l.enabled and randf() < delta * 6.0:
				l.enabled = true


func _update_heartbeat(delta: float) -> void:
	var nearest := INF
	for m in monsters:
		if not m.dormant and not m.redeemable:
			nearest = minf(nearest, absf(m.position.x - player.position.x))
	if nearest > 220.0:
		return
	var close := 1.0 - nearest / 220.0
	_heart_t -= delta
	if _heart_t <= 0.0:
		_heart_t = lerpf(1.1, 0.3, close)
		play_sfx("heartbeat", lerpf(-18.0, 0.0, close))


func _lose(text: String = "") -> void:
	state = State.LOST
	player.walking = false
	flashlight.enabled = false
	play_sfx("scare")
	ambient_player.stop()
	jumpscare(0.45)
	flash_rect.color = Color(0.7, 0.0, 0.0, 0.9)
	create_tween().tween_property(flash_rect, "color:a", 0.0, 1.2)
	if text == "":
		text = "젖은 손들이 어둠 속에서 나를 붙잡았다.\n'...너였지.'"
	_show_overlay("%s\n\n%s에서 끝났다.\n\n[Space] 이 구역 다시 하기      [R] 처음부터" % [text, zone["name"]])


# ---------------------------------------------------------------- UI
func _build_ui() -> void:
	var layer := CanvasLayer.new()
	layer.layer = 10
	add_child(layer)
	var root := Control.new()
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var theme := Theme.new()
	theme.default_font = ui_font
	theme.default_font_size = 20
	root.theme = theme
	layer.add_child(root)

	flash_rect = _full_rect(Color(0, 0, 0, 0))
	root.add_child(flash_rect)

	var box := VBoxContainer.new()
	box.position = Vector2(20, 14)
	root.add_child(box)
	zone_label = Label.new()
	zone_label.add_theme_font_size_override("font_size", 30)
	zone_label.add_theme_color_override("font_color", Color(0.6, 0.85, 0.95))
	box.add_child(zone_label)
	battery_label = Label.new()
	box.add_child(battery_label)
	battery_bar = _bar(240, 12)
	box.add_child(battery_bar)
	var st := Label.new()
	st.text = "체력 (Shift 달리기)"
	st.add_theme_font_size_override("font_size", 16)
	box.add_child(st)
	stamina_bar = _bar(240, 8)
	stamina_bar.modulate = Color(0.6, 0.75, 1.0)
	box.add_child(stamina_bar)
	timer_label = Label.new()
	timer_label.add_theme_color_override("font_color", Color(1.0, 0.7, 0.3))
	box.add_child(timer_label)

	checklist_label = Label.new()
	checklist_label.anchor_left = 1.0
	checklist_label.anchor_right = 1.0
	checklist_label.offset_left = -330
	checklist_label.offset_right = -20
	checklist_label.offset_top = 14
	checklist_label.add_theme_font_size_override("font_size", 17)
	checklist_label.add_theme_color_override("font_color", Color(0.92, 0.9, 0.82))
	checklist_label.add_theme_color_override("font_outline_color", Color.BLACK)
	checklist_label.add_theme_constant_override("outline_size", 4)
	root.add_child(checklist_label)

	whisper_label = _bottom_label(-560, 26, Color(0.9, 0.15, 0.15))
	root.add_child(whisper_label)
	prompt_label = _bottom_label(-150, 22, Color(1, 1, 0.8))
	root.add_child(prompt_label)
	msg_label = _bottom_label(-100, 22, Color(0.95, 0.9, 0.85))
	msg_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	msg_label.offset_left = 120
	msg_label.offset_right = -120
	msg_label.offset_bottom = -20
	root.add_child(msg_label)

	hold_bar = _bar(200, 10)
	hold_bar.anchor_left = 0.5
	hold_bar.anchor_right = 0.5
	hold_bar.anchor_top = 1.0
	hold_bar.anchor_bottom = 1.0
	hold_bar.offset_left = -100
	hold_bar.offset_right = 100
	hold_bar.offset_top = -170
	hold_bar.offset_bottom = -160
	hold_bar.visible = false
	root.add_child(hold_bar)

	post_fx = _full_rect(Color(1, 1, 1, 1))
	var sh := Shader.new()
	sh.code = POST_SHADER
	var smat := ShaderMaterial.new()
	smat.shader = sh
	post_fx.material = smat
	root.add_child(post_fx)
	root.move_child(post_fx, 0)

	scare_rect = TextureRect.new()
	scare_rect.texture = _make_scare_texture()
	scare_rect.set_anchors_preset(Control.PRESET_FULL_RECT)
	scare_rect.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	scare_rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	scare_rect.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	scare_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	scare_rect.visible = false

	fade = _full_rect(Color(0, 0, 0, 0))
	root.add_child(fade)
	overlay = _full_rect(Color(0, 0, 0, 0.88))
	root.add_child(overlay)
	overlay_label = Label.new()
	overlay_label.set_anchors_preset(Control.PRESET_FULL_RECT)
	overlay_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	overlay_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	overlay_label.add_theme_font_size_override("font_size", 23)
	overlay_label.add_theme_color_override("font_color", Color(0.9, 0.86, 0.8))
	overlay.add_child(overlay_label)
	root.add_child(scare_rect)


func _full_rect(c: Color) -> ColorRect:
	var r := ColorRect.new()
	r.set_anchors_preset(Control.PRESET_FULL_RECT)
	r.color = c
	r.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return r


func _bar(w: float, h: float) -> ProgressBar:
	var b := ProgressBar.new()
	b.max_value = 100.0
	b.show_percentage = false
	b.custom_minimum_size = Vector2(w, h)
	b.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return b


func _bottom_label(y: float, size: int, col: Color) -> Label:
	var l := Label.new()
	l.anchor_left = 0.0
	l.anchor_right = 1.0
	l.anchor_top = 1.0
	l.anchor_bottom = 1.0
	l.offset_top = y
	l.offset_bottom = y + 40
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", col)
	l.add_theme_color_override("font_outline_color", Color.BLACK)
	l.add_theme_constant_override("outline_size", 6)
	return l


func _show_title() -> void:
	var loop_line := "" if loop_count == 0 else "\n(%d번째 마감)\n" % (loop_count + 1)
	_show_overlay("청수탕 : 마지막 마감\n%s\n" % loop_line +
		"정전된 목욕탕. 손님 귀신들은 손전등 빛이 닿는 동안에만 멈춘다.\n" +
		"빛을 비추는 동안에는 그들 옆을 스쳐 지나갈 수 있다. 빛 없이 닿으면 끝.\n" +
		"김이 서린 곳에서는 빛이 짧고 넓게 퍼진다.\n\n" +
		"A / D: 이동      Shift: 달리기      W: 조사 · 문 (길게 누르는 것도 있음)\n" +
		"마우스: 손전등 방향 (뒤를 비추며 뒷걸음질)      Q: 키보드로 뒤 비추기\n" +
		"좌클릭 / F: 손전등 켜기·끄기      R: 처음부터      Esc: 종료\n\n" +
		"[Space] 또는 [클릭]으로 시작")


func _show_overlay(text: String) -> void:
	overlay_label.text = text
	overlay_label.visible_characters = -1
	overlay.visible = true


func show_message(text: String, duration: float) -> void:
	msg_label.text = text
	msg_label.modulate.a = 1.0
	_msg_t = duration


func _update_ui() -> void:
	battery_label.text = "손전등 %d%%%s" % [int(ceil(battery)), "" if flashlight_on else "  (꺼짐)"]
	battery_bar.value = battery
	var col := Color(0.3, 0.9, 0.4)
	if battery < 20.0:
		col = Color(0.95, 0.25, 0.2)
	elif battery < 50.0:
		col = Color(0.95, 0.8, 0.2)
	battery_bar.modulate = col
	stamina_bar.value = stamina
	var s := "마감 체크리스트\n"
	for t in TASKS:
		var name_s: String = TASK_NAMES[t]
		if t == "drain" and not tasks[t]:
			name_s += " (%d/2)" % drained
		s += ("[v] " if tasks[t] else "[  ] ") + name_s + "\n"
	s += "\n신문 조각  %d / 4" % pieces
	if truth_known:
		s = "남은 일\n[  ] 탈의실 문 열기\n...아니면 도망치기"
	checklist_label.text = s


# ---------------------------------------------------------------- 연출 (흔들림, 비네트, 점프스케어, 환경음)
const POST_SHADER := """
shader_type canvas_item;
uniform float danger = 0.0;
void fragment() {
	vec2 uv = UV - 0.5;
	float v = smoothstep(0.28, 0.8, length(uv * vec2(1.15, 1.0)));
	float n = fract(sin(dot(floor(FRAGCOORD.xy / 2.0) + floor(TIME * 24.0) * 17.0, vec2(12.9898, 78.233))) * 43758.5453);
	vec3 col = mix(vec3(0.0), vec3(0.35, 0.0, 0.0), danger);
	float a = v * (0.75 + danger * 0.2) + (n - 0.5) * 0.06;
	COLOR = vec4(col + vec3(n * 0.08), clamp(a, 0.0, 1.0));
}
"""


func _make_scare_texture() -> ImageTexture:
	# 64x48 도트 귀신 얼굴: 젖은 머리카락 사이로 보이는 하얀 얼굴, 텅 빈 눈, 길게 벌어진 입, 화상 자국
	var w := 64
	var h := 48
	var img := Image.create(w, h, false, Image.FORMAT_RGBA8)
	img.fill(Color(0, 0, 0, 0))
	var rng := RandomNumberGenerator.new()
	rng.seed = 1947
	var strand := []
	for x in w:
		strand.append(rng.randf_range(0.0, 1.0))
	for y in h:
		for x in w:
			var dx := (x - 31.5) / 17.0
			var dy := (y - 25.0) / 22.0
			var r2 := dx * dx + dy * dy
			if r2 > 1.0:
				# 얼굴 바깥: 길게 늘어진 머리카락
				if absf(x - 31.5) < 27 and y < 46 - int(strand[x] * 14.0):
					img.set_pixel(x, y, Color(0.02, 0.02, 0.03, 0.95))
				continue
			var shade := 1.0 - r2 * 0.45
			var n := rng.randf_range(-0.04, 0.04)
			var c := Color(0.74 * shade + n, 0.77 * shade + n, 0.8 * shade + n)
			# 화상 자국 (왼쪽 뺨)
			var bx := (x - 22.0) / 6.0
			var by := (y - 30.0) / 7.0
			if bx * bx + by * by + rng.randf_range(-0.35, 0.35) < 1.0:
				c = Color(0.32, 0.12, 0.08).lerp(Color(0.5, 0.2, 0.15), rng.randf())
			img.set_pixel(x, y, c)
	# 얼굴 위를 덮는 머리카락 가닥
	for x in range(14, 50):
		if strand[x] > 0.45:
			var len := int(8 + strand[x] * 22.0)
			for y in range(0, len):
				img.set_pixel(x, y, Color(0.02, 0.02, 0.03))
	# 텅 빈 눈 (오목하게 어둡고, 가운데 붉은 점)
	for e in [Vector2(24, 22), Vector2(39, 22)]:
		for y in range(-3, 4):
			for x in range(-4, 5):
				var d := (x * x) / 16.0 + (y * y) / 9.0
				if d < 1.0:
					img.set_pixel(int(e.x) + x, int(e.y) + y, Color(0.0, 0.0, 0.0).lerp(Color(0.25, 0.22, 0.22), d))
		img.set_pixel(int(e.x), int(e.y), Color(1.0, 0.12, 0.1))
	# 아래로 길게 늘어난 입
	for y in range(31, 46):
		var half := 3.0 * sin(PI * float(y - 31) / 15.0) + 1.0
		for x in range(int(31.5 - half), int(32.5 + half)):
			img.set_pixel(x, y, Color(0.06, 0.0, 0.0).lerp(Color(0.25, 0.02, 0.02), float(y - 31) / 15.0))
	return ImageTexture.create_from_image(img)


func jumpscare(duration: float) -> void:
	scare_rect.visible = true
	_scare_t = duration
	_shake = 9.0


func _update_effects(delta: float) -> void:
	# 화면 흔들림
	_shake = move_toward(_shake, 0.0, delta * 14.0)
	cam.offset = Vector2(randf_range(-1, 1), randf_range(-1, 1)) * _shake / ZOOM
	# 점프스케어 얼굴
	if _scare_t > 0.0:
		_scare_t -= delta
		scare_rect.modulate.a = 1.0 if int(_scare_t * 30.0) % 3 != 0 else 0.6
		if _scare_t <= 0.0:
			scare_rect.visible = false
	# 이야기 글자 타자 효과
	if overlay.visible and overlay_label.visible_characters >= 0:
		_type_chars += delta * 38.0
		overlay_label.visible_characters = int(_type_chars)
		if overlay_label.visible_characters >= overlay_label.get_total_character_count():
			overlay_label.visible_characters = -1
	# 위험도 → 화면 가장자리가 붉어진다
	var danger := 0.0
	for m in monsters:
		if is_instance_valid(m) and not m.dormant and not m.redeemable and not m.gone:
			danger = maxf(danger, 1.0 - absf(m.position.x - player.position.x) / 160.0)
	_danger = move_toward(_danger, clampf(danger, 0.0, 1.0), delta * 2.0)
	(post_fx.material as ShaderMaterial).set_shader_parameter("danger", _danger)
	if state != State.PLAYING:
		return
	# 거울 속 사람
	if zone["theme"] == "locker":
		var dm := absf(player.position.x - 600.0)
		if dm < 70.0 and _mirror_armed and randf() < delta * 0.6:
			_mirror_t = 0.7
			_mirror_armed = false
			play_sfx("whisper", -6.0)
		if dm > 120.0:
			_mirror_armed = true
		_mirror_t = maxf(_mirror_t - delta, 0.0)
	# 무작위 환경음
	_amb_t -= delta
	if _amb_t <= 0.0:
		_amb_t = randf_range(6.0, 14.0)
		match zone["theme"]:
			"bath", "sauna": play_sfx("drip", randf_range(-14.0, -4.0))
			"boiler": play_sfx("groan", -8.0)
			_: play_sfx("knock", randf_range(-16.0, -6.0))


# ---------------------------------------------------------------- 사운드 훅
# play_sfx(이름). res://sounds/<이름>.ogg 또는 .wav 가 있으면 그 파일을, 없으면 코드로 만든 임시 소리를 쓴다.
func _setup_sounds() -> void:
	var gen := {
		"click": _gen_sound(0.05, func(t): return _noise() * 0.6 * exp(-t * 90.0)),
		"step": _gen_sound(0.08, func(t): return (_noise() * 0.4 + sin(TAU * 90.0 * t)) * 0.5 * exp(-t * 50.0)),
		"door": _gen_sound(0.7, func(t): return sin(TAU * (300.0 + sin(t * 30.0) * 80.0) * t) * 0.18 * sin(PI * t / 0.7)),
		"locked": _gen_sound(0.25, func(t): return (_noise() * 0.4 + sin(TAU * 120.0 * t) * 0.4) * exp(-t * 18.0)),
		"slam": _gen_sound(0.6, func(t): return (_noise() * 0.8 + sin(TAU * 60.0 * t) * 0.6) * exp(-t * 9.0)),
		"pickup": _gen_sound(0.18, func(t): return sin(TAU * (600.0 + t * 2500.0) * t) * 0.35 * (1.0 - t / 0.18)),
		"fuse": _gen_sound(0.4, func(t): return (sin(TAU * 440.0 * t) + sin(TAU * 660.0 * t)) * 0.2 * exp(-t * 6.0)),
		"freeze": _gen_sound(0.35, func(t): return _noise() * 0.25 * exp(-t * 8.0) + sin(TAU * 90.0 * t) * 0.3 * exp(-t * 5.0)),
		"heartbeat": _gen_sound(0.45, func(t): return sin(TAU * 52.0 * t) * (exp(-pow((t - 0.04) * 40.0, 2.0)) + 0.7 * exp(-pow((t - 0.24) * 40.0, 2.0))) * 0.9),
		"scare_small": _gen_sound(0.8, func(t): return (_noise() * 0.5 + sin(TAU * 220.0 * t * (1.0 + t * 2.0)) * 0.4) * exp(-t * 4.0)),
		"scare": _gen_sound(1.4, func(t): return (_noise() * 0.7 + sin(TAU * 180.0 * t * (1.0 + t)) * 0.4) * exp(-t * 2.0)),
		"win": _gen_sound(2.0, func(t): return (sin(TAU * 392.0 * t) + sin(TAU * 494.0 * t) + sin(TAU * 587.0 * t)) * 0.12 * exp(-t * 1.5)),
		"power": _gen_sound(1.2, func(t): return sin(TAU * (220.0 - t * 150.0) * t) * 0.35 * (1.0 - t / 1.2)),
		"fan": _gen_sound(1.5, func(t): return (_noise() * 0.3 + sin(TAU * 70.0 * t) * 0.4) * minf(t * 4.0, 1.0) * (1.0 - t / 1.5)),
		"drain": _gen_sound(1.2, func(t): return _noise() * 0.25 * sin(PI * t / 1.2) * (0.6 + 0.4 * sin(t * 40.0))),
		"scrub": _gen_sound(0.9, func(t): return _noise() * 0.3 * absf(sin(t * 18.0)) * (1.0 - t / 0.9)),
		"whisper": _gen_sound(0.7, func(t): return _noise() * 0.18 * sin(PI * t / 0.7) * (0.5 + 0.5 * sin(t * 25.0))),
		"fade": _gen_sound(1.0, func(t): return (sin(TAU * 784.0 * t) + sin(TAU * 1175.0 * t)) * 0.12 * exp(-t * 3.0)),
		"drip": _gen_sound(0.3, func(t): return sin(TAU * (1400.0 - t * 2500.0) * t) * 0.3 * exp(-t * 25.0)),
		"knock": _gen_sound(0.9, func(t): return sin(TAU * 110.0 * t) * 0.6 * (exp(-pow((t - 0.02) * 60.0, 2.0)) + exp(-pow((t - 0.3) * 60.0, 2.0)) + exp(-pow((t - 0.58) * 60.0, 2.0)))),
		"groan": _gen_sound(2.0, func(t): return sin(TAU * (45.0 + sin(t * 3.0) * 8.0) * t) * 0.35 * sin(PI * t / 2.0)),
		"ambient": _gen_sound(4.0, func(t): return sin(TAU * 55.0 * t) * 0.1 + _noise() * 0.025 * (0.6 + 0.4 * sin(t * 1.5))),
	}
	for sname in gen:
		var stream: AudioStream = null
		for ext in ["ogg", "wav"]:
			var path := "res://sounds/%s.%s" % [sname, ext]
			if ResourceLoader.exists(path):
				stream = load(path)
				break
		if stream == null:
			stream = gen[sname]
		var ap := AudioStreamPlayer.new()
		ap.stream = stream
		add_child(ap)
		sfx[sname] = ap
	ambient_player = sfx["ambient"]
	var amb = ambient_player.stream
	if amb is AudioStreamWAV:
		amb.loop_mode = AudioStreamWAV.LOOP_FORWARD
		amb.loop_end = amb.data.size() / 2
	elif amb is AudioStreamOggVorbis:
		amb.loop = true
	ambient_player.volume_db = -6.0
	ambient_player.play()


func play_sfx(sname: String, volume_db: float = 0.0) -> void:
	if not sfx.has(sname):
		return
	var ap: AudioStreamPlayer = sfx[sname]
	ap.volume_db = volume_db
	ap.play()


func _noise() -> float:
	return randf_range(-1.0, 1.0)


func _gen_sound(duration: float, f: Callable) -> AudioStreamWAV:
	var rate := 22050
	var n := int(rate * duration)
	var data := PackedByteArray()
	data.resize(n * 2)
	for i in n:
		var s: float = f.call(float(i) / rate)
		data.encode_s16(i * 2, int(clampf(s, -1.0, 1.0) * 32767.0))
	var w := AudioStreamWAV.new()
	w.format = AudioStreamWAV.FORMAT_16_BITS
	w.mix_rate = rate
	w.stereo = false
	w.data = data
	return w
