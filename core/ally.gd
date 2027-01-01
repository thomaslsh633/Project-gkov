## 함께 출격한 동료 한 명(sim.ally)의 한 tick: 따라오기와 명령, 엄호 사격, 탄과 약 건네기, 줍기, 쓰러짐과 일으키기. sim = RaidSim. 수치는 data/allies.json.
## 입고 든 것과 짐, 총을 고르고 탄을 채우는 일은 ally_bag.gd에 있다.
## 걷기·문·돌기(EnemyAI), 숨을 자리(Cover), 총알(Gunplay), 폭발 피하기(Throwables)는 적과 같은 함수를 쓴다. 그래서 sim.ally는 적과 같은 모양의 사전이다.
## 적은 동료를 나와 똑같이 알아본다(EnemyAI의 _picks_mate). 동료는 우리를 알아본 적만 쏜다: 먼저 쏴서 들키게 하지 않는다.
## 내가 교전 중이면(join_t) 내 눈에 보이는 적을 동료도 아는 것으로 치고, 쏠 수 있는 자리로 옮겨 쏜다
extends RefCounted

const Grid = preload("res://core/grid.gd")
const Lighting = preload("res://core/lighting.gd")
const Combat = preload("res://core/combat.gd")
const AllyBag = preload("res://core/ally_bag.gd")
const Inventory = preload("res://core/inventory.gd")
const EnemyAI = preload("res://core/enemy_ai.gd")
const Cover = preload("res://core/cover.gd")
const Gunplay = preload("res://core/gunplay.gd")
const Heights = preload("res://core/heights.gd")
const Supplies = preload("res://core/supplies.gd")
const Throwables = preload("res://core/throwables.gd")
const Bag = preload("res://core/bag.gd")
const Lift = preload("res://core/lift.gd")

const RINGS := [1.7, 2.6]    # 따라올 때 설 자리: 나에게서 이만큼 떨어진 둘레
const AHEAD := 50.0          # 내가 바라보는 쪽에서 이 각도(도) 안에는 서지 않는다: 사격선과 시야를 막지 않게
const SIDE := 0.5            # 엘리베이터 안에서 벽에서 떨어져 서는 거리
const CLOSE := 0.7           # 새 자리가 이보다 가까우면 옮기지 않는다: 제자리에서 꼼지락거리지 않게
const LEASH := 8.0           # 싸우느라 나에게서 이보다 멀어지지 않는다
const HURRY := [3.0, 6.0, 1.75]  # 나와 이만큼(m) 멀어지면 서두르기 시작해, 이만큼이면 걸음이 이 배가 된다
const TRAIL := 3.0           # 설 자리 앞에서 느려지는 정도: 1m 남았을 때의 빠르기(m/s). 낮을수록 내 작은 움직임을 부드럽게 따라온다
const THINK_SEC := 0.25
const SEND := 10.0           # 겨눈 자리로 보낼 때 가장 먼 거리
const HAND := 1.6            # 이 안에서 건넨다
const HAND_SEC := 0.6
const KEEP_SEC := 3.0        # 안 보이게 된 적을 이만큼 더 상대한다
const PIN_NEAR := 1.5        # 보이지 않는 적에게는 숨은 자리의 이만큼 앞까지 트여 있을 때만 쏜다
const GRAZE := 1.0           # 총알이 이 안을 스치면 적의 조준이 흐트러진다
const CALM_SEC := 6.0        # 이만큼 맞지 않으면 스스로 회복한다
const BLINK_SEC := 0.5       # 잠깐 가렸다 다시 보이는 적은 새로 겨누지 않는다
const PEEK_SEC := 1.0        # 나와서 이만큼 봐도 적이 안 보이면 그 자리는 버린다
const RETRY_SEC := 1.5       # 숨을 자리를 못 찾았을 때 다시 찾기까지
const HIDDEN := 6.0         # 내 눈에만 보이는 적은 이만큼(m) 더 먼 것으로 친다: 스스로 보이는 적부터 맡는다
const LINE := 4.0            # 내 둘레에서 설 자리를 고를 때 그런 적이 보이는 자리는 이만큼 더 가까운 것으로 친다
const AGAIN := 20.0          # 나도 동료도 이만큼 못 본 적은 다시 보이면 또 알린다
const SAY_GAP := 8.0         # 같은 말을 되풀이하는 간격
const WEAK := 0.4            # 내 체력이 이 비율 아래면 엄호가 필요하다
const ORDERS := {"follow": "collect", "collect": "hold", "hold": "follow"}  # 명령 버튼을 누를 때마다: 따라오기 -> 수집(따라오면서 둘레의 물건을 줍기) -> 기다리기
const PICK_SEC := 12.0       # 이만큼 걸려도 닿지 못한 물건은 그만둔다
const RETRY := 15.0          # 닿지 못한 물건을 다시 살펴보기까지: 그 사이 내가 문을 열거나 가까이 갔을 수 있다
const DETOUR := 3.0          # 주우러 가는 길이 collect_range의 이 배보다 멀면 가지 않는다


