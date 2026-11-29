// 화면 후처리: 구역 색보정(색 곱·채도·대비), 구름 그림자(월드 고정), 비네팅.
// 블룸은 WorldEnvironment 글로우가 맡는다. HDR 2D 에서는 화면이 선형 색이라 보정 전 sRGB 로 바꿨다가 되돌린다.
shader_type canvas_item;
uniform sampler2D screen_tex : hint_screen_texture, filter_nearest;
uniform vec3 tint = vec3(1.0);
uniform float saturation = 1.0;
uniform float contrast = 1.0;
uniform float vignette = 0.35;
uniform float linear_in = 0.0;
uniform float clouds = 1.0;
uniform float cloud_strength = 0.12;
uniform vec2 cam_origin = vec2(0.0);   // 화면 왼쪽 위의 월드 좌표
uniform vec2 view_size = vec2(640.0, 360.0);

float hash(vec2 p) { return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453); }
float noise(vec2 p) {
	vec2 i = floor(p); vec2 f = fract(p);
	vec2 u = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1, 0)), u.x), mix(hash(i + vec2(0, 1)), hash(i + vec2(1, 1)), u.x), u.y);
}

void fragment() {
	vec3 c = texture(screen_tex, SCREEN_UV).rgb;
	if (linear_in > 0.5) c = pow(max(c, vec3(0.0)), vec3(1.0 / 2.2));
	if (clouds > 0.5) {
		vec2 w = cam_origin + SCREEN_UV * view_size;
		float n = noise(w * 0.006 + vec2(TIME * 0.025, TIME * 0.01)) * 0.65 + noise(w * 0.013 - vec2(TIME * 0.015, 0.0)) * 0.35;
		c *= 1.0 - smoothstep(0.55, 0.75, n) * cloud_strength;
	}
	c *= tint;
	float l = dot(c, vec3(0.299, 0.587, 0.114));
	c = mix(vec3(l), c, saturation);
	c = (c - 0.5) * contrast + 0.5;
	vec2 d = SCREEN_UV - 0.5;
	c *= 1.0 - smoothstep(0.35, 0.85, length(d * vec2(1.0, 0.8))) * vignette;
	if (linear_in > 0.5) c = pow(max(c, vec3(0.0)), vec3(2.2));
	COLOR = vec4(c, 1.0);
}
