## 내가 보고 듣는 것: 시야(시야각·거리·벽·연막·어둠), 풀숲에 숨기, 보이지 않는 적의 소리. sim = RaidSim.
## 적이 보고 듣는 것은 enemy_ai.gd의 sees·hear. 수치는 rules.json의 vision·noise와 conditions.json에 있다.
extends RefCounted

const Grid = preload("res://core/grid.gd")
const Lighting = preload("res://core/lighting.gd")
const Lift = preload("res://core/lift.gd")
const Gunplay = preload("res://core/gunplay.gd")
const Drone = preload("res://core/drone.gd")
const Heights = preload("res://core/heights.gd")
const MapGen = preload("res://core/map_gen.gd")

const BESIDE := 0.0005   # 벽 끝의 양옆으로 쏘는 광선이 벌어지는 각도(라디안)
const NOISE_GAP := 0.4   # 한 적의 소리는 이만큼(초)에 하나만 알린다. 더 큰 소리는 바로 (연사가 파형으로 뒤덮이지 않게)


## 지금 화면이 보는 눈: 드론을 조종하는 동안은 드론, 아니면 나. walls·size: 광선을 쏠 지도, half: 시야각의 절반(라디안),
## near: 방향과 상관없이 보이는 거리, far: 시야 거리, dark: 불빛이 없는 자리가 보이는 거리, full: 등불에 다 밝은 자리가 보이는 거리(흐리면 그만큼 준다. far를 넘지는 않는다), corners: 그림자가 시작될 수 있는 점들, smokes: 시야를 가리는 연막.
## level: 위층 높이에서 보는 눈이면 그 층. 창밖의 땅과 옆 건물의 같은 층이 함께 보인다 (pos는 평면 위치).
## house: 위층의 내가 있는 건물의 자리. 창밖의 땅은 창턱(below_sill)과 담(shadows) 너머로만 보인다
static func eye(sim) -> Dictionary:
	if Drone.piloting(sim):
		return Drone.eye(sim)
	var out := {"walls": sim.layout.walls, "size": sim.layout.size, "pos": sim.player.pos, "facing": sim.player.facing, "half": _vision_half(sim),
		"near": float(sim.rules.vision.near_radius), "far": vision_range(sim), "full": float(sim.rules.vision.range), "dark": _unlit(sim), "corners": sim.corners[floori(sim.player.pos.y / sim.rows)], "smokes": sim.smokes}
	var story: int = sim.floor_of(sim.player.pos)
	if story <= 0:
		return out
	var b := Heights.house(sim, sim.player.pos)
	if not b.is_empty():
		out.house = Rect2(b.rect)
	return Drone.aloft(sim, story, out)


## 위층에서 창턱에 가려 어두운 띠: 시야의 경계(vision_polygon의 pts)마다 [띠가 시작하는 점들(창), 끝나는 점들]. 띠가 없는 방향은 둘 다 경계의 점이다.
## 땅에서 보거나 드론으로 보면 빈 배열. 같은 층이 있는 옆 건물 안은 높이가 같아 가려지지 않는다
static func below_sill(sim, e: Dictionary, pts: PackedVector2Array) -> Array:
	if not e.has("house"):
		return []
	var others: Array = sim.layout.buildings.filter(func(b): return MapGen.tall(b) > e.level and Rect2(b.rect) != e.house).map(func(b): return Rect2(b.rect))
	var from := pts.duplicate()
	var to := pts.duplicate()
	for i in pts.size():
		var far: float = pts[i].distance_to(e.pos)
		var dir: Vector2 = e.pos.direction_to(pts[i])
		var out := Heights.through(e.house, e.pos, dir).y
		if far <= out:
			continue
		var end := minf(far, Heights.ledge(e.house, e.pos, dir, e.level * Grid.STORY))
		for r in others:
			var t := Heights.through(r, e.pos, dir)
			if t.x <= t.y and t.x > out:
				end = minf(end, t.x)
		from[i] = e.pos + dir * out
		to[i] = e.pos + dir * end
	return [from, to]