## 처음 상태. 출격할 때 한 번
static func join(sim, id: String) -> Dictionary:
	var def: Dictionary = sim.db.allies[id]
	return AllyBag.make(sim, id).merged({
		"id": id, "pos": sim.player.pos, "facing": sim.player.facing, "moving": false,
		"hp": float(def.hp), "hp_max": float(def.hp), "calm_t": 0.0,
		"order": "follow", "post": sim.player.pos,  # follow 따라오기 | collect 따라오면서 줍기 | hold 그 자리(post)를 지키기
		"foe": -1, "last_known": Vector2.ZERO, "aim_t": 0.0, "lost_t": INF, "spot": [], "spot_t": 0.0,
		"known": {},  # 적의 번호 -> 나나 동료가 마지막으로 본 때 (sim.time_left)
		"join_t": INF, "told": false,  # 내가 마지막으로 쏘거나 적이 나를 겨눈 뒤 지난 시간, 지금 상대할 적을 내 눈으로도 보고 있는지
		"fire_cd": 0.0, "reload_left": 0.0, "burst": 0, "rest": 0.0,  # burst: 이번에 이어 쏠 남은 발 수, rest: 다음에 쏠 때까지
		 "covering": false,
		"gift": {}, "give_t": 0.0, "gifts": {"ammo": int(def.ammo_gifts), "med": int(def.med_gifts)},
		"down": 0.0, "raises": int(def.raises), "say": "", "say_t": 0.0, "said": {}, "think_t": 0.0, "duck_t": 0.0,
		# EnemyAI의 걷기가 쓰는 것. seen: 발소리와 문소리를 '보이지 않는 적의 소리'로 알리지 않게
		"seen": true, "state": "follow", "act": "", "path": [], "repath_t": 0.0, "hold_t": 0.0, "cut_t": 0.0, "door_t": 0.0, "vel": Vector2.ZERO, "jam": 0.0, "stride": 0.0, "noise_t": 0.0, "noise_r": 0.0,
	})


## 서서 싸울 수 있는지 (쓰러지거나 없으면 적도 총알도 상대하지 않는다)
static func standing(sim) -> bool:
	return not sim.ally.is_empty() and sim.ally.hp > 0.0


