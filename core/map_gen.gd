## 레이드 지도 생성 (시드 기반). 지도 데이터를 손으로 그리지 않고 maps.json의 범위 값으로 만든다.
## 결과: { size, rows, walls(Grid의 칸과 경계), spawn, extracts: [Vector2i], crates: [{cell, table}], enemies: [{cell, id}], npcs: [{cell, id}],
##   doors: [{cell, dir, key(빈 글자면 안 잠긴 방문), open}](cell의 dir 쪽 경계. 문짝은 cell 쪽으로 열린다),
##   buildings: [{rect, floors, stairs: [계단실 왼쪽 위 칸], lift: 엘리베이터 칸의 Rect2i (대형 건물만)}],
##   props: [{kind: 재질(data/props.json), rect}](낮은 엄폐물 가운데 콘크리트가 아닌 것, 격자 자리. 겹치면 앞의 것이 차지한다),
##   under: {} 또는 지하 시설 {depth: 지하의 층수, rooms, halls: 지하 1층의 [Rect2i], stairs: [{at: 계단실 왼쪽 위 칸, deep: 지하 몇 층까지}], bunkers: 여러 층짜리 [SiteMap의 bunker]} (모두 평면 자리) }
## 건물의 층은 같은 격자에 rows줄씩 아래로 이어 붙인다: 1층 (x, y)의 바로 위가 (x, y + rows). 층 사이가 모두 막혀 있어
## 시야·총알·연막·수색이 저절로 층마다 나뉜다. 지하(under)는 맨 끝에서부터 거꾸로다: 맨 끝 rows줄이 지하 1층, 그 앞이 지하 2층. 1층의 아래로 이어진다. 층을 잇는 것은 층계참(Grid.STEP)과 엘리베이터(core/lift.gd)뿐이고, 층을 넘는 거리는 RaidSim.flat으로 잰다.
## 플레이어 출발점에서 상자·탈출 지점·적 위치에 모두 걸어갈 수 있는 지도만 돌려준다 (잠긴 문은 열 수 있다고 본다).
extends RefCounted

const Grid = preload("res://core/grid.gd")

## 계단실: 가로 4 × 세로 5칸, 남쪽이 트여 있다. 서쪽 두 칸은 북쪽으로 반 층 오르고, 북쪽 두 줄(층계참)에서 동쪽으로 돌아,
## 동쪽 두 칸을 남쪽으로 반 층 더 오른다. 층마다 모양이 같아 몇 층이든 같은 자리에 쌓인다
const WELL := Vector2i(4, 5)
const BAY := 4          # 건물의 기본 칸(m). 건물 크기·방 폭·계단실 폭·창 간격이 모두 이 배수라 층끼리 줄이 맞는다
const LANDING := 2      # 층계참 줄 수
const RAMP_END := 1.0   # 거점의 곧은 계단 끝의 평평한 자리(m)
const CORRIDOR := 2     # 대형 건물의 복도 폭
const ROOM_DEPTH := 5   # 대형 건물의 방 깊이
const LIFT := Vector2i(BAY, 3)  # 대형 건물의 엘리베이터 칸. 문은 남쪽 가운데 2칸, 그 앞 두 줄은 복도로 트인 자리
const AJAR := 0.3       # 처음부터 열려 있는 방문의 비율
const PITCH := 0.35     # ∧자 지붕의 기울기와
const RISE := 2.4       # 용마루의 최대 높이 (m)
const SPIRE := 0.7      # 피라미드 지붕의 기울기
const NPC_NEAR := 14.0  # 말을 걸 수 있는 사람은 출발점에서 이 거리 안에 선다
const HATCH := Vector2i(4, 8)  # 지하로 내려가는 입구 건물
const OUTDOOR := ["", "wood", "sandbag", "wood"]  # 야외의 낮은 엄폐물에 차례로 섞는 재질 ("" = 콘크리트)
const ROOMS: Array[Vector2i] = [Vector2i(2, 2), Vector2i(3, 2), Vector2i(2, 3)]  # 작은 건물과 지하 방의 크기 (BAY 단위)
const SIDES: Array[Vector2i] = [Vector2i.UP, Vector2i.DOWN, Vector2i.LEFT, Vector2i.RIGHT]


## enemy_mult: 난이도의 적 수 배율
static func generate(map: Dictionary, rng: RandomNumberGenerator, enemy_mult := 1.0) -> Dictionary:
	var m := {}
	for attempt in 30:
		m = _try(map, rng, enemy_mult)
		if all_reachable(m) and m.npcs.size() == map.get("npcs", []).size():
			return m
	push_error("map_gen: 30번 시도해도 연결된 지도를 못 만듦 (%s)" % map.get("id"))
	return m


