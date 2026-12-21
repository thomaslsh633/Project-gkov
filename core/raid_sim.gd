## 레이드 1판 시뮬레이션. 씬·입력 장치·렌더링을 모르고 tick(dt, input)으로만 진행한다.
## 좌표: 지도 칸 단위 Vector2 (1칸 = 1m). 화면은 공개 상태를 읽어 그리고 events로 연출한다.
##
## input: { move: Vector2(길이 0~1), fire: bool, interact: bool(누르고 있기),
##          reload: bool, heal: bool, swap: bool (이번 프레임에 눌림) }
## events(매 tick 새로 채움): {type: shot|player_hit|enemy_hit|enemy_died|opened|loot|bag_full|reload|heal|swap, ...}
## 수색이 끝나면 opened에 상자 번호가 들어가고, 화면은 transfer()로 칸을 옮긴 뒤 close()한다.
extends RefCounted

const Grid = preload("res://core/grid.gd")
const MapGen = preload("res://core/map_gen.gd")
const Inventory = preload("res://core/inventory.gd")
const Loadout = preload("res://core/loadout.gd")
const Combat = preload("res://core/combat.gd")
const Loot = preload("res://core/loot.gd")

const ENEMY_RADIUS := 0.35
const SEARCH_WAIT := 3.0
const REPATH_SEC := 0.5

var db: Dictionary
var map_def: Dictionary
var rules: Dictionary
var rng := RandomNumberGenerator.new()
var layout: Dictionary
var astar := AStarGrid2D.new()

var loadout: Dictionary  # 출격 사본. 소모·획득·내구도 변화가 여기에 쌓이고 탈출 시 그대로 정산된다
var time_left: float
var outcome := ""        # "" | "extracted" | "died"
var events: Array = []

var player := {}
var enemies: Array = []
var crates: Array = []   # {pos, table, items(null = 미개봉, 열면 스택 배열), search_sec, body}
var opened := -1         # 전리품 창에 열린 상자 번호


## layout을 주면 지도 생성을 건너뛴다 (테스트용 고정 지도)
func _init(p_db: Dictionary, map_id: String, p_loadout: Dictionary, seed: int, p_layout := {}) -> void:
	db = p_db
	map_def = db.maps[map_id]
	rules = db.rules
	rng.seed = seed
	loadout = p_loadout.duplicate(true)
	time_left = float(map_def.time_limit_sec)
	layout = p_layout if not p_layout.is_empty() else MapGen.generate(map_def, rng)

	astar.region = Rect2i(Vector2i.ZERO, layout.size)
	astar.diagonal_mode = AStarGrid2D.DIAGONAL_MODE_ONLY_IF_NO_OBSTACLES
	astar.update()
	for y in layout.size.y:
		for x in layout.size.x:
			if Grid.is_wall(layout.walls, layout.size, Vector2i(x, y)):
				astar.set_point_solid(Vector2i(x, y))

	var pr: Dictionary = rules.player
	player = {
		"pos": _center(layout.spawn), "facing": Vector2.DOWN, "moving": false,
		"hp": float(pr.hp), "stamina": float(pr.stamina),
		"slot": "", "mag": {}, "fire_cd": 0.0, "reload_left": 0.0,
		"heal_left": 0.0, "heal_item": "", "search": -1, "search_t": 0.0, "extract_t": 0.0,
	}
	for slot in ["primary", "secondary"]:
		if loadout.equipment.get(slot) != null:
			player.mag[slot] = _take_ammo(_weapon_def(slot).weapon.ammo, int(_weapon_def(slot).weapon.mag_size))
			if player.slot == "":
				player.slot = slot

	for e in layout.enemies:
		var def: Dictionary = db.enemies[e.id]
		enemies.append({
			"id": e.id, "pos": _center(e.cell), "facing": Vector2.RIGHT.rotated(rng.randf() * TAU), "moving": false,
			"hp": float(def.hp), "state": "patrol", "last_known": Vector2.ZERO, "path": [], "repath_t": 0.0,
			"wait_t": rng.randf_range(0.0, 2.0), "aim_t": 0.0, "fire_cd": 0.0, "reload_left": 0.0,
			"mag": int(db.items[def.weapon].weapon.mag_size),
			"armor_dur": float(db.items[def.armor].armor.durability) if def.has("armor") else 0.0,
		})
	for c in layout.crates:
		crates.append({"pos": _center(c.cell), "table": c.table, "items": null, "search_sec": float(map_def.crate_search_sec), "body": false})


