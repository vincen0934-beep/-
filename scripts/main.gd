extends Node3D
## 진행 담당: 도입, 탁자(준비/보상/상점), 자동 전투, 투구 안의 보스전, 결말, 저장, 입력.
## 규칙은 RunState 와 Fight, 화면은 Stage / BoardView / Hud 가 맡는다.

var SAVE := "user://run.json"
var META := "user://meta.json"
const TABLE_POS := Vector3(0.10, 1.80, 1.42)
const TABLE_PITCH := -19.0
const FIGHT_POS := Vector3(0.0, 1.78, 0.50)
const FIGHT_PITCH := -51.0
const EYE := 1.62                          # 병사의 눈높이
const FLICK_DROP := 0.24                    # 튕기기: 손가락이 내려오는 동안 전투가 멈추는 시간
const DOOR_IN_Z := 6.0                     # 문(z 6.6~7.0)을 지나 이보다 안쪽이면 괴물의 방에 들어온 것

# 깨어나 앉아서 둘러보기. 문을 등지고 앉는다: [좌우 각도(왼쪽 +), 위아래 각도, 돌리는 초, 머무는 초]
const WAKE_YAW := PI                       # 문 반대쪽 (+Z). 일어난 뒤에도 이쪽을 보고 있어 직접 뒤돌아야 문이 보인다
const WAKE_SIT := Vector3(0.0, 0.80, 11.35)    # 앉았을 때의 눈
const GLANCES := [
	[0.0, 0.0, 1.5, 0.9],
	[78.0, 3.0, 1.0, 0.6],
	[-78.0, 3.0, 1.7, 0.6],
]
const PUSH_STAND := Vector3(-0.19, 0.0, 0.53)  # 문을 밀 때 손바닥이 닿은 곳에서 내가 서는 자리

const LINES := {
	"give": ["내가 가진 영혼 중에 제일 약한 놈이다."],
	"grow": ["네가 키워 봐. 얼마나 버티나 보자고."],
	"again": ["또 왔군. 남은 게 이런 놈들뿐이야.", "이번 놈은 좀 더 버티려나.", "같은 의자, 같은 얼굴. 병사만 새것이군."],
	"low": ["다음엔 손톱으로도 되겠군.", "그걸 이겼다고 부르나? 겨우 서 있는데.", "숨소리가 여기까지 들린다."],
	"clean": ["상처 하나 없어? 재미없게.", "제법 가르쳤군.", "흠. 저놈, 이름이 뭐랬지?"],
	"win": ["아직 살아 있네.", "작은 게 질기군.", "다음 틈을 긁어 두지.", "좋아. 하나 골라 봐."],
	"parry": ["방패를 쓸 줄 아는군. 누가 가르쳤지?", "그 쇳소리, 거슬려."],
	"bell": ["그 종소리는 오랜만이군.", "종은 내가 치는 건데."],
	"elite": ["저걸 고르다니, 욕심이 났군."],
	"pact_yes": ["그래야지. 한쪽이면 충분해.", "잘 골랐어. 아플 거다."],
	"pact_no": ["착하기는. 오래 못 가지."],
	"possess": ["이번엔 네가 받아 봐."],
	"boss1": ["못이 어디 박히는지 잘 봐."],
	"boss2": ["실이 보이면 이미 늦은 거야."],
	"boss3": ["이제 내 손으로 하지."],
	"boss_win": ["거기서 보니 내가 어떻더냐?", "그 자리, 어울리던데.", "내려다보던 놈이 올려다보니 어때."],
	"dead": ["약한 놈이라고 했잖아.", "꺼졌군. 다음 놈을 줄까?", "손가락 두 개면 치울 수 있어."],
	"final": ["계약은 끝났다. 문은 열려 있어."],
	"flick": ["도와줄까? 첫 번째는 그냥 해주지."],
	"shop": ["피로 살래, 조각으로 살래?", "천천히 골라. 나는 시간이 많아."],
}

var mode := "boot"                         # title scene walk table fight practice boss result
var run: RunState
var fight: Fight
var ai: AutoAI
var stage: Stage
var board: BoardView
var hud: Hud
var sfx
var opt := {"mouse": 1.0, "bright": 1.0, "master": 1.0, "sfx": 1.0, "music": 0.8, "shake": true, "bob": true, "subtitle": true, "fullscreen": false, "res": "1280x720", "quality": "auto", "show_fps": false}
# 화질: [계단 현상 줄이기, 3D 를 그리는 크기의 비율, 빛 번짐]. 글자와 메뉴는 늘 또렷하다
const LEVELS := [[Viewport.MSAA_4X, 1.0, true], [Viewport.MSAA_2X, 1.0, true], [Viewport.MSAA_2X, 0.8, true], [Viewport.MSAA_DISABLED, 0.7, true], [Viewport.MSAA_DISABLED, 0.55, false]]
const QUALITY := {"auto": "자동", "high": "높음", "mid": "보통", "low": "낮음"}
const QUALITY_LEVEL := {"high": 0, "mid": 2, "low": 4}
const RESOLUTIONS := ["1280x720", "1600x900", "1920x1080", "2560x1440"]
var meta := {"intro_seen": false, "enemies": {}, "items": {}, "lines": [], "runs": 0, "wins": 0, "duos": {}, "flick_told": false, "tutorial": false}
var speed := 1
var acc := 0.0
var t := 0.0
var last_summary: Array = []
var last_line := {}
var ending := ""
var tried := {}
var paused := false
var devour_cam := 0.0                      # 잡아먹히는 장면의 시선 (_devour_look). 0 이면 쓰지 않는다
var devour_shake := 0.0
var web := OS.has_feature("web")            # 브라우저에서 하는 중
var locked := false                        # 웹: 브라우저가 마우스를 붙잡고 있다
var locked_at := 0                         # 웹: 붙잡은 때
var unlocked_at := -9999                   # 웹: 브라우저가 마우스를 놓은 때
var save_on := true                        # 시험할 때는 끈다
var quiet := false                         # 시험 중: 마우스를 붙잡지 않고, 창이 뒤로 가도 멈추지 않는다

# 연출
var scene_id := 0                          # 바뀌면 진행 중이던 연출은 그만둔다
var skipping := false
var skippable := false
const SKIP_SEC := 3.0                      # 도입에서 스페이스를 이만큼 누르고 있으면 책상 앞으로 간다
var in_intro := false                      # 다른 방에서 눈을 뜰 때부터 의자에 앉을 때까지
var skip_hold := 0.0
var skip_ready := false                    # 메뉴에서 누른 스페이스가 이어지지 않게, 한 번 뗀 뒤부터 센다
var tweens: Array = []
var busy := false

# 튕기기
var mouse_at := Vector2(-999, -999)
var flick_u: Fight.Unit = null             # 손가락이 내려오는 중인 적
var flick_t := 0.0

# 튜토리얼: 첫 판의 첫 전투 앞에서 튕기기를 직접 해 본다
enum Tut { OFF, HELLO, WAIT, CLICK, DID, TRY, GOOD, END }
const TUT_STOP := 0.6                      # 처음에는 공격 준비가 이만큼 남았을 때 시간을 멈추고 기다린다
const TUT_MISS := 2                        # 이만큼 놓치면 다시 멈추고 알려 준다
var tut := Tut.OFF
var tut_t := 0.0
var tut_wind := false                      # 적이 공격을 준비하는 것을 봤다
var tut_miss := 0

# 시점
var look := Vector2.ZERO                   # 탁자에서 둘러보기 (도)
var dragging := false
var base_xf := Transform3D.IDENTITY        # 탁자/전투 시점의 기준
var want_xf := Transform3D.IDENTITY
var free_cam := false                      # 연출이 카메라를 직접 움직인다
var zoom := 0.0
var zoom_to := 0.0
var yaw := 0.0
var pitch := 0.0
var walker: CharacterBody3D
var walk_phase := 0.0
# 도입의 문: 0 닫힘, 1 열림, 2 방에 들어옴(쾅 닫히기를 기다림), 3 쾅 닫혀 잠김
var door_phase := 0
var door_wait := 0.0
var door_push := 0                        # 문을 미는 손: 0 아님, 1 다가가 손바닥을 댐, 2 미는 중
var push_t := 0.0
var door_jolt := 0.0                       # 문이 닫힐 때 시점이 흔들리는 세기
var vm: Node3D                             # 투구 안에서 보이는 두 손
var vm_r: Node3D
var vm_l: Node3D
var press := {"attack": false, "dodge": false, "parry": false}
var bob := 0.0
var strike_a := 0.0
var thrust_a := 0.0                         # 치명 일격: 깊이 찌른 정도
var swat_a := 0.0                           # 쳐낸 순간 왼팔이 받는 충격
var freeze := 0.0                           # 쳐낸 순간 멎는 시간 (판정에는 영향이 없다)
var fall_a := 0.0


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	DB.boot()
	_load_meta()
	if web:
		opt["fullscreen"] = false              # 브라우저는 누르지 않으면 전체화면을 허락하지 않는다
	sfx = load("res://scripts/sfx.gd").new()
	add_child(sfx)
	stage = Stage.new()
	stage.process_mode = Node.PROCESS_MODE_PAUSABLE
	add_child(stage)
	stage.setup(sfx)
	board = BoardView.new()
	board.process_mode = Node.PROCESS_MODE_PAUSABLE
	stage.add_child(board)
	board.setup(stage, sfx, load("res://fonts/NanumGothic-Bold.ttf"))
	board.said.connect(_on_event)
	hud = Hud.new()
	hud.process_mode = Node.PROCESS_MODE_ALWAYS
	add_child(hud)
	hud.setup(self)
	_make_walker()
	_make_hands()
	for k in opt:
		set_opt(k, opt[k])
	if web:
		get_viewport().size_changed.connect(func(): _level(level))
	to_title()


# ================================================================ 설정과 저장
func set_opt(k: String, v) -> void:
	opt[k] = v
	match k:
		"bright":
			stage.env.tonemap_exposure = 1.15 * float(v)
		"sfx":
			AudioServer.set_bus_volume_db(AudioServer.get_bus_index("SFX"), linear_to_db(maxf(0.0001, v)))
		"music":
			AudioServer.set_bus_volume_db(AudioServer.get_bus_index("Music"), linear_to_db(maxf(0.0001, v)))
		"master":
			AudioServer.set_bus_volume_db(0, linear_to_db(maxf(0.0001, v)))
		"quality":
			_level(QUALITY_LEVEL.get(v, 1 if web else 0))
		"fullscreen", "res":
			_apply_window()
	_save_meta()


