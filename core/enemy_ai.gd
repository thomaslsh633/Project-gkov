## 적 AI: 순찰 -> (소리를 들으면) 수색 -> (알아보면) 공격. 총에 맞거나 총소리를 들으면 바로 공격(alarm). 적 한 명의 상태 사전(e)만 바꾸고, 쏠지 여부만 돌려준다.
## 지도·길찾기·난수·플레이어 위치는 RaidSim(sim)에서 읽기만 한다. 총알을 만들고 맞히는 건 gunplay.gd가 한다.
## 공정함: 적은 보거나 듣거나 맞거나 동료에게 전해 들은 것만 안다. 보이지 않을 때는 sim.player.pos가 아니라 e.last_known을 쓴다 (docs/ai-plan.md 6장의 규칙)
extends RefCounted

const Grid = preload("res://core/grid.gd")
const Lighting = preload("res://core/lighting.gd")
const Combat = preload("res://core/combat.gd")
const Interact = preload("res://core/interact.gd")
const Senses = preload("res://core/senses.gd")
const Drone = preload("res://core/drone.gd")
const Cover = preload("res://core/cover.gd")
const Squad = preload("res://core/squad.gd")
const Throwables = preload("res://core/throwables.gd")
const Heights = preload("res://core/heights.gd")

## 밸런스 수치(알아채는 거리, 수색·순찰 시간, 다가서는 거리 등)는 rules.json의 enemy_ai에 있다. 여기는 동작 방식에 딸린 값만 둔다
const BEHAVIORS := ["rush", "ranged", "push", "dummy"]  # 바짝 붙는다 / 숨어서 거리를 두고 쏜다 / 천천히 밀고 들어오며 견제한다 / 사격장 표적
const RADIUS := 0.35
const REPATH_SEC := 0.5
const SAY_SEC := 1.2     # 외침 말풍선이 떠 있는 시간
const STRIDE := 2.0      # 이만큼(m) 갈 때마다 발소리가 난다
const AIMED := 0.12      # 겨눈 방향이 이 각도(라디안) 안에 들어와야 쏜다
const DASH := 1.25       # 숨으러 달릴 때와
const SIDESTEP := 0.7    # 나와서 쏠 때의 빠르기 배율
const DASH_SEC := 4.0    # 이 안에 숨을 자리에 못 닿으면 그만둔다
const SLIM := 0.4        # 모서리를 질러갈 때 몸의 반폭. 문턱에 몸 끝이 걸리는 것은 Grid.move_box가 비켜 준다
const CUT_SEC := 0.12    # 질러갈 수 없으면 이만큼 뒤에 다시 본다
const ARRIVE := 6.0      # 멈추거나 크게 꺾을 자리의 앞에서 느려지는 정도: 1m 남았을 때의 빠르기(m/s)
const JAM_SEC := 0.5     # 이만큼 제자리걸음을 하면 길을 다시 찾고, 세 배가 되면 그만둔다
const POST := 3.0        # 순찰할 자리에서 이 안에 상자나 문, 창이 있으면 그 앞으로 간다
const GAZE := 0.3        # 두리번거릴 때 몸을 돌리는 빠르기의 배율
const FLEE_FAR := [8.0, 16.0]  # 달아날 자리까지의 거리(m)
const FLEE_STEPS := 30
const PIN_NEAR := 1.5    # 견제 사격은 마지막으로 본 자리의 이만큼(m) 앞까지만 트여 있으면 된다: 내가 숨은 모서리를 때린다
const DODGE_STEPS := 8   # 내 수류탄을 피해 뛸 자리를 이 걸음 안에서 찾는다
const CLEAR := 1.5       # 동료가 던진 수류탄의 범위에서 이만큼(m) 밖에 멈춘다
const AHEAD := 6.0       # 마지막 자리에 없으면 내가 가던 쪽으로 이만큼(m) 더 찾아 본다
const BESIDE := 3        # 순찰할 때 앞장선 동료에게서 이 칸 안을 따라다닌다
const LOYAL := 2.0       # 나와 동료가 다 보이면 가까운 쪽을 노리되, 겨누던 사람을 이만큼(m) 더 가깝게 친다 (처음에는 나)
const ASLEEP := 70.0      # 순찰하는 적은 나와 이만큼(m)보다 멀면 멈춰 쉰다: 내 총소리(45m)도 드론의 눈(50+18m)도 닿지 않는 거리라 티가 나지 않는다
const FLUSHED_SEC := 1.5 # 숨은 자리가 뚫리거나 숨을 데가 없으면 이만큼은 트인 곳에서 싸운다


## 적 한 명의 tick. 쏘아야 하면 true (탄창·쿨다운은 여기서 줄인다). 겨눈 것이 내가 아니라 드론이면 e.aerial, 동료면 e.mate
static func update(sim, e: Dictionary, dt: float) -> bool:
	e.moving = false
	if e.state == "patrol" and sim.flat(e.pos).distance_squared_to(sim.flat(sim.player.pos)) > ASLEEP * ASLEEP:
		return false
	var fire := _act(sim, e, dt)
	if not e.moving and e.vel != Vector2.ZERO:  # 걷기를 그쳤다: 몇 걸음에 걸쳐 멈춘다
		walk(sim, e, Vector2.ZERO, dt)
	e.moving = e.vel.length() > 0.2
	return fire


## 적이나 내 동료(sim.ally)의 정의. 동료도 여기의 걷기(follow·walk·face)를 쓴다
static func _who(sim, e: Dictionary) -> Dictionary:
	return sim.db.allies[e.id] if is_same(e, sim.ally) else sim.db.enemies[e.id]


