// 시야 mask를 부드럽게 한 번 거른다. 바닥의 안개 판과 벽이 이 결과를 읽으니 화면 화소마다 흐릴 필요가 없다.
shader_type canvas_item;

uniform sampler2D sharp : filter_linear, repeat_disable;  // 흑백으로 딱 끊긴 mask
uniform vec2 gap;  // 견본 사이의 간격 (sharp의 크기를 1로 본 값)

void fragment() {
	float v = 0.0;
	float total = 0.0;
	for (int y = -3; y <= 3; y++) {
		for (int x = -3; x <= 3; x++) {
			vec2 o = vec2(float(x), float(y));
			float w = exp(-dot(o, o) / 4.5);
			v += texture(sharp, UV + o * gap).r * w;
			total += w;
		}
	}
	COLOR = vec4(vec3(v / total), 1.0);
}
