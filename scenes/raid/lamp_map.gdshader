// 등불 지도의 한 조각: 자리마다 둘레의 등에서 오는 빛을 모은다. 벽 칸 그림(walls = Grid의 walls)을 따라 등까지 선을 그어 막히면 그늘이다.
// 등에는 크기가 있어 여러 점에서 재고, 그 비율만큼 그늘의 가장자리가 부드럽다. 조각마다 한 번만 그리니 화면 화소마다의 값은 한 번 읽는 것뿐이다 (raid_light.gd)
shader_type canvas_item;
render_mode unshaded, blend_disabled;

const int MAX = 40;             // RaidLight.MOST와 같다
const float HERE = 0.1;         // 재는 자리도 이만큼(m) 벌린다: 벽에 바짝 붙은 그늘의 가장자리도 계단지지 않게
const float DEEP = 0.2;         // 등의 크기가 제 벽 속으로 들어가지 않는 거리(m)

uniform sampler2D walls : filter_nearest, repeat_disable;
uniform int top = 0;            // 그리는 층의 첫 줄
uniform vec2 from = vec2(0.0);  // 이 조각이 덮는 자리 (m)
uniform vec2 span = vec2(1.0);
uniform bool ways = false;      // false: 색, true: 동·서·남·북에서 오는 비율 (벽면과 물건의 면이 읽는다)
uniform int count = 0;
uniform vec4 spots[40];         // 등의 자리, 닿는 거리, 크기의 절반
uniform vec4 tones[40];         // 등의 색, 1이면 faces 쪽으로만 비춘다
uniform vec4 faces[40];         // 등이 보는 쪽

bool shut(int kind) {           // Lighting.PASS와 같다: 벽, 석고 벽, 닫힌 문, 층계참
	return kind == 1 || kind == 3 || kind == 4 || kind == 5;
}

int cell(ivec2 c) {
	return int(texelFetch(walls, c + ivec2(0, top), 0).r * 255.0 + 0.5);
}

float open(vec2 a, vec2 b) {
	ivec2 c = ivec2(floor(a));
	vec2 d = b - a;
	ivec2 go = ivec2(d.x < 0.0 ? -1 : 1, d.y < 0.0 ? -1 : 1);
	vec2 jump = 1.0 / max(abs(d), vec2(0.00001));
	vec2 t = vec2(d.x < 0.0 ? fract(a.x) : 1.0 - fract(a.x), d.y < 0.0 ? fract(a.y) : 1.0 - fract(a.y)) * jump;
	for (int i = 0; i < 40; i++) {
		if (min(t.x, t.y) >= 1.0) {
			return 1.0;
		}
		int side;
		if (t.x < t.y) {
			side = cell(go.x > 0 ? c + ivec2(1, 0) : c) >> 5 & 7;
			c.x += go.x;
			t.x += jump.x;
		} else {
			side = cell(go.y > 0 ? c + ivec2(0, 1) : c) >> 2 & 7;
			c.y += go.y;
			t.y += jump.y;
		}
		if (shut(side)) {
			return 0.0;
		}
		int kind = cell(c);
		if ((kind & 3) == 1) {  // 선반(창턱 표시가 있는 벽 칸)은 뒤로는 막아도 제 윗면은 빛을 받는다
			return min(t.x, t.y) >= 1.0 && ((kind >> 5 & 7) == 7 || (kind >> 2 & 7) == 7) ? 1.0 : 0.0;
		}
	}
	return 1.0;
}

// 등의 u번째 점(-1 ~ 1)이 보이는지
float probe(int i, vec2 p, vec2 across, float u) {
	vec2 o = across * u * spots[i].w;
	o += faces[i].xy * max(0.0, -DEEP - dot(o, faces[i].xy));
	return open(spots[i].xy + o, p + across * u * HERE);
}

void fragment() {
	vec2 p = from + UV * span;
	vec3 sum = vec3(0.0);
	vec4 way = vec4(0.0);
	float all = 0.0;
	for (int i = 0; i < count; i++) {
		vec2 to = p - spots[i].xy;
		float far = max(length(to), 0.001);
		float d = far / spots[i].z;
		if (d >= 1.0) {
			continue;
		}
		vec2 dir = to / far;
		float edge = 1.0 - d * d * d * d;
		float k = edge * edge / (1.0 + d * d * 7.0) * mix(1.0, smoothstep(-0.1, 0.5, dot(dir, faces[i].xy)), tones[i].w);  // 등 아래에 고이고 길게 꼬리를 끈다
		if (k < 0.004) {
			continue;
		}
		vec2 across = vec2(-dir.y, dir.x);
		float seen = probe(i, p, across, -1.0) + probe(i, p, across, 0.0) + probe(i, p, across, 1.0);
		if (seen > 0.5 && seen < 2.5) {  // 그늘의 가장자리만 더 촘촘히
			for (int n = 0; n < 8; n++) {
				seen += probe(i, p, across, float(n) * 0.25 - 0.875);
			}
			seen /= 11.0;
		} else {
			seen /= 3.0;
		}
		vec3 c = tones[i].rgb * k * seen;
		float much = dot(c, vec3(0.3333));
		sum += c;
		all += much;
		way += much * vec4(max(-dir.x, 0.0), max(dir.x, 0.0), max(-dir.y, 0.0), max(dir.y, 0.0));
	}
	COLOR = ways ? way / max(all, 0.0001) : vec4(sqrt(sum * 0.5), 1.0);  // 어두운 쪽을 촘촘히 담는다: 읽는 쪽이 제곱한다
}
