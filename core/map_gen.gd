## 레이드 지도 생성 (시드 기반). 지도 데이터를 손으로 그리지 않고 maps.json의 범위 값으로 만든다.
## 결과: { size, walls(칸 종류는 Grid), spawn, extracts: [Vector2i], crates: [{cell, table}], enemies: [{cell, id}], doors: [{cell, key}],
##   rows, buildings: [{rect, stairs(2층 건물만)}] }
## 2층은 같은 격자의 rows줄 아래에 이어 붙인다: 1층 (x, y)의 바로 위가 (x, y + rows). 사이가 모두 벽이라 시야·총알·연막·수색이
## 저절로 층마다 나뉜다. 층을 잇는 것은 계단(hops)뿐이고, 층을 넘는 거리는 RaidSim.flat으로 잰다.
## 플레이어 출발점에서 상자·탈출 지점·적 위치에 모두 걸어갈 수 있는 지도만 돌려준다 (잠긴 문은 열 수 있다고 본다).
extends RefCounted

const Grid = preload("res://core/grid.gd")

const STAIRS := Vector2i(2, 2)  # 계단 칸. 늘 북쪽으로 오른다 (카메라가 남쪽에서 봐서 잘 보인다)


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
	var size := Vector2i(int(map.size[0]), int(map.size[1]))
	var walls := PackedByteArray()
	walls.resize(size.x * size.y)
	for x in size.x:
		_wall(walls, size, Vector2i(x, 0))
		_wall(walls, size, Vector2i(x, size.y - 1))
	for y in size.y:
		_wall(walls, size, Vector2i(0, y))
		_wall(walls, size, Vector2i(size.x - 1, y))

	# 잠긴 방: 5×5 방 하나, 한 면 가운데에 문 한 칸, 문 맞은편에 좋은 상자 둘. 모서리(출발점·탈출 지점)에서 떨어뜨린다
	var crates := []
	var doors := []
	var taken: Array[Rect2i] = []  # 잠긴 방 + 건물
	if map.has("vault"):
		taken.append(Rect2i(rng.randi_range(8, size.x - 13), rng.randi_range(8, size.y - 13), 5, 5))
		_outline(walls, size, taken[0])
		var mid := taken[0].position + Vector2i(2, 2)
		var side: Vector2i = [Vector2i.LEFT, Vector2i.RIGHT, Vector2i.UP, Vector2i.DOWN][rng.randi_range(0, 3)]
		doors.append({"cell": mid + side * 2, "key": map.vault.key})
		walls[doors[0].cell.y * size.x + doors[0].cell.x] = Grid.DOOR
		for k in [-1, 1]:
			crates.append({"cell": mid - side + Vector2i(side.y, side.x) * k, "table": map.vault.table})

	# 건물: 벽으로 둘러싼 사각형 + 서로 다른 면에 출입구 2개
	var rooms: Array[Rect2i] = []
	var want := rng.randi_range(int(map.buildings[0]), int(map.buildings[1]))
	var tall := rng.randi_range(int(map.two_story[0]), int(map.two_story[1]))  # 먼저 놓는 건물부터 2층
	var buildings := taken.map(func(r): return {"rect": r})
	for i in want * 20:
		if rooms.size() >= want:
			break
		var two: bool = rooms.size() < tall
		var r := Rect2i(0, 0, rng.randi_range(9 if two else 6, 11), rng.randi_range(8 if two else 6, 10))
		r.position = Vector2i(rng.randi_range(4, size.x - r.size.x - 4), rng.randi_range(4, size.y - r.size.y - 4))
		if taken.any(func(o: Rect2i): return o.grow(3).intersects(r)):
			continue
		rooms.append(r)
		taken.append(r)
		var b := {"rect": r}
		if two:
			b.stairs = Rect2i(Vector2i(r.position.x + 1 if rng.randf() < 0.5 else r.end.x - 3, r.position.y + 2), STAIRS)
		buildings.append(b)
		_room(walls, size, b, rng)
		_partition(walls, size, b, rng)

	# 출발점과 탈출 지점: 서로 다른 모서리
	var corners := [Vector2i(3, 3), Vector2i(size.x - 4, 3), Vector2i(3, size.y - 4), Vector2i(size.x - 4, size.y - 4)]
	var s := rng.randi_range(0, 3)
	var spawn: Vector2i = corners[s]
	var extracts := [corners[3 - s], corners[[1, 0, 3, 2][s]]]  # 대각선 반대편 + 옆 모서리
	for c in [spawn] + extracts:
		_clear(walls, size, c, 2)

	# 엄폐물: 건물 밖 짧은 벽 조각
	for i in rooms.size() * 3:
		var c := Vector2i(rng.randi_range(2, size.x - 3), rng.randi_range(2, size.y - 3))
		if taken.any(func(o: Rect2i): return o.grow(1).has_point(c)) or _near_any(c, [spawn] + extracts, 4):
			continue
		_wall(walls, size, c)
		_wall(walls, size, c + (Vector2i(1, 0) if rng.randf() < 0.5 else Vector2i(0, 1)))

	# 낮은 엄폐물(2~3칸 줄)과 풀숲(둥근 덤불): 건물 밖 빈 칸에만
	for i in rng.randi_range(int(map.cover[0]), int(map.cover[1])):
		var c := _spot(walls, size, rng, taken, [spawn] + extracts)
		var step := Vector2i.RIGHT if rng.randf() < 0.5 else Vector2i.DOWN
		for k in rng.randi_range(2, 3):
			_put(walls, size, c + step * k, Grid.COVER, taken, [spawn] + extracts)
	for i in rng.randi_range(int(map.grass[0]), int(map.grass[1])):
		var c := _spot(walls, size, rng, taken, [spawn] + extracts)
		var r := rng.randf_range(1.5, 2.6)
		for y in range(-2, 3):
			for x in range(-2, 3):
				if Vector2(x, y).length() <= r:
					_put(walls, size, c + Vector2i(x, y), Grid.GRASS, taken, [spawn] + extracts)

	# 2층: 격자를 아래로 두 배 늘려 벽으로 채우고 건물 자리만 판다. 바깥 문은 없다
	var full := size
	var uppers: Array[Rect2i] = []
	if tall > 0:
		full.y *= 2
		walls.resize(full.x * full.y)
		for i in range(size.x * size.y, walls.size()):
			walls[i] = Grid.WALL
	for b in buildings:
		if b.has("stairs"):
			var up := {"rect": _above(b.rect, size.y), "stairs": _above(b.stairs, size.y)}
			uppers.append(up.rect)
			_fill(walls, size.x, up.rect.grow(-1), Grid.OPEN)
			_stairwell(walls, size.x, up, 1)
			_partition(walls, full, up, rng)
	var steps := hops(buildings, size.y)

	# 상자: 건물 안쪽 빈 칸. 2층마다 하나는 꼭 둔다
	if not rooms.is_empty():
		var spots := uppers + rooms
		for i in rng.randi_range(int(map.crate_count[0]), int(map.crate_count[1])):
			var c := _inside(walls, full, steps, spots[i if i < uppers.size() else rng.randi_range(0, spots.size() - 1)], rng)
			if not crates.any(func(o): return o.cell == c):
				crates.append({"cell": c, "table": map.crate_tables[rng.randi_range(0, map.crate_tables.size() - 1)]})

	# 적: 넓이에 비례한 수만큼, 출발점에서 멀고 서로 enemy_spacing 이상 떨어진 빈 칸
	# (몰려 있으면 한 번 교전에 총소리를 듣고 줄줄이 몰려온다)
	var enemies := []
	var density := rng.randf_range(float(map.enemy_per_1000_cells[0]), float(map.enemy_per_1000_cells[1])) * enemy_mult
	var count := maxi(1, roundi(size.x * size.y * density / 1000.0))
	for i in count * 30:
		if enemies.size() >= count:
			break
		var c := Vector2i(rng.randi_range(1, size.x - 2), rng.randi_range(1, size.y - 2))
		if i < uppers.size() * 4:  # 처음 몇 번은 2층에 (한 층에 한 명쯤)
			c = _inside(walls, full, steps, uppers[i % uppers.size()], rng)
		if Grid.is_wall(walls, full, c) or steps.has(c) or (map.has("vault") and taken[0].has_point(c)) \
				or Vector2i(c.x, c.y % size.y).distance_to(spawn) < float(map.spawn_safe_radius) \
				or enemies.any(func(o): return o.cell.distance_to(c) < float(map.enemy_spacing)):
			continue
		enemies.append({"cell": c, "id": map.enemies[rng.randi_range(0, map.enemies.size() - 1)]})

	return {"size": full, "walls": walls, "spawn": spawn, "extracts": extracts, "crates": crates, "enemies": enemies, "doors": doors,
		"rows": size.y, "buildings": buildings}


