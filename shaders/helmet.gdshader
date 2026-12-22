shader_type canvas_item;
// 투구 안쪽: 눈구멍 둘레의 쇠. 가운데 시야와 바닥의 예고는 가리지 않는다.
uniform float red = 0.0;
uniform float aspect = 1.777;
uniform float close = 0.0;           // 1 이면 투구가 완전히 내려와 깜깜하다

float h(vec2 p) { return fract(sin(dot(p, vec2(12.98, 78.23))) * 43758.5); }
float n(vec2 p) {
	vec2 i = floor(p), f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(h(i), h(i + vec2(1, 0)), f.x), mix(h(i + vec2(0, 1)), h(i + vec2(1, 1)), f.x), f.y);
}

void fragment() {
	vec2 p = (UV - 0.5) * vec2(aspect, 1.0);
	vec2 b = vec2(aspect * 0.5 - 0.045, mix(0.445, -0.02, close));
	float bend = p.x * p.x * 0.07;
	vec2 q = abs(vec2(p.x, p.y + bend)) - b + 0.12;
	float d = length(max(q, 0.0)) + min(max(q.x, q.y), 0.0) - 0.12;
	float steel = smoothstep(-0.004, 0.006, d);
	float rim = smoothstep(0.03, 0.0, d) * steel;
	float g = 0.018 + 0.02 * n(p * vec2(40.0, 160.0)) + 0.012 * n(p * 14.0);
	vec3 col = vec3(g) * vec3(1.0, 0.92, 0.85) + rim * vec3(0.13, 0.095, 0.06);
	float shade = smoothstep(-0.16, 0.0, d) * 0.5 * (1.0 - steel);
	float hurt = red * smoothstep(-0.32, 0.02, d) * (1.0 - steel);
	COLOR = vec4(mix(col, vec3(0.45, 0.0, 0.0), hurt / max(hurt + shade, 0.001) * (1.0 - steel)), max(steel, max(shade, hurt * 0.75)));
}
