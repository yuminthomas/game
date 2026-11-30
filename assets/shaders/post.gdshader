// 화면 후처리 한 번에: 아지랑이(일렁임) → 색수차·방사 블러 → 틸트시프트 → 안개(광원 근처만 밝게) → 빛줄기 →
// 나뭇잎 그림자 얼룩 → 구름 그림자 → 구역 색보정 → LUT → 비네팅.
// 효과마다 세기 uniform 이 0 이면 건너뛴다 (품질·설정은 WorldLighting 이 Gfx 로 정한다).
// HDR 2D 에서는 화면이 선형 색이라 보정 전에 sRGB 로 바꿨다가 되돌린다.
shader_type canvas_item;
uniform sampler2D screen_tex : hint_screen_texture, filter_linear;
uniform float linear_in = 0.0;
uniform vec2 cam_origin = vec2(0.0);   // 화면 왼쪽 위의 월드 좌표
uniform vec2 view_size = vec2(640.0, 360.0);
// 색보정
uniform vec3 tint = vec3(1.0);
uniform float saturation = 1.0;
uniform float contrast = 1.0;
uniform float vignette = 0.2;
uniform float clouds = 1.0;
uniform float cloud_strength = 0.12;
// 숲 마스크 (흰 곳 = 숲). 월드 → 마스크 UV
uniform sampler2D forest_mask : filter_linear, repeat_disable;
uniform vec2 mask_origin = vec2(0.0);
uniform vec2 mask_size = vec2(1.0);
uniform float has_mask = 0.0;
// 안개
uniform float fog = 0.0;
uniform vec3 fog_color = vec3(0.8, 0.85, 0.95);
uniform int light_count = 0;
uniform vec4 lights[8];        // xy 화면 UV, z 반지름(화면 높이 비율), w 세기
uniform vec3 light_cols[8];
uniform float fog_light = 0.6;
uniform float wet = 0.0;       // 젖은 바닥: 어둡게 + 웅덩이 윤기 + 광원 반사
// 빛줄기·나뭇잎 그림자
uniform float rays = 0.0;
uniform vec3 ray_color = vec3(1.0, 0.95, 0.75);
uniform vec2 ray_dir = vec2(0.45, 1.0);
uniform float dapple = 0.0;
uniform float wind = 1.0;
// 틸트시프트
uniform float tilt = 0.0;
uniform float tilt_band = 0.28;
// 아지랑이
uniform float haze = 0.0;
// 색수차·방사 블러 (스킬·보스 순간)
uniform float chroma = 0.0;
uniform float radial = 0.0;
uniform vec2 focus = vec2(0.5);
uniform float zoom = 1.0;      // 후처리 줌 (도트는 정수배로 그린 뒤 화면을 확대)
// LUT (32×32×32 를 가로로 펼친 1024×32). a·b = 이전 날씨의 시간대 A·B, c·d = 지금 날씨의 시간대 A·B
uniform sampler2D lut_a : filter_linear, repeat_disable;
uniform sampler2D lut_b : filter_linear, repeat_disable;
uniform sampler2D lut_c : filter_linear, repeat_disable;
uniform sampler2D lut_d : filter_linear, repeat_disable;
uniform float lut_t = 0.0;      // 시간대 A → B
uniform float lut_w = 1.0;      // 이전 날씨 → 지금 날씨
uniform float lut_single = 0.0; // 낮음: 지금 LUT 하나만
uniform float lut_amount = 0.0;

float hash(vec2 p) { return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453); }
float noise(vec2 p) {
	vec2 i = floor(p); vec2 f = fract(p);
	vec2 u = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1, 0)), u.x), mix(hash(i + vec2(0, 1)), hash(i + vec2(1, 1)), u.x), u.y);
}
vec3 to_s(vec3 c) { return linear_in > 0.5 ? pow(max(c, vec3(0.0)), vec3(1.0 / 2.2)) : c; }
vec3 to_l(vec3 c) { return linear_in > 0.5 ? pow(max(c, vec3(0.0)), vec3(2.2)) : c; }