var level := 0                             # 지금 쓰는 LEVELS 의 번호
var pace_t := 0.0                          # 자동 화질: 프레임을 재는 중
var pace_n := 0
var pace_was := 0.0                        # 화질을 낮추기 전의 프레임 시간 (0 이면 낮춘 적 없음)
var pace_mode := ""                        # 같은 장면끼리만 견준다
var pace_miss := 0                         # 낮춰도 빨라지지 않은 횟수


func _level(n: int) -> void:
	level = n
	pace_t = -1.0                              # 바꾼 직후의 버벅임은 재지 않는다
	pace_n = 0
	var vp := get_viewport()
	vp.msaa_3d = LEVELS[n][0]
	vp.scaling_3d_scale = LEVELS[n][1]
	if web:                                    # 아주 큰 화면에서도 3D 는 1080p 만큼만 그린다
		vp.scaling_3d_scale *= minf(1.0, sqrt(1920.0 * 1080.0 / maxf(1.0, DisplayServer.window_get_size().x * DisplayServer.window_get_size().y)))
	stage.env.glow_enabled = LEVELS[n][2]


# 자동 화질: 1.5초 동안 1초에 48장을 못 그리면 한 단계 낮춘다. 두 번 낮춰도 그대로인데
# 그럭저럭 나오면(1초에 25장 이상) 화질 탓이 아니므로 되돌린다
func _pace(delta: float) -> void:
	if opt["quality"] != "auto" or quiet or mode == "title" or pace_miss >= 2:
		return
	if delta > 2.0 or mode != pace_mode or paused:      # 다른 탭에 가 있었거나 장면이 바뀌었다
		pace_mode = mode
		pace_was = 0.0
		pace_t = -1.0
		pace_n = 0
		return
	pace_t += delta
	if pace_t <= 0.0:
		return
	pace_n += 1
	if pace_t < 1.5 or pace_n < 4:
		return
	var each := pace_t / pace_n
	pace_t = 0.0
	pace_n = 0
	if pace_was > 0.0:
		pace_miss = pace_miss + 1 if each > pace_was * 0.93 else 0
		pace_was = 0.0
		if pace_miss >= 2 and each < 1.0 / 25.0:
			_level(1 if web else 0)
			return
	if each > 1.0 / 48.0 and level < LEVELS.size() - 1:
		pace_was = each
		_level(mini(level + (2 if each > 1.0 / 25.0 else 1), LEVELS.size() - 1))


# 전체화면과 창 크기. 시험 중(화면 밖 창)에는 창을 건드리지 않는다
func _apply_window() -> void:
	if DisplayServer.get_name() == "headless" or quiet:
		return
	if opt["fullscreen"]:
		DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_FULLSCREEN)
		return
	if DisplayServer.window_get_mode() != DisplayServer.WINDOW_MODE_WINDOWED:
		DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_WINDOWED)
	if web:                                    # 크기는 브라우저 창을 따른다
		return
	var r := str(opt["res"]).split("x")
	if r.size() != 2:
		return
	var want := Vector2i(int(r[0]), int(r[1]))
	var scr := DisplayServer.screen_get_usable_rect(DisplayServer.window_get_current_screen())
	want = want.min(scr.size)                  # 화면보다 크면 화면에 맞춘다
	DisplayServer.window_set_size(want)
	DisplayServer.window_set_position(scr.position + (scr.size - want) / 2)


func _write(path: String, d: Dictionary) -> void:
	if not save_on:
		return
	var f := FileAccess.open(path + ".tmp", FileAccess.WRITE)      # 쓰다가 꺼져도 이전 저장이 남는다
	if f == null:
		return
	f.store_string(JSON.stringify(d))
	f.close()
	DirAccess.rename_absolute(ProjectSettings.globalize_path(path + ".tmp"), ProjectSettings.globalize_path(path))


func _read(path: String) -> Dictionary:
	if not FileAccess.file_exists(path):
		return {}
	var d = JSON.parse_string(FileAccess.get_file_as_string(path))
	return d if d is Dictionary else {}


func _save_meta() -> void:
	_write(META, {"opt": opt, "meta": meta})


func _load_meta() -> void:
	var d := _read(META)
	opt.merge(d.get("opt", {}), true)
	meta.merge(d.get("meta", {}), true)


func has_save() -> bool:
	return save_on and _read(SAVE).has("phase")


func save_run() -> void:
	for k in run.seen_items:
		meta["items"][k] = true
	_save_meta()
	if run.phase in ["dead", "done"]:
		if save_on and FileAccess.file_exists(SAVE):
			DirAccess.remove_absolute(ProjectSettings.globalize_path(SAVE))
	else:
		_write(SAVE, run.to_dict())


# ================================================================ 연출 도구
func begin_scene(can_skip := true) -> int:
	scene_id += 1
	for w in tweens:
		if w.is_valid():
			w.kill()
	tweens = []
	skipping = false
	skippable = can_skip
	busy = true
	return scene_id


func end_scene() -> void:
	busy = false
	skipping = false
	skippable = false


func can_skip() -> bool:
	return mode == "walk" or busy and skippable


func alive(id: int) -> bool:
	return id == scene_id


# 연출용 기다림. 건너뛰면 곧바로 끝나고, 멈춰 있는 동안에는 흐르지 않는다
func wait(sec: float) -> void:
	var left := sec
	while left > 0.0 and not skipping:
		await get_tree().process_frame
		if not paused:
			left -= get_process_delta_time()
	if skipping:
		for w in tweens:
			if w.is_valid():
				w.custom_step(1000.0)
		await get_tree().process_frame


func tween() -> Tween:
	var w := stage.create_tween()
	tweens.append(w)
	if skipping:
		w.set_speed_scale(1000.0)
	return w


func cam_to(p: Vector3, target: Vector3, sec: float, fov := 60.0) -> void:
	free_cam = true
	var xf := Transform3D(Basis.IDENTITY, p).looking_at(target, Vector3.UP if absf((target - p).normalized().y) < 0.98 else Vector3.FORWARD)
	if sec <= 0.0:
		stage.cam.transform = xf
		stage.cam.fov = fov
		return
	var from := stage.cam.transform
	var f0 := stage.cam.fov
	var w := tween()
	w.set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	w.tween_method(func(k: float):
		stage.cam.transform = from.interpolate_with(xf, k)
		stage.cam.fov = lerpf(f0, fov, k), 0.0, 1.0, sec)


func fade(a: float, sec: float) -> void:
	var w := tween()
	w.tween_property(hud.fade, "color:a", a, sec)


# 악마의 말. 같은 말을 연달아 하지 않는다
func say(k: String, sec := 3.4) -> void:
	var list: Array = LINES[k]
	var i := randi() % list.size()
	if list.size() > 1 and last_line.get(k, -1) == i:
		i = (i + 1) % list.size()
	last_line[k] = i
	hud.say(list[i], sec)
	stage.mind.devil_talk = list[i]
	stage.mind.devil_talk_t = 2.6 + minf(2.4, list[i].length() * 0.09)
	sfx.say("chuckle" if k in ["low", "dead", "pact_yes", "possess"] else "breath", 0.0, 0.8, true)
	if not meta["lines"].has(list[i]):
		meta["lines"].append(list[i])


func mouse(captured: bool) -> void:
	if DisplayServer.get_name() == "headless" or quiet:
		return
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED if captured else Input.MOUSE_MODE_VISIBLE


# 웹: 브라우저는 클릭한 직후에만 마우스를 붙잡게 해 주고, Esc 를 누르면 게임에 알리지 않고 놓아 버린다
func free_mouse() -> bool:
	return web and mode in ["walk", "practice", "boss"] and Input.mouse_mode != Input.MOUSE_MODE_CAPTURED


func _watch_mouse() -> void:
	var now := Input.mouse_mode == Input.MOUSE_MODE_CAPTURED
	if locked and not now and not paused and mode in ["walk", "practice", "boss"]:
		unlocked_at = Time.get_ticks_msec()
		set_paused(true)
	if now and not locked:
		locked_at = Time.get_ticks_msec()
	locked = now


# ================================================================ 타이틀
func to_title() -> void:
	begin_scene(false)
	tut = Tut.OFF
	in_intro = false
	_leave_helmet()
	if board.hero.get_parent() != board:
		board.hero.reparent(board, false)
	board.clear()
	board.hero.visible = false
	fight = null
	run = null
	paused = false
	get_tree().paused = false
	mode = "title"
	mouse(false)
	stage.shut_door()
	door_phase = 0
	door_push = 0
	stage.chair_out(true)
	stage.me.show_as("off")
	stage.devil_look = Vector3(0.6, 1.7, 2.5)
	stage.feel("joy", 0)
	hud.hint = ""
	hud.close_modal()
	hud.fade.color.a = 1.0
	cam_to(Vector3(1.05, 1.62, 1.75), Vector3(0.42, 1.52, -0.9), 0.0, 58.0)
	sfx.play_bgm("bgm_title")
	sfx.ambient("amb_room", 0.6)
	sfx.ambient("amb_candle", 0.4)
	sfx.ambient("amb_drone", 0.0)
	hud.refresh()
	fade(0.0, 1.5)
	end_scene()


func new_run(intro: bool) -> void:
	run = RunState.new()
	var r := RandomNumberGenerator.new()
	r.randomize()
	run.start(r.randi() % 1000000)
	meta["runs"] = int(meta["runs"]) + 1
	last_summary = []
	ending = ""
	zoom_to = 0.0
	stage.show_run(run)
	board.scars = 0
	hud.sel = []
	hud.card = -1
	if intro:
		_intro()
	else:
		_receive()


# ================================================================ 도입
func _make_walker() -> void:
	walker = CharacterBody3D.new()
	var c := CollisionShape3D.new()
	var cap := CapsuleShape3D.new()
	cap.radius = 0.28
	cap.height = 1.7
	c.shape = cap
	c.position.y = 0.87
	walker.add_child(c)
	stage.add_child(walker)
	walker.position = Vector3(0, 0.02, 11.3)
	for m in stage.find_children("*", "MeshInstance3D", true, false):
		if str(m.name).begins_with("Room") or m.name in ["Door", "ChairP", "ChairD", "Table"]:
			m.create_trimesh_collision()