static func _try(map: Dictionary, rng: RandomNumberGenerator, enemy_mult: float) -> Dictionary:
	var ground := Vector2i(int(map.size[0]), int(map.size[1]))
	var size := Vector2i(ground.x, ground.y * (maxi(int(map.large.floors), 2) + int(map.has("under"))))
	var walls := PackedByteArray()
	walls.resize(size.x * size.y)
	for i in range(ground.x * ground.y, walls.size()):  # 위층은 건물 자리만 판다
		walls[i] = Grid.WALL

	# 출발점과 탈출 지점: 서로 다른 모서리
	var corners := [Vector2i(3, 3), Vector2i(ground.x - 4, 3), Vector2i(3, ground.y - 4), Vector2i(ground.x - 4, ground.y - 4)]
	var s := rng.randi_range(0, 3)
	var spawn: Vector2i = corners[s]
	var extracts := [corners[3 - s], corners[[1, 0, 3, 2][s]]]  # 대각선 반대편 + 옆 모서리

	var doors := []
	var props := []
	var under := _under(walls, size, ground, doors, props, rng.randi_range(int(map.under.stairs[0]), int(map.under.stairs[1])), rng) if map.has("under") else {}

	# 건물 자리: 지하 입구를 먼저, 그다음 큰 것부터. 서로 3칸, 지도 가장자리에서 4칸, 모서리(출발점·탈출 지점)에서 떨어뜨린다
	var buildings: Array = under.get("stairs", []).map(func(p): return {"kind": "hatch", "floors": 1, "rect": Rect2i(p.at, HATCH), "cellars": [p]})
	var plans := []
	for i in rng.randi_range(int(map.large.count[0]), int(map.large.count[1])):
		plans.append({"kind": "large", "floors": int(map.large.floors)})
	if map.has("vault"):
		plans.append({"kind": "vault", "floors": 1})
	var tall := rng.randi_range(int(map.two_story[0]), int(map.two_story[1]))
	for i in rng.randi_range(int(map.buildings[0]), int(map.buildings[1])):
		plans.append({"kind": "house", "floors": 2 if i < tall else 1})
	for b in plans:
		for attempt in 40:
			match b.kind:
				"large": b.rect = Rect2i(Vector2i.ZERO, Vector2i(rng.randi_range(int(map.large.length[0]) / BAY, int(map.large.length[1]) / BAY) * BAY, ROOM_DEPTH * 2 + CORRIDOR))
				"vault": b.rect = Rect2i(0, 0, 4, 4)
				_:  # 8×8, 12×8, (1층짜리만) 8×12
					b.rect = Rect2i(Vector2i.ZERO, ROOMS[rng.randi_range(0, 1 if b.floors > 1 else 2)] * BAY)
			b.rect.position = Vector2i(rng.randi_range(4, ground.x - b.rect.size.x - 4), rng.randi_range(4, ground.y - b.rect.size.y - 4))
			if not buildings.any(func(o): return o.rect.grow(3).intersects(b.rect)) and not corners.any(func(c): return b.rect.grow(4).has_point(c)):
				buildings.append(b)
				break

	var crates := []
	for b in buildings:
		b.stairs = []
		match b.kind:
			"large": _large(walls, size, ground.y, b, doors, rng)
			"vault": _vault(walls, size, b, map.vault, doors, crates, rng)
			"hatch": hatch(walls, size, ground.y, b)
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
				if OUTDOOR[i % OUTDOOR.size()] != "":
					props.append({"kind": OUTDOOR[i % OUTDOOR.size()], "rect": Rect2i(c + step * k, Vector2i.ONE)})
	for i in rng.randi_range(int(map.grass[0]), int(map.grass[1])):
		var c := _spot(walls, ground, rng, taken, corners)
		var r := rng.randf_range(1.5, 2.6)
		for y in range(-2, 3):
			for x in range(-2, 3):
				if Vector2(x, y).length() <= r and _vacant(walls, ground, c + Vector2i(x, y), taken, corners):
					Grid.put(walls, size, c + Vector2i(x, y), Grid.GRASS)

	# 상자: 방 안의 벽에 붙은 칸. 위층마다 하나는 꼭 두고, 나머지는 넓은 건물일수록 많이
	var doorway := {}  # 문 앞뒤 칸과 열린 문짝이 붙는 칸은 비워 둔다
	for d in doors:
		doorway[d.cell] = true
		doorway[d.cell + d.dir] = true
		doorway[d.cell + Vector2i(absi(d.dir.y), absi(d.dir.x))] = true
	var floors := []  # 건물의 층마다 상자를 놓을 수 있는 칸들
	var all := []
	for b in buildings:
		if not b.kind in ["vault", "hatch"]:
			for f in b.floors:
				var free := room_cells(walls, size, ground.y, b, f).filter(func(c): return not doorway.has(c))
				if f > 0:
					floors.append(free)
				all.append_array(free)
	for i in rng.randi_range(int(map.crate_count[0]), int(map.crate_count[1])):
		var from: Array = floors[i] if i < floors.size() else all
		var c: Vector2i = from[rng.randi_range(0, from.size() - 1)]
		if not crates.any(func(o): return o.cell == c):
			crates.append({"cell": c, "table": map.crate_tables[rng.randi_range(0, map.crate_tables.size() - 1)]})

	# 적: 넓이에 비례한 수만큼, 출발점에서 먼 빈 칸. 건물의 위층마다 한 명까지 먼저 둔다
	var enemies := []
	var density := rng.randf_range(float(map.enemy_per_1000_cells[0]), float(map.enemy_per_1000_cells[1])) * enemy_mult
	var count := maxi(1, roundi(ground.x * ground.y * density / 1000.0))
	var anywhere := func(i: int) -> Vector2i:
		if i >= floors.size():
			return Vector2i(rng.randi_range(1, ground.x - 2), rng.randi_range(1, ground.y - 2))
		return floors[i][rng.randi_range(0, floors[i].size() - 1)]
	var bad := func(c: Vector2i) -> bool:
		return Vector2i(c.x, c.y % ground.y).distance_to(spawn) < float(map.spawn_safe_radius) \
				or buildings.any(func(b): return (b.kind == "vault" and b.rect.has_point(c)) or in_well(b, Vector2i(c.x, c.y % ground.y)))
	post(map, walls, size, count, floors.size(), anywhere, bad, enemies, rng)
	if not under.is_empty():
		_stock_under(map, walls, size, under, doorway, crates, enemies, spawn, enemy_mult, rng)
		under.breakers = [_breaker(walls, size, ground.y, under, doorway, crates)]

	# 사람: 출발점 근처의 트인 땅. 둘레 두 칸이 비어 있어 얼굴 가까이 카메라가 들어간다
	var npcs := []
	var open := []
	for y in range(2, ground.y - 2):
		for x in range(2, ground.x - 2):
			var c := Vector2i(x, y)
			if c.distance_to(spawn) <= NPC_NEAR and _vacant(walls, ground, c, taken, corners) \
					and range(25).all(func(i): return walls[(y - 2 + i / 5) * size.x + x - 2 + i % 5] == 0):
				open.append(c)
	for id in map.get("npcs", []):
		if not open.is_empty():
			var c: Vector2i = open[rng.randi_range(0, open.size() - 1)]
			npcs.append({"cell": c, "id": id})
			open = open.filter(func(o): return o.distance_to(c) > 3.0)

	return {"size": size, "rows": ground.y, "walls": walls, "spawn": spawn, "extracts": extracts, "crates": crates, "enemies": enemies, "npcs": npcs,
		"doors": doors, "buildings": buildings, "under": under, "props": props}


