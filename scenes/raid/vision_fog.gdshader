// 시야 밖 어둡게: 바닥 높이의 판 하나. mask(흰색 = 보임)를 흐리게 읽어 경계를 부드럽게 한다.
shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, blend_mix;

uniform sampler2D mask : filter_linear, repeat_disable;
uniform vec2 map_size;          // 지도 크기(m). mask는 지도 전체를 덮는다
uniform float shift = 0.0;      // 이 판이 읽을 층의 자리: 2층은 지도에서 이만큼(m) 아래에 있다
uniform float darkness = 0.4;   // 시야 밖 최대 어둡기
uniform float blur_m = 0.7;     // 경계 흐림 반경(m)

varying vec2 world_xz;

void vertex() {
	world_xz = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xz + vec2(0.0, shift);
}

void fragment() {
	vec2 uv = world_xz / map_size;
	vec2 r = vec2(blur_m) / map_size;
	float v = texture(mask, uv).r * 0.2;
	for (int i = 0; i < 8; i++) {
		float a = float(i) * 0.785398;
		vec2 d = vec2(cos(a), sin(a));
		v += texture(mask, uv + d * r).r * 0.06;
		v += texture(mask, uv + d * r * 0.5).r * 0.04;
	}
	ALBEDO = vec3(0.0);
	ALPHA = darkness * (1.0 - clamp(v, 0.0, 1.0));
}