func _intro() -> void:
	var id := begin_scene()
	mode = "scene"
	in_intro = true
	skip_hold = 0.0
	skip_ready = false
	door_jolt = 0.0
	hud.refresh()
	sfx.play_bgm("")
	hud.fade.color.a = 1.0
	stage.feel("joy", 1)
	stage.chair_out(true)
	stage.shut_door()
	stage.me.show_as("off")
	walker.position = Vector3(0, 0.02, 11.3)
	var lie := Vector3(0.0, 0.24, 10.75)
	cam_to(lie, lie + Vector3(0, 2.0, 0.16), 0.0, 64.0)      # 머리가 문 쪽. 윗몸을 일으키면 문을 등진다
	await wait(1.0)
	if not alive(id): return
	sfx.play("call", -4.0)
	await wait(2.4)
	if not alive(id): return
	sfx.play("call", 0.0, 0.93)
	hud.say("…일어나.", 2.4)
	await wait(1.8)
	for k in 2:                                # 눈을 두 번 깜박인다
		if not alive(id): return
		fade(0.25 - 0.1 * k, 0.35)
		await wait(0.75)
		if not alive(id): return
		fade(1.0 if k == 0 else 0.85, 0.16)
		await wait(0.24)
	if not alive(id): return
	fade(0.0, 0.9)
	await wait(1.2)
	# 윗몸을 일으켜 잠시 앉아 있다가, 왼쪽 벽과 오른쪽 벽을 한 번씩 본다. 시야는 기울지 않는다
	sfx.play("breath", -2.0, 1.1)
	for g in GLANCES:
		if not alive(id): return
		var dir := Basis.from_euler(Vector3(deg_to_rad(g[1]), WAKE_YAW + deg_to_rad(g[0]), 0)) * Vector3.FORWARD
		cam_to(WAKE_SIT, WAKE_SIT + dir, g[2], 64.0)
		await wait(g[2] + g[3])
	if not alive(id): return
	# 바닥을 짚고 4초에 걸쳐 일어난다
	sfx.play("dust", -3.0)
	sfx.play("breath", 2.0, 1.2)
	var eye := Vector3(0, 1.62, 11.3)
	cam_to(Vector3(0.1, 0.55, 11.2), Vector3(0.35, 0.0, 11.85), 1.7, 64.0)
	stage.me.rise_yaw = WAKE_YAW
	await wait(0.6)                            # 고개가 앞으로 돌아온 뒤에 바닥을 짚는 손이 보인다
	if not alive(id): return
	stage.me.show_as("rise")
	await wait(1.15)
	if not alive(id): return
	sfx.play("tick_step", 10.0, 0.5)
	cam_to(eye, eye + Vector3(0, -0.02, 1), 2.25, 64.0)
	await wait(2.3)
	if not alive(id): return
	door_phase = 0
	door_push = 0
	door_wait = 0.0
	if skipping:                               # 건너뛰기: 앉아서 병사를 받는 자리로
		_receive()
		return
	yaw = WAKE_YAW
	pitch = 0.0
	mode = "walk"
	walk_phase = 0.0
	stage.me.drive = false
	stage.me.show_as("follow")
	free_cam = false
	end_scene()
	skippable = true
	mouse(true)


func _walk(delta: float) -> void:
	var mv := Vector2(float(Input.is_physical_key_pressed(KEY_D)) - float(Input.is_physical_key_pressed(KEY_A)), float(Input.is_physical_key_pressed(KEY_S)) - float(Input.is_physical_key_pressed(KEY_W)))
	mv = test_move if test_move != Vector2.ZERO else mv.limit_length(1.0)
	var dir := Basis(Vector3.UP, yaw) * Vector3(mv.x, 0, mv.y)
	var go := dir * 2.3
	if door_push > 0:
		go = _push_door(delta)
	walker.velocity = Vector3(go.x, -3.0 if not walker.is_on_floor() else -0.2, go.z)
	walker.move_and_slide()
	var v := Vector2(walker.velocity.x, walker.velocity.z).length()
	var old := walk_phase
	walk_phase += v * delta * 3.6
	stage.me.phase = walk_phase
	if floorf(old / PI) != floorf(walk_phase / PI):
		sfx.play("step", -6.0, randf_range(0.7, 0.85))
	var b := sin(walk_phase * 2.0) * 0.018 * minf(v, 1.0) if opt["bob"] else 0.0
	if door_phase == 1 and walker.position.z < DOOR_IN_Z:        # 문턱을 넘어 방에 들어왔다
		door_phase = 2
		door_wait = 3.0
	door_jolt = move_toward(door_jolt, 0.0, delta * 2.5)
	var j := Vector3(sin(t * 61.0), sin(t * 47.0 + 1.3), 0.0) * 0.025 * door_jolt
	stage.cam.transform = Transform3D(Basis.from_euler(Vector3(pitch + j.y * 0.4, yaw, 0)), walker.position + Vector3(0, 1.62 + b, 0) + j)
	stage.cam.fov = 64.0
	stage.devil_look = stage.cam.position
	hud.hint = {"door": "[E] 문 열기", "chair": "[E] 앉기", "": ""}[_near()]


# 문 앞으로 다가가 손바닥을 대고, 문이 밀리는 만큼 따라 걷는다. 이번 프레임의 걷는 속도를 돌려준다
func _push_door(delta: float) -> Vector3:
	push_t += delta
	yaw = lerp_angle(yaw, 0.0, 1.0 - exp(-delta * 7.0))
	pitch = lerpf(pitch, -0.10, 1.0 - exp(-delta * 7.0))
	var to := stage.me.push_point() + PUSH_STAND - walker.position
	to.y = 0.0
	if door_push == 1:
		if to.length() < 0.5 or push_t > 1.6:
			stage.me.reach_to = 1.0
		if stage.me.reach >= 1.0 and (to.length() < 0.05 or push_t > 2.4):      # 막혀도 문은 열린다
			door_push = 2
			sfx.play("door")
			stage.open_door(1.8)
	elif stage.door.rotation.y > deg_to_rad(35.0):      # 나머지는 문이 제 무게로 열린다
		door_push = 0
		stage.me.reach_to = 0.0
	return to.normalized() * minf(2.3, to.length() * (7.0 if door_push == 1 else 30.0))


# 지금 바라보며 쓸 수 있는 것
func _near() -> String:
	var p := stage.cam.position
	var f := -stage.cam.basis.z
	var d := Vector3(0, 1.1, 6.8) - p
	if door_phase == 0 and stage.door.rotation.y < 0.01 and Vector2(d.x, d.z).length() < 2.6 and Vector2(f.x, f.z).normalized().dot(Vector2(d.x, d.z).normalized()) > 0.75:
		return "door"
	d = stage.chair.position + Vector3(0, 1.0, 0) - p
	if p.z < 6.0 and Vector2(d.x, d.z).length() < 2.0 and f.dot(d.normalized()) > 0.35:
		return "chair"
	return ""


# 뒤에서 문이 세게 닫히고 잠긴다. 다시 열 수 없다
func _slam_door() -> void:
	door_phase = 3
	stage.slam_door(0.22)
	sfx.play_later("slam", 0.2, 4.0, 0.62)
	sfx.play_later("boom", 0.2, 0.0, 0.55)
	sfx.play_later("lock", 0.75, 0.0, 0.8)
	get_tree().create_timer(0.2, false).timeout.connect(func(): door_jolt = 1.0)


func _use() -> void:
	match _near():
		"door":
			stage.me.push_on = stage.door
			door_push = 1
			push_t = 0.0
			door_phase = 1
		"chair":
			hud.hint = ""
			_sit()


func _sit() -> void:
	var id := begin_scene()
	mode = "scene"
	mouse(false)
	free_cam = true
	hud.hint = ""
	stage.me.drive = true
	var chair := stage.chair
	var turn := Basis(Vector3.UP, Stage.CHAIR_OUT_ROT)
	var near := Transform3D(turn, Stage.CHAIR_OUT + turn * Vector3.FORWARD * Stage.CHAIR_SLIDE)      # 내 뒤에 붙은 의자
	var home := Transform3D(Basis.IDENTITY, Stage.CHAIR_IN)
	var stand := near * Vector3(0, 1.62, Player.STAND_Z - Stage.CHAIR_IN.z)                           # 의자 바로 앞에 선 눈
	# --- 의자 왼쪽으로 돌아가 의자를 등지고 선다
	var from := stage.cam.position
	var path := Curve3D.new()
	path.add_point(from)
	var front := from.x > 0.3 and from.z < 2.6      # 오른쪽 앞에서는 탁자와 의자 사이로 지나간다
	if front:
		path.add_point(Vector3(0.45, 1.62, 1.52), Vector3(0.35, 0, 0.0), Vector3(-0.3, 0, 0.0))
	elif from.x > 0.9 and from.z < 3.3:
		path.add_point(Vector3(1.25, 1.62, 3.45), Vector3(0.1, 0, -0.3), Vector3(-0.3, 0, 0.1))
	if from.z > 2.7 and not front:
		path.add_point(Vector3(-0.78, 1.62, 2.95), Vector3(0.1, 0, 0.45), Vector3(-0.02, 0, -0.35))
	path.add_point(stand, Vector3(0.25, 0, -0.25) if front else Vector3(-0.28, 0, 0.3))
	var y0 := yaw
	var p0 := pitch
	var sec := clampf(path.get_baked_length() / 1.5, 0.7, 2.8)
	var w := tween()
	w.tween_method(func(k: float):
		var e := smoothstep(0.0, 1.0, k)
		var look_y := lerp_angle(y0, Stage.CHAIR_OUT_ROT, e) if front else lerp_angle(lerp_angle(y0, 0.12, smoothstep(0.0, 0.45, k)), Stage.CHAIR_OUT_ROT, smoothstep(0.55, 1.0, k))
		var b := sin(stage.me.phase * 2.0) * 0.014 if opt["bob"] else 0.0
		stage.cam.transform = Transform3D(Basis.from_euler(Vector3(lerpf(p0, -0.22, e), look_y, 0)), path.sample_baked(e * path.get_baked_length()) + Vector3(0, b, 0)), 0.0, 1.0, sec)
	await wait(sec + 0.1)
	if not alive(id): return
	# --- 의자가 보던 방향 그대로 내 뒤로 다가와 붙는다
	sfx.play("chair")
	w = tween()
	w.tween_property(chair, "position", near.origin, 0.75).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	w.parallel().tween_property(stage.cam, "rotation:x", -0.42, 0.75).set_trans(Tween.TRANS_SINE)
	await wait(0.8)
	if not alive(id): return
	# --- 앉는다
	var me := stage.me
	me.seat = near * home.affine_inverse()
	me.down = 0.0
	me.table = 0.0
	me.show_as("sit")
	sfx.play("creak", 4.0)
	var c0 := near.affine_inverse() * stage.cam.transform
	var c1 := Transform3D(Basis.from_euler(Vector3(-0.30, 0, 0)), Vector3(0.05, 1.56, -0.16))
	w = tween()
	w.tween_method(func(k: float):
		me.down = k
		var c := c0.interpolate_with(c1, smoothstep(0.0, 1.0, k))
		c.origin.y -= 0.04 * sin(k * PI)
		stage.cam.transform = near * c, 0.0, 1.0, 1.0)
	await wait(1.05)
	if not alive(id): return
	# --- 앉은 채 의자째 짧은 쪽으로 돌아 탁자로 당겨 앉는다
	sfx.play("chair", 0.0, 0.9)
	var c2 := home.affine_inverse() * Transform3D(_basis(-6.0), TABLE_POS)
	w = tween()
	w.tween_method(func(k: float):
		var e := smoothstep(0.0, 1.0, k)
		var x := Transform3D(Basis(Vector3.UP, lerpf(Stage.CHAIR_OUT_ROT, 0.0, smoothstep(0.0, 0.8, k))), near.origin.lerp(home.origin, e))
		chair.transform = x
		me.seat = x * home.affine_inverse()
		me.table = smoothstep(0.72, 1.0, k)
		stage.cam.transform = x * c1.interpolate_with(c2, e)
		stage.cam.fov = lerpf(64.0, 60.0, e), 0.0, 1.0, 1.5)
	await wait(1.55)
	if not alive(id): return
	sfx.play("lock", -4.0)
	_receive(id)