# ---------- 건물 ----------

## 평면의 칸 c가 그 건물의 계단실이나 엘리베이터(문 앞까지)인지
static func in_well(b: Dictionary, c: Vector2i) -> bool:
	return Rect2i(b.get("lift", Rect2i()).position, Vector2i(BAY, ROOM_DEPTH) if b.has("lift") else Vector2i.ZERO).has_point(c) \
			or b.stairs.any(func(p): return Rect2i(p, WELL).has_point(c)) or b.get("cellars", []).any(func(s): return Rect2i(s.at, WELL).has_point(c))


## 지붕까지의 높이 (층 단위). 옥상(roof = "deck")이 있는 건물의 맨 위층은 지붕 위의 트인 층이고, 창고는 한 층의 벽이 여러 층 높이(high)다
static func covered(b: Dictionary) -> int:
	return b.get("high", b.floors - int(has_deck(b)))


## 옥상까지 친 높이 (층 단위)
static func tall(b: Dictionary) -> int:
	return maxi(b.floors, covered(b))


## 건물 b에서 높이 k층에 바닥판이나 지붕이 있는지. 높은 창고의 가운데 높이에는 없다
static func slab(b: Dictionary, k: int) -> bool:
	return k < b.floors or k == covered(b)


static func has_deck(b: Dictionary) -> bool:
	return b.get("roof", "") == "deck"


## 건물 b(없으면 빈 사전)의 story층이 하늘이 트인 옥상인지
static func on_deck(b: Dictionary, story: int) -> bool:
	return has_deck(b) and story == covered(b)


## 평지붕보다 솟은 높이 (m): ∧자 지붕(roof = "gable")은 긴 쪽을 따라 용마루가 있고, 피라미드("pyramid")는 가운데가 뾰족하다. at: 평면 자리
static func pitch(b: Dictionary, at: Vector2) -> float:
	var r := Rect2(b.rect)
	var off := ((at - r.get_center()) / (r.size / 2.0)).abs()
	var far: float = maxf(off.x, off.y) if b.get("roof", "") == "pyramid" else off.x if r.size.x <= r.size.y else off.y
	return ridge(b.rect, b.get("roof", "")) * maxf(0.0, 1.0 - far)


static func ridge(r: Rect2i, roof: String) -> float:
	return {"gable": minf(mini(r.size.x, r.size.y) / 2.0 * PITCH, RISE), "pyramid": mini(r.size.x, r.size.y) / 2.0 * SPIRE}.get(roof, 0.0)


## 격자에서 story층이 시작하는 자리 (-1 = 지하 1층)
static func origin(size: Vector2i, rows: int, story: int) -> Vector2i:
	return Vector2i(0, posmod(story * rows, size.y))


## story층 바닥의 높이 (m). 계단에서는 오르내린 만큼 더한다. at: 층을 뺀 평면 위치
static func height(layout: Dictionary, story: int, at: Vector2) -> float:
	for r in layout.get("ramps", []):  # 거점의 곧은 계단: 끝의 RAMP_END만큼은 평평하다
		var q := Rect2(r.rect)
		if q.has_point(at):
			var long: float = absf(q.size.dot(Vector2(r.dir)))
			var gone := long / 2.0 + (at - q.get_center()).dot(Vector2(r.dir))
			return r.rise * clampf(gone / (long - RAMP_END), 0.0, 1.0)
	for b in layout.get("buildings", []):
		for p in b.stairs:
			if story >= 0 and story < b.floors and Rect2(p, WELL).has_point(at):
				return _tread(p, 0, b.floors - 1, story, at)
	for s in wells(layout.get("under", {}), story):
		if Rect2(s.at, WELL).has_point(at):
			return _tread(s.at, -s.deep, -s.top, story, at)
	return story * Grid.STORY


## 지하의 계단 가운데 story층(0 = 1층, -1 = 지하 1층)에 서는 것들. 계단은 지하 top층(0 = 1층)에서 deep층까지만 잇는다
static func wells(under: Dictionary, story: int) -> Array:
	return under.get("stairs", []).filter(func(s): return s.top <= -story and s.deep >= -story)


