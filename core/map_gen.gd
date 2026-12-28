## 레이드 지도 생성 (시드 기반). 지도 데이터를 손으로 그리지 않고 maps.json의 범위 값으로 만든다.
## 결과: { size, rows, walls(Grid의 칸과 경계), spawn, extracts: [Vector2i], crates: [{cell, table}], enemies: [{cell, id}],
##   doors: [{cell, dir, key(빈 글자면 안 잠긴 방문), open}](cell의 dir 쪽 경계. 문짝은 cell 쪽으로 열린다), buildings: [{rect, floors, stairs: [계단실 왼쪽 위 칸]}] }
## 건물의 층은 같은 격자에 rows줄씩 아래로 이어 붙인다: 1층 (x, y)의 바로 위가 (x, y + rows). 층 사이가 모두 막혀 있어
## 시야·총알·연막·수색이 저절로 층마다 나뉜다. 층을 잇는 것은 층계참(Grid.STEP)뿐이고, 층을 넘는 거리는 RaidSim.flat으로 잰다.
## 플레이어 출발점에서 상자·탈출 지점·적 위치에 모두 걸어갈 수 있는 지도만 돌려준다 (잠긴 문은 열 수 있다고 본다).
extends RefCounted

const Grid = preload("res://core/grid.gd")

## 계단실: 가로 4 × 세로 5칸, 남쪽이 트여 있다. 서쪽 두 칸은 북쪽으로 반 층 오르고, 북쪽 두 줄(층계참)에서 동쪽으로 돌아,
## 동쪽 두 칸을 남쪽으로 반 층 더 오른다. 층마다 모양이 같아 몇 층이든 같은 자리에 쌓인다
const WELL := Vector2i(4, 5)
const LANDING := 2      # 층계참 줄 수
const CORRIDOR := 2     # 대형 건물의 복도 폭
const ROOM_DEPTH := 5   # 대형 건물의 방 깊이
const AJAR := 0.3       # 처음부터 열려 있는 방문의 비율
const SIDES: Array[Vector2i] = [Vector2i.UP, Vector2i.DOWN, Vector2i.LEFT, Vector2i.RIGHT]


## enemy_mult: 난이도의 적 수 배율
static func generate(map: Dictionary, rng: RandomNumberGenerator, enemy_mult := 1.0) -> Dictionary:
	var m := {}
	for attempt in 30:
		m = _try(map, rng, enemy_mult)
		if _all_reachable(m):
			return m
	push_error("map_gen: 30번 시도해도 연결된 지도를 못 만듦 (%s)" % map.get("id"))
	return m


