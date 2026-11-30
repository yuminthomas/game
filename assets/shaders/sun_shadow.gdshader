// 11단계 [3] 해 그림자 (물체 하나): 스프라이트의 알파(실루엣)를 해 방향·높이에 따라 바닥으로 비춘다.
// 발밑(노드 원점, y=0)보다 위로 h px 인 점은 땅에서 (sun_shadow.x·h, sun_shadow.y·h) 로 옮겨진다 → 밑면은 제자리(물체에 붙음),
// 위로 갈수록 해 반대쪽으로 길게. 뚫린 곳(아치·창·가지 틈)은 알파가 0 이라 그림자에서도 뚫린다.
// 색·투명도·흐림은 묶음(SunShadows, CanvasGroup)의 shadow_group.gdshader 가 한 번에 칠한다 (겹쳐도 진해지지 않게).
shader_type canvas_item;
render_mode unshaded;

global uniform vec4 sun_shadow;   // xy: 높이 1px 당 땅에서 밀리는 양, z: (쓰지 않음), w: 0 이면 그림자 없음

void vertex() {
	float h = max(0.0, -VERTEX.y);
	VERTEX = vec2(VERTEX.x + sun_shadow.x * h, sun_shadow.y * h);
}

void fragment() {
	// 선형 필터 + 0.5 근처를 부드럽게: 비스듬히 늘어난 텍셀 계단 대신 화면 해상도의 매끈한 윤곽
	float a = smoothstep(0.3, 0.7, texture(TEXTURE, UV).a);
	COLOR = vec4(1.0, 1.0, 1.0, a);
}