## low층에서 high층까지 이어진 계단실 p의 story층 발판 높이
static func _tread(p: Vector2i, low: int, high: int, story: int, at: Vector2) -> float:
	var half := Grid.STORY / 2.0 * clampf((p.y + WELL.y - at.y) / (WELL.y - LANDING), 0.0, 1.0)
	if at.x >= p.x + WELL.x / 2.0:  # 동쪽 두 칸은 아래층에서 올라온 계단
		return story * Grid.STORY - (half if story > low else 0.0)
	return story * Grid.STORY + (half if story < high else 0.0)


## 대형 건물: 가운데 복도 양쪽으로 BAY 폭의 방이 늘어선다. 방 벽·방문·창·계단실·엘리베이터가 모든 층에서 같은 자리에 쌓인다.
## 1층 출입구는 복도 양 끝과 남쪽 로비
static func _large(walls: PackedByteArray, size: Vector2i, rows: int, b: Dictionary, doors: Array, rng: RandomNumberGenerator) -> void:
	var r: Rect2i = b.rect
	var bays := r.size.x / BAY
	var hall := r.position.y + ROOM_DEPTH  # 복도 첫 줄
	var well := rng.randi_range(1, 2)
	var wells := [well, bays - 1 - well]  # 계단실: 양 끝에서 같은 번째 칸
	b.stairs = wells.map(func(i): return r.position + Vector2i(i * BAY, 0))
	var lift := bays / 2  # 가운데 칸: 7칸 이상이면 계단실과 겹치지 않는다
	b.lift = Rect2i(r.position + Vector2i(lift * BAY, 0), LIFT)
	b.rooms = []
	var shafts := wells + [lift]
	var lobby := rng.randi_range(1, bays - 2)  # 1층 남쪽 방 하나는 앞뒤가 트인 로비
	var links := range(bays * 2).filter(func(_k): return rng.randf() < 0.2)  # 옆방으로 통하는 문이 있는 칸 (짝수 북쪽, 홀수 남쪽)
	for f in b.floors:
		var o := Vector2i(0, rows * f)
		shell(walls, size, Rect2i(r.position + o, r.size))
		for y in [hall, hall + CORRIDOR]:
			line(walls, size, Vector2i(r.position.x, y) + o, Vector2i.RIGHT, r.size.x)
		for i in bays:
			var x := r.position.x + i * BAY
			for south in [false, true]:
				if south and not (f == 0 and i == lobby) or not south and not i in shafts:
					b.rooms.append([f, Rect2i(x, hall + CORRIDOR if south else r.position.y, BAY, ROOM_DEPTH)])
				if not south and i in wells:
					stairwell(walls, size, Vector2i(x, r.position.y) + o, f, b.floors)
					continue
				if i > 0:
					line(walls, size, Vector2i(x, hall + CORRIDOR if south else r.position.y) + o, Vector2i.DOWN, ROOM_DEPTH)
					if i * 2 + int(south) in links and (south or not (i in shafts or i - 1 in shafts)):  # 바깥벽 쪽
						door(walls, size, doors, Vector2i(x, r.end.y - 2 if south else r.position.y + 1) + o, Vector2i.LEFT, rng)
				if south and f == 0 and i == lobby:
					line(walls, size, Vector2i(x, hall + CORRIDOR), Vector2i.RIGHT, BAY, Grid.OPEN)
					line(walls, size, Vector2i(x + 1, r.end.y), Vector2i.RIGHT, 2, Grid.OPEN)
				elif not south and i == lift:
					line(walls, size, Vector2i(x, b.lift.end.y) + o, Vector2i.RIGHT, BAY)
					line(walls, size, Vector2i(x + 1, b.lift.end.y) + o, Vector2i.RIGHT, 2, Grid.DOOR)
					line(walls, size, Vector2i(x, hall) + o, Vector2i.RIGHT, BAY, Grid.OPEN)
				else:
					door(walls, size, doors, Vector2i(x + 1, hall + CORRIDOR if south else hall - 1) + o, Vector2i.UP if south else Vector2i.DOWN, rng)
		if f == 0:
			for x in [r.position.x, r.end.x]:
				line(walls, size, Vector2i(x, hall), Vector2i.DOWN, CORRIDOR, Grid.OPEN)
		_windows(walls, size, b, o)


## 작은 건물: 출입구 두 곳, 긴 쪽을 나누는 칸막이 하나 (모든 층이 같은 자리). 2층이면 북쪽 모서리에 계단실
static func _house(walls: PackedByteArray, size: Vector2i, rows: int, b: Dictionary, doors: Array, rng: RandomNumberGenerator) -> void:
	var r: Rect2i = b.rect
	if b.floors > 1:
		b.stairs = [Vector2i(r.position.x if rng.randf() < 0.5 else r.end.x - WELL.x, r.position.y)]
	var split := rng.randi_range(1, maxi(r.size.x, r.size.y) / BAY - 1) * BAY
	var near := Vector2i(split, 0) if r.size.x >= r.size.y else Vector2i(0, split)
	b.rooms = []
	for f in b.floors:
		b.rooms.append_array([[f, Rect2i(r.position, Vector2i(split, r.size.y) if near.y == 0 else Vector2i(r.size.x, split))], [f, Rect2i(r.position + near, r.size - near)]])
		var o := Vector2i(0, rows * f)
		shell(walls, size, Rect2i(r.position + o, r.size))
		if r.size.x >= r.size.y:
			line(walls, size, r.position + o + Vector2i(split, 0), Vector2i.DOWN, r.size.y)
			door(walls, size, doors, Vector2i(r.position.x + split, r.end.y - 2) + o, Vector2i.LEFT, rng)  # 계단실에서 먼 남쪽
		else:
			line(walls, size, r.position + o + Vector2i(0, split), Vector2i.RIGHT, r.size.x)
			door(walls, size, doors, Vector2i(r.end.x - 2, r.position.y + split) + o, Vector2i.UP, rng)
		for p in b.stairs:
			stairwell(walls, size, p + o, f, b.floors)
		if f == 0:
			var sides := SIDES.duplicate()
			for i in 2:
				var dir: Vector2i = sides.pop_at(rng.randi_range(0, sides.size() - 1))
				var row := face(r, dir)
				var spots := range(1, row.size(), BAY).filter(func(k): return not in_well(b, row[k]))
				var k: int = spots[rng.randi_range(0, spots.size() - 1)]
				for c in [row[k], row[k + 1]]:
					Grid.put_side(walls, size, c, dir, Grid.OPEN)
		_windows(walls, size, b, o)