## 적의 걸음 빠르기 (난이도까지. 동료는 난이도를 타지 않는다)
static func _pace(sim, e: Dictionary) -> float:
	return float(_who(sim, e).move_speed) * (1.0 if is_same(e, sim.ally) else float(sim.diff.enemy_speed))


static func _act(sim, e: Dictionary, dt: float) -> bool:
	var def: Dictionary = sim.db.enemies[e.id]
	if def.behavior == "dummy":  # 사격장 표적: 움직이지도 쏘지도 않고, 맞아도 경계하지 않으며 쏘는 사람을 바라본다
		e.state = "patrol"
		e.facing = (sim.player.pos - e.pos).normalized()
		return false
	var ai: Dictionary = sim.rules.enemy_ai
	var w: Dictionary = sim.db.items[def.weapon].weapon
	var speed := _pace(sim, e)
	e.fire_cd -= dt
	e.say_t -= dt
	e.noise_t -= dt
	e.repath_t -= dt
	e.hold_t -= dt
	e.act_t -= dt
	e.off = 0.0
	e.loose = 1.0
	if e.reload_left > 0.0:
		e.reload_left -= dt
		if e.reload_left <= 0.0:
			e.mag = int(w.mag_size)

	var above := Heights.overlooks(sim, e.pos, sim.player.pos)
	var far: float = float(def.vision_range) * float(sim.diff.enemy_vision) * (float(ai.alert_sight) if e.state == "attack" else 1.0)  # 아무리 밝아도 이보다 멀리는 못 본다
	var me: bool = not (above and e.state == "patrol") and sim.toward(e.pos, sim.player.pos).length_squared() <= far * far and sees(sim, e, sim.player.pos, float(ai.near_sense), Senses.hide_mult(sim) * _alert(sim, e))  # 위층에서 순찰하는 적은 아래의 나를 지나친다: 들킨 뒤에만 창에서 쏜다
	if e.act != "flee":
		_mind_grenade(sim, e, dt)
	var mate := _picks_mate(sim, e, me)
	var person := me or mate
	var aerial: bool = not person and not e.act in ["alarm", "dodge"] and _spots_drone(sim, e)  # 둘 다 보이면 사람을 먼저 쏜다
	var target: Vector2 = Drone.on_map(sim) if aerial else sim.ally.pos if mate else sim.player.pos
	if e.state != "attack" and _noticing(sim, e, person, target, dt):
		return false
	var seen := person or aerial
	if mate:
		above = Heights.overlooks(sim, e.pos, target)
	var to: Vector2 = sim.toward(e.pos, target)
	var split := Heights.split(sim, e.pos, target)
	var dist := to.length()
	if e.aerial != aerial or (person and e.mate != mate):  # 겨눌 것이 바뀌면 다시 겨눈다
		e.aerial = aerial
		e.mate = mate
		e.aim_t = 0.0
	var had: bool = e.aim_t > 0.0  # 바로 앞 tick까지 나를 보고 있었다
	if seen:
		if e.state != "attack":
			_say(sim, e, "spot")
			e.warned = false
		e.state = "attack"
		e.drift = sim.toward(e.last_known, target) if e.aim_t > 0.0 else Vector2.ZERO  # 보는 동안 내가 움직인 쪽
		e.last_known = target
		e.aim_t += dt
	else:
		e.aim_t = 0.0

	if def.get("flees", false) and not e.fled and e.state != "patrol" and sim.thinks > 0 and Squad.abandoned(sim, e):
		sim.thinks -= 1
		_flee(sim, e)
	match e.state:
		"patrol":
			if e.path.is_empty():
				_look_around(sim, e, dt)
				e.wait_t -= dt
				if e.wait_t <= 0.0:
					_stroll(sim, e)
					e.wait_t = sim.rng.randf_range(float(ai.patrol_wait[0]), float(ai.patrol_wait[1]))
			else:
				follow(sim, e, speed * float(ai.patrol_speed_mult), dt)
		"search":
			if e.path.is_empty():
				_look_around(sim, e, dt)
				e.wait_t -= dt
				if e.wait_t <= 0.0 and e.drift != Vector2.ZERO:  # 없으면 가던 쪽을 한 번 더
					_investigate(sim, e, _guess(sim, e.last_known, e.last_known + e.drift.normalized() * AHEAD))
				elif e.wait_t <= 0.0:
					e.state = "patrol"
			else:
				follow(sim, e, speed, dt)
		"attack":
			if aerial:
				e.act = ""
			elif e.act == "" and person and e.act_t <= 0.0 and sim.thinks > 0 and (e.window or not (split and above)) and (def.behavior == "ranged" or def.behavior == "push" and e.reload_left > 0.0):
				sim.thinks -= 1
				e.spot = Cover.find(sim, e, w)
				if e.spot.is_empty():
					e.act_t = FLUSHED_SEC
					_shout(sim, e, "nowhere")
				else:
					_shout(sim, e, "cover")
					_dash(sim, e)
			if e.act != "":
				return _from_cover(sim, e, w, speed, person, dt)
			if not seen and had and def.behavior == "push" and e.reload_left <= 0.0:  # 숨은 자리에 계속 쏴 고개를 못 들게 한다
				e.act = "pin"
				e.act_t = float(ai.pin_sec)
				e.spot = [e.pos, e.pos]
				_say(sim, e, "pin")
				return false
			if not seen:
				_say(sim, e, "lost")
				_investigate(sim, e, e.last_known, e.drift)
				return false
			face(sim, e, to, dt)
			var keep := float(w.range) * float(ai.ranged_keep_mult) if aerial or def.behavior == "ranged" else float(ai[def.behavior + "_keep"])
			if dist > keep or (split and not aerial and (def.behavior != "ranged" or above and not e.window)):  # 층이 다르면 계단으로 온다
				if (split or not heads_for(sim, e, target)) and e.repath_t <= 0.0:
					path_to(sim, e, target)
				var pace := speed * (float(ai.push_mult) if def.behavior == "push" else DASH if dist > float(w.range) else 1.0)
				follow(sim, e, pace if split else minf(pace, (dist - keep) * ARRIVE), dt, false)  # 멈출 거리에 가까울수록 느리게: 내가 천천히 움직이면 같은 빠르기로 따라온다
			elif def.behavior == "ranged" and not aerial and dist < keep * 0.5:  # 숨을 데가 없으면 물러나며 쏜다
				e.path = []
				walk(sim, e, -to.normalized() * minf(speed * 0.5, (keep * 0.5 - dist) * ARRIVE), dt)
			return _fire(sim, e, w, to)
	return false


