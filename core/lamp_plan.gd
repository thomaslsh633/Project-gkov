## 등의 배치. 지도를 만든 뒤 한 번, 생성기가 남긴 구역(MapGen.zones)과 담·길의 선을 따라 규칙대로 놓는다. 하나씩 손으로 놓는 등은 없다.
##  벽등: 작은 방은 벽 한가운데에 하나. 큰 방과 복도는 벽마다 그 가운데를 기준으로 좌우 대칭, 같은 간격. 문이나 창에 걸리면 마주 보는 짝과 함께 옮기거나 뺀다. 천장에는 달지 않는다
##  경계등: 담의 곧은 마디마다 같은 간격으로. 기둥은 담 안쪽에 서고 등은 담을 넘어 바깥을 비춘다. 투광등: 관문 양쪽에 하나씩. 가로등: 길 양쪽에 번갈아
## 종류(kind)마다 밝히는 거리(rules.json의 light.r)와 빛의 색(RaidFx.GLOW)이 다르다
extends RefCounted

const Grid = preload("res://core/grid.gd")
const MapGen = preload("res://core/map_gen.gd")
const Lighting = preload("res://core/lighting.gd")

const LIT := 40            # 이만큼(0~255) 밝으면 다른 등이 없어도 되는 자리
const SMALL := 8           # 폭과 깊이가 이 이하인 방은 등 하나
const SHORT := 3           # 이보다 짧은 벽(복도의 끝)에는 달지 않는다
const NARROW := 4          # 폭이 이 이하인 세로 복도는 서쪽 벽에만
const WIDE := 7            # 폭과 깊이가 이 이상이면 큰 공간
const SHIFTS := [0.0, 0.5, -0.5, 1.0, -1.0, 1.5, -1.5, 2.0, -2.0]  # 문이나 창에 걸린 짝을 안팎으로 옮겨 보는 거리
const SPACE := 7.0         # 기둥끼리의 가장 가까운 거리
const GATE := 12.0         # 담 끝 사이가 이보다 좁으면 관문
const INSIDE := 1.3        # 담에서 안쪽으로 떨어진 거리
const OVER := 1.2          # 경계등이 담을 넘어 나간 거리
const ARM := 0.9           # 그 밖의 기둥에서 등까지


## [{kind, cell(지도 칸), twin(두 칸의 사이에 달렸으면 옆 칸, 아니면 cell), dir(붙은 벽 쪽. 기둥은 ZERO), face(기둥의 등이 보는 쪽), pos(총알에 깨지는 자리), foot(기둥이 선 자리. 벽등은 없음), head(빛이 나는 자리), r, row(격자의 몇째 층), layers(밝히는 층들), broken, cells, lit, turn}]
static func make(layout: Dictionary, rules: Dictionary, seed: int) -> Array:
	var rng := RandomNumberGenerator.new()  # 상자와 적의 자리가 등 때문에 바뀌지 않게 따로
	rng.seed = seed
	var out := []
	_fences(out, layout, rules, rng)
	_streets(out, layout, rules, rng)
	for z in MapGen.zones(layout):
		_zone(out, layout, z, rules, rng)
	return out


# ---------- 벽등 ----------

## 한 구역. 큰 곳은 북쪽 벽, 동서쪽 벽, 남쪽 벽의 차례로, 긴 벽부터, 그때까지 어두운 자리에만. 길이가 같은 벽은 함께 따져 서로 대칭이 된다
static func _zone(out: Array, layout: Dictionary, z: Dictionary, rules: Dictionary, rng: RandomNumberGenerator) -> void:
	var cells := {}
	for r in z.parts:
		for i in r.get_area():
			cells[r.position + Vector2i(i % r.size.x, i / r.size.x)] = true
	for r in z.cut:
		for i in r.get_area():
			cells.erase(r.position + Vector2i(i % r.size.x, i / r.size.x))
	var kind: String = z.kind
	if not kind in ["bunker", "tunnel"] and cells.keys().any(func(c): return range(WIDE * WIDE).all(func(i): return cells.has(c + Vector2i(i % WIDE, i / WIDE)))):
		kind = "bay"
	var put := func(s: Array, dir: Vector2i) -> void:
		var o := Vector2i(0, z.row * layout.rows)
		_add(out, layout, {"kind": "hall" if kind == "tunnel" else kind, "cell": s[0] + o, "twin": s[1] + o, "dir": dir, "face": Vector2.ZERO, "row": z.row, "layers": z.layers}, rules, rng)
	if z.parts.size() == 1 and maxi(z.parts[0].size.x, z.parts[0].size.y) <= SMALL:
		for dir in [Vector2i.UP, Vector2i.DOWN, Vector2i.LEFT, Vector2i.RIGHT]:
			for w in _runs(cells, dir):
				var s := _between(w, w.size / 2.0)
				if w.size >= SHORT and _holds(layout, z.row, s, dir):
					put.call(s, dir)
					return
	var bright := {}
	for dirs in [[Vector2i.UP], [Vector2i.LEFT, Vector2i.RIGHT], [Vector2i.DOWN]]:
		var groups := {}  # 벽의 길이 -> 그 길이의 벽들 [벽, 방향]
		for dir in dirs:
			for w in _runs(cells, dir):
				if w.size >= SHORT and not (dir == Vector2i.RIGHT and w.deep <= NARROW):
					groups.get_or_add(w.size, []).append([w, dir])
		var sizes := groups.keys()
		sizes.sort()
		sizes.reverse()
		for n in sizes:
			var from := out.size()
			for g in groups[n]:
				for pair in _spots(layout, z.row, g[0], g[1], float(rules.gap.wall)):
					if pair.any(func(s): return not bright.has(s[0]) or not bright.has(s[1])):
						for s in pair:
							put.call(s, g[1])
			for l in out.slice(from):
				for k in l.cells.size():
					if l.lit[k] >= LIT:
						bright[Vector2i(l.cells[k] % layout.size.x, l.cells[k] / layout.size.x)] = true


