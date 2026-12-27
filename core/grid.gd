## 격자 지도 연산 (1칸 = 1m). walls: 가로*세로 PackedByteArray에 칸 종류. 지도 밖은 벽으로 본다.
extends RefCounted

const OPEN := 0
const WALL := 1    # 이동·시야·총알을 모두 막는다
const COVER := 2   # 낮은 엄폐물: 이동과 총알을 막고 시야는 통과한다
const DOOR := 3    # 잠긴 문: 열기 전에는 벽과 같다
const GRASS := 4   # 풀: 아무것도 막지 않는다 (안에 가만히 있으면 숨는다)
const OVER_COVER := 1.6  # 쏜 사람에게서 이 거리(m) 안의 엄폐물은 넘겨 쏜다


static func at(walls: PackedByteArray, size: Vector2i, c: Vector2i) -> int:
	return WALL if c.x < 0 or c.y < 0 or c.x >= size.x or c.y >= size.y else walls[c.y * size.x + c.x]


## 걸어서 지나갈 수 없는 칸
static func is_wall(walls: PackedByteArray, size: Vector2i, c: Vector2i) -> bool:
	return not at(walls, size, c) in [OPEN, GRASS]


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
## cover_from: 이 거리부터는 낮은 엄폐물에도 막힌다. 시야 = INF(안 막힘), 총알 = OVER_COVER, 폭발 = 0
static func ray(walls: PackedByteArray, size: Vector2i, from: Vector2, dir: Vector2, max_dist: float, cover_from := INF) -> float:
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
		var v := at(walls, size, c)
		if v == WALL or v == DOOR or (v == COVER and t > 0.0 and t >= cover_from):  # 시작 칸의 엄폐물은 이미 넘어온 것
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


static func line_of_sight(walls: PackedByteArray, size: Vector2i, a: Vector2, b: Vector2, cover_from := INF) -> bool:
	var d := a.distance_to(b)
	return d < 0.001 or ray(walls, size, a, (b - a) / d, d, cover_from) >= d


## 광선이 원(중심 c, 반지름 r)에 처음 닿는 거리. 안 닿으면 -1.
static func ray_circle(from: Vector2, dir: Vector2, c: Vector2, r: float) -> float:
	var t := (c - from).dot(dir)
	var d2 := (c - from).length_squared() - t * t
	if t < 0.0 or d2 > r * r:
		return -1.0
	return maxf(0.0, t - sqrt(r * r - d2))
