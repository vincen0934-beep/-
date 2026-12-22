extends SceneTree
## Sculta 로 만든 새 장비 모델(models/items/<이름>.glb)을 찍어 images/items/<이름>.png 를 만든다.
## xvfb-run godot --rendering-driver opengl3 --path . -s res://tools/make_item_icons.gd [-- 이름...]
func _initialize() -> void:
	go()

func go() -> void:
	await process_frame
	var vp := SubViewport.new()
	vp.size = Vector2i(320, 320)
	vp.transparent_bg = true
	vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	vp.own_world_3d = true
	root.add_child(vp)
	var env := WorldEnvironment.new()
	env.environment = Environment.new()
	env.environment.background_mode = Environment.BG_CLEAR_COLOR
	env.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.environment.ambient_light_color = Color(0.55, 0.5, 0.45)
	env.environment.ambient_light_energy = 0.6
	vp.add_child(env)
	var key := DirectionalLight3D.new()
	key.rotation = Vector3(-0.9, 0.6, 0)
	key.light_energy = 1.6
	key.light_color = Color(1.0, 0.85, 0.65)
	vp.add_child(key)
	var rim := DirectionalLight3D.new()
	rim.rotation = Vector3(-0.3, PI + 0.8, 0)
	rim.light_energy = 0.7
	vp.add_child(rim)
	var cam := Camera3D.new()
	cam.fov = 30.0
	vp.add_child(cam)
	for f in ResourceLoader.list_directory("res://models/items"):
		if not f.ends_with(".glb"):
			continue
		var id := f.get_basename()
		if not OS.get_cmdline_user_args().is_empty() and not id in OS.get_cmdline_user_args():
			continue
		var n: Node3D = load("res://models/items/" + f).instantiate()
		vp.add_child(n)
		await process_frame
		var ab := AABB()
		var first := true
		for m in n.find_children("*", "MeshInstance3D", true, false):
			var b: AABB = m.global_transform * m.get_aabb()
			ab = b if first else ab.merge(b)
			first = false
		var c := ab.get_center()
		var r := ab.size.length() * 0.5
		var dir := Vector3(0.55, 0.75, 1.0).normalized()
		cam.position = c + dir * r / tan(deg_to_rad(cam.fov * 0.5)) * 1.05
		cam.look_at(c)
		for i in 4:
			await process_frame
		await RenderingServer.frame_post_draw
		var im := vp.get_texture().get_image()
		im.resize(160, 160, Image.INTERPOLATE_LANCZOS)
		im.save_png("res://images/items/%s.png" % id)
		print(id, " ", ab)
		n.queue_free()
		await process_frame
	quit()
