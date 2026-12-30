## 사격과 피해: 조준선, 탄퍼짐, 날아가는 총알, 근접 공격, 맞은 사람과 적의 체력·방어구·출혈. sim = RaidSim.
## 한 발의 피해 계산은 combat.gd, 무기 수치는 items.json. 누가 언제 쏠지는 raid_player.gd와 enemy_ai.gd가 정한다.
extends RefCounted

const Grid = preload("res://core/grid.gd")
const Combat = preload("res://core/combat.gd")
const Inventory = preload("res://core/inventory.gd")
const EnemyAI = preload("res://core/enemy_ai.gd")
const Senses = preload("res://core/senses.gd")
const Interact = preload("res://core/interact.gd")
const Drone = preload("res://core/drone.gd")
const MapGen = preload("res://core/map_gen.gd")

const FAN_STEP := 1.0  # 사격각의 테두리를 재는 간격 (도)
const GUN_HEIGHT := 1.2  # 바닥에서 총구까지
const BODY_HEIGHT := 1.9  # 발에서 머리 꼭대기까지: 높이가 있는 총알이 이 안을 지나야 맞는다


## 지금 쏘면 맞는 곳. 무기가 없으면 빈 사전.
## {pos: 탄이 닿는 곳, enemy: 맞는 적(-1 없음), aiming,
##  spread_deg: 지금 탄퍼짐, fan: 탄퍼짐 안을 왼쪽 끝부터 고르게 나눈 방향마다 닿는 곳(3n+1개), look: 카메라를 더 내미는 거리, laser}
static func aim(sim) -> Dictionary:
	if sim.defs.get(sim.player.slot) == null:
		return {}
	var gun := loaded(sim, sim.player.slot)
	var rng_m := reach(gun)
	var dir: Vector2 = sim.player.facing
	if melee(gun):  # 근접: 휘두르는 부채꼴 그대로
		var arc := float(gun.arc_deg)
		return {"pos": sim.player.pos + dir * rng_m, "enemy": auto_target(sim, rng_m, dir), "aiming": sim.player.aiming, "spread_deg": arc,
			"fan": _fan(sim, dir, arc, func(_d): return rng_m)}
	var t := trace(sim, sim.player.pos, dir, rng_m, -1, INF, GUN_HEIGHT, sim.player.slope)
	var spread := float(gun.spread_deg) * spread_mult(sim)
	var far: float = t.dist if t.hit >= 0 else rng_m  # 적에게 닿으면 거기서 끝난다
	var fan := _fan(sim, dir, spread, func(d): return Grid.ray(sim.layout.walls, sim.layout.size, sim.player.pos, d, far))
	return {"pos": sim.player.pos + dir * t.dist, "enemy": maxi(t.hit, -1),
		"aiming": sim.player.aiming, "look": handling(sim, "look_ahead", 0.0), "laser": gun.get("laser", false),
		"spread_deg": spread, "fan": fan}


## 부채꼴의 바깥 테두리. 벽 모서리·문틈·엄폐물을 따라 꺾이게 FAN_STEP마다 잰다 (양 끝만 재면 삼각형이 벽 너머를 덮는다)
static func _fan(sim, dir: Vector2, deg: float, reach_at: Callable) -> PackedVector2Array:
	var n := maxi(1, ceili(deg / FAN_STEP / 3.0)) * 3
	var out := PackedVector2Array()
	for i in n + 1:
		var d := dir.rotated(deg_to_rad(deg * (float(i) / n - 0.5)))
		out.append(sim.player.pos + d * reach_at.call(d))
	return out