func tick(dt: float, input: Dictionary) -> void:
	events.clear()
	if outcome != "":
		return
	time_left -= dt
	if time_left <= 0.0:
		_end("died")
		return
	_update_player(dt, input)
	for i in enemies.size():
		if enemies[i].hp > 0.0:
			_update_enemy(i, dt)
	_update_extract(dt)
	if player.hp <= 0.0:
		_end("died")


## HUD가 그릴 값 묶음
func hud() -> Dictionary:
	var w = _weapon_def(player.slot)
	var ammo_id: String = w.weapon.ammo if w else ""
	var near_extract := _nearest_extract()
	var crate := _nearest_crate()
	var progress := {}
	if player.reload_left > 0.0:
		progress = {"label": "재장전", "ratio": 1.0 - player.reload_left / float(w.weapon.reload_sec)}
	elif player.heal_left > 0.0:
		progress = {"label": "치료 중", "ratio": 1.0 - player.heal_left / float(db.items[player.heal_item].consumable.use_sec)}
	elif player.search >= 0:
		progress = {"label": "수색 중", "ratio": player.search_t / crates[player.search].search_sec}
	elif player.extract_t > 0.0:
		progress = {"label": "탈출 중", "ratio": player.extract_t / float(map_def.extract_hold_sec)}
	return {
		"hp": player.hp, "hp_max": float(rules.player.hp),
		"stamina": player.stamina, "stamina_max": float(rules.player.stamina),
		"time_left": time_left,
		"weapon": db.items[loadout.equipment[player.slot].id].name if w else "무기 없음",
		"mag": int(player.mag.get(player.slot, 0)),
		"reserve": _ammo_count(ammo_id) if w else 0,
		"can_swap": player.mag.size() > 1,
		"can_interact": crate >= 0,
		"interact_index": crate,
		"can_heal": _first_consumable() != "",
		"extract_vec": _center(near_extract) - player.pos,
		"bag": "%d/%d" % [loadout.backpack.size(), Loadout.capacity(loadout, db, "backpack")],
		"progress": progress,
	}


# ---------- 플레이어 ----------

func _update_player(dt: float, input: Dictionary) -> void:
	var p := player
	var pr: Dictionary = rules.player
	p.fire_cd = maxf(0.0, p.fire_cd - dt)
	var move: Vector2 = input.get("move", Vector2.ZERO).limit_length(1.0)
	var firing: bool = input.get("fire", false)
	p.moving = move.length() > 0.05
	var sprint: bool = p.moving and move.length() > 0.9 and p.stamina > 0.0 and not firing and p.heal_left <= 0.0
	p.stamina = clampf(p.stamina + (-float(pr.stamina_drain) if sprint else float(pr.stamina_regen)) * dt, 0.0, float(pr.stamina))
	if p.moving:
		var speed := float(pr.move_speed) * Loadout.speed_mult(loadout, db)
		speed *= float(pr.sprint_mult) if sprint else 1.0
		speed *= 0.5 if p.heal_left > 0.0 else 1.0
		p.pos = Grid.move_box(layout.walls, layout.size, p.pos, move * speed * dt, float(pr.radius))
		p.facing = move.normalized()
		p.search = -1

	if input.get("swap", false) and p.mag.size() > 1:
		p.slot = "secondary" if p.slot == "primary" else "primary"
		p.reload_left = 0.0
		events.append({"type": "swap"})

	if p.heal_left > 0.0:
		p.heal_left -= dt
		if p.heal_left <= 0.0:
			_remove_carried(p.heal_item, 1)
			p.hp = minf(float(pr.hp), p.hp + float(db.items[p.heal_item].consumable.heal))
			events.append({"type": "heal"})
	elif input.get("heal", false) and _first_consumable() != "":
		p.heal_item = _first_consumable()
		p.heal_left = float(db.items[p.heal_item].consumable.use_sec)

	var w = _weapon_def(p.slot)
	if w:
		var ws: Dictionary = w.weapon
		if p.reload_left > 0.0:
			p.reload_left -= dt
			if p.reload_left <= 0.0:
				p.mag[p.slot] += _take_ammo(ws.ammo, int(ws.mag_size) - p.mag[p.slot])
		elif (input.get("reload", false) or (firing and p.mag[p.slot] == 0)) \
				and p.mag[p.slot] < int(ws.mag_size) and _ammo_count(ws.ammo) > 0:
			p.reload_left = float(ws.reload_sec)
			events.append({"type": "reload"})
		var target := _auto_target(float(ws.range))
		if firing and target >= 0:
			p.facing = (enemies[target].pos - p.pos).normalized()
		if firing and p.reload_left <= 0.0 and p.heal_left <= 0.0 and p.fire_cd <= 0.0 and p.mag[p.slot] > 0:
			p.mag[p.slot] -= 1
			p.fire_cd = Combat.fire_interval(ws)
			_shoot(p.pos, p.facing, ws, 1.0, -1)
			_noise(p.pos)

	if p.moving:
		opened = -1
	if input.get("interact", false) and p.heal_left <= 0.0 and not p.moving and p.search != -2:
		var i := _nearest_crate()
		if i < 0:
			p.search = -1
		elif crates[i].items != null:
			_open_crate(i)
		else:
			if p.search != i:
				p.search = i
				p.search_t = 0.0
			p.search_t += dt
			if p.search_t >= crates[i].search_sec:
				_open_crate(i)
	elif not input.get("interact", false):
		p.search = -1


