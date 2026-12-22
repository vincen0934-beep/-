extends SceneTree
## 싸움판의 나뭇결을 그림으로 구워 images/board.png 로 저장한다. 매 프레임 계산하던 무늬라 구워 두면 훨씬 가볍다.
## 밝기 = 결의 높이, 투명도 = 오래된 핏자국. 결을 바꾸려면 아래 셰이더를 고치고 다시 돌린 뒤 --import.
## godot --path . --position 6000,6000 -s res://tools/bake_board.gd     (그래픽 카드가 필요하다. --headless 로는 안 된다)

const SIZE := Vector2i(1536, 2546)         # 판 1.14 x 1.89 m
const CODE := """
shader_type canvas_item;
render_mode blend_disabled;
float h(vec2 p) { return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453); }
float n(vec2 p) {
	vec2 i = floor(p), f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(h(i), h(i + vec2(1, 0)), f.x), mix(h(i + vec2(0, 1)), h(i + vec2(1, 1)), f.x), f.y);
}
float fbm(vec2 p) { return n(p) * 0.5 + n(p * 2.1 + 3.0) * 0.27 + n(p * 4.3 + 9.0) * 0.15 + n(p * 9.1) * 0.08; }
void fragment() {
	vec2 q = (UV - 0.5) * vec2(1.14, 1.89);
	float plank = floor(q.x / 0.19);
	float gap = abs(fract(q.x / 0.19) - 0.5) * 2.0;
	vec2 g = vec2(q.x * 60.0 + h(vec2(plank)) * 40.0, q.y * 4.0 + plank * 7.0);
	float rings = fbm(g + fbm(g * 0.4) * 3.0);
	float scratch = smoothstep(0.985, 1.0, n(vec2(q.x * 8.0 + q.y * 90.0, q.y * 3.0 - q.x * 60.0)));
	float low = rings * 0.55 - smoothstep(0.965, 1.0, gap) * 1.6 - scratch * 0.5;
	float stain = smoothstep(0.52, 0.72, fbm(q * 5.0 + 20.0));
	COLOR = vec4(vec3((low + 1.0) / 1.6), stain);
}
"""


func _initialize() -> void:
	var vp := SubViewport.new()
	vp.size = SIZE
	vp.transparent_bg = true
	vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	var r := ColorRect.new()
	r.size = SIZE
	var m := ShaderMaterial.new()
	m.shader = Shader.new()
	m.shader.code = CODE
	r.material = m
	vp.add_child(r)
	root.add_child(vp)
	for i in 3:
		await process_frame
	await RenderingServer.frame_post_draw
	vp.get_texture().get_image().save_png("res://images/board.png")
	quit()
