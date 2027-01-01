## 층이 다른 두 자리 사이: 창, 창턱, 담, 바닥판, 낮은 건물을 높이로 따진다. 나와 적의 시야, 총알, 적이 숨을 자리가 모두 이것을 쓴다. sim = RaidSim.
## 선은 평면 위치(층을 뺀 자리)와 땅에서 잰 높이로 나아가며, 높이마다 그 층의 하늘 지도(sim.sky, Drone.open_sky)에 부딪힌다. 지하는 지상과 이어지지 않는다
## 같은 건물의 위아래층은 계단실로만 이어진다: 그 안에서는 지도 대신 계단 판의 모양으로 따진다 (_climb). shortcut: 지하 입구의 계단은 아직 이어지지 않는다, 지하도 높이로 따지게 되면 함께 연다
extends RefCounted

const Grid = preload("res://core/grid.gd")
const Senses = preload("res://core/senses.gd")
const Interact = preload("res://core/interact.gd")
const MapGen = preload("res://core/map_gen.gd")

const CHEST := 1.2       # 바닥에서 총구까지. 겨누는 가슴의 높이도 같다
const BODY := 1.9        # 발에서 머리 꼭대기까지: 높이가 있는 총알이 이 안을 지나야 맞는다
const EYE := 1.6         # 바닥에서 눈까지
const TOP := 2.0         # 야외의 담과 창의 윗선. 1층의 지도는 여기까지고 그 위로는 넘어간다
const REST := 0.3        # 창턱에 총을 걸쳐 이만큼 낮게도 넘긴다: 창턱 너머로 보이는 사람은 모두 맞힐 수 있게
const BELOW := 0.5       # 평면으로 이보다 가까우면 바로 위아래다
const THICK := 0.2       # 계단 판의 두께
const STRIDE := 0.5      # 계단 너머로 보이는 곳을 찾는 간격
const GAP := 0.001       # 계단실의 경계에서 이만큼 비켜 잰다: 지도의 칸이 어느 쪽인지 헷갈리지 않게


## 두 자리가 층이 다르거나 위층의 다른 건물이거나 계단이라 높이로 따져야 하는지
static func split(sim, a: Vector2, b: Vector2) -> bool:
	var f: int = sim.floor_of(a)
	return f != sim.floor_of(b) or (f > 0 and not is_same(house(sim, a), house(sim, b))) \
			or ((on_stairs(sim, a) or on_stairs(sim, b)) and feet(sim, a) != feet(sim, b))


## a가 다른 건물의 위층이라 b를 창밖으로 내려다보는지. 같은 건물의 계단으로 내려다보는 것은 아니다
static func overlooks(sim, a: Vector2, b: Vector2) -> bool:
	return sim.floor_of(a) > sim.floor_of(b) and not is_same(house(sim, a), house(sim, b))


## 위아래층이 보이는 계단실 안인지
static func on_stairs(sim, at: Vector2) -> bool:
	return sim.floor_of(at) >= 0 and sim.wells.has(Grid.cell_of(sim.flat(at)))


## 그 자리를 덮는 건물 (야외면 빈 사전)
static func house(sim, at: Vector2) -> Dictionary:
	var c := Grid.cell_of(sim.flat(at))
	var k: int = sim.over[c.y * sim.layout.size.x + c.x] if c.x >= 0 and c.x < sim.layout.size.x else 0
	return sim.layout.buildings[k - 1] if k > 0 else {}


## 그 자리의 바닥 높이. 계단에서는 오르내린 만큼 다르다 (지하는 0)
static func feet(sim, at: Vector2) -> float:
	return MapGen.height(sim.layout, sim.floor_of(at), sim.flat(at)) if on_stairs(sim, at) else maxi(sim.floor_of(at), 0) * Grid.STORY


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
	if feet(sim, a) < feet(sim, b):
		return _open(sim, b, a)
	var to: Vector2 = sim.toward(a, b)
	var d := to.length()
	if d < BELOW:
		return false
	var drop := feet(sim, a) - feet(sim, b)
	var home := Rect2(house(sim, a).get("rect", Rect2i()))
	if drop > 0.0 and not home.has_point(sim.flat(b)) and d < ledge(home, sim.flat(a), to / d, drop):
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
	var at := 0.0
	for w in _wells(sim, from, alt, dir, rise, far):
		if w.a - GAP > at:
			var free := _fly(sim, from, alt, dir, rise, at, w.a - GAP, cover_from)
			if free < w.a - GAP * 2.0:
				return free
		at = _climb(w, from, alt, dir, rise, far)
		if at < w.b or at >= far:
			return at
		at += GAP
	return _fly(sim, from, alt, dir, rise, at, far, cover_from)


