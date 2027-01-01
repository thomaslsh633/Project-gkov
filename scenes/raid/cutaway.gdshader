// 벽·바닥·지붕 재질. 점묘(디더)로 깎아서 뒤를 보여 준다: 반투명과 달리 그리는 순서 문제가 없고, 나중에 3D 모델에 입혀도 그대로 쓴다.
//  fade  = 층 전체가 사라지는 정도 (지붕 투명화, 위층 숨기기). 노드마다 다르다
//  색의 알파 = 비치는 정도 (창유리)
//  mask = 시야. 보이지 않는 곳의 벽을 바닥의 안개 판(vision_fog.gdshader)과 같은 정도로 어둡게 한다
//  INSTANCE_CUSTOM = 재질의 무늬 (raid_blocks.gd의 LOOK): x 1 석고 벽, 3 모래주머니, 4 등, 5 모양이 있는 물건(shapes.gd: 늘리지 않고, 색은 정점에), 6~17 바닥재 / y 상한 정도 (등은 켜짐 1) / z 모래주머니의 몇째 층
//  rays = 등불 지도 (raid_light.gd): 내 층과 또 한 층(땅이나 겨눈 위층). 건물의 바깥벽은 위층 높이까지 땅의 불빛을 받고, 높을수록 어둡다. 그 밖의 층은 칸마다의 밝기(glow)만 쓴다
//  bulbs = 바닥재에 비치는 등 (raid_light.gd). 벽과 도로의 요철은 아직 없다: docs/material-plan.md
//  holes = 가려지면 안 되는 것들. 카메라와 그 사이에 끼인 부분만 둥글게 깎는다 (벽 컷어웨이)
shader_type spatial;

uniform vec4 holes[16];        // xyz = 대상의 발밑에서 1m 위, w = 구멍 반지름(m)
uniform int hole_count = 0;
uniform float hole_low = 0.0;   // 가장 낮은 대상의 발밑 높이: 그보다 낮은 바닥은 깎이지 않으니 재지 않는다
instance uniform float fade = 0.0;
instance uniform float dim = 0.0;  // 1이면 mask와 상관없이 고르게 어둡다 (올려다보는 지붕)
uniform sampler2D mask : filter_linear, repeat_disable;  // 흰색 = 보임
uniform vec2 size = vec2(1.0);  // mask가 덮는 크기(m)
uniform vec2 corner = vec2(0.0);  // mask의 왼쪽 위가 놓인 자리
uniform float darkness = 0.0;
uniform vec3 away : source_color = vec3(0.0);  // 보이지 않는 자리에 섞는 색 (raid_sky.gd)
uniform sampler2DArray glow : filter_linear, repeat_disable;  // 등불의 밝기: 층마다 한 장 (격자의 층 순서. 지하는 맨 뒤부터)
uniform vec2 ground = vec2(1.0);  // glow 한 장이 덮는 크기(m)
uniform int layers = 1;         // glow의 장수
uniform float level = 1.0;      // 불빛이 없는 자리의 밝기 (햇빛의 세기). 등불 아래는 이것과 상관없이 밝다
uniform float night = 0.0;      // 등불이 눈에 띄는 정도 (raid_sky.gd)
uniform vec3 lamp : source_color = vec3(1.0);
uniform sampler2D rays : filter_linear, repeat_disable;  // 등불 지도: 위 2/3은 색(제곱근), 아래는 동·서·남·북에서 오는 비율
uniform sampler2D rays_low : filter_linear, repeat_disable;
uniform int here = -99;         // 지도가 그린 층 (glow의 몇째 장)
uniform int here_low = -99;
uniform sampler2D roofs : filter_nearest, repeat_disable;  // 칸마다 그 위의 건물: 아래 4비트는 외벽이 덮는 층수(0 = 야외), 위 4비트는 바닥판의 수
uniform float fog_y = 0.0;      // 안개 판의 높이. 그 아래는 판이 덮으니 두 번 어둡게 하지 않는다

const float STORY = 2.4;       // Grid.STORY
const float POWER = 3.4;       // 등의 세기 (지도는 겹쳐도 넘치지 않게 절반으로 담겨 있다)
const float OFF = 0.2;         // 벽면의 밝기를 재는 자리: 면에서 이만큼(m) 앞
const float LEFT = 0.12;       // 깎인 자리에 남기는 점의 비율
const float WALL_SUN = 0.72;  // 해를 정면으로 받는 벽이 하얗게 날아가지 않게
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

