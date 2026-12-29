## 투척물: 던질 자리, 날아가기, 폭발·연막·유인기. sim = RaidSim (throws, smokes, events를 바꾼다).
## 수치는 아이템의 throw 블록과 rules.json의 player.throw_range·throw_speed에 있다.
extends RefCounted

const Grid = preload("res://core/grid.gd")
const EnemyAI = preload("res://core/enemy_ai.gd")
const Inventory = preload("res://core/inventory.gd")


## 투척 버튼이 던질 물건(배낭·주머니 앞쪽부터)과 떨어질 자리: 바라보는 쪽으로 정해진 거리, 벽 앞에서 멈춘다.
## 없으면 빈 사전. {id, pos, dist, radius}
static func spot(sim) -> Dictionary:
	var id := _next(sim)
	if id == "":
		return {}
	var far := float(sim.rules.player.throw_range)
	var d := Grid.ray(sim.layout.walls, sim.layout.size, sim.player.pos, sim.player.facing, far)
	d = far if d >= far else maxf(0.0, d - 0.3)
	return {"id": id, "pos": sim.player.pos + sim.player.facing * d, "dist": d, "radius": float(sim.db.items[id]["throw"].radius)}


## 투척 버튼 글자: 던질 물건과 개수. 없으면 "" (버튼을 숨긴다)
static func label(sim) -> String:
	var id := _next(sim)
	return "" if id == "" else "%s %d" % [sim.db.items[id].short, Inventory.count(sim.loadout.backpack + sim.loadout.pouch, id)]


static func launch(sim) -> void:
	var s := spot(sim)
	if s.is_empty():
		return
	sim._remove_carried(s.id, 1)
	sim.player.search = -1
	var d: Dictionary = sim.db.items[s.id]["throw"]
	sim.throws.append({"id": s.id, "pos": sim.player.pos, "dir": sim.player.facing, "left": s.dist, "dist": s.dist,
		"t": float(d.fuse_sec), "beeps": int(d.get("sec", 0))})
	sim.events.append({"type": "throw"})


static func update(sim, dt: float) -> void:
	for s in sim.smokes:
		s.left -= dt
	sim.smokes = sim.smokes.filter(func(s): return s.left > 0.0)
	var live := []
	for g in sim.throws:
		var step := minf(float(sim.rules.player.throw_speed) * dt, g.left)
		sim.break_glass(g.pos, g.pos + g.dir * step, true)
		g.pos += g.dir * step
		g.left -= step
		g.t -= dt
		if g.t > 0.0:
			live.append(g)
			continue
		var d: Dictionary = sim.db.items[g.id]["throw"]
		match d.kind:
			"frag":
				explode(sim, g.pos, d)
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


## 폭발: 가까울수록 아프고 벽과 엄폐물 뒤는 안전하다. 던진 나도 다친다. 살아남은 적은 폭발한 자리를 살핀다
static func explode(sim, at: Vector2, d: Dictionary) -> void:
	sim.events.append({"type": "explosion", "at": at, "radius": float(d.radius)})
	for i in sim.enemies.size():
		if sim.enemies[i].hp > 0.0:
			var w := _blast(sim, at, sim.enemies[i].pos, d)
			if not w.is_empty():
				sim._hit_enemy(i, w)
	var mine := _blast(sim, at, sim.player.pos, d)
	if not mine.is_empty():
		sim._hit_player(mine, at.direction_to(sim.player.pos))
	var near := Rect2i(Grid.cell_of(at), Vector2i.ONE).grow(ceili(float(d.radius)))
	for i in near.get_area():
		var c := near.position + Vector2i(i % near.size.x, i / near.size.x)
		for side in [Vector2i.LEFT, Vector2i.UP]:
			if Grid.side(sim.layout.walls, sim.layout.size, c, side) == Grid.WINDOW and (Vector2(c) + Vector2(0.5, 0.5) + Vector2(side) * 0.5).distance_to(at) <= float(d.radius):
				sim.shatter(c, side, false)
	EnemyAI.hear(sim, at)


## 폭발이 그 자리에 주는 무기 수치 (피해는 가장자리에서 30%). 안 닿으면 빈 사전
static func _blast(sim, at: Vector2, pos: Vector2, d: Dictionary) -> Dictionary:
	var ratio := at.distance_to(pos) / float(d.radius)
	if ratio > 1.0 or not Grid.line_of_sight(sim.layout.walls, sim.layout.size, at, pos, 0.0):
		return {}
	var w := d.duplicate()
	w.damage = float(d.damage) * lerpf(1.0, 0.3, ratio)
	return w


## 던질 물건의 id. 없으면 ""
static func _next(sim) -> String:
	if sim._ammo_count(sim.player.throw_id) > 0:  # 퀵슬롯에서 고른 것부터
		return sim.player.throw_id
	for s in sim.loadout.backpack + sim.loadout.pouch:
		if sim.db.items[s.id].has("throw"):
			return s.id
	return ""