## 선이 지나는 계단실, 가까운 것부터 {rect, floors, a·b: 들어가고 나오는 평면 거리}
static func _wells(sim, from: Vector2, alt: float, dir: Vector2, rise: float, far: float) -> Array:
	var out := []
	for w in sim.stairs:
		var t := through(w.rect, from, dir)
		if t.x < t.y and t.y > 0.0 and t.x < far and alt + rise * maxf(t.x, 0.0) < w.floors * Grid.STORY:
			out.append({"rect": w.rect, "floors": w.floors, "a": t.x, "b": t.y})
	if out.size() > 1:
		out.sort_custom(func(p, q): return p.a < q.a)
	return out


## 계단실 안의 그 자리에서 층마다 반복되는 계단 판의 높이 (층 단위). 서쪽은 층에서 반 층을 오르고, 동쪽은 거기서 다음 층까지 오른다 (MapGen.height와 같은 모양)
static func _tread(r: Rect2, p: Vector2) -> float:
	var half := 0.5 * clampf((p.y - r.position.y - MapGen.LANDING) / (MapGen.WELL.y - MapGen.LANDING), 0.0, 1.0)
	return 0.5 + half if p.x >= r.get_center().x else 0.5 - half


## 계단실 w를 지나는 선이 막히는 평면 거리: 계단 판, 지붕, 남쪽을 뺀 세 벽. 막히지 않으면 남쪽으로 나가는 거리(w.b)나 far
## 난간은 봉이라 총알도 시야도 막지 않는다
static func _climb(w: Dictionary, from: Vector2, alt: float, dir: Vector2, rise: float, far: float) -> float:
	var r: Rect2 = w.rect
	var start := maxf(w.a, 0.0)
	if w.a > 0.0 and (from + dir * w.a).y < r.end.y - GAP:
		return maxf(0.0, w.a - Grid.HALF)
	var cuts := [start, minf(w.b, far)]  # 계단 판의 모양이 바뀌는 곳에서 끊는다: 서쪽과 동쪽 사이, 층계참의 끝
	for t in [(r.get_center().x - from.x) / dir.x if dir.x != 0.0 else -1.0, (r.position.y + MapGen.LANDING - from.y) / dir.y if dir.y != 0.0 else -1.0]:
		if t > start and t < cuts[-1]:
			cuts.insert(1 if cuts.size() == 2 or t < cuts[1] else 2, t)
	for i in cuts.size() - 1:
		var a: float = cuts[i]
		var b: float = cuts[i + 1]
		var inset := minf(GAP, (b - a) / 2.0)  # 어느 쪽 판인지 헷갈리지 않게
		var s0 := _tread(r, from + dir * (a + inset))
		var s1 := _tread(r, from + dir * (b - inset))
		var g0 := (alt + rise * a) / Grid.STORY - s0
		var g1 := (alt + rise * b) / Grid.STORY - s1
		var k := mini(floori(g0 + GAP), w.floors - 2)  # 몇 번째 판 위인지
		if k < 0:
			return a
		for lim in [[g0 - k, g1 - k], [k + 1 - THICK / Grid.STORY - g0, k + 1 - THICK / Grid.STORY - g1] if k < w.floors - 2 else [w.floors - s0 - g0, w.floors - s1 - g1]]:
			if lim[1] < 0.0:  # 이 사이에서 판이나 천장에 닿는다
				b = minf(b, lerpf(a, b, maxf(lim[0], 0.0) / (maxf(lim[0], 0.0) - lim[1])))
		if b < cuts[i + 1]:
			return b
	if w.b < far and (from + dir * w.b).y < r.end.y - GAP:
		return maxf(0.0, w.b - Grid.HALF)
	return cuts[-1]


## ray의 a부터 b까지: 계단실 밖이라 층마다의 지도에 부딪힌다
static func _fly(sim, from: Vector2, alt: float, dir: Vector2, rise: float, a: float, b: float, cover_from: float) -> float:
	return a + _cross(sim, from + dir * a, alt + rise * a, dir, rise, b - a, cover_from - a)


static func _cross(sim, from: Vector2, alt: float, dir: Vector2, rise: float, far: float, cover_from: float) -> float:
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
		elif rise > 0.0 and leg.k > 0:  # 옥상의 난간도 창턱처럼 올려 쏜 총알을 받는다
			low = cover_from - leg.a
		var go := Grid.ray(sim.layout.walls if leg.k == 0 else sim.sky[leg.k].low, size, at, dir, leg.b - leg.a, low)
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
		if sim.layout.get("buildings", []).any(func(b): return MapGen.slab(b, slab) and Rect2(b.rect).has_point(from + dir * t)):
			break
		k += int(signf(rise))
	return out


