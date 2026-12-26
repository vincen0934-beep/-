extends SceneTree
## 실제 게임 화면을 띄우고 진짜 키, 마우스 입력과 버튼 클릭으로 진행해 본다 (화면 밖 창).
## godot --path . --audio-driver Dummy --position 6000,6000 --fixed-fps 60 --disable-vsync -s res://tools/play_test.gd -- <intro|skip|chair|flick|tutorial|act1|act2|act3|retry|save|layout|ending|leave|menu>
## 보스전은 사람이 아니라 봇이 키보드와 마우스 입력을 넣는다. 저장은 시험용 파일에만 한다.

var m
var bad := 0
var n := 0
var tag := ""
var held := {}


func _initialize() -> void:
	root.focus_exited.connect(func(): print("      (창이 초점을 잃음, 프레임 %d, 버튼을 누르는 중: %s)" % [Engine.get_process_frames(), held.get("m1", false)]))
	tag = OS.get_cmdline_user_args()[0]
	m = load("res://scenes/main.tscn").instantiate()
	m.quiet = true
	m.SAVE = "user://test_%s_run.json" % tag
	m.META = "user://test_%s_meta.json" % tag
	wipe()
	root.add_child(m)
	go()


func wipe() -> void:
	for p in [m.SAVE, m.META]:
		for q in [p, p + ".tmp"]:
			if FileAccess.file_exists(q):
				DirAccess.remove_absolute(ProjectSettings.globalize_path(q))


func ok(c: bool, what: String, more = "") -> void:
	n += 1
	if not c:
		bad += 1
	print(("통과  " if c else "실패  ") + what + ("" if str(more) == "" else "   [%s]" % str(more)))


func go() -> void:
	await frames(20)
	match tag:
		"intro": await intro()
		"skip": await skip()
		"chair": await chair()
		"flick": await flick()
		"tutorial": await tutorial()
		"act1": await act(1)
		"phases": await phases()
		"act2": await act(2)
		"act3": await act(3)
		"retry": await retry()
		"eaten": await eaten()
		"save": await save()
		"layout": await layout()
		"ending", "ending2", "ending3", "ending4": await ending()
		"leave": await leave()
		"menu": await menu()
	print("%s: %d개 중 실패 %d개" % [tag, n, bad])
	wipe()
	quit(1 if bad else 0)


# ================================================================ 입력
func frames(k: int) -> void:
	for i in k:
		await process_frame


func until(c: Callable, what: String, lim := 3600) -> bool:
	for i in lim:
		if c.call():
			return true
		await process_frame
	ok(false, "기다리다 멈춤: " + what, [m.mode, m.busy, m.run.phase if m.run else ""])
	return false


func key(code: int, down: bool) -> void:
	if held.get(code, false) == down:
		return
	held[code] = down
	var e := InputEventKey.new()
	e.physical_keycode = code
	e.keycode = code
	e.pressed = down
	Input.parse_input_event(e)


func tap(code: int) -> void:
	key(code, true)
	await frames(2)
	key(code, false)
	await frames(1)


func mouse(b: int, down: bool, at := Vector2(640, 360)) -> void:
	var k := "m%d" % b
	if held.get(k, false) == down:
		return
	held[k] = down
	var e := InputEventMouseButton.new()
	e.button_index = b
	e.pressed = down
	e.position = at
	e.global_position = at
	Input.parse_input_event(e)


func turn(dyaw: float, dpitch := 0.0) -> void:
	var e := InputEventMouseMotion.new()
	e.position = Vector2(640, 360)
	e.relative = Vector2(-dyaw, -dpitch) / (0.0022 * m.opt["mouse"])
	Input.parse_input_event(e)


func buttons() -> Array:
	return m.hud.find_children("*", "Button", true, false).filter(func(b): return b.is_visible_in_tree() and not b.is_queued_for_deletion())


func press(b: Button) -> void:
	var p: Node = b.get_parent()
	while p != null and not p is ScrollContainer:
		p = p.get_parent()
	if p != null:
		p.ensure_control_visible(b)
		await frames(2)
	var at: Vector2 = root.get_final_transform() * b.get_global_rect().get_center()
	mouse(MOUSE_BUTTON_LEFT, true, at)
	await frames(2)
	mouse(MOUSE_BUTTON_LEFT, false, at)
	await frames(3)


# 처음 화면의 글자는 그림이라 이름을 따로 갖고 있다
func label(b: Button) -> String:
	return b.text if b.text != "" else b.accessibility_name


func click(text: String, quiet := false) -> bool:
	for b in buttons():
		if label(b).begins_with(text) and not b.disabled:
			await press(b)
			return true
	if not quiet:
		ok(false, "버튼 없음: " + text, buttons().map(label))
	return false


func cards() -> Array:
	return buttons().filter(func(b): return b.toggle_mode and b.text == "" and not b.disabled and m.hud.side_box.is_ancestor_of(b))


# ================================================================ 재는 것
func census() -> Dictionary:
	return {"모두": root.find_children("*", "", true, false).size(), "판": m.board.get_child_count(), "무대": m.stage.get_child_count(), "화면": m.hud.find_children("*", "", true, false).size(),
		"소리": root.find_children("*", "AudioStreamPlayer", true, false).size() + root.find_children("*", "AudioStreamPlayer3D", true, false).size(),
		"병사": soldiers(), "연결": m.board.said.get_connections().size()}


func soldiers() -> int:
	return m.stage.find_children("*", "", true, false).filter(func(x): return x is Figure and x.visible and x.is_visible_in_tree()).size()


func state() -> Dictionary:
	var r: RunState = m.run
	return {"hp": r.hp, "shards": r.shards, "equip": r.equip, "store": r.store, "boons": r.boons, "act": r.act, "stage": r.stage, "phase": r.phase, "wins": r.wins, "name": r.name}


func sig(f: Fight) -> String:
	return "%d %d %d %s %s %s" % [f.result, f.steps, f.hp, f.pos, f.stats, f.rng.state]


func to_first_table(tut := false) -> void:
	m.meta["tutorial"] = not tut                # 튜토리얼은 따로 시험한다
	await until(func(): return m.mode == "naming", "이름 짓기")
	await frames(10)
	await click("이렇게 부른다")
	await until(func(): return m.mode == "picking", "전술 고르기")
	await frames(10)
	await click("수비")
	if tut:
		await until(func(): return m.tut != m.Tut.OFF, "튜토리얼")
		await frames(40)
		return
	await until(func(): return m.mode == "table" and not m.busy, "탁자")
	await frames(40)


