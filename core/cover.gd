## 적이 숨을 자리 고르기. 문이 여닫혀 미리 만든 표가 틀어지므로 필요할 때 둘레만 찾는다. 적이 아는 내 자리(e.last_known)만 쓴다. sim = RaidSim.
extends RefCounted

const Grid = preload("res://core/grid.gd")
const Heights = preload("res://core/heights.gd")

const SIDES := [Vector2i.UP, Vector2i.DOWN, Vector2i.LEFT, Vector2i.RIGHT]
const TOWARD := 2.5    # 지금보다 이만큼(m) 넘게 나에게 다가가야 닿는 자리는 뺀다: 숨으려고 총구 앞으로 뛰어들지 않게
const FIGHT := 0.35    # 싸우기 좋은 거리: 무기 사거리의 이 비율
const EDGES := [Vector2.ZERO, Vector2(0.3, 0.3), Vector2(-0.3, 0.3), Vector2(0.3, -0.3), Vector2(-0.3, -0.3)]  # 몸의 가운데와 네 귀퉁이
const FAR_COST := 0.4  # 좋은 거리에서 1m 벗어난 것은 이만큼 더 걷는 것과 같다


## a에서 쏜 총알이 막히지 않고 b에 닿는지: 낮은 엄폐물은 총알을 얼마쯤만 막지만(rules.cover_block) 여기서는 막는 것으로 친다. 쏘는 사람 바로 앞의 것은 넘긴다
static func hits(sim, a: Vector2, b: Vector2) -> bool:
	return Heights.clear(sim, a, b, Grid.OVER_COVER)


## a에서 난 폭발이 b에 선 몸에 닿는지 (낮은 엄폐물도 막는다). 몸의 한쪽이라도 드러나면 닿는다: 가운데만 보면 모서리 옆의 폭발이 트인 곳에 선 몸을 비껴간다
static func open(sim, a: Vector2, b: Vector2) -> bool:
	return EDGES.any(func(o): return Grid.line_of_sight(sim.layout.walls, sim.layout.size, a, b + o, 0.0))


## 서로 막힘없이 맞힐 수 있는지. 옆으로 도는 적은 내 엄폐물이 소용없는 이런 자리를 찾는다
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
		var far: float = sim.toward(at, threat).length()
		var cost: float = steps[c] + absf(far - float(w.range) * FIGHT) * FAR_COST
		if cost < best_cost and far > float(ai.cover_near) and not c in taken and not hits(sim, threat, at):
			for dir in SIDES:
				var out := Grid.walk(sim.layout.walls, sim.layout.size, sim.rows, c, dir)
				if out != c and hits(sim, threat, sim.center(out)):  # 내가 낮은 엄폐물 뒤에 있어도 나와서 쏜다. 나도 막힘없이 맞힐 수 있는 자리만
					best = [at, sim.center(out)]
					best_cost = cost
					break
		if steps[c] < int(ai.cover_steps):
			for dir in SIDES:
				var n := Grid.walk(sim.layout.walls, sim.layout.size, sim.rows, c, dir, true)
				if not steps.has(n) and sim.floor_of(sim.center(n)) == sim.floor_of(e.pos) and sim.toward(sim.center(n), threat).length() > sim.toward(e.pos, threat).length() - TOWARD:
					steps[n] = steps[c] + 1
					queue.append(n)
	return best
