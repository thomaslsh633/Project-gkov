## 정찰 드론: 띄우기, 비행(고도·건물·담·신호 거리), 배터리, 돌아오기, 내려앉기. sim = RaidSim (drone, sky, loadout, events를 바꾼다).
## sim.drone이 비어 있으면 떠 있는 드론이 없다. {stack: 드론 아이템(떠 있는 동안 장비 칸에서 빠진다), pos: 층을 뺀 평면 위치, alt: 땅에서의 높이(m), facing,
## state: "fly" 조종 중 / "home" 혼자 돌아오는 중 / "down" 배터리가 떨어져 내려앉는 중, rise: 띄운 뒤 저절로 오르는 중}
## 수치는 아이템의 drone 블록에 있다. 건물 안으로는 들어가지 않는다.
extends RefCounted

const Grid = preload("res://core/grid.gd")
const Bag = preload("res://core/bag.gd")
const Lift = preload("res://core/lift.gd")
const Senses = preload("res://core/senses.gd")
const Inventory = preload("res://core/inventory.gd")

const SLOT := "drone"
const MIN_ALT := 1.2     # 낮은 엄폐물(1m)은 늘 넘어 다닌다
const TAKEOFF := 4.0     # 띄우면 고도 스틱을 만질 때까지 여기로 저절로 오른다
const ROOF := 0.15       # 지붕의 두께
const ROOF_GAP := 0.5    # 지붕 위로 이만큼은 떨어져 난다
const DOCK := 0.5        # 내게서 이 거리 안, DOCK_ALT 아래로 오면 받는다
const DOCK_ALT := Grid.STORY + 0.1  # 담 옆에 서 있으면 이보다 더 내려오지 못한다
const NEAR := 2.0        # 이만큼 가까워지면 내려오기 시작한다
const FALL := 5.0        # 배터리가 떨어지면 내려앉는 빠르기 (m/s)


static func piloting(sim) -> bool:
	return sim.drone.get("state") == "fly"


## 드론 버튼: 없으면 띄우고, 조종 중이면 회수하고, 돌아오는 중이면 다시 조종한다
static func press(sim) -> void:
	var d: Dictionary = sim.drone
	var stack = sim.loadout.equipment.get(SLOT)
	if not d.is_empty():
		if d.state == "fly":
			d.state = "home"
		elif d.state == "home" and _linked(sim):
			d.state = "fly"
			sim.player.search = -1
	elif stack != null and not outdoors(sim):
		sim.events.append({"type": "drone", "what": "indoors"})
	elif stack != null and float(stack.charge) <= 0.0:
		sim.events.append({"type": "drone", "what": "empty"})
	elif stack != null and sim.player.roll_left <= 0.0:
		open_sky(sim)
		sim.loadout.equipment[SLOT] = null
		sim.player.search = -1
		sim.drone = {"stack": stack, "pos": sim.player.pos, "alt": MIN_ALT, "facing": sim.player.facing, "state": "fly", "rise": true}


## input: 조종 중일 때 move(이동), climb(-1 하강 ~ 1 상승). drone은 늘
static func update(sim, dt: float, input: Dictionary) -> void:
	if input.get("drone", false):
		press(sim)
	var d: Dictionary = sim.drone
	if d.is_empty():
		return
	var def: Dictionary = sim.db.items[d.stack.id].drone
	var body: Vector2 = sim.flat(sim.player.pos)
	if d.state == "fly" and (not _linked(sim) or sim.events.any(func(e): return e.type == "player_hit")):
		d.state = "home"  # 맞으면 화면이 내 몸으로 돌아온다
	if d.state == "down":
		d.alt -= FALL * dt
		if d.alt <= _roof(sim, d.pos) + 0.1:
			_land(sim)
		return
	var climb := 0.0
	if d.state == "fly":
		var move: Vector2 = input.get("move", Vector2.ZERO).limit_length(1.0)
		climb = clampf(input.get("climb", 0.0), -1.0, 1.0)
		if absf(climb) >= float(sim.ctl.aim_dead):
			d.rise = false
		else:
			d.rise = d.rise and d.alt < TAKEOFF
			climb = 1.0 if d.rise else 0.0
		if move.length() > float(sim.ctl.move_dead):
			d.facing = move.normalized()
			_move(sim, d, move * float(def.speed) * dt, float(def.signal))
	else:
		var from: Vector2 = d.pos
		var way: Vector2 = (body - from).limit_length(float(def.speed) * dt)
		_move(sim, d, way, INF)
		if from.distance_to(d.pos) < way.length() / 2.0:
			climb = 1.0  # 막혔으면 넘어갈 수 있을 때까지 오른다
		elif d.pos.distance_to(body) < NEAR:
			climb = -1.0
	_climb(sim, d, climb * float(def.climb_speed) * dt, float(def.alt_max))
	d.stack.charge = maxf(0.0, float(d.stack.charge) - dt * (float(def.climb_drain) if climb > 0.0 else 1.0))
	if d.state == "home" and outdoors(sim) and d.pos.distance_to(body) <= DOCK and d.alt <= DOCK_ALT:
		stow(sim)
		sim.events.append({"type": "drone", "what": "docked"})
	elif d.stack.charge == 0.0:
		d.state = "down"
		sim.events.append({"type": "drone", "what": "dead"})


