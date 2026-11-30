// 풀·나뭇잎 흔들림만 (림라이트를 끈 품질용). 띠마다 정수 픽셀 이동 (원칙 0).
shader_type canvas_item;
uniform float strength = 1.0;
uniform float speed = 1.6;
uniform float enabled = 1.0;
varying float wave;

void vertex() {
	vec2 wp = (MODEL_MATRIX * vec4(0.0, 0.0, 0.0, 1.0)).xy;
	float ph = wp.x * 0.071 + wp.y * 0.043;
	float gust = 0.6 + 0.4 * sin(TIME * 0.31 + wp.x * 0.004);
	wave = sin(TIME * speed + ph - wp.x * 0.015) * strength * gust * enabled;
}

void fragment() {
	float band = UV.y < 0.35 ? 1.0 : (UV.y < 0.65 ? 0.5 : 0.0);
	float shift = floor(wave * band + 0.5);
	COLOR = texture(TEXTURE, UV - vec2(shift * TEXTURE_PIXEL_SIZE.x, 0.0)) * COLOR;
}
