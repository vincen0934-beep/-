shader_type spatial;
render_mode cull_disabled;
// 잡아먹는 동안의 털: 평소와 같지만 목구멍이 지나는 곳은 비운다
uniform mat4 head_inv;
uniform float jaw = 0.0;
varying vec3 p;

void vertex() {
	p = (head_inv * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	float top = 5.09;
	float low = 4.93 - 0.24 * jaw;
	vec2 q = vec2(p.x / 0.21, (p.y - (top + low) * 0.5) / ((top - low) * 0.5 + 0.03));
	if (dot(q, q) < 1.0 && p.z < 0.95 || length(vec2(p.x, p.y - 4.86)) < 0.2 && p.z < 0.6) {
		discard;
	}
	ALBEDO = COLOR.rgb;
	ROUGHNESS = 0.6;
	SPECULAR = 0.25;
}
