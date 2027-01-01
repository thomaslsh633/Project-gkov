## 도면(data/sites.json)대로 세우는 대형 맵. MapGen.generate와 같은 모양의 배치에 scenery(도로·철길·마당처럼 바닥에 그리는 것)를 더해 돌려준다.
## 건물, 방, 길, 나무의 자리는 늘 같고, 출발 자리·상자·적·엄폐물·풀숲·처음부터 열린 문은 시드마다 다르다.
extends RefCounted

const Grid = preload("res://core/grid.gd")
const MapGen = preload("res://core/map_gen.gd")
const Furnish = preload("res://core/furnish.gd")

const SIDE := {"N": Vector2i.UP, "S": Vector2i.DOWN, "W": Vector2i.LEFT, "E": Vector2i.RIGHT}
const RAIL_WIDTH := 3.0   # 철길의 자갈 폭 (m)
const TANK := 3.0         # 연료 탱크와
const CHIMNEY := 1.5      # 굴뚝과
const TOWER := 1.5        # 급수탑의 반지름 (m)
const TREE_SEED := 4
const TREE_AREA := 60.0   # 숲과 잔디밭의 이 넓이(㎡)마다 나무를 한 번 심어 본다
const TREE_GAP := 4.0     # 나무끼리, 나무와 길·건물 사이 (m)
const KEEP_CLEAR := 8.0   # 출발·탈출 자리 둘레는 비워 둔다 (m)
const POST := 150         # 건물과 벙커의 층마다 이 넓이(㎡)에 적이 설 자리를 하나로 친다
const AROUND := 12        # 적은 건물 안이나 이 거리(m) 안의 둘레에 선다


