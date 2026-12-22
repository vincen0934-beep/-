extends SceneTree
## 삼각형이 많은 모델(괴물의 털, 내 몸, 기어다니는 손)을 가볍게 줄여 models/light/<이름>.res 로 저장한다.
## 게임은 이 파일이 있으면 쓰고, 없으면 원래 모델을 그대로 쓴다. vespers.glb 나 player.glb 를 바꾸면 다시 돌린다.
## godot --headless --path . -s res://tools/make_light_models.gd        (편집기용 Godot 으로만 된다)

const JOBS := {"VesperBody": ["res://models/vespers.glb", 0.42], "Player": ["res://models/player.glb", 0.35]}      # 남길 삼각형의 비율


func _initialize() -> void:
	DirAccess.make_dir_recursive_absolute("res://models/light")
	for k in JOBS:
		var scn: Node = load(JOBS[k][0]).instantiate()
		for mi in scn.find_children("*", "MeshInstance3D", true, false):
			if mi.name == k or k == "Player":
				_shrink(k, mi.mesh, JOBS[k][1])
				break
		scn.free()
	_shrink("CrawlHand", load("res://scripts/crawl_hand.gd").build(), 0.42, true)
	quit()


func _shrink(k: String, src: ArrayMesh, keep: float, skin := false) -> void:
	var out := ArrayMesh.new()
	for s in src.get_surface_count():
		var a := src.surface_get_arrays(s)
		var st := SurfaceTool.new()
		st.create_from(src, s)
		var full: int = a[Mesh.ARRAY_INDEX].size()
		var idx := st.generate_lod(0.02, int(full * keep / 3.0) * 3)
		# 남은 삼각형이 쓰는 점만 모은다
		var to := PackedInt32Array()
		to.resize(a[Mesh.ARRAY_VERTEX].size())
		to.fill(-1)
		var used := PackedInt32Array()
		for i in idx.size():
			if to[idx[i]] < 0:
				to[idx[i]] = used.size()
				used.append(idx[i])
			idx[i] = to[idx[i]]
		var n: int = a[Mesh.ARRAY_VERTEX].size()
		for c in a.size():
			if a[c] == null or c == Mesh.ARRAY_INDEX:
				continue
			var step: int = a[c].size() / n
			var b = a[c].duplicate()
			b.resize(used.size() * step)
			for i in used.size():
				for q in step:
					b[i * step + q] = a[c][used[i] * step + q]
			a[c] = b
		a[Mesh.ARRAY_INDEX] = idx
		var eight := Mesh.ARRAY_FLAG_USE_8_BONE_WEIGHTS if src.surface_get_format(s) & Mesh.ARRAY_FLAG_USE_8_BONE_WEIGHTS else 0
		out.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a, [], {}, eight)
		out.surface_set_name(s, src.surface_get_name(s))
		if skin:
			out.surface_set_material(s, src.surface_get_material(s))
		print("%s: 삼각형 %d -> %d, 점 %d -> %d" % [k, full / 3, idx.size() / 3, n, used.size()])
	ResourceSaver.save(out, "res://models/light/%s.res" % k, ResourceSaver.FLAG_COMPRESS)
