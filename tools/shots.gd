extends SceneTree
## 화면을 한 장씩 찍어 본다 (화면 밖 창, 소리 끔).
## godot --path . --audio-driver Dummy --position 6000,6000 --fixed-fps 30 -s res://tools/shots.gd -- <출력폴더> <장면...> [폭x높이]
## 장면: title intro door table items (장비의 모습) synergy fight1 fight2 tutorial loot shop pact boon fp boss1 boss2 boss3 cue1 cue2 cue3 (보스의 공격마다 준비, 번쩍임, 타격) result eaten (악마에게 잡아먹히는 장면) ending codex credits settings full

var m
var out := ""


func _initialize() -> void:
	var a := OS.get_cmdline_user_args()
	out = a[0]
	DirAccess.make_dir_recursive_absolute(out)
	var names := []
	for x in a.slice(1):
		if x.begins_with("only="):
			continue
		if x.contains("x") and x.split("x")[0].is_valid_int():
			root.size = Vector2i(int(x.split("x")[0]), int(x.split("x")[1]))
		else:
			names.append(x)
	m = load("res://scenes/main.tscn").instantiate()
	m.save_on = false
	m.quiet = true
	root.add_child(m)
	RenderingServer.render_loop_enabled = false
	run(names)


func frames(n: int) -> void:
	for i in n:
		await process_frame


func shot(n: String) -> void:                  # 찍을 때만 그린다 (그래픽카드 없는 곳에서도 빨리 끝나게)
	RenderingServer.render_loop_enabled = true
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png(out + "/" + n + ".png")
	RenderingServer.render_loop_enabled = false


func fresh(act := 1, stage := 1, phase := "prep") -> void:
	m.begin_scene(false)
	m.end_scene()
	m._leave_helmet()
	m.board.clear()
	m.run = RunState.new()
	m.run.start(77)
	m.run.act = act
	m.run.stage = stage
	m.run.phase = phase
	m.stage.chair.position = Stage.CHAIR_IN
	m.stage.chair.rotation.y = 0.0
	m.hud.fade.color.a = 0.0
	m.tut = m.Tut.OFF
	m.to_table()


func boss(act: int, name: String, secs: Array) -> void:
	fresh(act, 5, "boss_prep")
	m.run.phase = "boss"
	m.fight = Fight.new()
	var none := EncounterDef.new()
	m.fight.setup(m.run.combat_stats(), none, 1)
	m.fight.practice = true
	m.board.start(m.fight, true)
	m.yaw = 0.0
	m.pitch = 0.12
	m._enter_helmet()
	m.mode = "practice"
	m._start_boss()
	m.fight.max_hp = 999
	m.fight.hp = 999
	var n := 0
	for s in secs:
		while n < s * 30:
			var u = m.fight.units[0]
			var d: Vector2 = u.pos - m.fight.pos
			m.yaw = atan2(-d.x, -d.y)
			await process_frame
			n += 1
		await shot("%s_%02d" % [name, int(s)])


# 보스의 공격을 하나씩 시켜 준비 자세, 번쩍임, 때린 순간을 찍는다
func cues(act: int, ids: Array) -> void:
	for a in OS.get_cmdline_user_args():       # only=nail 처럼 하나만
		if a.begins_with("only="):
			ids = [a.trim_prefix("only=")]
	await boss(act, "cue%d" % act, [4])
	var f: Fight = m.fight
	for id in ids:
		var u: Fight.Unit = f.units[0]
		for x in f.units:
			if x.def.attacks.any(func(a): return a["id"] == id):
				u = x
		f.teles.clear()
		f.hp = 999
		u.phase = 3
		u.state = "idle"
		u.cd = 0.0
		u.forced = id
		f.pos = (u.pos + Vector2(0, 3.4)).clamp(Vector2(-6, -2), Vector2(6, 5.5))
		var done := {}
		for i in 150:
			for x in f.units:                  # 다른 부분은 쉬게 한다
				if x != u:
					x.cd = 9.0
			var d: Vector2 = u.pos - f.pos
			m.yaw = atan2(-d.x, -d.y)
			m.pitch = -0.6 if "down" in OS.get_cmdline_user_args() else 0.16      # down: 바닥 표시를 본다
			await process_frame
			var left := 9.0
			for te in f.teles:
				if te.owner == u:
					left = minf(left, te.dur - te.t)
			for q in [["wind", 0.55], ["glint", 0.32]]:
				if left < q[1] and not done.has(q[0]):
					done[q[0]] = true
					await shot("cue%d_%s_%s" % [act, id, q[0]])
			if done.has("glint") and left > 1.0:
				await shot("cue%d_%s_hit" % [act, id])
				break


