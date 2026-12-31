## 던진 물건의 길: 포물선으로 날아가 벽·바닥·천장·엄폐물에 튕기고 멈출 때까지. sim = RaidSim (읽기만 한다).
## 길을 미리 다 계산한다: 던지기 전에 보여 주는 길과 실제로 날아가는 길이 늘 같다. 수치는 rules.json의 player.throw_*에 있다.
## shortcut: 날아가는 동안(1~2초) 여닫힌 문은 길을 바꾸지 않고, 계단의 단은 평평한 바닥처럼 튕긴다. 더 오래 구르는 물건이 생기면 tick마다 다시 계산한다
extends RefCounted

const Grid = preload("res://core/grid.gd")
const Heights = preload("res://core/heights.gd")
const MapGen = preload("res://core/map_gen.gd")
const Drone = preload("res://core/drone.gd")

const HAND := 1.12      # 바닥에서 던지는 손까지 (m)
const R := 0.12         # 물건의 반지름: 바닥에 놓이면 가운데가 이 높이에 있다
const HUMPS := [1.3, 1.0, 1.6, 0.7, 1.9, 2.2, 2.5, 2.8]  # 포물선이 불룩한 높이(m). 창 너머로 던질 때는 앞의 것부터 창과 천장 사이를 지나는 것을 쓴다
const CEILING := 0.02   # 천장에 닿았다고 치는 틈 (m)
const COVER_TOP := 1.0  # 낮은 엄폐물의 윗면
const CLIP := 0.5       # 이보다 높이 날면 엄폐물을 타고 넘고, 낮으면 부딪힌다 (m)
const STEP := 0.04      # 길을 나누는 시간 (초)
const STOP := 0.6       # 이보다 느리게 튀어 오르면 멈춘다 (m/s)
const MAX_STEPS := 150


## 첫 포물선이 떨어지기까지 (초). 거리와 상관없이 같다
static func air(pr: Dictionary, hump: float = HUMPS[0]) -> float:
	return sqrt(8.0 * hump / float(pr.throw_gravity))


## 막히는 것이 없으면 평면으로 go만큼 가서 멈추는 속도 {v: 평면, up: 위로, sec: 처음 떨어지기까지}. 튕겨 나아가는 만큼 덜 던진다. drop: 떨어질 바닥이 얼마나 낮은지
static func aim(pr: Dictionary, go: Vector2, drop := 0.0, hump: float = HUMPS[0]) -> Dictionary:
	var g := float(pr.throw_gravity)
	var sec := air(pr, hump)
	drop += HAND - R
	var up := (g * sec / 2.0 + drop / sec) * float(pr.throw_bounce)
	var slow := float(pr.throw_slide)
	var total := sec  # 처음 빠르기로 쳐서 나아가는 시간
	while up >= STOP:
		total += slow * 2.0 * up / g
		up *= float(pr.throw_bounce)
		slow *= float(pr.throw_slide)
	return {"v": go / total, "up": g * sec / 2.0 - drop / sec, "sec": sec}


## shot = aim()으로 던지면 천장에 닿지 않고, out만큼 떨어진 벽의 창턱과 창 윗선 사이를 지나는지. deck: 옥상이라 난간만 넘으면 된다
static func clears(pr: Dictionary, shot: Dictionary, out: float, deck := false) -> bool:
	var g := float(pr.throw_gravity)
	var t: float = out / shot.v.length()
	var high: float = HAND + shot.up * t - g * t * t / 2.0
	return high > Grid.SILL_HEIGHT and deck or high > Grid.SILL_HEIGHT and high < Heights.TOP and (shot.up / g > t or HAND + shot.up * shot.up / g / 2.0 < Grid.STORY - CEILING)


## from(지도 좌표)에서 shot = aim()의 속도로 던진 물건의 길. sec초까지 또는 멈출 때까지.
## [{t: 초, flat: 평면 자리, alt: 땅에서 잰 높이, pos: 지도 좌표, y: 그 층의 바닥에서 잰 높이(그리기용. 지붕 위면 그려진 지붕의 윗면에 맞춘다), roof: 지붕 위인지}]
static func path(sim, from: Vector2, shot: Dictionary, sec: float) -> Array:
	Drone.open_sky(sim)
	var pr: Dictionary = sim.rules.player
	var g := float(pr.throw_gravity)
	var under: int = mini(sim.floor_of(from), 0)  # 지하 몇 층인지 (0 = 땅 위)
	var p: Vector2 = sim.flat(from)
	var alt := Heights.feet(sim, from) + HAND
	var v: Vector2 = shot.v
	var up: float = shot.up
	var t := 0.0
	var room := _room(sim, under, p, alt)
	var out := [_point(sim, under, room, p, alt, t)]
	for i in MAX_STEPS:
		if t >= sec or (up == 0.0 and v == Vector2.ZERO):
			break
		alt = maxf(alt, room.low)
		var h := minf(STEP, sec - t)
		var hit := ""
		var fall := (up + sqrt(up * up + 2.0 * g * (alt - room.low))) / g
		if fall <= h:
			h = fall
			hit = "floor"
		elif up > 0.0 and alt + up * h - g * h * h / 2.0 > room.high:
			h = maxf(0.0, (up - sqrt(maxf(0.0, up * up - 2.0 * g * (room.high - alt)))) / g)
			hit = "ceiling"
		var far := v.length() * h
		var mid := alt + up * h / 2.0 - g * h * h / 8.0
		if far > 0.0:
			var go := _wall(sim, under, room, p, mid, v.normalized(), far)
			if go < far - 0.0005:
				h *= go / far
				hit = "wall"
		p += v * h
		alt += up * h - g * h * h / 2.0
		up -= g * h
		t += h
		match hit:
			"floor":
				alt = room.low
				up = -up * float(pr.throw_bounce)
				v *= float(pr.throw_slide)
				if up < STOP:
					up = 0.0
					v = Vector2.ZERO
			"ceiling":
				up *= -float(pr.throw_rebound)
			"wall":
				v = _bounce(sim, under, room, p, mid, v, float(pr.throw_rebound))
		room = _room(sim, under, p, alt)
		out.append(_point(sim, under, room, p, alt, t))
	return out


