shader_type spatial;
render_mode cull_back, depth_draw_never;
// 잡아먹는 얼굴에 덧씌우는 때: 푹 꺼진 눈구멍, 눈에서 흘러내린 검은 자국, 입가의 피
uniform mat4 head_inv;               // 뼈대 자리를 머리의 쉬는 자세 자리로
uniform float blood = 0.0;           // 입가의 피
varying vec3 p;

float h(vec2 q) { return fract(sin(dot(q, vec2(12.98, 78.23))) * 43758.5); }
float n(vec2 q) {
	vec2 i = floor(q), f = fract(q);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(h(i), h(i + vec2(1, 0)), f.x), mix(h(i + vec2(0, 1)), h(i + vec2(1, 1)), f.x), f.y);
}

void vertex() {
	p = (head_inv * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	vec2 e = vec2(abs(p.x) - 0.162, p.y - 5.315);
	float front = smoothstep(0.45, 0.6, p.z);
	front *= 1.0 - step(p.z, 0.74) * step(p.y, 5.12) * step(abs(p.x), 0.235);      // 입 안쪽에는 묻히지 않는다
	float r = length(e * vec2(0.95, 1.1)) + (n(p.xy * 38.0) - 0.5) * 0.03;
	float socket = smoothstep(0.155, 0.078, r);
	float side = sign(p.x);
	float run = 0.0;
	for (int i = 0; i < 4; i++) {                      // 눈마다 네 줄기
		float f = float(i);
		float x = -0.045 + 0.032 * f + 0.010 * h(vec2(f, side)) + 0.007 * sin(p.y * 38.0 + f * 2.0 + side);
		float len = 0.20 + 0.32 * h(vec2(f * 3.1, side + 2.0));
		float w = 0.0085 * smoothstep(-len, -0.05, e.y) + 0.0015;
		run = max(run, smoothstep(w, w * 0.35, abs(e.x - x)) * step(e.y, -0.03) * smoothstep(-len, -len + 0.05, e.y));
	}
	float dirt = smoothstep(0.52, 0.85, n(p.xy * 9.0) * 0.6 + n(p.xy * 31.0) * 0.4) * 0.6;
	float lips = smoothstep(0.13, 0.02, abs(p.y - 5.0) - 0.02 - 0.10 * n(vec2(p.x * 45.0, 3.0))) * smoothstep(0.27, 0.16, abs(p.x)) * blood;
	lips *= smoothstep(0.25, 0.6, n(p.xy * vec2(40.0, 14.0)));
	vec3 c = mix(vec3(0.012, 0.008, 0.01), vec3(0.10, 0.004, 0.004), clamp(lips * 1.5 - socket, 0.0, 1.0));
	ALBEDO = c;
	ROUGHNESS = 0.35;
	SPECULAR = 0.4;
	ALPHA = clamp(max(max(socket * 0.96, run * 0.92), max(dirt, lips * 0.85)) * front, 0.0, 1.0);
}
