// 11단계 [3] 해 그림자 묶음 (CanvasGroup): 모든 물체 그림자를 한 버퍼에 합친 뒤 한 색·한 투명도로 칠한다.
// 겹친 곳도 알파가 1 을 넘지 않아 더 진해지지 않는다. soft(화면 px) 만큼 둘레를 고르게 흐려 가장자리를 살짝 부드럽게.
shader_type canvas_item;
render_mode unshaded;

uniform sampler2D screen_tex : hint_screen_texture, filter_linear, repeat_disable;
uniform vec4 color = vec4(0.06, 0.07, 0.18, 0.4);
uniform float soft = 1.5;
uniform int taps = 9;          // 1: 흐림 없음, 5: 십자(중간 품질), 9: 십자 + 대각(높음)

void fragment() {
	float a = texture(screen_tex, SCREEN_UV).a;
	if (soft > 0.01 && taps > 1) {
		vec2 px = SCREEN_PIXEL_SIZE * soft;
		float s = a * 2.0;
		s += texture(screen_tex, SCREEN_UV + vec2(px.x, 0.0)).a;
		s += texture(screen_tex, SCREEN_UV - vec2(px.x, 0.0)).a;
		s += texture(screen_tex, SCREEN_UV + vec2(0.0, px.y)).a;
		s += texture(screen_tex, SCREEN_UV - vec2(0.0, px.y)).a;
		if (taps > 5) {
			s += texture(screen_tex, SCREEN_UV + px * 0.7).a * 0.5;
			s += texture(screen_tex, SCREEN_UV - px * 0.7).a * 0.5;
			s += texture(screen_tex, SCREEN_UV + vec2(px.x, -px.y) * 0.7).a * 0.5;
			s += texture(screen_tex, SCREEN_UV + vec2(-px.x, px.y) * 0.7).a * 0.5;
			a = s / 8.0;
		} else {
			a = s / 6.0;
		}
	}
	COLOR = vec4(color.rgb, clamp(a, 0.0, 1.0) * color.a);
}
