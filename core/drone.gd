## 정찰 드론: 띄우기, 비행(고도·건물 안팎·계단·신호 거리), 배터리, 돌아오기, 부서지기, 내려앉기. sim = RaidSim (drone, sky, loadout, events를 바꾼다).
## sim.drone이 비어 있으면 떠 있는 드론이 없다. {stack: 드론 아이템(떠 있는 동안 장비 칸에서 빠진다), pos: 층을 뺀 평면 위치, alt: 땅에서의 높이(m), facing,
## story: 건물 안이면 몇 층(0 = 1층), 밖이면 -1, state: "fly" 조종 중 / "home" 혼자 돌아오는 중 / "down" 배터리가 떨어졌거나 부서져 내려가는 중,
## rise: 띄운 뒤 저절로 오르는 중, buzz: 다음 소리까지, think·way·goal: 돌아오는 길 (_plan)}
## 건물에는 트인 출입구, 열린 문, 깨진 창으로만 드나든다. 수치는 아이템의 drone 블록에 있다. 적이 알아보고 쏘는 것은 enemy_ai.gd와 gunplay.gd.
extends RefCounted

const Grid = preload("res://core/grid.gd")
const Lighting = preload("res://core/lighting.gd")
const Bag = preload("res://core/bag.gd")
const Lift = preload("res://core/lift.gd")
const MapGen = preload("res://core/map_gen.gd")
const Senses = preload("res://core/senses.gd")
const EnemyAI = preload("res://core/enemy_ai.gd")
const Inventory = preload("res://core/inventory.gd")

const SLOT := "drone"
const MIN_ALT := 1.2     # 낮은 엄폐물(1m)은 늘 넘어 다닌다
const MAX_IN := 1.9      # 건물 안에서는 바닥에서 여기까지: 문과 창의 윗선(2m) 아래라 어디로든 드나든다
const SETTLE := 8.0      # 건물에 들어서며 그 높이로 맞추는 빠르기 (m/s)
const TAKEOFF := 4.0     # 띄우면 고도 스틱을 만질 때까지 여기로 저절로 오른다
const ROOF := 0.15       # 지붕의 두께
const ROOF_GAP := 0.5    # 지붕 위로 이만큼은 떨어져 난다
const DOCK := 0.5        # 내게서 이 거리 안, DOCK_ALT 아래로 오면 받는다
const DOCK_ALT := Grid.STORY + 0.1  # 담 옆에 서 있으면 이보다 더 내려오지 못한다
const NEAR := 2.0        # 이만큼 가까워지면 내려오기 시작한다
const FALL := 5.0        # 배터리가 떨어지거나 부서지면 내려가는 빠르기 (m/s)
const HIT_R := 0.3       # 총알이 이만큼 가까이 지나가면 맞는다
const BUZZ_SEC := 1.0    # 날개 소리를 적에게 들려주는 간격
const PLAN_SEC := 0.5    # 돌아오는 길을 다시 찾는 간격. shortcut: 큰 건물은 한 번에 3ms(개발 컴퓨터), 폰에서 이때 끊기면 내 칸이나 문이 바뀔 때만 다시 찾기
const AT := 0.05         # 길의 한 점에 닿았다고 보는 거리. 문밖 칸의 가운데는 벽에서 겨우 0.08 떨어져 있다


static func piloting(sim) -> bool:
	return sim.drone.get("state") == "fly"


## 드론 버튼: 없으면 띄우고, 조종 중이면 회수하고, 돌아오는 중이면 다시 조종한다
static func press(sim) -> void:
	var d: Dictionary = sim.drone
	var stack = sim.loadout.equipment.get(SLOT)
	if not d.is_empty():
		if d.state == "fly":
			d.state = "home"
			d.think = 0.0
		elif d.state == "home" and _linked(sim):
			d.state = "fly"
			sim.player.search = -1
		return
	if stack == null:
		return
	var at: Vector2 = sim.flat(sim.player.pos)
	var why := ""
	if not _linked(sim) or sim.lifts.any(func(l): return Rect2(l.rect).has_point(at)):
		why = "signal"
	elif float(stack.dur) <= 0.0:
		why = "broken"
	elif float(stack.charge) <= 0.0:
		why = "empty"
	if why != "":
		sim.events.append({"type": "drone", "what": why})
	elif sim.player.roll_left <= 0.0:
		open_sky(sim)
		sim.loadout.equipment[SLOT] = null
		sim.player.search = -1
		var story: int = sim.floor_of(sim.player.pos)
		var inside := not _house(sim, at, story, _skin(sim)).is_empty()
		sim.drone = {"stack": stack, "pos": at, "alt": MapGen.height(sim.layout, story, at) + MIN_ALT, "facing": sim.player.facing, "story": story if inside else -1,
			"state": "fly", "rise": not inside, "buzz": 0.0, "think": 0.0, "way": [], "goal": Vector3.ZERO}