## 떠 있는 드론을 장비 칸에 넣는다. 그사이 다른 드론을 장착했으면 배낭으로
static func stow(sim) -> void:
	if sim.drone.is_empty():
		return
	var stack: Dictionary = sim.drone.stack
	sim.drone = {}
	if sim.loadout.equipment.get(SLOT) == null:
		sim.loadout.equipment[SLOT] = stack
	else:
		Bag.stow(sim, stack)


## HUD가 그릴 값. 드론이 없으면 빈 사전. state: "" 넣어 둠 (나머지는 sim.drone과 같다), charge: 배터리 0~1, body: 내 몸까지의 평면 거리와 방향
static func hud(sim) -> Dictionary:
	var stack = sim.drone.get("stack", sim.loadout.equipment.get(SLOT))
	if stack == null:
		return {}
	return {"state": sim.drone.get("state", ""), "charge": Inventory.gauge(stack, sim.db.items[stack.id]),
		"body": sim.flat(sim.player.pos) - sim.drone.get("pos", sim.flat(sim.player.pos))}


## floors층 건물의 지붕을 넘는 고도
static func over_roof(floors: int) -> float:
	return floors * Grid.STORY + ROOF + ROOF_GAP


## 내 몸이 건물 밖의 땅 위에 있는지: 여기서만 띄우고 받는다
static func outdoors(sim) -> bool:
	return sim.floor_of(sim.player.pos) == 0 and _roof(sim, sim.player.pos, 0.0) == 0.0


## 신호가 닿는지: 지하와 움직이는 엘리베이터에서는 조종할 수 없다
static func _linked(sim) -> bool:
	return sim.floor_of(sim.player.pos) >= 0 and Lift.riding(sim) < 0


## 그 자리 바로 아래의 지붕 높이 (없으면 0). wide: 건물 둘레로 이만큼까지 건물로 친다
static func _roof(sim, at: Vector2, wide := -1.0) -> float:
	var high := 0.0
	for b in sim.layout.get("buildings", []):
		if Rect2(b.rect).grow(wide if wide >= 0.0 else float(sim.rules.player.radius) + Grid.HALF).has_point(at):
			high = maxf(high, b.floors * Grid.STORY + ROOF)
	return high


## 땅이나 지붕의 높이 (그림자를 깔 자리)
static func ground(sim) -> float:
	return _roof(sim, sim.drone.pos, 0.0)


## 축별로 움직이며 고도보다 높은 건물과 담 앞에서 멈춘다. 내 몸에서 reach보다 멀어지지 않는다 (이미 더 멀면 그 거리까지)
static func _move(sim, d: Dictionary, delta: Vector2, reach: float) -> void:
	var body: Vector2 = sim.flat(sim.player.pos)
	var r := float(sim.rules.player.radius)
	var size := Vector2i(sim.layout.size.x, sim.rows)
	var to: Vector2 = body + (d.pos + delta - body).limit_length(maxf(reach, d.pos.distance_to(body)))
	for axis in 2:
		var step := Vector2.ZERO
		step[axis] = to[axis] - d.pos[axis]
		var at: Vector2 = d.pos + step if d.alt >= Grid.STORY else Grid.move_box(sim.sky[0].walls, size, d.pos, step, r)
		at = at.clamp(Vector2.ONE * r, Vector2(size) - Vector2.ONE * r)
		if _roof(sim, at) + ROOF_GAP <= d.alt:
			d.pos = at


static func _climb(sim, d: Dictionary, dy: float, top: float) -> void:
	var low := maxf(MIN_ALT, _roof(sim, d.pos) + ROOF_GAP)
	if d.alt >= Grid.STORY and d.alt + dy < Grid.STORY and _fenced(sim, d.pos):
		low = Grid.STORY  # 담 위로는 내려가지 않는다
	d.alt = clampf(d.alt + dy, low, top)


