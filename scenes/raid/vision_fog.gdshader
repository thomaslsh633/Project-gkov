// 시야 밖 어둡게: 땅(지하에서는 지하 바닥) 위의 판 하나. 흐린 mask(흰색 = 보임)를 읽는다.
shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, blend_mix;

uniform sampler2D mask : filter_linear, repeat_disable;  // 지도 눈금에 맞춰 놓여 있어 움직여도 떨리지 않는다
uniform vec2 size = vec2(1.0);  // mask가 덮는 크기(m)
uniform vec2 corner = vec2(0.0);  // mask의 왼쪽 위가 놓인 자리
uniform vec3 away : source_color = vec3(0.0);  // 섞는 색 (raid_sky.gd)
uniform float darkness = 0.4;   // 시야 밖 최대 어둡기
uniform sampler2D rays : filter_linear, repeat_disable;  // 등불 지도와 그 층 (cutaway.gdshader와 같은 것)
uniform sampler2D rays_low : filter_linear, repeat_disable;
uniform int here = -99;
uniform int here_low = -99;
uniform int layer = 0;          // 판이 깔린 층
uniform vec2 ground = vec2(1.0);
uniform float night = 0.0;

varying vec2 world_xz;

void vertex() {
	world_xz = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xz;
}

void fragment() {
	vec3 l = vec3(0.0);  // 등이 비추는 자리에는 같은 밝기의 등의 색을 섞는다: 누런빛과 청록이 군청에 묻히지 않는다
	if (night > 0.0 && (layer == here || layer == here_low)) {
		vec2 uv = clamp(world_xz, vec2(0.1), ground - 0.1) / ground * vec2(1.0, 2.0 / 3.0);
		l = layer == here ? textureLod(rays, uv, 0.0).rgb : textureLod(rays_low, uv, 0.0).rgb;
		l *= l * 3.4;
	}
	vec3 hue = l / max(max(l.r, l.g), max(l.b, 0.001));
	ALBEDO = mix(away, hue * dot(away, vec3(0.7, 1.4, 0.25)), smoothstep(0.0, 1.0, dot(l, vec3(1.0))) * night);
	ALPHA = darkness * (1.0 - texture(mask, (world_xz - corner) / size).r);
}
