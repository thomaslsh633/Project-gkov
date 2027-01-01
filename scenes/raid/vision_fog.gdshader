// 시야 밖 어둡게: 땅(지하에서는 지하 바닥) 위의 판 하나. 흐린 mask(흰색 = 보임)를 읽는다.
shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, blend_mix;

uniform sampler2D mask : filter_linear, repeat_disable;  // 지도 눈금에 맞춰 놓여 있어 움직여도 떨리지 않는다
uniform vec2 size = vec2(1.0);  // mask가 덮는 크기(m)
uniform vec2 corner = vec2(0.0);  // mask의 왼쪽 위가 놓인 자리
uniform vec3 tint : source_color = vec3(0.0);  // 어두운 곳에서는 검정 대신 군청
uniform float darkness = 0.4;   // 시야 밖 최대 어둡기

varying vec2 world_xz;

void vertex() {
	world_xz = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xz;
}

void fragment() {
	ALBEDO = tint;
	ALPHA = darkness * (1.0 - texture(mask, (world_xz - corner) / size).r);
}
