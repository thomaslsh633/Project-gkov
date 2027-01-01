## 맵의 조명: 등, 차단기, 자리마다의 밝기. sim = RaidSim. 수치는 rules.json의 light에 있다.
## 밝기(sim.glow)는 층(격자에서 몇째 층인지)마다 칸마다 0~255이다. 등에서 트인 칸으로 퍼지고, 모퉁이를 돌면 돌아간 만큼 흐려진다. 벽과 닫힌 문은 막고 창과 낮은 엄폐물은 지나간다.
## 불빛이 없는 자리는 땅 위면 시간대와 날씨(sim.cond), 지하면 늘 rules.light.under만큼 어둡다. 누가 보이는 거리는 보이는 쪽이 선 자리의 밝기로 정해진다.
## 땅 위의 등은 시간대에 lamps가 있을 때(새벽·저녁·밤) 켜지고, 지하의 등은 그 층의 차단기가 올라가 있으면 켜진다.
## 배치(plan)는 지도를 만든 뒤 한 번 정한다. 배치가 없는 지도(테스트용 고정 지도, 거점)는 어디나 시간대와 날씨만 따른다
extends RefCounted

const Grid = preload("res://core/grid.gd")
const MapGen = preload("res://core/map_gen.gd")
const EnemyAI = preload("res://core/enemy_ai.gd")

const PASS := [true, false, true, false, false, false, true, true]  # 경계의 종류(Grid)마다 빛이 지나가는지: 트임, 난간, 창
const FULL := 1.5          # 등 가까이는 다 밝고, 범위의 1/3부터 흐려진다
const LIT := 40            # 이만큼(0~255) 밝으면 다른 등이 없어도 되는 자리
const STREET_GAP := 7.0    # 가로등끼리의 가장 가까운 거리 (길이 만나는 자리)


# ---------- 배치 ----------

## 등의 배치 [{cell(지도 칸), dir(붙은 벽 쪽. 가로등은 ZERO), kind: wall|street, face(가로등이 길을 보는 쪽), r, row(격자의 몇째 층), layers(밝히는 층들), broken, cells, lit}]
static func plan(layout: Dictionary, rules: Dictionary, seed: int) -> Array:
	var rng := RandomNumberGenerator.new()  # 상자와 적의 자리가 등 때문에 바뀌지 않게 따로
	rng.seed = seed
	var out := []
	var rows: int = layout.rows
	var size: Vector2i = layout.size
	var tall: int = size.y / rows - layout.under.get("depth", 0)  # 땅 위의 층수
	_streets(out, layout, tall, rules, rng)
	for b in layout.buildings.filter(func(o): return o.kind != "hatch"):
		for f in b.floors:
			if not MapGen.on_deck(b, f):
				_rooms(out, layout, b.rect, f, range(f, maxi(f + 1, b.get("high", 0) if f == b.floors - 1 else 0)), func(c): return MapGen.in_well(b, c), rules, rng)
	for k in layout.under.get("depth", 0):
		var wells := MapGen.wells(layout.under, -1 - k).map(func(s): return Rect2i(s.at, MapGen.WELL))
		for r in layout.under.digs[k]:
			_rooms(out, layout, r, size.y / rows - 1 - k, [size.y / rows - 1 - k], func(c): return wells.any(func(w): return w.has_point(c)), rules, rng)
	return out


## 가로등: 도면의 길가에 gap마다 번갈아, 도면이 없으면 야외에 그 간격으로 흩어 놓는다
static func _streets(out: Array, layout: Dictionary, tall: int, rules: Dictionary, rng: RandomNumberGenerator) -> void:
	var gap := float(rules.street_gap)
	var spots := []  # [자리, 길 쪽]
	var ways: Array = layout.get("scenery", {}).get("ways", []).filter(func(w): return w.kind == "road")
	for w in ways:
		var left := gap / 2.0
		var side := 1.0
		for i in w.line.size() - 1:
			var a: Vector2 = w.line[i]
			var b: Vector2 = w.line[i + 1]
			while left <= a.distance_to(b):
				var out_way := a.direction_to(b).orthogonal() * side
				spots.append([a.move_toward(b, left) + out_way * (w.width / 2.0 + 1.0), -out_way])
				left += gap
				side = -side
			left -= a.distance_to(b)
	if ways.is_empty():
		for y in range(0, int(layout.rows / gap)):
			for x in range(0, int(layout.size.x / gap)):
				spots.append([Vector2(x + rng.randf_range(0.2, 0.8), y + rng.randf_range(0.2, 0.8)) * gap, Vector2.DOWN])
	for s in spots:
		var c := Vector2i(s[0].floor())
		if not Rect2i(1, 1, layout.size.x - 2, layout.rows - 2).has_point(c) or Grid.at(layout.walls, layout.size, c) != Grid.OPEN or layout.buildings.any(func(b): return b.rect.grow(1).has_point(c)) \
				or out.any(func(l): return Vector2(l.cell - c).length() < STREET_GAP) \
				or ways.any(func(w): return range(w.line.size() - 1).any(func(i): return Geometry2D.get_closest_point_to_segment(Vector2(c) + Vector2(0.5, 0.5), w.line[i], w.line[i + 1]).distance_to(Vector2(c) + Vector2(0.5, 0.5)) < w.width / 2.0)):
			continue
		_add(out, layout, {"cell": c, "dir": Vector2i.ZERO, "kind": "street", "face": s[1], "r": float(rules.street_r), "row": 0, "layers": range(tall)}, rules, rng)


