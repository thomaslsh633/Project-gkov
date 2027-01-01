## 상호작용: 버튼이 쓸 대상 고르기, 상자·시체 수색, 문 여닫기와 열쇠, 창유리. sim = RaidSim.
## 엘리베이터는 lift.gd, 상자에서 꺼내 옮기는 것은 bag.gd가 맡는다.
extends RefCounted

const Grid = preload("res://core/grid.gd")
const Inventory = preload("res://core/inventory.gd")
const Loot = preload("res://core/loot.gd")
const EnemyAI = preload("res://core/enemy_ai.gd")
const Lift = preload("res://core/lift.gd")
const Supplies = preload("res://core/supplies.gd")
const Drone = preload("res://core/drone.gd")
const Ally = preload("res://core/ally.gd")
const AllyBag = preload("res://core/ally_bag.gd")
const Lighting = preload("res://core/lighting.gd")


## 상호작용 버튼이 쓸 것 하나 {crate, door, lift, npc, station, breaker(번호, -1 없음), ally(쓰러진 동료인지)}: 쓰러진 동료가 먼저, 아니면 상자, 문, 엘리베이터, 사람 가운데 가장 가까운 것. 움직이는 동안에는 수색을 못 하니 상자는 맨 나중
static func target(sim) -> Dictionary:
	var help: bool = not Drone.piloting(sim) and Ally.helpable(sim)
	if help or Drone.piloting(sim):
		return {"crate": -1, "door": -1, "lift": -1, "npc": -1, "station": -1, "breaker": -1, "ally": help}
	var found := {"crate": nearest_crate(sim), "door": _near_door(sim), "lift": Lift.near(sim), "npc": _near_npc(sim), "station": _near_station(sim), "breaker": _near_breaker(sim)}
	var best := ""
	var best_d := INF
	for k in found:
		if found[k] >= 0:
			var d: float = Lift.gap(sim, sim.lifts[found[k]]) if k == "lift" else (INF if k == "crate" and sim.player.moving else sim[k + "s"][found[k]].pos.distance_to(sim.player.pos))
			if best == "" or d < best_d:
				best = k
				best_d = d
	for k in found:
		if k != best:
			found[k] = -1
	found.ally = false
	return found


static func nearest_crate(sim) -> int:
	var best := -1
	var best_d := float(sim.rules.interact_range)
	for i in sim.crates.size():
		var c: Dictionary = sim.crates[i]
		var d: float = c.pos.distance_to(sim.player.pos)
		if d <= best_d and (c.items == null or not c.items.is_empty()) and Grid.line_of_sight(sim.layout.walls, sim.layout.size, sim.player.pos, c.pos):  # 얇은 벽 너머로는 손이 안 닿는다
			best = i
			best_d = d
	return best


static func open_crate(sim, i: int) -> void:
	fill(sim, i)
	sim.opened = i
	sim.player.search = -2  # 버튼을 뗄 때까지 다시 열지 않는다
	sim.events.append({"type": "opened", "index": i})


## 처음 여는 상자나 시체에 든 것을 정한다
static func fill(sim, i: int) -> void:
	var c: Dictionary = sim.crates[i]
	if c.items == null:
		c.items = (Loot.carried(sim.db, sim.enemies[c.enemy], sim.rng) if c.body else []) \
				+ Loot.roll(sim.db.loot_tables[c.table], sim.rng).map(func(r): return Inventory.new_stack(sim.db.items, r.id, int(r.qty)))


## 손이 닿는 가장 가까운 문의 번호 (-1 없음). 누가 문간에 서 있는 열린 문은 닫을 수 없으니 뺀다
static func _near_door(sim) -> int:
	var best := -1
	var best_d := float(sim.rules.interact_range)
	var reach := Vector2i.ONE * ceili(best_d * 2.0)
	var from: Vector2i = Vector2i(sim.player.pos * 2.0) - reach
	for k in (reach.x * 2 + 1) ** 2:
		var i: int = sim.door_on.get(from + Vector2i(k % (reach.x * 2 + 1), k / (reach.x * 2 + 1)), -1)
		if i < 0:
			continue
		var d: Dictionary = sim.doors[i]
		var gap: float = d.pos.distance_to(sim.player.pos)
		if gap > best_d or (d.open and in_doorway(sim, d.pos, d.dir)):
			continue
		var side := signf((sim.player.pos - d.pos).dot(Vector2(d.dir)))
		if Grid.line_of_sight(sim.layout.walls, sim.layout.size, sim.player.pos, d.pos + Vector2(d.dir) * side * 0.3):  # 문 바로 앞까지 트여 있어야 한다
			best = i
			best_d = gap
	return best


static func _near_npc(sim) -> int:
	for i in sim.npcs.size():
		var at: Vector2 = sim.npcs[i].pos
		if at.distance_to(sim.player.pos) <= float(sim.rules.interact_range) and Grid.line_of_sight(sim.layout.walls, sim.layout.size, sim.player.pos, at):
			return i
	return -1


static func _near_breaker(sim) -> int:
	return sim.breakers.find_custom(func(b): return b.pos.distance_to(sim.player.pos) <= float(sim.rules.interact_range) and Grid.line_of_sight(sim.layout.walls, sim.layout.size, sim.player.pos, b.pos))


## 거점의 시설: 차지한 자리의 가장자리에서 잰다 (계단은 넓다)
static func _near_station(sim) -> int:
	var best := -1
	var best_d := float(sim.rules.interact_range)
	for i in sim.stations.size():
		var s: Dictionary = sim.stations[i]
		var at: Vector2 = sim.player.pos.clamp(s.rect.position, s.rect.end)
		var d: float = at.distance_to(sim.player.pos)
		if s.page != "" and d <= best_d and Grid.line_of_sight(sim.layout.walls, sim.layout.size, sim.player.pos, at):
			best = i
			best_d = d
	return best