# ================================================================ 도입
# 눈을 뜬 뒤 문을 등지고 앉아 왼쪽 벽과 오른쪽 벽을 본다. 문 쪽을 보거나 시야가 기울지 않는다
func look_around() -> void:
	var right := 0.0
	var left := 0.0
	var moved := 0.0
	var back := -1.0
	var tilt := 0.0
	var p0: Vector3 = m.stage.cam.position
	var sat := false
	for i in 1500:
		sat = sat or m.stage.cam.position.y > 0.795
		if sat and m.stage.cam.position.y < 0.79:            # 앉은 눈높이에서 내려가면 바닥을 짚고 일어나기 시작한 것
			break
		if m.hud.fade.color.a < 0.05:
			if right == 0.0 and left == 0.0:
				p0 = m.stage.cam.position
			var x: float = m.stage.cam.basis.z.x      # 문을 등졌으니 오른쪽이 -X
			right = maxf(right, x)
			left = minf(left, x)
			moved = maxf(moved, m.stage.cam.position.distance_to(p0))
			back = maxf(back, m.stage.cam.basis.z.z)
			tilt = maxf(tilt, absf(m.stage.cam.basis.x.y))
		await process_frame
	ok(right > 0.7 and left < -0.7 and moved > 0.5, "일어나기 전에 앉아서 왼쪽 벽과 오른쪽 벽을 본다", [right, left, moved])
	ok(back < 0.1 and tilt < 0.05, "그동안 문 쪽을 보거나 시야가 기울지 않는다", [back, tilt])


func walk_in() -> void:
	await until(func(): return m.mode == "walk", "걷기 시작", 1500)
	ok(absf(wrapf(m.yaw - PI, -PI, PI)) < 0.01 and m.hud.hint == "", "일어나면 문을 등지고 있다", [m.yaw, m.hud.hint])
	for i in 120:                               # 직접 뒤돌아야 문이 나온다
		if absf(m.yaw) < 0.01:
			break
		turn(clampf(-m.yaw, -0.08, 0.08))
		await frames(2)
	ok(absf(m.yaw) < 0.01, "마우스로 뒤돌아 문을 본다", m.yaw)
	var z0: float = m.walker.position.z
	key(KEY_W, true)
	await frames(260)
	ok(m.walker.position.z < z0 - 1.5 and m.walker.position.z > 6.9, "닫힌 문은 지나갈 수 없다", m.walker.position)
	key(KEY_W, false)
	ok(m.hud.hint.contains("문"), "문 앞에서 안내가 나온다", m.hud.hint)
	await tap(KEY_E)
	await until(func(): return m.door_push == 2, "손바닥이 문에 닿음", 200)
	var off := 0.0
	while m.door_push == 2:                     # 미는 동안 손목이 문 면 바로 앞에 붙어 있다
		await process_frame
		var me: Player = m.stage.me
		var w: Vector3 = m.stage.door.global_transform.affine_inverse() * (me.global_transform * me.g["HandR"].origin)
		off = maxf(off, w.distance_to(Player.PUSH_AT))
	ok(off < 0.16, "미는 동안 손바닥이 문에서 떨어지지 않는다", off)
	await until(func(): return m.stage.door.rotation.y > 1.5, "문이 열림", 300)
	key(KEY_W, true)
	for i in 900:
		var d: Vector3 = m.stage.chair.position - m.walker.position
		var want := atan2(-d.x, -d.z)
		turn(clampf(wrapf(want - m.yaw, -PI, PI), -0.05, 0.05), clampf(-0.15 - m.pitch, -0.02, 0.02))
		if m.hud.hint.contains("앉기"):
			break
		await process_frame
	key(KEY_W, false)
	ok(m.hud.hint.contains("앉기"), "의자까지 걸어가면 앉기 안내가 나온다", [m.walker.position, m.stage.chair.position])
	ok(m.door_phase == 2, "방에 들어오면 문이 닫힐 준비를 한다", [m.door_phase, m.walker.position])
	var entered: float = Engine.get_process_frames() - (3.0 - m.door_wait) * 60.0      # --fixed-fps 60: 한 프레임 = 1/60초
	await tap(KEY_E)
	await until(func(): return m.door_phase == 3, "문이 쾅 닫힘", 400)
	var sec: float = (Engine.get_process_frames() - entered) / 60.0
	ok(sec > 2.8 and sec < 3.4, "들어오고 3초 뒤에 닫힌다", sec)
	await frames(40)
	ok(m.stage.door.rotation.y < 0.01, "문이 끝까지 닫혔다", m.stage.door.rotation.y)


func intro() -> void:
	ok(m.mode == "title" and not m.has_save(), "처음 화면, 저장 없음")
	await click("게임 시작")
	await look_around()
	await walk_in()
	await to_first_table()
	ok(state() == {"hp": 40, "shards": 0, "equip": ["", "", "", "", "", "", "", ""], "store": ["", "", "", ""], "boons": [], "act": 1, "stage": 1, "phase": "prep", "wins": 0, "name": "잿불"}, "문과 의자를 거쳐 첫 전투 준비까지 간다", state())
	ok(soldiers() == 1, "탁자 위 병사는 하나", soldiers())
	await fight_once(1)
	ok(m.run.phase == "loot" and m.run.loot.size() == 3 and m.run.wins == 1, "첫 전투를 이기고 보상 화면", state())