static func _try(map: Dictionary, rng: RandomNumberGenerator, enemy_mult: float) -> Dictionary:
	var ground := Vector2i(int(map.size[0]), int(map.size[1]))
	var size := Vector2i(ground.x, ground.y * maxi(int(map.large.floors), 2))
	var walls := PackedByteArray()
	walls.resize(size.x * size.y)
	for i in range(ground.x * ground.y, walls.size()):  # 위층은 건물 자리만 판다
		walls[i] = Grid.WALL

	# 출발점과 탈출 지점: 서로 다른 모서리
	var corners := [Vector2i(3, 3), Vector2i(ground.x - 4, 3), Vector2i(3, ground.y - 4), Vector2i(ground.x - 4, ground.y - 4)]
	var s := rng.randi_range(0, 3)
	var spawn: Vector2i = corners[s]
	var extracts := [corners[3 - s], corners[[1, 0, 3, 2][s]]]  # 대각선 반대편 + 옆 모서리

	# 건물 자리: 큰 것부터. 서로 3칸, 지도 가장자리에서 4칸, 모서리(출발점·탈출 지점)에서 떨어뜨린다
	var buildings := []
	var plans := []
	for i in rng.randi_range(int(map.large.count[0]), int(map.large.count[1])):
		plans.append({"kind": "large", "floors": int(map.large.floors)})
	plans.append({"kind": "vault", "floors": 1})
	var tall := rng.randi_range(int(map.two_story[0]), int(map.two_story[1]))
	for i in rng.randi_range(int(map.buildings[0]), int(map.buildings[1])):
		plans.append({"kind": "house", "floors": 2 if i < tall else 1})
	for b in plans:
		for attempt in 40:
			match b.kind:
				"large": b.rect = Rect2i(Vector2i.ZERO, Vector2i(rng.randi_range(int(map.large.length[0]), int(map.large.length[1])), ROOM_DEPTH * 2 + CORRIDOR))
				"vault": b.rect = Rect2i(0, 0, 4, 4)
				_: b.rect = Rect2i(0, 0, rng.randi_range(9 if b.floors > 1 else 5, 12), rng.randi_range(8 if b.floors > 1 else 5, 10))
			b.rect.position = Vector2i(rng.randi_range(4, ground.x - b.rect.size.x - 4), rng.randi_range(4, ground.y - b.rect.size.y - 4))
			if not buildings.any(func(o): return o.rect.grow(3).intersects(b.rect)) and not corners.any(func(c): return b.rect.grow(4).has_point(c)):
				buildings.append(b)
				break

	var doors := []
	var crates := []
	for b in buildings:
		b.stairs = []
		match b.kind:
			"large": _large(walls, size, ground.y, b, doors, rng)
			"vault": _vault(walls, size, b, map.vault, doors, crates, rng)
			_: _house(walls, size, ground.y, b, doors, rng)

	# 야외: 얇은 담 조각, 낮은 엄폐물(2~3칸 줄), 풀숲(둥근 덤불). 건물 둘레와 출발점·탈출 지점 둘레는 비워 둔다
	var taken: Array[Rect2i] = []
	taken.assign(buildings.map(func(b): return b.rect))
	for i in rng.randi_range(int(map.fences[0]), int(map.fences[1])):
		var c := _spot(walls, ground, rng, taken, corners)
		var across := rng.randf() < 0.5
		for k in rng.randi_range(2, 4):
			var at := c + (Vector2i(k, 0) if across else Vector2i(0, k))
			if _vacant(walls, ground, at, taken, corners):
				Grid.put_side(walls, size, at, Vector2i.UP if across else Vector2i.LEFT, Grid.WALL)
	for i in rng.randi_range(int(map.cover[0]), int(map.cover[1])):
		var c := _spot(walls, ground, rng, taken, corners)
		var step := Vector2i.RIGHT if rng.randf() < 0.5 else Vector2i.DOWN
		for k in rng.randi_range(2, 3):
			if _vacant(walls, ground, c + step * k, taken, corners):
				Grid.put(walls, size, c + step * k, Grid.COVER)
	for i in rng.randi_range(int(map.grass[0]), int(map.grass[1])):
		var c := _spot(walls, ground, rng, taken, corners)
		var r := rng.randf_range(1.5, 2.6)
		for y in range(-2, 3):
			for x in range(-2, 3):
				if Vector2(x, y).length() <= r and _vacant(walls, ground, c + Vector2i(x, y), taken, corners):
					Grid.put(walls, size, c + Vector2i(x, y), Grid.GRASS)

	# 상자: 방 안의 벽에 붙은 칸. 위층마다 하나는 꼭 두고, 나머지는 넓은 건물일수록 많이
	var doorway := {}  # 문 앞뒤 칸은 비워 둔다
	for d in doors:
		doorway[d.cell] = true
		doorway[d.cell + d.dir] = true
	var floors := []  # 건물의 층마다 상자를 놓을 수 있는 칸들
	var all := []
	for b in buildings:
		if b.kind != "vault":
			for f in b.floors:
				var free := _room_cells(walls, size, ground.y, b, f).filter(func(c): return not doorway.has(c))
				if f > 0:
					floors.append(free)
				all.append_array(free)
	for i in rng.randi_range(int(map.crate_count[0]), int(map.crate_count[1])):
		var from: Array = floors[i] if i < floors.size() else all
		var c: Vector2i = from[rng.randi_range(0, from.size() - 1)]
		if not crates.any(func(o): return o.cell == c):
			crates.append({"cell": c, "table": map.crate_tables[rng.randi_range(0, map.crate_tables.size() - 1)]})

	# 적: 넓이에 비례한 수만큼, 출발점에서 멀고 서로 enemy_spacing 이상 떨어진 빈 칸. 건물의 위층마다 한 명까지 먼저 둔다
	# (몰려 있으면 한 번 교전에 총소리를 듣고 줄줄이 몰려온다)
	var enemies := []
	var density := rng.randf_range(float(map.enemy_per_1000_cells[0]), float(map.enemy_per_1000_cells[1])) * enemy_mult
	var count := maxi(1, roundi(ground.x * ground.y * density / 1000.0))
	for i in count * 30:
		if enemies.size() >= count:
			break
		var c := Vector2i(rng.randi_range(1, ground.x - 2), rng.randi_range(1, ground.y - 2))
		if i < floors.size():
			var up: Array = floors[i % floors.size()]
			c = up[rng.randi_range(0, up.size() - 1)]
		if Grid.is_wall(walls, size, c) or buildings.any(func(b): return (b.kind == "vault" and b.rect.has_point(c)) or in_well(b, Vector2i(c.x, c.y % ground.y))) \
				or Vector2i(c.x, c.y % ground.y).distance_to(spawn) < float(map.spawn_safe_radius) \
				or enemies.any(func(o): return o.cell.distance_to(c) < float(map.enemy_spacing)):
			continue
		enemies.append({"cell": c, "id": map.enemies[rng.randi_range(0, map.enemies.size() - 1)]})

	return {"size": size, "rows": ground.y, "walls": walls, "spawn": spawn, "extracts": extracts, "crates": crates, "enemies": enemies,
		"doors": doors, "buildings": buildings}


