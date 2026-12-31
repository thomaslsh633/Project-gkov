## 도면(data/sites.json)대로 세우는 대형 맵. MapGen.generate와 같은 모양의 배치에 scenery(도로·철길·마당처럼 바닥에 그리는 것)를 더해 돌려준다.
## 건물, 방, 길, 나무의 자리는 늘 같고, 출발 자리·상자·적·엄폐물·풀숲·처음부터 열린 문은 시드마다 다르다.
extends RefCounted

const Grid = preload("res://core/grid.gd")
const MapGen = preload("res://core/map_gen.gd")

const SIDE := {"N": Vector2i.UP, "S": Vector2i.DOWN, "W": Vector2i.LEFT, "E": Vector2i.RIGHT}
const RAIL_WIDTH := 3.0   # 철길의 자갈 폭 (m)
const TANK := 3.0         # 연료 탱크와
const CHIMNEY := 1.5      # 굴뚝과
const TOWER := 1.5        # 급수탑의 반지름 (m)
const TREE_SEED := 4
const TREE_AREA := 60.0   # 숲과 잔디밭의 이 넓이(㎡)마다 나무를 한 번 심어 본다
const TREE_GAP := 4.0     # 나무끼리, 나무와 길·건물 사이 (m)
const KEEP_CLEAR := 8.0   # 출발·탈출 자리 둘레는 비워 둔다 (m)
const HIGHEST := 3        # 적은 처음에 이 층까지만 선다: 땅에서 올려 쏠 수 있는 높이(rules.controls.aim_up)
const AROUND := 12        # 적은 건물 안이나 이 거리(m) 안의 둘레에 선다