## 자동 조준: 겨눈 방향 dir에서 적 쪽으로 부드럽게 당기고, 겨누는 층(aim_story)의 높이로 총을 기울인다. 적이 사라지면 같은 빠르기로 풀린다
## 직접 고른 층(story_pick)은 겨누는 동안 그대로고, 스틱과 사격 버튼을 모두 놓으면 자동(-1)으로 돌아간다
static func assist(sim, dt: float, on: bool) -> void:
	var p: Dictionary = sim.player
	if not on:
		p.story_pick = -1
	if not on and not p.moving:  # 겨누기를 그만두면 보던 쪽을 그대로 본다
		p.assist = 0.0
		p.slope = 0.0
		p.aim_story = 0
		return
	var dir: Vector2 = p.facing if p.aiming or p.moving else p.facing.rotated(-p.assist)  # 이번 tick에 스틱이 정한 방향. 스틱을 안 만졌으면 당기기 전의 방향
	var far := reach(loaded(sim, p.slot))
	var target := auto_target(sim, far, dir) if on else -1
	var goal := 0.0
	p.aim_story = maxi(p.story_pick, 0)
	if target >= 0:
		var to: Vector2 = sim.enemies[target].pos - p.pos
		goal = dir.angle_to(to)
		far = to.length()
		p.aim_story = sim.enemies[target].perch
	var k := 1.0 - exp(-dt * float(sim.ctl.assist_rate))
	p.assist = lerpf(p.assist, goal, k)
	p.slope = lerpf(p.slope, p.aim_story * Grid.STORY / maxf(far, 0.5), k)
	p.facing = dir.rotated(p.assist)


## 겨눈 방향 dir에서 자동 조준 폭(기본 rules.controls.assist_deg, 자동 사격통제 장치를 달면 그 값) 안에 보이는 가장 가까운 적.
## 층을 직접 골랐으면 그 층의 적만. 한 층 높이에 닿지 않는 무기(칼)는 높은 곳을 겨누지 않는다
static func auto_target(sim, max_range: float, dir: Vector2) -> int:
	var best := -1
	var half := deg_to_rad(maxf(float(sim.ctl.assist_deg), handling(sim, "assist_deg", 0.0)))
	var best_d := max_range
	for i in sim.enemies.size():
		var e: Dictionary = sim.enemies[i]
		if e.hp <= 0.0 or (e.perch != sim.player.story_pick if sim.player.story_pick >= 0 else e.perch > 0 and max_range < Grid.STORY):
			continue
		var d: float = e.pos.distance_to(sim.player.pos)
		if d < best_d and absf(dir.angle_to(_on_screen(sim, e) - sim.player.pos)) <= half \
				and Grid.line_of_sight(sim.layout.walls, sim.layout.size, sim.player.pos, e.pos) and not Senses.smoke_between(sim, sim.player.pos, e.pos):
			best = i
			best_d = d
	return best


## 적이 화면에서 있는 것처럼 보이는 자리. 높은 곳의 적은 카메라(sim.lens)에서 먼 쪽으로 밀려 보이고, 스틱은 화면을 보고 미니 방향은 이것으로 잰다
static func _on_screen(sim, e: Dictionary) -> Vector2:
	var up: float = e.perch * Grid.STORY
	var over: float = sim.lens.y - GUN_HEIGHT
	if up == 0.0 or over <= up:
		return e.pos
	var eye := Vector2(sim.lens.x, sim.lens.z)
	return eye + (e.pos - eye) * over / (over - up)


## 탄퍼짐 배율: 움직이면 넓고, 멈춰서 겨누고 있으면 점점 좁아지며, 쏜 직후에는 잠깐 더 벌어진다
static func spread_mult(sim) -> float:
	var move_mult := float(sim.ctl.move_spread_mult) * handling(sim, "move_spread_mult", 1.0)
	var base := lerpf(move_mult if sim.player.moving else 1.0, float(sim.ctl.still_spread_mult), sim.player.focus)
	return base * (1.0 + sim.player.kick * float(sim.ctl.kick_spread) * handling(sim, "kick_mult", 1.0)) * _wear_mult(sim)


## 지금 든 총에 달린 부착물의 조작감 값 (Combat.HANDLING_*)
static func handling(sim, key: String, default: float) -> float:
	var w = sim.defs.get(sim.player.slot)
	return float(w.weapon.get(key, default)) if w else default


## 지금 든 총이 닳은 만큼 퍼짐 배율
static func _wear_mult(sim) -> float:
	var st = sim.loadout.equipment.get(sim.player.slot) if sim.player.slot != "" else null
	if st == null or not st.has("dur"):
		return 1.0
	return Combat.wear_spread(float(st.dur), Inventory.max_durability(sim.db.items[st.id]), sim.rules)


## 지금 쏘면 나갈 무기 수치: 부착물 + 장전한 탄
static func loaded(sim, slot: String) -> Dictionary:
	var ws: Dictionary = sim.defs[slot].weapon
	return ws if sim.player.ammo[slot] == "" else Combat.with_ammo(ws, sim.db.items[sim.player.ammo[slot]].ammo)