## 이동·조준 방향 앞쪽 원뿔 안에서 보이는 가장 가까운 적
func _auto_target(max_range: float) -> int:
	var best := -1
	var best_d := max_range
	for i in enemies.size():
		var e: Dictionary = enemies[i]
		if e.hp <= 0.0:
			continue
		var to: Vector2 = e.pos - player.pos
		var d := to.length()
		if d < best_d and absf(player.facing.angle_to(to)) < deg_to_rad(60) \
				and Grid.line_of_sight(layout.walls, layout.size, player.pos, e.pos):
			best = i
			best_d = d
	return best


func _open_crate(i: int) -> void:
	var c: Dictionary = crates[i]
	if c.items == null:
		c.items = Loot.roll(db.loot_tables[c.table], rng).map(func(r): return Inventory.new_stack(db.items, r.id, int(r.qty)))
	opened = i
	player.search = -2  # 버튼을 뗄 때까지 다시 열지 않는다
	events.append({"type": "opened", "index": i})


## 창에서 칸 하나를 누름: 전리품 -> 배낭(가득이면 주머니), 배낭 -> 열린 상자(없으면 주머니), 주머니 -> 배낭
func transfer(from: String, index: int) -> Dictionary:
	if outcome != "" or (from == "loot" and opened < 0):
		return {"ok": false, "reason": "열린 상자 없음"}
	var src: Array = crates[opened].items if from == "loot" else loadout[from]
	if index < 0 or index >= src.size():
		return {"ok": false, "reason": "잘못된 칸"}
	var stack: Dictionary = src[index]
	var dests: Array = {"loot": ["backpack", "pouch"], "pouch": ["backpack"],
			"backpack": ["loot"] if opened >= 0 else ["pouch"]}[from]
	for to in dests:
		if to == "loot":
			crates[opened].items.append(stack)
		else:
			var added := Inventory.add(loadout[to], Loadout.capacity(loadout, db, to), db.items, stack)
			if not added.ok:
				continue
			loadout[to] = added.stacks
		src.remove_at(index)
		if from == "loot":
			events.append({"type": "loot", "id": stack.id, "name": db.items[stack.id].name, "qty": int(stack.qty)})
		return {"ok": true}
	events.append({"type": "bag_full"})
	return {"ok": false, "reason": "공간 부족"}


func close() -> void:
	opened = -1


## 레이드 포기 = 사망 처리
func abandon() -> void:
	if outcome == "":
		_end("died")


## 지금 쏘면 맞는 곳(퍼짐 제외): {pos, enemy(맞는 적 번호, 없으면 -1)}. 무기가 없으면 빈 사전.
func aim() -> Dictionary:
	var w = _weapon_def(player.slot)
	if w == null:
		return {}
	var dir: Vector2 = player.facing
	var target := _auto_target(float(w.weapon.range))
	if target >= 0:
		dir = (enemies[target].pos - player.pos).normalized()
	var t := _trace(player.pos, dir, float(w.weapon.range), -1)
	return {"pos": player.pos + dir * t.dist, "enemy": maxi(t.hit, -1)}


# ---------- 적 ----------

