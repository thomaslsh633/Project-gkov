// 벽·바닥·지붕 재질. 점묘(디더)로 깎아서 뒤를 보여 준다: 반투명과 달리 그리는 순서 문제가 없고, 나중에 3D 모델에 입혀도 그대로 쓴다.
//  fade  = 층 전체가 사라지는 정도 (지붕 투명화, 위층 숨기기). 노드마다 다르다
//  색의 알파 = 비치는 정도 (창유리)
//  holes = 가려지면 안 되는 것들. 카메라와 그 사이에 끼인 부분만 둥글게 깎는다 (벽 컷어웨이)
shader_type spatial;

uniform vec4 holes[16];        // xyz = 대상의 발밑에서 1m 위, w = 구멍 반지름(m)
uniform int hole_count = 0;
instance uniform float fade = 0.0;

const float LEFT = 0.12;       // 깎인 자리에 남기는 점의 비율
const float STUB = 0.35;       // 깎아도 남기는 벽 밑동 높이(m): 어디가 벽인지는 보인다

varying vec3 world;
varying flat vec2 across;      // 블록의 얇은 쪽: 벽이면 벽을 가로지르는 방향

void vertex() {
	vec2 x = MODEL_MATRIX[0].xz;
	vec2 z = MODEL_MATRIX[2].xz;
	across = normalize(length(x) < length(z) ? x : z);
	world = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

float bayer2(vec2 p) {
	p = floor(p);
	return fract(p.x / 2.0 + p.y * p.y * 0.75);
}

void fragment() {
	float cut = max(fade, 1.0 - COLOR.a);
	vec3 dir = normalize(world - CAMERA_POSITION_WORLD);
	for (int i = 0; i < hole_count; i++) {
		vec3 to = holes[i].xyz - CAMERA_POSITION_WORLD;
		float along = dot(to, dir);
		vec2 off = world.xz - holes[i].xz;
		vec2 near = normalize(CAMERA_POSITION_WORLD.xz - holes[i].xz);
		// 대상보다 카메라 쪽에 선 벽이거나 머리 위 지붕. 뒤의 벽은 가리지 않으니 둔다
		bool front = dot(off, across) * dot(near, across) > 0.1 || world.y > holes[i].y + 1.45;
		if (front && distance(world, CAMERA_POSITION_WORLD) < along && world.y > holes[i].y - 1.0 + STUB) {
			cut = max(cut, (1.0 - LEFT) * (1.0 - smoothstep(holes[i].w * 0.65, holes[i].w, length(to - dir * along))));
		}
	}
	if (bayer2(FRAGCOORD.xy * 0.5) * 0.25 + bayer2(FRAGCOORD.xy) + 0.03 < cut) {
		discard;
	}
	ALBEDO = COLOR.rgb;
}
