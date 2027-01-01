// 시야 mask를 부드럽게 한 번 거르고, 어두워서 안 보이는 자리를 뺀다 (Senses.can_see와 같은 규칙). 바닥의 안개 판과 벽이 이 결과를 읽으니 화면 화소마다 흐릴 필요가 없다.
shader_type canvas_item;

uniform sampler2D sharp : filter_linear, repeat_disable;  // 흑백으로 딱 끊긴 mask
uniform vec2 gap;  // 견본 사이의 간격 (sharp의 크기를 1로 본 값)
uniform sampler2DArray glow : filter_linear, repeat_disable;  // 등불의 밝기 (cutaway.gdshader와 같은 것)
uniform vec2 ground = vec2(1.0);
uniform vec2 size = vec2(1.0);    // mask가 덮는 크기(m)
uniform vec2 corner = vec2(0.0);  // mask의 왼쪽 위가 놓인 자리
uniform float layer = 0.0;        // 눈이 있는 층
uniform vec2 eye = vec2(0.0);
uniform float dark = 1e6;  // 불빛이 없는 자리가 보이는 거리(m)
uniform float full = 1.0;  // 등불에 다 밝은 자리가 보이는 거리(m)

const float SOFT = 0.75;  // 어두워지는 경계의 폭(m)의 절반

void fragment() {
	vec2 at = corner + UV * size;
	float away = distance(at, eye);
	float far = max(dark, full * textureLod(glow, vec3(at / ground, layer), 0.0).r);
	float v = 0.0;
	float total = 1e-6;
	for (int y = -3; y <= 3 && away < far + SOFT; y++) {  // 보일 수 없이 먼 자리는 거르지 않는다 (mask의 대부분)
		for (int x = -3; x <= 3; x++) {
			vec2 o = vec2(float(x), float(y));
			float w = exp(-dot(o, o) / 4.5);
			v += textureLod(sharp, UV + o * gap, 0.0).r * w;
			total += w;
		}
	}
	COLOR = vec4(vec3(v / total * (1.0 - smoothstep(far - SOFT, far + SOFT, away))), 1.0);
}