func _basis(p: float) -> Basis:
	return Basis.from_euler(Vector3(deg_to_rad(p), 0, 0))


func _dir(p: float, y := 0.0) -> Vector3:
	return Basis.from_euler(Vector3(deg_to_rad(p), deg_to_rad(y), 0)) * Vector3.FORWARD


# 악마가 병사를 던져 준다. 도입을 건너뛰어도, 다시 도전해도 여기로 모인다
func _receive(id := -1) -> void:
	if id < 0 or not alive(id):
		id = begin_scene()
	mode = "scene"
	in_intro = false
	free_cam = true
	mouse(false)
	hud.hint = ""
	hud.close_modal()
	hud.refresh()
	stage.chair.position = Stage.CHAIR_IN
	stage.chair.rotation.y = 0.0
	stage.shut_door()
	door_phase = 0
	door_push = 0
	stage.me.sit_down()
	sfx.play_bgm("bgm_normal")
	sfx.ambient("amb_drone", 0.0)
	var first: bool = not meta["intro_seen"]
	cam_to(TABLE_POS, TABLE_POS + _dir(-6.0), 0.0 if hud.fade.color.a > 0.5 else 0.5)
	stage.devil_look = TABLE_POS
	fade(0.0, 0.7)
	board.clear()
	board.hero.visible = false
	stage.feel("joy", 2)
	var d := stage.devil
	await wait(0.6)
	if not alive(id): return
	# --- 손이 탁자 뒤로 넘어가 아래로 들어간다
	stage.devil_look = Vector3(-0.35, 0.9, -0.5)
	d.bow = 1.0
	d.hold_at(Vector3(-0.36, 1.36, -1.27), "reach", 0.3)
	await wait(0.55)
	if not alive(id): return
	d.hold_at(Vector3(-0.32, 0.78, -1.30), "reach", 0.3)
	sfx.play("creak", 2.0, 0.8)
	await wait(0.6)
	if not alive(id): return
	for i in 3:                                # 아래를 더듬는다
		d.hold_at(Vector3(-0.32 + [0.12, -0.1, 0.04][i], 0.76 + 0.03 * i, -1.30), "reach", 0.2)
		sfx.play("shard", -2.0, 0.55 + 0.08 * i)
		await wait(0.3)
		if not alive(id): return
	# --- 하나를 움켜쥐고 꺼내 보인다
	board.hold_hero()
	d.hold_at(Vector3(-0.32, 0.80, -1.30), "clutch", 0.15)
	sfx.play("equip", 0.0, 0.7)
	await wait(0.35)
	if not alive(id): return
	d.hold_at(Vector3(-0.36, 1.50, -1.27), "clutch", 0.3)
	await wait(0.5)
	if not alive(id): return
	d.bow = 0.0
	stage.devil_look = TABLE_POS
	d.hold_at(Vector3(-0.26, 1.50, -0.86), "show", 0.35)
	cam_to(Vector3(-0.04, 1.66, 0.50), Vector3(-0.12, 1.50, -0.7), 1.5, 52.0)
	say("give" if first or meta["runs"] <= 1 else "again")
	await wait(2.5)
	if not alive(id): return
	# --- 뒤로 젖혔다가 탁자 위로 던진다
	d.hold_at(Vector3(-0.36, 1.72, -1.08), "cock", 0.28)
	await wait(0.5)
	if not alive(id): return
	d.hold_at(Vector3(-0.14, 1.40, -0.56), "open", 0.13)
	cam_to(Vector3(0.0, 1.66, 0.95), Vector3(0, 1.1, -0.1), 0.6)
	await wait(0.2)
	if not alive(id): return
	board.toss_in(3.4)
	await wait(0.7)
	if not alive(id): return
	cam_to(Vector3(0.0, 1.50, 0.62), Vector3(0, 1.13, -0.05), 1.9, 50.0)
	d.release()
	await wait(3.2)
	if not alive(id): return
	d.bow = 0.0
	d.release()
	if skipping:                               # 던지는 움직임도 끝난 자리로
		board.clear()
		stage.devil_look = TABLE_POS
	board.hero_at(Vector2(0, 1.5))
	if board.hero_act != "kneel":
		board.act("kneel")
	say("grow")
	await wait(2.4)
	if not alive(id): return
	meta["intro_seen"] = true
	_save_meta()
	end_scene()
	mode = "naming"
	hud.show_name()


func _first_crack() -> void:                   # 이름을 붙인 뒤: 손톱으로 틈을 긁는다
	var id := begin_scene()
	mode = "scene"
	board.act("look")                          # 이름을 얻고 일어선다
	stage.devil.hold_at(Stage.at(Vector2(0.6, -5.2), 0.1), "scratch", 0.25, true)
	await wait(0.5)
	if not alive(id): return
	sfx.play("claw", 6.0)
	stage.devil.hold_at(Stage.at(Vector2(0.2, -2.8), 0.1), "scratch", 0.35, true)
	await wait(0.8)
	if not alive(id): return
	stage.devil.release()
	end_scene()
	if meta["tutorial"]:
		to_table()
	else:
		_start_tutorial()


# ================================================================ 탁자
func to_table() -> void:
	mode = "table"
	free_cam = false
	fight = null
	hud.fade.color.a = minf(hud.fade.color.a, 1.0)
	fade(0.0, 0.5)
	mouse(false)
	look = Vector2.ZERO
	stage.me.sit_down()
	stage.show_run(run)
	stage.feel("joy", 1)
	sfx.play_bgm("bgm_normal")
	if board.fight != null:
		board.clear()
	board.hurt_ratio = clampf(1.0 - run.hp / (run.max_hp() * 0.5), 0.0, 1.0)
	if not board.hero.visible or board.hero_act in ["dead", ""]:
		board.hero_at(Vector2(0, 3.0))
		board.act("rest")
	if run.phase in ["prep", "boss_prep"]:
		for u in run.encounter().units:
			meta["enemies"][u["e"]] = true
	save_run()
	hud.refresh()


# 도입에서 스페이스를 누르고 있는 시간. 떼면 빠르게 줄어든다
func _hold_skip(delta: float) -> void:
	var down := Input.is_physical_key_pressed(KEY_SPACE)
	if not down:
		skip_ready = true
	skip_hold = skip_hold + delta if down and skip_ready else maxf(0.0, skip_hold - delta * 8.0)
	if skip_hold >= SKIP_SEC:
		_receive()


## 모든 버튼이 지나가는 곳
func act(k: String, a = null) -> void:
	match k:
		"play":                                    # 처음 화면의 게임 시작: 하던 판이 있으면 잇고, 없으면 처음부터
			if has_save():
				_continue()
			else:
				new_run(true)
			return
		"new":
			if not busy or mode == "title":
				new_run(not meta["intro_seen"])
			return
		"new_intro":
			new_run(true)
			return
		"continue":
			_continue()
			return
		"title":
			to_title()
			return
		"quit":
			get_tree().quit()
			return
		"resume":
			set_paused(false)
			return
		"skip_scene":
			set_paused(false)
			skip()
			return
		"name":
			if mode == "naming":
				run.name = a
				mode = "picking"
				hud.show_tactic()
			return
		"pick_tactic":
			if mode == "picking" and RunState.TACTICS.has(a):
				run.tactic = a
				_first_crack()
			return
		"tutorial":                                # 멈춤 창에서 다시 보기
			if mode == "table" and not busy:
				set_paused(false)
				_start_tutorial()
			return
		"tutorial_next":
			if tut == Tut.HELLO:
				_tut_go(Tut.WAIT)
			elif tut == Tut.END:
				_end_tutorial()
			return
		"tutorial_skip":
			if tut != Tut.OFF:
				_end_tutorial()
			return
		"speed":
			speed = a
			hud.refresh()
			return
		"end_together", "end_alone":
			if mode == "choice":
				_leave("together" if k == "end_together" else "alone")
			return
	if mode != "table" or busy:                # 전환 중에 온 중복 클릭은 버린다
		return
	var ok := false
	var was := run.phase
	match k:
		"swap":
			ok = run.swap(a[0], a[1])
			sfx.play("equip")
		"toggle":
			ok = run.toggle(a)
			sfx.play("equip")
		"sell":
			ok = run.sell(a)
			sfx.play("shard")
		"elite":
			run.choose_elite(a)
			ok = true
		"loot":
			ok = run.take_loot(a)
			sfx.play("equip")
		"pact_item":
			ok = run.take_pact(a)
			sfx.play("equip")
		"skip":
			ok = run.skip_loot()
			sfx.play("shard")
		"pending_swap":
			ok = run.pending_swap(a)
			sfx.play("equip")
		"pending_sell":
			ok = run.pending_sell()
			sfx.play("shard")
		"pending_cancel":
			ok = run.pending_cancel()
			hud.sel = []
		"boon":
			ok = run.take_boon(a)
			sfx.play("magic")
		"buy":
			ok = run.buy(a)
			sfx.play("shard" if ok else "lock")
		"heal":
			ok = run.buy_heal()
			sfx.play("mend")
		"reroll":
			ok = run.reroll()
			sfx.play("shake")
		"leave":
			ok = run.leave_shop()
		"pact":
			ok = run.answer_pact(a)
			if ok:
				_pact_scene(a)
				return
		"start":
			if run.begin_fight():
				hud.sel = []
				if run.phase == "boss":
					_possess()
				else:
					_start_fight()
				return
	if not ok:
		hud.refresh()
		return
	if run.phase == "shop" and was != "shop":
		say("shop")
	to_table()
	_reveal()