static func update(sim, dt: float) -> void:
	var a: Dictionary = sim.ally
	if a.is_empty():
		return
	a.moving = false
	a.say_t -= dt
	if a.hp <= 0.0:
		if a.down > 0.0 and sim.player.help_t <= 0.0:  # 일으키는 동안은 시간이 멈춘다
			a.down -= dt
			if a.down <= 0.0:
				sim.events.append({"type": "ally", "what": "out"})
		return
	var def: Dictionary = sim.db.allies[a.id]
	for k in ["fire_cd", "repath_t", "spot_t", "think_t"]:
		a[k] -= dt
	a.join_t = 0.0 if sim.events.any(func(ev): return ev.type == "shot" and ev.by == -1) or sim.enemies.any(func(e): return e.hp > 0.0 and e.state == "attack" and e.aim_t > 0.0 and not e.mate and not e.aerial) else a.join_t + dt
	a.calm_t += dt
	if a.calm_t >= CALM_SEC:
		a.hp = minf(a.hp_max, a.hp + float(def.regen) * dt)
	if a.reload_left > 0.0:
		a.reload_left -= dt
		if a.reload_left <= 0.0:
			AllyBag.fill(sim)
	if a.news != "":
		_say(sim, a, a.news)
		a.news = ""
	if a.think_t <= 0.0:
		a.think_t = THINK_SEC
		var was: int = a.foe
		a.foe = _pick(sim, a)
		if a.foe != was:
			a.aim_t = 0.0
		_report(sim, a)
		a.gift = _need(sim, a)
		var was_pick: int = a.pick
		a.pick = AllyBag.seek(sim) if a.order == "collect" and not sim.trade and not fighting(sim) and a.gift.is_empty() else -1
		if a.pick != was_pick:
			a.pick_t = 0.0
			a.path = []
			a.repath_t = 0.0
	var alive: bool = a.foe >= 0 and sim.enemies[a.foe].hp > 0.0
	var seen: bool = alive and _spots(sim, a, sim.enemies[a.foe])
	a.told = alive and _shared(sim, a, sim.enemies[a.foe])
	if seen or a.told:
		a.last_known = sim.enemies[a.foe].pos
	if seen:
		a.aim_t += dt
		a.lost_t = 0.0
	else:
		a.lost_t += dt
		if a.lost_t > BLINK_SEC:
			a.aim_t = 0.0
	var fight := fighting(sim)
	var guard: bool = fight and exposed(sim)
	if guard and not a.covering:
		_say(sim, a, "cover")
	a.covering = guard

	if not _dodge(sim, a, dt):
		_go(sim, a, fight)
	if a.act != "dodge" and not a.gift.is_empty() and near_me(sim, HAND):
		a.path = []
		_hand(sim, a, dt)
	else:
		a.give_t = 0.0
	if a.pick >= 0 and a.act != "dodge":
		_rummage(sim, a, dt)
	var pace: float = float(def.move_speed) * AllyBag.pace(sim) * clampf(remap(_gap(sim, a), HURRY[0], HURRY[1], 1.0, HURRY[2]), 1.0, HURRY[2])
	if not fight and a.act != "dodge" and a.path.size() == 1:
		pace = minf(pace, a.pos.distance_to(a.path[0]) * TRAIL)
	EnemyAI.follow(sim, a, pace * (EnemyAI.DASH if a.act == "dodge" else 1.0), dt, not fight)
	if not a.moving and a.vel != Vector2.ZERO:
		EnemyAI.walk(sim, a, Vector2.ZERO, dt)
	a.moving = a.vel.length() > 0.2
	if fight:
		EnemyAI.face(sim, a, sim.toward(a.pos, a.last_known), dt)
		if a.act != "dodge":
			_shoot(sim, a, def, seen, dt)
	elif not a.moving and a.gift.is_empty():
		EnemyAI.face(sim, a, sim.player.facing if a.pick < 0 else sim.crates[a.pick].pos - a.pos, dt)
		if a.reload_left <= 0.0 and AllyBag.can_fill(sim):  # 싸움이 끝나면 채워 둔다
			a.reload_left = float(a.gun.reload_sec)


# ---------- 명령 ----------

## 명령 버튼: 누를 때마다 ORDERS 차례로 바뀐다. 겨누면서 누르면 겨눈 자리로 가서 지킨다
static func command(sim) -> void:
	var a: Dictionary = sim.ally
	if not standing(sim):
		return
	var p: Dictionary = sim.player
	if p.aiming or p.trigger:
		var d := Grid.ray(sim.layout.walls, sim.layout.size, p.pos, p.facing, SEND)
		a.post = sim.center(Grid.cell_of(p.pos + p.facing * maxf(0.0, d - EnemyAI.RADIUS)))
		a.order = "hold"
		_say(sim, a, "go")
	else:
		a.post = sim.center(Grid.cell_of(a.pos))
		a.order = ORDERS[a.order]
		_say(sim, a, a.order)
	a.tried = {}
	a.path = []
	a.spot = []
	a.think_t = 0.0