# 여러 자리에서 앉아 본다: 의자가 나를 지나치거나 빙 돌지 않고, 던져진 영혼은 나를 보고 무릎을 꿇는다
func chair() -> void:
	m.act("new_intro")
	await frames(5)
	for at in [Vector3(0, 0.02, 4.3), Vector3(1.3, 0.02, 3.6), Vector3(1.35, 0.02, 1.9), Vector3(1.4, 0.02, 2.5), Vector3(1.4, 0.02, 2.9), Vector3(-0.7, 0.02, 1.9), Vector3(-0.9, 0.02, 3.2)]:
		m.begin_scene(false)
		m.end_scene()
		m.hud.fade.color.a = 0.0
		m.stage.chair_out(true)
		var c: Node3D = m.stage.chair
		var face := rad_to_deg(atan2(c.basis.z.x, c.basis.z.z))
		var room: float = c.position.z - 0.59 - 1.14
		ok(face > 45.0 and face < 90.0 and room > 0.75, "의자는 북서와 서 사이를 보고, 탁자와 의자 하나만큼 떨어져 있다", [face, room])
		m.mode = "walk"
		m.free_cam = false
		m.stage.me.show_as("follow")
		m.walker.position = at
		var d: Vector3 = c.position - at
		m.yaw = atan2(-d.x, -d.z)
		m.pitch = -0.2
		await frames(6)
		ok(m.hud.hint.contains("앉기"), "앉기 안내", at)
		await tap(KEY_E)
		var gap := 9.0
		var turned := 0.0
		var cam_turn := 0.0
		var jump := 0.0
		var off := 0.0
		var r0 := c.rotation.y
		var y0: float = m.stage.cam.rotation.y
		var p0: Vector3 = m.stage.cam.position
		for i in 900:
			await process_frame
			if m.stage.me.mode == "follow":
				var e: Vector3 = c.global_transform.affine_inverse() * m.stage.cam.position
				gap = minf(gap, Vector2(maxf(0.0, absf(e.x) - 0.44), maxf(0.0, absf(e.z) - 0.40)).length())
				off = maxf(off, absf(wrapf(c.rotation.y - Stage.CHAIR_OUT_ROT, -PI, PI)))
			turned += absf(wrapf(c.rotation.y - r0, -PI, PI))
			r0 = c.rotation.y
			cam_turn += absf(wrapf(m.stage.cam.rotation.y - y0, -PI, PI))
			y0 = m.stage.cam.rotation.y
			jump = maxf(jump, m.stage.cam.position.distance_to(p0))
			p0 = m.stage.cam.position
			if m.stage.me.mode == "sit" and m.stage.me.table >= 1.0:
				break
		ok(gap > 0.02 and off < 0.001 and rad_to_deg(turned) < 60.0 and jump < 0.12, "의자는 나를 지나치지 않고, 방향 그대로 다가와, 짧게만 돈다",
			"가장 가까울 때 %.2f m, 의자 회전 %.0f도, 시선 회전 %.0f도, 한 프레임 이동 %.3f m" % [gap, rad_to_deg(turned), rad_to_deg(cam_turn), jump])
		ok(c.position.distance_to(Stage.CHAIR_IN) < 0.01 and absf(c.rotation.y) < 0.01, "의자가 탁자 앞 제자리에 온다", c.position)
	await until(func(): return m.board.hero_act == "held", "영혼을 움켜쥠")
	await frames(2)
	ok(m.board.hero.position.y < 1.0 and m.board.hero.position.z < -1.14, "영혼은 탁자 아래에서 나온다", m.board.hero.position)
	await until(func(): return m.board.hero_act == "kneel", "무릎 꿇기")
	await frames(60)
	ok(m.board.hero.global_basis.z.normalized().dot(Vector3.BACK) > 0.99 and absf(m.board.hero.position.y - Stage.FLOOR) < 0.001 and m.board.kneel_a > 0.95, "던져진 영혼이 나를 보고 무릎을 꿇는다", [m.board.hero.position, m.board.kneel_a])
	await to_first_table()
	ok(m.run.phase == "prep" and soldiers() == 1, "그대로 첫 준비 화면까지 간다")


func skip() -> void:
	# 가: 누운 채로 건너뛰기
	await click("게임 시작")
	await frames(30)
	await tap(KEY_ESCAPE)
	ok(m.paused, "연출 중 Esc 로 멈춘다")
	await click("연출 건너뛰기")
	await to_first_table()
	var a := state()
	var ca := census()
	ok(a["phase"] == "prep" and a["equip"].count("") == 8 and a["shards"] == 0 and soldiers() == 1, "도입을 건너뛰어도 같은 첫 준비 화면이고 병사와 보상이 겹치지 않는다", a)
	# 나: 걷는 도중 건너뛰기
	m.act("title")
	await frames(10)
	await click("새게임")
	await until(func(): return m.mode == "walk", "걷기", 1500)
	await tap(KEY_ESCAPE)
	await click("연출 건너뛰기")
	await frames(20)
	await tap(KEY_ESCAPE)                       # 병사를 받는 장면도 건너뛴다
	await click("연출 건너뛰기")
	await to_first_table()
	ok(state() == a and soldiers() == 1, "걷다가 건너뛰고 병사 장면까지 건너뛰어도 상태가 같다", state())
	# 다: 끝까지 걸어서
	m.act("title")
	await frames(10)
	await click("새게임")
	await walk_in()
	await to_first_table()
	ok(state() == a, "직접 걸어 들어온 경우와 건너뛴 경우의 상태가 같다")
	ok(census() == ca, "여러 번 다시 봐도 화면에 남는 것이 늘지 않는다", [ca, census()])


# ================================================================ 전투
# 실제 화면의 자동 전투를 지켜본다. 그동안 온갖 입력을 넣고, 화면 없는 계산과 결과가 같은지 본다
func fight_once(speed := 2, noise := true) -> bool:
	var r: RunState = m.run
	var ref := Fight.new()
	ref.setup(r.combat_stats(), r.encounter(), r.fight_seed(), r.tactic)
	var ai := AutoAI.new()
	ai.setup(ref)
	while ref.result == 0:
		ref.step(ai.think())
	var id := r.enc_id()
	await click("전투 시작")
	if not m.fight:
		ok(false, "전투가 시작되지 않음", m.mode)
		return false
	var f: Fight = m.fight
	await click("%d배속" % speed)
	var i := 0
	while m.fight == f and f.result == 0 and i < 20000:
		i += 1
		if noise:
			key(KEY_W if i % 40 < 20 else KEY_D, i % 20 < 10)
			if i % 25 == 0:
				await tap(KEY_SPACE)
				mouse(MOUSE_BUTTON_RIGHT, i % 50 == 0)
				mouse(MOUSE_BUTTON_LEFT, true, Vector2(8, 360))      # 적이 없는 구석 (적을 누르면 튕기기가 나간다)
				mouse(MOUSE_BUTTON_LEFT, false, Vector2(8, 360))
		await process_frame
	for k in [KEY_W, KEY_D]:
		key(k, false)
	mouse(MOUSE_BUTTON_RIGHT, false)
	ok(sig(f) == sig(ref), "%s %s %d배속: 키와 마우스를 눌러 대도 계산대로 끝난다" % [id, r.tactic, speed], "%.0f초, 체력 %d" % [f.time, f.hp])
	await until(func(): return not m.busy and m.mode in ["table", "result"], "전투 뒤")
	await frames(12)
	return f.result == 1


# 튕기기: 진짜 마우스로 적을 가리키고 눌러 본다
func point(at: Vector2) -> void:
	var e := InputEventMouseMotion.new()
	e.position = root.get_final_transform() * at
	e.global_position = e.position
	Input.parse_input_event(e)


func at_unit(u: Fight.Unit) -> Vector2:
	return m.stage.cam.unproject_position(Stage.at(u.pos, 0.9 * u.def.size))


func flick_at(u: Fight.Unit) -> void:
	var at := at_unit(u)
	point(at)
	await frames(2)
	mouse(MOUSE_BUTTON_LEFT, true, root.get_final_transform() * at)
	await frames(1)
	mouse(MOUSE_BUTTON_LEFT, false, root.get_final_transform() * at)


