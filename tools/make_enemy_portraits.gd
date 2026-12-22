extends SceneTree
## 코드로 빚은 적(scripts/figure_kit.gd)의 초상을 images/enemies/<이름>.png 로 찍는다. 배경은 투명하다.
## xvfb-run godot --rendering-driver opengl3 --path . -s res://tools/make_enemy_portraits.gd [-- 이름...]
func _initialize() -> void:
	go()

func go() -> void:
	await process_frame
	var vp := SubViewport.new()
	vp.size = Vector2i(600, 760)
	vp.transparent_bg = true
	vp.msaa_3d = Viewport.MSAA_4X
	vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	vp.own_world_3d = true
	root.add_child(vp)
	var env := WorldEnvironment.new()
	env.environment = Environment.new()
	env.environment.background_mode = Environment.BG_CLEAR_COLOR
	env.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.environment.ambient_light_color = Color(0.5, 0.5, 0.6)
	env.environment.ambient_light_energy = 0.35
	vp.add_child(env)
	for q in [[Vector3(-0.7, -0.7, 0), 1.5, Color(1.0, 0.8, 0.58)], [Vector3(-0.4, PI - 0.6, 0), 1.4, Color(0.95, 0.35, 0.22)], [Vector3(-0.1, 1.1, 0), 0.3, Color(0.6, 0.7, 1.0)]]:
		var l := DirectionalLight3D.new()
		l.rotation = q[0]
		l.light_energy = q[1]
		l.light_color = q[2]
		vp.add_child(l)
	var cam := Camera3D.new()
	cam.fov = 26.0
	vp.add_child(cam)
	for id in FigureKit.KINDS:
		if not OS.get_cmdline_user_args().is_empty() and not id in OS.get_cmdline_user_args():
			continue
		var g := Figure.new()
		vp.add_child(g)
		g.setup(id)
		for i in 30:
			g.pose(0.1, {})
		await process_frame
		var ab := AABB()
		var first := true
		for m in g.find_children("*", "MeshInstance3D", true, false):
			if m.mesh.get_surface_count() == 0:
				continue
			var b: AABB = m.global_transform * m.get_aabb()
			ab = b if first else ab.merge(b)
			first = false
		var c := ab.get_center()
		var dist := maxf(ab.size.y * 1.12, ab.size.x * 1.35) * 0.5 / tan(deg_to_rad(13.0)) + ab.size.z * 0.4
		cam.position = c + Vector3(0.62, 0.3, 1.0).normalized() * dist
		cam.look_at(c)
		for i in 3:
			await process_frame
		await RenderingServer.frame_post_draw
		var im := vp.get_texture().get_image()
		im.resize(300, 380, Image.INTERPOLATE_LANCZOS)
		im.save_png("res://images/enemies/%s.png" % id)
		print(id, " ", ab.size)
		g.queue_free()
		await process_frame
	quit()
