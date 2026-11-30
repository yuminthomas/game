// 캐릭터용 림라이트 (흔들림 없음). sway.gdshader 의 fragment 와 같다.
shader_type canvas_item;
uniform float rim = 1.0;
global uniform vec2 sun_dir;
global uniform vec4 rim_color;
global uniform float rim_strength;

void fragment() {
	vec4 c = texture(TEXTURE, UV);
	float rs = rim_strength * rim;
	if (rs > 0.001 && c.a > 0.5) {
		vec2 sd = -sun_dir;
		vec2 d = vec2(sign(sd.x) * TEXTURE_PIXEL_SIZE.x, 0.0);
		vec2 d2 = vec2(0.0, sign(sd.y) * TEXTURE_PIXEL_SIZE.y);
		float e = max(1.0 - texture(TEXTURE, UV + d).a, 1.0 - texture(TEXTURE, UV + d2).a);
		c.rgb += rim_color.rgb * e * rs;
	}
	COLOR = c * COLOR;
}
