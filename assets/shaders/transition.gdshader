// 화면 전환: mode 0 = 빛으로 번지는 페이드 (가운데에서 청백 빛이 퍼져 화면을 덮음, 1.0 넘는 색 → 블룸)
//            mode 1 = 결정이 부서지는 전환 (멈춘 화면이 결정 조각으로 갈라져 떨어지며 어둠이 드러나고, 금 간 모서리가 빛남)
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

void fragment() {
	vec2 uv = UV;
	if (mode == 0) {
		vec2 d = (uv - 0.5) * aspect;
		float r = length(d);
		float front = progress * 1.6;
		float k = smoothstep(front, front - 0.45, r);       // 안쪽부터 덮임
		float rim = exp(-pow((r - front) * 7.0, 2.0)) * (1.0 - progress) * 1.5;
		vec3 c = light_col * (1.0 + rim * 1.2) * hdr;
		float a = clamp(k + rim * 0.6, 0.0, 1.0) * smoothstep(0.0, 0.08, progress);
		COLOR = vec4(c, a);
	} else {
		// 결정 조각: 보로노이 칸마다 늦게 출발해 아래로 떨어지며 사라짐
		vec2 g = uv * aspect * 6.0;
		vec2 cell = floor(g);
		float best = 9.0; float second = 9.0; vec2 id = vec2(0.0);
		for (int y = -1; y <= 1; y++) for (int x = -1; x <= 1; x++) {
			vec2 o = vec2(float(x), float(y));
			vec2 pnt = o + hash2(cell + o);
			float dd = length(g - cell - pnt);
			if (dd < best) { second = best; best = dd; id = cell + o; }
			else if (dd < second) second = dd;
		}
		float delay = hash2(id).x * 0.5 + (1.0 - uv.y) * 0.15;
		float t = clamp((progress - delay) / 0.5, 0.0, 1.0);
		vec2 off = vec2((hash2(id).y - 0.5) * 0.06 * t, t * t * 0.6);
		vec2 suv = uv - off / aspect.yx * vec2(0.0, 1.0) - vec2(off.x, 0.0);
		vec3 dark = vec3(0.02, 0.02, 0.06);
		vec4 src = texture(frozen, uv - vec2(off.x, off.y));
		float edge = 1.0 - smoothstep(0.0, 0.025, second - best);
		float alive = 1.0 - smoothstep(0.6, 1.0, t);
		vec3 c = mix(dark, src.rgb * (1.0 - t * 0.5), alive);
		c += vec3(0.75, 0.95, 1.0) * edge * smoothstep(0.0, 0.15, progress) * alive * 0.9 * hdr;
		COLOR = vec4(c, 1.0);
	}
}
