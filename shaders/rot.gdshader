shader_type spatial;
// 잡아먹는 입의 이, 잇몸, 혀: 누렇게 썩고 피가 낀 젖은 살
uniform mat4 head_inv;
uniform vec3 clean : source_color = vec3(0.5, 0.42, 0.27);
uniform vec3 foul : source_color = vec3(0.09, 0.02, 0.012);
uniform float amount = 0.5;          // 더러운 정도
uniform float rough = 0.4;
varying vec3 p;

float h(vec3 q) { return fract(sin(dot(q, vec3(12.98, 78.23, 37.7))) * 43758.5); }
float n(vec3 q) {
	vec3 i = floor(q), f = fract(q);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(mix(h(i), h(i + vec3(1, 0, 0)), f.x), mix(h(i + vec3(0, 1, 0)), h(i + vec3(1, 1, 0)), f.x), f.y),
		mix(mix(h(i + vec3(0, 0, 1)), h(i + vec3(1, 0, 1)), f.x), mix(h(i + vec3(0, 1, 1)), h(i + vec3(1, 1, 1)), f.x), f.y), f.z);
}

void vertex() {
	p = (head_inv * vec4(VERTEX, 1.0)).xyz - vec3(0.0, 4.9, 0.8);      // 큰 수에서는 무늬가 네모지게 깨진다
}

void fragment() {
	float g = n(p * vec3(70.0, 26.0, 70.0)) * 0.6 + n(p * 130.0) * 0.4;
	float k = smoothstep(1.0 - amount - 0.38, 1.0 - amount + 0.3, g);
	ALBEDO = mix(clean * (0.7 + 0.5 * n(p * 24.0)), foul, k);
	ROUGHNESS = rough + 0.25 * k;
	SPECULAR = 0.5;
}