static func build(site: Dictionary, map: Dictionary, rng: RandomNumberGenerator, enemy_mult := 1.0) -> Dictionary:
	var ground := Vector2i(int(site.size[0]), int(site.size[1]))
	var buildings := []
	for b in site.buildings:
		for p in b.parts:
			var at := _cell(b.at) + _cell(p.area)
			buildings.append({"kind": "site", "name": p.get("name", b.name), "rect": Rect2i(at, _rect(p.area).size), "roof": p.get("roof", ""), "floors": int(p.floors) + int(p.get("roof", "") == "deck"), "stairs": p.get("stairs", []).map(func(s): return at + _cell(s)),
				"doors": p.doors, "blind": b.get("blind", false), "plan": p.plan, "goods": _goods(at, p.plan)})
	var stories: int = buildings.reduce(func(n, b): return maxi(n, b.floors), 1)
	var size := Vector2i(ground.x, ground.y * (stories + int(site.has("under"))))
	var walls := PackedByteArray()
	walls.resize(size.x * size.y)
	for i in range(ground.x * ground.y, walls.size()):
		walls[i] = Grid.WALL
	var doors := []
	_raise(walls, size, ground.y, buildings, doors, rng)
	var under := {}
	var houses := buildings.duplicate()  # 지하도 입구를 뺀 건물
	if site.has("under"):
		under = _tunnel(walls, size, Vector2i(0, ground.y * stories), site.under, doors, rng)
		for p in under.stairs:
			buildings.append({"kind": "hatch", "name": "지하도 입구", "rect": Rect2i(p, MapGen.HATCH), "floors": 1})
			MapGen.hatch(walls, size, buildings[-1])

	var ways := []  # 바닥의 띠 {kind, width, line}. 나무와 엄폐물은 이것을 비켜 선다
	for r in site.roads:
		ways.append({"kind": "road", "width": float(r.width), "line": smooth(r.points)})
	for l in site.rails:
		ways.append({"kind": "rail", "width": RAIL_WIDTH, "line": smooth(l)})
	for l in site.paths:
		ways.append({"kind": "path", "width": 2.0, "line": _points(l)})
	var exits: Array = site.exits.map(_cell)
	var drums := []  # 둥근 것 [가운데, 반지름, 종류]
	for k in [["tanks", TANK], ["chimneys", CHIMNEY], ["towers", TOWER]]:
		drums.append_array(Array(_points(site[k[0]])).map(func(p): return [p, k[1], k[0]]))
	for d in drums:
		_disc(walls, size, d[0], d[1], Grid.WALL)
	var stands: Array = site.stands.map(_rect)
	for r in stands:
		for i in r.get_area():
			Grid.put(walls, size, r.position + Vector2i(i % r.size.x, i / r.size.x), Grid.COVER)
	var solid: Array[Rect2i] = []  # 나무와 엄폐물이 피하는 자리
	solid.assign(buildings.map(func(b): return b.rect) + stands + drums.map(func(d): return Rect2i(Rect2(d[0], Vector2.ZERO).grow(d[1]))))
	for h in site.helipads:
		solid.append(Rect2i(Rect2(h[0], h[1], 0, 0).grow(h[2])))
	var trees := _trees(site.groves + site.lawns, ways, solid, exits)
	for c in trees:
		Grid.put(walls, size, c, Grid.COVER)

	var spawn: Vector2i = exits[rng.randi_range(0, exits.size() - 1)]
	exits.sort_custom(func(a, b): return a.distance_to(spawn) < b.distance_to(spawn))
	_scatter(walls, size, ground, map, ways, solid, exits, rng)

	var crates := []
	var stock := _stock(walls, size, ground.y, houses, doors, site.get("under", {}).get("rooms", []))
	for i in rng.randi_range(int(map.crate_count[0]), int(map.crate_count[1])):
		var room: Array = stock[rng.randi_range(0, stock.size() - 1)]
		var c: Vector2i = room[1][rng.randi_range(0, room[1].size() - 1)]
		if not crates.any(func(o): return o.cell == c):
			crates.append({"cell": c, "table": room[0]})

	var enemies := []
	var density := rng.randf_range(float(map.enemy_per_1000_cells[0]), float(map.enemy_per_1000_cells[1])) * enemy_mult
	var spot := func(_i: int) -> Vector2i:
		var pick := rng.randi_range(0, houses.size() + under.get("halls", []).size() - 1)
		if pick >= houses.size():
			var h: Rect2i = under.halls[pick - houses.size()]
			return h.position + Vector2i(rng.randi_range(0, h.size.x - 1), rng.randi_range(0, h.size.y - 1) + ground.y * stories)
		var b: Dictionary = houses[pick]
		var story := rng.randi_range(0, mini(b.floors, HIGHEST) - 1)
		var r: Rect2i = b.rect if story > 0 else b.rect.grow(AROUND).intersection(Rect2i(Vector2i.ZERO, ground).grow(-1))
		return r.position + Vector2i(rng.randi_range(0, r.size.x - 1), rng.randi_range(0, r.size.y - 1) + ground.y * story)
	var bad := func(c: Vector2i) -> bool:
		var flat := Vector2i(c.x, c.y % ground.y)
		return flat.distance_to(spawn) < float(map.spawn_safe_radius) or buildings.any(func(b): return MapGen.in_well(b, flat)) \
				or c.y >= ground.y * stories and under.stairs.any(func(p): return Rect2i(p, MapGen.WELL).grow(6).has_point(flat))
	MapGen.post(map, walls, size, maxi(1, roundi(ground.x * ground.y * density / 1000.0)), 0, spot, bad, enemies, rng)

	return {"size": size, "rows": ground.y, "walls": walls, "spawn": spawn, "extracts": exits.slice(2), "crates": crates, "enemies": enemies, "npcs": [], "doors": doors, "buildings": buildings, "under": under,  # 가장 가까운 길 끝으로는 못 나간다
		"scenery": {"ways": ways, "yards": site.yards.map(func(y): return {"area": _points(y.area), "grass": y.get("grass", false), "marks": y.get("marks", false)}), "lawns": site.lawns.map(_points), "helipads": site.helipads, "drums": drums, "trees": trees}}