## input: 조종 중일 때 move(이동), climb(-1 하강 ~ 1 상승). drone은 늘
static func update(sim, dt: float, input: Dictionary) -> void:
	if input.get("drone", false):
		press(sim)
	var d: Dictionary = sim.drone
	if d.is_empty():
		return
	var def: Dictionary = sim.db.items[d.stack.id].drone
	if d.state == "fly" and (not _linked(sim) or sim.events.any(func(e): return e.type == "player_hit")):
		d.state = "home"  # 맞으면 화면이 내 몸으로 돌아온다
		d.think = 0.0
	if d.state == "down":
		d.alt -= FALL * dt
		if d.alt <= ground(sim) + 0.1:
			_land(sim)
		return
	var climb := 0.0
	var was: float = d.alt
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
			_move(sim, d, move * float(def.speed) * dt, float(def.signal), true)
	else:
		climb = _return(sim, d, dt, def)
	_climb(sim, d, climb * float(def.climb_speed) * dt, float(def.alt_max), dt)
	d.stack.charge = maxf(0.0, float(d.stack.charge) - dt / float(sim.rules.me.drone) * (float(def.climb_drain) if d.alt > was + 0.001 else 1.0))
	d.buzz -= dt
	if d.buzz <= 0.0:  # 높이 날수록 덜 들린다
		d.buzz = BUZZ_SEC
		EnemyAI.hear(sim, on_map(sim), sqrt(maxf(0.0, pow(float(def.noise), 2.0) - pow(d.alt - maxi(d.story, 0) * Grid.STORY, 2.0))))
	if d.state == "home" and _beside_me(sim):
		stow(sim)
		sim.events.append({"type": "drone", "what": "docked"})
	elif d.stack.charge == 0.0:
		d.state = "down"
		sim.events.append({"type": "drone", "what": "dead"})


## 총에 맞았다. 체력이 다하면 떨어지고, 고칠 때까지 띄울 수 없다
static func hurt(sim, damage: float) -> void:
	var d: Dictionary = sim.drone
	d.stack.dur = maxf(0.0, float(d.stack.dur) - damage)
	sim.events.append({"type": "drone_hit", "damage": damage, "at": Vector3(d.pos.x, d.alt, d.pos.y)})
	if d.stack.dur == 0.0:
		d.state = "down"
		sim.events.append({"type": "drone", "what": "crash"})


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


## HUD가 그릴 값. 드론이 없으면 빈 사전. state: "" 넣어 둠 (나머지는 sim.drone과 같다), charge: 배터리 0~1, hp: 체력 0~1, body: 내 몸까지의 평면 거리와 방향
static func hud(sim) -> Dictionary:
	var stack = sim.drone.get("stack", sim.loadout.equipment.get(SLOT))
	if stack == null:
		return {}
	var def: Dictionary = sim.db.items[stack.id]
	return {"state": sim.drone.get("state", ""), "charge": Inventory.battery(stack, def), "hp": float(stack.dur) / Inventory.max_durability(def),
		"body": sim.flat(sim.player.pos) - sim.drone.get("pos", sim.flat(sim.player.pos))}


## 드론이 있는 자리의 지도 좌표 (건물 밖이면 그 아래의 땅)
static func on_map(sim) -> Vector2:
	return sim.drone.pos + Vector2(0, maxi(sim.drone.story, 0) * sim.rows)


## floors층 건물의 지붕을 넘는 고도
static func over_roof(floors: int) -> float:
	return floors * Grid.STORY + ROOF + ROOF_GAP


## 바로 아래 바닥, 땅, 지붕의 높이 (그림자를 깔 자리)
static func ground(sim) -> float:
	var d: Dictionary = sim.drone
	return MapGen.height(sim.layout, d.story, d.pos) if d.story >= 0 else _roof(sim, d.pos, 0.0)


