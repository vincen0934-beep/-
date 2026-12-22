extends SceneTree
## 악마의 얼굴과 손 초상 (images/enemies/contract.png, hand.png). 게임 속 악마를 그대로 찍는다.
func _initialize() -> void:
	var m = load("res://scenes/main.tscn").instantiate()
	m.quiet = true
	m.save_on = false
	root.add_child(m)
	root.size = Vector2i(1280, 720)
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
	d.hold = Stage.at(Vector2(0, 0), 3.0)
	for i in 120:
		m.stage.cam.position = Vector3(0, 1.75, 0.6)
		await process_frame
	for q in [["contract", Vector3(0, 1.62, -1.0), Vector3(0, 0.1, 0.62)], ["hand", Stage.at(Vector2(0, 0.2), 3.0), Vector3(0.0, 0.16, 0.42)]]:
		m.cam_to(q[1] + q[2], q[1], 0.0, 40.0)
		for i in 3:
			await process_frame
		await RenderingServer.frame_post_draw
		var im := root.get_texture().get_image()
		im = im.get_region(Rect2i(458 if q[0] == "contract" else 318, 0 if q[0] == "contract" else 40, 505, 640))
		im.resize(300, 380, Image.INTERPOLATE_LANCZOS)
		im.save_png("res://images/enemies/%s.png" % q[0])
	quit()
