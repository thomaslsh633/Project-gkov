## 맵의 조명: 등, 차단기, 자리마다의 밝기. sim = RaidSim. 수치는 rules.json의 light에 있다.
## 밝기(sim.glow)는 층(격자에서 몇째 층인지)마다 칸마다 0~255이다. 등에서 트인 칸으로 퍼지고, 모퉁이를 돌면 돌아간 만큼 흐려진다. 벽과 닫힌 문은 막고 창과 낮은 엄폐물은 지나간다.
## 불빛이 없는 자리는 땅 위면 시간대와 날씨(sim.cond), 지하면 늘 rules.light.under만큼 어둡다. 누가 보이는 거리는 보이는 쪽이 선 자리의 밝기로 정해진다.
## 땅 위의 등은 시간대에 lamps가 있을 때(새벽·저녁·밤) 켜지고, 지하의 등은 그 층의 차단기가 올라가 있으면 켜진다.
## 등의 자리는 지도를 만든 뒤 한 번 정한다(core/lamp_plan.gd). 배치가 없는 지도(테스트용 고정 지도, 거점)는 어디나 시간대와 날씨만 따른다
extends RefCounted

const Grid = preload("res://core/grid.gd")
const EnemyAI = preload("res://core/enemy_ai.gd")

const PASS := [true, false, true, false, false, false, true, true]  # 경계의 종류(Grid)마다 빛이 지나가는지: 트임, 난간, 창
const FULL := 1.5          # 등 가까이는 다 밝고, 범위의 1/3부터 흐려진다


# ---------- 빛이 닿는 자리 ----------

## 등 l의 빛이 닿는 칸들(cells: 층을 뺀 칸 번호)과 그 밝기(lit)를 정한다. turn: 다시 정할 때마다 늘어난다 (화면이 그린 모양이 낡았는지)
static func spread(walls: PackedByteArray, size: Vector2i, rows: int, l: Dictionary) -> void:
	var w := size.x
	var top: int = l.row * rows
	var x0: float = (l.cell.x + l.twin.x) / 2.0
	var y0: float = (l.cell.y + l.twin.y) / 2.0
	var r: float = l.r
	var line := PackedInt32Array([l.cell.y * w + l.cell.x])
	var steps := PackedInt32Array([0])
	if l.twin != l.cell:
		line.append(l.twin.y * w + l.twin.x)
		steps.append(0)
	var seen := {line[0]: true, line[-1]: true}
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
	l.turn = l.get("turn", 0) + 1


# ---------- 켜고 끄기 ----------

static func setup(sim) -> void:
	for c in sim.layout.get("under", {}).get("breakers", []):
		sim.breakers.append({"pos": sim.center(c), "cell": c, "on": true, "t": 0.0})
	for l in sim.layout.get("lamps", []):
		for c in [l.cell, l.twin] + ([Grid.cell_of(l.foot)] if l.has("foot") else []):
			sim.lamp_on[c] = sim.lamps.size()
		sim.lamps.append(l.duplicate())
	if sim.lamps.is_empty():
		return
	for i in sim.layout.size.y / sim.rows:
		var g := PackedByteArray()
		g.resize(sim.layout.size.x * sim.rows)
		sim.glow.append(g)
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
	var over: PackedByteArray = sim.over
	for f in layers:
		var g: PackedByteArray = sim.glow[f]
		var air: bool = f > 0 and l.dir == Vector2i.ZERO  # 기둥의 등은 위층 높이에서도 땅을 밝히지만, 건물 안의 위층에는 닿지 않는다
		for k in cells.size():
			var c := cells[k]
			if lit[k] > g[c] and not (air and over[c] > 0):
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
			spread(sim.layout.walls, sim.layout.size, sim.rows, l)
	var low: int = layers.keys().min() if not layers.is_empty() else 0
	var high: int = layers.keys().max() if not layers.is_empty() else -1
	for o in sim.lamps:
		if o.layers[0] > high or o.layers[-1] < low or not on(sim, o):  # 층은 이어져 있다
			continue
		if changed.any(func(l): return sim.flat(l.pos).distance_to(sim.flat(o.pos)) < l.r + o.r + 1.0):
			_lay(sim, o, o.layers.filter(func(f): return layers.has(f)))
	var area := Rect2(sim.flat(changed[0].pos), Vector2.ZERO)
	for l in changed:
		area = area.merge(Rect2(sim.flat(l.pos), Vector2.ZERO).grow(l.r + 1.0))
	for f in layers:
		sim.events.append({"type": "light", "layer": f, "area": area})


## 칸 cell의 dir 쪽 문을 여닫았다: 그 앞뒤까지 빛이 닿던 등만 새어 나가는 빛이 달라진다
static func reshape(sim, cell: Vector2i, dir: Vector2i) -> void:
	if sim.lamps.is_empty() or cell.y < sim.under_row and not powered(sim, cell.y):
		return
	var row: int = cell.y / sim.rows
	var i: int = cell.y % sim.rows * sim.layout.size.x + cell.x
	var n: int = i + dir.y * sim.layout.size.x + dir.x
	var near: Array = sim.lamps.filter(func(l): return l.row == row and not l.broken and l.pos.distance_to(sim.center(cell)) <= l.r + 1.0 and (l.cells.has(i) or l.cells.has(n)))
	if not near.is_empty():
		_redo(sim, near, true)


## 총알이 a에서 b로 지나갔다. 등이나 그 기둥의 자리를 스치면 깨진다. 높이는 따지지 않는다: 위에서 보면 총알이 등을 지나간다
static func graze(sim, a: Vector2, b: Vector2, mine: bool) -> void:
	for p in [b, (a + b) / 2.0]:
		var i: int = sim.lamp_on.get(Grid.cell_of(p), -1)
		if i >= 0 and not sim.lamps[i].broken and _spots(sim.lamps[i]).any(func(q): return Geometry2D.get_closest_point_to_segment(q, a, b).distance_to(q) <= float(sim.rules.light.hit)):
			smash(sim, i, mine)


## 폭발: 벽에 가리지 않은 등이 깨진다
static func blast(sim, at: Vector2, radius: float) -> void:
	for i in sim.lamps.size():
		var l: Dictionary = sim.lamps[i]
		if not l.broken and _spots(l).any(func(q): return at.distance_to(q) <= radius and Grid.line_of_sight(sim.layout.walls, sim.layout.size, at, q)):
			smash(sim, i, false)


## 맞으면 깨지는 자리: 등과 기둥 (경계등은 담의 안팎)
static func _spots(l: Dictionary) -> Array:
	return [l.pos, l.get("foot", l.pos)]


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
		sim.events.append({"type": "light", "layer": row, "area": Rect2(0, 0, sim.layout.size.x, sim.rows)})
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
