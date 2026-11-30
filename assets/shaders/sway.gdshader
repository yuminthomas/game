// 풀·나뭇잎 흔들림 (원칙 0: 기울이지 않는다) + 해(달) 쪽 테두리 빛(림라이트).
// 그림을 위에서부터 띠로 나눠 띠마다 '정수 픽셀'만큼 옆으로 민다 → 수평·수직 경계가 유지되고 띠 사이에 1px 계단이 생긴다.
// 위상에 월드 x 를 넣어 바람이 풀밭 위를 물결처럼 지나간다. 림라이트 값은 WorldLighting 이 매 프레임 넣는다.
shader_type canvas_item;
uniform float strength = 1.0;
uniform float speed = 1.6;
uniform float enabled = 1.0;
uniform float rim = 1.0;
global uniform vec2 sun_dir;
global uniform vec4 rim_color;
global uniform float rim_strength;
varying float wave;

void vertex() {
	vec2 wp = (MODEL_MATRIX * vec4(0.0, 0.0, 0.0, 1.0)).xy;
	float ph = wp.x * 0.071 + wp.y * 0.043;
	float gust = 0.6 + 0.4 * sin(TIME * 0.31 + wp.x * 0.004);
	// 물결: 서쪽에서 동쪽으로 지나가는 바람
	wave = sin(TIME * speed + ph - wp.x * 0.015) * strength * gust * enabled;
}

void fragment() {
	float band = UV.y < 0.35 ? 1.0 : (UV.y < 0.65 ? 0.5 : 0.0);
	float shift = floor(wave * band + 0.5);
	vec2 uv = UV - vec2(shift * TEXTURE_PIXEL_SIZE.x, 0.0);
	vec4 c = texture(TEXTURE, uv);
	float rs = rim_strength * rim;
	if (rs > 0.001 && c.a > 0.5) {
		// 해 쪽 이웃(가로·세로 한 칸)이 비어 있으면 가장자리
		vec2 sd = -sun_dir;
		vec2 d = vec2(sign(sd.x) * TEXTURE_PIXEL_SIZE.x, 0.0);
		vec2 d2 = vec2(0.0, sign(sd.y) * TEXTURE_PIXEL_SIZE.y);
		float e = max(1.0 - texture(TEXTURE, uv + d).a, 1.0 - texture(TEXTURE, uv + d2).a);
		c.rgb += rim_color.rgb * e * rs;
	}
	COLOR = c * COLOR;
}
