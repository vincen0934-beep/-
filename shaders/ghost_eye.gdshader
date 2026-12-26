shader_type spatial;
render_mode ambient_light_disabled;
// 잡아먹을 때의 눈: 탁하게 흐려진 흰자와 초점 없는 작은 동공. +Z 가 보는 쪽이다
uniform float glow = 0.16;           // 어둠 속에서도 보이는 정도
uniform float pupil = 0.24;          // 동공의 크기 (라디안)
varying vec3 p;

float h(vec3 q) { return fract(sin(dot(q, vec3(12.98, 78.23, 37.7))) * 43758.5); }
float n(vec3 q) {
	vec3 i = floor(q), f = fract(q);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(mix(h(i), h(i + vec3(1, 0, 0)), f.x), mix(h(i + vec3(0, 1, 0)), h(i + vec3(1, 1, 0)), f.x), f.y),
		mix(mix(h(i + vec3(0, 0, 1)), h(i + vec3(1, 0, 1)), f.x), mix(h(i + vec3(0, 1, 1)), h(i + vec3(1, 1, 1)), f.x), f.y), f.z);
}

void vertex() {
	p = normalize(VERTEX);
}

void fragment() {
	vec3 q = normalize(p);
	float a = acos(clamp(q.z, -1.0, 1.0));             // 보는 쪽에서 벌어진 각
	float cloud = n(q * 5.0) * 0.6 + n(q * 13.0) * 0.4;
	vec3 c = mix(vec3(0.40, 0.39, 0.33), vec3(0.62, 0.62, 0.56), cloud);
	float vein = smoothstep(0.075, 0.0, abs(n(q * 7.0 + n(q * 17.0) * 0.8) - 0.5)) * smoothstep(0.45, 1.1, a);
	c = mix(c, vec3(0.34, 0.03, 0.03), vein * 0.75);
	c = mix(c, vec3(0.30, 0.07, 0.06), smoothstep(0.85, 1.35, a) * 0.8);     // 눈꺼풀 가까이는 핏발
	c = mix(c, vec3(0.36, 0.38, 0.37) * (0.7 + 0.5 * cloud), smoothstep(0.62, 0.34, a) * 0.8);      // 백태가 끼어 경계가 사라진 홍채
	c = mix(c, vec3(0.035, 0.036, 0.04) * (0.6 + cloud), smoothstep(pupil + 0.11, pupil - 0.08, a));  // 가장자리가 번진 동공
	c *= smoothstep(0.12, 0.85, dot(NORMAL, VIEW));                                                // 푹 꺼진 눈구멍의 그늘
	c *= 1.0 - 0.75 * smoothstep(0.05, 0.6, NORMAL.y);                                             // 윗눈꺼풀의 그늘
	ALBEDO = c;
	ROUGHNESS = 0.42;
	SPECULAR = 0.35;
	EMISSION = c * glow;
}
