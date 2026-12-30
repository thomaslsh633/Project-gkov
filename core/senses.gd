## 내가 보고 듣는 것: 시야(시야각·거리·벽·연막·어둠), 풀숲에 숨기, 보이지 않는 적의 소리. sim = RaidSim.
## 적이 보고 듣는 것은 enemy_ai.gd의 sees·hear. 수치는 rules.json의 vision·noise와 conditions.json에 있다.
extends RefCounted

const Grid = preload("res://core/grid.gd")
const Lift = preload("res://core/lift.gd")
const Gunplay = preload("res://core/gunplay.gd")
const Drone = preload("res://core/drone.gd")

const BESIDE := 0.0005   # 벽 끝의 양옆으로 쏘는 광선이 벌어지는 각도(라디안)
const EYE_HEIGHT := 1.6  # 바닥에서 눈까지 (m)
const NOISE_GAP := 0.4   # 한 적의 소리는 이만큼(초)에 하나만 알린다. 더 큰 소리는 바로 (연사가 파형으로 뒤덮이지 않게)


## 지금 화면이 보는 눈: 드론을 조종하는 동안은 드론, 아니면 나. walls·size: 광선을 쏠 지도, half: 시야각의 절반(라디안),
## near: 방향과 상관없이 보이는 거리, far: 시야 거리, corners: 그림자가 시작될 수 있는 점들, smokes: 시야를 가리는 연막.
## level: 위층 높이에서 보는 눈이면 그 층. 창밖의 땅과 옆 건물의 같은 층이 함께 보인다 (pos는 평면 위치).
## house: 위층의 내가 있는 건물의 자리. 창밖의 땅은 창턱 너머로만 보인다 (_ground_from)
## shortcut: 땅 위의 담은 가리지 않는다. 높이 사격을 넣을 때 함께 잰다 (docs/height-plan.md)
static func eye(sim) -> Dictionary:
	if Drone.piloting(sim):
		return Drone.eye(sim)
	var out := {"walls": sim.layout.walls, "size": sim.layout.size, "pos": sim.player.pos, "facing": sim.player.facing, "half": _vision_half(sim),
		"near": float(sim.rules.vision.near_radius), "far": vision_range(sim), "corners": sim.corners[floori(sim.player.pos.y / sim.rows)], "smokes": sim.smokes}
	var story: int = sim.floor_of(sim.player.pos)
	if story <= 0:
		return out
	for b in sim.layout.get("buildings", []):
		if b.rect.has_point(Grid.cell_of(sim.flat(sim.player.pos))):
			out.house = Rect2(b.rect)
	return Drone.aloft(sim, story, out)


## 위층의 눈 e에게 dir 쪽 땅이 보이기 시작하는 거리: 눈과 창턱을 잇는 선이 땅에 닿는 곳. 창에 바짝 붙을수록 가까운 땅까지 보이고, 물러나면 먼 땅도 안 보인다
static func _ground_from(e: Dictionary, dir: Vector2) -> float:
	return _through(e.house, e.pos, dir).y * (e.level * Grid.STORY + EYE_HEIGHT) / (EYE_HEIGHT - Grid.SILL_HEIGHT)


## at에서 dir로 뻗은 선이 네모 r에 들어가고(x) 나오는(y) 거리. 스치지 않으면 x > y
static func _through(r: Rect2, at: Vector2, dir: Vector2) -> Vector2:
	var d := dir + Vector2(1e-9, 1e-9)  # 축과 나란해도 0으로 나누지 않게
	var a := (r.position - at) / d
	var b := (r.end - at) / d
	return Vector2(maxf(minf(a.x, b.x), minf(a.y, b.y)), minf(maxf(a.x, b.x), maxf(a.y, b.y)))