## 내 몸이 건물 밖의 땅이나 옥상에 있는지
static func outdoors(sim) -> bool:
	return sim.floor_of(sim.player.pos) >= 0 and _house(sim, sim.flat(sim.player.pos), sim.floor_of(sim.player.pos)).is_empty()


## 신호가 닿는지: 지하와 움직이는 엘리베이터에서는 조종할 수 없다
static func _linked(sim) -> bool:
	return sim.floor_of(sim.player.pos) >= 0 and Lift.riding(sim) < 0


## 돌아온 드론을 받을 수 있는지
static func _beside_me(sim) -> bool:
	var d: Dictionary = sim.drone
	return d.pos.distance_to(sim.flat(sim.player.pos)) <= DOCK and (sim.floor_of(sim.player.pos) == d.story if d.story >= 0 else outdoors(sim) and d.alt <= MapGen.height(sim.layout, sim.floor_of(sim.player.pos), sim.flat(sim.player.pos)) + DOCK_ALT)


## 몸의 가운데에서 벽에 닿기까지의 거리 (벽 두께의 절반까지)
static func _skin(sim) -> float:
	return float(sim.rules.player.radius) + Grid.HALF


## 평면 자리 at이 들어 있는, 지붕 덮인 story층이 있는 건물 (없으면 빈 사전). wide: 건물 둘레로 이만큼까지 건물로 친다
static func _house(sim, at: Vector2, story: int, wide := 0.0) -> Dictionary:
	for b in sim.layout.get("buildings", []):
		if story >= 0 and MapGen.covered(b) > story and Rect2(b.rect).grow(wide).has_point(at):
			return b
	return {}


## 그 자리 바로 아래의 지붕 높이 (없으면 0)
static func _roof(sim, at: Vector2, wide: float) -> float:
	var b := _house(sim, at, 0, wide)
	return 0.0 if b.is_empty() else MapGen.covered(b) * Grid.STORY + ROOF + MapGen.pitch(b, at)


## 축별로 움직이며 지금 높이의 벽과 담, 고도보다 높은 지붕 앞에서 멈춘다. 내 몸에서 reach보다 멀어지지 않는다 (이미 더 멀면 그 거리까지).
## enter: 트인 자리를 만나면 건물로 들어간다. 계단에서는 사람처럼 층계참을 넘어 위아래층으로 간다
static func _move(sim, d: Dictionary, delta: Vector2, reach: float, enter: bool) -> void:
	var body: Vector2 = sim.flat(sim.player.pos)
	var r := float(sim.rules.player.radius)
	var size := Vector2i(sim.layout.size.x, sim.rows)
	var level := band(sim)
	var walls: PackedByteArray = sim.sky[level].walls
	var was: Vector2 = d.pos
	var to: Vector2 = body + (d.pos + delta - body).limit_length(maxf(reach, d.pos.distance_to(body)))
	for axis in 2:
		var step := Vector2.ZERO
		step[axis] = to[axis] - d.pos[axis]
		var at := Grid.move_box(walls, size, d.pos, step, r).clamp(Vector2.ONE * r, Vector2(size) - Vector2.ONE * r)
		var b := _house(sim, at, 0, _skin(sim))
		if sim.lifts.any(func(l): return Rect2(l.rect).has_point(at)) and d.alt < over_roof(MapGen.covered(b)):
			continue  # 엘리베이터에는 들어가지 않는다
		if b.is_empty() or (enter and MapGen.covered(b) > level) or d.alt >= over_roof(MapGen.covered(b)):
			d.pos = at
	var over := Vector2i(Grid.cell_of(d.pos).x - Grid.cell_of(was).x, 0)
	if over.x != 0 and Grid.side(walls, size, Grid.cell_of(was), over) == Grid.STEP:
		if level + over.x < 0 or _house(sim, d.pos, level + over.x).is_empty():  # 지하로는 신호가 닿지 않고, 맨 위층 난간 너머에서는 오를 층이 없다
			d.pos = was
		else:
			d.story = level + over.x
	else:
		d.story = level if not _house(sim, d.pos, level, _skin(sim)).is_empty() else -1