## 실내의 한 구역 r(평면): 아직 어두운 벽의 가운데마다 등을 단다. 북쪽 벽(화면에 보이는 면)부터. 천장에는 달지 않아 큰 방의 한가운데는 어둡다
static func _rooms(out: Array, layout: Dictionary, r: Rect2i, row: int, layers: Array, taken: Callable, rules: Dictionary, rng: RandomNumberGenerator) -> void:
	var o := Vector2i(0, row * layout.rows)
	var bright := {}  # 등이 닿는 칸 (깨진 등도 센다: 그 방이 어두운 방이 된다)
	for l in out:
		if l.row == row and Rect2i(r.position - Vector2i.ONE, r.size + Vector2i.ONE * 2).has_point(l.cell - o):
			_mark(bright, l)
	for dir in [Vector2i.UP, Vector2i.LEFT, Vector2i.RIGHT, Vector2i.DOWN]:
		for y in range(r.position.y, r.end.y):
			for x in range(r.position.x, r.end.x):
				var mid := Vector2i(x, y) - r.position
				if dir.x == 0 and mid.x % MapGen.BAY != MapGen.BAY / 2 or dir.y == 0 and mid.y % MapGen.BAY != MapGen.BAY / 2:
					continue
				var c := Vector2i(x, y) + o
				if bright.has(y * layout.size.x + x) or Grid.at(layout.walls, layout.size, c) != Grid.OPEN or taken.call(Vector2i(x, y)) \
						or not Grid.side(layout.walls, layout.size, c, dir) in [Grid.WALL, Grid.THIN]:
					continue
				_add(out, layout, {"cell": c, "dir": dir, "kind": "wall", "face": Vector2.ZERO, "r": float(rules.room_r), "row": row, "layers": layers}, rules, rng)
				_mark(bright, out[-1])


static func _mark(bright: Dictionary, l: Dictionary) -> void:
	for k in l.cells.size():
		if l.lit[k] >= LIT:
			bright[l.cells[k]] = true


static func _add(out: Array, layout: Dictionary, l: Dictionary, rules: Dictionary, rng: RandomNumberGenerator) -> void:
	l.broken = rng.randf() >= float(rules.working)
	_spread(layout.walls, layout.size, layout.rows, l)
	out.append(l)


## 등 l의 빛이 닿는 칸들(cells: 층을 뺀 칸 번호)과 그 밝기(lit)를 정한다
static func _spread(walls: PackedByteArray, size: Vector2i, rows: int, l: Dictionary) -> void:
	var w := size.x
	var top: int = l.row * rows
	var x0: int = l.cell.x
	var y0: int = l.cell.y
	var r: float = l.r
	var line := PackedInt32Array([y0 * w + x0])
	var steps := PackedInt32Array([0])
	var seen := {line[0]: true}
	var cells := PackedInt32Array()
	var lit := PackedByteArray()
	var k := 0
	while k < line.size():
		var i := line[k]
		var x := i % w
		var y := i / w
		var far := maxf(sqrt((x - x0) * (x - x0) + (y - y0) * (y - y0)), steps[k] * 0.7071)  # 트인 데서는 둥글고, 돌아가면 걸은 길만큼 멀다
		k += 1
		if far >= r:
			continue
		cells.append(i - top * w)
		lit.append(int(minf(FULL * (1.0 - far / r), 1.0) * 255.0))
		var v := walls[i]
		for n in [i - 1 if x > 0 and PASS[v >> 5 & 7] else -1, i - w if y > top and PASS[v >> 2 & 7] else -1,
				i + 1 if x < w - 1 and PASS[walls[i + 1] >> 5 & 7] else -1, i + w if y < top + rows - 1 and PASS[walls[i + w] >> 2 & 7] else -1]:
			if n >= 0 and walls[n] & 3 != Grid.WALL and not seen.has(n):
				seen[n] = true
				line.append(n)
				steps.append(steps[k - 1] + 1)
	l.cells = cells
	l.lit = lit


