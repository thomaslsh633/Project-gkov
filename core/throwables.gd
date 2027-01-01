## 투척물: 던질 자리, 날아가기, 폭발·연막·유인기. sim = RaidSim (throws, smokes, events를 바꾼다). 날아가고 튕기는 길은 flight.gd가 계산한다.
## 수치는 아이템의 throw 블록과 rules.json의 player.throw_*에 있다.
extends RefCounted

const Grid = preload("res://core/grid.gd")
const Lighting = preload("res://core/lighting.gd")
const Cover = preload("res://core/cover.gd")
const EnemyAI = preload("res://core/enemy_ai.gd")
const Gunplay = preload("res://core/gunplay.gd")
const Ally = preload("res://core/ally.gd")
const Interact = preload("res://core/interact.gd")
const Supplies = preload("res://core/supplies.gd")
const Heights = preload("res://core/heights.gd")
const MapGen = preload("res://core/map_gen.gd")
const Flight = preload("res://core/flight.gd")
const Props = preload("res://core/props.gd")

const SILL := 0.3  # 창 너머로 던지면 벽에서 적어도 이만큼 밖에 떨어진다 (m)


## 투척 버튼이 던질 물건: 배낭·주머니 앞쪽부터. 없으면 ""
static func next(sim) -> String:
	for s in sim.loadout.backpack + sim.loadout.pouch:
		if sim.db.items[s.id].has("throw"):
			return s.id
	return ""


## 투척물 id를 바라보는 쪽으로 throw_range 안의 거리(reach 0 가까이 ~ 1 멀리)에 던지면 갈 길: {pos: 터질 자리, y: 그 높이, radius, way: Flight.path}. 위층에서 창 너머면 아래로 떨어진다
static func spot(sim, id: String, reach := 1.0) -> Dictionary:
	var go: Vector2 = sim.player.facing * lerpf(sim.rules.player.throw_range[0], sim.rules.player.throw_range[1], reach)
	var shot := _over(sim, go) if sim.floor_of(sim.player.pos) > 0 else {}
	var way := _way(sim, id, sim.player.pos, shot if not shot.is_empty() else Flight.aim(sim.rules.player, go))
	return {"pos": way[-1].pos, "y": way[-1].y - Flight.R, "radius": float(sim.db.items[id]["throw"].radius), "way": way}


## 위층에서 창 너머로 던지는 속도 (Flight.aim). 옆 건물 안이면 그 건물의 같은 층·아래층(겨누는 층 먼저)에 바로 떨어지는 것, 아니면 땅으로. 창이 멀어 못 넘으면 더 멀리 던지고, 그래도 안 되면 {}
static func _over(sim, go: Vector2) -> Dictionary:
	var pr: Dictionary = sim.rules.player
	var from: Vector2 = sim.flat(sim.player.pos)
	var dir := go.normalized()
	var story: int = sim.floor_of(sim.player.pos)
	var home := Heights.house(sim, from)
	var deck := MapGen.on_deck(home, story)
	var out := Heights.through(Rect2(home.rect), from, dir).y
	if go.length() < out + SILL:
		return {}
	var stories := range(mini(story, Heights.house(sim, from + go).get("floors", 1) - 1), 0, -1)
	if sim.player.aim_story in stories:
		stories.push_front(sim.player.aim_story)
	for k in stories if sim.player.aim_story > 0 else []:
		for hump in Flight.HUMPS:
			var shot := Flight.aim(pr, go, (story - k) * Grid.STORY, hump)
			if Flight.clears(pr, shot, out, deck):
				var end: Dictionary = Flight.path(sim, sim.player.pos, shot, shot.sec - 0.01)[-1]
				if end.flat.distance_to(from + shot.v * shot.sec) < SILL and sim.floor_of(end.pos) == k and not end.roof:
					return shot
	for i in 12:
		for hump in Flight.HUMPS:
			var shot := Flight.aim(pr, go + dir * i * 0.5, story * Grid.STORY, hump)
			if shot.v.length() * shot.sec > out + SILL and Flight.clears(pr, shot, out, deck):
				return shot
	return {}


## 파편 수류탄은 시간이 되면 날아가는 중에도 터지고, 나머지는 멈춘 뒤에 터진다
static func _way(sim, id: String, from: Vector2, shot: Dictionary) -> Array:
	var d: Dictionary = sim.db.items[id]["throw"]
	return Flight.path(sim, from, shot, float(d.fuse_sec) if d.kind == "frag" else INF)


