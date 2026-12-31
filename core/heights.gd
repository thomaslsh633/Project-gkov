## 층이 다른 두 자리 사이: 창, 창턱, 담, 바닥판, 낮은 건물을 높이로 따진다. 나와 적의 시야, 총알, 적이 숨을 자리가 모두 이것을 쓴다. sim = RaidSim.
## 선은 평면 위치(층을 뺀 자리)와 땅에서 잰 높이로 나아가며, 높이마다 그 층의 하늘 지도(sim.sky, Drone.open_sky)에 부딪힌다. 지하는 지상과 이어지지 않는다
## shortcut: 계단 한가운데 선 사람도 그 층의 바닥에 선 것으로 친다. 계단실에 창을 내면 MapGen.height로 바꾼다
extends RefCounted

const Grid = preload("res://core/grid.gd")
const Senses = preload("res://core/senses.gd")
const Interact = preload("res://core/interact.gd")

const CHEST := 1.2       # 바닥에서 총구까지. 겨누는 가슴의 높이도 같다
const BODY := 1.9        # 발에서 머리 꼭대기까지: 높이가 있는 총알이 이 안을 지나야 맞는다
const EYE := 1.6         # 바닥에서 눈까지
const TOP := 2.0         # 야외의 담과 창의 윗선. 1층의 지도는 여기까지고 그 위로는 넘어간다
const REST := 0.3        # 창턱에 총을 걸쳐 이만큼 낮게도 넘긴다: 창턱 너머로 보이는 사람은 모두 맞힐 수 있게
const BELOW := 0.5       # 평면으로 이보다 가까우면 바로 위아래다


## 두 자리가 층이 다르거나 위층의 다른 건물이라 높이로 따져야 하는지
static func split(sim, a: Vector2, b: Vector2) -> bool:
	var f: int = sim.floor_of(a)
	return f != sim.floor_of(b) or (f > 0 and not is_same(house(sim, a), house(sim, b)))


## 그 자리를 덮는 건물 (야외면 빈 사전)
static func house(sim, at: Vector2) -> Dictionary:
	var p: Vector2 = sim.flat(at)
	for b in sim.layout.get("buildings", []):
		if Rect2(b.rect).has_point(p):
			return b
	return {}


## 그 자리의 바닥 높이 (층 높이까지만)
static func feet(sim, at: Vector2) -> float:
	return maxi(sim.floor_of(at), 0) * Grid.STORY


## a에 선 사람이 b에 선 사람을 겨눌 때 총의 기울기 (1m마다 오르는 높이)
static func slope(sim, a: Vector2, b: Vector2) -> float:
	return (feet(sim, b) - feet(sim, a)) / maxf(sim.toward(a, b).length(), BELOW)


## a와 b에 선 사람이 서로 보이는지: 벽과 연막까지. 누가 보든 같다
static func sight(sim, a: Vector2, b: Vector2) -> bool:
	return (_open(sim, a, b) and not _smoky(sim, a, b)) if split(sim, a, b) \
			else Grid.line_of_sight(sim.layout.walls, sim.layout.size, a, b) and not Senses.smoke_between(sim, a, b)


## a에서 쏜 총알이 막히지 않고 b에 닿는지. cover_from: 같은 층이면 여기서부터 낮은 엄폐물도 막는 것으로 친다 (Grid.ray). 층이 다르면 가려지지 않은 것으로 친다
static func clear(sim, a: Vector2, b: Vector2, cover_from := INF) -> bool:
	return _open(sim, a, b) if split(sim, a, b) else Grid.line_of_sight(sim.layout.walls, sim.layout.size, a, b, cover_from)


## a에서 b 쪽으로 쏜 총알이 벽에 막히기까지의 평면 거리 (안 막히면 b까지)
static func reach(sim, a: Vector2, b: Vector2) -> float:
	var to: Vector2 = sim.toward(a, b)
	if split(sim, a, b):
		return ray(sim, sim.flat(a), feet(sim, a) + CHEST, to.normalized(), slope(sim, a, b), to.length())
	return Grid.ray(sim.layout.walls, sim.layout.size, a, to.normalized(), to.length())


## a에 선 사람과 평면 자리 p, 높이 alt 사이가 트여 있는지
static func reaches(sim, a: Vector2, p: Vector2, alt: float) -> bool:
	var to: Vector2 = sim.toward(a, p)
	var d := to.length()
	return d < BELOW or ray(sim, sim.flat(a), feet(sim, a) + CHEST, to / d, (alt - feet(sim, a) - CHEST) / d, d) >= d - 0.01


