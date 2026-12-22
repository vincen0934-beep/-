shader_type canvas_item;
// 처음 화면 배경: 촛불이 흔들리고, 문틈의 빛이 door 만큼 밝아진다. 자리는 그림의 픽셀 좌표

uniform float door = 0.0;
const vec2 SIZE = vec2(1669.0, 942.0);
const vec2 WICK = vec2(1431.0, 592.0);

float wave(float t) {
	return sin(t * 2.3) * 0.5 + sin(t * 5.9 + 1.3) * 0.3 + sin(t * 13.1 + 0.7) * 0.2;
}

void fragment() {
	vec2 p = UV * SIZE;
	// 불꽃은 심지에서 멀수록 많이 휜다
	float h = clamp((WICK.y - p.y) / 112.0, 0.0, 1.4);
	float near = (1.0 - smoothstep(22.0, 60.0, abs(p.x - WICK.x))) * (1.0 - smoothstep(1.05, 1.4, h));
	vec2 q = p;
	q.x += wave(TIME * 0.8) * 7.0 * h * h * near;
	q.y += wave(TIME * 1.1 + 4.0) * 5.0 * h * near;
	vec3 c = texture(TEXTURE, q / SIZE).rgb;
	float candle = exp(-pow(distance(p, WICK - vec2(0.0, 50.0)) / 430.0, 2.0));
	c *= 1.0 + wave(TIME) * 0.13 * candle;
	// 문틈과 바닥에 떨어진 빛
	float gap = exp(-abs(p.x - 1315.0) / 55.0) * smoothstep(120.0, 170.0, p.y) * (1.0 - smoothstep(600.0, 640.0, p.y));
	float ray = exp(-abs(p.y - (606.0 + (1315.0 - p.x) * 0.36)) / 45.0) * step(p.x, 1330.0) * smoothstep(700.0, 1250.0, p.x);
	c *= 1.0 + max(gap, ray) * (door * 0.9 + sin(TIME * 0.9) * 0.06);
	COLOR = vec4(c, 1.0);
}