## 위층에서 담과 나보다 낮은 건물 뒤에 가려 어두운 땅 (다각형들). 거기 선 사람은 보이지도 맞지도 않는다 (Heights.ray와 같은 높이로 잰다).
## 같은 층이 있는 건물 너머의 땅도 가린다. 그 안은 높이가 같아 그대로 보인다
static func shadows(sim, e: Dictionary) -> Array:
	if not e.has("house"):
		return []
	var drop: float = e.level * Grid.STORY
	var houses: Array = sim.layout.buildings.filter(func(b): return Rect2(b.rect) != e.house)
	var tall: Array = houses.filter(func(b): return MapGen.tall(b) > e.level).map(func(b): return _corners_of(Rect2(b.rect)))
	var out := []
	for it in sim.sky[0].fences.map(func(r): return [r, 1]) + houses.map(func(b): return [Rect2(b.rect), MapGen.covered(b)]):
		var pts := _corners_of(it[0])
		if e.pos.distance_to(e.pos.clamp(it[0].position, it[0].end)) > e.far:
			continue
		var over := drop + Heights.CHEST - Heights.base(it[1])  # 총구의 선이 그 위를 넘는 높이
		var k := minf(drop / over if over > 0.0 else INF, 100.0)
		for p in Array(pts):
			pts.append(e.pos + (p - e.pos) * k)
		var left := [Geometry2D.convex_hull(pts)]
		for r in tall + ([_corners_of(it[0])] if it[1] <= e.level else []):  # 낮은 지붕 위와 높은 건물 안은 보인다
			var next := []
			for p in left:
				next.append_array(Geometry2D.clip_polygons(p, r).filter(func(q): return not Geometry2D.is_polygon_clockwise(q)))
			left = next
		out.append_array(left)
	return out


static func _corners_of(r: Rect2) -> PackedVector2Array:
	return PackedVector2Array([r.position, Vector2(r.end.x, r.position.y), r.end, Vector2(r.position.x, r.end.y)])


## 가까운 원(near) 안은 방향과 상관없이, 그 밖은 시야각·시야 거리 안만 보인다. 벽과 연막 뒤는 보이지 않는다.
## flare: 총구 불빛에 드러난 사람이나 빛나는 총알이라 어둠을 따지지 않는다. e: 여럿을 잴 때 한 번만 구한 eye(sim)
static func can_see(sim, pos: Vector2, flare := false, e := {}) -> bool:
	if e.is_empty():
		e = eye(sim)
	var to: Vector2 = sim.toward(e.pos, pos)
	if not _in_view(e, to) or not flare and to.length() > maxf(e.dark, e.full * Lighting.at(sim, pos)):
		return false
	if Drone.piloting(sim):
		return Drone.uncovered(sim, pos, e.level) and clear(sim, e, sim.flat(pos))
	return Heights.sight(sim, sim.player.pos, pos)


## 날아가는 총알이 보이는지. 높이로 나는 것은 그 높이까지의 선으로 잰다
static func can_see_bullet(sim, b: Dictionary) -> bool:
	if not b.lofty:
		return can_see(sim, b.pos, true)
	var e := eye(sim)
	if not _in_view(e, sim.toward(e.pos, b.pos)):
		return false
	return clear(sim, e, b.pos) if Drone.piloting(sim) else Heights.reaches(sim, sim.player.pos, b.pos, b.alt)


static func _in_view(e: Dictionary, to: Vector2) -> bool:
	return to.length() <= e.far and (to.length() <= e.near or absf(e.facing.angle_to(to)) <= e.half)


## 눈 e(eye)와 그 자리 사이에 벽도 연막도 없는지
static func clear(sim, e: Dictionary, pos: Vector2) -> bool:
	return Grid.line_of_sight(e.walls, e.size, e.pos, pos) and not _smoky(sim, e.smokes, e.pos, pos)


## 밝은 자리까지의 시야 거리. 땅 위에서는 안개와 비에 짧아진다
static func vision_range(sim) -> float:
	return maxf(_unlit(sim), float(sim.rules.vision.range) * Lighting.most(sim, sim.floor_of(sim.player.pos) < 0, "vision"))


## 불빛이 없는 자리까지의 시야 거리. 밤과 지하에는 짧고, 손전등이 달린 총을 들면 다시 길어진다
static func _unlit(sim) -> float:
	var under: bool = sim.floor_of(sim.player.pos) < 0
	var torch := minf(Gunplay.handling(sim, "light", 0.0), Lighting.clear(sim, under, "vision")) if lit(sim) else 0.0
	return maxf(float(sim.rules.vision.range) * maxf(Lighting.dark(sim, under, "vision"), torch), float(sim.rules.vision.near_radius))


