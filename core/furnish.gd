## 방의 쓰임(data/room_sets.json)에 맞는 가구(data/furniture.json)를 규칙으로 놓는다. 하나씩 손으로 놓는 가구는 없다.
##  방: 등을 벽에 붙이고 가운데는 비운다. 같은 것끼리는 잇고 다른 것과는 한 칸 띄운다(상자가 놓일 자리). 문 앞, 창 앞, 가구 앞은 비운다. 키 큰 것은 등이 달릴 자리를 비킨다
##  도면의 탁자(tables): 가운데에 탁자가 있는 쓰임(회의실, 작업실)이면 그 모양으로 남고, 아니면 벽으로 옮긴 셈 치고 치운다
##  마당: 창 없는 외벽에 드럼통과 자루를 몇 개씩 무리 지어 기댄다
## 놓은 것은 {rect(평면), story, piece, dir(등을 댄 쪽, 없으면 도면의 탁자), tall(시야를 막고 벽처럼 선다), kind(props.json의 재질), flat(막지 않는 장식)}
extends RefCounted

const Grid = preload("res://core/grid.gd")
const MapGen = preload("res://core/map_gen.gd")
const LampPlan = preload("res://core/lamp_plan.gd")

const FLOORS := ["concrete", "asphalt", "epoxy", "lino", "vinyl", "raised", "metlakh", "white", "terrazzo", "checker"]  # 바닥재 (room_sets의 floor)
const WELL := "well"  # shut에서 계단실인 칸
const SHARE := 0.55   # 벽에 붙은 칸 가운데 가구가 차지하는 몫
const DOOR_GAP := 3   # 마당의 무리와 출입구 사이 (m)
const HEAP_EVERY := 16  # 외벽의 이 길이(m)마다 무리를 하나쯤


## 이름에 맞는 쓰임. names의 낱말이 든 첫 항목, 없으면 빈 사전
static func role(sets: Dictionary, name: String) -> Dictionary:
	for id in sets:
		if sets[id].names.any(func(word): return name.contains(word)):
			return sets[id]
	return {}


## 한 구획(건물이나 벙커, 지하의 통로 층)의 방들 rooms [{name, rect(평면), story}]을 채운다. goods: 도면의 선반과 탁자, shut: 비워 둘 칸(지도 칸. 계단실이면 값이 WELL).
## decor: {sets, pieces, gap(벽등의 간격)}. 결과: {goods: 새 목록, paving: 바닥재 [{rect, story, floor}]}
static func fill(walls: PackedByteArray, size: Vector2i, rows: int, rooms: Array, goods: Array, shut: Dictionary, decor: Dictionary) -> Dictionary:
	var out := goods.duplicate()
	var paving := []
	for r in rooms:
		var set: Dictionary = role(decor.sets, r.name)
		var o := MapGen.origin(size, rows, r.story)
		if set.has("floor"):
			paving.append({"rect": r.rect, "story": r.story, "floor": set.floor})
		for g in goods:
			if not g.tall and g.story == r.story and r.rect.encloses(g.rect):
				out.erase(g)
				if set.has("table"):
					out.append_array(_split(g, set.table, decor.pieces))
				else:
					_put(walls, size, Rect2i(g.rect.position + o, g.rect.size), Grid.OPEN)
		out.append_array(_line(walls, size, o, r, set, shut, decor.pieces, decor.gap))
	for g in goods:  # 방이 아닌 큰 구역의 탁자도 쓰임에 맞는 것이 있으면 그 모양으로
		if not g.tall and g.get("zone", "") != "" and out.has(g) and role(decor.sets, g.zone).has("table"):
			out.erase(g)
			out.append_array(_split(g, role(decor.sets, g.zone).table, decor.pieces))
	return {"goods": out, "paving": paving}


