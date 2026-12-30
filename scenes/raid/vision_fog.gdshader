// 시야 밖 어둡게: 땅(지하에서는 지하 바닥) 위의 판 하나. 흐린 mask(흰색 = 보임)를 읽는다.
shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, blend_mix;

uniform sampler2D mask : filter_linear, repeat_disable;  // 지도 한 층 전체 (지도에 고정되어 있어 움직여도 떨리지 않는다)
uniform vec2 size = vec2(1.0);  // mask가 덮는 크기(m)
uniform float darkness = 0.4;   // 시야 밖 최대 어둡기

varying vec2 world_xz;

void vertex() {
	world_xz = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xz;
}

void fragment() {
	ALBEDO = vec3(0.0);
	ALPHA = darkness * (1.0 - texture(mask, world_xz / size).r);
}