## 계단이 층을 바꾸는 칸 -> 더할 줄 수. 1층에서는 계단 위 끝 칸, 2층에서는 계단 칸을 밟으면 층이 바뀐다.
## 평면 위치가 그대로라 화면에서는 끊기지 않고 걸어 올라간다
static func hops(buildings: Array, rows: int) -> Dictionary:
	var out := {}
	for b in buildings:
		if b.has("stairs"):
			for x in STAIRS.x:
				var c: Vector2i = b.stairs.position + Vector2i(x, 0)
				out[c + Vector2i(0, -1)] = rows
				out[c + Vector2i(0, rows)] = -rows
	return out


## 계단 칸을 비우고 옆과 아래를 난간(낮은 엄폐물)으로 막는다. 1층은 남쪽에서 올라가고, 2층은 위 끝에서 방으로 나간다
static func _stairwell(walls: PackedByteArray, width: int, b: Dictionary, story: int) -> void:
	var s: Rect2i = b.stairs
	var rail := s.position.x + (STAIRS.x if s.position.x == b.rect.position.x + 1 else -1)
	_fill(walls, width, Rect2i(rail, s.position.y - (1 - story), 1, STAIRS.y + 1 - story), Grid.COVER)
	if story == 1:
		_fill(walls, width, Rect2i(s.position + Vector2i(0, 1), Vector2i(STAIRS.x, 1)), Grid.COVER)