static func launch(sim, id: String, reach := 1.0) -> void:
	var s := spot(sim, id, reach)
	Supplies.remove_carried(sim, id, 1)
	sim.player.search = -1
	_send(sim, id, s.way, -1.0)


## from에서 던져 at에 멈출 물건이 실제로 갈 길 (Flight.path)
static func course(sim, id: String, from: Vector2, at: Vector2) -> Array:
	return _way(sim, id, from, Flight.aim(sim.rules.player, sim.toward(from, at), Heights.feet(sim, from) - Heights.feet(sim, at)))


## from에서 at으로 던진다. warned: 적이 던지기 전에 떨어질 자리를 보여 준 시간 (내가 던진 것은 -1)
static func toss(sim, id: String, from: Vector2, at: Vector2, warned := -1.0) -> void:
	_send(sim, id, course(sim, id, from, at), warned)


static func _send(sim, id: String, way: Array, warned: float) -> void:
	var d: Dictionary = sim.db.items[id]["throw"]
	sim.throws.append({"id": id, "pos": way[0].pos, "y": way[0].y, "way": way, "k": 0, "age": 0.0,
		"t": maxf(float(d.fuse_sec), way[-1].t), "beeps": int(d.get("sec", 0)), "warned": warned})
	sim.events.append({"type": "throw"})


## 던진 물건 g를 길을 따라 dt만큼 옮긴다. 지나간 창유리는 깨진다
static func _fly(sim, g: Dictionary, dt: float) -> void:
	g.age += dt
	while g.k < g.way.size() - 1 and g.way[g.k + 1].t <= g.age:
		var was: Dictionary = g.way[g.k]
		g.k += 1
		var go: Vector2 = g.way[g.k].flat - was.flat
		if go != Vector2.ZERO and sim.floor_of(g.pos) >= 0:
			Heights.break_glass(sim, was.flat, was.alt, go.normalized(), (g.way[g.k].alt - was.alt) / go.length(), go.length(), true)
	var a: Dictionary = g.way[g.k]
	var b: Dictionary = g.way[mini(g.k + 1, g.way.size() - 1)]
	var x := clampf((g.age - a.t) / maxf(b.t - a.t, 0.0001), 0.0, 1.0)
	g.pos = a.pos + (b.flat - a.flat) * x
	g.y = a.y + (b.alt - a.alt) * x


## 곧 터질 파편 수류탄들 {pos: 떨어질 자리, at: 지금 있는 자리, radius, k: 0 방금 ~ 1 터짐, foe: 적의 것}. 적이 던지려고 겨눈 자리도 든다
static func _blasts(sim) -> Array:
	var out := []
	for g in sim.throws:
		var d: Dictionary = sim.db.items[g.id]["throw"]
		if d.kind == "frag":
			var lead := maxf(0.0, g.warned)
			out.append({"pos": g.way[-1].pos, "y": g.way[-1].y - Flight.R, "radius": float(d.radius), "k": (lead + float(d.fuse_sec) - g.t) / (lead + float(d.fuse_sec)), "foe": g.warned >= 0.0, "at": g.pos})
	for e in sim.enemies:
		if e.act == "lob" and e.hp > 0.0:
			var d: Dictionary = sim.db.items[sim.db.enemies[e.id].grenade]["throw"]
			var lead := float(sim.rules.enemy_ai.frag_warn_sec) * float(sim.diff.enemy_reaction)
			out.append({"pos": e.spot[0], "y": 0.0, "radius": float(d.radius), "k": (lead - e.act_t) / (lead + float(d.fuse_sec)), "foe": true, "at": e.pos})
	return out