## 다음 순찰 자리로. 앞장은 상자나 문, 창 앞을 고르되 최근에 간 곳은 피하고, 나머지는 앞장이 가는 곳 둘레로 따라나선다. 있던 층 안에서만
static func _stroll(sim, e: Dictionary) -> void:
	var head := Squad.leader(sim, e)
	var lead: bool = is_same(head, e) or sim.floor_of(head.pos) != sim.floor_of(e.pos)
	var wide := 8 if lead else BESIDE
	for k in 8:  # 걸을 수 있는 칸이 나올 때까지 몇 번 고른다
		var goal: Vector2 = (e.pos if lead else head.pos if head.path.is_empty() else head.path[-1]) + Vector2(sim.rng.randi_range(-wide, wide), sim.rng.randi_range(-wide, wide))
		if lead:
			var near: Array = sim.posts.filter(func(p): return p.distance_to(goal) < POST)
			if not near.is_empty():
				goal = near[sim.rng.randi() % near.size()]
			if e.been.any(func(p): return p.distance_to(goal) < POST):
				continue
		if sim.floor_of(goal) != sim.floor_of(e.pos) or not path_to(sim, e, goal):
			continue
		if lead:
			e.been = e.been.slice(-2) + [goal]
			for o in sim.enemies:  # 동료도 조금 뒤에 함께 나선다
				if o.squad == e.squad and e.squad >= 0 and o.state == "patrol" and not is_same(o, e):
					o.path = []
					o.wait_t = sim.rng.randf_range(0.2, 1.0)
		return


## 서 있는 동안 두리번거린다: 트인 쪽을 골라 천천히 돌아보고, 잠시 뒤 다른 쪽을 본다
static func _look_around(sim, e: Dictionary, dt: float) -> void:
	e.gaze_t -= dt
	if e.gaze_t <= 0.0:
		var ai: Dictionary = sim.rules.enemy_ai
		e.gaze_t = sim.rng.randf_range(float(ai.gaze_sec[0]), float(ai.gaze_sec[1]))
		var best := -1.0
		for k in 5:
			var dir := Vector2.from_angle(sim.rng.randf() * TAU)
			var open := Grid.ray(sim.layout.walls, sim.layout.size, e.pos, dir, 10.0)
			if open > best:
				best = open
				e.gaze = dir
	face(sim, e, e.gaze, dt * GAZE)


## 나 대신 동료를 노리거나 의심할지: 나와 똑같이 알아본다 (위층에서 순찰하는 적은 아래를 지나치고, 풀숲에 가만히 있으면 가까워야 보인다)
static func _picks_mate(sim, e: Dictionary, me: bool) -> bool:
	if sim.ally.get("hp", 0.0) <= 0.0 or e.state == "patrol" and sim.floor_of(e.pos) > sim.floor_of(sim.ally.pos):
		return false
	var far: float = float(sim.rules.enemy_ai.alert_sight) if e.state == "attack" else float(sim.rules.vision.grass_mult) if Senses.in_grass(sim, sim.ally) else 1.0
	var gap: float = sim.toward(e.pos, sim.ally.pos).length() + (-LOYAL if e.mate else LOYAL)
	return (not me or gap < sim.toward(e.pos, sim.player.pos).length()) \
			and sees(sim, e, sim.ally.pos, float(sim.rules.enemy_ai.near_sense), Lighting.seen(sim, sim.ally.pos, "enemy_vision") * far)


## 의심 게이지: 나나 동료가 보이는(seen) 동안 차고(가까울수록 빨리) 안 보이면 빠진다. 다 차야 공격한다. 차는 동안은 멈춰서 그 자리(at)를 돌아본다 (true)
static func _noticing(sim, e: Dictionary, seen: bool, at: Vector2, dt: float) -> bool:
	var ai: Dictionary = sim.rules.enemy_ai
	if seen:
		var far: float = sim.toward(e.pos, at).length() / float(sim.db.enemies[e.id].vision_range)
		e.sus += dt / maxf(dt, lerpf(float(ai.notice_sec[0]), float(ai.notice_sec[1]), minf(far, 1.0)) * float(sim.diff.enemy_reaction))
		e.glimpse = e.sus < 1.0
		if e.glimpse:
			e.last_known = at
			face(sim, e, sim.toward(e.pos, at), dt)
		return e.glimpse
	if e.glimpse and e.sus >= 0.5:  # 알아보기 직전에 숨었다: 본 자리로 확인하러 간다
		_investigate(sim, e, e.last_known)
	e.glimpse = false
	e.sus = clampf(e.sus - dt / float(ai.forget_sec), 0.0, 1.0)
	return false