## 그 자리에 선 사람이 내게 보이는 거리
static func reach(sim, pos: Vector2) -> float:
	return minf(vision_range(sim), maxf(_unlit(sim), float(sim.rules.vision.range) * Lighting.at(sim, pos)))


## 어두운 곳에서 손전등을 켜고 있는지 (든 총에 달려 있으면 밤과 지하에서 늘 켜진다)
static func lit(sim) -> bool:
	return (sim.cond.get("dark", false) or sim.floor_of(sim.player.pos) < 0 and not sim.glow.is_empty()) and Gunplay.handling(sim, "light", 0.0) > 0.0


## 내가 풀숲 안에 가만히 있는지
static func hidden(sim) -> bool:
	return in_grass(sim, sim.player)


## 나나 동료(who)가 풀숲 안에 가만히 있는지
static func in_grass(sim, who: Dictionary) -> bool:
	return not who.moving and Grid.at(sim.layout.walls, sim.layout.size, Grid.cell_of(who.pos)) == Grid.GRASS


## 적이 나를 알아보는 거리 배율: 어두운 자리와 안개에는 짧고(손전등 불빛은 그대로 들킨다), 풀숲에 숨으면 더 짧다
static func hide_mult(sim) -> float:
	return (1.0 if lit(sim) else Lighting.seen(sim, sim.player.pos, "enemy_vision")) * (float(sim.rules.vision.grass_mult) if hidden(sim) else 1.0)


## a와 b 사이를 연막이 가리는지
static func smoke_between(sim, a: Vector2, b: Vector2) -> bool:
	return _smoky(sim, sim.smokes, a, b)


static func _smoky(sim, smokes: Array, a: Vector2, b: Vector2) -> bool:
	return not smokes.is_empty() and a.distance_to(b) > float(sim.rules.vision.smoke_near) \
			and smokes.any(func(s): return Geometry2D.get_closest_point_to_segment(s.pos, a, b).distance_to(s.pos) < s.r)


## 적이 낸 소리가 나에게 들렸으면 사건으로 알린다. 보이는 적은 뺀다. 벽과 층은 소리를 막지 않고(땅은 막는다), 비가 오면 서로 덜 들린다. 움직이는 엘리베이터 안에서는 밖의 소리가 안 들린다
static func noise(sim, e: Dictionary, kind: String) -> void:
	var reach := float(sim.rules.noise[kind]) * float(sim.cond.get("enemy_hearing", 1.0))
	var d: float = sim.flat(e.pos).distance_to(sim.flat(sim.player.pos))
	if d <= reach and not e.seen and not sim.apart(e.pos, sim.player.pos) and Lift.riding(sim) < 0 and (e.noise_t <= 0.0 or reach > e.noise_r):
		e.noise_t = NOISE_GAP
		e.noise_r = reach
		sim.events.append({"type": "noise", "at": e.pos, "kind": kind, "volume": 1.0 - d / reach, "up": signi(sim.floor_of(e.pos) - sim.floor_of(sim.player.pos))})


## 시야각의 절반(라디안). 얼굴을 덮는 헬멧은 시야각을 좁힌다
static func _vision_half(sim) -> float:
	var helmet = sim.loadout.equipment.get("helmet")
	var mult := 1.0 if helmet == null else float(sim.db.items[helmet.id].armor.get("vision_mult", 1.0))
	return deg_to_rad(float(sim.rules.vision.deg) * mult) / 2.0