## 바깥벽의 BAY마다 가운데 두 칸에 창: 어느 건물이든 크기와 간격이 같고 위아래 층이 줄을 맞춘다. 출입구와 계단실은 비운다
static func _windows(walls: PackedByteArray, size: Vector2i, b: Dictionary, o: Vector2i) -> void:
	for dir in SIDES:
		var row := face(b.rect, dir)
		for k in row.size():
			if k % BAY in [1, 2] and not in_well(b, row[k]) and Grid.side(walls, size, row[k] + o, dir) == Grid.WALL:
				Grid.put_side(walls, size, row[k] + o, dir, Grid.WINDOW)


## 건물의 dir 쪽 바깥벽에 붙은 칸들
static func face(r: Rect2i, dir: Vector2i) -> Array:
	var first := Vector2i(r.end.x - 1 if dir.x > 0 else r.position.x, r.end.y - 1 if dir.y > 0 else r.position.y)
	return range(r.size.x if dir.x == 0 else r.size.y).map(func(k): return first + Vector2i(absi(dir.y), absi(dir.x)) * k)


## 여닫는 문 하나. 양옆에 벽이 한 칸 이상 있는 자리에 낸다. 문짝은 cell 쪽으로 열려 동쪽(가로 벽)이나 남쪽(세로 벽) 벽에 붙는다. key가 있으면 잠겨 있고, 없으면 가끔 처음부터 열려 있다
static func door(walls: PackedByteArray, size: Vector2i, doors: Array, cell: Vector2i, dir: Vector2i, rng: RandomNumberGenerator, key := "") -> void:
	var open := key == "" and rng.randf() < AJAR
	doors.append({"cell": cell, "dir": dir, "key": key, "open": open})
	Grid.put_side(walls, size, cell, dir, Grid.OPEN if open else Grid.DOOR)


## 잠긴 방: 4×4 방, 한 면에 문 한 칸, 맞은편 모서리에 좋은 상자 둘
static func _vault(walls: PackedByteArray, size: Vector2i, b: Dictionary, vault: Dictionary, doors: Array, crates: Array, rng: RandomNumberGenerator) -> void:
	var r: Rect2i = b.rect
	shell(walls, size, r)
	var dir: Vector2i = [Vector2i.LEFT, Vector2i.RIGHT, Vector2i.UP, Vector2i.DOWN][rng.randi_range(0, 3)]
	var along := Vector2i(absi(dir.y), absi(dir.x))
	var near := r.position + (dir + Vector2i.ONE).clampi(0, 1) * 3 * dir.abs()  # 문이 있는 쪽 첫 칸
	var far := r.position + (-dir + Vector2i.ONE).clampi(0, 1) * 3 * dir.abs()
	door(walls, size, doors, near + along * rng.randi_range(1, 2), dir, rng, vault.key)
	for k in [0, 3]:
		crates.append({"cell": far + along * k, "table": vault.table})


## 지하 입구: 북쪽은 내려가는 계단실, 남쪽은 트인 현관
static func hatch(walls: PackedByteArray, size: Vector2i, rows: int, b: Dictionary) -> void:
	var r: Rect2i = b.rect
	shell(walls, size, r)
	shaft(walls, size, rows, b.cellars[0])
	line(walls, size, Vector2i(r.position.x + 1, r.end.y), Vector2i.RIGHT, 2, Grid.OPEN)
	_windows(walls, size, b, Vector2i.ZERO)


# ---------- 지하 ----------

## 지하 top층(0 = 1층)에서 deep층까지 같은 자리에 쌓인 계단실. 층 사이가 벽이라 위아래가 보이지 않는다. 층마다 남쪽이 복도나 방으로 트인다
static func shaft(walls: PackedByteArray, size: Vector2i, rows: int, s: Dictionary) -> void:
	for k in s.deep - s.top + 1:  # 0 = 맨 아래층
		var p: Vector2i = s.at + origin(size, rows, k - s.deep)
		shell(walls, size, Rect2i(p, WELL))
		stairwell(walls, size, p, k, s.deep - s.top + 1, false)


