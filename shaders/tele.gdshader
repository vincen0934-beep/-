shader_type spatial;
render_mode unshaded, cull_disabled, shadows_disabled, depth_draw_never;
// 바닥의 공격 예고. shape 0 직선 / 1 원 / 2 부채꼴. 막을 수 없는 공격은 빗금과 균열로 따로 표시한다.
uniform int shape = 0;
uniform vec2 size = vec2(1.0);       // 직선: 폭, 길이   원: 반지름*2
uniform float ang = 45.0;
uniform float fill = 0.0;            // 0 -> 1 터지는 순간
uniform float unblock = 0.0;
uniform float glow = 1.0;            // 차례로 터질 때 다음 것은 1, 나중 것은 어둡게
uniform float faint = 1.0;           // 보스의 몸을 보고 피할 공격은 바닥을 흐리게 (board_view.gd 의 FAINT)
uniform vec4 col : source_color = vec4(1.0, 0.25, 0.05, 1.0);

float h(vec2 p) { return fract(sin(dot(p, vec2(41.3, 289.1))) * 43758.5); }
float n(vec2 p) {
	vec2 i = floor(p), f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(h(i), h(i + vec2(1, 0)), f.x), mix(h(i + vec2(0, 1)), h(i + vec2(1, 1)), f.x), f.y);
}

void fragment() {
	vec2 p = (UV - 0.5) * size;
	float edge, inside, prog;
	if (shape == 0) {
		vec2 d = size * 0.5 - abs(p);
		edge = min(d.x, d.y);
		prog = 1.0 - UV.y;                       // 주인 쪽에서 끝으로 찬다
	} else {
		float r = length(p);
		edge = size.x * 0.5 - r;
		prog = r / (size.x * 0.5);
		if (shape == 2) {
			float a = abs(atan(p.x, -p.y));
			edge = min(edge, (radians(ang) - a) * max(r, 0.05));
		}
	}
	inside = smoothstep(0.0, 0.03, edge);
	float line = inside * (1.0 - smoothstep(0.05, 0.13, edge));
	float filled = smoothstep(fill + 0.02, fill - 0.02, prog);
	float hatch = smoothstep(0.42, 0.5, abs(fract((p.x + p.y) * 1.4) - 0.5)) * unblock;
	float c = abs(n(p * 1.6 + 7.0) - 0.5) + 0.35 * abs(n(p * 4.0) - 0.5);
	float crack = smoothstep(0.09, 0.02, c) * unblock * smoothstep(fill * 1.15, fill * 1.15 - 0.25, prog);
	float pulse = 0.75 + 0.25 * sin(TIME * (6.0 + 14.0 * fill));
	float a = line * 0.95 + inside * (0.13 + 0.30 * filled + 0.16 * hatch);
	vec3 rgb = col.rgb * (0.8 + 0.9 * line) * pulse;
	rgb = mix(rgb, vec3(1.0, 0.85, 0.5), line * fill * 0.6);
	rgb = mix(rgb, vec3(0.02, 0.0, 0.0), crack * 0.9);
	a = max(a, crack * 0.95 * inside);
	ALBEDO = rgb * mix(0.35, 1.0, glow);
	ALPHA = clamp(a, 0.0, 1.0) * mix(0.55, 1.0, glow) * faint;
}
