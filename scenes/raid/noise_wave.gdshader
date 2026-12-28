// 보이지 않는 적이 낸 소리: 바닥에 퍼지는 동심원 파형. 벽·지붕·안개 판에 가리지 않는다.
// INSTANCE_CUSTOM = (퍼진 정도 0~1, 반지름(m), 층: 1 위층 · 0 같은 층 · -1 아래층, 안 씀), COLOR.a = 소리 크기
shader_type spatial;
render_mode unshaded, depth_test_disabled, depth_draw_never, cull_disabled, blend_mix;

const float LINE = 0.065;  // 선 굵기의 절반(m): 폰 화면에서 보이는 굵기
const float GAP = 0.27;    // 파동 사이 간격 (반지름에 대한 비율)

varying flat vec4 wave;
varying flat vec4 tint;

void vertex() {
	wave = INSTANCE_CUSTOM;
	tint = COLOR;
}

void fragment() {
	vec2 p = UV * 2.0 - 1.0;
	float d = length(p);
	float line = LINE / wave.y;
	float a = 0.0;
	for (int k = 0; k < 3; k++) {
		float r = wave.x * 1.4 - float(k) * GAP;  // 앞 파동부터 차례로 퍼져 끝에서 사라진다
		if (r > 0.0 && r < 1.0) {
			a = max(a, (1.0 - smoothstep(line, line * 2.0, abs(d - r))) * (1.0 - r * r));
		}
	}
	if (wave.z != 0.0) {  // 가운데 세모: 위층이면 위로, 아래층이면 아래로
		vec2 q = vec2(abs(p.x), -p.y * wave.z) * wave.y / 0.4;
		if (length(q) < 1.3) {  // 세모 둘레에는 파동을 그리지 않는다
			a = q.y > -0.6 && q.y < 1.0 - q.x * 1.6 ? 1.0 - wave.x * wave.x : 0.0;
		}
	}
	ALBEDO = tint.rgb;
	ALPHA = a * tint.a;
}
