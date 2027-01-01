## 적의 무리: 함께 쓰는 기억, 정확히 쏘는 순번, 위층 창가 맡기, 옆으로 돌기, 계단으로 올라가기, 겹치지 않게 벌리기. 적 한 명의 움직임은 enemy_ai.gd가 맡는다. sim = RaidSim.
## 무리는 구성원이 보고 외친 것만 안다: 안 보이는 동안 내가 움직여도 s.known은 그대로다 (docs/ai-plan.md 6장의 규칙)
extends RefCounted

const Grid = preload("res://core/grid.gd")
const Cover = preload("res://core/cover.gd")
const EnemyAI = preload("res://core/enemy_ai.gd")
const Throwables = preload("res://core/throwables.gd")
const Heights = preload("res://core/heights.gd")
const Gunplay = preload("res://core/gunplay.gd")

const STILL := 4.0     # 아는 자리가 이만큼(m) 안에서만 바뀌면 한곳에 있는 것으로 본다
const BODY := 0.7      # 적끼리 이보다 가까우면 서로 밀어낸다
const DOORWAY := 1.6   # 문에서 이 안에 둘이 걷고 있으면 먼 쪽이 기다린다
const TAIL := 1.0      # 같은 쪽으로 이보다 바싹 붙어 걸으면 뒤쪽이 앞사람의 빠르기에 맞춰 늦춘다
const SPREAD := 1.0    # 밀어내는 빠르기 (m/s). 순찰 걸음보다 느려야 서 있는 동료가 길을 막지 않는다
const SIDE_DEG := 60.0 # 나를 붙잡아 둔 동료와 이만큼 벌어지면 옆이다
const WAYS := [70.0, -70.0, 100.0, -100.0, 130.0, -130.0]  # 옆으로 돌아갈 자리 후보: 붙잡아 둔 동료에게서 벌어진 각도
const REACT := 0.7     # 수류탄 표시를 보고 움직이기까지 넉넉히 잡은 시간(초)
const EXPOSED := 1.0   # 돌아가는 길에서 내 총알이 닿는 칸은 이만큼 더 먼 것으로 친다


static func update(sim, dt: float) -> void:
	_turns(sim, dt)
	_windows(sim)
	var teams := {}
	for e in sim.enemies:
		if e.hp > 0.0 and e.squad >= 0:
			teams.get_or_add(e.squad, []).append(e)
	for id in teams:
		_share(sim, id, teams[id], dt)
	_spread(sim, dt)


## 무리의 앞장: 순찰할 때 나머지가 따라다닌다. 혼자거나 자신이 앞장이면 자신
static func leader(sim, e: Dictionary) -> Dictionary:
	for o in sim.enemies:
		if o.hp > 0.0 and o.squad == e.squad and e.squad >= 0:
			return o
	return e


## 무리의 동료가 모두 쓰러지고 혼자 남았는지 (처음부터 혼자인 적은 아니다)
static func abandoned(sim, e: Dictionary) -> bool:
	var mates: Array = sim.enemies.filter(func(o): return o.squad == e.squad and e.squad >= 0 and not is_same(o, e))
	return not mates.is_empty() and mates.all(func(o): return o.hp <= 0.0)


## 정확히 쏘는 순번(e.turn)은 난이도의 enemy_shooters명까지. 무리가 달라도 함께 센다. 나머지는 빗나가게 견제만 한다.
## turn_sec이 지나면 기다리던 적에게 넘기고, 화면에 보이는 적이 먼저 맡는다
static func _turns(sim, dt: float) -> void:
	var room := maxi(1, roundi(float(sim.diff.enemy_shooters)))
	var waiting := []
	var holding := []
	for e in sim.enemies:
		e.turn_t += dt  # 맡은 시간, 또는 기다린 시간
		if e.hp <= 0.0 or e.aim_t <= 0.0 or e.aerial or e.reload_left > 0.0 or not e.act in ["", "peek"]:
			e.turn = false
			e.turn_t = 0.0
		elif e.turn:
			holding.append(e)
		else:
			waiting.append(e)
	waiting.sort_custom(func(a, b): return a.turn_t > b.turn_t if a.seen == b.seen else a.seen)
	for e in waiting:
		if holding.size() >= room:
			var over := holding.find_custom(func(o): return o.turn_t >= float(sim.rules.enemy_ai.turn_sec))
			if over < 0:
				return
			holding[over].turn = false
			holding[over].turn_t = 0.0
			holding.remove_at(over)
		e.turn = true
		e.turn_t = 0.0
		holding.append(e)