## decor: {sets: 방의 쓰임, pieces: 가구, gap: 벽등의 간격} (Furnish). 비면 가구를 놓지 않는다
static func build(site: Dictionary, map: Dictionary, rng: RandomNumberGenerator, enemy_mult := 1.0, decor := {}) -> Dictionary:
	var ground := Vector2i(int(site.size[0]), int(site.size[1]))
	var buildings := []
	for b in site.buildings:
		for p in b.parts:
			var at := _cell(b.at) + _cell(p.area)
			var more := {"high": int(p.high)} if p.has("high") else {}
			if p.has("floor"):  # 1층에서 방이 아닌 자리의 바닥재
				more.floor = p.floor
			buildings.append(more.merged({"kind": "site", "name": p.get("name", b.name), "rect": Rect2i(at, _rect(p.area).size), "roof": p.get("roof", ""), "floors": int(p.floors) + int(p.get("roof", "") == "deck"), "stairs": p.get("stairs", []).map(func(s): return at + _cell(s)),
				"doors": p.doors, "blind": b.get("blind", false), "thin": b.get("thin", false), "plan": p.plan, "goods": _goods(at, p.plan), "rooms": _rooms(at, p.plan), "named": _named(at, p.plan)}))
	var houses := buildings.duplicate()  # 지하도 입구를 뺀 건물
	var under := _bury(site.under, buildings) if site.has("under") else {}
	var stories: int = houses.reduce(func(n, b): return maxi(n, MapGen.tall(b)), 1)
	var size := Vector2i(ground.x, ground.y * (stories + under.get("depth", 0)))
	var walls := PackedByteArray()
	walls.resize(size.x * size.y)
	for i in range(ground.x * ground.y, walls.size()):
		walls[i] = Grid.WALL
	var doors := []
	for i in under.get("depth", 0):
		_tunnel(walls, size, MapGen.origin(size, ground.y, -1 - i), site.under.levels[i], doors, rng)
		under.breakers.append(_cell(site.under.levels[i].breaker) + MapGen.origin(size, ground.y, -1 - i))
	_raise(walls, size, ground.y, houses + under.get("bunkers", []), doors, rng)
	for b in buildings:
		if b.kind == "hatch":
			MapGen.hatch(walls, size, ground.y, b)
	for s in under.get("stairs", []):
		if not buildings.any(func(b): return b.kind == "hatch" and is_same(b.cellars[0], s)):
			MapGen.shaft(walls, size, ground.y, s)
	if decor:
		_decorate(walls, size, ground.y, houses, under, doors, decor)

	var ways := []  # 바닥의 띠 {kind, width, line}. 나무와 엄폐물은 이것을 비켜 선다
	for r in site.roads:
		ways.append({"kind": "road", "width": float(r.width), "line": smooth(r.points)})
	for l in site.rails:
		ways.append({"kind": "rail", "width": RAIL_WIDTH, "line": smooth(l)})
	for l in site.paths:
		ways.append({"kind": "path", "width": 2.0, "line": _points(l)})
	for l in site.get("fences", []):
		ways.append({"kind": "fence", "width": 1.0, "line": _points(l)})
		for s in fence_sides(ways[-1].line):
			Grid.put_side(walls, size, s[0], s[1], Grid.WALL)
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
	var props: Array = site.get("props", []).map(func(p): return {"kind": p.kind, "rect": _rect(p.area)})
	for p in props:
		for i in p.rect.get_area():
			Grid.put(walls, size, p.rect.position + Vector2i(i % p.rect.size.x, i / p.rect.size.x), Grid.COVER)
	var solid: Array[Rect2i] = []  # 나무와 엄폐물이 피하는 자리
	solid.assign(buildings.map(func(b): return b.rect) + stands + props.map(func(p): return p.rect) + drums.map(func(d): return Rect2i(Rect2(d[0], Vector2.ZERO).grow(d[1]))))
	for h in site.helipads:
		solid.append(Rect2i(Rect2(h[0], h[1], 0, 0).grow(h[2])))
	var trees := _trees(site.groves + site.lawns, ways, solid, exits)
	for c in trees:
		Grid.put(walls, size, c, Grid.COVER)
	var heaps := []
	if decor and site.has("heaps"):
		heaps = Furnish.yard(walls, size, houses, site.heaps, decor.pieces, func(c): return _free(c, 1.0, ways, [] as Array[Rect2i], exits) and not stands.any(func(r): return r.has_point(c)))
		solid.append_array(heaps.map(func(g): return g.rect))

	for g in heaps + goods(houses, under):  # 도면의 낮은 물건은 나무다
		if not g.tall and not g.has("flat"):
			var p := {"kind": g.get("kind", "wood"), "rect": Rect2i(g.rect.position + MapGen.origin(size, ground.y, g.story), g.rect.size)}
			for k in ["piece", "dir"]:
				if g.has(k):
					p[k] = g[k]
			props.append(p)

	var spawn: Vector2i = exits[rng.randi_range(0, exits.size() - 1)]
	exits.sort_custom(func(a, b): return a.distance_to(spawn) < b.distance_to(spawn))
	_scatter(walls, size, ground, map, ways, solid, exits, rng)

	var crates := []
	var dug := []  # 지하 통로에 붙은 방
	for i in under.get("depth", 0):
		dug.append_array(site.under.levels[i].rooms.map(func(r): return {"rect": _rect(r.area), "stairs": [], "plan": [{"floors": [-1.0 - i], "loot": r.loot}]}))
	var stock := _stock(walls, size, ground.y, houses + under.get("bunkers", []) + dug, doors)
	for i in rng.randi_range(int(map.crate_count[0]), int(map.crate_count[1])):
		var room: Array = stock[rng.randi_range(0, stock.size() - 1)]
		var c: Vector2i = room[1][rng.randi_range(0, room[1].size() - 1)]
		if not crates.any(func(o): return o.cell == c) and not c in under.get("breakers", []):
			crates.append({"cell": c, "table": room[0]})

	var enemies := []
	var density := rng.randf_range(float(map.enemy_per_1000_cells[0]), float(map.enemy_per_1000_cells[1])) * enemy_mult
	var posts := []  # 적이 설 구역: 넓은 층일수록 여러 번
	for b in houses + under.get("bunkers", []):
		for f in range(b.get("low", 0), b.floors):
			var r: Rect2i = b.rect if f != 0 else b.rect.grow(AROUND).intersection(Rect2i(Vector2i.ZERO, ground).grow(-1))
			for k in ceili(b.rect.get_area() / float(POST)) * (1 if f > 0 else 2):  # 1층은 둘레의 야외까지, 지하는 숨을 곳이 많아 두 배로
				posts.append(Rect2i(r.position + MapGen.origin(size, ground.y, f), r.size))
	var spot := func(_i: int) -> Vector2i:
		var r: Rect2i = posts[rng.randi_range(0, posts.size() - 1)]
		return r.position + Vector2i(rng.randi_range(0, r.size.x - 1), rng.randi_range(0, r.size.y - 1))
	var bad := func(c: Vector2i) -> bool:
		var flat := Vector2i(c.x, c.y % ground.y)
		return flat.distance_to(spawn) < float(map.spawn_safe_radius) or buildings.any(func(b): return MapGen.in_well(b, flat)) \
				or c.y >= ground.y * stories and MapGen.wells(under, floori((c.y - size.y) / float(ground.y))).any(func(s): return Rect2i(s.at, MapGen.WELL).grow(3).has_point(flat))
	MapGen.post(map, walls, size, maxi(1, roundi(ground.x * ground.y * density / 1000.0)), 0, spot, bad, enemies, rng)

	return {"size": size, "rows": ground.y, "walls": walls, "spawn": spawn, "extracts": exits.slice(2), "crates": crates, "enemies": enemies, "npcs": [], "doors": doors, "buildings": buildings, "under": under, "props": props,  # 가장 가까운 길 끝으로는 못 나간다
		"scenery": {"ways": ways, "yards": site.yards.map(func(y): return {"area": _points(y.area), "grass": y.get("grass", false), "marks": y.get("marks", false)}), "lawns": site.lawns.map(_points), "helipads": site.helipads, "drums": drums, "trees": trees}}


