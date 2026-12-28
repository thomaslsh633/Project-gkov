// 시야 밖 어둡게: 층마다 바닥 높이의 판 하나. mask(흰색 = 보임)를 흐리게 읽어 경계를 부드럽게 한다.
shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, blend_mix;

uniform sampler2D mask : filter_linear, repeat_disable;  // 나를 가운데 둔 정사각형 (가장자리는 늘 검다)
uniform vec2 origin;            // mask 왼쪽 위의 월드 위치(m)
uniform float span = 1.0;       // mask 한 변(m)
uniform float darkness = 0.4;   // 시야 밖 최대 어둡기
uniform float blur_m = 0.7;     // 경계 흐림 반경(m)

varying vec2 world_xz;

void vertex() {
	world_xz = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xz;
}

void fragment() {
	vec2 uv = (world_xz - origin) / span;
	float r = blur_m / span;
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