## 위층에서 아래의 나를 쏘는 적(e.window)은 한 건물에 window_shooters명까지, 내가 마주 쏠 수 있는 층에서만. 나머지는 계단으로 내려온다
static func _windows(sim) -> void:
	var room := {}
	for keep in [true, false]:  # 이미 맡은 적이 먼저
		for e in sim.enemies:
			if e.window != keep:
				continue
			e.window = false
			if e.hp <= 0.0 or e.state != "attack" or e.aerial or sim.floor_of(e.pos) <= 0 or sim.floor_of(e.pos) > Gunplay.aim_top(sim) or not Heights.overlooks(sim, e.pos, e.last_known) or sim.db.enemies[e.id].behavior != "ranged":
				continue
			var b: Rect2i = Heights.house(sim, e.pos).get("rect", Rect2i())
			room[b] = room.get(b, int(sim.rules.enemy_ai.window_shooters)) - 1
			e.window = room[b] >= 0


## 나를 relay_sec 동안 보고 있는 구성원이 외쳐서 들리는 동료에게 내 자리를 알린다. 그 전에 쓰러뜨리면 전해지지 않는다
static func _share(sim, id: int, team: Array, dt: float) -> void:
	if team.all(func(e): return e.state == "patrol"):
		sim.squads.erase(id)
		return
	var slow := float(sim.diff.enemy_reaction)
	if sim.squads.has(id):
		sim.squads[id].still += dt
	var at := team.find_custom(func(e): return e.aim_t >= float(sim.rules.enemy_ai.relay_sec) * slow and not e.aerial)
	if at < 0:
		if sim.squads.has(id) and sim.squads[id].still >= float(sim.rules.enemy_ai.flank_sec) * slow:
			_lob(sim, sim.squads[id], team)
		return
	var eyes: Dictionary = team[at]
	var s: Dictionary = sim.squads.get_or_add(id, {"known": eyes.last_known, "base": eyes.last_known, "still": 0.0})
	s.known = eyes.last_known
	if s.base.distance_to(s.known) > STILL:
		s.base = s.known
		s.still = 0.0
	for e in team:
		if e.aim_t <= 0.0 and EnemyAI.hears(sim, e, eyes.pos):
			EnemyAI.tell(sim, e, s.known, eyes.drift)
	if s.still >= float(sim.rules.enemy_ai.flank_sec) * slow and sim.thinks > 0 and not team.any(func(e): return e.act == "flank"):
		if not _storm(sim, s, team) and not _flank(sim, s, team):
			_lob(sim, s, team)