## 지하 시설을 맨 끝 rows줄에 판다. 넓은 가로 복도와 좁은 세로 복도가 고리를 이루고 방이 복도 양옆에 붙는다. 계단은 가로 복도의 북쪽으로 난다.
## 파지 않은 칸은 빈 곳(Grid.WALL)으로 남는다
static func _under(walls: PackedByteArray, size: Vector2i, ground: Vector2i, doors: Array, props: Array, stair_count: int, rng: RandomNumberGenerator) -> Dictionary:
	var o := Vector2i(0, size.y - ground.y)
	var xs := [rng.randi_range(3, 5) * BAY]
	for i in 2:
		xs.append(xs[-1] + rng.randi_range(5, 6) * BAY)
	var ys := [rng.randi_range(4, 5) * BAY]
	ys.append(ys[0] + rng.randi_range(5, 7) * BAY)
	var halls := []
	for y in ys:
		for i in 2:
			halls.append(Rect2i(xs[i], y, xs[i + 1] - xs[i] + CORRIDOR, BAY))
	for x in xs:
		halls.append(Rect2i(x, ys[0], CORRIDOR, ys[1] - ys[0] + BAY))
	halls.remove_at(rng.randi_range(0, halls.size() - 1))  # 하나를 빼도 끊기지 않는다

	var taken := halls.duplicate()
	var wide := halls.filter(func(h): return h.size.y == BAY)
	var stairs := []
	var left := wide.duplicate()  # 계단은 복도마다 하나까지
	for i in stair_count:
		var h: Rect2i = left.pop_at(rng.randi_range(0, left.size() - 1))
		var p := h.position + Vector2i(rng.randi_range(1, h.size.x / BAY - 2) * BAY, -WELL.y)
		stairs.append({"at": p, "top": 0, "deep": 1})
		taken.append(Rect2i(p, WELL))
	dig(walls, size, o, halls)

	var rooms := []
	for h in halls:
		var across: bool = h.size.y == BAY
		for far in 2:  # 복도의 북쪽·서쪽, 남쪽·동쪽
			var at := 0
			while at + 2 * BAY <= (h.size.x if across else h.size.y):
				var s: Vector2i = ROOMS[rng.randi_range(0, ROOMS.size() - 1)] * BAY
				var r := Rect2i(h.position + (Vector2i(at, h.size.y if far else -s.y) if across else Vector2i(h.size.x if far else -s.x, at)), s)
				if rng.randf() < 0.5 or not Rect2i(Vector2i.ZERO, ground).grow(-2).encloses(r) or taken.any(func(q): return q.intersects(r)):
					at += BAY
					continue
				taken.append(r)
				rooms.append(r)
				shell(walls, size, Rect2i(r.position + o, s))
				var dir := (Vector2i.DOWN if across else Vector2i.RIGHT) * (-1 if far else 1)
				door(walls, size, doors, r.position + o + dir.max(Vector2i.ZERO) * (s - Vector2i.ONE) + (Vector2i.RIGHT if across else Vector2i.DOWN), dir, rng)
				at += s.x if across else s.y

	for a in rooms + wide:  # 낮은 엄폐물: 벽에서 떨어뜨려 길을 막지 않고, 계단 앞은 비운다
		var inner: Rect2i = a.grow(-1 if a in wide else -2)
		for i in rng.randi_range(1, 2):
			var c := inner.position + Vector2i(rng.randi_range(0, inner.size.x - 1), rng.randi_range(0, inner.size.y - 1))
			for k in 2:
				if inner.has_point(c + Vector2i(k, 0)) and Grid.at(walls, size, c + Vector2i(k, 0) + o) == Grid.OPEN and not stairs.any(func(s): return Rect2i(s.at, WELL).grow(3).has_point(c + Vector2i(k, 0))):
					Grid.put(walls, size, c + Vector2i(k, 0) + o, Grid.COVER)
					if a in rooms:  # 방에는 나무 상자, 복도에는 콘크리트
						props.append({"kind": "wood", "rect": Rect2i(c + Vector2i(k, 0) + o, Vector2i.ONE)})

	return {"depth": 1, "rooms": rooms, "halls": halls, "digs": [rooms + halls], "tunnels": [{"halls": halls, "rooms": rooms}], "stairs": stairs, "bunkers": []}  # digs: 지하층마다 판 자리들


## 지하층의 복도를 판다. o: 그 층의 첫 줄
static func dig(walls: PackedByteArray, size: Vector2i, o: Vector2i, halls: Array) -> void:
	for h in halls:
		shell(walls, size, Rect2i(h.position + o, h.size))
	for h in halls:  # 복도끼리 만나는 자리는 튼다
		for k in h.get_area():
			var c: Vector2i = h.position + Vector2i(k % h.size.x, k / h.size.x)
			for dir in SIDES:
				if halls.any(func(q): return q.has_point(c + dir)):
					Grid.put_side(walls, size, c + o, dir, Grid.OPEN)


## 지하 story층에서 파지 않은 빈 곳인 칸들 {평면 칸: true}. 계단 밑의 막힌 칸과 선반이 선 칸은 빈 곳이 아니다
static func voids(walls: PackedByteArray, size: Vector2i, rows: int, under: Dictionary, story: int) -> Dictionary:
	var out := {}
	var from := origin(size, rows, story).y * size.x
	for i in rows * size.x:
		if walls[from + i] & 3 == Grid.WALL:
			out[Vector2i(i % size.x, i / size.x)] = true
	var filled: Array = wells(under, story).map(func(s): return Rect2i(s.at, WELL))
	for b in under.bunkers + under.get("tunnels", []):
		filled.append_array(b.get("goods", []).filter(func(g): return g.story == story).map(func(g): return g.rect))
	for r in filled:
		for i in r.get_area():
			out.erase(r.position + Vector2i(i % r.size.x, i / r.size.x))
	return out


