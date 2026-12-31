## 엘리베이터: 대형 건물의 모든 층을 잇는 칸 하나 (자리는 MapGen의 건물 lift). sim = RaidSim.
## 칸은 늘 한 층(at)에만 서고 그 층의 문만 열린다. 문이 닫힌 뒤 goal 층까지 움직이고, 닿으면 안에 있던 것을 모두 그 층의 같은 자리로 옮기고 문을 연다.
## 적은 부르거나 타지 않는다 (안에 서 있으면 함께 움직인다). 걸리는 시간은 rules.json의 lift.
extends RefCounted

const Grid = preload("res://core/grid.gd")
const EnemyAI = preload("res://core/enemy_ai.gd")
const Interact = preload("res://core/interact.gd")


## b: 엘리베이터가 있는 건물. doors: 층마다 미닫이 문짝 둘. RaidSim.doors와 같은 모양에 slide(열릴 때 미끄러지는 쪽)가 더 있다
static func make(b: Dictionary, rows: int) -> Dictionary:
	var doors := []
	for f in b.floors:
		for k in 2:
			doors.append({"cell": Vector2i(b.lift.position.x + 1 + k, b.lift.end.y + rows * f), "dir": Vector2i.UP, "key": "", "open": false, "slide": k * 2 - 1})
	# y: 칸의 높이(층). at과 다르면 움직이는 중. t: 문이 닫힌 뒤 흐른 시간. shut: 문간이 비는 대로 닫으라는 부탁
	return {"rect": b.lift, "floors": b.floors, "doors": doors, "at": 0, "goal": 0, "y": 0.0, "t": 0.0, "open": false, "shut": false}


static func update(sim, dt: float) -> void:
	for l in sim.lifts:
		if l.open and (l.shut or l.goal != l.at) and not _blocked(sim, l):
			_set_open(sim, l, false)
		if l.open or l.goal == l.at:
			continue
		l.t += dt
		var gone := maxf(0.0, l.t - float(sim.rules.lift.door_sec)) / float(sim.rules.lift.floor_sec)
		l.y = move_toward(l.at, l.goal, gone)
		if l.y == l.goal:
			_arrive(sim, l)


## 그 층으로 간다. 지금 있는 층이면 문을 연다 (닫히던 문도 다시 열린다). 움직이는 동안에는 듣지 않는다
static func go(sim, l: Dictionary, floor: int) -> void:
	if l.y != l.at:
		return
	l.goal = floor
	l.shut = false
	if floor == l.at and not l.open:
		_set_open(sim, l, true)
	elif floor != l.at:
		_warn(sim, l)


static func shut(sim, l: Dictionary) -> void:
	if l.open:
		l.shut = true
		_warn(sim, l)


## 상호작용 버튼: 안에서는 층 선택 창, 밖에서는 부르거나 문을 여닫는다
static func use(sim, i: int) -> void:
	var l: Dictionary = sim.lifts[i]
	sim.player.search = -2  # 버튼을 뗄 때까지 다시 쓰지 않는다
	if inside(sim, l, sim.player.pos):
		sim.events.append({"type": "lift", "index": i})
	elif l.open and l.at == sim.floor_of(sim.player.pos):
		shut(sim, l)
	else:
		go(sim, l, sim.floor_of(sim.player.pos))


## 버튼 글자. BUSY면 지금은 쓸 수 없다
const BUSY := "이동 중"
static func label(sim, l: Dictionary) -> String:
	if l.y != l.at:
		return BUSY
	if inside(sim, l, sim.player.pos):
		return "층 선택"
	if l.at != sim.floor_of(sim.player.pos):
		return "호출" if l.goal == l.at else BUSY
	return "문 닫기" if l.open else "문 열기"


## 손이 닿는 엘리베이터의 번호 (-1 없음)
static func near(sim) -> int:
	for i in sim.lifts.size():
		var l: Dictionary = sim.lifts[i]
		var p: Vector2 = sim.player.pos
		if inside(sim, l, p):
			return i
		var f: int = sim.floor_of(p)
		if f >= 0 and f < l.floors and p.y > l.rect.end.y + sim.rows * f and gap(sim, l) <= float(sim.rules.interact_range) \
				and Grid.line_of_sight(sim.layout.walls, sim.layout.size, p, p + _to_door(sim, l) + Vector2(0, 0.3)):
			return i
	return -1


## 내가 선 층의 문까지의 거리
static func gap(sim, l: Dictionary) -> float:
	return _to_door(sim, l).length()


## 나를 태우고 움직이는 엘리베이터의 번호 (-1 없음)
static func riding(sim) -> int:
	for i in sim.lifts.size():
		if sim.lifts[i].y != sim.lifts[i].at and inside(sim, sim.lifts[i], sim.player.pos):
			return i
	return -1


static func inside(sim, l: Dictionary, p: Vector2) -> bool:
	return sim.floor_of(p) == l.at and Rect2(l.rect).has_point(sim.flat(p))


## 층 floor의 문 한가운데
static func door_pos(sim, l: Dictionary, floor: int) -> Vector2:
	return Vector2(l.rect.get_center().x, l.rect.end.y + sim.rows * floor)


static func _to_door(sim, l: Dictionary) -> Vector2:
	var to: Vector2 = door_pos(sim, l, sim.floor_of(sim.player.pos)) - sim.player.pos
	return Vector2(move_toward(to.x, 0.0, 1.0), to.y)  # 문의 폭은 2m


static func _set_open(sim, l: Dictionary, open: bool) -> void:
	l.open = open
	l.shut = false
	l.t = 0.0
	for d in l.doors.slice(l.at * 2, l.at * 2 + 2):
		Interact.set_door(sim, d, open)
		if open:
			sim.astar.connect_points(sim.point_id(d.cell), sim.point_id(d.cell + d.dir))
		else:
			sim.astar.disconnect_points(sim.point_id(d.cell), sim.point_id(d.cell + d.dir))


static func _blocked(sim, l: Dictionary) -> bool:
	return l.doors.slice(l.at * 2, l.at * 2 + 2).any(func(d): return Interact.in_doorway(sim, Interact.door_pos(sim, d), d.dir))


static func _warn(sim, l: Dictionary) -> void:
	if l.open and _blocked(sim, l):
		sim.events.append({"type": "lift_blocked"})


static func _arrive(sim, l: Dictionary) -> void:
	for a in sim.everyone() + sim.crates + sim.throws + sim.smokes + sim.bullets:
		if inside(sim, l, a.pos):
			a.pos.y += (l.goal - l.at) * sim.rows
			for p in a.get("way", []):  # 던진 물건의 길
				p.pos.y += (l.goal - l.at) * sim.rows
			if a.has("path"):
				a.path = []
	l.at = l.goal
	_set_open(sim, l, true)
	EnemyAI.hear(sim, door_pos(sim, l, l.at), float(sim.rules.player.step_noise_range))