static func melee(ws: Dictionary) -> bool:
	return ws.get("class") == "melee"


## 무기가 닿는 거리. 근접은 적의 몸 반지름만큼 더 닿는다
static func reach(ws: Dictionary) -> float:
	return float(ws.range) + (EnemyAI.RADIUS if melee(ws) else 0.0)


## 총알을 하나 날린다. spread: 탄퍼짐 배율, shooter: -1 = 플레이어, 그 외 = 적 인덱스
## slope: 1m 나아갈 때 오르는 높이. shortcut: 빠르기와 사거리는 수평 거리로 잰다(8m 앞 2층이면 4% 차이), 위층 사격을 지도에 넣을 때 빗변으로 바꾼다
## 저마다 cover_block의 확률로 낮게 날아 낮은 엄폐물에 막히고, 나머지는 넘어간다 (나와 적에게 똑같이)
static func shoot(sim, from: Vector2, facing: Vector2, w: Dictionary, spread: float, shooter: int, speed_mult := 1.0, slope := 0.0) -> void:
	var dir := facing
	for i in int(w.get("pellets", 1)):  # 산탄총은 한 번에 여러 알
		dir = facing.rotated(deg_to_rad(float(w.spread_deg) * spread) * sim.rng.randf_range(-0.5, 0.5))
		sim.bullets.append({"pos": from, "dir": dir, "speed": float(w.bullet_speed) * speed_mult, "left": float(w.range), "w": w, "by": shooter, "alt": GUN_HEIGHT, "slope": slope,
			"cover_from": Grid.OVER_COVER if sim.rng.randf() < float(sim.rules.cover_block) else INF})
	sim.events.append({"type": "shot", "from": from, "dir": dir if int(w.get("pellets", 1)) == 1 else facing, "by": shooter})


## 적이 드론을 쏜다. 높이가 있는 총알(sim.flak)이라 따로 날고 드론만 맞힌다. 벽은 드론이 있는 높이의 지도(map)로 따진다
static func shoot_drone(sim, shooter: int, w: Dictionary, spread: float, speed_mult: float) -> void:
	var e: Dictionary = sim.enemies[shooter]
	var at: Vector2 = sim.flat(e.pos)
	var from := Vector3(at.x, MapGen.height(sim.layout, sim.floor_of(e.pos), at) + GUN_HEIGHT, at.y)
	var dir := from.direction_to(Vector3(sim.drone.pos.x, sim.drone.alt, sim.drone.pos.y))
	var up := Vector3(-e.facing.y, 0, e.facing.x).cross(dir).normalized()  # 탄퍼짐은 겨눈 선의 양옆으로
	for i in int(w.get("pellets", 1)):
		var a: float = deg_to_rad(float(w.spread_deg) * spread) * sim.rng.randf_range(-0.5, 0.5)
		sim.flak.append({"pos": from, "dir": dir.rotated(up, a) if up != Vector3.ZERO else dir, "speed": float(w.bullet_speed) * speed_mult, "left": float(w.range), "w": w, "map": Drone.band(sim)})
	sim.events.append({"type": "shot", "from": e.pos, "dir": e.facing, "by": shooter})


## 드론을 향한 총알을 이번 tick만큼 움직인다. 지나간 창의 유리는 깨진다
static func update_flak(sim, dt: float) -> void:
	var flying := []
	for b in sim.flak:
		var go: Vector3 = b.dir * minf(b.speed * dt, b.left)
		var at := Vector2(b.pos.x, b.pos.z)
		var flat := Vector2(go.x, go.z)
		var free := 1.0
		if flat.length() > 0.001:
			free = Grid.ray(sim.sky[b.map].walls, Vector2i(sim.layout.size.x, sim.rows), at, flat.normalized(), flat.length()) / flat.length()
		var row := Vector2(0, b.map * sim.rows)
		if b.map < sim.sky.size() - 1:  # 맨 위 지도는 트인 하늘이라 창이 없다
			Interact.break_glass(sim, at + row, at + row + flat * free, false)
		if sim.drone.get("state") in ["fly", "home"]:
			var d := Vector3(sim.drone.pos.x, sim.drone.alt, sim.drone.pos.y)
			if Geometry3D.get_closest_point_to_segment(d, b.pos, b.pos + go * free).distance_to(d) <= Drone.HIT_R:
				Drone.hurt(sim, Combat.hit(b.w, null, null, sim.rules, float(b.w.range) - b.left, false, float(sim.diff.enemy_damage)).damage)
				continue
		b.pos += go
		b.left -= go.length()
		if free >= 1.0 and b.left > 0.01:
			flying.append(b)
	sim.flak = flying