# 숨은 조합이 처음 켜진 순간에만 이름이 드러난다
func _reveal() -> void:
	for id in run.sets_on():
		if run.duos.has(id):
			continue
		run.duos[id] = true
		meta["duos"][id] = true
		var st := RunState.set_def(id)
		sfx.play("magic", 2.0, 0.7)
		stage.feel("joy", 3)
		hud.say("숨은 조합 「%s」  %s" % [st["name"], st["desc"]], 6.0)
		save_run()


func _pact_scene(yes: bool) -> void:           # 2초 이내
	var id := begin_scene()
	mode = "scene"
	hud.refresh()
	save_run()
	cam_to(Vector3(0.0, 1.45, 0.62), Stage.at(Vector2(0, 3.0), 1.2), 0.5, 45.0)
	board.act("visor" if yes else "salute")
	if yes:
		sfx.play_later("visor", 0.7, -8.0, 1.3)
	say("pact_yes" if yes else "pact_no")
	await wait(1.9)
	if not alive(id): return
	end_scene()
	to_table()


func _continue() -> void:
	var d := _read(SAVE)
	if d.is_empty():
		return
	run = RunState.new()
	run.from_dict(d)
	last_summary = []
	board.scars = run.wins
	begin_scene(false)
	end_scene()
	stage.chair.position = Stage.CHAIR_IN
	stage.chair.rotation.y = 0.0
	hud.sel = []
	hud.card = -1
	if run.phase == "ending":
		_ending()
	elif not meta["tutorial"] and run.phase == "prep" and run.wins == 0:      # 튜토리얼 도중에 나갔다
		_start_tutorial()
	else:
		to_table()


# ================================================================ 일반전 (자동)
func _start_fight() -> void:
	begin_scene(false)
	end_scene()
	fight = Fight.new()
	fight.setup(run.combat_stats(), run.encounter(), run.fight_seed(), run.tactic)
	fight.purse = run.shards
	flick_u = null
	ai = AutoAI.new()
	ai.setup(fight)
	acc = 0.0
	zoom = 0.0
	zoom_to = 0.0
	mode = "fight"
	board.start(fight, false)
	stage.show_run(run)
	stage.feel("joy", 1)
	sfx.play("crawl")
	if run.elite and run.stage == 3:
		say("elite")
	hud.refresh()


func _step_fight(delta: float) -> void:
	if flick_u != null:                        # 손가락이 내려오는 동안 전투는 멈춰 있다
		flick_t -= delta
		if flick_t > 0.0:
			return
		var cut := flick_u.state == "wind"
		fight.flick(flick_u)
		flick_u = null
		hud.refresh()
		if tut != Tut.OFF:
			_tut_flicked(cut)
	if tut != Tut.OFF and not _tut_step(delta):
		return
	var k := (speed if tut == Tut.OFF else 1) * fight.pace()      # 강한 공격을 준비하는 동안은 느리게
	acc = minf(acc + delta * k, 0.25)
	while acc >= Fight.DT and fight.result == 0:
		acc -= Fight.DT
		fight.step(ai.think())
	board.update(delta * k)
	if fight.result != 0 and not busy:
		_end_fight()


# 마우스 아래의 적. 발끝에서 머리까지의 선에 가까운 것을 고른다
func flick_hover() -> Fight.Unit:
	if mode != "fight" or fight == null or fight.result != 0 or dragging or not tut in [Tut.OFF, Tut.CLICK, Tut.TRY]:
		return null
	var best: Fight.Unit = null
	var bv := 1.0
	for u in fight.units:
		if not fight.flickable(u) or stage.cam.is_position_behind(Stage.at(u.pos)):
			continue
		var a := stage.cam.unproject_position(Stage.at(u.pos))
		var b := stage.cam.unproject_position(Stage.at(u.pos, 1.9 * u.def.size))
		var d := mouse_at.distance_to(Geometry2D.get_closest_point_to_segment(mouse_at, a, b)) / maxf(26.0, a.distance_to(b) * 0.45)
		if d < bv:
			bv = d
			best = u
	return best


func _flick_click() -> void:
	var u := flick_hover()
	if u == null or flick_u != null:
		return
	if not fight.can_flick(u):
		sfx.play("lock")
		return
	flick_u = u
	flick_t = FLICK_DROP
	board.finger_down(u)


# ---------------------------------------------------------------- 튜토리얼
# 연습 상대는 망치 든 시종 하나. 이번 판의 체력, 조각, 진행은 건드리지 않는다
func _start_tutorial() -> void:
	save_run()
	begin_scene(false)
	end_scene()
	free_cam = false
	hud.sel = []
	hud.card = -1
	var enc := EncounterDef.new()
	enc.units = [{"e": "hammerer", "x": 0.0, "y": -2.0}] as Array[Dictionary]
	var body := RunState.new()                 # 장비 없는 병사: 언제 다시 봐도 똑같이 흘러간다
	body.start(1)
	fight = Fight.new()
	fight.setup(body.combat_stats(), enc, 1, run.tactic)
	fight.drill = true
	fight.units[0].jab_cd = 9999.0             # 평타 없이 큰 공격만 보여 준다
	flick_u = null
	ai = AutoAI.new()
	ai.setup(fight)
	acc = 0.0
	zoom = 0.0
	zoom_to = 0.0
	look = Vector2.ZERO
	mode = "fight"
	mouse(false)
	stage.me.sit_down()
	stage.show_run(run)
	stage.feel("joy", 1)
	sfx.play_bgm("bgm_normal")
	board.start(fight, false)
	sfx.play("crawl")
	fade(0.0, 0.5)
	tut_miss = 0
	_tut_go(Tut.HELLO)


func _tut_go(to: Tut) -> void:
	tut = to
	tut_t = 2.4
	tut_wind = false
	hud.refresh()


# 돌려주는 값: 전투가 흐르는가 (false 면 시간이 멈춰 있다)
func _tut_step(delta: float) -> bool:
	var u: Fight.Unit = fight.units[0]
	match tut:
		Tut.HELLO, Tut.CLICK, Tut.END:
			return false
		Tut.WAIT:
			if u.state == "wind" and u.st <= u.total * TUT_STOP:
				_tut_go(Tut.CLICK)
				return false
		Tut.DID, Tut.GOOD:
			u.cd = maxf(u.cd, 2.0)             # 글을 읽는 동안은 덤비지 않는다
			tut_t -= delta
			if tut_t <= 0.0:
				_tut_go(Tut.TRY if tut == Tut.DID else Tut.END)
				return tut == Tut.TRY
		Tut.TRY:
			if u.state == "wind":
				tut_wind = true
				if tut_miss >= TUT_MISS and u.st <= u.total * TUT_STOP:
					tut_miss = 0
					_tut_go(Tut.CLICK)
					return false
			elif tut_wind:                     # 튕기지 못한 채 공격이 나갔다
				tut_wind = false
				tut_miss += 1
				hud.tut_note("늦었다. 붉은 ! 가 뜨면 테두리가 다 차기 전에 눌러야 한다. 한 번 더 온다.")
	return true


func _tut_flicked(cut: bool) -> void:
	tut_wind = false
	if not cut:
		hud.tut_note("너무 일렀다. 머리 위에 붉은 ! 가 떠 있을 때 튕겨야 공격이 끊긴다.")
	elif tut == Tut.CLICK:
		_tut_go(Tut.DID)
	else:
		_tut_go(Tut.GOOD)


func _end_tutorial() -> void:
	tut = Tut.OFF
	flick_u = null
	meta["tutorial"] = true
	_save_meta()
	to_table()


func _end_fight() -> void:
	var id := begin_scene(false)
	var f := fight
	last_summary = f.summary()
	var won := f.result == 1
	if won:
		board.act("win")
		sfx.play("win", -8.0)
	else:
		sfx.play("lose")
	await wait(1.6)
	if not alive(id): return
	var full := run.max_hp()
	run.finish_fight(won, f.hp, _killer(f), f.flick_spent)
	if not won:
		_dead(id)
		return
	board.scars += 1
	board.clear()
	board.hero_at(f.pos, f.face)
	board.act("rest")
	run_comment(f, full)
	end_scene()
	to_table()


func _killer(f: Fight) -> String:
	var k := ""
	for n in f.stats["taken"]:
		if k == "" or f.stats["taken"][n] > f.stats["taken"][k]:
			k = n
	return k


func run_comment(f: Fight, full: int) -> void:
	if f.hp <= 5 or f.hp < full * 0.13:
		say("low")
		stage.feel("joy", 4)
	elif f.stats["taken"].is_empty():
		say("clean")
	elif f.stats["bell"] > 0 and randf() < 0.6:
		say("bell")
	elif f.stats["parry"] >= 2 and randf() < 0.6:
		say("parry")
	else:
		say("win")


func _dead(id: int) -> void:
	save_run()
	_leave_helmet()
	mode = "scene"
	hud.refresh()
	stage.feel("joy", 5)
	board.hero.visible = true
	cam_to(board.hero.position + Vector3(0.08, 0.34, 0.26), board.hero.position + Vector3(0.08, 0.02, 0), 1.2, 50.0)
	sfx.play_bgm("bgm_gameover")
	await wait(1.4)
	if not alive(id): return
	say("dead")
	sfx.say("laugh", 0.0, 0.85, true)
	await wait(1.7)
	if not alive(id): return
	await _devour(id)
	if not alive(id): return
	board.hero.visible = false                             # 병사는 먹혔다
	_devour_end()
	stage.feel("joy", 2)
	await wait(1.5)
	if not alive(id): return
	cam_to(TABLE_POS, Stage.at(Vector2.ZERO, 0.0) + Vector3(0, 0.05, -0.25), 0.0, 55.0)
	end_scene()
	mode = "result"
	hud.refresh()
	fade(0.0, 1.4)