## 층이 다른 두 자리: 늘 위에서 아래로 재어 누가 보든 같은 답이 나온다. 위층 사람은 창턱 너머로 상대의 발치까지 보여야 한다
static func _open(sim, a: Vector2, b: Vector2) -> bool:
	if sim.floor_of(a) < 0 or sim.floor_of(b) < 0 or sim.sky.is_empty():
		return false
	if sim.floor_of(a) < sim.floor_of(b):
		return _open(sim, b, a)
	var to: Vector2 = sim.toward(a, b)
	var d := to.length()
	if d < BELOW:
		return false
	var drop := feet(sim, a) - feet(sim, b)
	if drop > 0.0 and d < ledge(Rect2(house(sim, a).get("rect", Rect2i())), sim.flat(a), to / d, drop):
		return false
	return ray(sim, sim.flat(a), feet(sim, a) + CHEST, to / d, -drop / d, d) >= d - 0.01


## 건물 r의 at에 선 사람에게 dir 쪽의 drop만큼 낮은 바닥이 보이기 시작하는 거리: 눈과 창턱을 잇는 선이 그 바닥에 닿는 곳. 창에 바짝 붙을수록 가깝다
static func ledge(r: Rect2, at: Vector2, dir: Vector2, drop: float) -> float:
	return through(r, at, dir).y * (drop + EYE) / (EYE - Grid.SILL_HEIGHT)


## at에서 dir로 뻗은 선이 네모 r에 들어가고(x) 나오는(y) 거리. 스치지 않으면 x > y
static func through(r: Rect2, at: Vector2, dir: Vector2) -> Vector2:
	var d := dir + Vector2(1e-9, 1e-9)  # 축과 나란해도 0으로 나누지 않게
	var a := (r.position - at) / d
	var b := (r.end - at) / d
	return Vector2(maxf(minf(a.x, b.x), minf(a.y, b.y)), minf(maxf(a.x, b.x), maxf(a.y, b.y)))


static func _smoky(sim, a: Vector2, b: Vector2) -> bool:
	var from: Vector2 = sim.flat(a)
	var to: Vector2 = sim.toward(a, b)
	if to.length() <= float(sim.rules.vision.smoke_near):
		return false
	for s in sim.smokes:
		var near := Geometry2D.get_closest_point_to_segment(sim.flat(s.pos), from, from + to)
		var high := lerpf(feet(sim, a), feet(sim, b), near.distance_to(from) / to.length())
		if near.distance_to(sim.flat(s.pos)) < s.r and absf(high - feet(sim, s.pos)) < Grid.STORY and not sim.apart(s.pos, a):
			return true
	return false


## 평면 자리 from, 높이 alt에서 dir로 기울기 rise로 뻗은 선이 처음 막히는 평면 거리 (없으면 far): 벽, 담, 바닥판과 지붕, 창턱과 창 위의 벽, 땅.
## cover_from: 낮게 나는 총알은 여기서부터 낮은 것에 걸린다. 내려가면 몸 높이로 내려온 뒤의 엄폐물, 올라가면 창턱
static func ray(sim, from: Vector2, alt: float, dir: Vector2, rise: float, far: float, cover_from := INF) -> float:
	var size := Vector2i(sim.layout.size.x, sim.rows)
	if rise < 0.0:
		far = minf(far, alt / -rise)
	var legs := _legs(sim, from, alt, dir, rise, far)
	for leg in legs:
		var at: Vector2 = from + dir * leg.a
		var low := INF
		if rise == 0.0:
			low = cover_from - leg.a
		elif rise < 0.0 and leg.k == 0:
			low = maxf(cover_from, (alt - BODY) / -rise) - leg.a
		var go := Grid.ray(sim.layout.walls if leg.k == 0 else sim.sky[leg.k].walls, size, at, dir, leg.b - leg.a, low)
		if leg.k < sim.sky.size() - 1:  # 맨 위 지도는 트인 하늘이라 창이 없다
			var row := Vector2(0, leg.k * sim.rows)
			for w in Grid.windows(sim.layout.walls, sim.layout.size, at + row, at + row + dir * go):
				var t: float = (w[0].x - at.x) / dir.x if w[1].x != 0 else (w[0].y - row.y - at.y) / dir.y
				var high: float = alt + rise * (leg.a + t) - leg.k * Grid.STORY
				if high < Grid.SILL_HEIGHT - REST or high > TOP or (rise > 0.0 and leg.a + t >= cover_from):
					go = minf(go, maxf(0.0, t - Grid.HALF))
		if go < leg.b - leg.a - 0.001:
			return leg.a + go
	return legs[-1].b