# ---------- 건물 ----------

## 평면의 칸 c가 그 건물의 계단실 안인지
static func in_well(b: Dictionary, c: Vector2i) -> bool:
	return b.stairs.any(func(p): return Rect2i(p, WELL).has_point(c))


## 대형 건물: 가운데 복도 양쪽으로 방이 늘어선다. 방 폭은 층마다 새로 나누고 계단실 둘은 같은 자리에 쌓인다.
## 1층 출입구는 복도 양 끝과 남쪽 로비. 위층의 복도 끝은 창이다
static func _large(walls: PackedByteArray, size: Vector2i, rows: int, b: Dictionary, doors: Array, rng: RandomNumberGenerator) -> void:
	var r: Rect2i = b.rect
	var third := r.size.x / 3
	b.stairs = [r.position + Vector2i(rng.randi_range(3, third - WELL.x), 0), r.position + Vector2i(rng.randi_range(third * 2, r.size.x - WELL.x - 3), 0)]
	for f in b.floors:
		var o := Vector2i(0, rows * f)
		var hall := r.position.y + ROOM_DEPTH  # 복도 첫 줄
		_shell(walls, size, Rect2i(r.position + o, r.size))
		_line(walls, size, Vector2i(r.position.x, hall) + o, Vector2i.RIGHT, r.size.x)
		_line(walls, size, Vector2i(r.position.x, hall + CORRIDOR) + o, Vector2i.RIGHT, r.size.x)
		for p in b.stairs:
			_stairwell(walls, size, p + o, f, b.floors)
		var spans := [[r.position.x, b.stairs[0].x], [b.stairs[0].x + WELL.x, b.stairs[1].x], [b.stairs[1].x + WELL.x, r.end.x]]  # 북쪽: 계단실 사이
		for span in spans:
			_rooms(walls, size, span[0], span[1], r.position.y + o.y, hall + o.y, doors, rng)
		var south := _rooms(walls, size, r.position.x, r.end.x, hall + CORRIDOR + o.y, hall + CORRIDOR + o.y, doors, rng)
		for k in CORRIDOR:
			Grid.put_side(walls, size, Vector2i(r.position.x, hall + k) + o, Vector2i.LEFT, Grid.OPEN if f == 0 else Grid.WINDOW)
			Grid.put_side(walls, size, Vector2i(r.end.x - 1, hall + k) + o, Vector2i.RIGHT, Grid.OPEN if f == 0 else Grid.WINDOW)
		if f == 0:
			var lobby: Array = south[rng.randi_range(1, south.size() - 2)]  # 남쪽 방 하나는 앞뒤가 트인 로비
			var mid: int = (lobby[0] + lobby[1]) / 2 - 1
			for x in [mid, mid + 1]:
				Grid.put_side(walls, size, Vector2i(x, r.end.y - 1), Vector2i.DOWN, Grid.OPEN)
			for x in range(lobby[0], lobby[1]):
				Grid.put_side(walls, size, Vector2i(x, hall + CORRIDOR), Vector2i.UP, Grid.OPEN)
			for d in doors.filter(func(d): return d.dir == Vector2i.UP and d.cell.y == hall + CORRIDOR and d.cell.x >= lobby[0] and d.cell.x < lobby[1]):
				doors.erase(d)


