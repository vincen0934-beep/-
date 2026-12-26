shader_type spatial;
render_mode unshaded, cull_disabled, fog_disabled, shadows_disabled;
// 입에서 뱃속으로 이어지는 목구멍. 정점은 (cos, sin, 깊이 0~1) 이고 모양은 여기서 만든다 (뼈대의 머리 좌표)
uniform float jaw = 0.0;             // 턱이 벌어진 정도 (표정 JawOpen 과 같은 값)
uniform float beat = 0.0;            // 꿀렁임이 흐른 시간
uniform float lit = 1.0;
varying vec3 s;
varying float dist;

float h(vec2 q) { return fract(sin(dot(q, vec2(12.98, 78.23))) * 43758.5); }
float n(vec2 q) {
	vec2 i = floor(q), f = fract(q);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(h(i), h(i + vec2(1, 0)), f.x), mix(h(i + vec2(0, 1)), h(i + vec2(1, 1)), f.x), f.y);
}

void vertex() {
	s = VERTEX;
	float d = s.z;
	float k = smoothstep(0.0, 0.45, d);
	float top = 5.055;
	float low = 4.955 - 0.215 * jaw;
	float fold = 1.0 + (0.07 * sin(d * 62.0) + 0.13 * sin(d * 15.0 + beat * 7.0)) * smoothstep(0.05, 0.3, d);
	vec2 r = mix(vec2(0.165, (top - low) * 0.5), vec2(0.135), k) * fold * (1.0 - smoothstep(0.88, 1.0, d));      // 끝은 오므라들어 막힌다
	VERTEX = vec3(s.x * r.x, mix((top + low) * 0.5, 4.86, k) + s.y * r.y, 0.75 - 1.5 * d);
}

void fragment() {
	dist = length(VERTEX);
	float a = atan(s.y, s.x);
	float g = n(vec2(cos(a) * 5.0 + sin(a) * 3.0, s.z * 46.0)) * 0.6 + n(vec2(a * 9.0, s.z * 120.0)) * 0.4;
	float ring = 0.5 + 0.5 * sin(s.z * 62.0 + g * 1.6);
	float wet = pow(ring, 9.0) * smoothstep(0.35, 0.8, g);
	vec3 c = mix(vec3(0.09, 0.004, 0.006), vec3(0.46, 0.045, 0.035), ring * 0.65 + g * 0.35);
	c += vec3(0.75, 0.42, 0.34) * wet * 0.55;
	float vein = smoothstep(0.05, 0.0, abs(n(vec2(a * 3.0, s.z * 14.0)) - 0.5));
	c = mix(c, vec3(0.07, 0.0, 0.02), vein * 0.6);
	c *= exp(-dist * 5.5) * 1.5 * lit * smoothstep(1.0, 0.55, s.z);
	ALBEDO = c;
}