## 지하의 차단기: 첫 방의 북쪽 벽에 붙은 빈 칸
static func _breaker(walls: PackedByteArray, size: Vector2i, rows: int, under: Dictionary, doorway: Dictionary, crates: Array) -> Vector2i:
	for r in under.rooms + under.halls:
		for c in face(Rect2i(r.position + origin(size, rows, -1), r.size), Vector2i.UP):
			if Grid.at(walls, size, c) == Grid.OPEN and Grid.side(walls, size, c, Vector2i.UP) == Grid.WALL and not doorway.has(c) and not crates.any(func(k): return k.cell == c):
				return c
	return under.rooms[0].position + origin(size, rows, -1)


## 지하의 상자(방의 벽 쪽 칸)와 적(계단에서 떨어진 방과 복도)
static func _stock_under(map: Dictionary, walls: PackedByteArray, size: Vector2i, under: Dictionary, doorway: Dictionary, crates: Array, enemies: Array, spawn: Vector2i, enemy_mult: float, rng: RandomNumberGenerator) -> void:
	var o := Vector2i(0, size.y - int(map.size[1]))
	for i in rng.randi_range(int(map.under.crates[0]), int(map.under.crates[1])):
		var r: Rect2i = under.rooms[rng.randi_range(0, under.rooms.size() - 1)]
		var row := face(Rect2i(r.position + o, r.size), SIDES[rng.randi_range(0, 3)])
		var c: Vector2i = row[rng.randi_range(0, row.size() - 1)]
		if not doorway.has(c) and not crates.any(func(k): return k.cell == c):
			crates.append({"cell": c, "table": map.under.crate_tables[rng.randi_range(0, map.under.crate_tables.size() - 1)]})
	var areas: Array = under.rooms + under.halls
	var inside := func(_i: int) -> Vector2i:
		var a: Rect2i = areas[rng.randi_range(0, areas.size() - 1)]
		return o + a.position + Vector2i(rng.randi_range(0, a.size.x - 1), rng.randi_range(0, a.size.y - 1))
	var bad := func(c: Vector2i) -> bool:
		return (c - o).distance_to(spawn) < float(map.spawn_safe_radius) or under.stairs.any(func(s): return Rect2i(s.at, WELL).grow(6).has_point(c - o))
	post(map, walls, size, maxi(1, roundi(rng.randi_range(int(map.under.enemies[0]), int(map.under.enemies[1])) * enemy_mult)), 0, inside, bad, enemies, rng)


## 적 count명을 둔다. squad.share까지는 2~3명씩 한 무리로, 나머지는 혼자. 처음 alone번은 늘 혼자다. 무리끼리는 enemy_spacing 이상 떨어진다
## (가까우면 한 번 교전에 총소리를 듣고 줄줄이 몰려온다). spot(i): i번째로 시도할 칸, bad(c): 두면 안 되는 칸
static func post(map: Dictionary, walls: PackedByteArray, size: Vector2i, count: int, alone: int, spot: Callable, bad: Callable, enemies: Array, rng: RandomNumberGenerator) -> void:
	var left := count
	var grouped := 0
	for i in count * 30:
		if left <= 0:
			break
		var c: Vector2i = spot.call(i)
		var taken := func(at: Vector2i) -> bool:
			return bad.call(at) or enemies.any(func(e): return e.cell.distance_to(at) < float(map.enemy_spacing))
		if Grid.is_wall(walls, size, c) or taken.call(c):
			continue
		var cells: Array[Vector2i] = [c]
		if i >= alone and grouped < count * float(map.squad.share):
			var beside := _beside(walls, size, c, int(map.squad.radius)).filter(func(at): return not taken.call(at))
			for k in mini(rng.randi_range(int(map.squad.size[0]), int(map.squad.size[1])), left) - 1:
				if not beside.is_empty():
					cells.append(beside.pop_at(rng.randi_range(0, beside.size() - 1)))
			grouped += cells.size() if cells.size() > 1 else 0
		var id: int = enemies[-1].squad + 1 if not enemies.is_empty() else 0
		for at in cells:
			enemies.append({"cell": at, "id": map.enemies[rng.randi_range(0, map.enemies.size() - 1)], "squad": id})
		left -= cells.size()


## c에서 벽이나 문, 계단을 지나지 않고 steps걸음 안에 닿는 칸들 (c는 뺀다)
static func _beside(walls: PackedByteArray, size: Vector2i, c: Vector2i, steps: int) -> Array[Vector2i]:
	var out: Array[Vector2i] = [c]
	var from := 0
	for s in steps:
		var till := out.size()
		for i in range(from, till):
			for dir in SIDES:
				if Grid.side(walls, size, out[i], dir) == Grid.OPEN and not Grid.is_wall(walls, size, out[i] + dir) and not out[i] + dir in out:
					out.append(out[i] + dir)
		from = till
	return out.slice(1)


## 바깥벽(옥상이면 난간)을 두르고 안을 비운다
static func shell(walls: PackedByteArray, size: Vector2i, r: Rect2i, kind := Grid.WALL) -> void:
	for y in range(r.position.y, r.end.y):
		for x in range(r.position.x, r.end.x):
			Grid.put(walls, size, Vector2i(x, y), Grid.OPEN)
	outline(walls, size, r, kind)