## from~to 칸을 폭 3~5m 방으로 나누고 방마다 복도 쪽 벽(front줄의 북쪽 경계)에 문, 바깥벽 가운데에 창을 낸다. top: 방의 첫 줄. 방의 [처음, 끝) 목록
static func _rooms(walls: PackedByteArray, size: Vector2i, from: int, to: int, top: int, front: int, doors: Array, rng: RandomNumberGenerator) -> Array:
	var out := []
	var south := front == top  # 복도의 남쪽 방인지
	var outer := top + ROOM_DEPTH - 1 if south else top  # 바깥벽에 붙은 줄
	var x := from
	while x < to:
		var wide := rng.randi_range(3, 5)
		if to - x - wide < 3:  # 자투리는 마지막 방에 붙인다
			wide = to - x if to - x <= 6 else (to - x) / 2
		out.append([x, x + wide])
		if x > from:
			_line(walls, size, Vector2i(x, top), Vector2i.DOWN, ROOM_DEPTH)
			if rng.randf() < 0.2:  # 옆방으로 통하는 문
				_door(walls, size, doors, Vector2i(x, outer), Vector2i.LEFT, rng)
		var gap := x if rng.randf() < 0.5 else x + wide - 1  # 방구석: 열린 문짝이 옆벽에 붙는다
		if rng.randf() < 0.12:  # 가끔은 문 없이 복도로 트인 휴게실
			_line(walls, size, Vector2i(x, front), Vector2i.RIGHT, wide, Grid.OPEN)
		else:
			_door(walls, size, doors, Vector2i(gap, front if south else front - 1), Vector2i.UP if south else Vector2i.DOWN, rng)
		var panes := mini(wide - 2, 2)
		for k in panes:
			Grid.put_side(walls, size, Vector2i(x + (wide - panes) / 2 + k, outer), Vector2i.DOWN if south else Vector2i.UP, Grid.WINDOW)
		x += wide
	return out


## 작은 건물: 출입구 두 곳, 긴 쪽이 8칸 이상이면 칸막이 하나, 바깥벽 3칸마다 창. 2층이면 북쪽 모서리에 계단실
static func _house(walls: PackedByteArray, size: Vector2i, rows: int, b: Dictionary, doors: Array, rng: RandomNumberGenerator) -> void:
	var r: Rect2i = b.rect
	if b.floors > 1:
		b.stairs = [Vector2i(r.position.x if rng.randf() < 0.5 else r.end.x - WELL.x, r.position.y)]
	for f in b.floors:
		var o := Vector2i(0, rows * f)
		_shell(walls, size, Rect2i(r.position + o, r.size))
		for p in b.stairs:
			_stairwell(walls, size, p + o, f, b.floors)
		if f == 0:
			var sides := SIDES.duplicate()
			for i in 2:
				var dir: Vector2i = sides.pop_at(rng.randi_range(0, sides.size() - 1))
				var row := _face(r, dir)
				var spots := range(1, row.size() - 2).filter(func(k): return not in_well(b, row[k]) and not in_well(b, row[k + 1]))  # 폭 2칸, 계단실을 피한다
				var k: int = spots[rng.randi_range(0, spots.size() - 1)] if not spots.is_empty() else 0
				Grid.put_side(walls, size, row[k], dir, Grid.OPEN)
				Grid.put_side(walls, size, row[k + 1], dir, Grid.OPEN)
		_partition(walls, size, b, o, doors, rng)
		for dir in SIDES:
			var row := _face(r, dir)
			for k in range(rng.randi_range(1, 2), row.size() - 1, 3):
				if not in_well(b, row[k]) and Grid.side(walls, size, row[k] + o, dir) == Grid.WALL:
					Grid.put_side(walls, size, row[k] + o, dir, Grid.WINDOW)


## 건물의 dir 쪽 바깥벽에 붙은 칸들
static func _face(r: Rect2i, dir: Vector2i) -> Array:
	var first := Vector2i(r.end.x - 1 if dir.x > 0 else r.position.x, r.end.y - 1 if dir.y > 0 else r.position.y)
	return range(r.size.x if dir.x == 0 else r.size.y).map(func(k): return first + Vector2i(absi(dir.y), absi(dir.x)) * k)