## 1층 높이로 내려가면 담에 걸리는 자리인지
static func _fenced(sim, at: Vector2) -> bool:
	var r := float(sim.rules.player.radius) + Grid.HALF
	return range(8).any(func(k):
		var far: float = r * (1.42 if k % 2 else 1.0)
		return Grid.ray(sim.sky[0].walls, Vector2i(sim.layout.size.x, sim.rows), at, Vector2.from_angle(k * PI / 4.0), far) < far)


## 내려앉은 드론은 주울 수 있는 더미가 된다: 걸어서 갈 수 있는 가장 가까운 야외 칸으로 (지붕 위면 미끄러져 내려온다)
static func _land(sim) -> void:
	var d: Dictionary = sim.drone
	sim.drone = {}
	var here := Grid.cell_of(d.pos)
	for r in maxi(sim.layout.size.x, sim.rows):  # 가까운 테두리부터
		for y in range(-r, r + 1):
			for x in range(-r, r + 1) if absi(y) == r else [-r, r]:
				var c := here + Vector2i(x, y)
				if Rect2i(0, 0, sim.layout.size.x, sim.rows).has_point(c) and not Grid.is_wall(sim.layout.walls, sim.layout.size, c) and _roof(sim, sim.center(c), 0.0) == 0.0 \
						and not sim.astar.get_id_path(sim.point_id(sim.layout.spawn), sim.point_id(c)).is_empty():
					Bag.put_down(sim, d.stack, sim.center(c))
					return


# ---------- 드론이 보는 것 ----------

## 하늘 지도: 층 높이마다 한 장 {walls, corners}. 1층은 지금 지도에서 엄폐물을 뺀 것, 그 위는 그 층이 있는 건물만 남기고 튼 것, 맨 위는 모두 트인 하늘.
## 그래서 드론은 자기보다 높은 건물에만 가리고, 같은 높이의 창과 열린 문 안은 들여다본다. 문이 여닫히면 Interact.set_door가 함께 고친다
static func open_sky(sim) -> void:
	if not sim.sky.is_empty():
		return
	var size := Vector2i(sim.layout.size.x, sim.rows)
	var houses: Array = sim.layout.get("buildings", [])
	var top: int = houses.reduce(func(n, b): return maxi(n, b.floors), 1)
	for f in top + 1:
		var walls: PackedByteArray = sim.layout.walls.slice(0, size.x * size.y)
		if f == 0:
			for i in walls.size():
				if walls[i] & 3 == Grid.COVER:
					walls[i] &= ~3
		else:
			walls.fill(Grid.OPEN)
			for b in houses.filter(func(h): return h.floors > f):
				for y in range(b.rect.position.y, b.rect.end.y + 1):
					for x in range(b.rect.position.x, b.rect.end.x + 1):
						var v: int = sim.layout.walls[(y + f * sim.rows) * size.x + x]
						walls[y * size.x + x] |= v if b.rect.has_point(Vector2i(x, y)) else v & ~3  # 남쪽과 동쪽 바깥 칸은 벽이 선 경계만
		sim.sky.append({"walls": walls, "corners": Senses.corners(walls, size, sim.rows)[0]})


## 드론의 고도가 몇 층 높이인지 (0 = 1층). 맨 위 = 가장 높은 지붕보다 위
static func band(sim) -> int:
	return mini(int(sim.drone.alt / Grid.STORY), sim.sky.size() - 1)


## Senses.eye의 드론 쪽: 사방을 본다
static func eye(sim) -> Dictionary:
	var d: Dictionary = sim.drone
	var level := band(sim)
	var far := float(sim.db.items[d.stack.id].drone.vision) * float(sim.cond.get("vision", 1.0))
	return {"walls": sim.sky[level].walls, "size": Vector2i(sim.layout.size.x, sim.rows), "pos": d.pos, "facing": d.facing, "half": PI, "near": far, "far": far,
		"corners": sim.sky[level].corners,
		"smokes": sim.smokes.filter(func(s): return sim.floor_of(s.pos) == level).map(func(s): return {"pos": sim.flat(s.pos), "r": s.r})}


## 그 자리가 드론에게서 지붕이나 바닥에 덮이지 않는지: 건물 안은 같은 높이의 층만, 야외는 땅 위 전부
static func uncovered(sim, at: Vector2) -> bool:
	var story: int = sim.floor_of(at)
	return story == (0 if _roof(sim, sim.flat(at), 0.0) == 0.0 else band(sim))