## 내가 한곳에 오래 있는데 옆으로 돌 수 없으면 한 명이 수류탄을 던진다. 한 번에 하나만, 범위 안에 적이 없고 내가 걸어서 피할 수 있을 때만
static func _lob(sim, s: Dictionary, team: Array) -> void:
	if sim.blasts.any(func(b): return b.foe):
		return
	var reach: Array = sim.rules.enemy_ai.frag_range
	for e in team:
		var far: float = e.pos.distance_to(s.known)
		if e.frags <= 0 or e.state == "patrol" or e.aerial or e.reload_left > 0.0 or not e.act in ["", "hide", "peek", "pin"] \
				or far < float(reach[0]) or far > float(reach[1]) or sim.floor_of(e.pos) != sim.floor_of(s.known) \
				or Grid.ray(sim.layout.walls, sim.layout.size, e.pos, e.pos.direction_to(s.known), far) < far:
			continue
		var frag: Dictionary = sim.db.items[sim.db.enemies[e.id].grenade]["throw"]
		var land: Vector2 = Throwables.course(sim, sim.db.enemies[e.id].grenade, e.pos, s.known)[-1].pos
		if land.distance_to(s.known) > float(frag.radius) / 2.0:  # 창턱이나 벽에 튕겨 빗나간다
			continue
		var steps := int((float(sim.rules.enemy_ai.frag_warn_sec) * float(sim.diff.enemy_reaction) + float(frag.fuse_sec) - REACT) * float(sim.rules.player.move_speed))
		if sim.enemies.any(func(o): return o.hp > 0.0 and o.pos.distance_to(s.known) < float(frag.radius) + EnemyAI.CLEAR) \
				or Throwables.way_out(sim, s.known, land, float(frag.radius), steps).is_empty():
			return
		s.still = 0.0
		EnemyAI.lob(sim, e, s.known)
		return


## 내가 다른 층의 창가에 오래 있으면 한 명이 계단으로 온다. 다른 동료가 나를 붙잡아 두고 있을 때만. 나섰으면 true
static func _storm(sim, s: Dictionary, team: Array) -> bool:
	for e in team:
		if e.state == "patrol" or e.aerial or e.window or e.reload_left > 0.0 or not e.act in ["", "hide", "peek"] or sim.floor_of(e.pos) == sim.floor_of(s.known) \
				or not team.any(func(o): return not is_same(o, e) and o.aim_t > 0.0 and not o.aerial):
			continue
		sim.thinks -= 1
		s.still = 0.0
		var way := EnemyAI.route(sim, e.pos, s.known)
		if way.is_empty() or way[-1].distance_to(s.known) > 1.0:  # 올라갈 길이 없다
			return false
		EnemyAI.flank(sim, e, s.known, way)
		return true
	return false


## 내가 한곳에 오래 있으면 한 명이 옆으로 돈다. 다른 동료가 나를 보고 있을 때만. 돌기 시작했으면 true
static func _flank(sim, s: Dictionary, team: Array) -> bool:
	for e in team:
		if not sim.db.enemies[e.id].get("flanks", false) or e.state == "patrol" or e.aerial or e.reload_left > 0.0 or sim.floor_of(e.pos) != sim.floor_of(s.known):
			continue
		var pin := team.find_custom(func(o): return not is_same(o, e) and o.aim_t > 0.0 and not o.aerial)
		if pin < 0 or absf((e.pos - s.known).angle_to(team[pin].pos - s.known)) >= deg_to_rad(SIDE_DEG):
			continue
		sim.thinks -= 1
		var way := way_round(sim, e, s.known, team[pin].pos)
		if way.is_empty():
			_lob(sim, s, team)
		else:
			EnemyAI.flank(sim, e, s.known, way)
		s.still = 0.0  # 길이 없어도 한동안은 다시 찾지 않는다
		return true
	return false


## e가 known의 옆이나 뒤로 돌아갈 길. 붙잡아 둔 동료(pin)와 나 사이는 가로지르지 않고 flank_near 안으로 들어오지 않는다. 없으면 []
static func way_round(sim, e: Dictionary, known: Vector2, pin: Vector2) -> Array:
	var ai: Dictionary = sim.rules.enemy_ai
	var out: float = float(sim.db.items[sim.db.enemies[e.id].weapon].weapon.range) * Cover.FIGHT
	var best := []
	var best_cost := INF
	for deg in WAYS:
		var dir := known.direction_to(pin).rotated(deg_to_rad(deg))
		var goal: Vector2 = sim.center(Grid.cell_of(known + dir * maxf(0.0, Grid.ray(sim.layout.walls, sim.layout.size, known, dir, out) - 1.0)))
		if goal.distance_to(known) < float(ai.flank_near) or not Cover.duel(sim, goal, known):
			continue
		var way := EnemyAI.route(sim, e.pos, goal)
		if way.is_empty() or way[-1] != goal or way.size() > int(ai.flank_steps):
			continue
		var cost := 0.0
		var was: Vector2 = e.pos
		for p in way:
			if p.distance_to(known) < float(ai.flank_near) or Geometry2D.segment_intersects_segment(was, p, known, pin) != null:
				cost = INF
				break
			cost += 1.0 + (EXPOSED if Cover.hits(sim, known, p) else 0.0)
			was = p
		if cost < best_cost:
			best_cost = cost
			best = way
	return best