## 동료를 모두 잃고 혼자 남았다: 외치고 내가 못 보는 데로 한 번 달아난다. 내 옆을 지나야만 갈 수 있으면 그대로 싸운다
static func _flee(sim, e: Dictionary) -> void:
	e.fled = true
	var from: Vector2 = e.last_known
	var best_gap: float = e.pos.distance_to(from) - Cover.TOWARD
	for k in 8:
		var goal: Vector2 = sim.center(Grid.cell_of(e.pos + from.direction_to(e.pos).rotated(sim.rng.randf_range(-1.5, 1.5)) * sim.rng.randf_range(FLEE_FAR[0], FLEE_FAR[1])))
		if not sim.astar.has_point(sim.point_id(Grid.cell_of(goal))) or sim.floor_of(goal) != sim.floor_of(e.pos) or Cover.hits(sim, from, goal):
			continue
		var way := route(sim, e.pos, goal)
		if way.is_empty() or way[-1] != goal or way.size() > FLEE_STEPS:
			continue
		var gap: float = way.map(func(p): return p.distance_to(from)).min()
		if gap > best_gap:
			best_gap = gap
			e.path = way
			e.act = "flee"
	if e.act == "flee":
		e.state = "attack"
		e.act_t = e.path.size() / _pace(sim, e) * 2.0
		e.spot = [e.path[-1], e.path[-1]]
		_say(sim, e, "flee")


## 무리에서 뽑혀 at에 수류탄을 던진다. 외치고 frag_warn_sec 동안 떨어질 자리를 보여 준 다음이다 (그 전에 쓰러뜨리면 못 던진다)
static func lob(sim, e: Dictionary, at: Vector2) -> void:
	e.state = "attack"
	e.act = "lob"
	e.act_t = float(sim.rules.enemy_ai.frag_warn_sec) * float(sim.diff.enemy_reaction)
	e.path = []
	e.spot = [Throwables.course(sim, sim.db.enemies[e.id].grenade, e.pos, at)[-1].pos, at]  # [튕겨서 터질 자리, 던지는 자리]
	e.last_known = at
	_say(sim, e, "frag")


## 내가 던진 파편 수류탄이 눈에 보이고 그 범위 안에 있으면, frag_react_sec 뒤에 외치고 가장 가까운 안전한 칸으로 뛴다. 등 뒤에 떨어져 못 본 적은 그대로 있는다
static func _mind_grenade(sim, e: Dictionary, dt: float) -> void:
	var near: Array = sim.blasts.filter(func(b): return not b.foe and e.act != "dodge" and e.pos.distance_to(b.pos) <= b.radius \
			and Cover.open(sim, b.pos, e.pos) and sees(sim, e, b.at, 0.0, Lighting.seen(sim, b.at, "enemy_vision")))
	if near.is_empty():
		e.duck_t = 0.0
		return
	e.duck_t += dt
	if e.duck_t < float(sim.rules.enemy_ai.frag_react_sec) * float(sim.diff.enemy_reaction) or sim.thinks <= 0:
		return
	sim.thinks -= 1
	e.duck_t = 0.0
	var way := Throwables.way_out(sim, e.pos, near[0].pos, near[0].radius, DODGE_STEPS)
	if way.is_empty():  # 막다른 곳: 피할 수 없다
		return
	if e.state != "attack":
		e.last_known = near[0].pos
		e.warned = false
	e.state = "attack"
	e.glimpse = false
	e.act = "dodge"
	e.act_t = 0.0
	e.path = way
	e.spot = [way[-1], way[-1]]
	_say(sim, e, "dodge")


