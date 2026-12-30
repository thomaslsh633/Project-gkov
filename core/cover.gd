## 적이 숨을 자리 고르기. 문이 여닫혀 미리 만든 표가 틀어지므로 필요할 때 둘레만 찾는다. 적이 아는 내 자리(e.last_known)만 쓴다. sim = RaidSim.
extends RefCounted

const Grid = preload("res://core/grid.gd")

const SIDES := [Vector2i.UP, Vector2i.DOWN, Vector2i.LEFT, Vector2i.RIGHT]
const TOWARD := 2.5    # 지금보다 이만큼(m) 넘게 나에게 다가가야 닿는 자리는 뺀다: 숨으려고 총구 앞으로 뛰어들지 않게
const FIGHT := 0.35    # 싸우기 좋은 거리: 무기 사거리의 이 비율
const FAR_COST := 0.4  # 좋은 거리에서 1m 벗어난 것은 이만큼 더 걷는 것과 같다


## a에서 쏜 총알이 b에 닿는지 (쏘는 사람 바로 앞의 낮은 엄폐물은 넘긴다)
static func hits(sim, a: Vector2, b: Vector2) -> bool:
	return Grid.line_of_sight(sim.layout.walls, sim.layout.size, a, b, Grid.OVER_COVER)


## a에서 난 폭발이 b에 닿는지 (낮은 엄폐물도 막는다)
static func open(sim, a: Vector2, b: Vector2) -> bool:
	return Grid.line_of_sight(sim.layout.walls, sim.layout.size, a, b, 0.0)


## 서로 맞힐 수 있는지. 적은 이런 자리에서만 쏜다: 나만 못 맞히는 자리에서 쏘면 불공평하다
static func duel(sim, a: Vector2, b: Vector2) -> bool:
	return hits(sim, a, b) and hits(sim, b, a)


## 걸어서 cover_steps 안에서 [숨는 자리, 한 걸음 나와 쏘는 자리]. 없으면 []
static func find(sim, e: Dictionary, w: Dictionary) -> Array:
	var ai: Dictionary = sim.rules.enemy_ai
	var threat: Vector2 = e.last_known
	var taken: Array = sim.enemies.filter(func(o): return o.act != "" and o.hp > 0.0 and not is_same(o, e)).map(func(o): return Grid.cell_of(o.spot[0]))
	var start := Grid.cell_of(e.pos)
	var steps := {start: 0}
	var queue: Array[Vector2i] = [start]
	var best := []
	var best_cost := INF
	var i := 0
	while i < queue.size():
		var c := queue[i]
		i += 1
		if steps[c] >= best_cost:  # 가까운 칸부터 보므로 더 좋은 자리는 없다
			break
		var at: Vector2 = sim.center(c)
		var cost: float = steps[c] + absf(at.distance_to(threat) - float(w.range) * FIGHT) * FAR_COST
		if cost < best_cost and at.distance_to(threat) > float(ai.cover_near) and not c in taken and not hits(sim, threat, at):
			for dir in SIDES:
				var out := Grid.walk(sim.layout.walls, sim.layout.size, sim.rows, c, dir)
				if out != c and duel(sim, sim.center(out), threat):
					best = [at, sim.center(out)]
					best_cost = cost
					break
		if steps[c] < int(ai.cover_steps):
			for dir in SIDES:
				var n := Grid.walk(sim.layout.walls, sim.layout.size, sim.rows, c, dir, true)
				if not steps.has(n) and sim.floor_of(sim.center(n)) == sim.floor_of(e.pos) and sim.center(n).distance_to(threat) > e.pos.distance_to(threat) - TOWARD:
					steps[n] = steps[c] + 1
					queue.append(n)
	return best
