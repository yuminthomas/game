// 물 타일: 월드 좌표로 움직이는 잔물결과 반짝임. quality 0 이면 꺼짐.
shader_type canvas_item;
uniform float quality = 2.0;
varying vec2 world;

void vertex() {
	world = (MODEL_MATRIX * vec4(VERTEX, 0.0, 1.0)).xy;
}

void fragment() {
	vec4 c = texture(TEXTURE, UV);
	if (quality > 0.5 && c.a > 0.5 && c.b > c.r + 0.15) {
		float w = sin(world.x * 0.35 + TIME * 1.6 + sin(world.y * 0.2 + TIME * 0.7) * 2.0) * sin(world.y * 0.5 - TIME * 1.1);
		if (w > 0.82) c.rgb = mix(c.rgb, vec3(0.72, 0.92, 0.9), 0.55);
		if (quality > 1.5) {
			float s = fract(sin(dot(floor(world / 2.0), vec2(12.9898, 78.233))) * 43758.5453);
			if (s > 0.995 && sin(TIME * 3.0 + s * 100.0) > 0.7) c.rgb = vec3(0.95, 1.0, 0.98);
		}
	}
	COLOR = c * COLOR;
}