static func _climb(sim, d: Dictionary, dy: float, top: float, dt: float) -> void:
	if d.story >= 0:
		var floor := MapGen.height(sim.layout, d.story, d.pos)
		d.alt = move_toward(d.alt, clampf(d.alt + dy, floor + MIN_ALT, floor + MAX_IN), SETTLE * dt)
		return
	var low := maxf(MIN_ALT, _roof(sim, d.pos, _skin(sim)) + ROOF_GAP)
	if d.alt >= Grid.STORY and d.alt + dy < Grid.STORY and _fenced(sim, d.pos):
		low = Grid.STORY  # 담 위로는 내려가지 않는다
	d.alt = clampf(d.alt + dy, low, top)


## 1층 높이로 내려가면 담에 걸리는 자리인지
static func _fenced(sim, at: Vector2) -> bool:
	return range(8).any(func(k):
		var far := _skin(sim) * (1.42 if k % 2 else 1.0)
		return Grid.ray(sim.sky[0].walls, Vector2i(sim.layout.size.x, sim.rows), at, Vector2.from_angle(k * PI / 4.0), far) < far)


## 내려앉거나 떨어진 드론은 주울 수 있는 더미가 된다: 걸어서 갈 수 있는 가장 가까운 칸으로. 건물 안이면 그 층, 밖이면 야외 (지붕 위면 미끄러져 내려온다)
static func _land(sim) -> void:
	var d: Dictionary = sim.drone
	var row := Vector2i(0, maxi(d.story, 0) * sim.rows)
	var here := Grid.cell_of(d.pos)
	sim.drone = {}
	for r in maxi(sim.layout.size.x, sim.rows):  # 가까운 테두리부터
		for y in range(-r, r + 1):
			for x in range(-r, r + 1) if absi(y) == r else [-r, r]:
				var c := here + Vector2i(x, y)
				if Rect2i(0, 0, sim.layout.size.x, sim.rows).has_point(c) and not Grid.is_wall(sim.layout.walls, sim.layout.size, c + row) \
						and _house(sim, sim.center(c), maxi(d.story, 0)).is_empty() == (d.story < 0) \
						and not sim.astar.get_id_path(sim.point_id(sim.layout.spawn), sim.point_id(c + row)).is_empty():
					Bag.put_down(sim, d.stack, sim.center(c + row))
					return


# ---------- 돌아오는 길 ----------

## 혼자 돌아오는 드론을 움직이고 고도 입력(-1~1)을 돌려준다. 건물 안에서는 찾아 둔 길(way)을, 밖에서는 goal로 곧장 가며 막히면 넘어간다
static func _return(sim, d: Dictionary, dt: float, def: Dictionary) -> float:
	var step := float(def.speed) * dt
	d.think -= dt
	if d.think <= 0.0:
		d.think = PLAN_SEC
		_plan(sim, d)
	while not d.way.is_empty() and d.pos.distance_to(d.way[0]) < AT:
		d.way.pop_front()
	var body: Vector2 = sim.flat(sim.player.pos)
	if not d.way.is_empty():
		_move(sim, d, (d.way[0] - d.pos).limit_length(step), INF, true)
		return 0.0
	if d.story >= 0:  # 나와 같은 칸까지 왔거나, 문이 닫혀 길이 없다 (열릴 때까지 떠서 기다린다)
		if d.story == sim.floor_of(sim.player.pos) and d.pos.distance_to(body) < NEAR:
			_move(sim, d, (body - d.pos).limit_length(step), INF, true)
		return 0.0
	var from: Vector2 = d.pos
	var goal := Vector2(d.goal.x, d.goal.z) if d.goal.y > 0.0 else body
	var way := (goal - from).limit_length(step)
	_move(sim, d, way, INF, false)
	if from.distance_to(d.pos) < way.length() / 2.0:
		return 1.0
	if d.pos.distance_to(goal) >= NEAR:
		return 0.0
	if d.goal.y > 0.0 and d.pos.distance_to(goal) < AT and absf(d.alt - d.goal.y) < AT:
		d.think = 0.0  # 들어갈 자리 앞이다: 안쪽 길을 찾는다
	return clampf((d.goal.y - d.alt) / (float(def.climb_speed) * dt), -1.0, 1.0)


