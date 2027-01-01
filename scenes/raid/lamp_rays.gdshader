// 등 하나의 빛: 가운데에서 멀어질수록 어둡다. UV = 등에서 잰 자리 / 빛이 닿는 거리
shader_type canvas_item;
render_mode blend_add, unshaded;

void fragment() {
	float d = length(UV);
	float pool = 1.0 / (1.0 + d * d * 7.0);        // 벽등 아래에 고이고 길게 꼬리를 끄는 모양
	float edge = clamp(1.0 - d * d * d * d, 0.0, 1.0);
	COLOR = vec4(COLOR.rgb * pool * edge * edge * 0.5, 1.0);  // 겹쳐도 넘치지 않게 절반으로 담는다
}
