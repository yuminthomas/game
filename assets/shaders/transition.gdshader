// 화면 전환 (원칙 0: 직선·직각): mode 0 = 빛으로 번지는 페이드 (가운데에서 각진 사각 빛이 8px 계단으로 퍼짐, 1.0 넘는 색 → 블룸)
//            mode 1 = 결정이 부서지는 전환 (멈춘 화면이 크기 제각각인 직사각형 조각으로 갈라져 떨어지며, 금 간 모서리가 빛남)
// progress 0 → 1 이 '덮이는' 방향.
shader_type canvas_item;
uniform int mode = 0;
uniform float progress = 0.0;
uniform sampler2D frozen : filter_nearest;
uniform vec2 aspect = vec2(1.777, 1.0);
uniform vec3 light_col = vec3(0.78, 0.9, 1.0);
uniform float hdr = 1.0;

vec2 hash2(vec2 p) {
	p = vec2(dot(p, vec2(127.1, 311.7)), dot(p, vec2(269.5, 183.3)));
	return fract(sin(p) * 43758.5453);
}

uniform vec2 px_size = vec2(640.0, 360.0);

void fragment() {
	vec2 uv = UV;
	if (mode == 0) {
		vec2 q = floor(uv * px_size / 8.0) * 8.0 / px_size;      // 8 게임 px 블록
		vec2 d = (q - 0.5) * aspect;
		float r = max(abs(d.x) * 0.85, abs(d.y));               // 체비쇼프 거리 → 사각으로 번짐
		float front = progress * 1.3;
		float k = step(r, front - 0.12);
		float rim = step(r, front) * (1.0 - k) * (1.0 - progress) * 1.5;
		vec3 c = light_col * (1.0 + rim * 1.2) * hdr;
		float a = clamp(k + rim * 0.6, 0.0, 1.0) * step(0.02, progress);
		COLOR = vec4(c, a);
	} else {
		// 직사각형 조각: 줄마다 높이·벽돌 폭이 다르고 엇갈림. 조각마다 늦게 출발해 곧게 떨어진다
		vec2 g = uv * aspect * 6.0;
		float row = floor(g.y);
		float rw = 0.6 + hash2(vec2(row, 3.0)).x * 0.9;          // 이 줄의 벽돌 폭
		float shift = hash2(vec2(row, 7.0)).y;
		float gx = g.x / rw + shift;
		vec2 id = vec2(floor(gx), row);
		vec2 f = vec2(fract(gx) * rw, fract(g.y));
		float delay = hash2(id).x * 0.5 + (1.0 - uv.y) * 0.15;
		float t = clamp((progress - delay) / 0.5, 0.0, 1.0);
		float fall = floor(t * t * 0.6 * px_size.y) / px_size.y;  // 정수 픽셀씩 아래로
		vec3 dark = vec3(0.02, 0.02, 0.06);
		vec4 src = texture(frozen, uv - vec2(0.0, fall));
		float e = min(min(f.x, rw - f.x), min(f.y, 1.0 - f.y));
		float edge = step(e, 0.012);
		float alive = 1.0 - step(0.8, t);
		vec3 c = mix(dark, src.rgb * (1.0 - t * 0.5), alive);
		c += vec3(0.75, 0.95, 1.0) * edge * step(0.04, progress) * alive * 0.9 * hdr;
		COLOR = vec4(c, 1.0);
	}
}
