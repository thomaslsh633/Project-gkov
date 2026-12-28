## 거점 배치: data/base.json의 글자 지도를 격자로 바꾼다. 씬·파일을 모른다.
## 바닥과 바깥(#, 공백) 사이, 그리고 '|'(칸의 서쪽)·'-'(칸의 북쪽) 자리에 얇은 벽이 선다.
## 결과: { size, walls(Grid의 칸과 경계. 시설은 COVER, 바깥은 WALL), tiles(1 = 바닥 타일을 깐다), spawn: Vector2,
##        stations: [{key, name, page, cell: Vector2i}] }
extends RefCounted

const Grid = preload("res://core/grid.gd")
const SIDES: Array[Vector2i] = [Vector2i.LEFT, Vector2i.RIGHT, Vector2i.UP, Vector2i.DOWN]


static func parse(base: Dictionary) -> Dictionary:
	var rows: Array = base.layout
	var size := Vector2i(rows[0].length(), rows.size())
	var walls := PackedByteArray()
	var tiles := PackedByteArray()
	walls.resize(size.x * size.y)
	tiles.resize(size.x * size.y)
	var spawn := Vector2.ZERO
	var stations := []
	for y in size.y:
		for x in size.x:
			var ch: String = rows[y][x]
			var c := Vector2i(x, y)
			tiles[y * size.x + x] = 0 if ch in ["#", " "] else 1
			if ch in ["#", " "]:
				Grid.put(walls, size, c, Grid.WALL)
			elif base.stations.has(ch):
				Grid.put(walls, size, c, Grid.COVER)
				stations.append({"key": ch, "name": base.stations[ch].name, "page": base.stations[ch].page, "cell": c})
			elif ch == "P":
				spawn = Vector2(c) + Vector2(0.5, 0.5)
			elif ch in ["|", "-"]:
				Grid.put_side(walls, size, c, Vector2i.LEFT if ch == "|" else Vector2i.UP, Grid.WALL)
	for i in tiles.size():
		var c := Vector2i(i % size.x, i / size.x)
		for d in SIDES:
			if tiles[i] == 1 and Rect2i(Vector2i.ZERO, size).has_point(c + d) and Grid.at(walls, size, c + d) == Grid.WALL:
				Grid.put_side(walls, size, c, d, Grid.WALL)
	return {"size": size, "walls": walls, "tiles": tiles, "spawn": spawn, "stations": stations}


## pos에서 range 안의 가장 가까운 시설 번호. 없으면 -1
static func nearest_station(layout: Dictionary, pos: Vector2, max_range: float) -> int:
	var best := -1
	var best_d := max_range
	for i in layout.stations.size():
		var d := pos.distance_to(Vector2(layout.stations[i].cell) + Vector2(0.5, 0.5))
		if d <= best_d:
			best = i
			best_d = d
	return best


## 시작 위치에서 걸어서 닿지 못하는 시설의 글자 (데이터 검사용)
static func unreachable(layout: Dictionary) -> Array:
	var size: Vector2i = layout.size
	var seen := {}
	var start := Vector2i(layout.spawn)
	var queue := [start]
	seen[start] = true
	while not queue.is_empty():
		var c: Vector2i = queue.pop_back()
		for d in SIDES:
			var n := Grid.walk(layout.walls, size, size.y, c, d)
			if not seen.has(n):
				seen[n] = true
				queue.append(n)
	var out := []
	for s in layout.stations:
		if not SIDES.any(func(d): return seen.has(s.cell + d) and Grid.side(layout.walls, size, s.cell, d) == Grid.OPEN):
			out.append(s.key)
	return out
