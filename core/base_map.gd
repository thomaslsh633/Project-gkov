## 거점: data/base.json의 방 배치를 RaidSim용 고정 지도로 옮긴다. 거점은 적 대신 사격장 표적만 있는 레이드라 시야·벽·걸음·동료가 출격 맵과 같은 코드로 돈다.
## 사격장 방에 있는 동안만 지금 장비의 사본과 공짜 탄을 든다(practice). 결과는 정산하지 않는다.
extends RefCounted

const Grid = preload("res://core/grid.gd")
const Inventory = preload("res://core/inventory.gd")
const Ally = preload("res://core/ally.gd")

const EMPTY := {"equipment": {}, "backpack": [], "pouch": [], "quick": [], "facilities": {}}  # 사격장 밖: 무게도 무기도 없이 걷는다
# 시간제한은 레이드에만 있다 (열흘이면 끝나지 않는 것과 같다)
const MAP := {"name": "거점", "time_limit_sec": 864000.0, "extract_hold_sec": 1.0, "crate_search_sec": 1.0, "body_search_sec": 1.0}


static func build(db: Dictionary) -> Dictionary:
	var base: Dictionary = db.base
	var rooms := {}  # 칸 -> 방 번호
	var size := Vector2i.ZERO
	for i in base.rooms.size():
		for a in base.rooms[i].areas:
			var r := _rect(a)
			size = size.max(r.end)
			for k in r.get_area():
				rooms[r.position + Vector2i(k % r.size.x, k / r.size.x)] = i
	size += Vector2i.ONE  # 오른쪽과 아래쪽 끝의 벽은 그 바깥 칸에 적힌다
	var walls := PackedByteArray()
	walls.resize(size.x * size.y)
	walls.fill(Grid.WALL)
	var gaps := []  # 벽이 트인 자리 {cell, dir}: 그 위로는 벽이 이어진다
	for c in rooms:
		Grid.put(walls, size, c, Grid.OPEN)
		for dir in [Vector2i.LEFT, Vector2i.UP, Vector2i.RIGHT, Vector2i.DOWN]:
			if rooms.get(c + dir, -1) != rooms[c]:
				if not base.openings.any(func(s): return _on(s, c, dir)):
					Grid.put_side(walls, size, c, dir, Grid.WALL)
				elif dir in [Vector2i.LEFT, Vector2i.UP]:
					gaps.append({"cell": c, "dir": dir})
			elif base.partitions.any(func(s): return _on(s, c, dir)):
				Grid.put_side(walls, size, c, dir, Grid.WALL)
	var stations := []  # {name, page, rect: 차지한 자리, pos: 그 가운데 (계단은 끝의 문 앞)}
	for s in base.stations:
		Grid.put(walls, size, _cell(s.cell), Grid.COVER)
		var rect := Rect2(_cell(s.cell), Vector2.ONE)
		stations.append({"name": s.name, "page": s.page, "rect": rect, "pos": rect.get_center()})
	var ramps := []  # 끝까지 곧게 오르내리는 계단 {rect, dir, rise(m)}
	for s in base.stairs:
		var rect := Rect2(_rect(s.area))
		var dir := Vector2(_cell(s.dir))
		stations.append({"name": s.name, "page": s.page, "rect": rect, "pos": rect.get_center() + dir * (absf(rect.size.dot(dir)) - 1.0) / 2.0})
		ramps.append({"rect": _rect(s.area), "dir": _cell(s.dir), "rise": float(s.rise) * Grid.STORY})
	return {
		"inside": true, "size": size, "walls": walls, "rooms": rooms, "gaps": gaps, "ramps": ramps, "stations": stations, "map": MAP,
		"spawn": _cell(base.spawn), "extracts": [], "crates": [],
		"npcs": base.npcs.map(func(n): return {"id": n.id, "cell": _cell(n.cell)}),
		"enemies": base.range.targets.map(func(t): return {"id": base.range.target, "cell": _cell(t), "perch": int(t[2])}),
	}


## p가 있는 방 (base.json rooms의 항목). 방 밖이면 {}
static func room_at(base: Dictionary, layout: Dictionary, p: Vector2) -> Dictionary:
	var i: int = layout.rooms.get(Grid.cell_of(p), -1)
	return base.rooms[i] if i >= 0 else {}


## 시작 위치에서 걸어서 닿지 못하는 시설의 이름
static func unreachable(layout: Dictionary) -> Array:
	var seen := {layout.spawn: true}
	var queue := [layout.spawn]
	while not queue.is_empty():
		var c: Vector2i = queue.pop_back()
		for dir in [Vector2i.LEFT, Vector2i.UP, Vector2i.RIGHT, Vector2i.DOWN]:
			var n := Grid.walk(layout.walls, layout.size, layout.size.y, c, dir)
			if not seen.has(n):
				seen[n] = true
				queue.append(n)
	return layout.stations.filter(func(s): return not seen.keys().any(func(c):
		return s.rect.has_point(Vector2(c)) or [Vector2i.LEFT, Vector2i.UP, Vector2i.RIGHT, Vector2i.DOWN].any(func(dir):
			return s.rect.has_point(Vector2(c + dir)) and Grid.side(layout.walls, layout.size, c, dir) == Grid.OPEN))).map(func(s): return s.name)


## 사격장에 들어서면(on) 장비의 사본을 들고, 나가면 내려놓는다. 그때마다 나와 표적과 동료는 처음 상태가 되고 떨어뜨린 것은 치운다
static func practice(sim, on: bool, profile: Dictionary) -> void:
	sim.arm(practice_loadout(profile, sim.db) if on else EMPTY)
	sim.player.merge({"hp": float(sim.rules.player.hp), "bleeding": false, "numb_t": 0.0, "search": -1, "help_t": 0.0, "aiming": false, "trigger": false}, true)
	sim.close()
	sim.drone = {}
	for e in sim.enemies:
		e.merge({"hp": e.hp_max, "bleeding": false}, true)
	for c in sim.crates:
		c.items = []
	if not sim.ally.is_empty():
		sim.ally.merge(Ally.join(sim, sim.ally.id).merged({"pos": sim.ally.pos, "facing": sim.ally.facing}, true), true)


static func practice_loadout(profile: Dictionary, db: Dictionary) -> Dictionary:
	var lo := {}
	for k in EMPTY:
		lo[k] = profile.get(k, EMPTY[k]).duplicate(true)
	# shortcut: 공짜 탄은 배낭 칸 수를 무시하고 붙인다 (연습용 사본이라 정산되지 않음)
	for slot in ["primary", "secondary"]:
		var gun = lo.equipment.get(slot)
		if gun != null and db.items[gun.id].weapon.has("ammo"):
			var ammo: String = db.items[gun.id].weapon.ammo
			for i in int(db.base.range.free_ammo_stacks):
				lo.backpack.append(Inventory.new_stack(db.items, ammo, int(db.items[ammo].max_stack)))
	return lo


## 칸 c의 dir 쪽 경계가 선분 s = [x0, y0, x1, y1] 위인지
static func _on(s: Array, c: Vector2i, dir: Vector2i) -> bool:
	var at := c + dir.max(Vector2i.ZERO)
	if dir.x != 0:
		return s[0] == s[2] and s[0] == at.x and at.y >= s[1] and at.y < s[3]
	return s[1] == s[3] and s[1] == at.y and at.x >= s[0] and at.x < s[2]


static func _cell(a: Array) -> Vector2i:
	return Vector2i(int(a[0]), int(a[1]))


static func _rect(a: Array) -> Rect2i:
	return Rect2i(int(a[0]), int(a[1]), int(a[2]), int(a[3]))