## 담이 막는 칸의 경계들 [칸, 방향]. 사선 담은 칸을 따라 계단 모양으로 막는다. shortcut: 곧은 사선으로 그린 담과 판정이 반 칸까지 다르다, 담에 붙어 싸울 때 어색하면 Grid에 사선 벽을 더한다
static func fence_sides(line: PackedVector2Array) -> Array:
	var out := []
	for i in line.size() - 1:
		var at := Vector2i(line[i])
		var to := (Vector2i(line[i + 1]) - at).abs()
		var way := (Vector2i(line[i + 1]) - at).sign()
		var gone := Vector2i.ZERO
		while gone != to:
			var step := Vector2i(1, 0) if (gone.x + 0.5) * to.y < (gone.y + 0.5) * to.x and gone.x < to.x or gone.y == to.y else Vector2i(0, 1)
			var next := at + step * way
			out.append([Vector2i(mini(at.x, next.x), mini(at.y, next.y)), Vector2i.UP if step.x else Vector2i.LEFT])
			at = next
			gone += step
	return out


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


## 도면의 층 번호(1 = 1층, -1 = 지하 1층)를 층으로 (0 = 1층, -1 = 지하 1층)
static func _story(number: float) -> int:
	return int(number) - int(number > 0.0)


## 건물과 벙커의 벽, 방, 계단, 선반, 출입구, 창
static func _raise(walls: PackedByteArray, size: Vector2i, rows: int, buildings: Array, doors: Array, rng: RandomNumberGenerator) -> void:
	for b in buildings.filter(MapGen.has_deck):  # 옥상의 난간을 먼저: 더 높은 이웃과 맞닿은 자리는 그 벽이 남는다
		MapGen.shell(walls, size, Rect2i(b.rect.position + Vector2i(0, rows * MapGen.covered(b)), b.rect.size), Grid.COVER)
	for b in buildings:  # 이웃과 맞닿은 벽을 다시 막지 않게 껍데기를 먼저 모두 세운다
		for f in range(b.get("low", 0), MapGen.covered(b)):
			MapGen.shell(walls, size, Rect2i(b.rect.position + MapGen.origin(size, rows, f), b.rect.size))
	for b in buildings:  # 방의 벽도 모두 세운 다음에 구멍을 낸다: 옆 건물로 트인 자리를 그 건물의 방이 막지 않게
		for p in b.plan:
			for f in p.floors:
				for r in p.get("rooms", []):
					MapGen.outline(walls, size, Rect2i(b.rect.position + MapGen.origin(size, rows, _story(f)) + _cell(r.area), _rect(r.area).size), Grid.THIN if b.get("thin", false) else Grid.WALL)
	for b in buildings:
		for p in b.plan:
			for f in p.floors:
				var at: Vector2i = b.rect.position + MapGen.origin(size, rows, _story(f))
				for r in p.get("rooms", []):
					_gaps(walls, size, Rect2i(at + _cell(r.area), _rect(r.area).size), r.doors, doors, rng)
		for f in range(b.get("low", 0), b.floors):
			var o := MapGen.origin(size, rows, f)
			for s in b.stairs:
				MapGen.stairwell(walls, size, s + o, f, b.floors)
				MapGen.line(walls, size, s + o, Vector2i.RIGHT, MapGen.WELL.x)  # 건물 한가운데의 계단실과 옥상의 계단탑도 북쪽이 막힌다
			_gaps(walls, size, Rect2i(b.rect.position + o, b.rect.size), b.doors.filter(func(d): return d.get("floors", [1.0]).any(func(n): return _story(n) == f)), doors, rng)
		for g in b.goods:
			for i in g.rect.get_area():
				Grid.put(walls, size, g.rect.position + MapGen.origin(size, rows, g.story) + Vector2i(i % g.rect.size.x, i / g.rect.size.x), Grid.WALL if g.tall else Grid.COVER)
	for b in buildings:
		if not b.get("blind", false):
			_windows(walls, size, rows, b, buildings)