## 보이는 영역의 경계: 눈(eye)에서 한 바퀴 광선을 쏴 벽이나 시야 끝에 닿는 점들(각도 순).
## 그림자의 끝이 되는 방향(벽 끝, 연막 가장자리, 시야각 경계)은 양옆으로 하나씩 정확히 쏜다: 고른 간격으로만 쏘면 움직일 때 그림자 끝이 한 칸씩 튄다.
## 나머지는 둥근 시야 끝을 그리는 것이라 월드 기준 고정 각도로 성기게 쏜다.
static func vision_polygon(sim, rays := 72) -> PackedVector2Array:
	var e := eye(sim)
	var walls: PackedByteArray = e.walls  # 매 프레임 수백 번 쓰니 한 번만 꺼낸다
	var size: Vector2i = e.size
	var at: Vector2 = e.pos
	var near: float = e.near
	var far: float = e.far
	var half: float = e.half
	var base: float = e.facing.angle()
	var angles := []
	for i in rays:
		angles.append(-PI + TAU * i / rays)
	var ends := [base - half, base + half]
	var line: PackedVector2Array = e.corners
	for p in line.slice(line.bsearch(Vector2(at.x - far, -INF)), line.bsearch(Vector2(at.x + far, INF))):
		var to: Vector2 = p - at
		var d := to.length_squared()
		if d < far * far and (d < near * near or absf(angle_difference(base, to.angle())) <= half):
			ends.append(to.angle())
	for s in e.smokes:
		var to: Vector2 = s.pos - at
		if to.length() > s.r:
			ends.append_array([to.angle() - asin(s.r / to.length()), to.angle() + asin(s.r / to.length())])
	for a in ends:
		angles.append_array([wrapf(a - BESIDE, -PI, PI), wrapf(a + BESIDE, -PI, PI)])
	angles.sort()
	var home: Dictionary = {} if Drone.piloting(sim) else Heights.house(sim, at)  # shortcut: 내가 있는 건물의 계단실만 끝까지 밝힌다, 밖에서 들여다보는 계단실이 어색하면 둘레의 건물도 더한다
	var wells: Array = sim.stairs.filter(func(w): return Rect2(home.get("rect", Rect2i())).encloses(w.rect)).map(func(w): return Rect2(w.rect.position + at - sim.flat(at), w.rect.size))
	var pts := PackedVector2Array()
	for a in angles:
		var d := Vector2.from_angle(a)
		var reach := far if absf(angle_difference(base, a)) <= half else near
		for s in e.smokes:
			var t := 0.0 if at.distance_to(s.pos) < s.r else Grid.ray_circle(at, d, s.pos, s.r)
			if t >= 0.0:
				reach = minf(reach, maxf(t, float(sim.rules.vision.smoke_near)))
		var go := Grid.ray(walls, size, at, d, reach)
		for w in wells:  # 계단실 안은 난간과 층계참 너머까지 트여 있다
			var t := Heights.through(w, at, d)
			if t.x <= t.y and go > t.x + 0.05 and go < t.y:
				go = minf(reach, t.y - Grid.HALF)
		pts.append(at + d * go)
	return pts


## 그림자가 시작될 수 있는 격자점: 벽이 끝나거나 꺾이거나 문과 만나는 곳. 층(격자의 rows줄)마다 한 묶음(x 순서). 문이 여닫혀도 같아서 시작할 때 한 번만 찾는다
static func corners(walls: PackedByteArray, size: Vector2i, rows: int) -> Array:
	var out := []
	for f in size.y / rows:
		out.append(PackedVector2Array())
	for i in walls.size():
		var c := Vector2i(i % size.x, i / size.x)
		if c.x > 0 and c.y > 0 and walls[i] in [Grid.OPEN, Grid.WALL] and walls[i] == walls[i - 1] and walls[i] == walls[i - size.x] and walls[i] == walls[i - size.x - 1]:
			continue  # 빈 땅이나 속이 찬 곳 한가운데 (대부분)
		var up := _shade(walls, size, c + Vector2i.UP, Vector2i.LEFT)
		var down := _shade(walls, size, c, Vector2i.LEFT)
		var left := _shade(walls, size, c + Vector2i.LEFT, Vector2i.UP)
		var right := _shade(walls, size, c, Vector2i.UP)
		var straight: bool = (up == down and left + right == 0 and up != Grid.DOOR) or (left == right and up + down == 0 and left != Grid.DOOR)
		if not straight:
			out[c.y / rows].append(Vector2(c))
	for line in out:
		line.sort()  # x 순서: 둘레의 것만 바로 찾는다
	return out


## 칸 c의 dir 쪽 경계에서 시야를 막는 것 (없으면 0)
static func _shade(walls: PackedByteArray, size: Vector2i, c: Vector2i, dir: Vector2i) -> int:
	var kind := Grid.side(walls, size, c, dir)
	if kind in [Grid.WALL, Grid.DOOR, Grid.STEP]:
		return kind
	if kind == Grid.THIN:
		return Grid.WALL
	return Grid.WALL if (Grid.at(walls, size, c) == Grid.WALL) != (Grid.at(walls, size, c + dir) == Grid.WALL) else 0