## 총알을 이번 tick만큼 움직인다. 지나는 구간에서 처음 닿는 대상(또는 벽)에 맞고 사라진다.
static func update(sim, dt: float) -> void:
	var flying := []
	for b in sim.bullets:
		var step := minf(float(b.speed) * dt, float(b.left))
		var t := trace(sim, b.pos, b.dir, step, b.by, b.cover_from - (float(b.w.range) - float(b.left)), b.alt, b.slope)
		var flown: float = float(b.w.range) - float(b.left) + t.dist
		if t.hit == -1:
			hit_player(sim, b.w, b.dir, flown)
		elif t.hit >= 0:
			hit_enemy(sim, t.hit, b.w, b.pos - b.dir * (flown - t.dist), flown)
		var stop: Vector2 = b.pos + b.dir * t.dist
		var through := Interact.break_glass(sim, b.pos, stop + b.dir * 0.02, b.by == -1)
		if t.hit != -2 or t.dist < step - 0.001:
			# 위층 창밖은 보여 주지 않는다(결정): 허공이라 총알은 창에서 사라진다
			if t.hit != -2 or not through or sim.floor_of(b.pos) == 0:
				_impact(sim, b, stop, "wall" if t.hit == -2 else "body")
			continue
		b.pos += b.dir * step
		b.alt += b.slope * step
		b.left -= step
		if b.left > 0.01:
			flying.append(b)
		else:  # 사거리 끝: 바닥에 떨어진다
			_impact(sim, b, b.pos, "ground")
	sim.bullets = flying


## 총알이 멈춘 자리. by·speed·flown(날아온 거리)은 화면이 남은 궤적을 마저 그리는 데 쓴다
static func _impact(sim, b: Dictionary, at: Vector2, surface: String) -> void:
	if b.by == -1 and surface != "body":  # 소음기를 달아도 곁에 박히면 알아챈다
		EnemyAI.hear_shot(sim, at, float(sim.rules.enemy_ai.near_miss), at - b.dir * (float(b.w.range) - float(b.left) + b.pos.distance_to(at)))
	sim.events.append({"type": "impact", "at": at, "dir": b.dir, "surface": surface, "by": b.by, "speed": b.speed,
		"alt": b.alt + b.slope * b.pos.distance_to(at), "slope": b.slope,
		"flown": float(b.w.range) - float(b.left) + b.pos.distance_to(at)})


## 근접 공격: 바라보는 쪽 부채꼴(arc_deg) 안, 사거리 안의 보이는 적 모두에게 맞는다. 소리는 작다.
static func swing(sim, ws: Dictionary) -> void:
	sim.events.append({"type": "swing", "from": sim.player.pos, "dir": sim.player.facing, "arc": float(ws.arc_deg), "reach": reach(ws)})
	for i in sim.enemies.size():
		var to: Vector2 = sim.enemies[i].pos - sim.player.pos
		if sim.enemies[i].hp > 0.0 and sim.enemies[i].perch == 0 and to.length() <= reach(ws) \
				and absf(sim.player.facing.angle_to(to)) <= deg_to_rad(float(ws.arc_deg)) / 2.0 \
				and Grid.line_of_sight(sim.layout.walls, sim.layout.size, sim.player.pos, sim.enemies[i].pos):
			hit_enemy(sim, i, ws, sim.player.pos)
	Interact.break_glass(sim, sim.player.pos, sim.player.pos + sim.player.facing * (Grid.ray(sim.layout.walls, sim.layout.size, sim.player.pos, sim.player.facing, reach(ws)) + 0.02), true)
	EnemyAI.hear(sim, sim.player.pos, float(sim.rules.player.step_noise_range))