func _update_enemy(index: int, dt: float) -> void:
	var e: Dictionary = enemies[index]
	var def: Dictionary = db.enemies[e.id]
	var w: Dictionary = db.items[def.weapon].weapon
	var speed := float(def.move_speed)
	e.fire_cd -= dt
	e.repath_t -= dt
	e.moving = false
	if e.reload_left > 0.0:
		e.reload_left -= dt
		if e.reload_left <= 0.0:
			e.mag = int(w.mag_size)

	var to: Vector2 = player.pos - e.pos
	var dist := to.length()
	var sees := dist <= float(def.vision_range) \
			and (dist < 2.0 or absf(e.facing.angle_to(to)) <= deg_to_rad(float(def.vision_deg) / 2.0)) \
			and Grid.line_of_sight(layout.walls, layout.size, e.pos, player.pos)
	if sees:
		e.state = "attack"
		e.last_known = player.pos
		e.aim_t += dt
	else:
		e.aim_t = 0.0

	match e.state:
		"patrol":
			if e.path.is_empty():
				e.wait_t -= dt
				if e.wait_t <= 0.0:
					var goal := Grid.cell_of(e.pos) + Vector2i(rng.randi_range(-8, 8), rng.randi_range(-8, 8))
					_path_to(e, _center(goal.clamp(Vector2i.ONE, layout.size - Vector2i(2, 2))))
					e.wait_t = rng.randf_range(1.0, 3.0)
			else:
				_follow(e, speed * 0.5, dt)
		"search":
			if e.path.is_empty():
				e.wait_t -= dt
				if e.wait_t <= 0.0:
					e.state = "patrol"
			else:
				_follow(e, speed, dt)
		"attack":
			if not sees:
				e.state = "search"
				e.wait_t = SEARCH_WAIT
				_path_to(e, e.last_known)
				return
			e.facing = to / maxf(dist, 0.001)
			var keep := 1.5 if def.behavior == "rush" else float(w.range) * 0.6
			if dist > keep:
				if e.repath_t <= 0.0:
					_path_to(e, player.pos)
				_follow(e, speed, dt)
				e.facing = to / maxf(dist, 0.001)
			if dist <= float(w.range) and e.aim_t >= float(rules.enemy_reaction_sec) \
					and e.reload_left <= 0.0 and e.fire_cd <= 0.0:
				e.fire_cd = Combat.fire_interval(w)
				e.mag -= 1
				if e.mag <= 0:
					e.reload_left = float(w.reload_sec)
				_shoot(e.pos, e.facing, w, float(rules.enemy_spread_mult), index)


func _path_to(e: Dictionary, goal: Vector2) -> void:
	e.repath_t = REPATH_SEC
	var ids := astar.get_id_path(Grid.cell_of(e.pos), Grid.cell_of(goal), true)
	e.path = []
	for i in range(1, ids.size()):
		e.path.append(_center(ids[i]))


func _follow(e: Dictionary, speed: float, dt: float) -> void:
	if e.path.is_empty():
		return
	var to: Vector2 = e.path[0] - e.pos
	if to.length() < 0.1:
		e.path.pop_front()
		return
	var step := to.limit_length(speed * dt)
	e.pos = Grid.move_box(layout.walls, layout.size, e.pos, step, ENEMY_RADIUS)
	e.facing = to.normalized()
	e.moving = true


## 총소리: 듣는 범위 안의 적이 소리 난 곳을 찾으러 온다
func _noise(at: Vector2) -> void:
	for e in enemies:
		if e.hp > 0.0 and e.state != "attack" and e.pos.distance_to(at) <= float(db.enemies[e.id].hearing_range):
			e.state = "search"
			e.last_known = at
			e.wait_t = SEARCH_WAIT
			_path_to(e, at)


# ---------- 사격 ----------

## shooter: -1 = 플레이어, 그 외 = 적 인덱스
func _shoot(from: Vector2, facing: Vector2, w: Dictionary, spread_mult: float, shooter: int) -> void:
	var dir := facing.rotated(deg_to_rad(float(w.spread_deg) * spread_mult) * rng.randf_range(-0.5, 0.5))
	var t := _trace(from, dir, float(w.range), shooter)
	events.append({"type": "shot", "from": from, "to": from + dir * t.dist, "by": shooter})
	if t.hit == -1:
		_hit_player(w)
	elif t.hit >= 0:
		_hit_enemy(t.hit, w)


## 광선이 처음 닿는 곳까지의 거리와 맞은 대상. hit: -2 없음(벽·사거리 끝), -1 플레이어, 0+ 적
func _trace(from: Vector2, dir: Vector2, max_range: float, shooter: int) -> Dictionary:
	var end := Grid.ray(layout.walls, layout.size, from, dir, max_range)
	var hit := -2
	if shooter == -1:
		for i in enemies.size():
			if enemies[i].hp <= 0.0:
				continue
			var t := Grid.ray_circle(from, dir, enemies[i].pos, ENEMY_RADIUS)
			if t >= 0.0 and t < end:
				end = t
				hit = i
	else:
		var t := Grid.ray_circle(from, dir, player.pos, float(rules.player.radius))
		if t >= 0.0 and t < end:
			end = t
			hit = -1
	return {"dist": end, "hit": hit}