static func update(sim, dt: float) -> void:
	for s in sim.smokes:
		s.left -= dt
	sim.smokes = sim.smokes.filter(func(s): return s.left > 0.0)
	var live := []
	for g in sim.throws:
		_fly(sim, g, dt)
		g.t -= dt
		if g.t > 0.0:
			live.append(g)
			continue
		var d: Dictionary = sim.db.items[g.id]["throw"]
		match d.kind:
			"frag":
				d = d.duplicate()
				if g.warned >= 0.0:  # 적이 던진 것
					d.damage *= float(sim.rules.enemy_ai.frag_damage_mult)
				else:
					d.damage *= float(sim.rules.me.blast)
				if g.way[g.k].roof:  # 지붕 위에서는 아무도 다치지 않는다
					sim.events.append({"type": "explosion", "at": g.pos, "y": g.y, "radius": float(d.radius)})
					EnemyAI.hear_shot(sim, g.pos, INF, g.pos)
				else:
					explode(sim, g.pos, d, g.warned >= 0.0)
			"smoke" when not g.way[g.k].roof:
				sim.smokes.append({"pos": g.pos, "r": float(d.radius), "left": float(d.sec)})
			"lure":  # 1초마다 총소리만큼 큰 소리를 낸다
				EnemyAI.hear(sim, g.pos)
				sim.events.append({"type": "beep", "at": g.pos})
				g.beeps -= 1
				g.t = 1.0
				if g.beeps > 0:
					live.append(g)
	sim.throws = live
	sim.blasts = _blasts(sim)


## from에서 at의 폭발을 피해 steps걸음 안에 갈 수 있는 가장 가까운 칸(범위 밖이나 벽 뒤)까지의 길. 없으면 [] (닫힌 문은 지나지 않는다)
static func way_out(sim, from: Vector2, at: Vector2, radius: float, steps: int) -> Array:
	var seen: Array[Vector2i] = [Grid.cell_of(from)]
	var back := [-1]  # seen[i]에 오기 전의 칸
	var first := 0
	for s in steps:
		var till := seen.size()
		for i in range(first, till):
			for dir in Cover.SIDES:
				var c := Grid.walk(sim.layout.walls, sim.layout.size, sim.rows, seen[i], dir)
				if c in seen:
					continue
				seen.append(c)
				back.append(i)
				var p: Vector2 = sim.center(c)
				if p.distance_to(at) > radius + 0.5 or not Cover.open(sim, at, p):
					var way := []
					var k := seen.size() - 1
					while k > 0:
						way.push_front(sim.center(seen[k]))
						k = back[k]
					return way
		first = till
	return []


## 폭발: 가까울수록 아프고 벽과 엄폐물 뒤는 안전하다. 던진 나도 다친다. 동료는 적의 것(foe)에만 다친다. 살아남은 적은 폭발한 자리로 달려온다
static func explode(sim, at: Vector2, d: Dictionary, foe := false) -> void:
	sim.events.append({"type": "explosion", "at": at, "radius": float(d.radius)})
	for i in sim.enemies.size():
		if sim.enemies[i].hp > 0.0:
			var w := _blast(sim, at, sim.enemies[i].pos, d)
			if not w.is_empty():
				Gunplay.hit_enemy(sim, i, w, at)
	var mine := _blast(sim, at, sim.player.pos, d)
	if not mine.is_empty():
		Gunplay.hit_player(sim, mine, at.direction_to(sim.player.pos))
	if foe and Ally.standing(sim):
		var hers := _blast(sim, at, sim.ally.pos, d)
		if not hers.is_empty():
			Gunplay.hit_ally(sim, hers)
	var near := Rect2i(Grid.cell_of(at), Vector2i.ONE).grow(ceili(float(d.radius)))
	for i in near.get_area():
		var c := near.position + Vector2i(i % near.size.x, i / near.size.x)
		for side in [Vector2i.LEFT, Vector2i.UP]:
			if Grid.side(sim.layout.walls, sim.layout.size, c, side) == Grid.WINDOW and (Vector2(c) + Vector2(0.5, 0.5) + Vector2(side) * 0.5).distance_to(at) <= float(d.radius):
				Interact.shatter(sim, c, side, false)
	Props.blast(sim, at, d)
	Lighting.blast(sim, at, float(d.radius))
	EnemyAI.hear_shot(sim, at, INF, at)


## 폭발이 그 자리에 주는 무기 수치 (가장자리의 피해는 rules.blast_edge_mult배). 안 닿으면 빈 사전
static func _blast(sim, at: Vector2, pos: Vector2, d: Dictionary) -> Dictionary:
	var ratio := at.distance_to(pos) / float(d.radius)
	if ratio > 1.0 or not Cover.open(sim, at, pos):
		return {}
	var w := d.duplicate()
	w.damage = float(d.damage) * lerpf(1.0, float(sim.rules.blast_edge_mult), ratio)
	return w