## way: 건물 안에서 지나갈 칸들의 가운데. 내가 같은 건물에 있고 길이 있으면 나에게, 아니면 밖으로.
## goal: 밖에서 향할 곳 (x, 고도, y). 내가 건물 안이면 내게 이어지는 문이나 깨진 창의 바깥, 고도 0이면 내 머리 위
static func _plan(sim, d: Dictionary) -> void:
	var body: Vector2 = sim.flat(sim.player.pos)
	var floor: int = sim.floor_of(sim.player.pos)
	var here := _node(d.pos, band(sim))
	d.way = []
	d.goal = Vector3(body.x, 0.0, body.y)
	var b := _house(sim, body, floor)
	if not b.is_empty():
		var seen := _flood(sim, b, _node(body, floor))
		if seen.has(here) and (d.story >= 0 or d.pos.distance_to(sim.center(Vector2i(here.x, here.y))) < AT * 2.0):
			d.way = _trail(sim, seen, here).slice(1)
			return
		var gate := _exit(sim, seen, b, d.pos)
		if gate.z >= 0:
			d.goal = Vector3(gate.x + 0.5, gate.z * Grid.STORY + (MIN_ALT + MAX_IN) / 2.0, gate.y + 0.5)
	if d.story >= 0:
		b = _house(sim, d.pos, d.story, _skin(sim))
		var seen := _flood(sim, b, here)
		var out := _exit(sim, seen, b, Vector2(d.goal.x, d.goal.z))
		if out.z >= 0:
			d.way = _trail(sim, seen, out)
			d.way.reverse()
			if d.way.size() > 1:
				d.way.pop_front()


## 칸과 층
static func _node(at: Vector2, story: int) -> Vector3i:
	return Vector3i(floori(at.x), floori(at.y), story)


## 건물 b 안에서 start부터 날아 닿는 칸들: 칸 -> 온 쪽의 칸(w는 걸음 수). 건물 바로 밖의 칸(문과 깨진 창의 바깥)에서 멈춘다
static func _flood(sim, b: Dictionary, start: Vector3i) -> Dictionary:
	var size := Vector2i(sim.layout.size.x, sim.rows)
	var seen := {start: Vector4i(start.x, start.y, start.z, 0)}
	var queue := [start]
	var i := 0
	while i < queue.size():
		var n: Vector3i = queue[i]
		i += 1
		var c := Vector2i(n.x, n.y)
		var inside: bool = b.rect.has_point(c)
		if not inside and n != start:
			continue
		var walls: PackedByteArray = sim.sky[n.z].walls
		for dir in MapGen.SIDES:
			var kind := Grid.side(walls, size, c, dir)
			var m := Vector3i(n.x + dir.x, n.y + dir.y, n.z + (dir.x if kind == Grid.STEP else 0))
			if not kind in [Grid.OPEN, Grid.STEP] or m.z < 0 or m.z >= MapGen.covered(b) or seen.has(m) or not (inside or b.rect.has_point(c + dir)) \
					or Grid.is_wall(sim.sky[m.z].walls, size, c + dir):
				continue
			seen[m] = Vector4i(n.x, n.y, n.z, seen[n].w + 1)
			queue.append(m)
	return seen


## 닿는 칸 가운데 건물 밖으로 나가, toward까지 가장 가까운 것 (없으면 z가 -1)
static func _exit(sim, seen: Dictionary, b: Dictionary, toward: Vector2) -> Vector3i:
	var best := Vector3i(0, 0, -1)
	var best_d := INF
	for n in seen:
		if not b.rect.has_point(Vector2i(n.x, n.y)):
			var far: float = seen[n].w + toward.distance_to(sim.center(Vector2i(n.x, n.y)))
			if far < best_d:
				best = n
				best_d = far
	return best


## _flood가 찾은 칸 n에서 시작한 자리까지, 칸들의 가운데
static func _trail(sim, seen: Dictionary, n: Vector3i) -> Array:
	var out := [sim.center(Vector2i(n.x, n.y))]
	while seen[n].w > 0:
		n = Vector3i(seen[n].x, seen[n].y, seen[n].z)
		out.append(sim.center(Vector2i(n.x, n.y)))
	return out


# ---------- 드론이 날고 보는 지도 ----------