## 벽에 닿은 자리 p에서 되튄 속도: 막힌 축은 뒤집고 줄인다 (모서리면 두 축 모두)
static func _bounce(sim, under: int, room: Dictionary, p: Vector2, alt: float, v: Vector2, rebound: float) -> Vector2:
	var shut := [Vector2.AXIS_X, Vector2.AXIS_Y].filter(func(k):
		var side := Vector2.ZERO
		side[k] = signf(v[k])
		return v[k] != 0.0 and _wall(sim, under, room, p, alt, side, 0.2) < 0.199)
	for k in ([Vector2.AXIS_X, Vector2.AXIS_Y] if shut.is_empty() else shut):
		v[k] *= -rebound
	return v


## p의 물건이 갇혀 있는 곳 {story, base: 바닥, low·high: 물건의 가운데가 오르내리는 높이, inside: 건물 안인지, roof: 지붕 위인지}
static func _room(sim, under: int, p: Vector2, alt: float) -> Dictionary:
	var w: Dictionary = {} if under else sim.wells.get(Grid.cell_of(p), {})
	if not w.is_empty() and alt < w.floors * Grid.STORY:  # 계단실: 바로 아래의 계단 판에 떨어진다
		var at := Heights.on_map(sim, p, alt)
		var tread := Heights.feet(sim, at)
		return {"story": sim.floor_of(at), "lift": 0.0, "base": tread, "low": tread + R, "high": minf(tread + Grid.STORY, w.floors * Grid.STORY) - CEILING, "inside": true, "roof": false}
	var b: Dictionary = {} if under else Heights.house(sim, p)
	var floors: int = 0 if b.is_empty() else MapGen.covered(b)
	var deck := MapGen.has_deck(b) and alt >= floors * Grid.STORY
	var inside := under < 0 or deck or (floors > 0 and alt < Heights.base(floors))
	var story := floors if deck else mini(int(alt / Grid.STORY), b.floors - 1) if inside and under == 0 else 0
	var base := story * Grid.STORY if inside else Heights.base(floors) if floors > 0 else 0.0
	var top := base + Grid.STORY if under < 0 or story + 1 < mini(floors, b.get("floors", 0)) else Heights.base(floors)
	var roof := floors > 0 and not inside
	var cover := not roof and Grid.at(sim.layout.walls, sim.layout.size, Grid.cell_of(_map(sim, under, p, story))) == Grid.COVER
	return {"story": story, "lift": floors * Grid.STORY + Drone.ROOF + MapGen.pitch(b, p) - base if roof else 0.0, "base": base, "low": base + R + (COVER_TOP if cover else 0.0), "high": top - CEILING if inside and not deck else INF, "inside": inside, "roof": roof}


## p에서 dir로 far까지 가다 벽·담·창턱·낮은 엄폐물에 부딪히는 거리 (없으면 far)
static func _wall(sim, under: int, room: Dictionary, p: Vector2, alt: float, dir: Vector2, far: float) -> float:
	var low := 0.0 if alt - room.base < CLIP else INF
	if under:
		return Grid.ray(sim.layout.walls, sim.layout.size, _map(sim, under, p, 0), dir, far, low)
	return Heights.ray(sim, p, minf(alt, Heights.TOP - 0.01) if room.inside and room.story == 0 else alt, dir, 0.0, far, low)


static func _map(sim, under: int, p: Vector2, story: int) -> Vector2:
	return p + Vector2(MapGen.origin(sim.layout.size, sim.rows, under if under < 0 else story))


static func _point(sim, under: int, room: Dictionary, p: Vector2, alt: float, t: float) -> Dictionary:
	return {"t": t, "flat": p, "alt": alt, "pos": _map(sim, under, p, room.story), "y": alt - (room.base if room.inside else 0.0) + room.lift, "roof": room.roof}
