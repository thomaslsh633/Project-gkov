## 적 AI: 순찰 -> (소리를 들으면) 수색 -> (보면) 공격. 적 한 명의 상태 사전(e)만 바꾸고, 쏠지 여부만 돌려준다.
## 지도·길찾기·난수·플레이어 위치는 RaidSim(sim)에서 읽기만 한다. 총알을 만들고 맞히는 건 gunplay.gd가 한다.
extends RefCounted

const Grid = preload("res://core/grid.gd")
const Combat = preload("res://core/combat.gd")
const Interact = preload("res://core/interact.gd")
const Senses = preload("res://core/senses.gd")
const Drone = preload("res://core/drone.gd")

## 밸런스 수치(알아채는 거리, 수색·순찰 시간, 다가서는 거리 등)는 rules.json의 enemy_ai에 있다. 여기는 동작 방식에 딸린 값만 둔다
const BEHAVIORS := ["rush", "ranged", "dummy"]  # 바짝 붙는다 / 거리를 두고 쏜다 / 사격장 표적
const RADIUS := 0.35
const REPATH_SEC := 0.5
const SAY_SEC := 1.2     # 외침 말풍선이 떠 있는 시간
const STRIDE := 2.0      # 이만큼(m) 갈 때마다 발소리가 난다


## 적 한 명의 tick. 쏘아야 하면 true (탄창·쿨다운은 여기서 줄인다). 겨눈 것이 내가 아니라 드론이면 e.aerial
static func update(sim, e: Dictionary, dt: float) -> bool:
	var def: Dictionary = sim.db.enemies[e.id]
	if def.behavior == "dummy":  # 사격장 표적: 움직이지도 쏘지도 않고, 맞아도 경계하지 않으며 쏘는 사람을 바라본다
		e.state = "patrol"
		e.facing = (sim.player.pos - e.pos).normalized()
		return false
	var ai: Dictionary = sim.rules.enemy_ai
	var w: Dictionary = sim.db.items[def.weapon].weapon
	var speed := float(def.move_speed)
	e.fire_cd -= dt
	e.say_t -= dt
	e.noise_t -= dt
	e.repath_t -= dt
	e.moving = false
	if e.reload_left > 0.0:
		e.reload_left -= dt
		if e.reload_left <= 0.0:
			e.mag = int(w.mag_size)

	var me := sees(sim, e, sim.player.pos, float(ai.near_sense), Senses.hide_mult(sim))
	var aerial := not me and _spots_drone(sim, e)  # 둘 다 보이면 나를 먼저 쏜다
	var seen := me or aerial
	var target: Vector2 = Drone.on_map(sim) if aerial else sim.player.pos
	var to: Vector2 = sim.flat(target) - sim.flat(e.pos) if aerial else target - e.pos
	var dist := to.length()
	if e.aerial != aerial:  # 겨눌 것이 바뀌면 다시 겨눈다
		e.aerial = aerial
		e.aim_t = 0.0
	if seen:
		if e.state != "attack":
			_say(sim, e, "spot")
		e.state = "attack"
		e.last_known = target
		e.aim_t += dt
	else:
		e.aim_t = 0.0

	match e.state:
		"patrol":
			if e.path.is_empty():
				e.wait_t -= dt
				if e.wait_t <= 0.0:
					for k in 8:  # 걸을 수 있는 칸이 나올 때까지 몇 번 고른다. 순찰은 있던 층 안에서만
						var goal: Vector2 = e.pos + Vector2(sim.rng.randi_range(-8, 8), sim.rng.randi_range(-8, 8))
						if sim.floor_of(goal) == sim.floor_of(e.pos) and path_to(sim, e, goal):
							break
					e.wait_t = sim.rng.randf_range(float(ai.patrol_wait[0]), float(ai.patrol_wait[1]))
			else:
				follow(sim, e, speed * float(ai.patrol_speed_mult), dt)
		"search":
			if e.path.is_empty():
				e.wait_t -= dt
				if e.wait_t <= 0.0:
					e.state = "patrol"
			else:
				follow(sim, e, speed, dt)
		"attack":
			if not seen:
				_say(sim, e, "lost")
				_investigate(sim, e, e.last_known)
				return false
			if dist > 0.01:  # 드론이 바로 머리 위면 보던 쪽 그대로
				e.facing = to / dist
			var keep := float(ai.rush_keep) if def.behavior == "rush" and not aerial else float(w.range) * float(ai.ranged_keep_mult)
			# 낮은 엄폐물 뒤의 나는 보여도 못 맞힌다: 쏘지 않고 맞힐 수 있는 자리로 돌아온다
			var clear := aerial or Grid.line_of_sight(sim.layout.walls, sim.layout.size, e.pos, sim.player.pos, Grid.OVER_COVER)
			if dist > keep or not clear:
				if e.repath_t <= 0.0:
					path_to(sim, e, target)
				follow(sim, e, speed, dt)
				e.facing = to / maxf(dist, 0.001)
			if clear and dist <= float(w.range) and e.aim_t >= float(sim.rules.enemy_reaction_sec) * float(sim.diff.enemy_reaction) \
					and e.reload_left <= 0.0 and e.fire_cd <= 0.0:
				e.fire_cd = Combat.fire_interval(w)
				e.mag -= 1
				if e.mag <= 0:
					e.reload_left = float(w.reload_sec)
					_say(sim, e, "reload")
				return true
	return false