## 겹쳐 선 적끼리 밀어내고(벽은 넘지 않는다), 문 앞에서 만나거나 바싹 뒤따르면 한쪽이 늦춘다
static func _spread(sim, dt: float) -> void:
	var live: Array = sim.enemies.filter(func(e): return e.hp > 0.0)
	var at := PackedVector2Array(live.map(func(e): return e.pos))
	var line := PackedVector2Array()  # (x, 번호)를 x 순서로: 둘레의 것끼리만 견준다
	for i in at.size():
		line.append(Vector2(at[i].x, i))
	line.sort()
	var pairs := PackedVector2Array()
	for p in line.size():
		var q := p + 1
		while q < line.size() and line[q].x - line[p].x <= 2.0 * DOORWAY:
			if absf(at[int(line[p].y)].y - at[int(line[q].y)].y) <= 2.0 * DOORWAY:
				pairs.append(Vector2(minf(line[p].y, line[q].y), maxf(line[p].y, line[q].y)))
			q += 1
	pairs.sort()  # 처리하는 차례는 적의 번호대로
	for pair in pairs:
		var a: Dictionary = live[int(pair.x)]
		var b: Dictionary = live[int(pair.y)]
		var gap := at[int(pair.x)].distance_squared_to(at[int(pair.y)])
		if gap > 4.0 * DOORWAY * DOORWAY:
			continue
		if not a.path.is_empty() and not b.path.is_empty():
			var gate = sim.gates.get(Grid.cell_of(a.pos), sim.gates.get(Grid.cell_of(b.pos)))
			if gate != null and maxf(a.pos.distance_to(gate), b.pos.distance_to(gate)) < DOORWAY:
				var late := a if a.pos.distance_to(gate) > b.pos.distance_to(gate) else b
				var first := b if is_same(late, a) else a
				if first.moving and (late.moving or late.hold_t > 0.0) and late.act != "go":  # 앞사람이 다 지나갈 때까지 한 번에 기다린다. 숨으러 달리는 중에는 기다리지 않는다
					late.hold_t = 0.2
		if gap < TAIL * TAIL and a.vel.dot(b.vel) > 0.0:  # 같은 쪽으로 걷는다: 바로 뒤에 붙은 쪽이 늦춘다
			var tail: Dictionary = a if (b.pos - a.pos).dot(a.vel + b.vel) > 0.0 else b
			if tail.act != "go":  # 멈춰 세우지 않는다: 멈췄다 가기를 되풀이하며 버벅인다
				var lead: Dictionary = b if is_same(tail, a) else a
				tail.vel = tail.vel.limit_length(maxf(0.0, lead.vel.length() + (sqrt(gap) - TAIL) * EnemyAI.ARRIVE))
		if gap < BODY * BODY:
			var way: Vector2 = a.pos.direction_to(b.pos) if a.pos != b.pos else Vector2.RIGHT
			sim.step(b, way * SPREAD * dt, EnemyAI.RADIUS)
			sim.step(a, -way * SPREAD * dt, EnemyAI.RADIUS)
			for e in [a, b]:  # 가려던 자리에 동료가 서 있으면 그 옆에서 멈춘다
				if e.path.size() == 1 and e.pos.distance_to(e.path[0]) < BODY:
					e.path = []