## k층의 지도가 시작하는 높이 (k층짜리 건물을 넘는 높이이기도 하다)
static func base(k: int) -> float:
	return TOP if k == 1 else k * Grid.STORY


## 높이 alt에 있는 평면 자리 p의 지도 좌표: 건물 안이면 그 층, 아니면 땅
static func on_map(sim, p: Vector2, alt: float) -> Vector2:
	var k := int(alt / Grid.STORY)
	var w: Dictionary = sim.wells.get(Grid.cell_of(p), {})
	if not w.is_empty() and k < w.floors:  # 계단실: 바로 아래에 있는 계단 판의 층
		k = clampi(floori(alt / Grid.STORY - _tread(w.rect, p) + 0.02), 0, w.floors - 2)
		return p + Vector2(0, (k + int(p.x >= w.rect.get_center().x)) * sim.rows)
	return p + Vector2(0, k * sim.rows if k < house(sim, p).get("floors", 0) else 0)


## 겨눌 적이 없을 때 총이 향할 곳 {story: 겨누는 층, far: 평면 거리, rise: 거기까지 오르는 높이, inside: 내가 있는 건물 안인지}. pick: 직접 고른 층 (-1 자동)
## 자동이면 내 층(계단이면 계단을 따라)이고, 위층의 창밖에 땅만 있으면 땅, 계단실에서 내 층이 바로 막히면 그 너머로 보이는 위아래층이다
static func aim_at(sim, from: Vector2, dir: Vector2, pick: int, far: float, push: float) -> Dictionary:
	var mine := maxi(sim.floor_of(from), 0)
	if not sim.wells.is_empty() and sim.floor_of(from) >= 0:
		var go := Grid.ray(sim.layout.walls, sim.layout.size, from, dir, far)
		var end := from + dir * maxf(go - 0.2, 0.0)
		if on_stairs(sim, from) or on_stairs(sim, end):
			var w: Dictionary = sim.wells.get(Grid.cell_of(sim.flat(end)), {})
			var over: bool = mine == w.get("floors", 0) - 1 and end.x < w.rect.get_center().x  # 맨 위층의 뚫린 곳 너머
			for by in [-1, 1]:
				var seen := _through_stairs(sim, from, dir, by, far) if pick < 0 or pick == mine + by else Vector2(1, 0)
				if seen.x <= seen.y and (pick >= 0 or over or seen.y > go + 0.5):
					var d := lerpf(seen.x, seen.y, push)
					return {"story": mine + by, "far": d, "rise": feet(sim, from + dir * d + Vector2(0, by * sim.rows)) - feet(sim, from), "inside": true}
			if pick < 0 or pick == mine:
				return {"story": mine, "far": go, "rise": feet(sim, end) - feet(sim, from), "inside": true}
	var story := pick if pick >= 0 else 0 if mine > 0 and over_ground(sim, from, dir, far) else mine
	if story != mine:
		far = toward_story(sim, from, dir, story, far, push)
	return {"story": story, "far": far, "rise": story * Grid.STORY - feet(sim, from), "inside": story == mine}


## from에서 dir 쪽으로 계단실을 지나 바로 위아래(by = ±1)층에 선 사람이 보이는 평면 거리의 처음(x)과 끝(y). 안 보이면 x > y
static func _through_stairs(sim, from: Vector2, dir: Vector2, by: int, far: float) -> Vector2:
	var out := Vector2(INF, 0.0)
	var b := house(sim, from)
	var row: int = (sim.floor_of(from) + by) * sim.rows
	if row < 0 or row >= b.get("floors", 0) * sim.rows:
		return out
	var d := STRIDE
	var last := minf(far, through(Rect2(b.rect), sim.flat(from), dir).y)
	while d < last:
		var p: Vector2 = sim.flat(from) + dir * d
		var c := Grid.cell_of(p)
		var w: Dictionary = sim.wells.get(c, {})  # 계단실 안에서는 서쪽의 아래층과 동쪽의 위층이 마주 본다
		if (w.is_empty() or (p.x >= w.rect.get_center().x) == (by > 0)) and not Grid.is_wall(sim.layout.walls, sim.layout.size, c + Vector2i(0, row)) and _open(sim, from, p + Vector2(0, row)):
			out = Vector2(minf(out.x, d), d)
		d += STRIDE
	return out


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