## 여닫는 문 하나. 문짝은 cell 쪽으로 열린다. key가 있으면 잠겨 있고, 없으면 가끔 처음부터 열려 있다
static func _door(walls: PackedByteArray, size: Vector2i, doors: Array, cell: Vector2i, dir: Vector2i, rng: RandomNumberGenerator, key := "") -> void:
	var open := key == "" and rng.randf() < AJAR
	doors.append({"cell": cell, "dir": dir, "key": key, "open": open})
	Grid.put_side(walls, size, cell, dir, Grid.OPEN if open else Grid.DOOR)


## 칸막이: 방을 둘로 나누고 한쪽 구석에 문을 낸다. 계단실과 그 앞, 출입구 한가운데는 피한다
static func _partition(walls: PackedByteArray, size: Vector2i, b: Dictionary, o: Vector2i, doors: Array, rng: RandomNumberGenerator) -> void:
	var r: Rect2i = b.rect
	var down := r.size.x >= r.size.y  # 긴 쪽을 나눈다: 가로로 길면 세로 벽
	var long := maxi(r.size.x, r.size.y)
	var short := mini(r.size.x, r.size.y)
	if long < 8:
		return
	var step := Vector2i.DOWN if down else Vector2i.RIGHT
	var over := Vector2i.RIGHT if down else Vector2i.DOWN  # 벽을 넘는 방향
	var starts := []
	for i in range(3, long - 2):
		var c := r.position + o + over * i
		var clear := true
		for k in short:
			for q in [c + step * k, c + step * k - over]:
				clear = clear and not b.stairs.any(func(p): return Rect2i(p + o, WELL + Vector2i(0, 1)).has_point(q))
		for end in [[c, -step], [c + step * (short - 1), step]]:
			clear = clear and not (Grid.side(walls, size, end[0], end[1]) == Grid.OPEN and Grid.side(walls, size, end[0] - over, end[1]) == Grid.OPEN)
		if clear:
			starts.append(c)
	if starts.is_empty():
		return
	var c: Vector2i = starts[rng.randi_range(0, starts.size() - 1)]
	_line(walls, size, c, step, short)
	_door(walls, size, doors, c + step * (0 if rng.randf() < 0.5 else short - 1), -over, rng)


## 잠긴 방: 4×4 방, 한 면에 문 한 칸, 맞은편 모서리에 좋은 상자 둘
static func _vault(walls: PackedByteArray, size: Vector2i, b: Dictionary, vault: Dictionary, doors: Array, crates: Array, rng: RandomNumberGenerator) -> void:
	var r: Rect2i = b.rect
	_shell(walls, size, r)
	var dir: Vector2i = [Vector2i.LEFT, Vector2i.RIGHT, Vector2i.UP, Vector2i.DOWN][rng.randi_range(0, 3)]
	var along := Vector2i(absi(dir.y), absi(dir.x))
	var near := r.position + (dir + Vector2i.ONE).clampi(0, 1) * 3 * dir.abs()  # 문이 있는 쪽 첫 칸
	var far := r.position + (-dir + Vector2i.ONE).clampi(0, 1) * 3 * dir.abs()
	_door(walls, size, doors, near + along * rng.randi_range(1, 2), dir, rng, vault.key)
	for k in [0, 3]:
		crates.append({"cell": far + along * k, "table": vault.table})


## 바깥벽을 두르고 안을 비운다
static func _shell(walls: PackedByteArray, size: Vector2i, r: Rect2i) -> void:
	for y in range(r.position.y, r.end.y):
		for x in range(r.position.x, r.end.x):
			Grid.put(walls, size, Vector2i(x, y), Grid.OPEN)
	_line(walls, size, r.position, Vector2i.RIGHT, r.size.x)
	_line(walls, size, Vector2i(r.position.x, r.end.y), Vector2i.RIGHT, r.size.x)
	_line(walls, size, r.position, Vector2i.DOWN, r.size.y)
	_line(walls, size, Vector2i(r.end.x, r.position.y), Vector2i.DOWN, r.size.y)


## 칸 c의 왼쪽 위 모서리에서 dir(오른쪽이나 아래)로 n칸 길이의 벽
static func _line(walls: PackedByteArray, size: Vector2i, c: Vector2i, dir: Vector2i, n: int, kind := Grid.WALL) -> void:
	for k in n:
		Grid.put_side(walls, size, c + dir * k, Vector2i.UP if dir.x > 0 else Vector2i.LEFT, kind)