# ---------- 켜고 끄기 ----------

static func setup(sim) -> void:
	for c in sim.layout.get("under", {}).get("breakers", []):
		sim.breakers.append({"pos": sim.center(c), "cell": c, "on": true, "t": 0.0})
	for l in sim.layout.get("lamps", []):
		sim.lamp_on[l.cell] = sim.lamps.size()
		sim.lamps.append(l.merged({"pos": sim.center(l.cell) + Vector2(l.dir) * 0.38}))
	if sim.lamps.is_empty():
		return
	for i in sim.layout.size.y / sim.rows:
		var g := PackedByteArray()
		g.resize(sim.layout.size.x * sim.rows)
		sim.glow.append(g)
	sim.roofed.resize(sim.layout.size.x * sim.rows)
	for b in sim.layout.buildings:
		for i in b.rect.get_area():
			sim.roofed[(b.rect.position.y + i / b.rect.size.x) * sim.layout.size.x + b.rect.position.x + i % b.rect.size.x] = 1
	for l in sim.lamps:
		if on(sim, l):
			_lay(sim, l, l.layers)


static func on(sim, l: Dictionary) -> bool:
	return not l.broken and powered(sim, l.row * sim.rows)


## 그 줄이 있는 층에 전기가 들어오는지
static func powered(sim, row: int) -> bool:
	if row < sim.under_row:
		return sim.cond.get("lamps", false)
	return sim.breakers.all(func(b): return b.on or b.cell.y / sim.rows != row / sim.rows)


static func _lay(sim, l: Dictionary, layers: Array) -> void:
	var cells: PackedInt32Array = l.cells
	var lit: PackedByteArray = l.lit
	var roofed: PackedByteArray = sim.roofed
	for f in layers:
		var g: PackedByteArray = sim.glow[f]
		var air: bool = f > 0 and l.kind == "street"  # 가로등은 위층 높이에서도 땅을 밝히지만, 건물 안의 위층에는 닿지 않는다
		for k in cells.size():
			var c := cells[k]
			if lit[k] > g[c] and not (air and roofed[c] == 1):
				g[c] = lit[k]
		sim.glow[f] = g


## 등 changed가 켜지거나 꺼지거나(깨짐) 그 둘레의 문이 바뀌었다(reshape): 그 자리를 지우고 겹치는 등까지 다시 비춘다
static func _redo(sim, changed: Array, reshape := false) -> void:
	var layers := {}
	for l in changed:
		for f in l.layers:
			layers[f] = true
			var g: PackedByteArray = sim.glow[f]
			for c in l.cells:
				g[c] = 0
			sim.glow[f] = g
	if reshape:
		for l in changed:
			_spread(sim.layout.walls, sim.layout.size, sim.rows, l)
	var low: int = layers.keys().min() if not layers.is_empty() else 0
	var high: int = layers.keys().max() if not layers.is_empty() else -1
	for o in sim.lamps:
		if o.layers[0] > high or o.layers[-1] < low or not on(sim, o):  # 층은 이어져 있다
			continue
		if changed.any(func(l): return Vector2(l.cell.x - o.cell.x, l.cell.y % sim.rows - o.cell.y % sim.rows).length() < l.r + o.r):
			_lay(sim, o, o.layers.filter(func(f): return layers.has(f)))
	for f in layers:
		sim.events.append({"type": "light", "layer": f})


## 칸 cell의 dir 쪽 문을 여닫았다: 그 앞뒤까지 빛이 닿던 등만 새어 나가는 빛이 달라진다
static func reshape(sim, cell: Vector2i, dir: Vector2i) -> void:
	if sim.lamps.is_empty() or cell.y < sim.under_row and not powered(sim, cell.y):
		return
	var row: int = cell.y / sim.rows
	var i: int = cell.y % sim.rows * sim.layout.size.x + cell.x
	var n: int = i + dir.y * sim.layout.size.x + dir.x
	var near: Array = sim.lamps.filter(func(l): return l.row == row and not l.broken and Vector2(l.cell - cell).length() <= l.r and (l.cells.has(i) or l.cells.has(n)))
	if not near.is_empty():
		_redo(sim, near, true)


