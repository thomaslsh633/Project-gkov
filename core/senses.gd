## 내가 보고 듣는 것: 시야(시야각·거리·벽·연막·어둠), 풀숲에 숨기, 보이지 않는 적의 소리. sim = RaidSim.
## 적이 보고 듣는 것은 enemy_ai.gd의 sees·hear. 수치는 rules.json의 vision·noise와 conditions.json에 있다.
extends RefCounted

const Grid = preload("res://core/grid.gd")
const Lift = preload("res://core/lift.gd")
const Gunplay = preload("res://core/gunplay.gd")

const NOISE_GAP := 0.4   # 한 적의 소리는 이만큼(초)에 하나만 알린다. 더 큰 소리는 바로 (연사가 파형으로 뒤덮이지 않게)


## 가까운 원(near_radius) 안은 방향과 상관없이, 그 밖은 시야각·시야 거리 안만 보인다. 벽과 연막 뒤는 보이지 않는다.
static func can_see(sim, pos: Vector2) -> bool:
	var to: Vector2 = pos - sim.player.pos
	var d: float = to.length()
	if d > _vision_range(sim):
		return false
	if d > float(sim.rules.vision.near_radius) and absf(sim.player.facing.angle_to(to)) > _vision_half(sim):
		return false
	return Grid.line_of_sight(sim.layout.walls, sim.layout.size, sim.player.pos, pos) and not smoke_between(sim, sim.player.pos, pos)


## 시야 거리. 밤·안개에는 짧고, 어두울 때 손전등이 달린 총을 들면 다시 길어진다
static func _vision_range(sim) -> float:
	return float(sim.rules.vision.range) * maxf(float(sim.cond.get("vision", 1.0)), Gunplay.handling(sim, "light", 0.0) if lit(sim) else 0.0)


## 어두운 곳에서 손전등을 켜고 있는지 (든 총에 달려 있으면 늘 켜진다)
static func lit(sim) -> bool:
	return sim.cond.get("dark", false) and Gunplay.handling(sim, "light", 0.0) > 0.0


## 풀숲 안에 가만히 있는지
static func hidden(sim) -> bool:
	return not sim.player.moving and Grid.at(sim.layout.walls, sim.layout.size, Grid.cell_of(sim.player.pos)) == Grid.GRASS


## 적이 나를 알아보는 거리 배율: 밤·안개에는 짧고(손전등 불빛은 그대로 들킨다), 풀숲에 숨으면 더 짧다
static func hide_mult(sim) -> float:
	return (1.0 if lit(sim) else float(sim.cond.get("enemy_vision", 1.0))) * (float(sim.rules.vision.grass_mult) if hidden(sim) else 1.0)


## a와 b 사이를 연막이 가리는지
static func smoke_between(sim, a: Vector2, b: Vector2) -> bool:
	return not sim.smokes.is_empty() and a.distance_to(b) > float(sim.rules.vision.smoke_near) \
			and sim.smokes.any(func(s): return Geometry2D.get_closest_point_to_segment(s.pos, a, b).distance_to(s.pos) < s.r)


## 적이 낸 소리가 나에게 들렸으면 사건으로 알린다. 보이는 적은 뺀다. 벽과 층은 소리를 막지 않고(땅은 막는다), 비가 오면 서로 덜 들린다. 움직이는 엘리베이터 안에서는 밖의 소리가 안 들린다
static func noise(sim, e: Dictionary, kind: String) -> void:
	var reach := float(sim.rules.noise[kind]) * float(sim.cond.get("enemy_hearing", 1.0))
	var d: float = sim.flat(e.pos).distance_to(sim.flat(sim.player.pos))
	if d <= reach and not e.seen and not sim.apart(e.pos, sim.player.pos) and Lift.riding(sim) < 0 and (e.noise_t <= 0.0 or reach > e.noise_r):
		e.noise_t = NOISE_GAP
		e.noise_r = reach
		sim.events.append({"type": "noise", "at": e.pos, "kind": kind, "volume": 1.0 - d / reach, "up": signi(sim.floor_of(e.pos) - sim.floor_of(sim.player.pos))})


## 시야각의 절반(라디안). 얼굴을 덮는 헬멧은 시야각을 좁힌다
static func _vision_half(sim) -> float:
	var helmet = sim.loadout.equipment.get("helmet")
	var mult := 1.0 if helmet == null else float(sim.db.items[helmet.id].armor.get("vision_mult", 1.0))
	return deg_to_rad(float(sim.rules.vision.deg) * mult) / 2.0


## 보이는 영역의 경계: 플레이어에서 한 바퀴 광선을 쏴 벽이나 시야 끝에 닿는 점들(각도 순).
## 광선은 월드 기준 고정 각도로 쏜다. 바라보는 방향 기준으로 쏘면 돌 때마다 표본 위치가 바뀌어 벽 그림자가 떨린다.
## 시야각 경계 양쪽에 광선을 하나씩 더 쏴서 부채꼴 모서리를 또렷하게 한다.
static func vision_polygon(sim, rays := 360) -> PackedVector2Array:
	var walls: PackedByteArray = sim.layout.walls  # 매 프레임 수백 번 쓰니 한 번만 꺼낸다
	var size: Vector2i = sim.layout.size
	var at: Vector2 = sim.player.pos
	var near := float(sim.rules.vision.near_radius)
	var far := _vision_range(sim)
	var half := _vision_half(sim)
	var base: float = sim.player.facing.angle()
	var angles := []
	for i in rays:
		angles.append(-PI + TAU * i / rays)
	for edge in [-half, half]:
		angles.append_array([wrapf(base + edge - 0.001, -PI, PI), wrapf(base + edge + 0.001, -PI, PI)])
	angles.sort()
	var pts := PackedVector2Array()
	for a in angles:
		var d := Vector2.from_angle(a)
		var reach := far if absf(angle_difference(base, a)) <= half else near
		for s in sim.smokes:
			var t := 0.0 if at.distance_to(s.pos) < s.r else Grid.ray_circle(at, d, s.pos, s.r)
			if t >= 0.0:
				reach = minf(reach, maxf(t, float(sim.rules.vision.smoke_near)))
		pts.append(at + d * Grid.ray(walls, size, at, d, reach))
	return pts