## 숨을 자리로 달려가(go) 숨었다가(hide, 재장전은 여기서) 한 걸음 나와 쏘고(peek) 다시 숨는다. 옆으로 돌 때(flank)는 다 가서 peek부터.
## 그 밖의 동작: 숨은 자리에 견제 사격(pin), 수류탄(lob), 달아나기(flee), 총소리 난 쪽으로 돌아보기(alarm)와 달려가기(charge), 내 수류탄 피하기(dodge).
## me: 노리는 사람(나나 동료)이 보이는지. 쏘아야 하면 true.
## e.act를 비우면 다음 tick부터 트인 곳에서 싸운다. e.act_t: 그 동작에 남은 시간 (비어 있을 때는 다시 숨을 자리를 찾기까지)
static func _from_cover(sim, e: Dictionary, w: Dictionary, speed: float, me: bool, dt: float) -> bool:
	var ai: Dictionary = sim.rules.enemy_ai
	var to: Vector2 = sim.toward(e.pos, e.last_known)
	var push: bool = sim.db.enemies[e.id].behavior == "push"
	match e.act:
		"alarm", "charge":
			if me:
				e.act = ""
				_shout(sim, e, "spot")
			elif e.act == "alarm":  # 돌아봤는데 안 보이면 달려간다
				face(sim, e, to, dt)
				if to.length() < 0.01 or absf(e.facing.angle_to(to)) < AIMED:
					e.act = "charge"
					var post := Cover.find(sim, e, w) if e.window else []  # 창가를 맡았다: 내려가지 않고 쏠 창으로 간다
					if not post.is_empty():
						e.spot = post
						_dash(sim, e)
			else:
				if e.spot[0] != e.last_known and e.repath_t <= 0.0:
					e.spot = [e.last_known, e.last_known]
					path_to(sim, e, Interact.before_lift(sim, e.last_known))
				var clear := Heights.clear(sim, e.pos, e.last_known)
				if clear:  # 길이 돌아가더라도 쏜 쪽을 보며 달린다
					face(sim, e, to, dt)
				follow(sim, e, speed, dt, not clear)
				if e.path.is_empty() and e.spot[0] == e.last_known:  # 다 왔는데 없다
					_say(sim, e, "lost")
					_investigate(sim, e, e.last_known)
		"dodge":
			follow(sim, e, speed * DASH, dt)
			if not sim.blasts.any(func(b): return not b.foe and e.pos.distance_to(b.pos) < b.radius + CLEAR):  # 터졌다
				e.act = ""
				e.path = []
		"flee":
			follow(sim, e, speed * DASH, dt)
			if e.path.is_empty() or e.act_t <= 0.0:  # 한숨 돌리며 둘러보다가 순찰로 돌아간다
				_investigate(sim, e, e.pos)
		"lob":
			face(sim, e, to, dt)
			if e.act_t <= 0.0:
				e.act = ""
				e.frags -= 1
				Throwables.toss(sim, sim.db.enemies[e.id].grenade, e.pos, e.spot[1], float(ai.frag_warn_sec) * float(sim.diff.enemy_reaction))
		"pin":
			face(sim, e, to, dt)
			if me or e.act_t <= 0.0 or e.reload_left > 0.0:
				e.act = ""
				e.act_t = 0.0
				return false
			if to.length() > float(ai.push_keep):
				if e.repath_t <= 0.0:
					path_to(sim, e, e.last_known)
				follow(sim, e, speed * float(ai.push_mult), dt, false)
			return _fire(sim, e, w, to, true)
		"flank":
			follow(sim, e, speed * DASH, dt)
			if e.path.is_empty() or e.act_t <= 0.0 or (me and e.pos.distance_to(e.last_known) < float(ai.flank_near)):  # 뒤의 것은 계단으로 올라와 마주쳤을 때
				e.act = "peek"
				e.act_t = float(ai.peek_sec)
				e.spot = [e.pos, e.pos]
				e.path = []
		"go":
			follow(sim, e, speed * DASH, dt)
			if e.path.is_empty() or e.act_t <= 0.0:
				if e.pos.distance_to(e.spot[0]) > 0.6:  # 길이 막혔다
					e.act = ""
					e.act_t = FLUSHED_SEC
				else:
					e.act = "hide"
					e.act_t = sim.rng.randf_range(float(ai.hide_sec[0]), float(ai.hide_sec[1]))
					if e.reload_left <= 0.0 and e.mag < int(w.mag_size) / 2:
						_reload(sim, e, w)
		"hide":
			face(sim, e, to, dt)
			if me and Cover.hits(sim, e.last_known, e.pos):  # 옆으로 돌아 들어왔다
				e.act = ""
				e.act_t = 0.0 if e.reload_left > 0.0 else FLUSHED_SEC
			elif e.act_t <= 0.0 and e.reload_left <= 0.0 and push:  # 재장전을 마쳤다: 다시 밀고 나간다
				e.act = ""
			elif e.act_t <= 0.0 and e.reload_left <= 0.0:
				e.act = "peek"
				e.act_t = float(ai.peek_sec)
				e.path = [e.spot[1]]
		"peek":
			follow(sim, e, speed * SIDESTEP, dt, false)
			face(sim, e, to, dt)
			if e.act_t <= 0.0 and not me:  # 나와 봤는데 없다
				e.act = ""
			elif e.act_t <= 0.0 or e.reload_left > 0.0:
				_dash(sim, e)
			elif me:
				return _fire(sim, e, w, to)
	return false


static func _dash(sim, e: Dictionary) -> void:
	e.act = "go"
	e.act_t = DASH_SEC
	path_to(sim, e, e.spot[0])


## 겨누기를 마쳤으면 한 발 (탄창과 쿨다운을 줄이고 true). 낮은 엄폐물 뒤의 나에게도 쏘고(총알이 얼마쯤 막힌다), 오래 볼수록 정확해진다.
## 내가 못 본 적의 첫 발과 순번(Squad)이 아닌 적의 견제 사격은 일부러 내가 지나온 쪽으로 빗나가 쏘는 방향만 알린다.
## pin: 보이지 않는 나 대신 마지막으로 본 자리에 넓게 쏜다. 위층의 적은 창가를 맡았고(e.window) 그 창이 내 화면에 있을 때만 쏘며, 첫 발은 내가 보고 있었어도 빗나간다
static func _fire(sim, e: Dictionary, w: Dictionary, to: Vector2, pin := false) -> bool:
	var above: bool = not e.aerial and Heights.overlooks(sim, e.pos, e.last_known)
	if above and not (e.window and e.shown):
		return false
	if e.reload_left > 0.0 or e.fire_cd > 0.0 or to.length() > float(w.range) or absf(e.facing.angle_to(to)) > AIMED \
			or (not pin and e.aim_t < float(sim.rules.enemy_reaction_sec) * float(sim.diff.enemy_reaction)) \
			or (pin and Heights.reach(sim, e.pos, e.last_known) < to.length() - PIN_NEAR):
		return false
	var ai: Dictionary = sim.rules.enemy_ai
	e.fire_cd = maxf(Combat.fire_interval(w), float(ai.pin_gap) if pin else 0.0)
	if not e.aerial:
		e.loose = lerpf(float(ai.loose_mult), 1.0, minf(e.aim_t / float(ai.loose_sec), 1.0))
		if not (e.turn or pin) or not (e.warned or e.seen and e.shown and not above):
			e.loose = 0.0
			var side: float = e.drift.dot(to.orthogonal())
			e.off = e.facing.angle_to(to) + atan2(float(sim.rules.player.radius) + float(ai.warn_gap), to.length()) * (signf(side) if absf(side) > 0.001 else [-1.0, 1.0][sim.rng.randi() % 2])
			e.fire_cd = maxf(e.fire_cd, float(ai.warn_sec))
		e.warned = true
	e.mag -= 1
	if e.mag <= 0:
		_reload(sim, e, w)
	return true


