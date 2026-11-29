// 해 그림자: 그림의 모양(알파)만 쓰고 가장자리를 흐려 부드럽게. 색과 세기는 노드 modulate 가 정한다.
shader_type canvas_item;
render_mode unshaded;
uniform float blur = 1.0;

void fragment() {
	float a = texture(TEXTURE, UV).a;
	if (blur > 0.0) {
		vec2 o = TEXTURE_PIXEL_SIZE * blur;
		a = a * 0.25
			+ (texture(TEXTURE, UV + vec2(o.x, 0.0)).a + texture(TEXTURE, UV - vec2(o.x, 0.0)).a
			+ texture(TEXTURE, UV + vec2(0.0, o.y)).a + texture(TEXTURE, UV - vec2(0.0, o.y)).a) * 0.125
			+ (texture(TEXTURE, UV + o).a + texture(TEXTURE, UV - o).a
			+ texture(TEXTURE, UV + vec2(o.x, -o.y)).a + texture(TEXTURE, UV + vec2(-o.x, o.y)).a) * 0.0625;
	}
	COLOR = vec4(COLOR.rgb, COLOR.a * a);
}
