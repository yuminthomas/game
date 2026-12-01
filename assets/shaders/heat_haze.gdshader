// 14단계 [4] 불꽃 위 아지랑이: 화면을 세로 줄마다 옆으로 아주 조금 흔들어 일렁이게 (위로 갈수록 약하게). 높음 품질만.
shader_type canvas_item;
uniform sampler2D screen_tex : hint_screen_texture, filter_linear;
uniform float strength = 1.0;     // 화면 px
uniform float phase = 0.0;

void fragment() {
	float fade = smoothstep(0.0, 0.6, UV.y) * (1.0 - smoothstep(0.85, 1.0, UV.y));
	float w = sin(UV.y * 22.0 - TIME * 6.0 + phase) * 0.6 + sin(UV.y * 9.0 - TIME * 3.7 + phase * 1.7) * 0.4;
	vec2 off = vec2(w * strength * fade * SCREEN_PIXEL_SIZE.x, 0.0);
	COLOR = vec4(texture(screen_tex, SCREEN_UV + off).rgb, fade > 0.01 ? 1.0 : 0.0);
}
