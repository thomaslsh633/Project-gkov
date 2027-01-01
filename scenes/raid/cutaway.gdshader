// 벽·바닥·지붕 재질. 점묘(디더)로 깎아서 뒤를 보여 준다: 반투명과 달리 그리는 순서 문제가 없고, 나중에 3D 모델에 입혀도 그대로 쓴다.
//  fade  = 층 전체가 사라지는 정도 (지붕 투명화, 위층 숨기기). 노드마다 다르다
//  색의 알파 = 비치는 정도 (창유리)
//  mask = 시야. 보이지 않는 곳의 벽을 바닥의 안개 판(vision_fog.gdshader)과 같은 정도로 어둡게 한다
//  INSTANCE_CUSTOM = 재질의 무늬 (raid_blocks.gd의 LOOK): x 1 석고 벽, 2 나무, 3 모래주머니, 4 등 / y 상한 정도 (등은 켜짐 1) / z 모래주머니의 몇째 층
//  glow = 등불의 밝기 (core/lighting.gd). 햇빛이 약한 밤과 지하에서 등 둘레를 밝힌다
//  holes = 가려지면 안 되는 것들. 카메라와 그 사이에 끼인 부분만 둥글게 깎는다 (벽 컷어웨이)
shader_type spatial;

uniform vec4 holes[16];        // xyz = 대상의 발밑에서 1m 위, w = 구멍 반지름(m)
uniform int hole_count = 0;
instance uniform float fade = 0.0;
instance uniform float dim = 0.0;  // 1이면 mask와 상관없이 고르게 어둡다 (올려다보는 지붕)
uniform sampler2D mask : filter_linear, repeat_disable;  // 흰색 = 보임
uniform vec2 size = vec2(1.0);  // mask가 덮는 크기(m)
uniform vec2 corner = vec2(0.0);  // mask의 왼쪽 위가 놓인 자리
uniform float darkness = 0.0;
uniform sampler2DArray glow : filter_linear, repeat_disable;  // 등불의 밝기: 층마다 한 장 (격자의 층 순서. 지하는 맨 뒤부터)
uniform vec2 ground = vec2(1.0);  // glow 한 장이 덮는 크기(m)
uniform int layers = 1;         // glow의 장수
uniform int deep = 0;           // 그 가운데 지하의 층수
uniform float level = 1.0;      // 불빛이 없는 자리의 밝기 (햇빛의 세기). 등불 아래는 이것과 상관없이 밝다
uniform vec3 lamp : source_color = vec3(1.0);
uniform sampler2D rays : filter_linear, repeat_disable;  // 내 층의 등불을 종류마다의 색으로 그린 것 (raid_light.gd. mask와 같은 자리)
uniform sampler2D rays_low : filter_linear, repeat_disable;  // 위층에 있을 때 내려다보이는 땅의 것
uniform int here = -99;         // rays가 그린 층 (glow의 몇째 장)
uniform int here_low = -99;
uniform float fog_y = 0.0;      // 안개 판의 높이. 그 아래는 판이 덮으니 두 번 어둡게 하지 않는다

const float STORY = 2.4;       // Grid.STORY
const float POWER = 3.4;       // 등의 세기 (rays는 겹쳐도 넘치지 않게 절반으로 담겨 있다)
const float LEFT = 0.12;       // 깎인 자리에 남기는 점의 비율
const float STUB = 0.35;       // 깎아도 남기는 벽 밑동 높이(m): 어디가 벽인지는 보인다

varying vec3 world;
varying flat vec3 face;        // 면이 보는 방향 (월드)
varying flat vec2 across;      // 블록의 얇은 쪽: 벽이면 벽을 가로지르는 방향
varying vec3 spot;             // 블록의 모서리에서 잰 자리 (m)
varying flat vec3 extent;      // 블록의 크기 (m)
varying flat vec3 look;

void vertex() {
	vec2 x = MODEL_MATRIX[0].xz;
	vec2 z = MODEL_MATRIX[2].xz;
	across = normalize(length(x) < length(z) ? x : z);
	face = normalize(mat3(MODEL_MATRIX) * NORMAL);
	world = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	extent = vec3(length(MODEL_MATRIX[0].xyz), length(MODEL_MATRIX[1].xyz), length(MODEL_MATRIX[2].xyz));
	spot = (VERTEX + 0.5) * extent;
	look = INSTANCE_CUSTOM.xyz;
}

float noise(vec2 p) {
	return fract(sin(dot(p, vec2(12.9898, 78.233))) * 43758.5453);
}

vec3 beam(bool own, vec2 q) {
	return (own ? textureLod(rays, q, 0.0).rgb : textureLod(rays_low, q, 0.0).rgb) * POWER;
}

