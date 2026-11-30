// 풀·나뭇잎 흔들림 + 해(달) 쪽 가장자리 테두리 빛(림라이트).
// 흔들림은 개체마다 월드 위치로 위상을 달리한다. 림라이트 방향·색·세기는 전역 셰이더 값(WorldLighting 이 매 프레임 갱신).
shader_type canvas_item;
uniform float strength = 1.0;
uniform float speed = 1.6;
uniform float enabled = 1.0;
uniform float rim = 1.0;
global uniform vec2 sun_dir;
global uniform vec4 rim_color;
global uniform float rim_strength;

void vertex() {
	vec2 wp = (MODEL_MATRIX * vec4(0.0, 0.0, 0.0, 1.0)).xy;
	float ph = wp.x * 0.071 + wp.y * 0.043;
	float k = pow(clamp(1.0 - UV.y, 0.0, 1.0), 2.0);
	float gust = 0.6 + 0.4 * sin(TIME * 0.31 + wp.x * 0.004);
	VERTEX.x += sin(TIME * speed + ph) * strength * k * gust * enabled;
}

void fragment() {
	vec4 c = texture(TEXTURE, UV);
	float rs = rim_strength * rim;
	if (rs > 0.001 && c.a > 0.5) {
		// 해 쪽(그림자 반대) 이웃이 비어 있으면 가장자리
		vec2 d = -normalize(sun_dir + vec2(0.0001)) * TEXTURE_PIXEL_SIZE;
		float e = (1.0 - texture(TEXTURE, UV + d).a) * 0.7 + (1.0 - texture(TEXTURE, UV + d * 2.0).a) * 0.3;
		c.rgb += rim_color.rgb * e * rs;
	}
	COLOR = c * COLOR;
}
