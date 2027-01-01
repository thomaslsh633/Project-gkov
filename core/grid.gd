## 격자 지도 연산 (1칸 = 1m, 캐릭터 키 1.8m). 지도 밖은 벽으로 본다.
## walls: 가로*세로 PackedByteArray. 한 바이트에 칸의 종류와, 그 칸의 북쪽·서쪽 경계에 선 얇은 벽을 함께 담는다
## (남쪽·동쪽 경계는 이웃 칸의 북쪽·서쪽). 건물의 벽은 모두 경계에 서고, 칸을 통째로 막는 것은 엄폐물과 지도의 빈 곳뿐이다.
extends RefCounted

const OPEN := 0
const WALL := 1    # 이동·시야·총알을 모두 막는다
const COVER := 2   # 낮은 엄폐물·난간: 이동을 막고 총알은 얼마쯤 막는다(rules.cover_block). 시야는 통과한다
const GRASS := 3   # 풀 (칸에만): 아무것도 막지 않는다 (안에 가만히 있으면 숨는다)
const THIN := 3    # 얇은 석고 벽 (경계에만): 벽과 같지만 총알이 뚫고 지나갈 수 있다 (core/props.gd)
const DOOR := 4    # 닫힌 문 (경계에만): 벽과 같다. 열면 OPEN이 된다
const STEP := 5    # 층계참 한가운데 (경계에만): 동쪽으로 넘으면 위층, 서쪽으로 넘으면 아래층. 건너편은 다른 층이라 보이지 않는다
const WINDOW := 6  # 유리 있는 창 (경계에만): 이동만 막고 시야와 총알은 지나간다. 총알이 지나가면 SILL이 된다
const SILL := 7    # 유리가 깨진 창 (경계에만)
const OVER_COVER := 1.6  # 쏜 사람에게서 이 거리(m) 안의 엄폐물은 넘겨 쏜다
const STORY := 2.4        # 건물 한 층의 높이 (m)
const SILL_HEIGHT := 0.9  # 바닥에서 창턱까지 (m)
const HALF := 0.12       # 경계에 선 벽 두께의 절반 (m)
const INSIDE := 0.01     # 벽 칸이나 지도 끝에 닿은 광선은 HALF의 이만큼(약 1mm) 앞에서 멈춘다. 꼭 경계선이면 소수 오차로 이웃 층의 줄이 된다


## 칸의 종류
static func at(walls: PackedByteArray, size: Vector2i, c: Vector2i) -> int:
	return WALL if c.x < 0 or c.y < 0 or c.x >= size.x or c.y >= size.y else walls[c.y * size.x + c.x] & 3


static func put(walls: PackedByteArray, size: Vector2i, c: Vector2i, kind: int) -> void:
	walls[c.y * size.x + c.x] = walls[c.y * size.x + c.x] & ~3 | kind


## 칸 c의 dir 쪽 경계에 선 것 (OPEN이면 트여 있다)
static func side(walls: PackedByteArray, size: Vector2i, c: Vector2i, dir: Vector2i) -> int:
	if dir.x > 0 or dir.y > 0:
		c += dir
	if c.x < 0 or c.y < 0 or c.x >= size.x or c.y >= size.y:
		return OPEN
	return walls[c.y * size.x + c.x] >> (2 if dir.x == 0 else 5) & 7


static func put_side(walls: PackedByteArray, size: Vector2i, c: Vector2i, dir: Vector2i, kind: int) -> void:
	if dir.x > 0 or dir.y > 0:
		c += dir
	var i := c.y * size.x + c.x
	var shift := 2 if dir.x == 0 else 5
	walls[i] = walls[i] & ~(7 << shift) | kind << shift


## 칸 전체가 막혀 있는지
static func is_wall(walls: PackedByteArray, size: Vector2i, c: Vector2i) -> bool:
	return at(walls, size, c) in [WALL, COVER]


## c에서 dir로 한 칸 걸어 닿는 칸. 층계참을 넘으면 위아래층의 칸이다 (한 층 = rows줄, 1층의 아래는 맨 끝 줄들인 지하). 막혀 있으면 c 그대로
static func walk(walls: PackedByteArray, size: Vector2i, rows: int, c: Vector2i, dir: Vector2i, doors_open := false) -> Vector2i:
	var kind := side(walls, size, c, dir)
	var n := c + dir
	if kind == STEP:
		n.y = posmod(n.y + rows * dir.x, size.y)
	elif kind != OPEN and not (kind == DOOR and doors_open):
		return c
	return c if is_wall(walls, size, n) else n