vec3 lut(sampler2D t, vec3 c) {
	c = clamp(c, 0.0, 1.0);
	float b = c.b * 31.0;
	float b0 = floor(b); float b1 = min(b0 + 1.0, 31.0);
	vec2 uv0 = vec2((b0 * 32.0 + c.r * 31.0 + 0.5) / 1024.0, (c.g * 31.0 + 0.5) / 32.0);
	vec2 uv1 = vec2((b1 * 32.0 + c.r * 31.0 + 0.5) / 1024.0, (c.g * 31.0 + 0.5) / 32.0);
	return mix(texture(t, uv0).rgb, texture(t, uv1).rgb, b - b0);
}

void fragment() {
	vec2 uv = SCREEN_UV;
	if (abs(zoom - 1.0) > 0.001) uv = (uv - 0.5) / zoom + 0.5;
	vec2 w = cam_origin + uv * view_size;
	float aspect = view_size.x / view_size.y;
	if (haze > 0.0) {
		// 줄(게임 픽셀 2줄)마다 통째로 정수 픽셀만큼 좌우로 밀린다 (원칙 0)
		float n = noise(vec2(floor(w.y / 2.0) * 0.4, TIME * 2.2));
		uv.x += round((n - 0.5) * haze * 2.0) / view_size.x;
	}
	vec3 c;
	if (chroma > 0.001 || radial > 0.001) {
		vec2 d = uv - focus;
		vec2 off = d * chroma * 0.02;
		c = vec3(texture(screen_tex, uv + off).r, texture(screen_tex, uv).g, texture(screen_tex, uv - off).b);
		if (radial > 0.001) {
			vec3 acc = c;
			for (int i = 1; i <= 6; i++) acc += texture(screen_tex, uv - d * radial * 0.03 * float(i)).rgb;
			c = acc / 7.0;
		}
	} else {
		c = texture(screen_tex, uv).rgb;
	}
	if (tilt > 0.001) {
		float e = max(0.0, abs(uv.y - 0.5) * 2.0 - (1.0 - tilt_band * 2.0)) / (tilt_band * 2.0);
		if (e > 0.0) {
			float r = e * tilt * 3.0 / view_size.y;
			vec3 acc = c;
			for (int i = 0; i < 8; i++) {
				float a = float(i) * 0.785398;
				acc += texture(screen_tex, uv + vec2(cos(a) / aspect, sin(a)) * r).rgb;
			}
			c = acc / 9.0;
		}
	}
	c = to_s(c);
	float m = 0.0;
	if (has_mask > 0.5) m = texture(forest_mask, (w - mask_origin) / mask_size).r;
	// 나뭇잎 그림자 얼룩 (원칙 0: 직사각형): 6×4px 블록마다 켜지고 꺼지는 빛 조각, 바람에 정수 픽셀씩 밀림
	if (dapple > 0.001 && m > 0.05) {
		vec2 shift = floor(vec2(sin(TIME * 0.6), cos(TIME * 0.45)) * 3.0 * wind);
		vec2 blk = floor((floor(w) + shift) / vec2(14.0, 8.0));      // 7단계: 큰 직사각형, 드물게 (자잘한 점무늬 방지)
		float n = noise(blk * 0.35) * 0.7 + hash(blk + floor(TIME * 0.3 * wind)) * 0.3;
		float spot = step(0.72, n);
		float k = smoothstep(0.05, 0.6, m) * dapple;
		c *= 1.0 - k * 0.22;
		c += ray_color * spot * k * 0.32;
	}
	// 빛줄기 (12단계 [2] 다시 씀): 숲 가장자리의 나무 사이로 짧고 은은하게 비스듬히 내려오는 빛 몇 줄기.
	// 예전에는 x 열만으로 4px 세로 띠를 고르고 y 로는 숲 마스크만 봐서, 숲 전체 높이로 화면 위아래 긴 세로 띠가 생겼다.
	// 이제: 기울인 좌표(해 방향 ray_dir)를 칸(48×64 px)으로 나눠 칸마다 드물게 한 줄기, 길이 18~40px, 양 끝이 부드럽게 사라진다.
	if (rays > 0.001 && m > 0.08 && m < 0.92) {
		float slope = ray_dir.x / max(0.2, ray_dir.y);
		vec2 sw = vec2(w.x - w.y * slope, w.y);
		vec2 cell = vec2(48.0, 64.0);
		vec2 cid = floor(sw / cell);
		vec2 f = sw - cid * cell;
		float h = hash(cid);
		if (h > 0.62) {
			float cx = 10.0 + hash(cid + 3.1) * (cell.x - 20.0);
			float len = 18.0 + hash(cid + 7.7) * 22.0;
			float y0 = hash(cid + 1.3) * (cell.y - len);
			float along = (f.y - y0) / len;
			if (along > 0.0 && along < 1.0) {
				float wid = 1.5 + hash(cid + 5.9) * 1.5;
				float across = 1.0 - smoothstep(wid * 0.35, wid, abs(f.x - cx));
				float ends = sin(along * 3.14159) * (1.0 - along * 0.4);
				float breathe = 0.6 + 0.4 * sin(TIME * 0.4 + h * 20.0);
				float edge = smoothstep(0.08, 0.3, m) * (1.0 - smoothstep(0.6, 0.92, m));   // 숲 가장자리에서만
				c += ray_color * across * ends * breathe * edge * rays * 0.16;
			}
		}
	}
	// 안개: 월드에 고정된 옅은 안개, 광원 근처는 안개가 빛을 머금어 밝아진다
	if (fog > 0.001) {
		float n = noise(w * 0.012 + vec2(TIME * 0.02, TIME * 0.006)) * 0.6 + noise(w * 0.03 - vec2(TIME * 0.035, 0.0)) * 0.4;
		float d = fog * (0.55 + 0.45 * n);
		vec3 glow = vec3(0.0);
		for (int i = 0; i < 8; i++) {
			if (i >= light_count) break;
			vec2 dv = (uv - lights[i].xy) * vec2(aspect, 1.0);
			float f = 1.0 - smoothstep(0.0, lights[i].z, length(dv));
			glow += light_cols[i] * f * f * lights[i].w;
		}
		c = mix(c, fog_color, clamp(d, 0.0, 0.85));
		c += glow * (0.3 + d) * fog_light;
	}
	if (wet > 0.001) {
		vec2 pb = floor(w / vec2(8.0, 4.0));                    // 웅덩이도 직사각형 블록
		float pd = step(0.64, noise(pb * 0.2) * 0.7 + noise(pb * 0.55) * 0.3);
		c *= 1.0 - 0.12 * wet;
		c = mix(c, c * 1.12 + fog_color * 0.06, pd * wet * 0.6);
		vec3 refl = vec3(0.0);
		for (int i = 0; i < 8; i++) {
			if (i >= light_count) break;
			vec2 dv = (uv - lights[i].xy - vec2(0.0, lights[i].z * 0.35)) * vec2(aspect * 3.0, 0.9);
			float f = 1.0 - smoothstep(0.0, lights[i].z, length(dv));
			refl += light_cols[i] * f * lights[i].w;
		}
		float shimmer = 0.75 + 0.25 * sin(w.y * 0.9 + TIME * 3.0);
		c += refl * (0.25 + pd * 0.6) * wet * shimmer;
	}
	if (clouds > 0.5) {
		float n = noise(w * 0.006 + vec2(TIME * 0.025, TIME * 0.01)) * 0.65 + noise(w * 0.013 - vec2(TIME * 0.015, 0.0)) * 0.35;
		c *= 1.0 - smoothstep(0.55, 0.75, n) * cloud_strength;
	}
	c *= tint;
	float l = dot(c, vec3(0.299, 0.587, 0.114));
	c = mix(vec3(l), c, saturation);
	c = (c - 0.5) * contrast + 0.5;
	if (lut_amount > 0.001) {
		vec3 hdr_extra = max(c - 1.0, vec3(0.0));   // 1.0 넘는 빛은 LUT 뒤에 다시 더해 블룸이 살게
		vec3 g;
		if (lut_single > 0.5) g = lut(lut_c, c);
		else {
			vec3 cur = mix(lut(lut_c, c), lut(lut_d, c), lut_t);
			g = lut_w < 0.999 ? mix(mix(lut(lut_a, c), lut(lut_b, c), lut_t), cur, lut_w) : cur;
		}
		c = mix(c, g, lut_amount) + hdr_extra;
	}
	vec2 dd = SCREEN_UV - 0.5;
	c *= 1.0 - smoothstep(0.4, 0.95, length(dd * vec2(1.0, 0.85))) * vignette;
	COLOR = vec4(to_l(c), 1.0);
}
