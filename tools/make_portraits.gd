extends SceneTree
## 악마의 얼굴과 기어다니는 손의 초상 (images/enemies/contract.png, hand.png). 게임 속 모습을 그대로 찍는다.
## godot --path . --audio-driver Dummy --position 6000,6000 -s res://tools/make_portraits.gd -- [hand 또는 contract]
func _initialize() -> void:
	var m = load("res://scenes/main.tscn").instantiate()
	m.quiet = true
	m.save_on = false
	root.add_child(m)
	root.size = Vector2i(1280, 720)
	RenderingServer.render_loop_enabled = false      # 찍을 때만 그린다
	go(m)

func go(m) -> void:
	for i in 20:
		await process_frame
	m.begin_scene(false)
	m.end_scene()
	m.mode = "scene"
	m.free_cam = true
	m.hud.visible = false
	m.stage.feel("joy", 5)
	var d = m.stage.devil
	var h := Figure.new()                      # 탁자에 올려놓은 기어다니는 손
	m.stage.add_child(h)
	h.setup("hand")
	h.scale = Vector3.ONE * Stage.U * 1.25
	h.position = Stage.at(Vector2(0, 0.2))
	h.rotation.y = 0.35
	h.pose(0.0, {})
	var only := OS.get_cmdline_user_args()
	for i in 120:
		m.stage.cam.position = Vector3(0, 1.75, 0.6)
		await process_frame
	for q in [["contract", Vector3(0, 1.62, -1.0), Vector3(0, 0.1, 0.62)], ["hand", Stage.at(Vector2(0.38, 0.05), 0.35), Vector3(0.0, 0.135, 0.135)]]:
		if not only.is_empty() and not q[0] in only:
			continue
		m.cam_to(q[1] + q[2], q[1], 0.0, 40.0)
		for i in 3:
			await process_frame
		RenderingServer.render_loop_enabled = true
		await RenderingServer.frame_post_draw
		RenderingServer.render_loop_enabled = false
		var im := root.get_texture().get_image()
		im = im.get_region(Rect2i(458 if q[0] == "contract" else 318, 0 if q[0] == "contract" else 40, 505, 640))
		im.resize(300, 380, Image.INTERPOLATE_LANCZOS)
		im.save_png("res://images/enemies/%s.png" % q[0])
	quit()