## 하늘 지도: 층 높이마다 한 장 {walls, low, corners}. low는 위층의 낮은 엄폐물과 옥상 난간까지 있는 지도로, 총알과 던진 물건이 거기에 걸린다 (Heights).
## 1층은 지금 지도에서 엄폐물을 뺀 것, 그 위는 그 층이 있는 건물만 남기고 튼 것, 맨 위는 모두 트인 하늘.
## 그래서 드론은 자기보다 높은 건물에만 가리고, 같은 높이의 창과 열린 문 안은 들여다본다. 깨진 창은 트인 자리, 엘리베이터 문은 늘 닫힌 자리다.
## 문이 여닫히고 창이 깨지면 Interact가 함께 고친다
static func open_sky(sim) -> void:
	if not sim.sky.is_empty():
		return
	var size := Vector2i(sim.layout.size.x, sim.rows)
	var houses: Array = sim.layout.get("buildings", [])
	var top: int = houses.reduce(func(n, b): return maxi(n, MapGen.tall(b)), 1)
	for f in top + 1:
		var walls: PackedByteArray = sim.layout.walls.slice(0, size.x * size.y)
		if f == 0:
			for i in walls.size():
				if walls[i] & 3 == Grid.COVER:
					walls[i] &= ~3
				if walls[i] > 3:
					walls[i] = _aired(walls[i])
		var low := walls
		if f > 0:
			walls.fill(Grid.OPEN)
			low = walls.duplicate()
			for b in houses.filter(func(h): return MapGen.tall(h) > f):
				for y in range(b.rect.position.y, b.rect.end.y + 1):
					for x in range(b.rect.position.x, b.rect.end.x + 1):
						var v: int = sim.layout.walls[(y + f * sim.rows) * size.x + x]
						v = _aired(v if b.rect.has_point(Vector2i(x, y)) else v & ~3)  # 남쪽과 동쪽 바깥 칸은 벽이 선 경계만
						low[y * size.x + x] |= v
						if v & 3 == Grid.COVER:
							v &= ~3
						walls[y * size.x + x] |= _aired(v, Grid.COVER) if MapGen.on_deck(b, f) else v
		sim.sky.append({"walls": walls, "low": low, "corners": Senses.corners(walls, size, sim.rows)[0]})
	sim.sky[0].fences = Grid.runs(sim.sky[0].walls, size, Rect2i(Vector2i.ZERO, size), Grid.WALL) \
			.filter(func(r): return not houses.any(func(b): return Rect2(b.rect).grow(Grid.HALF * 2.0).has_point(r.get_center())))  # 야외의 담 (Senses.shadows)


## 칸 한 바이트에서 깨진 창(또는 kind)을 튼다
static func _aired(v: int, kind := Grid.SILL) -> int:
	for shift in [2, 5]:
		if v >> shift & 7 == kind:
			v &= ~(7 << shift)
	return v


## 드론이 몇 층 높이에 있는지 (0 = 1층). 맨 위 = 가장 높은 지붕보다 위. 건물 안에서는 계단을 오르내리는 동안에도 그 층이다
static func band(sim) -> int:
	return sim.drone.story if sim.drone.story >= 0 else mini(int(sim.drone.alt / Grid.STORY), sim.sky.size() - 1)


## Senses.eye의 드론 쪽: 사방을 본다
static func eye(sim) -> Dictionary:
	var d: Dictionary = sim.drone
	var full := float(sim.db.items[d.stack.id].drone.vision)
	var far := full * Lighting.most(sim, false, "vision")
	return aloft(sim, band(sim), {"pos": d.pos, "facing": d.facing, "half": PI, "near": far, "far": far, "full": full, "dark": full * Lighting.dark(sim, false, "vision")})


## level층 높이에서 보는 눈: 그 높이의 하늘 지도로, 평면 위치로 본다 (드론, 위층의 나)
static func aloft(sim, level: int, looks: Dictionary) -> Dictionary:
	return looks.merged({"level": level, "walls": sim.sky[level].walls, "size": Vector2i(sim.layout.size.x, sim.rows), "pos": sim.flat(looks.pos),
		"corners": sim.sky[level].corners,
		"smokes": sim.smokes.filter(func(s): return sim.floor_of(s.pos) == level).map(func(s): return {"pos": sim.flat(s.pos), "r": s.r})}, true)


## 그 자리가 level층 높이의 눈에게서 지붕이나 바닥에 덮이지 않는지: 건물 안은 같은 높이의 층만, 야외는 땅 위 전부
static func uncovered(sim, at: Vector2, level: int) -> bool:
	var story: int = sim.floor_of(at)
	return story == (0 if _roof(sim, sim.flat(at), 0.0) == 0.0 else level)
