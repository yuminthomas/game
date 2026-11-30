// 풀·나뭇잎 흔들림만 (림라이트를 끈 품질용: 픽셀 셰이더를 기본으로 두어 가볍다).
shader_type canvas_item;
uniform float strength = 1.0;
uniform float speed = 1.6;
uniform float enabled = 1.0;

void vertex() {
	vec2 wp = (MODEL_MATRIX * vec4(0.0, 0.0, 0.0, 1.0)).xy;
	float ph = wp.x * 0.071 + wp.y * 0.043;
	float k = pow(clamp(1.0 - UV.y, 0.0, 1.0), 2.0);
	float gust = 0.6 + 0.4 * sin(TIME * 0.31 + wp.x * 0.004);
	VERTEX.x += sin(TIME * speed + ph) * strength * k * gust * enabled;
}