## 칸막이: 긴 쪽이 9칸 이상이면 방을 둘로 나누고 두 칸을 튼다. 출입구와 계단 앞은 피한다
static func _partition(walls: PackedByteArray, size: Vector2i, b: Dictionary, rng: RandomNumberGenerator) -> void:
	var r: Rect2i = b.rect
	var axis := 0 if r.size.x >= r.size.y else 1  # 나누는 방향
	if r.size[axis] < 9:
		return
	var keep: Rect2i = b.stairs.grow_individual(2, 2, 2, 1) if b.has("stairs") else Rect2i()
	var lines := []
	for i in range(3, r.size[axis] - 3):
		var line := []
		for k in r.size[1 - axis]:
			line.append(r.position + (Vector2i(i, k) if axis == 0 else Vector2i(k, i)))
		if Grid.at(walls, size, line[0]) == Grid.WALL and Grid.at(walls, size, line[-1]) == Grid.WALL \
				and not line.slice(1, -1).any(func(c: Vector2i): return keep.has_point(c)):
			lines.append(line)
	if lines.is_empty():
		return
	var line: Array = lines[rng.randi_range(0, lines.size() - 1)]
	var gap := rng.randi_range(1, line.size() - 3)
	for k in range(1, line.size() - 1):
		if k != gap and k != gap + 1:
			_wall(walls, size, line[k])


static func _above(r: Rect2i, rows: int) -> Rect2i:
	return Rect2i(r.position + Vector2i(0, rows), r.size)


static func _fill(walls: PackedByteArray, width: int, r: Rect2i, kind: int) -> void:
	for y in range(r.position.y, r.end.y):
		for x in range(r.position.x, r.end.x):
			walls[y * width + x] = kind


## 방 안쪽의 빈 칸 하나 (벽·난간·계단 위는 빼고)
static func _inside(walls: PackedByteArray, size: Vector2i, steps: Dictionary, r: Rect2i, rng: RandomNumberGenerator) -> Vector2i:
	var free := []
	for y in range(r.position.y + 1, r.end.y - 1):
		for x in range(r.position.x + 1, r.end.x - 1):
			if Grid.at(walls, size, Vector2i(x, y)) == Grid.OPEN and not steps.has(Vector2i(x, y)):
				free.append(Vector2i(x, y))
	return free[rng.randi_range(0, free.size() - 1)]


static func _outline(walls: PackedByteArray, size: Vector2i, r: Rect2i) -> void:
	for x in range(r.position.x, r.end.x):
		_wall(walls, size, Vector2i(x, r.position.y))
		_wall(walls, size, Vector2i(x, r.end.y - 1))
	for y in range(r.position.y, r.end.y):
		_wall(walls, size, Vector2i(r.position.x, y))
		_wall(walls, size, Vector2i(r.end.x - 1, y))


