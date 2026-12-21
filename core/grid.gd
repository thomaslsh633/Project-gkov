## 격자 지도 연산 (1칸 = 1m). walls: 가로*세로 PackedByteArray, 1 = 벽. 지도 밖은 벽으로 본다.
extends RefCounted


static func is_wall(walls: PackedByteArray, size: Vector2i, c: Vector2i) -> bool:
	return c.x < 0 or c.y < 0 or c.x >= size.x or c.y >= size.y or walls[c.y * size.x + c.x] == 1


static func cell_of(p: Vector2) -> Vector2i:
	return Vector2i(floori(p.x), floori(p.y))


## 반지름 r 정사각형 몸체를 축별로 움직이고 벽에 닿으면 접촉면에서 멈춘다.
## shortcut: 한 번에 1칸 미만 이동을 가정한다 (6m/s, 30fps 이상이면 충분). 더 빠른 이동이 생기면 나눠서 호출.
static func move_box(walls: PackedByteArray, size: Vector2i, pos: Vector2, delta: Vector2, r: float) -> Vector2:
	var p := pos
	for axis in [0, 1]:
		var d: float = delta[axis]
		if d == 0.0:
			continue
		var other: int = 1 - axis
		var lead: float = p[axis] + (r if d > 0 else -r) + d
		var lead_cell: int = floori(lead)
		var blocked := false
		for o in range(floori(p[other] - r), floori(p[other] + r - 0.0001) + 1):
			var c := Vector2i(lead_cell, o) if axis == 0 else Vector2i(o, lead_cell)
			if is_wall(walls, size, c):
				blocked = true
				break
		if blocked:
			p[axis] = (lead_cell - r - 0.001) if d > 0 else (lead_cell + 1 + r + 0.001)
		else:
			p[axis] += d
	return p


## 벽까지의 거리 (없으면 max_dist). dir은 정규화된 벡터.
static func ray(walls: PackedByteArray, size: Vector2i, from: Vector2, dir: Vector2, max_dist: float) -> float:
	var c := cell_of(from)
	var step := Vector2i(int(signf(dir.x)), int(signf(dir.y)))
	var t_max := Vector2(INF, INF)
	var t_delta := Vector2(INF, INF)
	for i in [0, 1]:
		if dir[i] != 0.0:
			t_delta[i] = absf(1.0 / dir[i])
			t_max[i] = ((c[i] + (1 if dir[i] > 0 else 0)) - from[i]) / dir[i]
	var t := 0.0
	while t <= max_dist:
		if is_wall(walls, size, c):
			return t
		if t_max.x < t_max.y:
			c.x += step.x
			t = t_max.x
			t_max.x += t_delta.x
		else:
			c.y += step.y
			t = t_max.y
			t_max.y += t_delta.y
	return max_dist


static func line_of_sight(walls: PackedByteArray, size: Vector2i, a: Vector2, b: Vector2) -> bool:
	var d := a.distance_to(b)
	return d < 0.001 or ray(walls, size, a, (b - a) / d, d) >= d


## 광선이 원(중심 c, 반지름 r)에 처음 닿는 거리. 안 닿으면 -1.
static func ray_circle(from: Vector2, dir: Vector2, c: Vector2, r: float) -> float:
	var t := (c - from).dot(dir)
	var d2 := (c - from).length_squared() - t * t
	if t < 0.0 or d2 > r * r:
		return -1.0
	return maxf(0.0, t - sqrt(r * r - d2))