static func _reload(sim, e: Dictionary, w: Dictionary) -> void:
	e.reload_left = float(w.reload_sec)
	_say(sim, e, "reload")


## to 쪽으로 몸을 돌린다. 한 번에 돌 수 있는 각도에 한계가 있어 옆으로 돌면 틈이 생긴다
static func face(sim, e: Dictionary, to: Vector2, dt: float) -> void:
	if to.length() < 0.01:  # 바로 머리 위의 드론: 보던 쪽 그대로
		return
	var most := deg_to_rad(float(_who(sim, e).get("turn_deg", sim.rules.enemy_ai.turn_deg))) * dt
	e.facing = e.facing.rotated(clampf(e.facing.angle_to(to), -most, most)).normalized()


## 적이 그 자리를 볼 수 있는지: 시야 거리(× range_mult)·시야각·벽·연막. near 안은 시야각을 따지지 않는다
static func sees(sim, e: Dictionary, at: Vector2, near: float, range_mult := 1.0) -> bool:
	var def: Dictionary = sim.db.enemies[e.id]
	var to: Vector2 = sim.toward(e.pos, at)
	var dist := to.length()
	return dist <= float(def.vision_range) * float(sim.diff.enemy_vision) * range_mult \
			and (dist < near or absf(e.facing.angle_to(to)) <= _view_half(sim, def, dist)) \
			and Heights.sight(sim, e.pos, at)


## 교전 중인 적은 alert_sight배 멀리 본다: 멀리서 맞아도 달려오기만 하지 않고 반격한다. 순찰하거나 찾는 중에는 그대로라 몰래 다가갈 수 있다.
## 내 화면에 보이는 적(e.shown)만: 화면 밖에서 쏘면 대응할 수 없다. 내 시야보다 멀리 보지는 못하고, 풀숲에 가만히 숨은 나에게는 쓰지 않는다
static func _alert(sim, e: Dictionary) -> float:
	if e.state != "attack" or not e.shown or Senses.hidden(sim):
		return 1.0
	var far: float = float(sim.db.enemies[e.id].vision_range) * float(sim.diff.enemy_vision) * Senses.hide_mult(sim)
	return clampf(Senses.reach(sim, e.pos) / maxf(far, 0.01), 1.0, float(sim.rules.enemy_ai.alert_sight))


## 시야각의 절반(라디안): 가까이는 넓고 멀리는 좁다
static func _view_half(sim, def: Dictionary, dist: float) -> float:
	var m: Array = sim.rules.enemy_ai.view_mult
	return deg_to_rad(float(def.vision_deg) / 2.0) * lerpf(float(m[0]), float(m[1]), minf(dist / float(def.vision_range), 1.0))


## 적이 떠 있는 드론을 알아보는지. 작아서 사람보다 가까워야 보인다(drone.spot_mult). 거리는 높이까지 잰다. 드론이 그 자리를 볼 수 있으면 그 자리에서도 드론이 보인다
static func _spots_drone(sim, e: Dictionary) -> bool:
	if not sim.drone.get("state") in ["fly", "home"]:
		return false
	var def: Dictionary = sim.db.enemies[e.id]
	var to: Vector2 = sim.drone.pos - sim.flat(e.pos)
	var dist := Vector2(to.length(), sim.drone.alt - sim.floor_of(e.pos) * Grid.STORY).length()
	return dist <= float(def.vision_range) * float(sim.diff.enemy_vision) * float(sim.cond.get("enemy_vision", 1.0)) * float(sim.db.items[sim.drone.stack.id].drone.spot_mult) \
			and (dist < float(sim.rules.enemy_ai.near_sense) or absf(e.facing.angle_to(to)) <= _view_half(sim, def, dist)) \
			and Drone.uncovered(sim, e.pos, Drone.band(sim)) and Senses.clear(sim, Drone.eye(sim), sim.flat(e.pos))


## 레이저가 닿은 자리(at)를 본 순찰 중인 적은 빛이 온 쪽으로 찾으러 온다
static func notice(sim, at: Vector2) -> void:
	for e in sim.enemies:
		if e.hp > 0.0 and e.state == "patrol" and sim.db.enemies[e.id].behavior != "dummy" and sees(sim, e, at, 0.0):
			_investigate(sim, e, _guess(sim, at, sim.player.pos))


## 의심할 것도 없이 바로 교전에 들어간다: 총이 발사된 자리(at)로 돌아보고, 보이면 쏘고 안 보이면 달려간다.
## 그 자리만 안다: 그 뒤에 내가 옮긴 곳은 다시 보거나 듣기 전에는 모른다
static func alarm(sim, e: Dictionary, at: Vector2, cry: String) -> void:
	if sim.db.enemies[e.id].behavior == "dummy":
		return
	if not e.act in ["alarm", "charge"]:
		_say(sim, e, cry)
		e.act = "alarm"
		e.spot = [e.pos, e.pos]
		e.path = []
		e.warned = false
	e.state = "attack"
	e.glimpse = false
	e.last_known = at
	e.drift = Vector2.ZERO


