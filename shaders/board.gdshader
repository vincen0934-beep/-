shader_type spatial;
// 싸움판: 닳은 나무 널. 위에서 볼 때와 병사 눈높이에서 볼 때 모두 결이 살아 있도록 큰 결과 잔 결을 겹친다.
varying vec3 wp;
// 보스전 무대 (stage.gd boss_arena): 판 전체의 색조와 3막의 계약 문양
uniform vec3 tint = vec3(0.0);
uniform float tint_a = 0.0;
uniform float sigil = 0.0;

float seg(vec2 p, vec2 a, vec2 b) {
	vec2 pa = p - a, ba = b - a;
	return length(pa - ba * clamp(dot(pa, ba) / dot(ba, ba), 0.0, 1.0));
}

float h(vec2 p) { return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453); }
float n(vec2 p) {
	vec2 i = floor(p), f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(h(i), h(i + vec2(1, 0)), f.x), mix(h(i + vec2(0, 1)), h(i + vec2(1, 1)), f.x), f.y);
}
float fbm(vec2 p) { return n(p) * 0.5 + n(p * 2.1 + 3.0) * 0.27 + n(p * 4.3 + 9.0) * 0.15 + n(p * 9.1) * 0.08; }

float height(vec2 q) {
	float plank = floor(q.x / 0.19);
	float gap = abs(fract(q.x / 0.19) - 0.5) * 2.0;
	vec2 g = vec2(q.x * 60.0 + h(vec2(plank)) * 40.0, q.y * 4.0 + plank * 7.0);
	float rings = fbm(g + fbm(g * 0.4) * 3.0);
	float fine = n(vec2(q.x * 900.0, q.y * 45.0)) * 0.35 + n(vec2(q.x * 380.0, q.y * 20.0)) * 0.4;
	float scratch = smoothstep(0.985, 1.0, n(vec2(q.x * 8.0 + q.y * 90.0, q.y * 3.0 - q.x * 60.0)));
	return rings * 0.55 + fine * 0.35 - smoothstep(0.965, 1.0, gap) * 1.6 - scratch * 0.5;
}

void vertex() { wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; }

void fragment() {
	vec2 q = wp.xz;
	float c = height(q);
	float plank = floor(q.x / 0.19);
	vec3 dark = vec3(0.022, 0.011, 0.006), light = vec3(0.20, 0.105, 0.05);
	vec3 col = mix(dark, light, clamp(c * 1.25 + 0.1 * h(vec2(plank, 2.0)), 0.0, 1.0));
	float stain = smoothstep(0.52, 0.72, fbm(q * 5.0 + 20.0));
	col = mix(col, vec3(0.05, 0.006, 0.004), stain * 0.55);       // 오래된 핏자국
	float ring = abs(length(q - vec2(-0.33, 0.12)) - 0.075);
	col *= 1.0 - 0.45 * smoothstep(0.006, 0.0, ring);             // 잔 자국
	col = mix(col, col * tint * 3.2, tint_a);
	ALBEDO = col;
	if (sigil > 0.0) {
		vec2 d = q - vec2(0.0, -0.12);
		float r = length(d);
		float g = smoothstep(0.0035, 0.0, abs(r - 0.37)) + smoothstep(0.0025, 0.0, abs(r - 0.335));
		float star = 1e3;
		for (int i = 0; i < 5; i++) {
			float a0 = 6.2832 * float(i) / 5.0 + 1.5708;
			float a1 = 6.2832 * float(i + 2) / 5.0 + 1.5708;
			star = min(star, seg(d, 0.335 * vec2(cos(a0), sin(a0)), 0.335 * vec2(cos(a1), sin(a1))));
		}
		g += smoothstep(0.0025, 0.0, star);
		// 둘레의 글자 같은 자국
		float ang = atan(d.y, d.x);
		float tick = step(0.55, fract(ang * 9.0)) * step(0.8, h(vec2(floor(ang * 18.0), 3.0)));
		g += tick * smoothstep(0.012, 0.0, abs(r - 0.353));
		float pulse = 0.7 + 0.3 * sin(TIME * 2.3);
		EMISSION = vec3(1.0, 0.07, 0.03) * g * sigil * pulse * 2.2;
	}
	ROUGHNESS = mix(0.75, 0.45, stain);
	SPECULAR = 0.3;
	float dist = length(CAMERA_POSITION_WORLD - wp);
	float e = clamp(dist * 0.0009, 0.00012, 0.002);
	vec3 bump = normalize(vec3(-(height(q + vec2(e, 0.0)) - c) / e, 900.0, -(height(q + vec2(0.0, e)) - c) / e));
	NORMAL = normalize((VIEW_MATRIX * vec4(bump, 0.0)).xyz);
}