func flick() -> void:
	await start_at(1, 11)
	m.run.stage = 4                             # 못 든 시종과 망치 든 시종
	m.run.shards = 7
	m.run.equip[0] = "ash_armor"
	m.to_table()
	await frames(10)
	await click("전투 시작")
	var f: Fight = m.fight
	var h: Fight.Unit = f.units[1]
	await until(func(): return h.state == "wind", "망치 준비")
	await frames(2)
	ok(f.pace() == Fight.FLICK_SLOW and m.meta["flick_told"] and m.hud.sub.text == m.LINES["flick"][0], "첫 준비에 악마가 말을 걸고, 강한 공격이라 느려진다", m.hud.sub.text)
	var s0 := f.steps
	await frames(50)
	ok(absi(f.steps - s0 - 20) <= 1, "50프레임에 20걸음 (0.4배)", f.steps - s0)
	point(at_unit(h))
	await frames(2)
	ok(m.flick_hover() == h, "마우스를 올린 적이 표시된다")
	mouse(MOUSE_BUTTON_RIGHT, true)
	await frames(2)
	ok(m.dragging and m.flick_hover() == null, "오른쪽 드래그 중에는 튕기지 않는다")
	mouse(MOUSE_BUTTON_RIGHT, false)
	await flick_at(h)
	await until(func(): return f.flicks == 1, "첫 번째 튕기기", 60)
	ok(h.state == "open" and h.stun > 0.0 and not f.teles.any(func(t): return t.owner == h), "왼쪽 클릭으로 공격이 끊기고 기절한다", [h.state, h.stun])
	ok(m.stage.devil.hold != null and m.stage.devil.hold_pose == "flick", "악마의 손가락이 내려와 있다", m.stage.devil.hold_pose)
	await until(func(): return m.stage.devil.hold == null, "손이 돌아감", 120)
	await flick_at(h)
	await until(func(): return f.flicks == 2, "두 번째 튕기기", 60)
	ok(f.flick_spent == 5 and m.run.shards == 7 and f.pace() == 1.0, "두 번째는 조각 5개. 아직 빠지지 않았다", [f.flick_spent, m.run.shards])
	await flick_at(h)
	await frames(30)
	ok(f.flicks == 2 and buttons().any(func(b): return b.text.begins_with("튕기기 0/2") and b.disabled), "세 번째는 안 되고 버튼이 흐려진다")
	await click("2배속")
	await until(func(): return f.result != 0, "전투 끝", 20000)
	await until(func(): return not m.busy and m.mode in ["table", "result"], "전투 뒤")
	ok(m.run.shards == 2 + (m.run.last_gain if f.result == 1 else 0), "전투가 끝나면 조각 5개가 빠진다", [f.result, m.run.shards, m.run.last_gain])


# 튜토리얼: 멈춰서 한 번, 놓치고, 너무 일찍 누르고, 제때 튕기고, 다시 보기와 건너뛰기까지
func tutorial() -> void:
	m.new_run(false)
	m.run.start(11)
	await until(func(): return m.busy, "장면")
	m.skip()
	await to_first_table(true)
	var f: Fight = m.fight
	var u: Fight.Unit = f.units[0]
	var before := state()
	ok(m.tut == m.Tut.HELLO and f.steps == 0 and before["phase"] == "prep", "전술을 고르면 첫 전투 전에 튜토리얼이 나오고, 읽는 동안 멈춰 있다", [m.tut, f.steps])
	var sk: Button = buttons().filter(func(b): return b.text == "튜토리얼 건너뛰기")[0]
	var sr := sk.get_global_rect()
	ok(sr.end.x > m.hud.root.size.x - 40 and sr.position.y < 40 and sr.size.y < 40, "건너뛰기는 오른쪽 위에 작게 있다", sr)
	await click("해 본다")
	await until(func(): return m.tut == m.Tut.CLICK, "붉은 ! 에서 멈춤", 1800)
	var s0 := f.steps
	await frames(60)
	ok(f.steps == s0 and u.state == "wind" and Fight.strong(u.atk), "강한 공격을 준비하는 순간 멈춰서 기다린다", [f.steps - s0, u.state])
	mouse(MOUSE_BUTTON_LEFT, true, Vector2(8, 360))
	await frames(2)
	mouse(MOUSE_BUTTON_LEFT, false, Vector2(8, 360))
	await frames(20)
	ok(m.tut == m.Tut.CLICK, "빈 곳을 누르면 넘어가지 않는다")
	await flick_at(u)
	await until(func(): return m.tut == m.Tut.DID, "멈춘 채 튕기기", 60)
	ok(u.stun > 0.0 and f.flicks == 0, "공격이 끊기고, 연습에서는 횟수가 줄지 않는다", [u.stun, f.flicks])
	await until(func(): return m.tut == m.Tut.TRY, "직접 해 보기", 600)
	await until(func(): return m.tut_miss == 1, "놓침", 1800)
	ok(m.hud.tut_text.text.begins_with("늦었다") and f.hp == f.max_hp and f.result == 0, "놓치면 늦었다고 알려 주고, 병사는 죽지 않는다", m.hud.tut_text.text)
	await until(func(): return u.state != "wind" and u.touchable(), "준비 전", 600)
	await flick_at(u)
	await until(func(): return m.hud.tut_text.text.begins_with("너무 일렀다"), "너무 일찍 튕김", 60)
	ok(m.tut == m.Tut.TRY, "일찍 튕기면 다시 해 본다")
	await until(func(): return m.tut_miss == 2, "또 놓침", 1800)
	await until(func(): return m.tut == m.Tut.CLICK, "두 번 놓치면 다시 멈춰 준다", 1800)
	await flick_at(u)
	await until(func(): return m.tut == m.Tut.TRY, "다시 직접", 900)
	await until(func(): return u.state == "wind", "준비", 1800)
	await frames(30)
	ok(f.pace() == Fight.FLICK_SLOW, "제때 누를 수 있게 느려진다")
	await flick_at(u)
	await until(func(): return m.tut == m.Tut.END, "제때 튕김", 600)
	await click("싸우러 간다")
	await until(func(): return m.mode == "table" and not m.busy, "탁자")
	await frames(20)
	ok(state() == before and m.meta["tutorial"] and m.fight == null, "끝나면 첫 전투 준비로 가고, 체력과 조각은 그대로다", state())
	await tap(KEY_ESCAPE)
	await click("튜토리얼 다시 보기")
	await frames(10)
	ok(m.tut == m.Tut.HELLO and not m.paused, "멈춤 창에서 다시 볼 수 있다")
	await click("튜토리얼 건너뛰기")
	await frames(10)
	ok(m.mode == "table" and m.tut == m.Tut.OFF and state() == before, "건너뛰면 바로 전투 준비로 간다")
	m.meta["tutorial"] = false                  # 튜토리얼 도중에 처음 화면으로 나갔다가 이어 하기
	m._start_tutorial()
	m.to_title()
	await frames(10)
	m.act("play")
	await frames(10)
	ok(m.tut == m.Tut.HELLO and m.run.name == before["name"], "도중에 나가면 이어 할 때 다시 나온다")