## 맞았다(e). 나를 보고 있지 않았으면 쏜 자리(from)를 알아챈다. 숨거나 달아나는 중이면 마저 달리고, 던지던 수류탄은 던진다.
## 맞거나 쓰러지는 것을 본 동료도 함께 알아챈다
static func hurt(sim, e: Dictionary, from: Vector2) -> void:
	if e.hp > 0.0 and (e.aim_t <= 0.0 or e.aerial) and not e.act in ["go", "flee", "lob", "dodge"]:
		alarm(sim, e, from, "hit")
	for o in sim.enemies:
		if o.hp > 0.0 and o.state != "attack" and not is_same(o, e) and sees(sim, o, e.pos, float(sim.rules.enemy_ai.near_sense), Lighting.seen(sim, e.pos, "enemy_vision")):
			alarm(sim, o, from, "down")


## at에서 from 쪽으로 짐작한 자리: 방향이 조금 틀리고, 멀어도 guess_range까지만, 벽 앞까지만
static func _guess(sim, at: Vector2, from: Vector2) -> Vector2:
	var ai: Dictionary = sim.rules.enemy_ai
	var to: Vector2 = sim.toward(at, from).rotated(deg_to_rad(float(ai.guess_deg)) * sim.rng.randf_range(-1.0, 1.0))
	if to.length() < 0.01:
		return at
	var dir := to.normalized()
	return at + dir * maxf(0.0, Grid.ray(sim.layout.walls, sim.layout.size, at, dir, minf(to.length(), float(ai.guess_range))) - RADIUS)


## heading: 내가 가던 쪽 (알면)
static func _investigate(sim, e: Dictionary, at: Vector2, heading := Vector2.ZERO, cry := "hear") -> void:
	if e.state == "patrol":
		_say(sim, e, cry)
		e.warned = false
	e.state = "search"
	e.act = ""
	e.last_known = at
	e.drift = heading
	e.wait_t = float(sim.rules.enemy_ai.search_sec)
	path_to(sim, e, Interact.before_lift(sim, at))


## 꺼진 차단기를 보러 간다
static func check_out(sim, e: Dictionary, at: Vector2) -> void:
	_investigate(sim, e, at)


## 동료가 외쳐 내 자리(at)와 가던 쪽을 알려 줬다. 싸우는 중이면 겨눌 곳만 고치고, 아니면 그리로 간다
static func tell(sim, e: Dictionary, at: Vector2, heading: Vector2) -> void:
	var moved: bool = e.last_known.distance_to(at) > Squad.STILL
	if e.act in ["alarm", "charge"]:
		alarm(sim, e, at, "told")
	elif e.act == "flank":  # 돌아가는 길은 처음 들은 자리에 맞춘 것이다
		if e.last_known.distance_to(at) > Squad.STILL * 2.0:
			_investigate(sim, e, at, heading)
	elif e.state == "attack":
		e.last_known = at
	elif e.state == "patrol" or (moved and e.repath_t <= 0.0):
		_investigate(sim, e, at, heading, "told")


## 무리에서 뽑혀 way를 따라 known의 옆으로 돈다
static func flank(sim, e: Dictionary, known: Vector2, way: Array) -> void:
	e.state = "attack"
	e.act = "flank"
	e.act_t = way.size() / _pace(sim, e) * 2.0  # 길이 막히면 그만둔다
	e.path = way
	e.spot = [way[-1], way[-1]]
	e.last_known = known
	_say(sim, e, "flank")


## 외침: 문구는 enemies.json의 callouts[kind]에서 화면이 고른다
static func _say(sim, e: Dictionary, kind: String) -> void:
	e.say = kind
	e.say_t = SAY_SEC
	Senses.noise(sim, e, "talk")


## 다른 말을 하고 있지 않을 때만, 같은 말을 되풀이하지 않고 외친다
static func _shout(sim, e: Dictionary, kind: String) -> void:
	if e.say_t <= 0.0 and e.say != kind:
		_say(sim, e, kind)


## goal까지의 길을 e.path에 담는다 (닿을 수 없으면 가장 가까운 데까지). 걸을 수 있는 칸이 아니면 false
static func path_to(sim, e: Dictionary, goal: Vector2) -> bool:
	e.repath_t = REPATH_SEC
	e.path = []
	if Grid.is_wall(sim.layout.walls, sim.layout.size, Grid.cell_of(goal)) or not sim.astar.has_point(sim.point_id(Grid.cell_of(goal))):
		return false
	e.path = route(sim, e.pos, goal)
	return true


## 움직이는 상대에게 곧게 갈 수 있으면 길을 찾지 않고 그쪽으로 향한다: 칸 한가운데를 지그재그로 밟지 않고 매 tick 따라간다. 막혀 있으면 false
static func heads_for(sim, e: Dictionary, goal: Vector2) -> bool:
	if sim.floor_of(goal) != sim.floor_of(e.pos) or not Grid.fits(sim.layout.walls, sim.layout.size, e.pos, goal, SLIM):
		return false
	e.path = [goal]
	return true


## 걸을 수 있는 칸 to까지 지나갈 칸들의 한가운데 (닿을 수 없으면 가장 가까운 데까지)
static func route(sim, from: Vector2, to: Vector2) -> Array:
	return Array(sim.astar.get_id_path(sim.point_id(Grid.cell_of(from)), sim.point_id(Grid.cell_of(to)), true).slice(1)) \
			.map(func(id): return sim.center(Vector2i(id % sim.layout.size.x, id / sim.layout.size.x)))