## 구역의 dir 쪽 벽들 {at(첫 칸), along(이어지는 쪽), size(칸 수), deep(가운데에서 맞은편까지의 칸 수)}
static func _runs(cells: Dictionary, dir: Vector2i) -> Array:
	var out := []
	var along := Vector2i(absi(dir.y), absi(dir.x))
	for c in cells:
		if cells.has(c + dir) or cells.has(c - along) and not cells.has(c - along + dir):
			continue
		var n := 1
		while cells.has(c + along * n) and not cells.has(c + along * n + dir):
			n += 1
		var deep := 1
		while cells.has(c + along * (n / 2) - dir * deep):
			deep += 1
		out.append({"at": c, "along": along, "size": n, "deep": deep})
	return out


## 벽 w의 처음에서 q미터인 자리 [칸, 옆 칸]: 칸의 가운데면 같은 칸, 두 칸의 사이면 그 둘
static func _between(w: Dictionary, q: float) -> Array:
	var c: Vector2i = w.at + w.along * int(ceilf(q) - 1)
	return [c, c if fmod(q, 1.0) != 0.0 else c + w.along]


## 벽 w에 등을 달 자리의 짝들 [[칸, 옆 칸], ...]. 한가운데의 것은 혼자다. 모두 달 수 있는 첫 배열, 없으면 가장 많이 남는 배열
static func _spots(layout: Dictionary, row: int, w: Dictionary, dir: Vector2i, gap: float) -> Array:
	var n: int = w.size
	var most := maxi(1, roundi(n / gap))
	var best := []
	for count in [most, most + 1, most - 1]:
		for shift in SHIFTS:
			var pairs := []
			for i in (count + 1) / 2:
				var alone: bool = i * 2 + 1 == count
				var p: float = n / 2.0 if alone else snappedf((2 * i + 1) * n / (2.0 * count), 0.5) + shift
				if p < 0.5 or not alone and p >= n / 2.0:
					continue
				var pair := ([p] if alone else [p, n - p]).map(func(q): return _between(w, q))
				if pair.all(func(s): return _holds(layout, row, s, dir)):
					pairs.append(pair)
			var full: bool = count > 0 and pairs.size() == (count + 1) / 2
			if full or pairs.size() > best.size():
				best = pairs
			if full:
				return best
	return best


## 두 칸 모두 dir 쪽이 벽이고 그 사이가 트였는지
static func _holds(layout: Dictionary, row: int, s: Array, dir: Vector2i) -> bool:
	var o := Vector2i(0, row * layout.rows)
	return s.all(func(c): return Grid.at(layout.walls, layout.size, c + o) != Grid.WALL and Grid.side(layout.walls, layout.size, c + o, dir) in [Grid.WALL, Grid.THIN] \
			and not c + o in layout.under.get("breakers", [])) and (s[0] == s[1] or Grid.side(layout.walls, layout.size, s[0] + o, s[1] - s[0]) == Grid.OPEN)


# ---------- 기둥 ----------

## 경계등과 관문의 투광등. 도면이 없는 지도는 지도의 둘레가 담이고, 그 밖이 없으니 안을 비춘다
static func _fences(out: Array, layout: Dictionary, rules: Dictionary, rng: RandomNumberGenerator) -> void:
	var w: int = layout.size.x
	var h: int = layout.rows
	var lines: Array = layout.get("scenery", {}).get("ways", []).filter(func(o): return o.kind == "fence").map(func(o): return o.line)
	if not layout.has("scenery"):
		lines = [PackedVector2Array([Vector2(0, 0), Vector2(w, 0), Vector2(w, h), Vector2(0, h), Vector2(0, 0)])]
	var mid := Vector2(w, h) / 2.0
	var ends := []  # 담의 끝 [자리, 담이 이어지는 쪽, 안쪽]
	for line in lines:
		for k in [[0, 1], [-1, -2]]:
			var way: Vector2 = line[k[0]].direction_to(line[k[1]])
			ends.append([line[k[0]], way, _inward(line[k[0]], way, mid)])
	for a in ends:
		for b in ends:
			if a[0] != b[0] and a[0].distance_to(b[0]) <= GATE:
				_pole(out, layout, "gate", a[0] + a[1] + a[2] * INSIDE, (a[2] + a[0].direction_to(b[0])).normalized(), rules, rng)
	for line in lines:
		for i in line.size() - 1:
			var n := maxi(1, roundi(line[i].distance_to(line[i + 1]) / float(rules.gap.fence)))
			var inward := _inward(line[i].lerp(line[i + 1], 0.5), line[i].direction_to(line[i + 1]), mid)
			for k in n:
				var p: Vector2 = line[i].lerp(line[i + 1], (2 * k + 1) / (2.0 * n))
				if layout.has("scenery"):
					_pole(out, layout, "fence", p + inward * INSIDE, -inward, rules, rng, SPACE, p - inward * OVER)
				else:
					_pole(out, layout, "fence", p + inward * INSIDE, inward, rules, rng)