static func _room(walls: PackedByteArray, size: Vector2i, b: Dictionary, rng: RandomNumberGenerator) -> void:
	var r: Rect2i = b.rect
	_outline(walls, size, r)
	var sides := [0, 1, 2, 3]  # 북 남 서 동
	var west := 0  # 북쪽 출입구가 비켜 갈 계단·난간 칸 수
	var east := 0
	if b.has("stairs"):
		_stairwell(walls, size.x, b, 0)
		west = STAIRS.x if b.stairs.position.x == r.position.x + 1 else 0
		east = STAIRS.x - west
		sides.erase(2 if west > 0 else 3)
	for i in sides.size() - 1:  # 시드 RNG로 섞는다 (Array.shuffle은 전역 RNG라 재현 불가)
		var j := rng.randi_range(i, sides.size() - 1)
		var tmp = sides[i]
		sides[i] = sides[j]
		sides[j] = tmp
	for side in sides.slice(0, 2):
		var horizontal: bool = side < 2
		var along := rng.randi_range(2 + west, r.size.x - 4 - east) if horizontal else rng.randi_range(2, r.size.y - 4)
		for k in 2:  # 출입구 폭 2칸
			var c: Vector2i
			match side:
				0: c = Vector2i(r.position.x + along + k, r.position.y)
				1: c = Vector2i(r.position.x + along + k, r.end.y - 1)
				2: c = Vector2i(r.position.x, r.position.y + along + k)
				3: c = Vector2i(r.end.x - 1, r.position.y + along + k)
			walls[c.y * size.x + c.x] = 0


static func _wall(walls: PackedByteArray, size: Vector2i, c: Vector2i) -> void:
	if c.x >= 0 and c.y >= 0 and c.x < size.x and c.y < size.y:
		walls[c.y * size.x + c.x] = 1


## 엄폐물·풀을 놓아도 되는 빈 칸: 건물 안과 바로 둘레(출입구 앞), 출발점·탈출 지점 둘레는 비워 둔다
static func _vacant(walls: PackedByteArray, size: Vector2i, c: Vector2i, rooms: Array[Rect2i], keep_clear: Array) -> bool:
	return Grid.at(walls, size, c) == Grid.OPEN and not _near_any(c, keep_clear, 4) and not rooms.any(func(o: Rect2i): return o.grow(1).has_point(c))


static func _put(walls: PackedByteArray, size: Vector2i, c: Vector2i, kind: int, rooms: Array[Rect2i], keep_clear: Array) -> void:
	if _vacant(walls, size, c, rooms, keep_clear):
		walls[c.y * size.x + c.x] = kind


## 놓을 자리 하나. 30번 안에 못 찾으면 마지막 자리 (안 되는 칸은 _put이 거른다)
static func _spot(walls: PackedByteArray, size: Vector2i, rng: RandomNumberGenerator, rooms: Array[Rect2i], keep_clear: Array) -> Vector2i:
	var c := Vector2i.ZERO
	for i in 30:
		c = Vector2i(rng.randi_range(2, size.x - 3), rng.randi_range(2, size.y - 3))
		if _vacant(walls, size, c, rooms, keep_clear):
			break
	return c


static func _clear(walls: PackedByteArray, size: Vector2i, center: Vector2i, radius: int) -> void:
	for y in range(center.y - radius, center.y + radius + 1):
		for x in range(center.x - radius, center.x + radius + 1):
			if x > 0 and y > 0 and x < size.x - 1 and y < size.y - 1:
				walls[y * size.x + x] = 0


static func _near_any(c: Vector2i, points: Array, dist: float) -> bool:
	return points.any(func(p: Vector2i): return c.distance_to(p) < dist)


## 출발점에서 걸어서 닿는 칸 집합으로 모든 목표가 닿는지 확인
static func _all_reachable(m: Dictionary) -> bool:
	var size: Vector2i = m.size
	var steps := hops(m.buildings, m.rows)
	var seen := PackedByteArray()
	seen.resize(size.x * size.y)
	var stack: Array[Vector2i] = [m.spawn]
	seen[m.spawn.y * size.x + m.spawn.x] = 1
	while not stack.is_empty():
		var c: Vector2i = stack.pop_back()
		for d in [Vector2i.LEFT, Vector2i.RIGHT, Vector2i.UP, Vector2i.DOWN, Vector2i(0, steps.get(c, 0))]:
			var n: Vector2i = c + d
			if (not Grid.is_wall(m.walls, size, n) or Grid.at(m.walls, size, n) == Grid.DOOR) and seen[n.y * size.x + n.x] == 0:
				seen[n.y * size.x + n.x] = 1
				stack.append(n)
	var targets: Array = m.extracts + m.crates.map(func(o): return o.cell) + m.enemies.map(func(o): return o.cell)
	return targets.all(func(c: Vector2i): return seen[c.y * size.x + c.x] == 1)