func _hit_player(w: Dictionary) -> void:
	var slot := "helmet" if rng.randf() < float(rules.headshot_chance) else "armor"
	var armor_stack = loadout.equipment.get(slot)
	var armor = db.items[armor_stack.id].armor if armor_stack != null else null
	var r := Combat.hit(w, armor_stack, armor, rules)
	if armor_stack != null:
		armor_stack.dur = r.armor_dur
	player.hp -= r.damage
	player.extract_t = 0.0
	player.heal_left = 0.0  # 피격되면 치료가 끊긴다
	events.append({"type": "player_hit", "damage": r.damage})


func _hit_enemy(index: int, w: Dictionary) -> void:
	var e: Dictionary = enemies[index]
	var def: Dictionary = db.enemies[e.id]
	var armor = db.items[def.armor].armor if def.has("armor") else null
	var r := Combat.hit(w, {"dur": e.armor_dur} if armor else null, armor, rules)
	e.armor_dur = maxf(0.0, r.armor_dur)
	e.hp -= r.damage
	if e.state != "attack":
		e.state = "search"
		e.last_known = player.pos
		_path_to(e, player.pos)
	events.append({"type": "enemy_hit", "index": index})
	if e.hp <= 0.0:
		crates.append({"pos": e.pos, "table": def.drop_table, "items": null, "search_sec": float(map_def.body_search_sec), "body": true, "enemy": index})
		events.append({"type": "enemy_died", "index": index})


# ---------- 탈출·종료 ----------

func _update_extract(dt: float) -> void:
	if player.pos.distance_to(_center(_nearest_extract())) <= float(rules.extract_radius):
		player.extract_t += dt
		if player.extract_t >= float(map_def.extract_hold_sec):
			_end("extracted")
	else:
		player.extract_t = 0.0


func _end(result: String) -> void:
	outcome = result
	# 탄창에 남은 탄은 배낭(없으면 주머니)으로 돌려놓는다. 자리가 없으면 버려진다.
	for slot in player.mag:
		var n: int = player.mag[slot]
		if n <= 0:
			continue
		var stack := Inventory.new_stack(db.items, _weapon_def(slot).weapon.ammo, n)
		for c in ["backpack", "pouch"]:
			var added := Inventory.add(loadout[c], Loadout.capacity(loadout, db, c), db.items, stack)
			if added.ok:
				loadout[c] = added.stacks
				break
		player.mag[slot] = 0


# ---------- 도우미 ----------

func _center(c: Vector2i) -> Vector2:
	return Vector2(c) + Vector2(0.5, 0.5)


func _weapon_def(slot: String):
	var s = loadout.equipment.get(slot) if slot != "" else null
	return db.items[s.id] if s != null else null


func _nearest_crate() -> int:
	var best := -1
	var best_d := float(rules.interact_range)
	for i in crates.size():
		var c: Dictionary = crates[i]
		var d: float = c.pos.distance_to(player.pos)
		if d <= best_d and (c.items == null or not c.items.is_empty()):
			best = i
			best_d = d
	return best


func _nearest_extract() -> Vector2i:
	var best: Vector2i = layout.extracts[0]
	for c in layout.extracts:
		if _center(c).distance_to(player.pos) < _center(best).distance_to(player.pos):
			best = c
	return best


func _ammo_count(id: String) -> int:
	return Inventory.count(loadout.backpack, id) + Inventory.count(loadout.pouch, id)


## 배낭 -> 주머니 순서로 최대 n발을 꺼내고 꺼낸 수를 돌려준다
func _take_ammo(id: String, n: int) -> int:
	var take := mini(n, _ammo_count(id))
	_remove_carried(id, take)
	return take


func _remove_carried(id: String, n: int) -> void:
	var left := n
	for c in ["backpack", "pouch"]:
		var k := mini(left, Inventory.count(loadout[c], id))
		if k > 0:
			loadout[c] = Inventory.remove(loadout[c], id, k).stacks
			left -= k


func _first_consumable() -> String:
	for s in loadout.backpack + loadout.pouch:
		if db.items[s.id].category == "consumable":
			return s.id
	return ""
