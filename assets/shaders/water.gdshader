// 물 타일 (원칙 0: 직선·직각): 줄마다 다른 속도로 흐르는 수평 물결 막대, 블록마다 가끔 켜지는 짧은 빛 막대(직각 코스틱,
// 1.0 넘는 색 → 블룸), 은은한 발광. quality 0 이면 꺼짐, 1 물결만, 2 전부. 모든 무늬는 게임 픽셀(1px) 격자에 맞춘다.
shader_type canvas_item;
uniform float quality = 2.0;
uniform float glow = 1.1;
varying vec2 world;

void vertex() {
	world = (MODEL_MATRIX * vec4(VERTEX, 0.0, 1.0)).xy;
}

float hash(vec2 p) {
	return fract(sin(dot(p, vec2(12.9898, 78.233))) * 43758.5453);
}

void fragment() {
	// 12단계 [7]: Godot 4 의 fragment COLOR 는 이미 '텍스처 × 색'이다. 예전엔 여기서 텍스처를 한 번 더 곱해(c * COLOR) 물 층의 모든 색이
	// 제곱돼 어두운 색이 거의 검정이 됐다 (물가 검은 선의 진짜 원인). 이제 COLOR 를 그대로 쓰고, 물빛만 예전 모습 그대로 두려고 따로 제곱한다.
	vec4 c = COLOR;
	vec2 wp = floor(world);
	bool is_water = c.a > 0.5 && c.b > c.r + 0.15 && c.b > 0.6;     // 물빛(B3)만 — 물가 젖은 땅 띠는 물로 치지 않음
	if (is_water) c.rgb *= c.rgb;                                     // 예전 물 색(제곱) 유지
	if (quality > 0.5 && is_water) {
		// 수평 물결 막대: 세 줄에 한 줄, 줄마다 속도가 다르고 정수 픽셀로 흐른다
		float row = wp.y;
		float sp = 3.0 + floor(hash(vec2(row, 1.0)) * 6.0);
		float x = wp.x + floor(TIME * sp);
		float seg = floor(x / 14.0);
		float fx = x - seg * 14.0;
		float len = 3.0 + floor(hash(vec2(seg, row)) * 6.0);
		if (mod(row, 3.0) < 1.0 && hash(vec2(seg, row + 5.0)) > 0.55 && fx < len)
			c.rgb = mix(c.rgb, vec3(0.56, 0.83, 0.94), 0.7);
		if (quality > 1.5) {
			// 직각 코스틱: 8×6 블록마다 가끔 켜지는 1px 높이 빛 막대
			vec2 bs = vec2(8.0, 6.0);
			vec2 blk = floor(wp / bs);
			float tt = floor(TIME * 1.5 + hash(blk) * 4.0);
			float h = hash(blk + vec2(tt * 0.37, tt * 0.11));
			vec2 lp = wp - blk * bs;
			float bx = floor(h * 4.0);
			float by = floor(fract(h * 7.0) * 5.0);
			float bl = 2.0 + floor(fract(h * 13.0) * 3.0);
			if (h > 0.62 && lp.y == by && lp.x >= bx && lp.x < bx + bl) c.rgb = vec3(1.1, 1.35, 1.4);
			c.rgb *= glow;
		}
	}
	COLOR = c;
}