## 도면의 탁자 g를 piece의 모양으로. 한 칸짜리는 칸마다 이어지고, 두 칸짜리는 긴 쪽으로 줄줄이 놓고 남는 칸은 그 짝(tail)
static func _split(g: Dictionary, piece: String, pieces: Dictionary) -> Array:
	var long := int(pieces[piece].long)
	if long == 1:
		return [g.merged({"piece": piece, "kind": pieces[piece].kind}, true)]
	var wide: bool = g.rect.size.x >= g.rect.size.y
	var step := Vector2i.RIGHT if wide else Vector2i.DOWN
	var n: int = maxi(g.rect.size.x, g.rect.size.y)
	var out := []
	for lane in mini(g.rect.size.x, g.rect.size.y):
		for k in range(0, n, long):
			var id: String = piece if k + long <= n else pieces[piece].tail
			out.append({"rect": Rect2i(g.rect.position + step * k + Vector2i(step.y, step.x) * lane, Vector2i.ONE + step * (int(pieces[id].long) - 1)),
				"story": g.story, "tall": false, "piece": id, "kind": pieces[id].kind, "dir": Vector2i.UP if wide else Vector2i.LEFT})
	return out


## 방 하나의 벽을 따라 놓는다. 끊긴 자리가 생기면 끝의 무리부터 도로 치운다
static func _line(walls: PackedByteArray, size: Vector2i, o: Vector2i, r: Dictionary, set: Dictionary, shut: Dictionary, pieces: Dictionary, gap: float) -> Array:
	var q := Rect2i(r.rect.position + o, r.rect.size)
	var mine := {}
	var lamps := {}
	var keep := {}
	var clear := func(c: Vector2i) -> bool: return q.has_point(c) and Grid.at(walls, size, c) == Grid.OPEN
	var fits := func(row: Array, i: int, dir: Vector2i, tall: bool) -> bool:  # 앞의 두 칸은 지나다닐 자리
		var c: Vector2i = row[i]
		return clear.call(c) and not keep.has(c) and not shut.has(c) and Grid.side(walls, size, c, dir) in [Grid.WALL, Grid.THIN] \
				and (not tall or MapGen.SIDES.all(func(e): return q.has_point(c + e) or Grid.side(walls, size, c, e) != Grid.WINDOW)) and clear.call(c - dir) and q.has_point(c - dir * 2) and not mine.has(c - dir * 2) \
				and (not tall or not lamps.has(c))
	var cells := {}
	for i in q.get_area():
		var c := q.position + Vector2i(i % q.size.x, i / q.size.x)
		if str(shut.get(c)) != WELL:
			cells[c] = true
	var ring := 0
	for dir in MapGen.SIDES:
		for w in LampPlan.runs(cells, dir):  # 등이 달릴 수 있는 자리: 작은 방은 벽의 한가운데, 큰 방은 간격마다
			for s in LampPlan.spots({"walls": walls, "size": size, "rows": 1, "under": {}}, 0, w, dir, gap).reduce(func(all, pair): return all + pair, [LampPlan.between(w, w.size / 2.0)]):
				lamps[s[0]] = true
				lamps[s[1]] = true
		for c in MapGen.face(q, dir):
			ring += int(clear.call(c))
			if Grid.side(walls, size, c, dir) in [Grid.OPEN, Grid.DOOR]:  # 드나드는 자리와 그 안쪽 한 칸
				keep[c] = true
				keep[c - dir] = true
	var left := int(ring * SHARE)
	var groups := []
	for g in set.get("wall", []):
		var p: Dictionary = pieces[g.piece]
		var long := int(p.long)
		var best := []  # [점수, 칸들, 방향]
		for dir in MapGen.SIDES:
			var row := MapGen.face(q, dir)
			var i := 0
			while i < row.size():
				var j := i
				while j < row.size() and fits.call(row, j, dir, p.has("tall")):
					j += 1
				var n := mini(mini((j - i) / long, int(g.count)), left / long) * long
				var corner := i == 0 or j == row.size()
				var score: int = n * 8 + int(corner) * 4 + hash([r.rect.position, g.piece, dir]) % 4  # 많이 이어지는 벽, 구석부터. 평면이 같은 층은 가구도 같다
				if n > 0 and (best.is_empty() or score > best[0]):
					best = [score, row.slice(i, i + n) if i == 0 or not corner else row.slice(j - n, j), dir]
				i = maxi(j, i + 1)
		if best.is_empty():
			continue
		left -= best[1].size()
		var along := Vector2i(absi(best[2].y), absi(best[2].x))
		keep[best[1][0] - along] = true
		keep[best[1][-1] + along] = true
		var made := []
		for k in range(0, best[1].size(), long):
			made.append({"rect": Rect2i(best[1][k] - o, Vector2i.ONE + along * (long - 1)), "story": r.story, "tall": p.has("tall"), "piece": g.piece, "kind": p.get("kind", ""), "dir": best[2]})
		for c in best[1]:
			mine[c] = true
			keep[c - best[2]] = true
			Grid.put(walls, size, c, Grid.WALL if p.has("tall") else Grid.COVER)
		groups.append([made, best[1]])
	while groups and not _whole(walls, size, q):
		for c in groups.pop_back()[1]:
			Grid.put(walls, size, c, Grid.OPEN)
	var out := []
	for g in groups:
		out.append_array(g[0])
	if set.has("curtain"):
		for dir in MapGen.SIDES:
			var row := MapGen.face(q, dir)
			for i in row.size() - 1:
				if [row[i], row[i + 1]].all(func(c): return Grid.side(walls, size, c, dir) == Grid.WINDOW) and (i == 0 or Grid.side(walls, size, row[i - 1], dir) != Grid.WINDOW):
					out.append({"rect": Rect2i(row[i] - o, row[i + 1] - row[i] + Vector2i.ONE), "story": r.story, "tall": false, "flat": true, "piece": "curtain", "dir": dir})
	return out