func boss_once(lim := 60 * 240) -> bool:
	var r: RunState = m.run
	var before := [r.equip.duplicate(), r.boons.duplicate(), maxi(r.hp, ceili(r.max_hp() * 0.6))]
	var sip: Dictionary = r.combat_stats()["effects"].get("sip", {})     # 전투 시작 때 회복하는 장비
	before[2] = mini(before[2] + int(sip.get("heal", 0)), r.max_hp())
	await click("투구 안으로 들어간다")
	if not await until(func(): return m.mode == "practice" and not m.busy, "투구 안"):
		return false
	var p0: Vector2 = m.fight.pos
	key(KEY_W, true)
	await frames(20)
	key(KEY_W, false)
	ok(m.fight.pos.y < p0.y - 0.3, "W 를 누르면 앞으로 걷는다", [p0, m.fight.pos])
	mouse(MOUSE_BUTTON_LEFT, true)
	await frames(2)
	mouse(MOUSE_BUTTON_LEFT, false)
	await frames(20)
	mouse(MOUSE_BUTTON_RIGHT, true)
	await frames(8)
	ok(m.fight.blocking, "오른쪽 버튼을 누르면 방패를 든다")
	mouse(MOUSE_BUTTON_RIGHT, false)
	await frames(4)
	key(KEY_F, true)
	await frames(6)
	ok(m.fight.swat >= 0.0 and not m.fight.blocking, "F 를 누르면 왼팔로 패링한다", m.fight.swat)
	key(KEY_F, false)
	await frames(50)
	await tap(KEY_SPACE)
	await until(func(): return m.mode == "boss", "보스 등장", 300)
	var f: Fight = m.fight
	ok([r.equip, r.boons] == [before[0], before[1]] and f.hp == before[2] and f.cnt["block"] == 0 and f.cnt["hit"] == 0, "보스전 시작: 장비와 가호 유지, 체력 %d, 횟수만 초기화" % f.hp, before if f.hp != before[2] else "")
	# 멈춤
	await tap(KEY_ESCAPE)
	var s0: int = f.steps
	await frames(30)
	ok(m.paused and f.steps == s0, "보스전 중 Esc 로 완전히 멈춘다")
	await tap(KEY_ESCAPE)
	await frames(5)
	ok(not m.paused and f.steps > s0, "다시 Esc 로 이어진다")
	var ai := AutoAI.new()
	ai.setup(f)
	ai.react = 0.9
	var i := 0
	while f.result == 0 and i < lim:
		i += 1
		var it := ai.think()
		var face: Vector2 = it["face"]
		var want := atan2(-face.x, -face.y)
		turn(wrapf(want - m.yaw, -PI, PI), 0.1 - m.pitch)
		var mv: Vector2 = it["dodge"] if it["dodge"] != Vector2.ZERO else it["move"]
		var l := mv.rotated(want)
		key(KEY_D, l.x > 0.38)
		key(KEY_A, l.x < -0.38)
		key(KEY_S, l.y > 0.38)
		key(KEY_W, l.y < -0.38)
		mouse(MOUSE_BUTTON_RIGHT, it["block"])
		mouse(MOUSE_BUTTON_LEFT, it["attack"])
		key(KEY_SPACE, it["dodge"] != Vector2.ZERO)
		await process_frame
	for k in [KEY_W, KEY_A, KEY_S, KEY_D, KEY_SPACE]:
		key(k, false)
	mouse(MOUSE_BUTTON_LEFT, false)
	mouse(MOUSE_BUTTON_RIGHT, false)
	ok(f.result != 0, "보스전이 끝난다 (봇이 키 입력으로 조작)", "%s, %.0f초, 남은 체력 %d" % ["승리" if f.result == 1 else "패배", f.time, f.hp])
	await until(func(): return not m.busy and m.mode in ["table", "result", "choice"], "보스전 뒤")
	await frames(12)
	return f.result == 1


func start_at(a: int, sd: int) -> void:
	m.new_run(false)
	m.run.start(sd)
	await until(func(): return m.busy, "장면")
	m.skip()
	await to_first_table()
	if a > 1:
		m.run.act = a
		m.run.equip = ["saw_dagger", "ash_armor", "sauce_shield", "cracked_bell", "lead_heart", "", "", ""] if a == 2 else ["saw_dagger", "ash_armor", "sauce_shield", "cracked_bell", "lead_heart", "coffin_nail", "old_boots", "blood_thread"]
		m.run.boons = ["mercy"] if a == 2 else ["mercy", "love", "courage"]
		m.run.hp = m.run.max_hp()
		m.to_table()
		await frames(10)


# 3막 보스: 체력을 깎아 페이지를 넘기며 손과 얼굴이 들어오는지 화면째로 본다
func phases() -> void:
	await start_at(3, 11)
	m.run.stage = 5
	m.run.phase = "boss_prep"
	m.to_table()
	await frames(10)
	await click("투구 안으로 들어간다")
	await until(func(): return m.mode == "practice" and not m.busy, "투구 안")
	m._start_boss()
	await frames(30)
	var f: Fight = m.fight
	var b := f.boss_main()
	f.hp = 9999
	f._damage(b, int(b.max_hp * 0.36), "direct")
	await frames(240)
	ok(f.units.any(func(u): return u.def.id == "contract_r" and u.alive()) and m.stage.devil.hold != null and m.stage.devil.hold_l != null, "2페이지: 오른손이 들어와 악마의 두 손이 판 위에 있다")
	f._damage(b, int(b.max_hp * 0.34), "direct")
	await frames(300)
	ok(f.units.any(func(u): return u.def.id == "devil_face" and u.alive()) and m.stage.devil.lunge > 0.5, "3페이지: 악마가 얼굴을 판 위로 들이민다", m.stage.devil.lunge)
	f._damage(b, 99999, "direct")
	await until(func(): return not m.busy and m.mode in ["table", "choice"], "보스 뒤", 60 * 30)
	ok(m.stage.devil.lunge == 0.0 and m.stage.devil.hold_l == null, "보스가 쓰러지면 악마가 제자리로 돌아간다", [m.stage.devil.lunge, m.stage.devil.hold_l])


# 한 막을 버튼만 눌러 처음부터 끝까지
func act(a: int) -> void:
	for sd in [11, 12, 13]:
		await start_at(a, sd)
		m.run.tactic = ["guard", "charge", "hunt"][sd % 3]     # 판마다 다른 전술로 끝까지
		var path := []
		var guard := 0
		var k := 0
		while m.run.act == a and m.mode == "table" and guard < 80:
			guard += 1
			var ph: String = m.run.phase
			path.append(ph)
			match ph:
				"prep":
					k += 1
					await fight_once(1 + k % 2)
				"loot", "pact_item":
					await press(cards()[0])
					await click("받는다")
					if m.run.pending != "":
						ok(not buttons().any(func(b): return b.text == "받는다"), "자리가 없으면 고르기 화면이 뜬다")
						await click("새 장비를 판다")
				"boon":
					await press(buttons().filter(func(b): return b.text.contains("\n"))[0])
				"shop":
					for c in cards():
						if is_instance_valid(c) and m.run.shards >= 6:
							await press(c)
							if await click("산다", true):
								if m.run.pending != "":
									var had: int = m.run.shards
									await click("취소하고 다시 고른다")
									ok(m.run.pending == "" and m.run.shards > had, "가득 찬 채 산 물건을 취소하면 값이 돌아온다")
								break
							await press(cards()[0]) if m.hud.card >= 0 else await frames(1)
					await click("체력 12 회복", true)
					await click("자리에서 물러난다")
				"pact":
					await click("받아들인다")
					await until(func(): return not m.busy, "거래 연출")
				"boss_prep":
					await boss_once()
			await until(func(): return not m.busy, "전환")
			await frames(6)
		if m.mode == "result":
			print("      (씨앗 %d: %s 에서 패배. 다음 씨앗으로)" % [sd, m.run.enc_id()])
			await click("처음 화면으로")
			await frames(10)
			continue
		ok((m.run.act == a + 1 and m.run.phase == "prep") if a < 3 else m.mode == "choice", "%d막을 버튼과 키 입력만으로 끝까지 진행" % a, path)
		return
	ok(false, "%d막: 세 씨앗 모두 패배" % a)


