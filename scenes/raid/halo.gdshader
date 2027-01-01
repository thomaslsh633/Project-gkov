// 등 둘레의 번짐: 카메라를 보는 둥근 판
shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, cull_disabled, fog_disabled;
varying flat vec3 tint;
void vertex() {
	tint = COLOR.rgb;
	vec4 at = VIEW_MATRIX * vec4(MODEL_MATRIX[3].xyz, 1.0);
	at.xyz += normalize(-at.xyz) * 0.6;  // 벽에 파묻히지 않게 카메라 쪽으로
	float s = length(MODEL_MATRIX[0].xyz);
	POSITION = PROJECTION_MATRIX * (at + vec4(VERTEX.xy * s, 0.0, 0.0));
}
void fragment() {
	float d = length(UV - 0.5) * 2.0;
	float a = clamp(1.0 - d, 0.0, 1.0);
	ALBEDO = tint * a * a * a * 0.55;
}