## 속도를 want로 accel_sec에 걸쳐 바꾸며 한 걸음 옮기고 옮긴 거리를 돌려준다. 막히면 속도도 그만큼 준다
static func walk(sim, e: Dictionary, want: Vector2, dt: float) -> float:
	var was: Vector2 = sim.flat(e.pos)
	e.vel = e.vel.move_toward(want, _pace(sim, e) / float(sim.rules.enemy_ai.accel_sec) * dt)
	sim.step(e, e.vel * dt, RADIUS)
	e.vel = (sim.flat(e.pos) - was) / dt
	e.moving = true
	var gone: float = e.vel.length() * dt
	e.stride += gone
	if e.stride >= STRIDE:
		e.stride = 0.0
		Senses.noise(sim, e, "walk" if e.state == "patrol" else "step")  # 순찰은 걷고, 찾거나 쫓을 때는 뛴다
	return gone


## e.path를 따라 걷는다. 곧게 갈 수 있으면 모서리를 질러가고, 크게 꺾거나 멈출 자리 앞에서 느려진다.
## look: 가는 쪽을 볼지 (아니면 보는 방향은 부른 쪽이 정한다)
static func follow(sim, e: Dictionary, speed: float, dt: float, look := true) -> void:
	if e.path.is_empty() or e.hold_t > 0.0 or _blast_ahead(sim, e):  # hold_t: 동료를 먼저 보내는 중 (Squad)
		return
	e.cut_t -= dt
	if e.cut_t <= 0.0 and e.path.size() > 1:
		if Grid.fits(sim.layout.walls, sim.layout.size, e.pos, e.path[1], SLIM):
			e.path.pop_front()
		else:
			e.cut_t = CUT_SEC
	var to: Vector2 = sim.flat(e.path[0]) - sim.flat(e.pos)  # 계단 한가운데에서는 다음 점이 다른 층이다
	while to.length() < (0.1 if e.path.size() == 1 else maxf(0.1, speed * dt)):
		e.path.pop_front()
		if e.path.is_empty():
			return
		to = sim.flat(e.path[0]) - sim.flat(e.pos)
	var here := Grid.cell_of(e.pos)
	var way := Grid.cell_of(e.path[0]) - here
	if way.length_squared() == 1 and Grid.side(sim.layout.walls, sim.layout.size, here, way) == Grid.DOOR:
		var door: Dictionary = Interact.door_at(sim, here, way)
		if door.is_empty():  # 닫힌 엘리베이터 문은 열지 못한다
			e.path = []
			return
		face(sim, e, Vector2(way), dt)
		e.door_t += dt
		if e.door_t >= float(sim.rules.enemy_ai.door_sec):
			e.door_t = 0.0
			Interact.set_door(sim, door, true)
			Senses.noise(sim, e, "door")
		return
	var pace := speed
	if e.path.size() == 1:
		pace = minf(speed, to.length() * ARRIVE)
	elif absf(to.angle_to(sim.flat(e.path[1]) - sim.flat(e.path[0]))) > PI / 3.0:
		pace = clampf(to.length() * ARRIVE, speed * 0.7, speed)
	var gone := walk(sim, e, to.normalized() * pace, dt)
	if look:
		face(sim, e, to, dt)
	var jam: float = e.jam
	e.jam = 0.0 if gone > pace * dt * 0.2 else jam + dt
	if jam < JAM_SEC and e.jam >= JAM_SEC:  # 걸렸다: 지금 칸의 한가운데부터 다시
		e.path = [sim.center(here)] + route(sim, e.pos, e.path[-1])
	elif e.jam >= JAM_SEC * 3.0:
		e.path = []
		e.jam = 0.0


## 적이 던진(던질) 수류탄의 범위로 걸어 들어가려는지. 이미 그 안에서 비켜서는 내 동료는 가던 대로 간다
static func _blast_ahead(sim, e: Dictionary) -> bool:
	return not (is_same(e, sim.ally) and e.act == "dodge") and sim.blasts.any(func(b): return b.foe and e.pos.distance_to(b.pos) < b.radius + CLEAR and (e.path[0] - e.pos).dot(b.pos - e.pos) > 0.0)


## 소리: 듣는 범위(와 소리 크기 loud) 안의 적이 소리 난 곳을 찾으러 온다. 땅은 소리를 막는다. 총소리는 loud = INF
static func hear(sim, at: Vector2, loud := INF) -> void:
	for e in sim.enemies:
		if e.hp > 0.0 and sim.db.enemies[e.id].behavior != "dummy" and hears(sim, e, at, loud):
			if e.act in ["alarm", "charge"]:  # 달려가다 다른 소리(유인기 등)를 들으면 그쪽으로 튼다
				e.last_known = at
			elif e.state != "attack":
				_investigate(sim, e, at)


## 총소리나 폭발, 곁에 박힌 총알(at): 들은 적은 바로 교전에 들어간다. from: 쏜 자리.
## 적이 쏜 소리(mine = false)에는 이미 달려가던 적이 방향을 틀지 않는다
static func hear_shot(sim, at: Vector2, loud: float, from: Vector2, mine := true) -> void:
	for e in sim.enemies:
		if e.hp > 0.0 and (e.state != "attack" or mine and e.act in ["alarm", "charge"]) and hears(sim, e, at, loud):
			alarm(sim, e, from, "shot")


static func hears(sim, e: Dictionary, at: Vector2, loud := INF) -> bool:
	return not sim.apart(e.pos, at) and sim.flat(e.pos).distance_to(sim.flat(at)) <= minf(loud, float(sim.db.enemies[e.id].hearing_range) * float(sim.diff.enemy_hearing) * float(sim.cond.get("enemy_hearing", 1.0)))