# ================================================================ 잡아먹히는 장면
# 끝까지 볼 때, 도중에 처음 화면으로 나갈 때 모두 얼굴, 빛, 카메라가 제자리로 돌아오는가
func eaten() -> void:
	await start_at(1, 11)
	var d: Devil = m.stage.devil
	var look := func() -> Array:
		var out := [d.position, d.body.get_surface_override_material(0), d.face.material_overlay, d.maw.visible, d.body.visible, d.eating, d.hold, d.hold_l, d.forced_face,
			m.stage.cam.near, m.stage.cam.v_offset, m.stage.dread, m.stage.env.ambient_light_energy, d.key.position, d.key.light_energy, d.key.light_color]
		for s in d.face.mesh.get_surface_count():
			out.append(d.face.get_surface_override_material(s))
		for q in m.stage.room_lights:
			out.append(q[0].light_energy)
		for q in m.stage.glass:
			out.append(q.emission_energy_multiplier)
		return out
	var before: Array = look.call()
	for k in 2:
		if k == 1:
			await start_at(1, 11)
		m.run.finish_fight(false, 0, "시험")
		m.board.hero_at(Vector2(0, 2))
		m.board.act("dead")
		m._dead(m.begin_scene(false))
		await until(func(): return d.eating, "불이 꺼진다")
		ok(d.maw.visible and m.stage.dread == 1.0, "불이 꺼지고 눈의 초점이 사라진다")
		await until(func(): return d.bite_near >= 1.0 and d.shape_val["JawOpen"] > 1.2, "입이 벌어진다")
		ok(d.fang > 0.9 and d.head_point(d.bite_pt).distance_to(m.stage.cam.position) < 0.03, "벌어진 입이 눈앞까지 온다", [d.fang, d.head_point(d.bite_pt), m.stage.cam.position])
		if k == 0:
			await until(func(): return m.mode == "result" and not m.busy, "삼켜진 뒤")
			ok(not m.board.hero.visible, "병사는 먹혔다")
		else:
			m.to_title()
			await frames(4)
		ok(look.call() == before, "얼굴, 빛, 카메라가 제자리로 돌아온다" + (" (도중에 나가도)" if k else ""), [before, look.call()])


# ================================================================ 죽음과 재도전
func retry() -> void:
	await click("게임 시작")
	await frames(10)
	m.skip()
	await until(func(): return m.busy and m.mode == "scene" and not m.skipping, "병사")
	m.skip()
	await to_first_table()
	var first := census()
	for k in 3:
		m.run.equip[0] = "glass_heart"
		m.run.boons = ["love"]
		m.run.shards = 30
		if k == 2:                               # 세 번째는 보스전에서
			m.run.stage = 5
			m.run.phase = "boss_prep"
			m.to_table()
			await frames(5)
			await click("투구 안으로 들어간다")
			await until(func(): return m.mode == "practice" and not m.busy, "투구 안")
			await tap(KEY_ENTER)
			await until(func(): return m.mode == "boss", "보스")
			m.fight.hp = 1
			await until(func(): return m.mode == "result", "보스전 죽음", 60 * 60)
		else:
			m.run.stage = 4
			m.to_table()
			m.run.hp = 1
			m.run.tactic = "charge"
			var won := await fight_once(2, false)
			ok(not won and m.mode == "result", "체력 1로 싸워 쓰러진다", m.mode)
		ok(not m.has_save(), "죽으면 이어하기가 사라진다")
		await click("다시 병사를 받는다")
		m.skip()
		await to_first_table()
		var c := census()
		ok(m.run.hp == 40 and m.run.shards == 0 and m.run.equip.count("") == 8 and m.run.boons.is_empty() and m.run.stage == 1, "재도전 %d: 장비, 가호, 조각이 초기화된다" % (k + 1))
		ok(c == first, "재도전 %d: 적, 화면, 소리, 연결이 늘지 않는다" % (k + 1), c if c == first else [first, c])
	# 입력이 겹치지 않는지: 한 번 누른 E, 클릭이 한 번만 먹는가
	await click("전투 시작")
	var f = m.fight
	await click("2배속")
	ok(m.fight == f and m.speed == 2, "재도전 뒤에도 버튼이 한 번만 먹는다")


# ================================================================ 처음 화면
func picked() -> String:
	var f := root.gui_get_focus_owner()
	return label(f) if f is Button else ""


func hover(what: String) -> void:
	for b in buttons():
		if label(b) == what:
			var e := InputEventMouseMotion.new()
			e.position = root.get_final_transform() * b.get_global_rect().get_center()
			e.global_position = e.position
			Input.parse_input_event(e)
	await frames(3)


