extends SceneTree
## 악마 손 검사: 손톱과 마디가 탁자를 뚫는지, 짚은 손톱이 뜨는지, 한 프레임에 튀는지, 계산 시간.
## godot --headless --path . --fixed-fps 60 -s res://tools/hand_test.gd
var fails := 0
func _initialize() -> void:
	var st := Stage.DevilMind.new()
	st.has_run = false
	var d := Devil.new()
	root.add_child(d)
	d.setup(st)
	d.rng.seed = 5
	await process_frame
	var us := 0
	var n := 0
	for a in Devil.DURATION:
		for side in ["L", "R"]:
			st.emo_kind = "anger" if a in ["heave", "clench", "claw", "slam_one", "slam_both", "roar", "knock", "pinch", "stretch", "tap_nail"] else "joy"
			st.emo_step = 3
			d.mood = d._mood_now()
			d.start_action("still")
			d.act_side = side
			for i in 60:
				d.update(1.0 / 60, Vector3(0, 1.7, 1.4))
			d.start_action(a)
			d.act_side = side
			d.act_dur = float(Devil.DURATION[a])
			var deep := 0.0
			var gap := 0.0
			var jump := 0.0
			var jb := ""
			var where := ""
			var fist := 9.0                      # 내려친 주먹이 탁자에서 뜬 높이
			var prev := {}
			while d.act_t < d.act_dur - 0.03:
				var t0 := Time.get_ticks_usec()
				d.update(1.0 / 60, Vector3(0, 1.7, 1.4))
				us += Time.get_ticks_usec() - t0
				n += 1
				for s in ["L", "R"]:
					for k in 5:
						var i: int = d.idx["%s_03_%s" % [Devil.FINGERS[k], s]]
						var tip: Vector3 = d.skel.global_transform * (d.now_o[i] + d.now_d[i] * _claw(d, k, s))
						var j: Vector3 = d.skel.global_transform * d.now_o[i]
						var over := tip.y - d._table_top(tip)
						var low := minf(over, j.y - d._table_top(j))
						if a.begins_with("slam") and s == side and absf(d.act_t - 1.62) < 0.02:
							fist = minf(fist, low)
						if low < deep:
							deep = low
							where = "%d%s %.2f초 굽힘 %.2f" % [k, s, d.act_t, d.fing[s]["f"][k]]
						if d.fing[s]["plant"] > 0.97 and d.fing[s]["lift"][k] < 0.01 and k < 4:
							gap = maxf(gap, over)
						for b in ["palm_%s", "%s_01", "%s_02", "%s_03"]:
							var key: String = (b % Devil.FINGERS[k]) + "_" + s
							var q: Quaternion = d.skel.get_bone_pose_rotation(d.idx[key])
							if prev.has(key) and q.angle_to(prev[key]) > jump:
								jump = q.angle_to(prev[key])
								jb = key
							prev[key] = q
			var bad := deep < -0.012 or gap > 0.05 or jump > 0.35 or (fist < 9.0 and fist > 0.03)
			fails += int(bad)
			print("%s %-10s %s  뚫음 %.1f mm [%s]  뜸 %.1f mm  한 프레임 최대 %.0f도 (%s)" % ["실패" if bad else "통과", a, side, -deep * 1000, where, gap * 1000, rad_to_deg(jump), jb] + ("  주먹 높이 %.1f mm" % (fist * 1000) if fist < 9.0 else ""))
	print("손 검사 실패 %d개, 한 프레임 %.2f ms" % [fails, us / 1000.0 / n])
	quit()
# 게임이 쓰는, 바로 세운 손톱의 끝
func _claw(d: Devil, k: int, s: String) -> Vector3:
	return Devil.claw_of(k, s)