## 적이 그 자리를 볼 수 있는지: 시야 거리(× range_mult)·시야각·벽·연막. near 안은 시야각을 따지지 않는다
static func sees(sim, e: Dictionary, at: Vector2, near: float, range_mult := 1.0) -> bool:
	var def: Dictionary = sim.db.enemies[e.id]
	var to: Vector2 = at - e.pos
	var dist := to.length()
	return dist <= float(def.vision_range) * float(sim.diff.enemy_vision) * range_mult \
			and (dist < near or absf(e.facing.angle_to(to)) <= deg_to_rad(float(def.vision_deg) / 2.0)) \
			and Grid.line_of_sight(sim.layout.walls, sim.layout.size, e.pos, at) and not Senses.smoke_between(sim, e.pos, at)


## 적이 떠 있는 드론을 알아보는지. 작아서 사람보다 가까워야 보인다(drone.spot_mult). 거리는 높이까지 잰다. 드론이 그 자리를 볼 수 있으면 그 자리에서도 드론이 보인다
static func _spots_drone(sim, e: Dictionary) -> bool:
	if not sim.drone.get("state") in ["fly", "home"]:
		return false
	var def: Dictionary = sim.db.enemies[e.id]
	var to: Vector2 = sim.drone.pos - sim.flat(e.pos)
	var dist := Vector2(to.length(), sim.drone.alt - sim.floor_of(e.pos) * Grid.STORY).length()
	return dist <= float(def.vision_range) * float(sim.diff.enemy_vision) * float(sim.cond.get("enemy_vision", 1.0)) * float(sim.db.items[sim.drone.stack.id].drone.spot_mult) \
			and (dist < float(sim.rules.enemy_ai.near_sense) or absf(e.facing.angle_to(to)) <= deg_to_rad(float(def.vision_deg) / 2.0)) \
			and Drone.uncovered(sim, e.pos) and Senses.clear(sim, Drone.eye(sim), sim.flat(e.pos))


## 레이저가 닿은 자리(at)를 본 순찰 중인 적은 빛이 온 쪽으로 찾으러 온다
static func notice(sim, at: Vector2) -> void:
	for e in sim.enemies:
		if e.hp > 0.0 and e.state == "patrol" and sim.db.enemies[e.id].behavior != "dummy" and sees(sim, e, at, 0.0):
			_investigate(sim, e, sim.player.pos)


static func _investigate(sim, e: Dictionary, at: Vector2) -> void:
	if e.state == "patrol":
		_say(sim, e, "hear")
	e.state = "search"
	e.last_known = at
	e.wait_t = float(sim.rules.enemy_ai.search_sec)
	path_to(sim, e, Interact.before_lift(sim, at))


## 외침: 문구는 enemies.json의 callouts[kind]에서 화면이 고른다
static func _say(sim, e: Dictionary, kind: String) -> void:
	e.say = kind
	e.say_t = SAY_SEC
	Senses.noise(sim, e, "talk")


## goal까지의 길을 e.path에 담는다 (닿을 수 없으면 가장 가까운 데까지). 걸을 수 있는 칸이 아니면 false
static func path_to(sim, e: Dictionary, goal: Vector2) -> bool:
	e.repath_t = REPATH_SEC
	e.path = []
	var to := Grid.cell_of(goal)
	if Grid.is_wall(sim.layout.walls, sim.layout.size, to):
		return false
	for id in sim.astar.get_id_path(sim.point_id(Grid.cell_of(e.pos)), sim.point_id(to), true).slice(1):
		e.path.append(sim.center(Vector2i(id % sim.layout.size.x, id / sim.layout.size.x)))
	return true


static func follow(sim, e: Dictionary, speed: float, dt: float) -> void:
	if e.path.is_empty():
		return
	var to: Vector2 = sim.flat(e.path[0]) - sim.flat(e.pos)  # 계단 한가운데에서는 다음 점이 다른 층이다
	if to.length() < 0.1:
		e.path.pop_front()
		return
	var here := Grid.cell_of(e.pos)
	var way := Grid.cell_of(e.path[0]) - here
	if way.length_squared() == 1 and Grid.side(sim.layout.walls, sim.layout.size, here, way) == Grid.DOOR:
		var door: Dictionary = Interact.door_at(sim, here, way)
		if door.is_empty():  # 닫힌 엘리베이터 문은 열지 못한다
			e.path = []
			return
		e.facing = Vector2(way)
		e.door_t += dt
		if e.door_t >= float(sim.rules.enemy_ai.door_sec):
			e.door_t = 0.0
			Interact.set_door(sim, door, true)
			Senses.noise(sim, e, "door")
		return
	var was: Vector2 = sim.flat(e.pos)
	sim.step(e, to.limit_length(speed * dt), RADIUS)
	e.stride += was.distance_to(sim.flat(e.pos))
	if e.stride >= STRIDE:
		e.stride = 0.0
		Senses.noise(sim, e, "walk" if e.state == "patrol" else "step")  # 순찰은 걷고, 찾거나 쫓을 때는 뛴다
	e.facing = to.normalized()
	e.moving = true


## 소리: 듣는 범위(와 소리 크기 loud) 안의 적이 소리 난 곳을 찾으러 온다. 땅은 소리를 막는다. 총소리는 loud = INF
static func hear(sim, at: Vector2, loud := INF) -> void:
	for e in sim.enemies:
		if e.hp > 0.0 and e.state != "attack" and sim.db.enemies[e.id].behavior != "dummy" and not sim.apart(e.pos, at) and sim.flat(e.pos).distance_to(sim.flat(at)) <= minf(loud, float(sim.db.enemies[e.id].hearing_range) * float(sim.diff.enemy_hearing) * float(sim.cond.get("enemy_hearing", 1.0))):
			_investigate(sim, e, at)