## 말을 건다: 서로 마주 보고, 화면이 스토리 연출을 연다
static func talk(sim, i: int) -> void:
	var n: Dictionary = sim.npcs[i]
	sim.player.search = -2  # 버튼을 뗄 때까지 다시 말을 걸지 않는다
	if n.pos != sim.player.pos:
		sim.player.facing = (n.pos - sim.player.pos).normalized()
		n.facing = -sim.player.facing
	sim.events.append({"type": "talk", "index": i})


## 문을 여닫는다. 잠겨 있으면 맞는 열쇠를 하나 쓰고 열고, 열쇠가 없으면 무엇이 필요한지 알린다
static func use_door(sim, i: int) -> void:
	var d: Dictionary = sim.doors[i]
	sim.player.search = -2  # 버튼을 뗄 때까지 다시 여닫지 않는다
	if d.key != "":
		var name: String = sim.db.items[d.key].name
		if Inventory.count(sim.loadout.backpack + sim.loadout.pouch, d.key) > 0:
			Supplies.remove_carried(sim, d.key, 1)
		elif not AllyBag.near(sim) or AllyBag.pull(sim, d.key, 1).is_empty():  # 곁의 동료가 주워 둔 열쇠도 쓴다
			sim.events.append({"type": "locked", "name": name})
			return
		d.key = ""
		sim.astar.connect_points(sim.point_id(d.cell), sim.point_id(d.cell + d.dir))
		sim.events.append({"type": "unlocked", "name": name})
	set_door(sim, d, not d.open)
	EnemyAI.hear(sim, d.pos, float(sim.rules.player.step_noise_range))


static func set_door(sim, d: Dictionary, open: bool) -> void:
	d.open = open
	var kind := Grid.OPEN if open else Grid.DOOR
	Grid.put_side(sim.layout.walls, sim.layout.size, d.cell, d.dir, kind)
	_put_sky(sim, d.cell, d.dir, kind)
	Lighting.reshape(sim, d.cell, d.dir)


## 드론의 지도(core/drone.gd)에서 같은 경계를 바꾼다
static func _put_sky(sim, cell: Vector2i, dir: Vector2i, kind: int) -> void:
	var story: int = sim.floor_of(cell)
	if story >= 0 and not sim.sky.is_empty():
		for map in ["walls", "low"]:
			Grid.put_side(sim.sky[story][map], Vector2i(sim.layout.size.x, sim.rows), cell - Vector2i(0, story * sim.rows), dir, kind)


## 문 한가운데 at, 문이 선 쪽 dir
static func in_doorway(sim, at: Vector2, dir: Vector2i) -> bool:
	for a in sim.everyone() + ([] if sim.drone.is_empty() else [{"pos": Drone.on_map(sim), "hp": 1.0}]):
		var body: float = float(sim.rules.player.radius) if is_same(a, sim.player) else EnemyAI.RADIUS
		var off: Vector2 = (a.pos - at).abs()
		if dir.x == 0:
			off = Vector2(off.y, off.x)
		if a.hp > 0.0 and off.x < body + Grid.HALF and off.y < 0.5 + body:
			return true
	return false


static func door_pos(sim, d: Dictionary) -> Vector2:
	return sim.center(d.cell) + Vector2(d.dir) * 0.5


## 칸 c의 way 쪽 경계에 선 문 (엘리베이터 문은 빼고. 없으면 빈 사전)
static func door_at(sim, c: Vector2i, way: Vector2i) -> Dictionary:
	var i: int = sim.door_on.get(c * 2 + Vector2i.ONE + way, -1)
	return {} if i < 0 else sim.doors[i]


## 찾으러 갈 자리: at이 문 닫힌 엘리베이터 안이면 그 층의 문 앞 (안쪽은 갈 수 없어 건물을 빙 돌아 외벽 뒤로 간다)
static func before_lift(sim, at: Vector2) -> Vector2:
	var f: int = sim.floor_of(at)
	for l in sim.lifts:
		if f >= 0 and f < l.floors and Rect2(l.rect).has_point(sim.flat(at)) and not (l.open and l.at == f):
			return Lift.door_pos(sim, l, f) + Vector2(0, 0.5)
	return at


## a에서 b로 지나간 것(총알, 던진 물건, 근접 공격)이 창유리를 깬다. 지나간 창이 있으면 true
static func break_glass(sim, a: Vector2, b: Vector2, mine: bool) -> bool:
	var through := Grid.windows(sim.layout.walls, sim.layout.size, a, b)
	for w in through:
		if Grid.side(sim.layout.walls, sim.layout.size, w[0], w[1]) == Grid.WINDOW:
			shatter(sim, w[0], w[1], mine)
	return not through.is_empty()


## 창유리 하나를 깬다. 내가 깬 소리는 총소리만큼 크다 (소음기를 달아도 들킨다)
static func shatter(sim, cell: Vector2i, dir: Vector2i, mine: bool) -> void:
	Grid.put_side(sim.layout.walls, sim.layout.size, cell, dir, Grid.SILL)
	_put_sky(sim, cell, dir, Grid.OPEN)  # 드론은 깨진 창으로 드나든다
	var at: Vector2 = sim.center(cell) + Vector2(dir) * 0.5
	sim.events.append({"type": "glass", "cell": cell, "dir": dir, "at": at})
	if mine:
		EnemyAI.hear(sim, at)