func menu() -> void:
	ok(picked() == "게임 시작", "게임 시작이 골라져 있다", picked())
	ok(buttons().map(label) == ["게임 시작", "새게임", "설정", "제작진", "게임 종료"], "선택지가 순서대로 있다", buttons().map(label))
	await tap(KEY_DOWN)
	ok(picked() == "새게임", "아래 키로 새게임을 고른다", picked())
	await hover("제작진")
	ok(picked() == "제작진", "마우스를 올리면 골라진다", picked())
	await click("제작진")
	ok(m.hud.modal.visible, "제작진 창이 열린다")
	await tap(KEY_DOWN)
	ok(picked() in ["", "닫기"], "창이 열려 있으면 뒤의 글자는 골라지지 않는다", picked())
	await tap(KEY_ESCAPE)
	ok(not m.hud.modal.visible and picked() == "제작진", "Esc 로 닫으면 골랐던 글자로 돌아온다", picked())
	# 처음 켠 상태: 게임 시작이 도입부터 시작한다
	await hover("게임 시작")
	await tap(KEY_ENTER)
	await frames(5)
	ok(m.in_intro and m.hud.ring.visible and m.hud.menu == null, "기록이 없으면 게임 시작이 다른 방의 도입부터 시작한다", m.mode)
	await start_at(1, 21)
	m.save_run()
	m.act("title")
	await frames(5)
	await click("게임 시작")
	await frames(10)
	ok(m.mode == "table" and not m.in_intro, "하던 판이 있으면 게임 시작이 그 판을 잇는다", m.mode)
	# 해 본 적은 있지만 하던 판이 없을 때 (죽거나 결말을 본 뒤)
	m.run.phase = "dead"
	m.save_run()
	m.act("title")
	await frames(5)
	ok(m.meta["intro_seen"] and not m.has_save(), "해 봤지만 하던 판은 없다")
	await click("게임 시작")
	ok(m.in_intro, "하던 판이 없으면 게임 시작이 처음부터 시작한다", m.mode)
	await start_at(1, 21)
	# 새게임: 기록이 있어도 도입부터. 메뉴에서 누르던 스페이스는 세지 않는다
	m.act("title")
	await frames(5)
	await hover("새게임")
	key(KEY_SPACE, true)
	await frames(3)
	key(KEY_SPACE, false)
	await frames(3)
	ok(m.in_intro and m.has_save(), "새게임은 도입부터 시작하고, 탁자에 앉기 전에는 하던 판이 남아 있다")
	# 누운 채로: 3초를 못 채우면 그대로, 채우면 책상 앞
	key(KEY_SPACE, true)
	await frames(150)
	ok(m.in_intro and m.skip_hold > 2.3, "2.5초로는 건너뛰지 않는다", m.skip_hold)
	key(KEY_SPACE, false)
	await frames(40)
	ok(m.in_intro and m.skip_hold == 0.0, "떼면 고리가 비워진다", m.skip_hold)
	key(KEY_SPACE, true)
	await frames(190)
	key(KEY_SPACE, false)
	ok(not m.in_intro and not m.hud.ring.visible and m.stage.cam.position.distance_to(m.TABLE_POS) < 0.6, "3초를 채우면 바로 책상 앞이다", m.stage.cam.position)
	await to_first_table()
	ok(m.run.phase == "prep" and soldiers() == 1, "건너뛴 뒤 첫 준비 화면까지 간다", state())
	# 걷다가, 그리고 의자에 앉는 도중에
	for sitting in [false, true]:
		m.act("title")
		await frames(5)
		await click("새게임")
		await until(func(): return m.mode == "walk", "걷기", 1500)
		if sitting:
			m.walker.position = Vector3(0.3, 0.02, 3.6)
			m._sit()
			await frames(5)
		key(KEY_SPACE, true)
		await until(func(): return not m.in_intro, "건너뛰기", 200)
		key(KEY_SPACE, false)
		await to_first_table()
		ok(m.run.phase == "prep" and soldiers() == 1 and m.stage.chair.position.is_equal_approx(Stage.CHAIR_IN) and m.stage.door.rotation.y == 0.0, "%s 건너뛰어도 의자와 문이 제자리다" % ("앉다가" if sitting else "걷다가"), [m.stage.chair.position, m.stage.door.rotation.y])


# ================================================================ 저장
func save() -> void:
	await start_at(1, 21)
	await fight_once(2)
	var a := JSON.stringify(m.run.to_dict())
	m.act("title")
	await frames(10)
	await click("게임 시작")
	await frames(10)
	ok(JSON.stringify(m.run.to_dict()) == a and m.run.phase == "loot", "보상 화면에서 나갔다 이어도 후보와 조각이 같다", m.run.loot)
	await press(cards()[0])
	await click("받는다")
	var b := JSON.stringify(m.run.to_dict())
	await click("전투 시작")
	await frames(120)
	await tap(KEY_ESCAPE)
	await click("저장하고 처음 화면으로")
	await frames(10)
	ok(m.mode == "title" and not paused, "전투 중에 처음 화면으로 나간다")
	await click("게임 시작")
	await frames(10)
	ok(JSON.stringify(m.run.to_dict()) == b, "전투 중에 나가면 그 전투 직전으로 돌아온다")
	await fight_once(1)
	# 껐다 켠 것처럼 새로 읽기
	var c := JSON.stringify(m.run.to_dict())
	m.set_opt("bright", 1.3)
	var m2 = load("res://scenes/main.tscn").instantiate()
	m2.quiet = true
	m2.SAVE = m.SAVE
	m2.META = m.META
	m.queue_free()
	await frames(3)
	m = m2
	root.add_child(m)
	await frames(10)
	ok(is_equal_approx(m.opt["bright"], 1.3) and m.meta["enemies"].has("lancer"), "다시 켜도 설정과 도감이 남는다")
	await click("게임 시작")
	await frames(10)
	ok(JSON.stringify(m.run.to_dict()) == c, "다시 켜도 판이 이어진다")
	var f := FileAccess.open(m.SAVE, FileAccess.WRITE)
	f.store_string("{깨진 저장")
	f.close()
	m.to_title()
	await frames(10)
	ok(not m.has_save() and m.mode == "title", "깨진 저장 파일이 있어도 처음 화면이 뜬다")


func ending() -> void:
	for how in ["손에 올려", "혼자"]:
		await start_at(1, 5)
		m.run.act = 3
		m.run.stage = 5
		m.run.phase = "ending"
		m._ending()
		await until(func(): return m.mode == "choice", "선택", 1200)
		await frames(10)
		await click(how)
		await until(func(): return m.mode == "result", "결말", 1200)
		ok(m.run.phase == "done" and not m.has_save(), "결말: %s" % m.ending)
		ok(m.board.hero.get_parent() == m.board, "결말 뒤 병사가 제자리로 돌아온다")
		await frames(30)
		await click("다시 병사를 받는다")
		if m.mode == "result":
			print("      클릭이 먹지 않음, 프레임 ", Engine.get_process_frames(), " 단추 ", buttons().map(func(b): return [b.text, b.is_hovered(), b.button_pressed]))
		m.skip()
		await to_first_table()
		ok(m.run.phase == "prep" and soldiers() == 1, "결말 뒤에 새 판을 시작할 수 있다")
		m.act("title")
		await frames(10)


# 연출 도중에 처음 화면으로 나가거나 건너뛰어도 화면, 문, 시점이 제자리로 돌아온다
func to_title_now() -> void:
	await tap(KEY_ESCAPE)
	await click("저장하고 처음 화면으로")