## 벽 r에 낸 구멍: 면마다 count개를 고르게, at이 있으면 그 칸부터 하나. 폭 1은 여닫는 문, 그보다 넓으면 트인 자리
static func _gaps(walls: PackedByteArray, size: Vector2i, r: Rect2i, holes: Array, doors: Array, rng: RandomNumberGenerator) -> void:
	for d in holes:
		var row := MapGen.face(r, SIDE[d.side])
		for i in int(d.count):
			var from: int = d.get("at", roundi(row.size() * (2 * i + 1) / (2.0 * d.count) - d.width / 2.0))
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
			for f in mini(b.floors, MapGen.covered(b)):  # 높은 창고의 위쪽 벽에는 없다
				var o := Vector2i(0, rows * f)
				if bay.all(func(c): return Grid.side(walls, size, c + o, dir) == Grid.WALL and not MapGen.in_well(b, c)) \
						and Grid.side(walls, size, bay[1] + o, bay[2] - bay[1]) == Grid.OPEN and not next.any(func(n): return MapGen.covered(n) > f):
					for c in [bay[1], bay[2]]:
						Grid.put_side(walls, size, c + o, dir, Grid.WINDOW)


## 지하의 얼개: 층(levels)마다 그 층만의 통로, 방, 시설이 있고, 계단은 top층과 deep층 사이만 잇는다. 1층에서 내려가는 계단은 그 자리에 선 건물의 cellars가 되고, 지하도의 입구는 buildings에 더한다
static func _bury(under: Dictionary, buildings: Array) -> Dictionary:
	var out := {"depth": under.levels.size(), "digs": [], "tunnels": [], "stairs": under.stairs.map(func(s): return {"at": _cell(s.at), "top": int(s.top), "deep": int(s.deep)}), "bunkers": [], "breakers": []}
	for s in out.stairs.filter(func(o): return o.top == 0):
		for b in buildings.filter(func(o): return o.rect.has_point(s.at)):
			b.get_or_add("cellars", []).append(s)
	for h in under.hatches:
		out.stairs.append({"at": _cell(h), "top": 0, "deep": 1})
		buildings.append({"kind": "hatch", "name": "지하도 입구", "rect": Rect2i(_cell(h), MapGen.HATCH), "floors": 1, "stairs": [], "cellars": [out.stairs[-1]]})
	for i in out.depth:
		var level: Dictionary = under.levels[i]
		out.tunnels.append({"halls": level.halls.map(_rect), "rooms": level.rooms.map(func(r): return _rect(r.area)), "named": level.rooms.map(func(r): return {"name": r.name, "rect": _rect(r.area), "story": -1 - i}),
				"goods": level.get("tables", []).map(func(a): return {"rect": _rect(a), "story": -1 - i, "tall": false})})
		out.digs.append(level.halls.map(_rect) + (level.rooms + level.bunkers).map(func(r): return _rect(r.area)))
		for u in level.bunkers:
			var r := _rect(u.area)
			var on := {"floors": [-1.0 - i]}
			var plan := [u.plan.merged(on)]
			out.bunkers.append({"kind": "bunker", "name": u.name, "rect": r, "low": -1 - i, "floors": -i, "stairs": [], "cellars": MapGen.wells(out, -1 - i).filter(func(s): return r.has_point(s.at)),
				"doors": u.doors.map(func(d): return d.merged(on)), "blind": true, "plan": plan, "goods": _goods(r.position, plan), "rooms": _rooms(r.position, plan), "named": _named(r.position, plan)})
	return out