// 재질의 무늬를 밝기로. p: 면 위의 자리, wide: 면의 크기 (둘 다 x는 블록의 긴 쪽), along: 월드에서 면을 따라 잰 자리
float pattern(vec3 kind, vec2 p, vec2 wide, bool top, float along) {
	float shade = 1.0;
	if (kind.x < 1.5) {  // 석고: 속이 빈 두 겹의 판. 1m마다 이음매
		shade = top ? (abs(p.y / wide.y - 0.5) < 0.22 ? 0.5 : 1.0) : abs(fract(along + 0.5) - 0.5) < 0.03 ? 0.7 : 1.0;
	} else if (kind.x < 2.5) {  // 나무: 가장자리 틀과 널빤지
		vec2 rim = min(p, wide - p);
		float edge = min(rim.x, rim.y);
		float row = p.y / 0.25;
		shade = edge < 0.1 ? 1.3 : 1.0 + 0.16 * (noise(vec2(floor(row), wide.x)) - 0.5);
		if (abs(edge - 0.11) < 0.02 || edge > 0.1 && abs(fract(row + 0.5) - 0.5) < 0.08) {
			shade = 0.55;
		}
	} else {  // 모래주머니: 층마다 반 개씩 어긋난 둥근 자루
		vec2 q = abs(vec2(fract(p.x / 0.5 + 0.5 * kind.z) - 0.5, top ? 0.0 : p.y / wide.y - 0.5)) * 2.0;
		float far = max(q.x, q.y);
		shade = 1.2 - 0.7 * far * far * far * far;
	}
	if (noise(floor(p / 0.125) + floor(wide * 7.0)) < kind.y * 0.45) {  // 떨어져 나간 자리
		shade *= 0.5;
	}
	return shade;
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
		// 대상보다 카메라 쪽에 선 벽이거나 머리 위의 지붕과 바닥판(발밑에서 2.41m부터). 뒤의 벽(2.4m까지)은 가리지 않으니 둔다
		bool front = dot(off, across) * dot(near, across) > 0.1 || world.y > holes[i].y + 1.405;
		if (front && distance(world, CAMERA_POSITION_WORLD) < along && world.y > holes[i].y - 1.0 + STUB) {
			cut = max(cut, (1.0 - LEFT) * (1.0 - smoothstep(holes[i].w * 0.65, holes[i].w, length(to - dir * along))));
		}
	}
	if (bayer2(FRAGCOORD.xy * 0.5) * 0.25 + bayer2(FRAGCOORD.xy) + 0.03 < cut) {
		discard;
	}
	float lit = 1.0;
	if (darkness > 0.0 && world.y > fog_y) {
		vec2 p = world.xz - corner + face.xz * 0.4;  // 벽면은 그 앞의 바닥이 보이는 만큼, 윗면은 둘레 어디든 보이는 만큼 밝다
		float sum = 0.0;
		float most = 0.0;
		for (int i = 0; i < 4; i++) {
			vec2 d = vec2(float(i & 1) - 0.5, float(i >> 1) - 0.5) * 0.6;
			float v = textureLod(mask, (p + d) / size, 0.0).r;
			sum += v * 0.25;
			most = max(most, v);
		}
		lit = abs(face.y) > 0.5 ? most : sum;
	}
	float shade = 1.0;
	if (look.x > 0.5 && look.x < 3.5) {
		bool top = abs(face.y) > 0.5;
		bool turned = top ? extent.z > extent.x : abs(face.x) > 0.5;  // 면의 긴 쪽이 z인지
		vec2 p = top ? (turned ? spot.zx : spot.xz) : vec2(turned ? spot.z : spot.x, spot.y);
		vec2 wide = top ? (turned ? extent.zx : extent.xz) : vec2(turned ? extent.z : extent.x, extent.y);
		shade = pattern(look, p, wide, top, turned ? world.z : world.x);
	}
	vec3 color = COLOR.rgb * shade;
	vec3 glowing = vec3(0.0);
	if (level < 1.0) {
		float f = world.y < -0.1 ? floor((world.y + 0.05) / STORY) + float(layers) : clamp(floor((world.y - 0.005) / STORY), 0.0, float(layers - deep - 1));  // 벽 꼭대기는 그 층의 것
		float night = clamp((1.0 - level) * 2.0, 0.0, 1.0);
		vec2 q = (world.xz + face.xz * 0.35 - corner) / size;
		bool wall = extent.y > 1.9;
		bool own = int(f) == here;
		if (wall && face.y > 0.5) {  // 잘린 벽의 윗면은 빛을 받지 않는다: 방과 방이 또렷이 갈린다
			color *= mix(1.0, 0.3, night);
		} else if ((own || int(f) == here_low) && q == clamp(q, vec2(0.0), vec2(1.0))) {
			vec3 l = beam(own, q);
			if (wall && abs(face.y) < 0.5) {  // 벽은 등의 높이에서 아래로 갈수록 어둡다
				l *= mix(0.45, 1.15, smoothstep(0.0, 1.9, mod(world.y, STORY)));
			} else if (abs(face.y) < 0.5) {  // 물건은 등 쪽 면이 밝고 반대쪽 면이 어둡다
				vec2 o = 0.5 / size;
				vec2 to = vec2(dot(beam(own, q + vec2(o.x, 0.0)) - beam(own, q - vec2(o.x, 0.0)), vec3(1.0)), dot(beam(own, q + vec2(0.0, o.y)) - beam(own, q - vec2(0.0, o.y)), vec3(1.0)));
				l *= 0.3 + 0.9 * smoothstep(-0.5, 0.8, dot(to / max(length(to), 0.001), face.xz));
			}
			glowing = color * l * night;
			color = mix(color, color * vec3(1.35, 1.12, 0.7), min(dot(l, vec3(0.6)), 1.0) * night);  // 등불 아래에서는 군청을 걷는다: 섞이면 보랏빛이 된다
		} else {
			float more = max(0.0, textureLod(glow, vec3((world.xz + face.xz * 0.5) / ground, f), 0.0).r - level);  // 벽면은 그 앞의 바닥만큼 밝다
			color *= (1.0 + more / level) * mix(vec3(1.0), lamp, more / (1.0 - level));
		}
	}
	float sight = 1.0 - darkness * (1.0 - lit * (1.0 - dim));
	if (look.x > 3.5) {
		glowing = COLOR.rgb * look.y;
		color *= 0.55 * (1.0 - look.y);
	}
	EMISSION = glowing * sight;
	ALBEDO = color * sight;
}