# 악마가 나를 잡아먹는다. 불이 꺼지고, 초점 없는 눈이 나를 보다가, 턱이 빠지고, 입안으로 삼켜진다. 끝나면 깜깜하다
func _devour(id: int) -> void:
	var d := stage.devil
	var eye := stage.cam.global_position
	# 고개를 들면 악마가 웃고 있다
	cam_to(eye, d.head_world(), 0.4, 46.0)
	await wait(0.75)
	if not alive(id): return
	# 1. 불이 꺼졌다 켜지면 웃음이 사라지고 눈의 초점이 없다
	hud.fade.color = Color(0, 0, 0, 1)
	hud.say("", 0.0)
	sfx.play_bgm("", 0.15)
	sfx.voice.stop()
	sfx.play("candle", 2.0, 0.7)
	stage.set_dread(1.0, eye)
	stage.cam.near = 0.006
	d.devour(eye)
	d.start_action("still")
	d.act_dur = 99.0
	d.tilt = 0.0
	await wait(0.5)
	if not alive(id): return
	hud.fade.color = Color(0, 0, 0, 0)
	devour_cam = 1.0
	sfx.ambient("amb_drone", 0.8)
	sfx.play("heart", 4.0, 0.8)
	var w := tween()
	stage.cam.fov = 34.0
	w.tween_property(stage.cam, "fov", 27.0, 1.5)
	w.parallel().tween_property(d, "tilt", 0.38, 1.5).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)      # 고개가 천천히 꺾인다
	await wait(0.8)
	if not alive(id): return
	if not skipping:
		sfx.play("heart", 6.0, 0.8)
	await wait(0.7)
	if not alive(id): return
	# 2. 깜빡, 코앞이다. 입이 소리 없이 벌어지기 시작한다
	hud.fade.color.a = 1.0
	stage.cam.fov = 46.0
	sfx.play("creak", 8.0, 0.55)
	d.tilt = -0.16
	d.key.light_energy = 0.5                   # 가까워진 얼굴이 하얗게 날아가지 않게
	d.bite_near = 0.72
	d.forced_face = {"EyesWide": 1.0, "Smile": 0.5, "Brow": 0.0}
	await wait(0.16)
	if not alive(id): return
	hud.fade.color.a = 0.0
	sfx.play("heart", 7.0, 0.8)
	w = tween()
	w.tween_method(_jaw, 0.0, 0.5, 0.9).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN)
	w.parallel().tween_property(d, "tilt", 0.0, 0.9).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	await wait(0.95)
	if not alive(id): return
	# 3. 턱이 빠지고 송곳니가 돋으며 달려든다
	sfx.play("crunch", 0.0, 0.9)
	sfx.play("shriek")
	w = tween()
	w.tween_method(_jaw, 0.5, 1.4, 0.24).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	w.parallel().tween_property(d, "fang", 1.0, 0.3).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	w.parallel().tween_property(d, "bite_grab", 1.0, 0.3)
	w.parallel().tween_property(d, "bite_near", 1.0, 0.42).set_trans(Tween.TRANS_QUART).set_ease(Tween.EASE_IN)
	w.parallel().tween_property(self, "devour_shake", 1.0, 0.4)
	w.parallel().tween_property(d.key, "position", eye + Vector3(0.05, 0.05, 0.03), 0.42)      # 벌어진 입속이 보이게 빛이 앞으로 온다
	w.parallel().tween_property(stage.cam, "fov", 72.0, 0.42).set_trans(Tween.TRANS_QUART).set_ease(Tween.EASE_IN)
	w.parallel().tween_property(self, "devour_cam", 2.0, 0.42).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN)
	# 4. 입이 화면을 덮고, 이빨 사이로 빨려 들어간다
	w.tween_property(d, "bite_pt", Vector3(0, 4.86, 1.0), 0.5)
	w.tween_property(d, "bite_pt", Vector3(0, 4.92, 0.88), 0.2).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	w.parallel().tween_method(_jaw, 1.4, 0.0, 0.17).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	w.parallel().tween_property(d.key, "light_energy", 0.1, 0.17)      # 입이 닫히며 빛이 사라진다
	await wait(1.12)
	if not alive(id): return
	# 5. 이빨이 닫힌다. 붉게 번쩍이고, 목구멍을 따라 뱃속으로 내려간다
	sfx.play("crunch", 3.0, 0.75)
	sfx.play("flesh", 6.0, 0.6)
	hud.fade.color = Color(0.32, 0.0, 0.0, 1.0)
	await wait(0.1)
	if not alive(id): return
	d.bite_pt = Vector3(0, 4.86, 0.42)
	_jaw(0.0)
	hud.fade.color = Color(0.2, 0.0, 0.0, 0.0)
	sfx.play("gulp")
	w = tween()
	w.tween_property(d, "bite_pt", Vector3(0, 4.86, -0.18), 1.0).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN)
	w.parallel().tween_property(self, "devour_shake", 0.25, 0.5)
	w.parallel().tween_property(hud.fade, "color", Color(0, 0, 0, 1), 0.55).set_delay(0.45)
	await wait(1.05)
	if not alive(id): return
	hud.fade.color = Color(0, 0, 0, 1)


func _jaw(x: float) -> void:
	stage.devil.forced_face["JawOpen"] = x
	stage.devil.forced_face["UpperLip"] = minf(x, 1.0)
	stage.devil.forced_face["Snarl"] = minf(x * 0.5, 0.6)


# 잡아먹히는 동안의 시선: 1 이면 얼굴을 보고, 2 면 입 속을 본다
func _devour_look() -> void:
	var d := stage.devil
	var k := clampf(devour_cam - 1.0, 0.0, 1.0)
	var target := d.head_point(Vector3(0, 5.16, 0.85)).lerp(d.head_point(d.bite_pt - Vector3(0, 0, 0.6)), k)
	var c := stage.cam
	var s := devour_shake if opt["shake"] else 0.0
	c.look_at_from_position(d.bite_at, target)
	c.rotate_object_local(Vector3.BACK, sin(t * 47.0) * 0.022 * s)
	c.h_offset = sin(t * 71.0) * 0.004 * s
	c.v_offset = sin(t * 59.0 + 1.0) * 0.004 * s


func _devour_end() -> void:
	stage.devil.devour_end()
	stage.cam.v_offset = 0.0
	stage.cam.near = 0.03
	if devour_cam > 0.0:
		sfx.ambient("amb_drone", 0.0)
	devour_cam = 0.0
	devour_shake = 0.0
	if stage.dread > 0.0:
		stage.set_dread(0.0)


# ================================================================ 보스전 (투구 안)
func _make_hands() -> void:
	vm = Node3D.new()
	vm.scale = Vector3.ONE * Stage.U
	vm.visible = false
	stage.cam.add_child(vm)
	var s: Node3D = Figure.scene("soldier").instantiate()
	for n in ["ForeR", "ForeL"]:
		var q: Node3D = s.find_child(n, true, false)
		q.owner = null
		q.get_parent().remove_child(q)
		vm.add_child(q)
		for m in ([q] if q is MeshInstance3D else []) + q.find_children("*", "MeshInstance3D", true, false):
			m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			m.layers = 5
			for i in m.mesh.get_surface_count():
				m.set_surface_override_material(i, Figure.tuned(m.mesh.surface_get_material(i)))
		if n == "ForeR":
			vm_r = q
		else:
			vm_l = q
	s.free()


func _leave_helmet() -> void:
	_devour_end()
	stage.normal_arena()
	vm.visible = false
	hud.helmet.visible = false
	stage.light_figures(1.0)
	stage.cam.near = 0.03
	stage.me.head = false
	fall_a = 0.0
	press = {"attack": false, "dodge": false, "parry": false}


func _possess() -> void:
	var id := begin_scene()
	mode = "scene"
	hud.refresh()
	save_run()
	stage.feel("joy", 3)
	board.clear()
	board.hero_at(Vector2(0, 4.2), Vector2(0, -1))
	board.act("rest")
	cam_to(Vector3(0.0, 1.55, 0.75), Stage.at(Vector2(0, 4.0), 1.0), 1.0, 50.0)
	say("possess")
	sfx.play_bgm("")
	await wait(1.2)
	if not alive(id): return
	stage.devil.reach = 1.0
	stage.devil.hold_at(Stage.at(Vector2(0, 4.1), 4.2), "point", 0.35, true)         # 손가락으로 투구를 누른다
	await wait(0.7)
	if not alive(id): return
	stage.devil.hold_at(Stage.at(Vector2(0, 4.2), 2.0), "point", 0.25, true)
	cam_to(Stage.at(Vector2(0, 5.4), 3.2), Stage.at(Vector2(0, 4.2), 1.7), 0.9, 50.0)
	await wait(0.6)
	if not alive(id): return
	sfx.play("visor")
	fade(1.0, 0.3)
	await wait(1.1)
	if not alive(id): return
	stage.devil.release()
	stage.devil.reach = 0.0
	stage.boss_arena(run.act)                  # 깜깜한 사이에 판이 보스의 무대로 바뀐다
	# 눈을 뜨면 투구 안이다
	board.hero.visible = false
	fight = Fight.new()                        # 시험해 보는 안전한 시간
	var none := EncounterDef.new()
	none.boss = true
	fight.setup(run.combat_stats(), none, 1, run.tactic)
	fight.practice = true
	fight.pos = Vector2(0, 4.6)
	tried = {}
	yaw = 0.0
	pitch = 0.55                               # 고개를 들면 악마가 보인다
	acc = 0.0
	board.start(fight, true)
	_enter_helmet()
	sfx.play("breath", 4.0, 1.3)
	sfx.ambient("amb_breath", 0.8)
	sfx.ambient("amb_drone", 0.5)
	hud.helmet.material.set_shader_parameter("close", 1.0)
	mode = "practice"
	fade(0.0, 0.25)
	var w := tween()
	w.tween_method(func(x: float): hud.helmet.material.set_shader_parameter("close", x), 1.0, 0.0, 1.1)
	await wait(1.1)
	if not alive(id): return
	hud.helmet.material.set_shader_parameter("close", 0.0)
	hud.fade.color.a = 0.0
	end_scene()
	mouse(true)
	hud.say("저 작은 게 매번 이런 걸 상대하고 있었구나.", 4.5)


func _enter_helmet() -> void:
	free_cam = false
	vm.visible = true
	hud.helmet.visible = true
	stage.me.sit_down(true)
	stage.light_figures(0.22)
	stage.cam.near = 0.004
	stage.cam.fov = 74.0
	fall_a = 0.0
	hud.refresh()