# ---------- 움직임 ----------

## 갈 자리를 정해 길을 잡는다: 건네러 가기 → 지키는 자리 → 싸울 때 숨을 자리 → 주울 물건 → 내 뒤쪽
static func _go(sim, a: Dictionary, fight: bool) -> void:
	var goal: Vector2 = a.pos
	if not a.gift.is_empty():
		goal = sim.player.pos
	elif a.order == "hold":
		goal = a.post
	elif fight and _gap(sim, a) < LEASH and _take_cover(sim, a):
		goal = a.spot[1] if a.rest <= 0.0 and a.reload_left <= 0.0 else a.spot[0]  # 나와서 쏘고, 쉬거나 재장전할 때는 숨는다
	elif a.pick >= 0:
		goal = sim.crates[a.pick].pos if not _at_pick(sim, a) else a.pos
	else:
		goal = _slot(sim, a)
		if (not a.path.is_empty() or goal.distance_to(a.pos) > CLOSE) and EnemyAI.heads_for(sim, a, goal):  # 내가 걷는 동안 함께 움직이는 자리를 그대로 따라간다
			return
	if a.repath_t <= 0.0 and (sim.floor_of(goal) != sim.floor_of(a.pos) or sim.flat(goal).distance_to(sim.flat(a.pos)) > (0.3 if goal in a.spot else CLOSE)) \
			and (a.path.is_empty() or a.path[-1].distance_to(goal) > CLOSE):
		EnemyAI.path_to(sim, a, goal)
		a.repath_t = THINK_SEC
		if a.pick >= 0 and goal == sim.crates[a.pick].pos and (a.path.is_empty() or a.path[-1].distance_to(goal) > CLOSE or a.path.size() > float(sim.db.allies[a.id].collect_range) * DETOUR):
			a.tried[a.pick] = sim.time_left - RETRY  # 잠긴 방처럼 갈 수 없거나 너무 돌아가는 곳
			a.pick = -1
			a.path = []


## 주울 물건에 손이 닿는지
static func _at_pick(sim, a: Dictionary) -> bool:
	var at: Vector2 = sim.crates[a.pick].pos
	return a.pos.distance_to(at) <= float(sim.rules.interact_range) and Grid.line_of_sight(sim.layout.walls, sim.layout.size, a.pos, at)


## 주울 물건을 뒤진다. 처음 여는 상자는 내가 여는 것과 같은 시간이 걸린다
static func _rummage(sim, a: Dictionary, dt: float) -> void:
	if not _at_pick(sim, a):
		a.pick_t += dt
		if a.pick_t > PICK_SEC:
			a.tried[a.pick] = sim.time_left - RETRY
			a.pick = -1
		return
	a.path = []
	a.pick_t = minf(a.pick_t, 0.0) - dt  # 닿은 뒤로는 0 아래로 센다
	if -a.pick_t >= maxf(HAND_SEC, float(sim.crates[a.pick].search_sec) if sim.crates[a.pick].items == null else 0.0):
		AllyBag.loot(sim, a.pick)


## 나까지의 거리. 층이 다르면 아주 먼 것으로 친다
static func _gap(sim, a: Dictionary) -> float:
	return a.pos.distance_to(sim.player.pos) if sim.floor_of(a.pos) == sim.floor_of(sim.player.pos) else INF


## 내 둘레에서 설 자리: 벽 너머도, 문간도, 내가 바라보는 앞도 아니고, 지금 있는 곳에서 가까운 곳. 없으면 곁에 있을 때는 그대로, 멀면 내 자리
static func _slot(sim, a: Dictionary) -> Vector2:
	var me: Dictionary = sim.player
	var best: Vector2 = a.pos if _gap(sim, a) < RINGS[-1] else me.pos
	var best_cost := INF
	for l in sim.lifts:
		if Lift.inside(sim, l, me.pos):  # 엘리베이터 안: 나에게서 먼 구석
			var room := Rect2(l.rect).grow(-SIDE)
			room.position.y += sim.rows * l.at
			return Vector2(room.position.x if me.pos.x > room.get_center().x else room.end.x, room.position.y)
	for r in RINGS:
		for k in 8:
			var dir := Vector2.from_angle(TAU * k / 8.0)
			var at: Vector2 = me.pos + dir * r
			if absf(dir.angle_to(me.facing)) < deg_to_rad(AHEAD) or _in_the_way(sim, at) or not Grid.fits(sim.layout.walls, sim.layout.size, me.pos, at, 0.3):
				continue
			var cost: float = at.distance_to(a.pos) + r * 0.5 + 0.6 * dir.dot(me.facing) - (1.0 if not a.path.is_empty() and at.distance_to(a.path[-1]) < CLOSE else 0.0) - (LINE if a.told and Heights.sight(sim, at, a.last_known) else 0.0)
			if cost < best_cost:
				best_cost = cost
				best = at
	return best