## 꺾인 선을 둥글게: 모퉁이를 세 번 깎는다
static func smooth(points: Array) -> PackedVector2Array:
	var line := _points(points)
	for k in 3:
		var next := PackedVector2Array([line[0]])
		for i in line.size() - 1:
			next.append_array([line[i].lerp(line[i + 1], 0.25), line[i].lerp(line[i + 1], 0.75)])
		next.append(line[-1])
		line = next
	return line


## 건물의 벽, 방, 계단, 선반, 출입구, 창
static func _raise(walls: PackedByteArray, size: Vector2i, rows: int, buildings: Array, doors: Array, rng: RandomNumberGenerator) -> void:
	for b in buildings.filter(MapGen.has_deck):  # 옥상의 난간을 먼저: 더 높은 이웃과 맞닿은 자리는 그 벽이 남는다
		MapGen.shell(walls, size, Rect2i(b.rect.position + Vector2i(0, rows * MapGen.covered(b)), b.rect.size), Grid.COVER)
	for b in buildings:  # 이웃과 맞닿은 벽을 다시 막지 않게 껍데기를 먼저 모두 세운다
		for f in MapGen.covered(b):
			MapGen.shell(walls, size, Rect2i(b.rect.position + Vector2i(0, rows * f), b.rect.size))
	for b in buildings:
		for p in b.plan:
			for f in p.floors:
				var at: Vector2i = b.rect.position + Vector2i(0, rows * (int(f) - 1))
				var rooms: Array = p.get("rooms", [])
				for r in rooms:
					MapGen.outline(walls, size, Rect2i(at + _cell(r.area), _rect(r.area).size))
				for r in rooms:
					_gaps(walls, size, Rect2i(at + _cell(r.area), _rect(r.area).size), r.doors, doors, rng)
		for f in b.floors:
			var o := Vector2i(0, rows * f)
			for s in b.stairs:
				MapGen.stairwell(walls, size, s + o, f, b.floors)
				MapGen.line(walls, size, s + o, Vector2i.RIGHT, MapGen.WELL.x)  # 건물 한가운데의 계단실과 옥상의 계단탑도 북쪽이 막힌다
			_gaps(walls, size, Rect2i(b.rect.position + o, b.rect.size), b.doors.filter(func(d): return f + 1.0 in d.get("floors", [1.0])), doors, rng)
		for g in b.goods:
			for i in g.rect.get_area():
				Grid.put(walls, size, g.rect.position + Vector2i(i % g.rect.size.x, i / g.rect.size.x + rows * g.story), Grid.WALL if g.tall else Grid.COVER)
	for b in buildings:
		if not b.blind:
			_windows(walls, size, rows, b, buildings)


## 벽 r에 낸 구멍: 면마다 count개를 고르게. 폭 1은 여닫는 문, 그보다 넓으면 트인 자리
static func _gaps(walls: PackedByteArray, size: Vector2i, r: Rect2i, holes: Array, doors: Array, rng: RandomNumberGenerator) -> void:
	for d in holes:
		var row := MapGen.face(r, SIDE[d.side])
		for i in int(d.count):
			var from := roundi(row.size() * (2 * i + 1) / (2.0 * d.count) - d.width / 2.0)
			if d.width == 1:
				MapGen.door(walls, size, doors, row[from], SIDE[d.side], rng)
				continue
			for c in row.slice(from, from + int(d.width)):
				Grid.put_side(walls, size, c, SIDE[d.side], Grid.OPEN)