// 자리 q의 등불이 동·서·남·북에서 오는 비율
vec4 ways(bool own, vec2 q) {
	vec2 uv = clamp(q, vec2(0.1), ground - 0.1) / ground;
	uv = vec2(uv.x * 0.5, (2.0 + uv.y) / 3.0);
	return own ? textureLod(rays, uv, 0.0) : textureLod(rays_low, uv, 0.0);
}

// 자리 q에 닿는 등불. 벽면은 오는 방향까지 따진다: 등진 면은 어둡다
vec3 beam(bool own, vec2 q, bool upright) {
	vec2 uv = clamp(q, vec2(0.1), ground - 0.1) / ground;
	vec2 color_at = vec2(uv.x, uv.y * 2.0 / 3.0);
	vec3 c = own ? textureLod(rays, color_at, 0.0).rgb : textureLod(rays_low, color_at, 0.0).rgb;
	c *= c * POWER;
	if (upright) {
		vec4 way = ways(own, q);
		vec4 n = vec4(face.x, -face.x, face.z, -face.z);
		c *= 1.1 * dot(max(n, 0.0), way) + 0.85 * max(0.0, 1.0 - dot(max(-n, 0.0), way));  // 등이 달린 벽처럼 빛이 스치는 면도 조금 밝다
	}
	return c;
}