func _start_boss() -> void:
	var p := fight.pos
	fight = Fight.new()
	fight.setup(run.combat_stats(), run.encounter(), run.fight_seed(), run.tactic)
	fight.pos = Vector2(p.x, maxf(p.y, 2.0))
	acc = 0.0
	board.start(fight, true)
	mode = "boss"
	for u in run.encounter().units:
		meta["enemies"][u["e"]] = true
	stage.feel("anger" if run.act == 3 else "joy", 3)
	sfx.play_bgm("bgm_boss")
	sfx.play("gong")
	say("boss%d" % run.act)
	hud.refresh()


func _intent() -> Dictionary:
	var mv := Vector2(float(Input.is_physical_key_pressed(KEY_D)) - float(Input.is_physical_key_pressed(KEY_A)), float(Input.is_physical_key_pressed(KEY_S)) - float(Input.is_physical_key_pressed(KEY_W)))
	mv = test_move if test_move != Vector2.ZERO else mv.limit_length(1.0)
	var w := mv.rotated(-yaw)
	var face := Vector2(-sin(yaw), -cos(yaw))
	var it := {"move": w, "face": face, "attack": press["attack"], "block": Input.is_mouse_button_pressed(MOUSE_BUTTON_RIGHT) or test_block, "parry": press["parry"], "dodge": Vector2.ZERO}
	if press["dodge"]:
		it["dodge"] = w if w.length() > 0.1 else -face
	return it


# 시험용 입력 (tools/play_test.gd)
var test_move := Vector2.ZERO
var test_block := false


func _step_boss(delta: float) -> void:
	freeze = maxf(0.0, freeze - delta)
	acc = minf(acc + delta * (0.08 if freeze > 0.0 else 1.0), 0.1)
	while acc >= Fight.DT and fight.result == 0:
		acc -= Fight.DT
		var it := _intent()
		press = {"attack": false, "dodge": false, "parry": false}
		if mode == "practice":
			if it["move"].length() > 0.1: tried["move"] = true
			if it["attack"]: tried["attack"] = true
			if it["block"]: tried["block"] = true
			if it["parry"]: tried["parry"] = true
			if it["dodge"] != Vector2.ZERO: tried["dodge"] = true
		fight.step(it)
	board.update(delta)
	_helmet_view(delta)
	if mode == "practice":
		if tried.size() >= (5 if fight.can_roll() else 4) and not busy:
			tried["go"] = tried.get("go", 0.0) + delta
			if tried["go"] > 0.8:
				_start_boss()
	elif fight.result != 0 and not busy:
		_end_boss()


# 왼팔 패링: 방패를 몸 안쪽(오른쪽)으로 감았다가, 손등으로 후려치듯 왼쪽 바깥 위로 뿌리고, 천천히 거둔다
const SWAT_KEYS := [                       # 시간, 자리, 회전
	[0.00, Vector3(-0.52, -0.42, -0.42), Vector3(0.25, PI - 0.45, -0.15)],
	[0.10, Vector3(0.10, -0.20, -0.46), Vector3(0.12, PI + 0.55, 0.45)],
	[0.17, Vector3(-0.18, -0.03, -0.60), Vector3(0.02, PI - 0.05, 0.05)],
	[0.26, Vector3(-0.56, 0.06, -0.50), Vector3(-0.12, PI - 1.05, -0.55)],
	[0.42, Vector3(-0.62, 0.02, -0.46), Vector3(-0.08, PI - 1.15, -0.60)],
	[0.72, Vector3(-0.52, -0.42, -0.42), Vector3(0.25, PI - 0.45, -0.15)],
]


func swat_pose(at: float) -> Array:
	for i in range(1, SWAT_KEYS.size()):
		var a: Array = SWAT_KEYS[i - 1]
		var b: Array = SWAT_KEYS[i]
		if at <= b[0]:
			var k := smoothstep(a[0], b[0], at)
			return [(a[1] as Vector3).lerp(b[1], k), (a[2] as Vector3).lerp(b[2], k)]
	return [SWAT_KEYS[-1][1], SWAT_KEYS[-1][2]]


func _helmet_view(delta: float) -> void:
	var f := fight
	var v := f.moving.length()
	bob += v * delta * 2.7
	var b := Vector2(sin(bob) * 0.03, absf(cos(bob)) * 0.05) * minf(v / 3.0, 1.0) if opt["bob"] else Vector2.ZERO
	var h := EYE + b.y
	var roll := 0.0
	var p := pitch
	if f.dodge_t > 0.0:                        # 몸을 낮춰 미끄러진다
		var k := sin((1.0 - f.dodge_t / Fight.DODGE_TIME) * PI)
		h -= 0.75 * k
		if opt["bob"]:
			roll = -0.16 * k * signf(f.dodge_dir.dot(Vector2(cos(yaw), -sin(yaw))))
	if f.result < 0:                           # 쓰러진다
		fall_a = move_toward(fall_a, 1.0, delta * 1.4)
		h = lerpf(h, 0.22, fall_a * fall_a)
		roll = 1.2 * fall_a * fall_a
	var c := stage.cam
	c.transform = Transform3D(Basis.from_euler(Vector3(p, yaw, roll)), Stage.at(f.pos, h) + Basis(Vector3.UP, yaw) * Vector3(b.x * Stage.U, 0, 0))
	var s := board.shake if opt["shake"] else 0.0
	c.h_offset = sin(t * 71.0) * s * 0.004
	c.v_offset = cos(t * 57.0) * s * 0.004
	stage.devil_look = c.position
	stage.me.look_at_pos = c.position
	# --- 두 손
	strike_a = move_toward(strike_a, 0.0, delta * 4.5)
	var sway := Vector3(b.x * 0.6, -b.y * 0.5 + sin(t * 1.7) * 0.006, 0)
	var rp := Vector3(0.38, -0.44, -0.26)
	var rr := Vector3(-0.95, PI + 0.28, 0.1)
	if f.swing >= 0.0:
		rp = Vector3(0.44, -0.12, -0.24)
		rr = Vector3(-1.75, PI - 0.25, 0.3)
	elif strike_a > 0.0:
		rp = Vector3(0.10, -0.32, -0.40).lerp(rp, 1.0 - strike_a)
		rr = Vector3(0.05, PI + 1.0, -0.4).lerp(rr, 1.0 - strike_a)
	var lp := Vector3(-0.52, -0.42, -0.42)
	var lr := Vector3(0.25, PI - 0.45, -0.15)
	if thrust_a > 0.0:                         # 치명 일격: 칼을 곧게 찔러 넣고, 잠깐 버틴 뒤 뽑는다
		thrust_a = maxf(0.0, thrust_a - delta * 1.5)
		var th := smoothstep(0.0, 0.45, thrust_a)
		rp = rp.lerp(Vector3(0.20, -0.27, -0.62), th)
		rr = Vector3(lerpf(rr.x, -0.42, th), lerpf(rr.y, PI + 0.30, th), lerpf(rr.z, 0.0, th))
		c.position += Basis(Vector3.UP, yaw) * Vector3(0, 0, -0.35 * Stage.U * th)
	if f.swat >= 0.0:
		var sw := swat_pose(f.swat)
		lp = sw[0]
		lr = sw[1]
		rp += Vector3(0.10, -0.06, 0.12)
	swat_a = move_toward(swat_a, 0.0, delta * 5.0)
	lp += Vector3(0.05, -0.03, 0.10) * swat_a
	lr += Vector3(0.0, 0.25, 0.2) * swat_a
	if f.blocking:
		lp = Vector3(-0.17, -0.02, -0.50)
		lr = Vector3(0.06, PI - 0.1, 0.0)
		rp += Vector3(0.12, -0.12, 0.1)
	var k1 := 1.0 - exp(-delta * 26.0)
	vm_r.position = vm_r.position.lerp(rp + sway, k1)
	vm_r.rotation = vm_r.rotation.lerp(rr, k1)
	var k2 := 1.0 - exp(-delta * 45.0) if f.swat >= 0.0 else k1      # 휘두르는 팔은 늘어지지 않는다
	vm_l.position = vm_l.position.lerp(lp + sway * 0.8, k2)
	vm_l.rotation = vm_l.rotation.lerp(lr, k2)


func _end_boss() -> void:
	var id := begin_scene(false)
	var f := fight
	last_summary = f.summary()
	var won := f.result == 1
	sfx.play_bgm("")
	if won:
		sfx.play("gong", 2.0, 0.7)
		stage.feel("anger", 3)
	else:
		sfx.play("lose")
	await wait(2.6 if won else 2.0)
	if not alive(id): return
	fade(1.0, 0.5)
	await wait(0.6)
	if not alive(id): return
	mouse(false)
	run.finish_fight(won, f.hp, _killer(f))
	_leave_helmet()
	sfx.ambient("amb_breath", 0.0)
	sfx.ambient("amb_drone", 0.0)
	var last := Figure.SLASH
	var off := {}
	if f.blocking or f.counter_t > 0.8:
		last = Figure.BLOCK
		off = Figure.BLOCK_OFF
	elif f.dodge_cd > f.dodge_max_now() - 1.0:
		last = {"Body": Vector3(0.6, 0, 0), "ShinL": Vector3(1.2, 0, 0), "LegL": Vector3(-1.0, 0, 0), "ShinR": Vector3(1.4, 0, 0)}
	board.clear()
	fight = null
	stage.me.sit_down()
	board.hero_at(f.pos, f.face)
	if not won:
		board.act("dead")
		hud.fade.color.a = 0.0
		_dead(id)
		return
	board.scars += 1
	# 탁자 위에서 올려다보던 눈이 의자로 돌아온다. 병사가 방금 내 자세를 따라 한다
	mode = "scene"
	board.hero_at(Vector2(0, 1.5), Vector2(0, 1))
	board.last_pose = last
	board.last_off = off
	board.act("mimic")
	cam_to(Vector3(0, 1.45, 0.55), Stage.at(Vector2(0, 1.5), 1.0), 0.0, 45.0)
	fade(0.0, 0.7)
	if run.phase == "ending":
		save_run()
		await wait(1.8)
		if alive(id):
			_ending()
		return
	await wait(1.7)
	if not alive(id): return
	board.act("look")
	say("boss_win")
	await wait(1.8)
	if not alive(id): return
	end_scene()
	to_table()


