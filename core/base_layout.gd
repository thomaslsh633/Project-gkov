## 거점 배치: data/base.json의 글자 지도를 격자로 바꾼다. 씬·파일을 모른다.
## 결과: { size, walls(1 = 막힘: 벽·허공·시설), tiles(1 = 바닥 타일을 깐다), spawn: Vector2,
##        stations: [{key, name, page, cell: Vector2i}] }
extends RefCounted

const Grid = preload("res://core/grid.gd")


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
			var i := y * size.x + x
			walls[i] = 0 if ch in [".", "P"] else 1
			tiles[i] = 0 if ch in ["#", " "] else 1
			if ch == "P":
				spawn = Vector2(x + 0.5, y + 0.5)
			elif base.stations.has(ch):
				stations.append({"key": ch, "name": base.stations[ch].name, "page": base.stations[ch].page, "cell": Vector2i(x, y)})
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
		for d in [Vector2i.LEFT, Vector2i.RIGHT, Vector2i.UP, Vector2i.DOWN]:
			var n: Vector2i = c + d
			if not seen.has(n) and not Grid.is_wall(layout.walls, size, n):
				seen[n] = true
				queue.append(n)
	var out := []
	for s in layout.stations:
		var ok := false
		for d in [Vector2i.LEFT, Vector2i.RIGHT, Vector2i.UP, Vector2i.DOWN]:
			ok = ok or seen.has(s.cell + d)
		if not ok:
			out.append(s.key)
	return out
