shader_type spatial;
render_mode unshaded, blend_add, cull_back, shadows_disabled, depth_draw_never;
// 보스 몸에 덧씌우는 공격 신호. 가장자리부터 빛난다. near 가 0 보다 크면 at_a, at_b 둘레만 빛난다 (3막 악마의 손과 얼굴)
uniform vec4 col : source_color = vec4(1.0, 0.05, 0.03, 1.0);
uniform float amount = 0.0;          // 전체 세기 (near 를 쓰면 at_a 쪽)
uniform float amount_b = 0.0;
uniform vec4 col_b : source_color = vec4(1.0, 0.05, 0.03, 1.0);
uniform float base = 0.25;           // 가장자리가 아닌 곳의 밝기
uniform float near = 0.0;
uniform vec3 at_a = vec3(0.0);
uniform vec3 at_b = vec3(0.0);
varying vec3 wp;

void vertex() {
	wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	float rim = base + (1.0 - base) * pow(1.0 - clamp(abs(dot(NORMAL, VIEW)), 0.0, 1.0), 1.6);
	vec3 c = col.rgb * amount;
	if (near > 0.0) {
		c *= smoothstep(near, near * 0.35, distance(wp, at_a));
		c += col_b.rgb * amount_b * smoothstep(near, near * 0.35, distance(wp, at_b));
	}
	ALBEDO = c * rim;
}