## 창: 어느 층이나 BAY마다 가운데 두 칸. 출입구, 계단실, 옆 건물에 붙은 자리와 안쪽 벽이 가운데에 닿는 자리에는 없다
static func _windows(walls: PackedByteArray, size: Vector2i, rows: int, b: Dictionary, buildings: Array) -> void:
	for dir in MapGen.SIDES:
		var row := MapGen.face(b.rect, dir)
		for k in range(0, row.size(), MapGen.BAY):
			var bay := row.slice(k, k + MapGen.BAY)
			var next: Array = buildings.filter(func(o): return bay.any(func(c): return o.rect.has_point(c + dir)))
			for f in MapGen.covered(b):
				var o := Vector2i(0, rows * f)
				if bay.all(func(c): return Grid.side(walls, size, c + o, dir) == Grid.WALL and not MapGen.in_well(b, c)) \
						and Grid.side(walls, size, bay[1] + o, bay[2] - bay[1]) == Grid.OPEN and not next.any(func(n): return MapGen.covered(n) > f):
					for c in [bay[1], bay[2]]:
						Grid.put_side(walls, size, c + o, dir, Grid.WINDOW)


## 지하도: 복도, 땅 위의 입구로 오르는 계단, 복도에 붙은 방, 낮은 적재물. o: 지하의 첫 줄
static func _tunnel(walls: PackedByteArray, size: Vector2i, o: Vector2i, under: Dictionary, doors: Array, rng: RandomNumberGenerator) -> Dictionary:
	var out := {"halls": under.halls.map(_rect), "stairs": under.hatches.map(_cell), "rooms": under.rooms.map(func(r): return _rect(r.area))}
	MapGen.dig(walls, size, o, out.halls, out.stairs)
	for r in out.rooms:
		MapGen.shell(walls, size, Rect2i(r.position + o, r.size))
	for i in out.rooms.size():
		_gaps(walls, size, Rect2i(out.rooms[i].position + o, out.rooms[i].size), under.rooms[i].doors, doors, rng)
	for a in under.get("tables", []):
		for k in _rect(a).get_area():
			Grid.put(walls, size, o + _cell(a) + Vector2i(k % int(a[2]), k / int(a[2])), Grid.COVER)
	return out


## 층마다의 키 큰 선반(시야를 막는다)과 낮은 책상·적재물·기계 {rect, story, tall}. at: 건물의 왼쪽 위
static func _goods(at: Vector2i, plan: Array) -> Array:
	var out := []
	for p in plan:
		for f in p.floors:
			for kind in ["racks", "tables"]:
				for a in p.get(kind, []):
					out.append({"rect": Rect2i(at + _cell(a), _rect(a).size), "story": int(f) - 1, "tall": kind == "racks"})
	return out


## 상자를 놓을 구역들 [전리품 표, 칸들]: 벽이나 선반에 붙은 빈 칸. 문 앞뒤와 열린 문짝이 붙는 칸은 비워 둔다
## cellars: 지하도의 방들
static func _stock(walls: PackedByteArray, size: Vector2i, rows: int, buildings: Array, doors: Array, cellars: Array) -> Array:
	var doorway := {}
	for d in doors:
		for c in [d.cell, d.cell + d.dir, d.cell + Vector2i(absi(d.dir.y), absi(d.dir.x))]:
			doorway[c] = true
	var out := []
	for b in buildings + cellars.map(func(r): return {"rect": _rect(r.area), "stairs": [], "plan": [{"floors": [size.y / rows], "loot": r.loot}]}):
		for p in b.plan:
			for f in p.floors:
				var at: Vector2i = b.rect.position + Vector2i(0, rows * (int(f) - 1))
				var rooms: Array = p.get("rooms", []).map(func(r): return Rect2i(at + _cell(r.area), _rect(r.area).size))
				for i in range(-1, rooms.size()):  # -1 = 방으로 나누지 않은 자리
					var zone: Dictionary = p if i < 0 else p.rooms[i]
					if not zone.has("loot"):
						continue
					var area: Rect2i = Rect2i(at, b.rect.size) if i < 0 else rooms[i]
					var cells := []
					for k in area.get_area():
						var c := area.position + Vector2i(k % area.size.x, k / area.size.x)
						if Grid.at(walls, size, c) == Grid.OPEN and not doorway.has(c) and not MapGen.in_well(b, c - at + b.rect.position) and not (i < 0 and rooms.any(func(r): return r.has_point(c))) \
								and MapGen.SIDES.any(func(d): return Grid.side(walls, size, c, d) == Grid.WALL or Grid.at(walls, size, c + d) == Grid.WALL):
							cells.append(c)
					out.append([zone.loot, cells])
	return out