## 칸 범위 r의 안과 둘레에 선 kind 벽을 곧은 줄마다 하나로 이은 평면 사각형들 (두께 포함). 꺾이는 곳은 모서리까지 채운다
static func runs(walls: PackedByteArray, size: Vector2i, r: Rect2i, kind: int) -> Array[Rect2]:
	var out: Array[Rect2] = []
	for axis in [0, 1]:  # 0 = 가로로 뻗은 벽(칸의 북쪽 경계), 1 = 세로로 뻗은 벽(칸의 서쪽 경계)
		var along := Vector2i.RIGHT if axis == 0 else Vector2i.DOWN
		var over := Vector2i.DOWN if axis == 0 else Vector2i.RIGHT
		for line in r.size[1 - axis] + 1:
			var start := -1
			for k in r.size[axis] + 1:
				var c := r.position + over * line + along * k
				var on := k < r.size[axis] and side(walls, size, c, -over) == kind
				if on and start < 0:
					start = k
				elif not on and start >= 0:
					var a := c - along * (k - start)
					var ends := []
					for v in [a, c]:  # 끝에 직각으로 만나는 벽이 있으면 그 두께만큼 더 뻗는다
						ends.append(HALF if kind in [side(walls, size, v, -along), side(walls, size, v - over, -along)] else 0.0)
					out.append(Rect2(Vector2(a) - Vector2(along) * ends[0] - Vector2(over) * HALF,
							Vector2(along) * (k - start + ends[0] + ends[1]) + Vector2(over) * HALF * 2.0))
					start = -1
	return out


static func cell_of(p: Vector2) -> Vector2i:
	return Vector2i(floori(p.x), floori(p.y))


## 반지름 r 정사각형 몸체를 축별로 움직이고 벽에 닿으면 접촉면에서 멈춘다.
## 문설주나 모퉁이에 몸의 끝만 걸렸으면 트인 쪽으로 살짝 밀어 준다: 1m 폭 문을 터치 스틱으로 지나갈 수 있게.
## shortcut: 한 번에 0.5칸 미만 이동을 가정한다 (9m/s, 30fps 이상이면 충분). 더 빠른 이동이 생기면 나눠서 호출.
static func move_box(walls: PackedByteArray, size: Vector2i, pos: Vector2, delta: Vector2, r: float) -> Vector2:
	var p := pos
	for axis in [0, 1]:
		var d: float = delta[axis]
		if d == 0.0:
			continue
		var go := _reach(walls, size, p, axis, d, r, r)
		if go != d and _reach(walls, size, p, axis, d, r, 0.05) == d:  # 몸 한가운데 앞은 트여 있다
			var other: int = 1 - axis
			var shift := clampf(floorf(p[other]) + 0.5 - p[other], -absf(d), absf(d))
			if shift != 0.0:
				p[other] += _reach(walls, size, p, other, shift, r, r)
		p[axis] += go
	return p


## 앞뒤 반지름 r, 옆 반폭 wide인 몸이 axis 쪽으로 d만큼 가려 할 때 실제로 갈 수 있는 거리 (부호 있음)
static func _reach(walls: PackedByteArray, size: Vector2i, p: Vector2, axis: int, d: float, r: float, wide: float) -> float:
	var s := 1 if d > 0.0 else -1
	var other := 1 - axis
	var lo: float = p[other] - wide
	var hi: float = p[other] + wide
	var front: float = p[axis] + r * s
	var room := absf(d)
	var cell := floori(front + d)                       # 앞면이 들어갈 칸
	var into: float = ((cell if s > 0 else cell + 1) - front) * s  # 그 칸까지 남은 거리. 이미 들어와 있으면 음수
	var line := floori(front + d + HALF) if s > 0 else ceili(front + d - HALF)  # 앞을 가로지르는 벽이 설 수 있는 선
	for k in range(floori(lo), floori(hi - 0.0001) + 1):
		if into > -0.01 and is_wall(walls, size, Vector2i(cell, k) if axis == 0 else Vector2i(k, cell)):
			room = minf(room, into - 0.001)
		if (line - p[axis]) * s > 0.0 and _solid(walls, size, axis, line, k):
			room = minf(room, (line - front) * s - HALF - 0.001)
	if into > -0.01:  # 옆으로 뻗은 벽의 끝
		for k in range(ceili(lo - HALF), floori(hi + HALF) + 1):
			if _solid(walls, size, other, k, cell):
				room = minf(room, into - 0.001)
	return d if room == absf(d) else maxf(0.0, room) * s