func leave() -> void:
	# 가: 결말에서 걸어 나가는 도중. 바로 이어하기와 한참 뒤에 이어하기
	for how in ["손에 올려", "혼자"]:
		for rest in [5, 400]:
			await start_at(1, 5)
			m.run.act = 3
			m.run.stage = 5
			m.run.phase = "ending"
			m.save_run()
			m._ending()
			await until(func(): return m.mode == "choice", "선택", 1200)
			await frames(10)
			await click(how)
			await frames(150)
			await to_title_now()
			await frames(rest)
			if rest > 100:
				ok(m.hud.fade.color.a < 0.05, "결말 도중에 나가도 처음 화면이 검게 남지 않는다", m.hud.fade.color.a)
			await click("게임 시작")
			await until(func(): return m.mode == "choice", "이어하기 뒤 선택", 1200)
			ok(m.hud.fade.color.a < 0.05 and m.board.hero.visible and m.board.hero.get_parent() == m.board, "이어하면 선택 화면과 병사가 보인다 (%s)" % how, [m.hud.fade.color.a, m.board.hero.visible])
	# 나: 결말의 문이 열리는 도중
	m.act("title")
	await frames(10)
	await click("게임 시작")
	await until(func(): return m.stage.door.rotation.y > 0.1, "문이 열림", 1200)
	await to_title_now()
	await frames(200)
	ok(m.stage.door.rotation.y == 0.0, "문이 열리는 도중에 나가도 문이 닫혀 있다", m.stage.door.rotation.y)
	# 다: 병사를 던지는 순간
	m.new_run(false)
	await until(func(): return m.board.hero_act == "tossed", "던짐", 1500)
	await frames(10)
	await to_title_now()
	await frames(2)
	var c: Vector3 = m.stage.cam.position
	await frames(240)
	ok(m.stage.cam.position.distance_to(c) < 0.01, "병사를 던지는 순간 나가도 처음 화면의 시점이 그대로다", [c, m.stage.cam.position])
	# 라: 문을 미는 도중 건너뛰기
	m.act("new_intro")
	await until(func(): return m.mode == "walk", "걷기", 1500)
	m.stage.open_door(1.8)
	await frames(40)
	await tap(KEY_ESCAPE)
	await click("연출 건너뛰기")
	await frames(150)
	ok(m.stage.door.rotation.y == 0.0, "문이 열리는 도중에 건너뛰어도 문이 닫혀 있다", m.stage.door.rotation.y)
	# 마: 앉는 동안 문이 닫힌 뒤, 다음 도입
	m.act("title")
	await frames(10)
	m.door_jolt = 1.0
	m.act("new_intro")
	await until(func(): return m.mode == "walk", "걷기", 1500)
	ok(m.door_jolt == 0.0, "앞 판의 문 흔들림이 다음 도입에 남지 않는다", m.door_jolt)


# ================================================================ 글자 잘림
func check(name: String) -> Array:
	await frames(8)
	var out := []
	var vp: Rect2 = Rect2(Vector2.ZERO, m.hud.root.size)
	for c in m.hud.find_children("*", "Control", true, false):
		if not (c is Label or c is Button) or not c.is_visible_in_tree():
			continue
		var r: Rect2 = c.get_global_rect()
		var sc: Node = c.get_parent()
		while sc != null and not sc is ScrollContainer:
			sc = sc.get_parent()
		var text: String = c.text.left(18)
		if r.position.x < -0.5 or r.end.x > vp.end.x + 0.5 or sc == null and (r.position.y < -0.5 or r.end.y > vp.end.y + 0.5):
			out.append([name, "화면 밖", text, r])
		if sc != null and (r.end.x > sc.get_global_rect().end.x + 0.5 or r.position.x < sc.get_global_rect().position.x - 0.5):
			out.append([name, "판 밖", text, r])
		if c.size.x + 0.5 < c.get_combined_minimum_size().x or c.size.y + 0.5 < c.get_combined_minimum_size().y:
			out.append([name, "칸보다 큼", text, r])
		var p: Node = c.get_parent()                 # 카드 안의 글이 카드를 넘지 않는가
		while p != null and not p is Button:
			p = p.get_parent()
		if p != null and not p.get_global_rect().grow(0.5).encloses(r):
			out.append([name, "카드 밖", text, r])
	return out


func layout() -> void:
	for sz in [Vector2i(1280, 720), Vector2i(1920, 1080), Vector2i(1600, 900)]:
		root.size = sz
		await frames(5)
		var out := []
		m.to_title()
		out += await check("처음")
		m.hud.show_credits()
		out += await check("제작진")
		m.hud.show_settings()
		out += await check("설정")
		for k in DB.enemies:
			m.meta["enemies"][k] = true
		for k in DB.items:
			m.meta["items"][k] = true
		for i in m.hud.CODEX.size():
			m.hud.show_codex(i)
			out += await check("도감 " + m.hud.CODEX[i])
		m.hud.close_modal()
		m.run = RunState.new()
		m.run.start(1, "가나다라마바사아")
		m.run.shards = 999
		for a in [1, 2, 3]:
			for s in [1, 2, 3, 4, 5]:
				for e in [false, true]:
					m.run.act = a
					m.run.stage = s
					m.run.elite = e
					m.run.phase = "boss_prep" if s == 5 else "prep"
					m.to_table()
					out += await check("준비 %d-%d" % [a, s])
		var ids: Array = DB.items.keys()
		m.run.boons = DB.boons.keys()
		m.run.pact = true
		for i in range(0, ids.size(), 4):              # 모든 장비를 상점과 보상에
			m.run.equip = ["", "", "", "", "", "", "", ""]
			m.run.stage = 4
			m.run.phase = "shop"
			m.run.shop = []
			for q in 4:
				m.run.shop.append({"id": ids[(i + q) % ids.size()], "sold": q == 3})
			m.hud.card = 0
			m.to_table()
			out += await check("상점")
			m.run.phase = "loot"
			m.run.loot = ids.slice(i, i + 3)
			m.last_summary = ["못 박는 자에게 받은 피해 128", "왕관이 갉아먹은 체력 24", "방패로 막은 피해 230"]
			m.hud.card = 0
			m.to_table()
			out += await check("보상")
		for i in ids.size():                           # 가득 찬 상태의 교체 화면
			m.run.equip = []
			for q in 8:
				m.run.equip.append(ids[(i + q) % ids.size()])
			m.run.store = []
			for q in 4:
				m.run.store.append(ids[(i + 8 + q) % ids.size()])
			m.run.pending = ids[(i + 12) % ids.size()]
			m.hud.sel = ["equip", 0]
			m.to_table()
			out += await check("교체")
			m.run.pending = ""
			m.hud.sel = ["store", 1]
			m.to_table()
			out += await check("장비 정보")
			var a: Rect2 = m.hud.info.get_global_rect()
			if a.intersects(m.hud.status.get_global_rect()) or a.intersects(m.hud.side.get_global_rect()) or a.intersects(m.hud.strip.get_global_rect()):
				out.append(["정보 창이 다른 판과 겹침", a, m.hud.status.get_global_rect()])
		m.hud.sel = []
		for i in 5:
			m.run.phase = "boon"
			m.run.boon_offer = DB.boons.keys().slice(i, i + 3)
			m.to_table()
			out += await check("가호")
		m.run.phase = "pact"
		m.to_table()
		out += await check("거래")
		m.run.phase = "dead"
		m.run.killed_by = "실을 꿰는 과부"
		m.mode = "result"
		m.hud.refresh()
		out += await check("결과")
		m.hud.show_name()
		out += await check("이름")
		m.hud.show_pause()
		out += await check("멈춤")
		m.hud.close_modal()
		var seen := {}
		for o in out:
			seen[str(o[0]) + str(o[1]) + str(o[2])] = o
		ok(seen.is_empty(), "%dx%d: 잘리거나 넘치는 글자가 없다" % [sz.x, sz.y], seen.values().slice(0, 12))