# ================================================================ 결말
func _ending() -> void:
	var id := begin_scene(false)
	mode = "scene"
	hud.refresh()
	stage.me.sit_down()
	stage.show_run(run)
	stage.feel("neutral", 0)
	board.hero_at(Vector2(0, 1.5))
	board.act("look")
	sfx.play_bgm("")
	cam_to(TABLE_POS, TABLE_POS + _dir(-4.0), 1.2)
	fade(0.0, 0.6)
	await wait(1.4)
	if not alive(id): return
	say("final", 4.0)
	await wait(3.2)
	if not alive(id): return
	sfx.play("door")
	stage.open_door(2.0)
	stage.me.show_as("off")
	cam_to(Vector3(0, 1.75, 2.4), Vector3(0, 1.45, 7.0), 2.2, 58.0)       # 처음 방의 문이 열린다
	await wait(2.4)
	if not alive(id): return
	for k in 4:
		sfx.play_later("tick_step", k * 0.32, 14.0)
	await wait(1.4)
	if not alive(id): return
	cam_to(Vector3(0.0, 1.6, 0.9), Stage.at(Vector2(0, 3.5), 1.0), 1.4, 48.0)
	board.hero_at(Vector2(0, 3.5))
	board.act("look")
	await wait(1.5)
	if not alive(id): return
	end_scene()
	mode = "choice"
	var v := hud._open_modal("%s 올려다본다" % Hud.josa(run.name, "이", "가"), 480)
	hud.modal.get_child(0).color.a = 0.25       # 병사가 보이도록 창은 아래에 둔다
	var p: Control = v.get_parent()
	p.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	p.grow_vertical = Control.GROW_DIRECTION_BEGIN
	p.offset_top = -30
	p.offset_bottom = -30
	v.add_child(hud._label("문이 열려 있다. 뒤에서 작은 쇳소리가 따라온다.", 17, Hud.INK, null, true))
	v.add_child(hud._button("손에 올려 함께 나간다", func(): act("end_together"), true, 20))
	v.add_child(hud._button("혼자 떠난다", func(): act("end_alone"), true, 20))


func _leave(how: String) -> void:
	hud.close_modal()
	ending = how
	var id := begin_scene(false)
	mode = "scene"
	stage.me.drive = true
	stage.me.phase = 0.0
	if how == "together":
		sfx.play("mend")
		stage.me.show_as("carry")
		board.hero.reparent(stage.cam, false)
		board.hero.position = Player.PALM
		board.hero.rotation = Vector3(0, PI, 0)
	else:
		board.act("salute")
		stage.me.show_as("follow")
	cam_to(Vector3(0.7, 1.68, 1.9), Vector3(0.1, 1.5, 7.0), 1.6, 60.0)
	await wait(1.6)
	for z in [4.4, 7.2, 10.5]:
		if not alive(id): return
		cam_to(Vector3(0, 1.64, z), Vector3(0, 1.6, z + 6.0), 1.7, 60.0)
		for k in 3:
			sfx.play_later("step", k * 0.55, -5.0, 0.8)
			if how == "alone" and z < 10.0:
				sfx.play_later("tick_step", k * 0.55 + 0.2, 12.0 - z)
		await wait(1.7)
	if not alive(id): return
	fade(1.0, 1.4)
	sfx.play("win")
	await wait(1.8)
	if not alive(id): return
	if board.hero.get_parent() != board:
		board.hero.reparent(board, false)
	stage.me.show_as("off")
	board.hero.visible = false
	if not alive(id): return
	run.phase = "done"
	meta["wins"] = int(meta["wins"]) + 1
	save_run()
	end_scene()
	mode = "result"
	hud.refresh()
	fade(0.0, 1.0)


# ================================================================ 사건
func _on_event(k: String, d: Dictionary) -> void:
	match k:
		"hurt":
			hud.red = minf(1.0, 0.45 + d["dmg"] * 0.03)
		"hit", "miss":
			strike_a = 1.0
		"swing":
			strike_a = 0.0
		"swatted":
			swat_a = 1.0
			freeze = 0.12
		"riposte":
			thrust_a = 1.0
			freeze = 0.16
		"wind":
			if mode == "fight" and tut == Tut.OFF and not meta["flick_told"]:      # 첫 일반전에서 적이 처음 공격을 준비할 때 한 번만
				meta["flick_told"] = true
				say("flick", 5.0)
				_save_meta()
		"half":
			if mode == "boss":
				stage.feel("anger" if run.act == 3 else "joy", 5)


# ================================================================ 매 프레임과 입력
func _process(delta: float) -> void:
	if web:
		_watch_mouse()
	_pace(delta)
	get_viewport().disable_3d = mode == "title" and hud.menu != null and hud.menu.age > 2.0      # 처음 화면은 그림이라 뒤의 방을 그리지 않는다
	if paused:
		return
	delta = minf(delta, 0.1)
	t += delta
	if in_intro:
		_hold_skip(delta)
	if door_phase == 2:                        # 방에 들어오고 3초 뒤 문이 쾅 닫힌다 (그 사이 의자에 앉아도)
		door_wait -= delta
		if door_wait <= 0.0:
			_slam_door()
	match mode:
		"walk":
			_walk(delta)
			return
		"fight":
			_step_fight(delta)
		"practice", "boss":
			_step_boss(delta)
			return
		_:
			board.update(delta)
	if free_cam:
		var s := board.shake if opt["shake"] else 0.0
		stage.cam.h_offset = sin(t * 70.0) * s * 0.015
		stage.cam.v_offset = 0.0
		if mode != "title":
			stage.devil_look = stage.cam.position
		if devour_cam > 0.0:
			_devour_look()
		return
	# 탁자와 전투의 시점
	var fgt := mode == "fight"
	zoom = lerpf(zoom, zoom_to if fgt else 0.0, 1.0 - exp(-delta * 7.0))
	var pos := TABLE_POS
	var rot := Vector3(deg_to_rad(TABLE_PITCH + look.y), deg_to_rad(-look.x), 0)
	var fov := 60.0
	if fgt:
		var hp3 := Stage.at(fight.pos * Vector2(0.35 + 0.65 * zoom, 0.0))
		pos = FIGHT_POS.lerp(Vector3(0, 1.48, 0.30) + Vector3(0, 0, fight.pos.y * Stage.U * 0.8), zoom)
		pos.x = lerpf(0.0, hp3.x, 0.3 + 0.7 * zoom)
		rot = Vector3(deg_to_rad(FIGHT_PITCH + look.y), deg_to_rad(-look.x), 0)
		fov = lerpf(51.0, 46.0, zoom)
	elif opt["bob"]:
		pos += Vector3(sin(t * 0.7) * 0.003, sin(t * 1.1) * 0.003, 0)
	var k := 1.0 - exp(-delta * 5.0)
	stage.cam.transform = stage.cam.transform.interpolate_with(Transform3D(Basis.from_euler(rot), pos), k)
	stage.cam.fov = lerpf(stage.cam.fov, fov, k)
	var s := board.shake if opt["shake"] else 0.0
	stage.cam.h_offset = lerpf(stage.cam.h_offset, (0.17 if mode == "table" else 0.0), k) + sin(t * 70.0) * s * 0.006
	stage.cam.v_offset = cos(t * 53.0) * s * 0.006
	# 악마는 싸움을 내려다보고, 아닐 때는 나를 본다
	stage.devil_look = board.hero.position if fgt and fmod(t, 7.0) < 5.0 else stage.cam.position


func set_paused(p: bool) -> void:
	paused = p
	get_tree().paused = p
	if p:
		mouse(false)
		hud.show_pause()
	else:
		hud.close_modal()
		if mode in ["walk", "practice", "boss"]:
			mouse(true)


func skip() -> void:
	if mode == "walk":                         # 걷는 도중에도 건너뛸 수 있다
		_receive()
	elif busy and skippable:
		skipping = true


func _input(e: InputEvent) -> void:
	if e is InputEventMouse:
		mouse_at = e.position
	if e is InputEventKey and e.pressed and not e.echo:
		match e.keycode:
			KEY_ESCAPE:
				if Time.get_ticks_msec() - unlocked_at < 300:      # 방금 이 Esc 로 멈췄다
					pass
				elif paused:
					set_paused(false)
				elif hud.modal.visible:
					if not mode in ["naming", "picking", "choice"]:
						hud.close_modal()
				elif mode != "title":
					set_paused(true)
				get_viewport().set_input_as_handled()
				return
	if paused or hud.modal.visible:
		return
	if e is InputEventMouseButton and e.pressed and free_mouse():      # 이 클릭은 마우스를 붙잡는 데 쓴다
		mouse(true)
		return
	if mode in ["walk", "practice", "boss"]:
		if web and (not locked or Time.get_ticks_msec() - locked_at < 150):      # 붙잡는 순간의 움직임은 튈 수 있다
			pass
		elif e is InputEventMouseMotion and (Input.mouse_mode == Input.MOUSE_MODE_CAPTURED or quiet):
			var s: float = 0.0022 * opt["mouse"]
			yaw = wrapf(yaw - e.relative.x * s, -PI, PI)
			pitch = clampf(pitch - e.relative.y * s, -1.45, 1.45)
	if mode == "walk":
		if e is InputEventKey and e.pressed and not e.echo and e.physical_keycode == KEY_E:
			_use()
	elif mode in ["practice", "boss"]:
		if e is InputEventMouseButton and e.pressed and e.button_index == MOUSE_BUTTON_LEFT:
			press["attack"] = true
		elif e is InputEventKey and e.pressed and not e.echo:
			if e.physical_keycode == KEY_SPACE:
				press["dodge"] = true
			elif e.physical_keycode == KEY_F:
				press["parry"] = true
			elif e.keycode in [KEY_ENTER, KEY_KP_ENTER] and mode == "practice" and not busy:
				_start_boss()


func _unhandled_input(e: InputEvent) -> void:
	if paused or not mode in ["table", "fight"]:
		return
	if e is InputEventMouseButton:
		if e.button_index == MOUSE_BUTTON_RIGHT:
			dragging = e.pressed
		elif e.pressed and e.button_index == MOUSE_BUTTON_LEFT and mode == "fight":
			_flick_click()
		elif e.pressed and e.button_index == MOUSE_BUTTON_WHEEL_UP:
			zoom_to = minf(1.0, zoom_to + 0.25)
		elif e.pressed and e.button_index == MOUSE_BUTTON_WHEEL_DOWN:
			zoom_to = maxf(0.0, zoom_to - 0.25)
		elif e.pressed and e.button_index == MOUSE_BUTTON_MIDDLE:
			look = Vector2.ZERO
	elif e is InputEventMouseMotion and dragging:
		look = (look + Vector2(e.relative.x, -e.relative.y) * 0.16 * opt["mouse"]).clamp(Vector2(-80, -45), Vector2(80, 55))


func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_FOCUS_OUT and not quiet and mode in ["walk", "practice", "boss"] and not paused:
		set_paused(true)
