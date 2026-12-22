shader_type spatial;
render_mode unshaded, blend_add, cull_disabled, shadows_disabled, depth_draw_never, depth_test_disabled;
// 때리기 직전 무기 끝에서 터지는 네 갈래 빛. 늘 카메라를 본다
uniform vec4 col : source_color = vec4(1.0, 0.9, 0.65, 1.0);
uniform float amount = 0.0;

void vertex() {
	float s = length(MODEL_MATRIX[0].xyz);
	MODELVIEW_MATRIX = VIEW_MATRIX * mat4(INV_VIEW_MATRIX[0] * s, INV_VIEW_MATRIX[1] * s, INV_VIEW_MATRIX[2] * s, MODEL_MATRIX[3]);
}

void fragment() {
	vec2 p = (UV - 0.5) * 2.0;
	float r = length(p);
	float ray = max(0.0, 1.0 - abs(p.x) * 26.0 * (0.25 + abs(p.y))) * (1.0 - abs(p.y));
	ray = max(ray, max(0.0, 1.0 - abs(p.y) * 26.0 * (0.25 + abs(p.x))) * (1.0 - abs(p.x)));
	float core = exp(-r * r * 40.0) + 0.35 * exp(-r * r * 7.0) * smoothstep(1.0, 0.6, r);
	ALBEDO = mix(col.rgb, vec3(1.0), clamp(core * 0.8 * amount, 0.0, 1.0)) * (ray + core) * amount;
}