## 총알이 a에서 b로 지나갔다. 등의 자리를 스치면 깨진다. 높이는 따지지 않는다: 위에서 보면 총알이 등을 지나간다
static func graze(sim, a: Vector2, b: Vector2, mine: bool) -> void:
	for p in [b, (a + b) / 2.0]:
		var i: int = sim.lamp_on.get(Grid.cell_of(p), -1)
		if i >= 0 and not sim.lamps[i].broken and Geometry2D.get_closest_point_to_segment(sim.lamps[i].pos, a, b).distance_to(sim.lamps[i].pos) <= float(sim.rules.light.hit):
			smash(sim, i, mine)


## 폭발: 벽에 가리지 않은 등이 깨진다
static func blast(sim, at: Vector2, radius: float) -> void:
	for i in sim.lamps.size():
		var l: Dictionary = sim.lamps[i]
		if not l.broken and at.distance_to(l.pos) <= radius and Grid.line_of_sight(sim.layout.walls, sim.layout.size, at, l.pos):
			smash(sim, i, false)


static func smash(sim, i: int, mine: bool) -> void:
	var l: Dictionary = sim.lamps[i]
	var was := on(sim, l)
	l.broken = true
	sim.events.append({"type": "lamp", "index": i, "at": l.pos})
	if was:
		_redo(sim, [l])
	if mine:
		EnemyAI.hear(sim, l.pos, float(sim.rules.light.noise))


## 차단기를 내리거나 올린다. 내가 내리면 그 층의 가까운 적 몇이 확인하러 온다
static func flip(sim, i: int) -> void:
	var b: Dictionary = sim.breakers[i]
	b.on = not b.on
	b.t = 0.0
	sim.events.append({"type": "power", "index": i, "on": b.on, "here": sim.floor_of(b.pos) == sim.floor_of(sim.player.pos)})
	var row: int = b.cell.y / sim.rows
	if not sim.glow.is_empty():
		sim.glow[row].fill(0)
		for l in sim.lamps:
			if l.row == row and on(sim, l):
				_lay(sim, l, l.layers)
		sim.events.append({"type": "light", "layer": row})
	if not b.on:
		var near: Array = sim.enemies.filter(func(e): return e.hp > 0.0 and e.state != "attack" and sim.db.enemies[e.id].behavior != "dummy" and sim.floor_of(e.pos) == sim.floor_of(b.pos))
		near.sort_custom(func(p, q): return p.pos.distance_to(b.pos) < q.pos.distance_to(b.pos))
		for e in near.slice(0, int(sim.rules.light.callers)):
			EnemyAI.check_out(sim, e, b.pos)


## 꺼진 차단기 앞에 싸우지 않는 적이 잠시 있으면 다시 올린다
static func update(sim, dt: float) -> void:
	for i in sim.breakers.size():
		var b: Dictionary = sim.breakers[i]
		if b.on:
			continue
		var there: bool = sim.enemies.any(func(e): return e.hp > 0.0 and e.state != "attack" and e.pos.distance_to(b.pos) < float(sim.rules.interact_range) and Grid.line_of_sight(sim.layout.walls, sim.layout.size, e.pos, b.pos))
		b.t = b.t + dt if there else 0.0
		if b.t >= float(sim.rules.light.reset_sec):
			flip(sim, i)


# ---------- 밝기 ----------

## 그 자리에 닿는 등불 0~1
static func at(sim, pos: Vector2) -> float:
	var c := Grid.cell_of(pos)
	if sim.glow.is_empty() or c.x < 0 or c.y < 0 or c.x >= sim.layout.size.x or c.y >= sim.layout.size.y:
		return 0.0
	return sim.glow[c.y / sim.rows][c.y % sim.rows * sim.layout.size.x + c.x] / 255.0


## 불빛이 없는 자리의 값. key: vision(내 시야)|enemy_vision|light(화면의 밝기). 지하는 시간과 날씨를 타지 않는다
static func dark(sim, under: bool, key: String) -> float:
	return float(sim.rules.light.under[key]) if under and not sim.glow.is_empty() else float(sim.cond.get(key, 1.0))


## 다 밝은 자리의 값: 땅 위에서는 안개와 비가 가린다
static func clear(sim, under: bool, key: String) -> float:
	return 1.0 if under else float(sim.cond.get("clear_" + key, 1.0))


## 이 지도에서 가장 밝을 수 있는 값
static func most(sim, under: bool, key: String) -> float:
	return dark(sim, under, key) if sim.glow.is_empty() else clear(sim, under, key)


## 그 자리에 선 사람이 보이는 거리의 배율. key: vision(내가 볼 때)|enemy_vision(적이 볼 때)
static func seen(sim, pos: Vector2, key: String) -> float:
	var under: bool = pos.y >= sim.under_row
	return maxf(dark(sim, under, key), minf(at(sim, pos), clear(sim, under, key)))