## 광선이 처음 닿는 곳까지의 거리와 맞은 대상. hit: -2 없음(벽·사거리 끝), -1 플레이어, 0+ 적
## cover_from: 여기서부터 낮은 엄폐물에 막힌다 (Grid.ray. 날아온 총알은 이미 날아온 거리를 뺀다)
## alt·slope: from에서의 높이와 1m마다 오르는 높이 (내 총알만 높이를 따진다)
static func trace(sim, from: Vector2, dir: Vector2, max_range: float, shooter: int, cover_from := INF, alt := GUN_HEIGHT, slope := 0.0) -> Dictionary:
	var end := Grid.ray(sim.layout.walls, sim.layout.size, from, dir, max_range, cover_from)
	var hit := -2
	if shooter == -1:
		for i in sim.enemies.size():
			if sim.enemies[i].hp <= 0.0:
				continue
			var t := Grid.ray_circle(from, dir, sim.enemies[i].pos, EnemyAI.RADIUS)
			var up: float = alt + slope * t - sim.enemies[i].perch * Grid.STORY  # 그 적의 발에서 잰 높이
			if t >= 0.0 and t < end and up >= 0.0 and up <= BODY_HEIGHT:
				end = t
				hit = i
	elif sim.player.roll_left <= 0.0:  # 구르는 중에는 맞지 않는다
		var t := Grid.ray_circle(from, dir, sim.player.pos, float(sim.rules.player.radius))
		if t >= 0.0 and t < end:
			end = t
			hit = -1
	return {"dist": end, "hit": hit}


## 머리에 맞았는지. 총알만 머리 판정이 있고 근접·폭발은 몸통이다
static func _head(sim, w: Dictionary) -> bool:
	return w.has("crit_mult") and sim.rng.randf() < float(sim.rules.headshot_chance)


static func hit_player(sim, w: Dictionary, dir: Vector2, flown := 0.0) -> void:
	var head := _head(sim, w)
	var slot := "helmet" if head else "armor"
	var armor_stack = sim.loadout.equipment.get(slot)
	var armor = sim.db.items[armor_stack.id].armor if armor_stack != null else null
	var r := Combat.hit(w, armor_stack, armor, sim.rules, flown, head, float(sim.diff.enemy_damage))
	if armor_stack != null:
		armor_stack.dur = r.armor_dur
	sim.player.hp -= r.damage
	sim.player.extract_t = 0.0
	sim.player.heal_left = 0.0  # 피격되면 치료가 끊긴다
	sim.events.append({"type": "player_hit", "damage": r.damage, "dir": dir})
	if not sim.player.bleeding and rolls_bleed(sim, w):
		sim.player.bleeding = true
		sim.events.append({"type": "bleed"})


## from: 어느 쪽에서 맞았는지 (쏜 곳이나 터진 곳)
static func hit_enemy(sim, index: int, w: Dictionary, from: Vector2, flown := 0.0) -> void:
	var e: Dictionary = sim.enemies[index]
	var def: Dictionary = sim.db.enemies[e.id]
	var head := _head(sim, w)
	var slot := "helmet" if head else "armor"
	var armor = sim.db.items[def[slot]].armor if def.has(slot) else null
	var r := Combat.hit(w, {"dur": e[slot + "_dur"]} if armor else null, armor, sim.rules, flown, head)
	e[slot + "_dur"] = maxf(0.0, r.armor_dur)
	e.hp -= r.damage
	EnemyAI.hurt(sim, e, from)
	sim.events.append({"type": "enemy_hit", "index": index, "at": e.pos, "damage": r.damage, "head": head})
	if e.hp <= 0.0:
		kill_enemy(sim, index)
	elif not e.bleeding and rolls_bleed(sim, w):
		e.bleeding = true


static func kill_enemy(sim, index: int) -> void:
	var e: Dictionary = sim.enemies[index]
	sim.crates.append({"pos": e.pos, "table": sim.db.enemies[e.id].drop_table, "items": null, "search_sec": float(sim.map_def.body_search_sec), "body": true, "enemy": index})
	sim.events.append({"type": "enemy_died", "index": index})


## 출혈 확률은 탄의 bleed. 0이면 난수를 쓰지 않는다 (근접 무기 등)
static func rolls_bleed(sim, w: Dictionary) -> bool:
	return float(w.get("bleed", 0.0)) > 0.0 and sim.rng.randf() < float(w.bleed)