func run(names: Array) -> void:
	await frames(12)
	for n in names:
		match n:
			"title":
				await frames(75)
				await shot("title")
			"intro":
				m.meta["intro_seen"] = false
				m.new_run(true)
				await frames(40)
				for i in 6:
					await frames(45)
					await shot("intro_%d" % i)
				while m.mode != "walk":
					await process_frame
				await shot("walk")
				m.pitch = -1.1
				m.test_move = Vector2(0, -1)
				for i in 4:
					await frames(5)
					await shot("walkdown_%d" % i)
				m.test_move = Vector2.ZERO
				await frames(20)
				await shot("standdown")
			"door":
				m.act("new_intro")
				await frames(5)
				m.begin_scene(false)
				m.end_scene()
				m.hud.fade.color.a = 0.0
				m.mode = "walk"
				m.stage.me.show_as("follow")
				m.free_cam = false
				m.yaw = 0.0
				m.pitch = 0.0
				m.walker.position = Vector3(0, 0.02, 8.6)
				await frames(6)
				await shot("door_closed")
				m._use()
				await frames(14)
				await shot("door_hand")
				await frames(66)
				await shot("door_open")
				m.walker.position = Vector3(0.3, 0.02, 3.6)
				m.yaw = -0.25
				await frames(6)
				await shot("chair")
				m.yaw = 0.0
				await frames(3)
				m._sit()
				for i in 16:
					await frames(10)
					await shot("sit_%02d" % i)
				for i in 16:
					await frames(17)
					await shot("receive_%02d" % i)
					if i in [6, 7, 8]:         # 손에 쥔 영혼을 가까이서
						var keep: Transform3D = m.stage.cam.transform
						m.stage.cam.transform = Transform3D(Basis.IDENTITY, m.board.hero.global_position + Vector3(0.1, 0.12, 0.55)).looking_at(m.board.hero.global_position)
						await shot("grip_%d" % i)
						m.stage.cam.transform = keep
			"plan":                              # 위에서 내려다본 의자 배치
				m.begin_scene(false)
				m.end_scene()
				m.hud.visible = false
				m.set_process(false)
				m.stage.chair_out(true)
				m.stage.me.show_as("off")
				m.stage.cam.transform = Transform3D(Basis.from_euler(Vector3(-1.35, 0, 0)), Vector3(0, 2.75, 2.35))
				m.stage.cam.fov = 95.0
				await frames(10)
				await shot("plan")
			"kneel":                             # 던져진 뒤 무릎 꿇기까지
				fresh()
				m.hud.visible = false
				m.board.toss_in(3.4)
				for i in 8:
					await frames(12)
					var h: Vector3 = m.board.hero.global_position
					m.stage.cam.transform = Transform3D(Basis.IDENTITY, h + Vector3(0.12, 0.17, 0.32)).looking_at(h + Vector3(0, 0.05, 0))
					m.free_cam = true
					await frames(1)
					await shot("kneel_%d" % i)
				var hp: Dictionary = m.board.hero.p
				var lo := {}
				for pn in ["ShinR", "ShinL", "LegR", "Body", "Head"]:
					var y := 99.0
					for q in [hp[pn]] if hp[pn] is MeshInstance3D else hp[pn].find_children("*", "MeshInstance3D", true, false):
						y = minf(y, (q.global_transform * q.get_aabb()).position.y)
					lo[pn] = [snappedf((hp[pn].global_position.y - Stage.FLOOR) / Stage.U, 0.01), snappedf((y - Stage.FLOOR) / Stage.U, 0.01)]
				print("KNEEL ", lo, " drop ", m.board._knee_drop(), " a ", m.board.kneel_a, " inner ", m.board.hero.inner.position, " scale ", m.board.hero.scale)
				for i in 2:
					var h: Vector3 = m.board.hero.global_position
					m.stage.cam.transform = Transform3D(Basis.IDENTITY, h + [Vector3(0.24, 0.05, 0.02), Vector3(-0.2, 0.09, 0.14)][i]).looking_at(h + Vector3(0, 0.045, 0))
					await frames(2)
					await shot("kside_%d" % i)
				m.hud.visible = true
			"synergy":                           # 시너지 목록, 상점, 쌓인 상태 표시, 왕의 무게
				fresh(2, 4, "shop")
				m.run.shards = 60
				m.run.equip = ["saw_dagger", "rusty_hook", "leech_jar", "bone_saw", "ember_coal", "torch", "thunder_drum", ""]
				m.run.store = ["king_weight", "snow_globe", "", ""]
				m.run.shop = [{"id": "red_shears", "sold": false}, {"id": "tar_flask", "sold": false}, {"id": "frozen_tear", "sold": false}, {"id": "whetstone", "sold": true}]
				m.to_table()
				m._reveal()
				await frames(12)
				m.hud.card = 0
				m.hud.refresh()
				await frames(3)
				await shot("syn_shop")
				m.hud.sel = ["equip", 0]
				m.hud.refresh()
				await frames(3)
				await shot("syn_info")
				m.run.phase = "prep"
				m.run.act = 3
				m.act("start")
				m.fight.hp = 40
				await frames(4)
				for i in 3:                    # 전투는 화면 없이 앞으로 감고 몇 장만 찍는다
					for k in 60 * 3:
						m.fight.step(m.ai.think())
					await frames(4)
					await shot("syn_fight_%d" % i)
				fresh()
				m.run.equip = ["king_weight", "saw_dagger", "torch", "", "", "", "", ""]
				m.to_table()
				await frames(8)
				await shot("syn_king")
			"crowd":                             # 여럿이 나오는 전투: 준비 화면과 싸우는 모습
				for q in [[1, 2, false], [1, 3, true], [2, 3, true], [3, 3, true], [3, 4, false]]:
					fresh(q[0], q[1])
					m.run.choose_elite(q[2])
					m.run.equip = ["moon_sickle", "mill_blade", "bone_top", "feather_fan", "fire_whip", "torch", "ember_coal", ""]
					m.to_table()
					await frames(6)
					await shot("crowd_%d_%d_prep" % [q[0], q[1]])
					m.act("start")
					m.fight.hp = 400
					m.fight.max_hp = 400
					for i in 2:
						for k in 60 * 4:
							m.fight.step(m.ai.think())
						await frames(6)
						await shot("crowd_%d_%d_%d" % [q[0], q[1], i])
			"items":                             # 장비의 모습: 도감 전부, 진열대, 탁자의 칸을 가까이서 (모두 볼 때까지 여덟 개씩)
				fresh(2, 4, "shop")
				var ids: Array = DB.items.keys()
				m.run.shards = 60
				m.run.shop = [{"id": "duke_sword", "sold": false}, {"id": "glass_heart", "sold": false}, {"id": "shade_cloak", "sold": false}, {"id": "whetstone", "sold": true}]
				for i in ceili(ids.size() / 8.0):
					for k in 8:
						m.run.equip[k] = ids[i * 8 + k] if i * 8 + k < ids.size() else ""
					m.run.store = ["king_weight", "snow_globe", "ember_coal", ""]
					m.to_table()
					m._reveal()
					await frames(12)
					if i == 0:
						await shot("items_shop")
						for id in ids:
							m.meta["items"][id] = true
						m.hud.show_codex()
						await frames(6)
						await shot("items_codex")
						m.hud.close_modal()
					m.hud.visible = false
					m.set_process(false)
					m.stage.cam.position = m.stage.slot_pos(3) + Vector3(0.0675, 0.26, 0.4)
					m.stage.cam.look_at(m.stage.slot_pos(3) + Vector3(0.0675, 0.02, 0))
					m.stage.cam.fov = 88.0
					await frames(2)
					await shot("items_slot_%d" % i)
					m.hud.visible = true
					m.set_process(true)
			"table":
				fresh()
				await frames(50)
				await shot("table_prep")
				m.look = Vector2(0, -38)
				await frames(30)
				await shot("table_down")
				m.look = Vector2(-55, -25)
				await frames(30)
				await shot("table_left")
			"hands":                             # 악마의 손동작을 하나씩 가까이서
				fresh()
				m.hud.visible = false
				m.set_process(false)
				m.stage.cam.position = Vector3(0, 1.75, 0.25)
				m.stage.cam.look_at(Vector3(0, 1.2, -0.75))
				m.stage.cam.fov = 60.0
				var d: Devil = m.stage.devil
				for a in Devil.DURATION:
					m.stage.feel("anger" if a in ["heave", "clench", "claw", "slam_one", "slam_both", "roar", "knock", "pinch", "stretch", "tap_nail"] else "joy", 3)
					d.update(0.001, Vector3(0, 1.7, 1.4))
					d.start_action("still")
					await frames(25)
					d.start_action(a)
					d.act_side = "L"
					d.act_dur = float(Devil.DURATION[a])
					for i in 4:
						await frames(int(d.act_dur * 30 / 5.0))
						await shot("h_%s_%d" % [a, i])
						var keep: Transform3D = m.stage.cam.transform
						var hw: Vector3 = d.to_world(d.hands["L"]["pos"])
						m.stage.cam.transform = Transform3D(Basis.IDENTITY, hw + Vector3(-0.32, 0.22, 0.42)).looking_at(hw + Vector3(0, -0.05, 0))
						await shot("c_%s_%d" % [a, i])
						m.stage.cam.transform = keep
				for p in Devil.HOLDS:
					d.hold_at(Vector3(-0.1, 1.45, -0.45), p, 0.2)
					await frames(35)
					await shot("p_" + p)
					var keep2: Transform3D = m.stage.cam.transform
					var hr: Vector3 = d.to_world(d.hands["R"]["pos"])
					m.stage.cam.transform = Transform3D(Basis.IDENTITY, hr + Vector3(0.3, 0.12, 0.4)).looking_at(hr + Vector3(0, -0.08, 0))
					await shot("q_" + p)
					m.stage.cam.transform = keep2
				d.release()
				m.hud.visible = true
				m.set_process(true)
			"handscenes":                        # 손이 주인공인 연출: 건네주기, 틈 긁기, 투구 누르기, 만세
				m.meta["intro_seen"] = true
				m.new_run(true)
				while m.mode != "scene":
					await process_frame
				m.begin_scene(false)
				m.end_scene()
				fresh()
				m._receive()
				for i in 7:
					await frames(22)
					await shot("give_%d" % i)
				fresh()
				m._first_crack()
				for i in 3:
					await frames(12)
					await shot("crack_%d" % i)
				fresh()
				for a in ["cheer", "cheer_one", "beckon"]:
					m.stage.devil.start_action(a)
					m.stage.devil.act_side = "R"
					for i in 3:
						await frames(28)
						await shot("t_%s_%d" % [a, i])
					await frames(50)
				fresh(1, 5, "boss_prep")
				m._possess()
				await frames(33)
				for i in 5:
					await frames(8)
					await shot("press_%d" % i)
			"fight1", "fight2", "fight3", "fight4", "fight5":
				fresh(1, int(n.substr(5)))
				if n == "fight5":
					fresh(2, 4)
				m.act("start")
				for i in 5:
					await frames(48)
					await shot("%s_%d" % [n, i])
				m.zoom_to = 1.0
				await frames(40)
				await shot(n + "_zoom")
			"tutorial":
				fresh()
				m._start_tutorial()
				await frames(40)
				await shot("tut_0")
				m.act("tutorial_next")
				while m.tut != m.Tut.CLICK:
					await process_frame
				await frames(20)
				await shot("tut_1")
				m.flick_u = m.fight.units[0]
				m.flick_t = Fight.DT
				await frames(25)
				await shot("tut_2")
				while m.tut != m.Tut.TRY or m.fight.units[0].state != "wind":
					await process_frame
				await frames(20)
				await shot("tut_3")
				m._tut_go(m.Tut.END)
				await frames(20)
				await shot("tut_4")
			"loot":
				fresh(1, 1, "fight")
				m.run.finish_fight(true, 30)
				m.last_summary = ["녹슨 창병에게 받은 피해 6", "방패로 막은 피해 9"]
				m.to_table()
				m.hud.card = 1
				m.hud.refresh()
				await frames(40)
				await shot("loot")
			"full":
				fresh(1, 4, "fight")
				m.run.equip = ["saw_dagger", "blood_thread", "sauce_shield", "cracked_bell", "old_boots", "hunter_eye", "ash_armor", "coffin_nail"]
				m.run.store = ["hungry_crown", "glass_heart", "lead_heart", "whetstone"]
				m.run.boons = ["love", "patience", "silence"]
				m.run.shards = 31
				m.run.finish_fight(true, 30)
				m.to_table()
				m.act("loot", 0)
				m.hud.sel = ["equip", 1]
				m.hud.refresh()
				await frames(40)
				await shot("full")
			"shop":
				fresh(1, 2, "fight")
				m.run.finish_fight(true, 20)
				m.act("skip")
				await frames(30)
				await shot("boon")
				m.act("boon", 0)
				await frames(4)
				await shot("boon_lit")
				m.run.boons.append_array(["revenge", "patience", "greed", "love"].filter(func(x): return not m.run.boons.has(x)).slice(0, 2))
				m.to_table()
				m.run.shards = 23
				m.hud.card = 0
				m.hud.refresh()
				await frames(40)
				await shot("shop")
			"pact":
				fresh(1, 3, "pact")
				await frames(40)
				await shot("pact")
				m.act("pact", true)
				await frames(45)
				await shot("pact_yes")
			"fp":
				fresh(1, 5, "boss_prep")
				await frames(30)
				await shot("boss_prep")
				m.act("start")
				await frames(48)
				await shot("press")
				while m.mode != "practice":
					await process_frame
				await frames(50)
				await shot("practice_up")
				m.pitch = -0.1
				await frames(20)
				await shot("practice")
				m.press["attack"] = true
				for i in 5:
					await frames(4)
					await shot("swing_%d" % i)
				m.test_block = true
				await frames(12)
				await shot("practice_block")
				m.test_block = false
				await frames(20)
				m.press["parry"] = true
				for i in 8:
					await frames(3)
					await shot("swat_%d" % i)
				m.yaw = PI
				m.pitch = 0.5
				await frames(12)
				await shot("practice_back")
			"parry":                               # 못 찌르기를 두 번 쳐내고 치명 일격까지
				await boss(1, "parry", [1])
				var pf: Fight = m.fight
				var pu: Fight.Unit = pf.units[0]
				pf.pos = pu.pos + Vector2(0, 2.4)
				for w in 2:
					pu.state = "recover"
					pu.st = 9.0
					pf.teles.clear()
					m.press["parry"] = true
					await frames(5)
					pf.hurt(5, pu, pu.name, pu.pos, false, true)
					for i in 3:
						await frames(3)
						await shot("parry_%d_%d" % [w, i])
					await frames(20)
				m.press["attack"] = true
				for i in 6:
					await frames(4)
					await shot("riposte_%d" % i)
			"cue1":
				await cues(1, ["nail", "hammer", "chain", "triple", "nails"])
			"cue2":
				await cues(2, ["nail", "sweep", "leap", "rain", "fan"])
			"cue3":
				await cues(3, ["nail", "hammer", "sweep"])
			"boss1":
				await boss(1, "boss1", [2, 4, 6, 7, 9, 11, 13, 15])
			"boss2":
				await boss(2, "boss2", [3, 5, 7, 9, 11, 13, 15, 18])
			"boss3":
				await boss(3, "boss3", [2, 4, 5, 7, 9, 11, 13, 15])
			"result":
				fresh(1, 5, "boss")
				m.run.finish_fight(false, 0, "못 박는 자")
				m.board.hero_at(Vector2(0, 2))
				m.board.act("dead")
				m._dead(m.begin_scene(false))
				while m.mode != "result":
					await process_frame
				await frames(50)
				await shot("result")
			"eaten":
				fresh(1, 5, "boss")
				m.run.finish_fight(false, 0, "못 박는 자")
				m.board.hero_at(Vector2(0, 2))
				m.board.act("dead")
				m._dead(m.begin_scene(false))
				while not m.stage.devil.eating:
					await process_frame
				for i in 26:
					await frames(5)
					await shot("eaten_%02d" % i)
			"ending":
				fresh(3, 5, "ending")
				m._ending()
				while m.mode != "choice":
					await process_frame
				await shot("choice")
				m.act("end_together")
				await frames(70)
				await shot("leave_1")
				await frames(60)
				await shot("leave_2")
				await frames(170)
				await shot("leave_3")
			"codex":
				fresh(1, 1, "fight")
				m.run.finish_fight(true, 30)
				m.to_table()
				m.meta["enemies"] = {"lancer": true, "butcher": true}
				var k := 0
				for id in DB.items:
					k += 1
					if k % 3:
						m.meta["items"][id] = true
				for i in 4:
					m.hud.show_codex(i)
					await frames(12)
					await shot("codex_%d" % i)
				m.hud.show_codex()
				await frames(4)
				var mo := InputEventMouseMotion.new()      # 첫 칸에 마우스를 올린다
				mo.position = Vector2(root.size) * Vector2(0.19, 0.36)
				mo.global_position = mo.position
				root.push_input(mo)
				await frames(30)
				await shot("codex_tip")
				var hov := root.gui_get_hovered_control()
				print("설명: ", hov.tooltip_text if hov else "없음")
				m.hud.close_modal()
			"credits":
				m.to_title()
				m.hud.show_credits()
				await frames(75)
				await shot("credits")
			"settings":
				m.to_title()
				m.hud.show_settings()
				await frames(40)
				await shot("settings")
	print("SHOTS OK")
	quit()