## axis에 수직인 선 line 위, k번째 칸 자리에 지나갈 수 없는 벽이 서 있는지
static func _solid(walls: PackedByteArray, size: Vector2i, axis: int, line: int, k: int) -> bool:
	var c := Vector2i(line, k) if axis == 0 else Vector2i(k, line)
	return not side(walls, size, c, Vector2i.LEFT if axis == 0 else Vector2i.UP) in [OPEN, STEP]


## 벽 앞면까지의 거리 (없으면 max_dist). dir은 정규화된 벡터.
## cover_from: 이 거리부터는 낮은 엄폐물에도 막힌다. 시야와 넘어가는 총알 = INF(안 막힘), 낮게 나는 총알 = OVER_COVER, 폭발 = 0
## 시야 다각형이 한 프레임에 수백 번 부르므로 at·side를 풀어 썼다
static func ray(walls: PackedByteArray, size: Vector2i, from: Vector2, dir: Vector2, max_dist: float, cover_from := INF) -> float:
	var x := floori(from.x)
	var y := floori(from.y)
	if x < 0 or y < 0 or x >= size.x or y >= size.y or walls[y * size.x + x] & 3 == WALL:
		return 0.0
	var dx := absf(1.0 / dir.x) if dir.x != 0.0 else INF
	var dy := absf(1.0 / dir.y) if dir.y != 0.0 else INF
	var tx := INF if dx == INF else (x + 1 - from.x if dir.x > 0.0 else from.x - x) * dx
	var ty := INF if dy == INF else (y + 1 - from.y if dir.y > 0.0 else from.y - y) * dy
	var i := y * size.x + x
	while true:
		var t: float
		var edge: int
		var skin: float  # 벽 두께만큼 앞에서 멈춘다
		if tx < ty:
			t = tx
			if t >= max_dist:
				return max_dist
			tx += dx
			skin = HALF * dx
			if dir.x > 0.0:
				x += 1
				i += 1
				if x >= size.x:
					return maxf(0.0, t - skin * INSIDE)
				edge = walls[i] >> 5
			else:
				edge = walls[i] >> 5
				x -= 1
				i -= 1
				if x < 0:
					return maxf(0.0, t - skin * INSIDE)
		else:
			t = ty
			if t >= max_dist:
				return max_dist
			ty += dy
			skin = HALF * dy
			if dir.y > 0.0:
				y += 1
				i += size.x
				if y >= size.y:
					return maxf(0.0, t - skin * INSIDE)
				edge = walls[i] >> 2 & 7
			else:
				edge = walls[i] >> 2 & 7
				y -= 1
				i -= size.x
				if y < 0:
					return maxf(0.0, t - skin * INSIDE)
		if edge != OPEN and edge < WINDOW and (edge != COVER or t >= cover_from):
			return maxf(0.0, t - skin)
		var kind := walls[i] & 3
		if kind == WALL or (kind == COVER and t >= cover_from):
			return maxf(0.0, t - skin * INSIDE)
	return max_dist