## 문간인지: 서 있으면 문도 엘리베이터도 닫지 못한다
static func _in_the_way(sim, at: Vector2) -> bool:
	var p: Vector2 = sim.flat(at)
	return sim.gates.has(Grid.cell_of(at)) or sim.lifts.any(func(l): return absf(p.y - l.rect.end.y) < 1.0 and p.x > l.rect.position.x and p.x < l.rect.end.x)


## 싸울 때 숨었다 나올 자리 a.spot = [숨는 자리, 쏘는 자리]. 나에게서 멀거나 내 사격선에 드는 자리는 쓰지 않는다. 있으면 true
static func _take_cover(sim, a: Dictionary) -> bool:
	if not a.spot.is_empty() and (Cover.hits(sim, a.last_known, a.spot[0]) or a.lost_t > PEEK_SEC and a.pos.distance_to(a.spot[1]) < CLOSE):  # 적이 옮겨 와 뚫렸거나, 나와 봤는데 안 보인다
		a.spot = []
		a.spot_t = RETRY_SEC
	if a.spot.is_empty() and a.spot_t <= 0.0 and sim.thinks > 0:
		sim.thinks -= 1
		a.spot_t = RETRY_SEC
		a.spot = Cover.find(sim, a, a.gun)
		if a.spot.any(func(p): return p.distance_to(sim.player.pos) > LEASH or absf(sim.player.facing.angle_to(p - sim.player.pos)) < deg_to_rad(AHEAD) / 2.0):
			a.spot = []
	return not a.spot.is_empty()


## 적의 수류탄이 떨어질 자리에서 비켜선다. 피하는 중이면 true
static func _dodge(sim, a: Dictionary, dt: float) -> bool:
	var near: Array = sim.blasts.filter(func(b): return b.foe and a.pos.distance_to(b.pos) <= b.radius and Cover.open(sim, b.pos, a.pos))
	if a.act == "dodge":
		if not sim.blasts.any(func(b): return b.foe and a.pos.distance_to(b.pos) <= b.radius + EnemyAI.CLEAR):
			a.act = ""
			a.path = []
		return a.act != ""
	a.duck_t = a.duck_t + dt if not near.is_empty() else 0.0
	if a.duck_t < float(sim.rules.enemy_ai.frag_react_sec) or sim.thinks <= 0:
		return false
	sim.thinks -= 1
	a.duck_t = 0.0
	var way := Throwables.way_out(sim, a.pos, near[0].pos, near[0].radius, EnemyAI.DODGE_STEPS)
	if way.is_empty():
		return false
	a.act = "dodge"
	a.path = way
	_say(sim, a, "dodge")
	return true


# ---------- 엄호 ----------

## 내가 쏘지 못하거나 위험해서 엄호가 필요한지: 재장전·치료·수색·일으키기, 낮은 체력
static func exposed(sim) -> bool:
	var p: Dictionary = sim.player
	return p.reload_left > 0.0 or p.heal_left > 0.0 or p.search >= 0 or p.help_t > 0.0 or p.hp < WEAK * float(sim.rules.player.hp)