## 방 q의 빈 칸이 모두 걸어서 이어지는지
static func _whole(walls: PackedByteArray, size: Vector2i, q: Rect2i) -> bool:
	var open := {}
	for i in q.get_area():
		var c := q.position + Vector2i(i % q.size.x, i / q.size.x)
		if Grid.at(walls, size, c) == Grid.OPEN:
			open[c] = true
	if open.is_empty():
		return true
	var stack := [open.keys()[0]]
	open.erase(stack[0])
	while stack:
		var c: Vector2i = stack.pop_back()
		for dir in MapGen.SIDES:
			if open.has(c + dir) and Grid.side(walls, size, c, dir) == Grid.OPEN:
				open.erase(c + dir)
				stack.append(c + dir)
	return open.is_empty()


static func _put(walls: PackedByteArray, size: Vector2i, r: Rect2i, kind: int) -> void:
	for i in r.get_area():
		Grid.put(walls, size, r.position + Vector2i(i % r.size.x, i / r.size.x), kind)


## 마당의 무리들. 외벽마다 창 사이에 heaps(도면의 무리 [{piece, at: [벽을 따라, 벽에서]}]) 가운데 하나. free: 길과 다른 물건에서 떨어진 칸인지
static func yard(walls: PackedByteArray, size: Vector2i, buildings: Array, heaps: Array, pieces: Dictionary, free: Callable) -> Array:
	var out := []
	for b in buildings:
		for dir in MapGen.SIDES:
			var row := MapGen.face(b.rect, dir)
			var along := Vector2i(absi(dir.y), absi(dir.x))
			var gate := row.map(func(c): return not Grid.side(walls, size, c, dir) in [Grid.WALL, Grid.WINDOW])
			var way := -1  # 다음 무리까지 남은 칸
			for k in row.size():
				way -= 1
				if way >= 0 or gate.slice(maxi(0, k - DOOR_GAP), k + DOOR_GAP + 2).has(true):
					continue
				var dice := hash([row[k], dir])
				var made: Array = heaps[dice % heaps.size()].map(func(h):
					var at: Vector2i = row[k] + dir * (1 + int(h.at[1])) + along * int(h.at[0])
					return {"rect": Rect2i(at, Vector2i.ONE + along * (int(pieces[h.piece].long) - 1)), "story": 0, "tall": false, "piece": h.piece, "kind": pieces[h.piece].kind, "dir": -dir})
				if made.all(func(g): return range(g.rect.get_area()).all(func(i):
						var c: Vector2i = g.rect.position + along * i
						return Grid.at(walls, size, c) == Grid.OPEN and (not b.rect.has_point(c - dir) or Grid.side(walls, size, c, -dir) == Grid.WALL) and free.call(c))):
					way = HEAP_EVERY / 2 + dice / 8 % HEAP_EVERY
					for g in made:
						_put(walls, size, g.rect, Grid.COVER)
					out.append_array(made)
	return out
