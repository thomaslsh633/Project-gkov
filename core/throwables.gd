## 투척물: 던질 자리, 날아가기, 폭발·연막·유인기. sim = RaidSim (throws, smokes, events를 바꾼다).
## 수치는 아이템의 throw 블록과 rules.json의 player.throw_range·throw_speed에 있다.
extends RefCounted

const Grid = preload("res://core/grid.gd")
const Cover = preload("res://core/cover.gd")
const EnemyAI = preload("res://core/enemy_ai.gd")
const Gunplay = preload("res://core/gunplay.gd")
const Ally = preload("res://core/ally.gd")
const Interact = preload("res://core/interact.gd")
const Supplies = preload("res://core/supplies.gd")

const EDGES := [Vector2.ZERO, Vector2(0.3, 0.3), Vector2(-0.3, 0.3), Vector2(0.3, -0.3), Vector2(-0.3, -0.3)]  # 칸 안 어디에 서도 벽 뒤인지 볼 때


## 투척 버튼이 던질 물건: 배낭·주머니 앞쪽부터. 없으면 ""
static func next(sim) -> String:
	for s in sim.loadout.backpack + sim.loadout.pouch:
		if sim.db.items[s.id].has("throw"):
			return s.id
	return ""


## 투척물 id가 떨어질 자리: 바라보는 쪽으로 throw_range 안의 거리(reach 0 가까이 ~ 1 멀리), 벽 앞에서 멈춘다. {pos, dist, radius}
static func spot(sim, id: String, reach := 1.0) -> Dictionary:
	var far := lerpf(sim.rules.player.throw_range[0], sim.rules.player.throw_range[1], reach)
	var d := Grid.ray(sim.layout.walls, sim.layout.size, sim.player.pos, sim.player.facing, far)
	d = far if d >= far else maxf(0.0, d - 0.3)
	return {"pos": sim.player.pos + sim.player.facing * d, "dist": d, "radius": float(sim.db.items[id]["throw"].radius)}


static func launch(sim, id: String, reach := 1.0) -> void:
	var s := spot(sim, id, reach)
	Supplies.remove_carried(sim, id, 1)
	sim.player.search = -1
	toss(sim, id, sim.player.pos, s.pos)


## from에서 at으로 던진다. warned: 적이 던지기 전에 떨어질 자리를 보여 준 시간 (내가 던진 것은 -1)
static func toss(sim, id: String, from: Vector2, at: Vector2, warned := -1.0) -> void:
	var d: Dictionary = sim.db.items[id]["throw"]
	var far := from.distance_to(at)
	sim.throws.append({"id": id, "pos": from, "dir": from.direction_to(at), "left": far, "dist": far,
		"t": float(d.fuse_sec), "beeps": int(d.get("sec", 0)), "warned": warned})
	sim.events.append({"type": "throw"})


## 곧 터질 파편 수류탄들 {pos: 떨어질 자리, at: 지금 있는 자리, radius, k: 0 방금 ~ 1 터짐, foe: 적의 것}. 적이 던지려고 겨눈 자리도 든다
static func _blasts(sim) -> Array:
	var out := []
	for g in sim.throws:
		var d: Dictionary = sim.db.items[g.id]["throw"]
		if d.kind == "frag":
			var lead := maxf(0.0, g.warned)
			out.append({"pos": g.pos + g.dir * g.left, "radius": float(d.radius), "k": (lead + float(d.fuse_sec) - g.t) / (lead + float(d.fuse_sec)), "foe": g.warned >= 0.0, "at": g.pos})
	for e in sim.enemies:
		if e.act == "lob" and e.hp > 0.0:
			var d: Dictionary = sim.db.items[sim.db.enemies[e.id].grenade]["throw"]
			var lead := float(sim.rules.enemy_ai.frag_warn_sec) * float(sim.diff.enemy_reaction)
			out.append({"pos": e.spot[0], "radius": float(d.radius), "k": (lead - e.act_t) / (lead + float(d.fuse_sec)), "foe": true, "at": e.pos})
	return out


static func update(sim, dt: float) -> void:
	for s in sim.smokes:
		s.left -= dt
	sim.smokes = sim.smokes.filter(func(s): return s.left > 0.0)
	var live := []
	for g in sim.throws:
		var step := minf(float(sim.rules.player.throw_speed) * dt, g.left)
		Interact.break_glass(sim, g.pos, g.pos + g.dir * step, true)
		g.pos += g.dir * step
		g.left -= step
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
				explode(sim, g.pos, d, g.warned >= 0.0)
			"smoke":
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
				if p.distance_to(at) > radius + 0.5 or EDGES.all(func(o): return not Cover.open(sim, at, p + o)):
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
	EnemyAI.hear_shot(sim, at, INF, at)


## 폭발이 그 자리에 주는 무기 수치 (가장자리의 피해는 rules.blast_edge_mult배). 안 닿으면 빈 사전
static func _blast(sim, at: Vector2, pos: Vector2, d: Dictionary) -> Dictionary:
	var ratio := at.distance_to(pos) / float(d.radius)
	if ratio > 1.0 or not Grid.line_of_sight(sim.layout.walls, sim.layout.size, at, pos, 0.0):
		return {}
	var w := d.duplicate()
	w.damage = float(d.damage) * lerpf(1.0, float(sim.rules.blast_edge_mult), ratio)
	return w