## 상대할 적 (-1 없음): 가까운 적부터. 나를 노리는 적을 먼저 맡고, 내가 겨누는 적은 나에게 맡긴다.
## 우리를 알아본 적은 스스로 보이거나 내 눈에 보이면, 찾거나 의심하는 적은 내 눈에 보일 때, 아직 모르는 적은 그중 내가 겨눈 적만
static func _pick(sim, a: Dictionary) -> int:
	var p: Dictionary = sim.player
	var mine := Gunplay.auto_target(sim, Gunplay.reach(sim.defs[p.slot].weapon), p.facing) if (p.aiming or p.trigger) and sim.defs.has(p.slot) else -1
	var guard := exposed(sim)
	var best := -1
	var best_cost := INF
	for i in sim.enemies.size():
		var e: Dictionary = sim.enemies[i]
		var gap: float = sim.toward(a.pos, e.pos).length()
		var told := _shared(sim, a, e)
		if e.hp <= 0.0 or _dummy(sim, e) or e.state != "attack" and not (told and (i == mine or e.state != "patrol" or e.glimpse)):
			continue
		var plain := _spots(sim, a, e)
		var cost: float = gap + (0.0 if plain else HIDDEN) + (4.0 if i == mine and not guard else 0.0) - (3.0 if i == a.foe else 0.0) - (6.0 if guard and e.aim_t > 0.0 and not e.mate else 0.0)
		if cost < best_cost and (plain or told):
			best_cost = cost
			best = i
	if best < 0 and a.foe >= 0 and sim.enemies[a.foe].state == "patrol":  # 내가 조준을 거뒀다: 아직 모르는 적은 놓아준다
		a.lost_t = INF
	return best if best >= 0 or a.lost_t >= KEEP_SEC else a.foe


## 사격장 표적인지: 쏘지도 알리지도 않는다
static func _dummy(sim, e: Dictionary) -> bool:
	return sim.db.enemies[e.id].behavior == "dummy"


## 내가 교전 중이라 내 눈에 보이는 적을 동료도 아는지. 총이 닿는 데까지
static func _shared(sim, a: Dictionary, e: Dictionary) -> bool:
	return e.seen and a.join_t < float(sim.db.allies[a.id].join_sec) and sim.toward(a.pos, e.pos).length() <= float(a.gun.range)


## 동료가 그 적을 쏠 수 있는지: 자기가 보고 있거나, 내가 보고 있는 적이 동료의 자리에서도 트여 있고, 총이 닿는다
static func _spots(sim, a: Dictionary, e: Dictionary) -> bool:
	return sim.toward(a.pos, e.pos).length() <= float(a.gun.range) and (_views(sim, a, e) or _shared(sim, a, e) and Heights.sight(sim, a.pos, e.pos))


## 동료가 스스로 보고 있는지. 등 뒤까지 둘레를 다 본다
static func _views(sim, a: Dictionary, e: Dictionary) -> bool:
	var eye := float(sim.db.allies[a.id].vision_range) * (1.0 if e.flare_t > 0.0 else Lighting.seen(sim, e.pos, "vision")) * float(sim.db.items[AllyBag.worn(sim, "helmet").id].armor.get("vision_mult", 1.0))
	return sim.toward(a.pos, e.pos).length() <= eye and Heights.sight(sim, a.pos, e.pos)


# ---------- 알려 주기 ----------

## 동료에게만 보이는 적을 알린다(spotted 사건과 말). 나나 동료가 보던 적은 한동안 안 보이다 다시 나타났을 때만
static func _report(sim, a: Dictionary) -> void:
	var fresh := false
	for i in sim.enemies.size():
		var e: Dictionary = sim.enemies[i]
		if e.hp <= 0.0 or _dummy(sim, e) or not (e.seen or _views(sim, a, e)):
			continue
		if not e.seen and sim.time_left < a.known.get(i, INF) - AGAIN:
			sim.events.append({"type": "spotted", "index": i, "at": e.pos})
			fresh = true
		a.known[i] = sim.time_left
	if fresh:
		_say(sim, a, "spot")