static func _trees(areas: Array, ways: Array, solid: Array[Rect2i], exits: Array) -> Array:
	var rng := RandomNumberGenerator.new()
	rng.seed = TREE_SEED
	var out := []
	for a in areas:
		var area := _points(a)
		var box := Rect2(area[0], Vector2.ZERO)
		for p in area:
			box = box.expand(p)
		for i in int(box.get_area() / TREE_AREA):
			var c := Grid.cell_of(Vector2(rng.randf_range(box.position.x, box.end.x), rng.randf_range(box.position.y, box.end.y)))
			if Geometry2D.is_point_in_polygon(Vector2(c) + Vector2(0.5, 0.5), area) and _free(c, TREE_GAP, ways, solid, exits) and not out.any(func(o): return o.distance_to(c) < TREE_GAP):
				out.append(c)
	return out


## 야외의 낮은 엄폐물(2~3칸 줄)과 풀숲(둥근 덤불)
static func _scatter(walls: PackedByteArray, size: Vector2i, ground: Vector2i, map: Dictionary, ways: Array, solid: Array[Rect2i], exits: Array, rng: RandomNumberGenerator) -> void:
	for kind in [Grid.COVER, Grid.GRASS]:
		var many: Array = map.cover if kind == Grid.COVER else map.grass
		for i in rng.randi_range(int(many[0]), int(many[1])):
			var c := Vector2i(rng.randi_range(4, ground.x - 5), rng.randi_range(4, ground.y - 5))
			if not _free(c, 4.0, ways, solid, exits):
				continue
			if kind == Grid.GRASS:
				_disc(walls, size, Vector2(c) + Vector2(0.5, 0.5), rng.randf_range(1.5, 2.6), Grid.GRASS)
				continue
			var step := Vector2i.RIGHT if rng.randf() < 0.5 else Vector2i.DOWN
			for k in rng.randi_range(2, 3):
				Grid.put(walls, size, c + step * k, Grid.COVER)


## 길, 건물, 출발·탈출 자리에서 gap(m)보다 떨어진 칸인지
static func _free(c: Vector2i, gap: float, ways: Array, solid: Array[Rect2i], exits: Array) -> bool:
	var p := Vector2(c) + Vector2(0.5, 0.5)
	if solid.any(func(r): return r.grow(int(gap)).has_point(c)) or exits.any(func(e): return e.distance_to(c) < KEEP_CLEAR):
		return false
	for w in ways:
		for i in w.line.size() - 1:
			if Geometry2D.get_closest_point_to_segment(p, w.line[i], w.line[i + 1]).distance_to(p) < w.width / 2.0 + gap - 1.0:
				return false
	return true


## 가운데가 원 안에 드는 빈 칸을 kind로 채운다
static func _disc(walls: PackedByteArray, size: Vector2i, at: Vector2, r: float, kind: int) -> void:
	for y in range(floori(at.y - r), ceili(at.y + r)):
		for x in range(floori(at.x - r), ceili(at.x + r)):
			var c := Vector2i(x, y)
			if (Vector2(c) + Vector2(0.5, 0.5)).distance_to(at) <= r and Grid.at(walls, size, c) == Grid.OPEN:
				Grid.put(walls, size, c, kind)


static func _points(line: Array) -> PackedVector2Array:
	return PackedVector2Array(line.map(func(p): return Vector2(p[0], p[1])))


static func _cell(a: Array) -> Vector2i:
	return Vector2i(int(a[0]), int(a[1]))


static func _rect(a: Array) -> Rect2i:
	return Rect2i(int(a[0]), int(a[1]), int(a[2]), int(a[3]))