## ray와 같은 선이 far까지 가며 지나간 창유리를 깬다
static func break_glass(sim, from: Vector2, alt: float, dir: Vector2, rise: float, far: float, mine: bool) -> void:
	for leg in _legs(sim, from, alt, dir, rise, far):
		if leg.k < sim.sky.size() - 1:
			var row := Vector2(0, leg.k * sim.rows)
			Interact.break_glass(sim, from + row + dir * leg.a, from + row + dir * leg.b, mine)


## 선이 지나는 높이 구간 {k: 몇 층의 지도, a·b: 시작과 끝의 평면 거리}. 건물 안에서 층의 경계를 넘으면 바닥판이나 지붕에 막혀 거기서 끝난다
static func _legs(sim, from: Vector2, alt: float, dir: Vector2, rise: float, far: float) -> Array:
	var top: int = sim.sky.size() - 1
	var k := 0 if alt < TOP else clampi(int(alt / Grid.STORY), 1, top)
	var out := []
	var t := 0.0
	while true:
		var edge := INF  # 이 층을 벗어나는 거리
		if rise > 0.0 and k < top:
			edge = maxf(t, (base(k + 1) - alt) / rise)
		elif rise < 0.0 and k > 0:
			edge = maxf(t, (base(k) - alt) / rise)
		out.append({"k": k, "a": t, "b": minf(edge, far)})
		if edge >= far:
			break
		t = edge
		var slab := maxi(k, k + signi(int(signf(rise))))  # 넘는 것은 이 층의 바닥판 (또는 그 아래 건물의 지붕)
		if sim.layout.get("buildings", []).any(func(b): return b.floors >= slab and Rect2(b.rect).has_point(from + dir * t)):
			break
		k += int(signf(rise))
	return out


## k층의 지도가 시작하는 높이 (k층짜리 건물을 넘는 높이이기도 하다)
static func base(k: int) -> float:
	return TOP if k == 1 else k * Grid.STORY


## 높이 alt에 있는 평면 자리 p의 지도 좌표: 건물 안이면 그 층, 아니면 땅
static func on_map(sim, p: Vector2, alt: float) -> Vector2:
	var k := int(alt / Grid.STORY)
	return p + Vector2(0, k * sim.rows if k < house(sim, p).get("floors", 0) else 0)


## 층(story)만 고르고 겨눌 적은 없을 때 총이 향할 평면 거리. 땅이면 push(스틱을 민 정도 0~1)만큼: 땅이 보이기 시작하는 곳부터 far까지. 위층이면 dir 쪽에서 그 층이 있는 첫 건물의 창가, 없으면 far
static func toward_story(sim, from: Vector2, dir: Vector2, story: int, far: float, push: float) -> float:
	return lerpf(minf(_ground_from(sim, from, dir), far), far, push) if story == 0 else minf(far, front(sim, from, dir, story) + 1.0)


## 위층의 from에서 dir 쪽 창밖으로 far까지 같은 층이 있는 건물이 없고 땅은 보이는지. 그러면 수평으로 쏜 총알은 허공으로 나간다
static func over_ground(sim, from: Vector2, dir: Vector2, far: float) -> bool:
	return _ground_from(sim, from, dir) < far and front(sim, from, dir, sim.floor_of(from)) > far and ray(sim, sim.flat(from), feet(sim, from) + CHEST, dir, 0.0, far) >= far - 0.01


## 위층의 from에서 dir 쪽의 땅이 보이기 시작하는 평면 거리
static func _ground_from(sim, from: Vector2, dir: Vector2) -> float:
	return ledge(Rect2(house(sim, from).get("rect", Rect2i())), sim.flat(from), dir, feet(sim, from))


## from에서 dir 쪽으로 story층이 있는 첫 건물까지의 평면 거리 (내가 있는 건물은 뺀다). 없으면 INF
static func front(sim, from: Vector2, dir: Vector2, story: int) -> float:
	var out := INF
	for b in sim.layout.get("buildings", []):
		var t := through(Rect2(b.rect), sim.flat(from), dir)
		if b.floors > story and t.x <= t.y and t.x > 0.0:
			out = minf(out, t.x)
	return out