## 짧게 끊어 쏘고 쉰다. 내가 위험하면 덜 쉬고, 숨은 적의 자리에도 쏴서 고개를 못 들게 한다
static func _shoot(sim, a: Dictionary, def: Dictionary, seen: bool, dt: float) -> void:
	a.rest -= dt / (float(def.cover_rest_mult) if a.covering else 1.0)
	var to: Vector2 = sim.toward(a.pos, a.last_known)
	if a.rest > 0.0 or a.fire_cd > 0.0 or a.reload_left > 0.0 or absf(a.facing.angle_to(to)) > EnemyAI.AIMED or (seen and a.aim_t < float(def.react_sec)) \
			or not seen and not (a.covering and to.length() <= float(a.gun.range) and Heights.reach(sim, a.pos, a.last_known) >= to.length() - PIN_NEAR):
		return
	a.fire_cd = Combat.fire_interval(a.gun)
	Gunplay.shoot(sim, a.pos, to.normalized(), a.gun, float(def.spread_mult) * AllyBag.wear_spread(sim), Gunplay.ALLY, 1.0, Heights.slope(sim, a.pos, a.last_known))
	EnemyAI.hear_shot(sim, a.pos, float(a.gun.get("noise", INF)), a.pos)
	a.burst -= 1
	if a.burst <= 0:
		a.burst = maxi(1, roundi(sim.rng.randi_range(int(def.burst[0]), int(def.burst[1])) * AllyBag.burst_mult(sim)))
		a.rest = sim.rng.randf_range(float(def.rest_sec[0]), float(def.rest_sec[1]))
	a.mag -= 1
	AllyBag.spent(sim)


## 동료의 총알이 from에서 to로 지나갔다 (lofty: 층을 뺀 평면 자리): 스친 적은 조준이 흐트러져 처음부터 다시 겨눈다 (쏘지 못하는 것은 아니다)
static func suppress(sim, from: Vector2, to: Vector2, lofty: bool) -> void:
	var least := float(sim.rules.enemy_reaction_sec) * float(sim.diff.enemy_reaction)
	for e in sim.enemies:
		var at: Vector2 = sim.flat(e.pos) if lofty else e.pos
		if e.hp > 0.0 and e.aim_t > least and Geometry2D.get_closest_point_to_segment(at, from, to).distance_to(at) <= GRAZE:
			e.aim_t = least


# ---------- 건네기 ----------

## 나에게 필요한 것 {kind: ammo|med, id, qty, from: own(귀속 보급품)|kit(내가 맡긴 것)}. 없으면 {}. 약: 다쳤는데 쓸 약이 없다. 탄: 든 총에 남은 탄이 한 탄창이 안 된다
static func _need(sim, a: Dictionary) -> Dictionary:
	var p: Dictionary = sim.player
	var def: Dictionary = sim.db.allies[a.id]
	if sim.trade:  # 내가 동료의 짐을 정리하는 중이다
		return {}
	var out := {}
	if (p.bleeding or p.hp < float(def.med_below) * float(sim.rules.player.hp)) and p.heal_left <= 0.0 and Supplies.pick_heal(sim) == "":
		out = {"kind": "med", "id": def.med, "qty": 1, "from": "own"} if a.gifts.med > 0 else AllyBag.spare(sim, "med", {}, 1)
	var gun: Dictionary = sim.defs.get(p.slot, {}).get("weapon", {})
	if out.is_empty() and gun.has("ammo") and p.mag[p.slot] + Supplies.reserve(sim, gun) < int(gun.mag_size):
		var n := mini(int(def.ammo_mags) * int(gun.mag_size), int(sim.db.items[gun.ammo].max_stack))
		out = {"kind": "ammo", "id": gun.ammo, "qty": n, "from": "own"} if a.gifts.ammo > 0 else AllyBag.spare(sim, "ammo", gun, n)
	return out


static func _hand(sim, a: Dictionary, dt: float) -> void:
	if a.give_t == 0.0:
		_say(sim, a, a.gift.kind)
	a.give_t += dt
	if a.lost_t >= KEEP_SEC:
		EnemyAI.face(sim, a, sim.toward(a.pos, sim.player.pos), dt)
	if a.give_t < HAND_SEC:
		return
	var stack := Inventory.new_stack(sim.db.items, a.gift.id, a.gift.qty) if a.gift.from == "own" else AllyBag.pull(sim, a.gift.id, a.gift.qty)
	if not stack.is_empty():
		Bag.stow(sim, stack)
		sim.events.append({"type": "loot", "name": sim.db.items[stack.id].name, "qty": int(stack.qty)})
	if a.gift.from == "own":
		a.gifts[a.gift.kind] -= 1
	a.gift = {}
	a.give_t = 0.0


