// 11단계 [6] 포탈 빛의 막: 문틀 안을 채우는 청백색 빛. 세로 띠가 천천히 옆으로 흐르며 은은하게 일렁이고(수직 띠만 — 원칙 0),
// 아래쪽이 조금 더 밝다. glow(0~1, 가까이 오면 1)로 밝아지고, 띠의 가장 밝은 곳은 1.3 을 넘어 블룸이 걸린다.
shader_type canvas_item;
render_mode unshaded;

uniform vec3 color = vec3(0.8, 0.95, 1.0);
uniform float glow = 0.0;
uniform float base_alpha = 0.2;
uniform float peak = 1.4;      // 띠 가장 밝은 곳 배율 (HDR)

void fragment() {
	float x = UV.x;
	float y = UV.y;
	// 세로 띠 세 겹: 서로 다른 속도로 흐른다
	float b = 0.5 + 0.5 * sin(x * 19.0 + TIME * 0.9);
	b = b * 0.6 + 0.4 * (0.5 + 0.5 * sin(x * 7.0 - TIME * 0.55 + 1.3));
	b = mix(b, 0.5 + 0.5 * sin(x * 31.0 + TIME * 1.7), 0.25);
	// 가장자리(문틀 쪽)는 옅게, 아래는 밝게
	float edge = smoothstep(0.0, 0.18, x) * smoothstep(1.0, 0.82, x);
	float vert = mix(0.75, 1.0, y) * smoothstep(0.0, 0.12, y);
	float k = 0.55 + 0.45 * glow;
	float a = (base_alpha + 0.2 * b) * edge * vert * k;
	vec3 c = color * mix(1.0, peak, b * b * (0.4 + 0.6 * glow));
	COLOR = vec4(c, a);
}
