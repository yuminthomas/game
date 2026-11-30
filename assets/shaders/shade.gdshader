// 숲 그늘: 흰 곳(숲)을 amount 만큼 곱하기로 어둡게, 그늘은 살짝 푸르게 (차가운 그림자).
shader_type canvas_item;
render_mode blend_mul, unshaded;
uniform float amount = 0.35;

void fragment() {
	float f = smoothstep(0.15, 0.85, texture(TEXTURE, UV).r) * amount;
	COLOR = vec4(mix(vec3(1.0), vec3(0.78, 0.84, 1.0), f) * (1.0 - f * 0.75), 1.0);
}
