// 물 타일: 흔들리는 반사 띠, 물밑 빛 무늬(코스틱), 물가 반짝임(1.0 넘는 색 → 블룸). quality 0 이면 꺼짐, 1 반사만, 2 전부.
// 무늬는 게임 픽셀(1px) 격자에 맞춰 도트가 또렷하다.
shader_type canvas_item;
uniform float quality = 2.0;
global uniform vec4 rim_color;
varying vec2 world;

void vertex() {
	world = (MODEL_MATRIX * vec4(VERTEX, 0.0, 1.0)).xy;
}

float caustic(vec2 p, float t) {
	float a = sin(p.x * 1.7 + sin(p.y * 1.3 + t)) + sin(p.y * 1.9 + sin(p.x * 1.1 - t * 0.8));
	float b = sin((p.x + p.y) * 1.2 + sin(p.x * 0.7 - t * 0.6) * 1.5);
	return smoothstep(1.25, 1.95, a + b * 0.35);
}

void fragment() {
	vec4 c = texture(TEXTURE, UV);
	vec2 wp = floor(world);
	if (quality > 0.5 && c.a > 0.5 && c.b > c.r + 0.15) {
		// 흔들리는 반사: 밝은 가로 띠가 출렁인다
		float w = sin(wp.x * 0.35 + TIME * 1.6 + sin(wp.y * 0.2 + TIME * 0.7) * 2.0) * sin(wp.y * 0.5 - TIME * 1.1);
		if (w > 0.82) c.rgb = mix(c.rgb, vec3(0.72, 0.92, 0.9), 0.5);
		float sky = sin(wp.y * 0.11 + TIME * 0.4 + sin(wp.x * 0.05) * 1.5) * 0.5 + 0.5;
		c.rgb = mix(c.rgb, c.rgb * (0.9 + 0.2 * rim_color.rgb), sky * 0.25);
		if (quality > 1.5) {
			// 물밑 빛 무늬
			float k = caustic(wp * 0.11, TIME * 0.9) * 0.7 + caustic(wp * 0.07 + 3.0, TIME * 0.6) * 0.3;
			c.rgb += vec3(0.45, 0.75, 0.72) * k * 0.22;
			// 반짝임 (가끔, 1.0 넘게)
			float s = fract(sin(dot(floor(wp / 2.0), vec2(12.9898, 78.233))) * 43758.5453);
			if (s > 0.993 && sin(TIME * 3.0 + s * 100.0) > 0.75) c.rgb = vec3(1.4, 1.5, 1.45);
		}
	}
	COLOR = c * COLOR;
}