// 재질의 무늬를 밝기로. p: 면 위의 자리, wide: 면의 크기 (둘 다 x는 블록의 긴 쪽), along: 월드에서 면을 따라 잰 자리
float pattern(vec3 kind, vec2 p, vec2 wide, bool top, float along) {
	float shade = 1.0;
	if (kind.x < 1.5) {  // 석고: 속이 빈 두 겹의 판. 1m마다 이음매
		shade = top ? (abs(p.y / wide.y - 0.5) < 0.22 ? 0.5 : 1.0) : abs(fract(along + 0.5) - 0.5) < 0.03 ? 0.7 : 1.0;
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

// 바닥재 텍스처 (textures/floors.png, tools/floor_textures.py). 장의 번호 = look.x - 6
uniform sampler2DArray floors : source_color, filter_linear_mipmap, repeat_enable;
const float SPAN[12] = {3.0, 4.0, 4.0, 4.0, 4.0, 4.8, 3.2, 4.0, 4.0, 2.0, 2.0, 2.0};  // 한 장이 덮는 크기 (m)
const int TURN[12] = {2, 1, 0, 1, 2, 2, 2, 0, 2, 0, 0, 2};  // 같은 장이 나란히 보이지 않게: 1 줄마다 밀기 (세로 이음매), 2 장마다 돌리기 (둘레가 이음매)
const float WEAR[12] = {0.3, 0.25, 0.1, 0.35, 0.2, 0.12, 0.2, 0.08, 0.22, 0.2, 0.2, 0.25};  // 때와 닳음의 세기
uniform sampler2DArray bumps : filter_linear_mipmap, repeat_enable;  // 바닥재의 요철과 광택 (textures/floors_n.png, tools/floor_normals.py): 빨강·초록 = 기운 방향, 파랑 = 거칠기
uniform float depth = 0.3;                    // 요철의 세기. 0이면 요철도 광택도 없다 (저사양 모드)
uniform vec4 bulbs[12];                       // 바닥에 비치는 벽등: xyz = 자리, w = 세기
uniform vec2 bulb_faces[12];                  // 등이 보는 쪽. 길이 = 등 길이의 절반 (m)
uniform int bulb_count = 0;
uniform sampler2D stains : filter_linear_mipmap, repeat_disable;  // 기름 얼룩 도장 2×2개. 밝을수록 짙다
const float STAMP = 3.6;                      // 도장 한 칸의 크기 (m)
const vec3 OIL = vec3(0.1, 0.095, 0.085);     // 마른 기름
const vec3 LINE = vec3(0.66, 0.5, 0.13);      // 안전선
const vec3 SKIRT = vec3(0.36, 0.41, 0.285);   // 의무실 벽가의 녹색 띠

// 크기 1의 부드러운 얼룩
float blot(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(noise(i), noise(i + vec2(1, 0)), f.x), mix(noise(i + vec2(0, 1)), noise(i + vec2(1, 1)), f.x), f.y);
}

// 기름의 짙기 0~1. 칸마다 도장 넷 가운데 하나를 방향, 크기, 자리, 짙기를 바꿔 찍거나 비워 둔다: 같은 얼룩이 나란히 보이지 않는다
float oil(vec2 p) {
	vec2 q = p / STAMP;
	vec2 cell = floor(q);
	float dice = noise(cell + 0.37);
	float much = noise(cell + 5.1);
	if (much > 0.5) {
		return 0.0;
	}
	float wide = mix(0.4, 1.0, noise(cell + 9.7));
	vec2 dx = dFdx(q) * 0.5 / wide;
	vec2 dy = dFdy(q) * 0.5 / wide;
	q = fract(q) - 0.5 - (fract(dice * vec2(1024.0, 2048.0)) - 0.5) * (1.0 - wide);
	q = clamp(q / wide + 0.5, 0.0, 1.0);  // 도장의 가장자리는 비어 있다
	q = fract(dice * 16.0) > 0.5 ? q.yx : q;
	q = mix(q, 1.0 - q, step(0.5, fract(dice * vec2(32.0, 64.0))));
	return textureGrad(stains, (q + floor(fract(dice * vec2(128.0, 256.0)) * 2.0)) * 0.5, dx, dy).r * (0.5 + much);
}

// 바닥에 비친 등의 밝기 0~1. r = 카메라에서 온 눈길이 튀어 나가는 쪽
float glint(vec3 r, float rough) {
	float sum = 0.0;
	for (int i = 0; i < bulb_count; i++) {
		vec3 to = bulbs[i].xyz - world;
		float reach = length(bulb_faces[i]);
		vec2 front = bulb_faces[i] / reach;
		float near = 1.0 - dot(to.xz, to.xz) / 16.0;  // 4m에서 사라진다
		if (to.y < 0.0 || to.y > STORY || dot(to.xz, front) > 0.0 || near < 0.0) {  // 다른 층의 등, 벽 너머를 보는 등, 먼 등
			continue;
		}
		vec2 along = vec2(-front.y, front.x);
		to.xz += along * clamp(dot(r.xz * to.y / max(r.y, 0.1) - to.xz, along), -reach, reach);  // 긴 등은 길게 비친다
		float d = length(to);
		float wide = rough * rough + 0.1 / d;  // 거칠수록, 등이 굵을수록 번진다
		float n = 2.0 / (wide * wide);
		float c = max(dot(r, to / d), 0.0);
		sum += bulbs[i].w * near * near * (pow(c, n) + 0.45 * pow(c, max(n * 0.07, 5.0)));  // 또렷한 가운데와 넓게 번진 꼬리
	}
	return 1.0 - exp(-sum * 3.0);
}

// 바닥재의 색. tilt = 요철로 기운 면의 방향, rough = 거칠기. UV는 지도의 자리에서 바로 나온다: 방의 크기가 달라도 늘어나지 않고 옆방과 이어진다. p = 지도의 자리, s = 방의 모서리에서 잰 자리, e = 방의 크기 (m)
vec3 pave(int k, vec2 p, vec2 s, vec2 e, out vec3 tilt, out float rough) {
	vec2 uv = p / SPAN[k];
	vec2 dx = dFdx(uv);
	vec2 dy = dFdy(uv);
	vec2 cell = floor(uv);
	bool across_it = false;
	float way = 1.0;
	if (TURN[k] == 1) {
		uv.y += noise(vec2(cell.x, 3.0));
	} else if (TURN[k] == 2) {
		float dice = noise(cell + 0.5);
		across_it = fract(dice * 2.0) > 0.5;
		way = dice > 0.5 ? -1.0 : 1.0;
		uv = (across_it ? uv.yx : uv) * way;
	}
	vec3 c = textureGrad(floors, vec3(uv, float(k)), dx, dy).rgb;
	tilt = vec3(0.0, 1.0, 0.0);
	rough = 1.0;
	if (depth > 0.0) {
		vec3 m = textureGrad(bumps, vec3(uv, float(k)), dx, dy).rgb;
		vec2 t = (m.rg * 2.0 - 1.0) * way * depth;  // 장을 돌린 만큼 기운 방향도 돌린다
		tilt = normalize(vec3(across_it ? t.yx : t, 1.0).xzy);
		rough = m.b;
	}
	float dirt = blot(p / 2.3) * 0.65 + blot(p / 0.9 + 7.0) * 0.35;
	c *= 1.0 + WEAR[k] * (dirt - 0.5);
	if (k == 1 && noise(floor(p / vec2(2.0, 1.5)) + 3.0) > 0.88) {  // 덧바른 자리
		c *= 0.76;
	}
	float rim = min(min(s.x, e.x - s.x), min(s.y, e.y - s.y));
	float blur = max(fwidth(p.x), fwidth(p.y));
	if (k == 2) {  // 기름 얼룩, 벽에서 1.25m에 안전선
		float o = oil(p);
		c = mix(c, OIL, o * 0.75);
		rough = mix(rough, 0.12, o * step(0.001, depth));  // 기름은 더 번들거린다
		if (min(e.x, e.y) > 4.5) {
			c = mix(c, LINE * (0.85 + 0.3 * dirt), (1.0 - smoothstep(0.06 - blur * 0.5, 0.06 + blur * 0.5, abs(rim - 1.25))) * smoothstep(0.12, 0.3, blot(p / 0.1 + 2.0)));
		}
	} else if (k == 7) {
		c = mix(c, SKIRT, 1.0 - smoothstep(0.32 - blur * 0.5, 0.32 + blur * 0.5, rim));
	}
	return c;
}

float bayer2(vec2 p) {
	p = floor(p);
	return fract(p.x / 2.0 + p.y * p.y * 0.75);
}

void fragment() {
	float cut = max(fade, 1.0 - COLOR.a);
	vec3 dir = world - CAMERA_POSITION_WORLD;
	float away_m = length(dir);
	dir /= away_m;
	for (int i = 0; i < hole_count && world.y > hole_low + STUB && !IN_SHADOW_PASS; i++) {  // 깎인 벽도 해를 가린다
		vec3 to = holes[i].xyz - CAMERA_POSITION_WORLD;
		float along = dot(to, dir);
		vec2 off = world.xz - holes[i].xz;
		vec2 near = normalize(CAMERA_POSITION_WORLD.xz - holes[i].xz);
		// 대상보다 카메라 쪽에 선 벽이거나 머리 위의 지붕과 바닥판(발밑에서 2.41m부터). 뒤의 벽(2.4m까지)은 가리지 않으니 둔다
		bool front = dot(off, across) * dot(near, across) > 0.1 || world.y > holes[i].y + 1.405;
		if (front && away_m < along && world.y > holes[i].y - 1.0 + STUB) {
			cut = max(cut, (1.0 - LEFT) * (1.0 - smoothstep(holes[i].w * 0.65, holes[i].w, length(to - dir * along))));
		}
	}
	if (IN_SHADOW_PASS) {  // 창유리는 해를 가리지 않는다
		if (COLOR.a < 0.99) {
			discard;
		}
	} else if (bayer2(FRAGCOORD.xy * 0.5) * 0.25 + bayer2(FRAGCOORD.xy) + 0.03 < cut) {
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
	if (look.x > 4.5) {
		vec3 g = floor((world - face * 0.03) / 0.125);
		shade = noise(g.xz + g.y * 7.3) < look.y * 0.45 ? 0.5 : 1.0;
	}
	vec3 color = COLOR.rgb * shade;
	vec3 tilt = vec3(0.0, 1.0, 0.0);
	float rough = 1.0;
	bool bumpy = look.x > 5.5 && face.y > 0.5;
	if (bumpy) {
		color = pave(int(look.x - 5.5), world.xz, spot.xz, extent.xz, tilt, rough);
		bumpy = depth > 0.0;
	}
	if (bumpy) {
		NORMAL = (VIEW_MATRIX * vec4(tilt, 0.0)).xyz;
		ROUGHNESS = rough;
		color *= 1.0 + dot(tilt.xz, vec2(-0.8, -1.3));  // 해도 등도 닿지 않는 방에서도 요철이 보이게: 화면 왼쪽 위에서 오는 약한 빛
	}
	vec3 glowing = vec3(0.0);
	vec3 veil = away;  // 보이지 않는 자리에 섞는 색. 등이 비추는 자리에는 같은 밝기의 등의 색
	bool upright = abs(face.y) < 0.5;
	vec2 q = world.xz + face.xz * OFF;
	int house = q == clamp(q, vec2(0.0), ground - 0.01) ? int(texelFetch(roofs, ivec2(q), 0).r * 255.0 + 0.5) : 0;
	bool outside = world.y > float(house & 15) * STORY - 0.05 && world.y > -0.1;
	float rise = outside ? world.y : mod(world.y + 0.01, STORY);  // 바깥벽은 땅에서, 방 안은 그 층 바닥에서 잰 높이
	if (night > 0.0) {
		float f = world.y < -0.1 ? floor((world.y + 0.05) / STORY) + float(layers) : outside ? 0.0 : clamp(floor((world.y - 0.005) / STORY), 0.0, float((house >> 4) - 1));
		if (!upright && extent.y > 0.3 && min(extent.x, extent.z) < 0.37) {  // 잘린 벽의 윗면은 빛을 받지 않는다: 방과 방이 또렷이 갈린다
			color *= mix(1.0, 0.3, night);
		} else if (int(f) == here || int(f) == here_low) {
			vec3 l = outside && house > 0 ? vec3(0.0) : beam(int(f) == here, q, upright);  // 지붕 위에는 등이 없다
			if (outside) {  // 가로등보다 높은 자리는 차츰 어둡다
				l *= 1.0 - smoothstep(4.5, 9.5, world.y);
			}
			if (look.x > 5.5) {  // 등 바로 밑의 바닥재가 화면의 가장 밝은 값에서 잘리지 않게: 잘린 색에 안개 판이 덮이면 분홍빛 회색으로 죽는다
				float most = max(max(l.r, l.g), l.b);
				l *= most > 0.6 ? (1.05 - 0.45 * exp((0.6 - most) / 0.45)) / most : 1.0;
			}
			float gloss = 0.0;
			if (bumpy) {
				vec4 way = ways(int(f) == here, q);
				vec3 to = normalize(vec3(way.x - way.y, 0.7, way.z - way.w));
				l *= max(dot(tilt, to), 0.0) / to.y;
				if (rough < 0.7) {
					gloss = glint(reflect(dir, tilt), rough) * (1.0 - rough) * min(max(max(l.r, l.g), l.b) * 4.0, 1.0);  // 불빛이 닿지 않는 자리에는 등도 비치지 않는다
				}
			}
			if (upright) {  // 등의 높이에서 아래로 갈수록 어둡다
				l *= mix(0.5, 1.2, smoothstep(0.0, outside ? 3.0 : 1.9, rise));
			}
			glowing = color * l * night;
			vec3 hue = l / max(max(l.r, l.g), max(l.b, 0.001));
			if (gloss > 0.0) {
				float seen = darkness > 0.0 ? textureLod(mask, (world.xz - corner) / size, 0.0).r : 1.0;
				glowing = mix(glowing, max(glowing, mix(hue, vec3(1.0), 0.4 * seen)), gloss * night);  // 등의 색을 띤 흰빛으로. 시야 밖에서는 등의 색만: 흰빛에 안개 판이 덮이면 잿빛으로 죽는다
			}
			float bright = smoothstep(0.0, 1.0, dot(l, vec3(1.0))) * night;
			veil = mix(away, hue * dot(away, vec3(0.7, 1.4, 0.25)), bright);
			color = mix(color, color * vec3(1.45, 1.22, 0.75) * hue, bright);  // 등불 아래에서는 군청을 걷고 등의 색을 입힌다: 섞이면 누런빛은 분홍, 청록은 파랑으로 보인다
		} else {
			float more = max(0.0, textureLod(glow, vec3((world.xz + face.xz * 0.5) / ground, f), 0.0).r - level);  // 벽면은 그 앞의 바닥만큼 밝다
			color *= (1.0 + more / level) * mix(vec3(1.0), lamp, more / (1.0 - level));
		}
	}
	if (upright) {
		color *= mix(0.72, 1.0, smoothstep(0.0, 1.5, rise));  // 벽과 물건의 발치는 어둡다
	}
	if (upright || min(extent.x, extent.z) < 0.37 || look.x > 4.5) {
		color *= mix(WALL_SUN, 1.0, min(night * 2.0, 1.0));
	}
	float sight = pow(1.0 - darkness * (1.0 - lit * (1.0 - dim)), 1.6);  // 안개 판은 화면의 색에 섞으니 그만큼 맞춘다
	if (look.x > 3.5 && look.x < 4.5) {
		glowing = COLOR.rgb * look.y;
		color = mix(vec3(0.5), color, 0.25) * 0.55 * (1.0 - look.y);  // 꺼진 등의 유리는 잿빛
	}
	EMISSION = glowing * sight + veil * (1.0 - sight);
	ALBEDO = color * sight;
}