## 지하의 한 층: 복도, 복도에 붙은 방, 낮은 적재물. o: 그 층의 첫 줄, level: 도면
static func _tunnel(walls: PackedByteArray, size: Vector2i, o: Vector2i, level: Dictionary, doors: Array, rng: RandomNumberGenerator) -> void:
	MapGen.dig(walls, size, o, level.halls.map(_rect))
	for r in level.rooms:
		MapGen.shell(walls, size, Rect2i(_cell(r.area) + o, _rect(r.area).size))
	for r in level.rooms:
		_gaps(walls, size, Rect2i(_cell(r.area) + o, _rect(r.area).size), r.doors, doors, rng)
	for a in level.get("tables", []):
		for k in _rect(a).get_area():
			Grid.put(walls, size, o + _cell(a) + Vector2i(k % int(a[2]), k / int(a[2])), Grid.COVER)


## 방마다 쓰임에 맞는 가구와 바닥재
static func _decorate(walls: PackedByteArray, size: Vector2i, rows: int, houses: Array, under: Dictionary, doors: Array, decor: Dictionary) -> void:
	var shut := {}
	for d in doors:
		var along := Vector2i(absi(d.dir.y), absi(d.dir.x))
		for c in [d.cell, d.cell + d.dir, d.cell - d.dir, d.cell + d.dir * 2, d.cell + along]:
			shut[c] = true
	for c in under.get("breakers", []):
		for dir in MapGen.SIDES:
			shut[c] = true
			shut[c + dir] = true
	for b in houses + under.get("bunkers", []):
		for p in b.stairs + b.get("cellars", []).map(func(s): return s.at):
			for f in range(b.get("low", 0), b.floors):
				for i in MapGen.WELL.x * MapGen.WELL.y:
					shut[p + MapGen.origin(size, rows, f) + Vector2i(i % MapGen.WELL.x, i / MapGen.WELL.x)] = Furnish.WELL
		b.merge(Furnish.fill(walls, size, rows, b.named, b.goods, shut, decor), true)
	for t in under.get("tunnels", []):
		t.merge(Furnish.fill(walls, size, rows, t.named, t.goods, shut, decor), true)


## 건물, 벙커, 지하도에 놓인 모든 물건 (Furnish의 것)
static func goods(houses: Array, under: Dictionary) -> Array:
	return (houses + under.get("bunkers", []) + under.get("tunnels", [])).reduce(func(all, b): return all + b.get("goods", []), [])


## 이름이 있는 방들 {name, rect(평면), story}
static func _named(at: Vector2i, plan: Array) -> Array:
	var out := []
	for p in plan:
		for f in p.floors:
			out.append_array(p.get("rooms", []).map(func(r): return {"name": r.name, "rect": Rect2i(at + _cell(r.area), _rect(r.area).size), "story": _story(f)}))
	return out


## 층마다의 키 큰 선반(시야를 막는다)과 낮은 책상·적재물·기계 {rect, story, tall, zone: 구역의 이름}. at: 건물의 왼쪽 위
static func _goods(at: Vector2i, plan: Array) -> Array:
	var out := []
	for p in plan:
		for f in p.floors:
			for kind in ["racks", "tables"]:
				for a in p.get(kind, []):
					out.append({"rect": Rect2i(at + _cell(a), _rect(a).size), "story": _story(f), "tall": kind == "racks", "zone": p.get("name", "")})
	return out


## 층마다의 방 [층, 자리]
static func _rooms(at: Vector2i, plan: Array) -> Array:
	var out := []
	for p in plan:
		for f in p.floors:
			out.append_array(p.get("rooms", []).map(func(r): return [_story(f), Rect2i(at + _cell(r.area), _rect(r.area).size)]))
	return out


## 상자를 놓을 구역들 [전리품 표, 칸들]: 벽이나 선반에 붙은 빈 칸. 문 앞뒤와 열린 문짝이 붙는 칸은 비워 둔다
static func _stock(walls: PackedByteArray, size: Vector2i, rows: int, buildings: Array, doors: Array) -> Array:
	var doorway := {}
	for d in doors:
		for c in [d.cell, d.cell + d.dir, d.cell + Vector2i(absi(d.dir.y), absi(d.dir.x))]:
			doorway[c] = true
	var out := []
	for b in buildings:
		for p in b.plan:
			for f in p.floors:
				var at: Vector2i = b.rect.position + MapGen.origin(size, rows, _story(f))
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
								and MapGen.SIDES.any(func(d): return Grid.side(walls, size, c, d) in [Grid.WALL, Grid.THIN] or Grid.at(walls, size, c + d) == Grid.WALL):
							cells.append(c)
					if cells:  # 가구로 꽉 찬 방에는 놓을 자리가 없다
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