static func _inward(at: Vector2, way: Vector2, mid: Vector2) -> Vector2:
	var n := way.orthogonal()
	return n if n.dot(mid - at) > 0.0 else -n


## 가로등: 길마다 같은 간격으로 양쪽에 번갈아. 길이 없는 지도는 같은 간격의 바둑판에서 경계등이 먼 자리만
static func _streets(out: Array, layout: Dictionary, rules: Dictionary, rng: RandomNumberGenerator) -> void:
	var gap := float(rules.gap.street)
	for w in layout.get("scenery", {}).get("ways", []).filter(func(o): return o.kind == "road"):
		var long := 0.0
		for i in w.line.size() - 1:
			long += w.line[i].distance_to(w.line[i + 1])
		var step := long / maxi(1, roundi(long / gap))
		var left := step / 2.0
		var side := 1.0
		for i in w.line.size() - 1:
			var a: Vector2 = w.line[i]
			var b: Vector2 = w.line[i + 1]
			while left <= a.distance_to(b):
				var away := a.direction_to(b).orthogonal() * side
				_pole(out, layout, "street", a.move_toward(b, left) + away * (w.width / 2.0 + 1.0), -away, rules, rng)
				left += step
				side = -side
			left -= a.distance_to(b)
	if not layout.has("scenery"):
		var n := Vector2i(roundi(layout.size.x / gap), roundi(layout.rows / gap))
		for i in n.x * n.y:
			_pole(out, layout, "street", (Vector2(i % n.x, i / n.x) + Vector2(0.5, 0.5)) * Vector2(layout.size.x, layout.rows) / Vector2(n), Vector2.DOWN, rules, rng, gap)


## 기둥 하나. 건물(관문의 등은 초소 바로 옆까지)과 길, 막힌 칸, 다른 기둥에 가까우면(space) 세우지 않는다. over: 담을 넘어간 등의 자리
static func _pole(out: Array, layout: Dictionary, kind: String, at: Vector2, face: Vector2, rules: Dictionary, rng: RandomNumberGenerator, space := SPACE, over := Vector2.INF) -> void:
	var c := Vector2i(at.floor())
	var p := Vector2(c) + Vector2(0.5, 0.5)
	if not Rect2i(1, 1, layout.size.x - 2, layout.rows - 2).has_point(c) or Grid.at(layout.walls, layout.size, c) != Grid.OPEN or layout.buildings.any(func(b): return b.rect.grow(int(kind != "gate")).has_point(c)) \
			or out.any(func(l): return l.foot.distance_to(p) < space) \
			or layout.get("scenery", {}).get("ways", []).any(func(w): return w.kind == "road" and range(w.line.size() - 1).any(func(i): return Geometry2D.get_closest_point_to_segment(p, w.line[i], w.line[i + 1]).distance_to(p) < w.width / 2.0)):
		return
	if over.is_finite():
		c = Vector2i(over.floor())
		if not Rect2i(Vector2i.ZERO, Vector2i(layout.size.x, layout.rows)).has_point(c) or Grid.at(layout.walls, layout.size, c) == Grid.WALL:
			return
	_add(out, layout, {"kind": kind, "cell": c, "twin": c, "dir": Vector2i.ZERO, "face": face, "foot": p, "row": 0, "layers": range(layout.size.y / layout.rows - layout.under.get("depth", 0))}, rules, rng)


static func _add(out: Array, layout: Dictionary, l: Dictionary, rules: Dictionary, rng: RandomNumberGenerator) -> void:
	l.r = float(rules.r[l.kind])
	l.pos = Vector2(l.cell + l.twin) / 2.0 + Vector2(0.5, 0.5) + Vector2(l.dir) * 0.38
	l.head = l.pos - Vector2(l.dir) * 0.15 if l.dir != Vector2i.ZERO else l.pos if l.foot != l.pos else l.pos + l.face * ARM
	l.broken = rng.randf() >= float(rules.working) and l.kind != "gate"  # 관문은 늘 양쪽이 환하다
	Lighting.spread(layout.walls, layout.size, layout.rows, l)
	out.append(l)