static func outline(walls: PackedByteArray, size: Vector2i, r: Rect2i, kind := Grid.WALL) -> void:
	line(walls, size, r.position, Vector2i.RIGHT, r.size.x, kind)
	line(walls, size, Vector2i(r.position.x, r.end.y), Vector2i.RIGHT, r.size.x, kind)
	line(walls, size, r.position, Vector2i.DOWN, r.size.y, kind)
	line(walls, size, Vector2i(r.end.x, r.position.y), Vector2i.DOWN, r.size.y, kind)


## 칸 c의 왼쪽 위 모서리에서 dir(오른쪽이나 아래)로 n칸 길이의 벽. 얇은 벽(THIN)은 이미 선 벽을 바꾸지 않는다
static func line(walls: PackedByteArray, size: Vector2i, c: Vector2i, dir: Vector2i, n: int, kind := Grid.WALL) -> void:
	var side := Vector2i.UP if dir.x > 0 else Vector2i.LEFT
	for k in n:
		if kind != Grid.THIN or Grid.side(walls, size, c + dir * k, side) == Grid.OPEN:
			Grid.put_side(walls, size, c + dir * k, side, kind)


## 계단실 한 층. p: 그 층의 왼쪽 위 칸 (WELL 참고). open: 오르는 계단과 내려가는 계단 사이가 난간이라 위아래층이 보인다 (Heights.ray). 지하로 가는 계단은 벽으로 막는다
static func stairwell(walls: PackedByteArray, size: Vector2i, p: Vector2i, story: int, floors: int, open := true) -> void:
	line(walls, size, p, Vector2i.DOWN, WELL.y)
	line(walls, size, p + Vector2i(WELL.x, 0), Vector2i.DOWN, WELL.y)
	line(walls, size, p + Vector2i(0, WELL.y), Vector2i.RIGHT, WELL.x, Grid.OPEN)
	line(walls, size, p + Vector2i(WELL.x / 2, 0), Vector2i.DOWN, LANDING, Grid.STEP)
	line(walls, size, p + Vector2i(WELL.x / 2, LANDING), Vector2i.DOWN, WELL.y - LANDING, Grid.COVER if open else Grid.WALL)
	if story == 0:  # 1층의 동쪽 줄은 2층으로 오르는 계단의 아래: 막혀 있다
		for y in range(LANDING, WELL.y):
			for x in range(WELL.x / 2, WELL.x):
				Grid.put(walls, size, p + Vector2i(x, y), Grid.WALL)
	if story == floors - 1:  # 맨 위층의 서쪽 줄은 오를 곳이 없다: 아래층 계단이 내려다보이게 뚫려 있고, 지하로 가는 계단에는 바닥을 깔고 층계참 위에 난간을 친다
		if open:
			for i in (WELL.y - LANDING) * WELL.x / 2:
				Grid.put(walls, size, p + Vector2i(i % (WELL.x / 2), LANDING + i / (WELL.x / 2)), Grid.COVER)
		else:
			line(walls, size, p + Vector2i(0, LANDING), Vector2i.RIGHT, WELL.x / 2, Grid.COVER)


## 상자를 놓을 만한 칸: 방 안의 벽에 붙은 자리 (복도와 계단실은 비워 둔다)
static func room_cells(walls: PackedByteArray, size: Vector2i, rows: int, b: Dictionary, story: int) -> Array:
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


## 등을 달 구역들 [{kind: room(방)|hall(복도와 나머지)|bunker(벙커와 지하의 방)|tunnel(지하의 복도), row(격자의 몇째 층), layers(그 등이 밝히는 층들), parts(차지한 자리들), cut(그 가운데 빠지는 자리: 다른 방, 계단실)}]
static func zones(layout: Dictionary) -> Array:
	var out := []
	var all: int = layout.size.y / layout.rows
	for b in layout.buildings.filter(func(o): return o.kind != "hatch") + layout.under.get("bunkers", []):
		for f in range(b.get("low", 0), b.floors):
			if on_deck(b, f):
				continue
			var at := {"row": posmod(f, all), "layers": [posmod(f, all)] if f < 0 else range(f, maxi(f + 1, b.get("high", 0) if f == b.floors - 1 else 0))}
			var cut: Array = (b.stairs + b.get("cellars", []).map(func(s): return s.at)).map(func(p): return Rect2i(p, WELL)) + ([b.lift] if b.has("lift") else [])
			var rooms: Array = b.get("rooms", []).filter(func(r): return r[0] == f).map(func(r): return r[1])
			for r in rooms:
				out.append(at.merged({"kind": "room" if f >= 0 else "bunker", "parts": [r], "cut": cut}))
			out.append(at.merged({"kind": "hall" if f >= 0 else "bunker", "parts": [b.rect], "cut": cut + rooms}))
	for k in layout.under.get("depth", 0):
		var at := {"row": all - 1 - k, "layers": [all - 1 - k], "cut": wells(layout.under, -1 - k).map(func(s): return Rect2i(s.at, WELL))}
		out.append(at.merged({"kind": "tunnel", "parts": layout.under.tunnels[k].halls}))
		for r in layout.under.tunnels[k].rooms:
			out.append(at.merged({"kind": "bunker", "parts": [r]}))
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
static func all_reachable(m: Dictionary) -> bool:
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
	var targets: Array = m.extracts + m.crates.map(func(o): return o.cell) + m.enemies.map(func(o): return o.cell) + m.npcs.map(func(o): return o.cell)
	return targets.all(func(c: Vector2i): return seen[c.y * size.x + c.x] == 1)