## 위층에서 창턱에 가려 어두운 띠: 시야의 경계(vision_polygon의 pts)마다 [띠가 시작하는 점들(창), 끝나는 점들]. 띠가 없는 방향은 둘 다 경계의 점이다.
## 땅에서 보거나 드론으로 보면 빈 배열. 같은 층이 있는 옆 건물 안은 높이가 같아 가려지지 않는다
static func below_sill(sim, e: Dictionary, pts: PackedVector2Array) -> Array:
	if not e.has("house"):
		return []
	var others: Array = sim.layout.buildings.filter(func(b): return b.floors > e.level and Rect2(b.rect) != e.house).map(func(b): return Rect2(b.rect))
	var from := pts.duplicate()
	var to := pts.duplicate()
	for i in pts.size():
		var far: float = pts[i].distance_to(e.pos)
		var dir: Vector2 = e.pos.direction_to(pts[i])
		var out := _through(e.house, e.pos, dir).y
		if far <= out:
			continue
		var end := minf(far, _ground_from(e, dir))
		for r in others:
			var t := _through(r, e.pos, dir)
			if t.x <= t.y and t.x > out:
				end = minf(end, t.x)
		from[i] = e.pos + dir * out
		to[i] = e.pos + dir * end
	return [from, to]


## 가까운 원(near) 안은 방향과 상관없이, 그 밖은 시야각·시야 거리 안만 보인다. 벽과 연막 뒤는 보이지 않는다.
static func can_see(sim, pos: Vector2) -> bool:
	var e := eye(sim)
	var below := false  # 위층에서 내려다보는 땅인지
	if e.has("level"):
		if not Drone.uncovered(sim, pos, e.level):
			return false
		below = e.has("house") and sim.floor_of(pos) != e.level
		pos = sim.flat(pos)
	var to: Vector2 = pos - e.pos
	var d: float = to.length()
	if d > e.far or (d > e.near and absf(e.facing.angle_to(to)) > e.half):
		return false
	return clear(sim, e, pos) and not (below and d < _ground_from(e, to / d))


## 눈 e(eye)와 그 자리 사이에 벽도 연막도 없는지
static func clear(sim, e: Dictionary, pos: Vector2) -> bool:
	return Grid.line_of_sight(e.walls, e.size, e.pos, pos) and not _smoky(sim, e.smokes, e.pos, pos)


## 시야 거리. 밤·안개에는 짧고, 어두울 때 손전등이 달린 총을 들면 다시 길어진다
static func vision_range(sim) -> float:
	return float(sim.rules.vision.range) * maxf(float(sim.cond.get("vision", 1.0)), Gunplay.handling(sim, "light", 0.0) if lit(sim) else 0.0)


## 어두운 곳에서 손전등을 켜고 있는지 (든 총에 달려 있으면 늘 켜진다)
static func lit(sim) -> bool:
	return sim.cond.get("dark", false) and Gunplay.handling(sim, "light", 0.0) > 0.0


## 풀숲 안에 가만히 있는지
static func hidden(sim) -> bool:
	return not sim.player.moving and Grid.at(sim.layout.walls, sim.layout.size, Grid.cell_of(sim.player.pos)) == Grid.GRASS


## 적이 나를 알아보는 거리 배율: 밤·안개에는 짧고(손전등 불빛은 그대로 들킨다), 풀숲에 숨으면 더 짧다
static func hide_mult(sim) -> float:
	return (1.0 if lit(sim) else float(sim.cond.get("enemy_vision", 1.0))) * (float(sim.rules.vision.grass_mult) if hidden(sim) else 1.0)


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
	for p in e.corners:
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
	var pts := PackedVector2Array()
	for a in angles:
		var d := Vector2.from_angle(a)
		var reach := far if absf(angle_difference(base, a)) <= half else near
		for s in e.smokes:
			var t := 0.0 if at.distance_to(s.pos) < s.r else Grid.ray_circle(at, d, s.pos, s.r)
			if t >= 0.0:
				reach = minf(reach, maxf(t, float(sim.rules.vision.smoke_near)))
		pts.append(at + d * Grid.ray(walls, size, at, d, reach))
	return pts


## 그림자가 시작될 수 있는 격자점: 벽이 끝나거나 꺾이거나 문과 만나는 곳. 층(격자의 rows줄)마다 한 묶음. 문이 여닫혀도 같아서 시작할 때 한 번만 찾는다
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
	return out


## 칸 c의 dir 쪽 경계에서 시야를 막는 것 (없으면 0)
static func _shade(walls: PackedByteArray, size: Vector2i, c: Vector2i, dir: Vector2i) -> int:
	var kind := Grid.side(walls, size, c, dir)
	if kind in [Grid.WALL, Grid.DOOR, Grid.STEP]:
		return kind
	return Grid.WALL if (Grid.at(walls, size, c) == Grid.WALL) != (Grid.at(walls, size, c + dir) == Grid.WALL) else 0
