// 창 뒤 배경: 게임 화면을 살짝 흐리고(가벼운 9탭) 어둡고 푸르게. amount 0~1, blur 0 이면 어둡게만.
shader_type canvas_item;
uniform sampler2D screen_tex : hint_screen_texture, filter_linear;
uniform float amount = 0.0;
uniform float blur = 1.0;

void fragment() {
	vec3 c = texture(screen_tex, SCREEN_UV).rgb;
	if (blur > 0.5) {
		vec2 o = SCREEN_PIXEL_SIZE * 2.5 * amount;
		vec3 acc = c * 0.2;
		acc += (texture(screen_tex, SCREEN_UV + vec2(o.x, 0)).rgb + texture(screen_tex, SCREEN_UV - vec2(o.x, 0)).rgb
			+ texture(screen_tex, SCREEN_UV + vec2(0, o.y)).rgb + texture(screen_tex, SCREEN_UV - vec2(0, o.y)).rgb) * 0.12;
		acc += (texture(screen_tex, SCREEN_UV + o * 1.8).rgb + texture(screen_tex, SCREEN_UV - o * 1.8).rgb
			+ texture(screen_tex, SCREEN_UV + vec2(o.x, -o.y) * 1.8).rgb + texture(screen_tex, SCREEN_UV + vec2(-o.x, o.y) * 1.8).rgb) * 0.08;
		c = acc;
	}
	c = mix(c, c * vec3(0.55, 0.58, 0.72), 0.55 * amount);
	COLOR = vec4(c, 1.0);
}