## 계단실 한 층. p: 그 층의 왼쪽 위 칸 (WELL 참고)
static func _stairwell(walls: PackedByteArray, size: Vector2i, p: Vector2i, story: int, floors: int) -> void:
	_line(walls, size, p, Vector2i.DOWN, WELL.y)
	_line(walls, size, p + Vector2i(WELL.x, 0), Vector2i.DOWN, WELL.y)
	_line(walls, size, p + Vector2i(0, WELL.y), Vector2i.RIGHT, WELL.x, Grid.OPEN)
	_line(walls, size, p + Vector2i(WELL.x / 2, 0), Vector2i.DOWN, LANDING, Grid.STEP)
	_line(walls, size, p + Vector2i(WELL.x / 2, LANDING), Vector2i.DOWN, WELL.y - LANDING)
	if story == 0:  # 1층의 동쪽 줄은 2층으로 오르는 계단의 아래: 막혀 있다
		for y in range(LANDING, WELL.y):
			for x in range(WELL.x / 2, WELL.x):
				Grid.put(walls, size, p + Vector2i(x, y), Grid.WALL)
	if story == floors - 1:  # 맨 위층의 서쪽 줄은 오를 곳이 없다: 층계참 위는 난간
		_line(walls, size, p + Vector2i(0, LANDING), Vector2i.RIGHT, WELL.x / 2, Grid.COVER)


## 상자를 놓을 만한 칸: 방 안의 벽에 붙은 자리 (복도와 계단실은 비워 둔다)
static func _room_cells(walls: PackedByteArray, size: Vector2i, rows: int, b: Dictionary, story: int) -> Array:
	var out := []
	var r: Rect2i = b.rect
	for y in range(r.position.y, r.end.y):
		if b.kind == "large" and y >= r.position.y + ROOM_DEPTH and y < r.position.y + ROOM_DEPTH + CORRIDOR:
			continue
		for x in range(r.position.x, r.end.x):
			var c := Vector2i(x, y + rows * story)
			if not in_well(b, Vector2i(x, y)) and SIDES.any(func(d): return Grid.side(walls, size, c, d) == Grid.WALL):
				out.append(c)
	return out


# ---------- 야외 ----------

## 놓아도 되는 빈 칸: 건물 안과 바로 둘레(출입구 앞), 출발점·탈출 지점 둘레는 비워 둔다
static func _vacant(walls: PackedByteArray, size: Vector2i, c: Vector2i, rooms: Array[Rect2i], keep_clear: Array) -> bool:
	return Grid.at(walls, size, c) == Grid.OPEN and not keep_clear.any(func(p: Vector2i): return c.distance_to(p) < 4.0) \
			and not rooms.any(func(o: Rect2i): return o.grow(2).has_point(c))


## 놓을 자리 하나. 30번 안에 못 찾으면 마지막 자리 (안 되는 칸은 놓을 때 거른다)
static func _spot(walls: PackedByteArray, size: Vector2i, rng: RandomNumberGenerator, rooms: Array[Rect2i], keep_clear: Array) -> Vector2i:
	var c := Vector2i.ZERO
	for i in 30:
		c = Vector2i(rng.randi_range(2, size.x - 3), rng.randi_range(2, size.y - 3))
		if _vacant(walls, size, c, rooms, keep_clear):
			break
	return c


## 출발점에서 걸어서 닿는 칸 집합으로 모든 목표가 닿는지 확인
static func _all_reachable(m: Dictionary) -> bool:
	var size: Vector2i = m.size
	var seen := PackedByteArray()
	seen.resize(size.x * size.y)
	var stack: Array[Vector2i] = [m.spawn]
	seen[m.spawn.y * size.x + m.spawn.x] = 1
	while not stack.is_empty():
		var c: Vector2i = stack.pop_back()
		for d in [Vector2i.LEFT, Vector2i.RIGHT, Vector2i.UP, Vector2i.DOWN]:
			var n := Grid.walk(m.walls, size, m.rows, c, d, true)
			if seen[n.y * size.x + n.x] == 0:
				seen[n.y * size.x + n.x] = 1
				stack.append(n)
	var targets: Array = m.extracts + m.crates.map(func(o): return o.cell) + m.enemies.map(func(o): return o.cell)
	return targets.all(func(c: Vector2i): return seen[c.y * size.x + c.x] == 1)