## 손이 닿는지: 같은 층, 벽 없이 far 안
static func near_me(sim, far: float) -> bool:
	return _gap(sim, sim.ally) <= far and Grid.line_of_sight(sim.layout.walls, sim.layout.size, sim.player.pos, sim.ally.pos)


# ---------- 다침 ----------

static func hurt(sim, damage: float) -> void:
	var a: Dictionary = sim.ally
	a.hp = maxf(0.0, a.hp - damage)
	a.calm_t = 0.0
	sim.events.append({"type": "ally_hit"})
	if a.hp > 0.0:
		return
	a.down = float(sim.db.allies[a.id].down_sec) if a.raises > 0 else 0.0
	a.act = ""
	a.path = []
	a.vel = Vector2.ZERO
	a.gift = {}
	a.pick = -1
	a.covering = false
	_say(sim, a, "down")
	sim.events.append({"type": "ally", "what": "down" if a.down > 0.0 else "out"})


## 일으켰다
static func raise_up(sim) -> void:
	var a: Dictionary = sim.ally
	a.raises -= 1
	a.down = 0.0
	a.hp = a.hp_max * float(sim.db.allies[a.id].raise_hp)
	a.calm_t = 0.0
	a.lost_t = INF
	a.foe = -1
	_say(sim, a, "up")


## 일으킬 수 있게 쓰러져 있고 손이 닿는지
static func helpable(sim) -> bool:
	return not sim.ally.is_empty() and sim.ally.down > 0.0 and near_me(sim, float(sim.rules.interact_range))


## 적과 싸우는 중인지 (방금 놓친 적까지)
static func fighting(sim) -> bool:
	return sim.ally.hp > 0.0 and (sim.ally.lost_t < KEEP_SEC or sim.ally.told)


static func raise_sec(sim) -> float:
	return float(sim.db.allies[sim.ally.id].raise_sec)


## 다음 출격까지 쉬어야 하는 판 수 (RaidRules.settle)
static func rest_raids(sim) -> int:
	var rest: Array = sim.db.allies[sim.ally.id].rest_raids
	return int(rest[1]) if sim.ally.hp <= 0.0 else int(rest[0]) if sim.outcome == "died" else 0


# ---------- 보이는 값 ----------

static func hud(sim) -> Dictionary:
	var a: Dictionary = sim.ally
	if a.is_empty():
		return {}
	var what := ""  # 명령(order) 말고 지금 따로 하는 일
	if a.order == "collect":
		what = "수집 중" if a.pick >= 0 else "가방 가득" if AllyBag.full(sim) else ""
	if a.hp <= 0.0:
		what = "쓰러짐 %d초 · %dm" % [ceili(a.down), roundi(sim.toward(sim.player.pos, a.pos).length())] if a.down > 0.0 else "부상"
	elif a.give_t > 0.0 or not a.gift.is_empty():
		what = "건네는 중"
	elif fighting(sim):
		what = "엄호 중"
	return {"name": sim.db.allies[a.id].name, "what": what, "order": a.order, "hp": a.hp / a.hp_max, "up": a.hp > 0.0, "help": helpable(sim)}


## 말풍선: 다른 말을 하고 있지 않고, 같은 말을 한 지 오래됐을 때만
static func _say(sim, a: Dictionary, kind: String) -> void:
	var urgent: bool = kind in ["down", "up", "follow", "collect", "hold", "go"]
	if not urgent and (a.say_t > 0.0 or sim.time_left > a.said.get(kind, INF) - SAY_GAP):
		return
	var lines: Array = sim.db.allies[a.id].lines[kind]
	a.say = lines[int(sim.time_left) % lines.size()]
	a.say_t = EnemyAI.SAY_SEC * 1.5
	a.said[kind] = sim.time_left