## 광선이 멈춘 자리 from(ray가 돌려준 곳)에서 dir 쪽으로 처음 닿는 막힌 것 {cell, dir: 경계면 LEFT나 UP·칸이면 ZERO, thin: 얇은 벽인지, dist: 그 경계까지}.
## 멈춘 까닭이 칸이나 경계가 아니면(지도 끝, 바닥판, 창턱) 빈 사전
static func struck(walls: PackedByteArray, size: Vector2i, from: Vector2, dir: Vector2) -> Dictionary:
	var c := cell_of(from)
	var go := Vector2i(1 if dir.x > 0.0 else -1, 1 if dir.y > 0.0 else -1)
	while true:
		var t := Vector2(((c.x + maxi(go.x, 0)) - from.x) / dir.x if dir.x != 0.0 else INF, ((c.y + maxi(go.y, 0)) - from.y) / dir.y if dir.y != 0.0 else INF)
		var axis := 0 if t.x < t.y else 1
		var step := Vector2i(go.x, 0) if axis == 0 else Vector2i(0, go.y)
		var n := c + step
		var skin := HALF / absf(dir[axis])
		if t[axis] > skin + 0.01 and t[1 - axis] > HALF / maxf(absf(dir[1 - axis]), 0.0001) + 0.01 or n.x < 0 or n.y < 0 or n.x >= size.x or n.y >= size.y:
			return {}
		var edge := side(walls, size, c, step)
		if t[axis] <= skin + 0.01 and edge in [WALL, COVER, THIN, DOOR, STEP]:
			return {"cell": Vector2i(maxi(c.x, n.x), maxi(c.y, n.y)), "dir": -step.abs(), "thin": edge == THIN, "dist": maxf(t[axis], 0.0)}
		if t[axis] <= skin * INSIDE + 0.01 and is_wall(walls, size, n):
			return {"cell": n, "dir": Vector2i.ZERO, "thin": false, "dist": maxf(t[axis], 0.0)}
		c = n
	return {}


static func line_of_sight(walls: PackedByteArray, size: Vector2i, a: Vector2, b: Vector2, cover_from := INF) -> bool:
	var d := a.distance_to(b)
	return d < 0.001 or ray(walls, size, a, (b - a) / d, d, cover_from) >= d - 0.01


## 반폭 r인 네모난 몸이 a에서 b까지 곧게 걸어갈 수 있는지: 스치는 칸이 모두 비어 있고 그 칸들 사이에 벽·문·창·계단이 없다 (한 층 안에서만)
static func fits(walls: PackedByteArray, size: Vector2i, a: Vector2, b: Vector2, r: float) -> bool:
	var top := floori(minf(a.y, b.y) - r)
	var end := floori(maxf(a.y, b.y) + r)
	if top < 0 or end >= size.y or minf(a.x, b.x) - r < 0.0 or maxf(a.x, b.x) + r >= size.x:
		return false
	var up0 := 1  # 바로 윗줄에서 스친 칸의 범위
	var up1 := 0
	for y in range(top, end + 1):
		var t0 := 0.0
		var t1 := 1.0
		if absf(a.y - b.y) > 0.001:  # 몸이 이 줄에 걸쳐 있는 구간
			var p := (y - r - a.y) / (b.y - a.y)
			var q := (y + 1 + r - a.y) / (b.y - a.y)
			t0 = clampf(minf(p, q), 0.0, 1.0)
			t1 = clampf(maxf(p, q), 0.0, 1.0)
		var from := lerpf(a.x, b.x, t0)
		var to := lerpf(a.x, b.x, t1)
		var x0 := floori(minf(from, to) - r)
		var x1 := floori(maxf(from, to) + r)
		for x in range(x0, x1 + 1):
			var w := walls[y * size.x + x]
			if w & 3 in [WALL, COVER] or (x > x0 and w >> 5 & 7 != OPEN) or (x >= up0 and x <= up1 and w >> 2 & 7 != OPEN):
				return false
		up0 = x0
		up1 = x1
	return true


## 선분 a→b가 넘는 창들(유리가 있든 없든)의 경계 [[칸, LEFT나 UP]]. 벽은 따지지 않는다
static func windows(walls: PackedByteArray, size: Vector2i, a: Vector2, b: Vector2) -> Array:
	var out := []
	for axis in [0, 1]:
		if a[axis] == b[axis]:
			continue
		for line in range(ceili(minf(a[axis], b[axis])), floori(maxf(a[axis], b[axis])) + 1):
			var p := a.lerp(b, (line - a[axis]) / (b[axis] - a[axis]))
			var c := Vector2i(line, floori(p.y)) if axis == 0 else Vector2i(floori(p.x), line)
			var dir := Vector2i.LEFT if axis == 0 else Vector2i.UP
			if side(walls, size, c, dir) >= WINDOW:
				out.append([c, dir])
	return out


## 광선이 원(중심 c, 반지름 r)에 처음 닿는 거리. 안 닿으면 -1.
static func ray_circle(from: Vector2, dir: Vector2, c: Vector2, r: float) -> float:
	var t := (c - from).dot(dir)
	var d2 := (c - from).length_squared() - t * t
	if t < 0.0 or d2 > r * r:
		return -1.0
	return maxf(0.0, t - sqrt(r * r - d2))
