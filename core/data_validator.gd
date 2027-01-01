## 부팅 시 데이터 전체를 한 번에 검사한다. 형식(data_shape.gd)이 모두 맞은 다음에 항목끼리의 관계를 본다.
## 잘못된 참조는 게임 도중이 아니라 시작할 때, 어느 파일의 무엇인지 메시지로 드러난다.
extends RefCounted

const DataShape = preload("res://core/data_shape.gd")
const BaseMap = preload("res://core/base_map.gd")
const EnemyAI = preload("res://core/enemy_ai.gd")
const Loadout = preload("res://core/loadout.gd")
const Quests = preload("res://core/quests.gd")
const Drone = preload("res://core/drone.gd")
const Flight = preload("res://core/flight.gd")
const MapGen = preload("res://core/map_gen.gd")
const SiteMap = preload("res://core/site_map.gd")
const Props = preload("res://core/props.gd")
const Furnish = preload("res://core/furnish.gd")
const CATEGORIES := ["weapon", "mod", "ammo", "helmet", "armor", "bag", "consumable", "tool", "throw", "key", "loot", "drone"]
const TOOL_USES := ["weapon", "armor", "battery", "drone"]
const WEAPON_CLASSES := ["melee", "pistol", "smg", "rifle", "dmr", "shotgun"]
const MAX_LEVEL := 6  # 아이템 레벨(rarity)과 방어 등급(armor.class)의 최고
const QUICK_SLOTS := 3  # 화면의 조작키 수와 같아야 한다 (touch_controls.gd의 quick1~3)
const MOD_SLOTS := ["scope", "muzzle", "grip", "stock", "tactical", "mag"]
## 카테고리마다 반드시 있어야 하는 묶음 (상속 대신 조합)
const BLOCKS := {"weapon": "weapon", "helmet": "armor", "armor": "armor", "bag": "bag", "consumable": "consumable", "ammo": "ammo", "mod": "mod", "tool": "tool", "throw": "throw", "drone": "drone"}
## 총기만 / 근접 무기만 있어야 하는 weapon 필드
const GUN_KEYS := ["mag_size", "reload_sec", "spread_deg", "ammo", "bullet_speed", "durability", "mod_slots", "crit_mult"]
const MELEE_KEYS := ["arc_deg"]
## 종류마다 더 있어야 하는 필드
const THROW_KINDS := {"frag": ["damage", "penetration"], "smoke": ["sec"], "lure": ["sec"]}
const TRIGGERS := ["auto", "semi", "burst"]  # 연사: 누르고 있으면 계속 / 단발: 한 번 누를 때 한 발 / 점사: burst_count발씩, 누르고 있으면 묶음 반복
const RANDOM_MAP := ["size", "buildings", "two_story", "large", "fences", "crate_tables"]  # 무작위로 만드는 맵에 있어야 하는 항목
const SKILL_ROWS := 3  # 스킬 화면에 들어가는 줄 수
const PART_IDS := ["head", "body", "arm_r", "arm_l", "leg_r", "leg_l"]
## 거점 시설이 여는 화면 (title = 시작 화면으로)
const BASE_PAGES := ["mod", "gear", "trader", "workbench", "quests", "facilities", "skills", "ally", "sleep", "deploy", "title"]


## 총의 부착 칸: 레벨이 정한 수만큼, 칸마다 맞는 부착물이 하나 이상
static func _mod_slots(e: PackedStringArray, db: Dictionary, id: String) -> void:
	var slots: Array = db.items[id].weapon.get("mod_slots", [])
	var want := int(db.rules.mod_slots_by_rarity[clampi(int(db.items[id].rarity), 1, MAX_LEVEL) - 1])
	if slots.size() != want or slots.any(func(s): return not s in MOD_SLOTS or slots.count(s) > 1):
		e.append("items/%s: weapon.mod_slots는 %s 중 서로 다른 %d개 (rules의 mod_slots_by_rarity)" % [id, MOD_SLOTS, want])
	for s in slots:
		if not db.items.values().any(func(m): return m.get("mod", {}).get("slot") == s and Loadout.mod_fits(db, id, m.id)):
			e.append("items/%s: '%s' 칸에 맞는 부착물이 없음" % [id, s])


## resource_exists: 스킨 id -> bool (스킨 파일 확인용, 테스트에서 바꿔 끼울 수 있다)
static func validate(db: Dictionary, resource_exists: Callable) -> PackedStringArray:
	var e := DataShape.check(db)
	if not e.is_empty():
		return e
	var items: Dictionary = db.items
	for table in ["traders", "maps"]:  # 화면이 첫 번째 것을 골라 둔다
		if db[table].is_empty():
			e.append("%s: 하나 이상 있어야 함" % table)

	for id in items:
		var it: Dictionary = items[id]
		if not it.category in CATEGORIES:
			e.append("items/%s: 알 수 없는 category '%s'" % [id, it.category])
			continue
		if int(it.rarity) > MAX_LEVEL:
			e.append("items/%s: rarity는 1~%d" % [id, MAX_LEVEL])
		if it.has("armor") and int(it.armor.class) > MAX_LEVEL:
			e.append("items/%s: armor.class는 1~%d" % [id, MAX_LEVEL])
		if BLOCKS.has(it.category):
			var block: String = BLOCKS[it.category]
			if not it.has(block):
				e.append("items/%s: '%s' 묶음 없음" % [id, block])
				continue
			if (not it.category in ["consumable", "ammo", "tool", "throw"] or it[block].has("uses")) and int(it.max_stack) != 1:
				e.append("items/%s: 장착 아이템과 여러 번 쓰는 약은 max_stack 1" % id)
		if it.has("tool") and not it.tool.get("repair") in TOOL_USES:
			e.append("items/%s: tool.repair는 %s 중 하나" % [id, TOOL_USES])
		if it.has("drone"):
			for m in db.maps.values():
				var tall := _tallest(db, m)
				if it.drone.alt_max < tall:
					e.append("items/%s: drone.alt_max는 %s의 가장 높은 지붕을 넘어야 함 (%.2f 이상)" % [id, m.id, tall])
		if it.category == "throw":
			for k in THROW_KINDS.get(it["throw"].get("kind"), ["kind(%s 중 하나)" % [THROW_KINDS.keys()]]):
				if not it["throw"].has(k):
					e.append("items/%s: throw.%s 없음" % [id, k])
			if Flight.air(db.rules.player) > float(it["throw"].fuse_sec):
				e.append("items/%s: 떨어진 뒤에 터져야 함 (rules의 player.throw_gravity: %.2f초 날아감)" % [id, Flight.air(db.rules.player)])
		if it.category == "mod":
			if not it.mod.get("slot") in MOD_SLOTS:
				e.append("items/%s: mod.slot은 %s 중 하나" % [id, MOD_SLOTS])
			for c in it.mod.fits:
				if not c in WEAPON_CLASSES and not items.get(c, {}).has("weapon"):
					e.append("items/%s: mod.fits의 '%s'는 없는 무기 종류나 무기" % [id, c])
		if it.category == "weapon":
			for k in (MELEE_KEYS if it.weapon.get("class") == "melee" else GUN_KEYS):
				if not it.weapon.has(k):
					e.append("items/%s: weapon.%s 없음" % [id, k])
			if it.weapon.get("class") != "melee":
				_ref(e, items, "items/%s: weapon.ammo" % id, it.weapon.get("ammo"), "ammo")
				_mod_slots(e, db, id)
			if not it.weapon.get("class") in WEAPON_CLASSES:
				e.append("items/%s: weapon.class는 %s 중 하나" % [id, WEAPON_CLASSES])
			if not it.weapon.get("trigger", "auto") in TRIGGERS:
				e.append("items/%s: weapon.trigger는 %s 중 하나" % [id, TRIGGERS])
			if it.weapon.get("trigger") == "burst" and (int(it.weapon.get("burst_count", 0)) < 2 or not it.weapon.has("burst_gap")):
				e.append("items/%s: 점사 무기는 burst_count >= 2, burst_gap > 0" % id)

	for id in db.traders:
		for entry in db.traders[id].stock:
			_ref(e, items, "traders/%s: stock" % id, entry.id)

	for id in db.loot_tables:
		var t: Dictionary = db.loot_tables[id]
		if t.entries.is_empty():
			e.append("loot_tables/%s: entries 비어 있음" % id)
		for en in t.entries:
			_ref(e, items, "loot_tables/%s: entries" % id, en.id)

	for id in db.enemies:
		var en: Dictionary = db.enemies[id]
		_ref(e, items, "enemies/%s: weapon" % id, en.get("weapon"), "weapon")
		if items.has(en.get("weapon", "")) and items[en.weapon].get("weapon", {}).get("class") == "melee":
			e.append("enemies/%s: 적 무기는 총기만 (근접 AI 없음)" % id)
		for slot in ["armor", "helmet"]:
			if en.has(slot):
				_ref(e, items, "enemies/%s: %s" % [id, slot], en[slot], slot)
		if not db.loot_tables.has(en.get("drop_table")):
			e.append("enemies/%s: drop_table '%s' 없음" % [id, en.get("drop_table")])
		if en.has("grenade"):
			_ref(e, items, "enemies/%s: grenade" % id, en.grenade, "throw")
			var frag: Dictionary = items.get(en.grenade, {}).get("throw", {})
			var reach: Array = db.rules.enemy_ai.frag_range
			if frag.get("kind") != "frag":
				e.append("enemies/%s: grenade는 파편 수류탄이어야 함" % id)
			elif float(reach[0]) <= float(frag.radius):
				e.append("enemies/%s: frag_range는 수류탄의 범위보다 멀어야 함" % id)
		if en.has("gear_dur") != en.has("spare_ammo") or en.has("gear_dur") != en.has("drops"):
			e.append("enemies/%s: gear_dur, spare_ammo, drops는 함께 있어야 함" % id)
		if en.get("drops", {}).values().any(func(p): return float(p) > 1.0):
			e.append("enemies/%s: drops는 0~1" % id)
		if en.has("gear_dur") and float(en.gear_dur[1]) > 1.0:
			e.append("enemies/%s: gear_dur는 0~1" % id)
		if not en.behavior in EnemyAI.BEHAVIORS:
			e.append("enemies/%s: behavior는 %s 중 하나" % [id, EnemyAI.BEHAVIORS])
		for k in en.get("callouts", {}):
			if en.callouts[k].is_empty():
				e.append("enemies/%s: callouts.%s 비어 있음" % [id, k])
		if not resource_exists.call(str(en.get("skin", ""))):
			e.append("enemies/%s: skin 파일 없음 '%s'" % [id, en.get("skin")])

	var max_vision := 1.0  # 가장 어려운 난이도의 적 시야 배율로 시작 안전 거리를 검사한다
	var diffs: Dictionary = db.get("difficulty", {})
	if not diffs.has("normal") or not diffs.get("custom", {}).has_all(["range", "mine"]):
		e.append("difficulty: 'normal'과 range·mine이 있는 'custom'이 있어야 함")
	for k in diffs.get("custom", {}).get("mine", []):
		if not db.stats.has(k):
			e.append("difficulty: mine '%s'이 stats에 없음" % k)
	for id in diffs:
		max_vision = maxf(max_vision, float(diffs[id].get("enemy_vision", 1)))  # 직접 설정의 비율은 넣지 않는다: 아주 높이면 시작하자마자 들키는 것도 고른 사람의 뜻이다
	var light: Dictionary = db.rules.light
	if float(light.working) > 1.0 or light.under.values().any(func(v): return float(v) > 1.0):
		e.append("rules: light.working과 light.under의 값은 1 이하")
	var conds: Dictionary = db.get("conditions", {})
	for k in ["from", "weight"]:
		if not conds.values().any(func(c): return c.has(k)):
			e.append("conditions: %s가 있는 항목이 하나는 있어야 함" % k)
	for id in conds:
		if conds[id].has("from") == conds[id].has("weight"):
			e.append("conditions/%s: from(시간대)과 weight(날씨) 중 하나만" % id)
		if float(conds[id].get("enemy_vision", 1)) > 1.0:
			e.append("conditions/%s: enemy_vision은 1 이하 (시작 안전 거리가 깨짐)" % id)
	for id in db.maps:
		var m: Dictionary = db.maps[id]
		if m.has("vault"):
			_ref(e, items, "maps/%s: vault.key" % id, m.vault.get("key"), "key")
			if not db.loot_tables.has(m.vault.get("table")):
				e.append("maps/%s: vault.table '%s' 없음" % [id, m.vault.get("table")])
		for t in m.get("crate_tables", []):
			if not db.loot_tables.has(t):
				e.append("maps/%s: crate_tables '%s' 없음" % [id, t])
		for en in m.get("enemies", []):
			if not db.enemies.has(en):
				e.append("maps/%s: enemies '%s' 없음" % [id, en])
		for n in m.get("npcs", []):
			if not db.npcs.has(n):
				e.append("maps/%s: npcs '%s' 없음" % [id, n])
		if m.has("site"):
			if not db.sites.has(m.site):
				e.append("maps/%s: site '%s' 없음" % [id, m.site])
		else:
			var lacks := RANDOM_MAP.filter(func(k): return not m.has(k))
			if not lacks.is_empty():
				e.append("maps/%s: site가 없으면 %s가 있어야 함" % [id, lacks])
				continue
			if int(m.large.length[0]) < 28 or int(m.large.floors) < 2:
				e.append("maps/%s: large.length는 28 이상, large.floors는 2 이상" % id)
			if int(m.large.length[1]) + 8 > int(m.size[0]):
				e.append("maps/%s: large.length가 지도보다 길다" % id)
			if m.size[0] < 24 or m.size[1] < 24:
				e.append("maps/%s: size는 [가로, 세로] 24 이상" % id)
		if m.has("under"):
			if int(m.under.stairs[0]) < 1 or int(m.under.stairs[1]) > 3:
				e.append("maps/%s: under.stairs는 1~3" % id)
			if int(m.size[0]) < 84 or int(m.size[1]) < 68:
				e.append("maps/%s: under가 있는 지도의 size는 84×68 이상" % id)
			if m.under.get("crate_tables", []).is_empty():
				e.append("maps/%s: under.crate_tables 비어 있음" % id)
			for t in m.under.get("crate_tables", []):
				if not db.loot_tables.has(t):
					e.append("maps/%s: under.crate_tables '%s' 없음" % [id, t])
		for en in m.get("enemies", []):
			if db.enemies.has(en) and float(db.enemies[en].get("vision_range", 0)) * max_vision >= float(m.get("spawn_safe_radius", 0)):
				e.append("maps/%s: spawn_safe_radius가 '%s'의 시야보다 작아 시작하자마자 발견됨" % [id, en])
		if m.get("crate_tables", [""]).is_empty() or m.get("enemies", []).is_empty():
			e.append("maps/%s: crate_tables/enemies 비어 있음" % id)

	for id in db.sites:
		_validate_site(e, id, db.sites[id], db.loot_tables)
		for p in db.sites[id].get("props", []):
			if not db.props.has(p.kind):
				e.append("sites/%s: props의 kind '%s' 없음" % [id, p.kind])
		for b in db.sites[id].buildings.map(func(o): return o.parts).reduce(func(all, p): return all + p, []).map(func(o): return o.plan).reduce(func(all, p): return all + p, []) \
				+ db.sites[id].get("under", {}).get("levels", []).reduce(func(all, l): return all + [l] + l.bunkers.map(func(u): return u.plan), []):
			for r in b.get("rooms", []):
				if Furnish.role(db.room_sets, r.name).is_empty():
					e.append("sites/%s: 방 '%s'에 맞는 room_sets 항목 없음" % [id, r.name])
		for h in db.sites[id].get("heaps", []).reduce(func(all, l): return all + l, []):
			if not db.furniture.has(h.piece) or db.furniture[h.piece].has("tall"):
				e.append("sites/%s: heaps의 '%s'는 낮은 가구가 아님" % [id, h.piece])
	for id in db.room_sets:
		var s: Dictionary = db.room_sets[id]
		for piece in s.wall.map(func(w): return w.piece) + ([s.table] if s.has("table") else []):
			if not db.furniture.has(piece):
				e.append("room_sets/%s: 가구 '%s' 없음" % [id, piece])
		if db.furniture.get(s.get("table", ""), {}).has("tall") or not s.get("floor", "terrazzo") in Furnish.FLOORS:
			e.append("room_sets/%s: table은 낮은 가구, floor는 %s 가운데 하나" % [id, Furnish.FLOORS])
		if s.has("table") and int(db.furniture.get(s.table, {}).get("long", 1)) > 1 and not db.furniture[s.table].has("tail"):
			e.append("room_sets/%s: 두 칸짜리 table '%s'에 tail이 없음" % [id, s.table])
	for id in db.furniture:
		if db.furniture[id].has("tall") == db.props.has(db.furniture[id].get("kind", "")):
			e.append("furniture/%s: 낮은 것만 props의 kind가 있어야 함" % id)
		var tail: Dictionary = db.furniture.get(db.furniture[id].get("tail", id), {})
		if not int(db.furniture[id].long) in [1, 2] or tail.is_empty() or (db.furniture[id].has("tail") and (tail.has("tall") or int(tail.long) != 1)):
			e.append("furniture/%s: long은 1이나 2, tail은 낮은 한 칸짜리" % id)
	for id in Props.KINDS:
		if not db.props.has(id):
			e.append("props: '%s' 없음" % id)
	for id in db.props:
		var m: Dictionary = db.props[id]
		if m.has("pen") != m.has("keep") or float(m.get("keep", 1.0)) > 1.0:
			e.append("props/%s: pen과 keep은 함께 있어야 하고 keep은 1 이하" % id)

	for id in db.get("npcs", {}):
		if not resource_exists.call(db.npcs[id].skin):
			e.append("npcs/%s: skin 파일 없음 '%s'" % [id, db.npcs[id].skin])
		if db.npcs[id].lines.is_empty():
			e.append("npcs/%s: lines 비어 있음" % id)

	for id in db.get("allies", {}):
		var a: Dictionary = db.allies[id]
		if not resource_exists.call(a.skin):
			e.append("allies/%s: skin 파일 없음 '%s'" % [id, a.skin])
		_ref(e, items, "allies/%s: weapon" % id, a.weapon, "weapon")
		for k in ["helmet", "armor", "bag"]:
			_ref(e, items, "allies/%s: %s" % [id, k], a[k], k)
		_ref(e, items, "allies/%s: med" % id, a.med, "consumable")
		for m in a.mods:
			_ref(e, items, "allies/%s: mods" % id, m, "mod")
		if items.get(a.weapon, {}).get("weapon", {}).get("class") == "melee":
			e.append("allies/%s: weapon은 총" % id)
		if a.lines.values().any(func(l): return l.is_empty()):
			e.append("allies/%s: lines에 빈 목록" % id)

	var rules: Dictionary = db.rules
	var ctl: Dictionary = rules.controls
	if not (ctl.move_dead < ctl.walk_zone and ctl.walk_zone < ctl.sprint_zone and ctl.sprint_zone <= 1.0):
		e.append("rules: controls는 move_dead < walk_zone < sprint_zone <= 1")
	if ctl.aim_dead >= 1.0:
		e.append("rules: controls.aim_dead는 1 미만")
	if rules.player.radius > EnemyAI.RADIUS:
		e.append("rules: player.radius는 %.2f 이하 (더 크면 문을 지나가지 못함)" % EnemyAI.RADIUS)
	if rules.vision.near_radius >= rules.vision.range or rules.vision.deg > 360:
		e.append("rules: vision은 near_radius < range, deg <= 360")
	if int(rules.get("quick_slots", 0)) != QUICK_SLOTS:
		e.append("rules: quick_slots는 %d (조작키 quick1~%d)" % [QUICK_SLOTS, QUICK_SLOTS])
	for entry in rules.get("starter_kit", []):
		_ref(e, items, "rules: starter_kit", entry.get("id"))
	for slot in rules.get("equipment_slots", {}):
		if not rules.equipment_slots[slot] in CATEGORIES:
			e.append("rules: equipment_slots.%s 카테고리 오류" % slot)

	_validate_rig(e, db.rig)
	_validate_base(e, db)
	_validate_quests(e, db)
	_validate_facilities(e, db)
	_validate_skills(e, db)
	_validate_recipes(e, db)
	_validate_levels(e, db)
	return e


## 드론이 맵 m의 가장 높은 지붕을 넘는 고도
static func _tallest(db: Dictionary, m: Dictionary) -> float:
	var out := Drone.over_roof(int(m.get("large", {}).get("floors", 1)))
	for b in db.sites.get(m.site, {}).get("buildings", []) if m.has("site") else []:
		for p in b.parts:
			out = maxf(out, Drone.over_roof(int(p.get("high", p.floors))) + MapGen.ridge(Rect2i(0, 0, int(p.area[2]), int(p.area[3])), p.get("roof", "")))
	return out


static func _validate_site(e: PackedStringArray, id: String, site: Dictionary, loot: Dictionary) -> void:
	var land := Rect2i(1, 1, int(site.size[0]) - 2, int(site.size[1]) - 2)
	if site.exits.size() < 4 or site.exits.any(func(c): return not land.has_point(Vector2i(int(c[0]), int(c[1])))):
		e.append("sites/%s: exits는 지도 안에 4곳 이상" % id)
	if site.buildings.is_empty():
		e.append("sites/%s: buildings 비어 있음" % id)
	for line in site.roads.map(func(r): return r.points) + site.rails + site.paths:
		if line.size() < 2:
			e.append("sites/%s: 길과 철길은 점이 2개 이상 %s" % [id, line])
	for line in site.get("fences", []):
		if line.size() < 2 or line.any(func(p): return not land.has_point(Vector2i(int(p[0]), int(p[1])))):
			e.append("sites/%s: 담은 지도 안의 점 2개 이상 %s" % [id, line])
	for area in site.yards.map(func(y): return y.area) + site.lawns + site.groves:
		if area.size() < 3:
			e.append("sites/%s: 마당, 잔디밭, 숲은 점이 3개 이상 %s" % [id, area])
	var parts: Array[Rect2i] = []
	for b in site.buildings:
		if b.parts.is_empty():
			e.append("sites/%s: '%s'의 parts 비어 있음" % [id, b.name])
		for p in b.parts:
			var r := Rect2i(int(b.at[0] + p.area[0]), int(b.at[1] + p.area[1]), int(p.area[2]), int(p.area[3]))
			if r.size.x < MapGen.BAY or r.size.y < MapGen.BAY or r.size.x % MapGen.BAY or r.size.y % MapGen.BAY:
				e.append("sites/%s: '%s'의 가로와 세로는 %d의 배수" % [id, b.name, MapGen.BAY])
			if not land.encloses(r) or parts.any(func(o): return o.intersects(r)):
				e.append("sites/%s: '%s'이 지도를 벗어나거나 다른 건물과 겹침 %s" % [id, b.name, r])
			parts.append(r)
			_validate_plan(e, "sites/%s: '%s'" % [id, p.get("name", b.name)], p, r.size, loot)
	var placed: Array[Rect2i] = []
	for p in site.get("props", []):
		var r := Rect2i(int(p.area[0]), int(p.area[1]), int(p.area[2]), int(p.area[3]))
		if not r.has_area() or not land.encloses(r) or (parts + placed).any(func(o): return o.grow(1).intersects(r)):
			e.append("sites/%s: props가 지도를 벗어나거나 건물이나 다른 props에 붙음 %s" % [id, r])
		placed.append(r)
	if site.has("under"):
		_validate_under(e, "sites/%s: under" % id, site.under, land, site.buildings, parts, loot)


## 지하: 층마다 복도, 시설, 방이 겹치지 않고, 계단은 시설의 빈자리에 서거나 그 아래에서 복도가 시작한다. 1층에서 내려가는 계단은 건물 1층의 빈자리에 선다. parts: 땅 위 건물의 부분들이 놓인 자리
static func _validate_under(e: PackedStringArray, who: String, under: Dictionary, land: Rect2i, buildings: Array, parts: Array[Rect2i], loot: Dictionary) -> void:
	var area := func(a) -> Rect2i: return Rect2i(int(a[0]), int(a[1]), int(a[2]), int(a[3]))
	var ground := []  # parts와 같은 차례
	for b in buildings:
		ground.append_array(b.parts)
	var stairs: Array = under.stairs.map(func(s): return {"rect": Rect2i(Vector2i(int(s.at[0]), int(s.at[1])), MapGen.WELL), "top": int(s.top), "deep": int(s.deep)})
	for s in stairs:
		if s.top >= s.deep or s.deep > under.levels.size():
			e.append("%s의 계단 %s은 top < deep, deep은 지하 층수까지" % [who, s.rect.position])
		if s.top > 0:
			continue
		var k := parts.find_custom(func(o): return o.encloses(s.rect))
		var first: Dictionary = {} if k < 0 else ground[k].plan[ground[k].plan.find_custom(func(f): return 1.0 in f.floors)]
		var full: Array = [] if k < 0 else first.get("rooms", []).map(func(q): return q.area) + first.get("racks", []) + first.get("tables", []) + ground[k].get("stairs", []).map(func(q): return [q[0], q[1], MapGen.WELL.x, MapGen.WELL.y])
		if k < 0 or full.any(func(a): return Rect2i(parts[k].position + area.call(a).position, area.call(a).size).intersects(s.rect)):
			e.append("%s의 계단 %s 위에 건물 1층의 빈자리(4×5칸)가 없음" % [who, s.rect.position])
	for h in under.hatches:
		var top := Rect2i(Vector2i(int(h[0]), int(h[1])), MapGen.HATCH)
		if not land.encloses(top) or parts.any(func(o): return o.grow(1).intersects(top)):
			e.append("%s의 입구가 지도를 벗어나거나 건물에 붙음 %s" % [who, top.position])
		stairs.append({"rect": Rect2i(top.position, MapGen.WELL), "top": 0, "deep": 1})
	for i in under.levels.size():
		var level: Dictionary = under.levels[i]
		var at := "%s의 지하 %d층" % [who, i + 1]
		var halls: Array = level.halls.map(area)
		var taken := halls.duplicate()
		if halls.any(func(r): return not land.encloses(r)):
			e.append("%s의 halls가 지도를 벗어남" % at)
		var wells: Array = stairs.filter(func(s): return s.top <= i + 1 and s.deep > i).map(func(s): return s.rect)
		for b in level.bunkers:
			var r: Rect2i = area.call(b.area)
			var inside := wells.filter(func(w): return r.encloses(w))
			if not land.encloses(r) or taken.any(func(o): return o.intersects(r)):
				e.append("%s의 '%s'이 지도를 벗어나거나 다른 방·복도·계단과 겹침 %s" % [at, b.name, r])
			taken.append(r)
			_validate_plan(e, "%s의 '%s'" % [at, b.name], {"floors": 1.0, "doors": b.doors, "stairs": inside.map(func(w): return [w.position.x - r.position.x, w.position.y - r.position.y]), "plan": [b.plan.merged({"floors": [1.0]})]}, r.size, loot)
			wells = wells.filter(func(w): return not w in inside)
		for w in wells:
			if taken.any(func(o): return o.intersects(w)):
				e.append("%s의 계단 %s이 방이나 복도와 겹침" % [at, w.position])
			if not halls.any(func(r): return r.position.y == w.end.y and r.position.x <= w.position.x and r.end.x >= w.end.x):
				e.append("%s의 계단 %s 아래(y = %d)에서 시작하는 복도가 없음" % [at, w.position, w.end.y])
			if level.get("tables", []).any(func(a): return area.call(a).intersects(Rect2i(w.position.x, w.end.y, w.size.x, 1))):
				e.append("%s의 계단 %s 앞을 적재물이 막음" % [at, w.position])
			taken.append(w)
		for r in level.rooms:
			var q: Rect2i = area.call(r.area)
			if not land.encloses(q) or taken.any(func(o): return o.intersects(q)):
				e.append("%s의 방 '%s'이 지도를 벗어나거나 다른 방·복도·계단과 겹침 %s" % [at, r.name, q])
			taken.append(q)
			_validate_doors(e, "%s의 방 '%s'" % [at, r.name], r.doors, q.size)
			if not loot.has(r.loot):
				e.append("%s: loot '%s' 없음" % [at, r.loot])
		var box := Rect2i(int(level.breaker[0]), int(level.breaker[1]), 1, 1)
		if not (halls + level.rooms.map(func(r): return area.call(r.area)) + level.bunkers.map(func(b): return area.call(b.area))).any(func(r): return r.encloses(box)) or level.get("tables", []).any(func(a): return area.call(a).intersects(box)):
			e.append("%s의 breaker가 방이나 통로 밖이거나 적재물 위에 있음 %s" % [at, box.position])


## 건물의 한 부분(크기 size)의 출입구, 계단, 층마다의 방
static func _validate_plan(e: PackedStringArray, who: String, p: Dictionary, size: Vector2i, loot: Dictionary) -> void:
	_validate_doors(e, who, p.doors, size)
	var box := Rect2i(Vector2i.ZERO, size)
	var wells: Array = p.get("stairs", []).map(func(s): return Rect2i(Vector2i(int(s[0]), int(s[1])), MapGen.WELL))
	if wells.any(func(w): return not box.encloses(w)):
		e.append("%s의 stairs(4×5칸)가 건물을 벗어남" % who)
	var roof: String = p.get("roof", "")
	if not roof in ["", "deck", "gable", "pyramid"]:
		e.append("%s의 roof는 deck, gable, pyramid 중 하나" % who)
	if p.has("floor") and not p.floor in Furnish.FLOORS:
		e.append("%s의 floor는 바닥재(%s) 중 하나" % [who, ", ".join(Furnish.FLOORS)])
	if p.has("high") and (int(p.high) < int(p.floors) or roof == "deck"):
		e.append("%s의 high(벽의 높이)는 floors 이상이고 옥상이 없을 때만" % who)
	if (int(p.floors) > 1 or roof == "deck") and wells.is_empty():
		e.append("%s은 위층이나 옥상이 있는데 stairs가 없음" % who)
	var stories := []
	for f in p.plan:
		stories.append_array(f.floors)
		var taken: Array = wells.duplicate()
		for r in f.get("rooms", []):
			var area := Rect2i(int(r.area[0]), int(r.area[1]), int(r.area[2]), int(r.area[3]))
			if not area.has_area() or not box.encloses(area) or taken.any(func(o): return o.intersects(area)):
				e.append("%s의 방 '%s'이 건물을 벗어나거나 다른 방·계단과 겹침 %s" % [who, r.name, area])
			taken.append(area)
			_validate_doors(e, "%s의 방 '%s'" % [who, r.name], r.doors, area.size)
		for a in f.get("racks", []) + f.get("tables", []):
			var area := Rect2i(int(a[0]), int(a[1]), int(a[2]), int(a[3]))
			if not area.has_area() or not box.encloses(area) or wells.any(func(w): return w.intersects(area)):
				e.append("%s의 racks/tables가 건물을 벗어나거나 계단과 겹침 %s" % [who, area])
		for zone in [f] + f.get("rooms", []):
			if zone.has("loot") and not loot.has(zone.loot):
				e.append("%s: loot '%s' 없음" % [who, zone.loot])
	stories.sort()
	if roof == "deck":  # 옥상은 적지 않아도 된다
		stories.erase(p.floors + 1.0)
	if stories != range(1, int(p.floors) + 1).map(func(i): return float(i)):
		e.append("%s의 plan은 1~%d층을 한 번씩 다뤄야 함 %s" % [who, int(p.floors), stories])


static func _validate_doors(e: PackedStringArray, who: String, doors: Array, size: Vector2i) -> void:
	for d in doors:
		if not SiteMap.SIDE.has(d.side):
			e.append("%s의 doors.side는 N, S, W, E 중 하나" % who)
		elif int(d.count) * int(d.width) > (size.x if d.side in ["N", "S"] else size.y):
			e.append("%s의 %s쪽 출입구가 벽보다 넓음" % [who, d.side])
		elif d.has("at") and (int(d.count) != 1 or int(d.at) + int(d.width) > (size.x if d.side in ["N", "S"] else size.y)):
			e.append("%s의 %s쪽 출입구의 at은 count가 1이고 벽 안일 때만" % [who, d.side])


static func _validate_base(e: PackedStringArray, db: Dictionary) -> void:
	var base: Dictionary = db.base
	var owner := {}  # 칸 -> 방 id
	for r in base.rooms:
		for a in r.areas:
			for i in int(a[2]) * int(a[3]):
				var c := Vector2i(int(a[0]) + i % int(a[2]), int(a[1]) + i / int(a[2]))
				if owner.has(c):
					e.append("base: %s와 %s가 %s에서 겹침" % [owner[c], r.id, c])
					return
				owner[c] = r.id
	var spots: Array = [["spawn", base.spawn]] + base.npcs.map(func(n): return ["npcs %s" % n.id, n.cell])
	for s in base.stations + base.stairs:
		if s.has("page") and not s.page in BASE_PAGES:
			e.append("base: %s의 page는 %s 중 하나" % [s.name, BASE_PAGES])
		spots.append([s.name, s.area])
		spots.append([s.name, [s.area[0] + s.area[2] - 1, s.area[1] + s.area[3] - 1]])
	var out: Array = spots.filter(func(s): return not owner.has(Vector2i(int(s[1][0]), int(s[1][1]))))
	if not out.is_empty():
		e.append("base: 방 밖에 놓은 것 %s" % [out])
		return
	for n in base.npcs:
		if not db.npcs.has(n.id):
			e.append("base: npcs의 '%s' 없음" % n.id)
	if db.enemies.get(base.range.target, {}).get("behavior") != "dummy":
		e.append("base: range.target은 behavior가 dummy인 적")
	elif base.range.targets.any(func(t): return owner.get(Vector2i(int(t[0]), int(t[1]))) != base.range.room):
		e.append("base: range.targets는 range.room 안에")
	var cut := BaseMap.unreachable(BaseMap.build(db))
	if not cut.is_empty():
		e.append("base: 시작 위치에서 닿지 않는 시설 %s" % [cut])


static func _validate_quests(e: PackedStringArray, db: Dictionary) -> void:
	var quests: Dictionary = db.get("quests", {})
	for id in quests:
		var q: Dictionary = quests[id]
		var goal: Dictionary = q.goal
		if not goal.type in Quests.GOALS:
			e.append("quests/%s: goal.type은 %s 중 하나" % [id, Quests.GOALS])
			continue
		var table: Dictionary = {"collect": db.items, "kill": db.enemies, "extract": db.maps}[goal.type]
		if not table.has(goal.id):
			e.append("quests/%s: goal.id '%s' 없음" % [id, goal.id])
		for it in q.reward.get("items", []):
			_ref(e, db.items, "quests/%s: reward" % id, it.id)
		if q.has("requires") and not quests.has(q.requires):
			e.append("quests/%s: requires '%s' 없음" % [id, q.requires])


static func _validate_facilities(e: PackedStringArray, db: Dictionary) -> void:
	for id in db.get("facilities", {}):
		if db.facilities[id].levels.is_empty():
			e.append("facilities/%s: levels 비어 있음" % id)
		for lv in db.facilities[id].levels:
			for it in lv.items:
				_ref(e, db.items, "facilities/%s: items" % id, it.id)


static func _validate_skills(e: PackedStringArray, db: Dictionary) -> void:
	for id in db.stats:
		for path in db.stats[id].rules:
			var box = db.rules
			for k in path.split("."):
				box = box.get(k) if box is Dictionary else box[int(k)] if box is Array and k.is_valid_int() and int(k) < box.size() else null
			if not (box is float or box is int):
				e.append("stats/%s: rules의 '%s'은 수가 아니거나 없음" % [id, path])
	var ids := []
	for page in db.skills:
		var cols := {}  # 이 페이지의 스킬 id -> 열
		var spots := []
		for n in db.skills[page].nodes:
			if n.id in ids:
				e.append("skills/%s: 겹치는 id" % n.id)
			ids.append(n.id)
			if [n.col, n.row] in spots or int(n.row) > SKILL_ROWS:
				e.append("skills/%s: 자리(col, row)가 겹치거나 row가 %d를 넘음" % [n.id, SKILL_ROWS])
			spots.append([n.col, n.row])
			if n.after.is_empty() != (int(n.col) == 1) or not n.after.all(func(a): return cols.get(a, INF) < n.col):
				e.append("skills/%s: after는 첫 열이면 비우고, 아니면 왼쪽 열에 먼저 적은 스킬" % n.id)
			cols[n.id] = n.col
			for k in n.effect:
				if not db.stats.has(k):
					e.append("skills/%s: effect '%s'이 stats에 없음" % [n.id, k])
			if n.effect.is_empty():
				e.append("skills/%s: effect 비어 있음" % n.id)


static func _validate_recipes(e: PackedStringArray, db: Dictionary) -> void:
	for id in db.get("recipes", {}):
		var r: Dictionary = db.recipes[id]
		_ref(e, db.items, "recipes/%s" % id, id)
		if r.items.is_empty():
			e.append("recipes/%s: 재료 items 비어 있음" % id)
		for it in r.items:
			_ref(e, db.items, "recipes/%s: items" % id, it.id)
			if it.id == id:
				e.append("recipes/%s: 재료는 자기 자신이 아니어야 함" % id)


## 레벨 표는 0에서 시작해 늘어나야 하고, 레벨 조건은 최고 레벨을 넘을 수 없다 (영영 못 만드는 것 방지)
static func _validate_levels(e: PackedStringArray, db: Dictionary) -> void:
	var levels: Array = db.rules.xp.levels
	if levels.is_empty() or levels[0] != 0.0:
		e.append("rules: xp.levels는 0부터 시작")
	for i in range(1, levels.size()):
		if levels[i] <= levels[i - 1]:
			e.append("rules: xp.levels는 점점 커져야 함")
	var costs := {}
	for id in db.recipes:
		costs["recipes/%s" % id] = db.recipes[id]
	for id in db.facilities:
		for i in db.facilities[id].levels.size():
			costs["facilities/%s %d단계" % [id, i + 1]] = db.facilities[id].levels[i]
	for page in db.skills:
		for n in db.skills[page].nodes:
			costs["skills/%s" % n.id] = n
	for where in costs:
		if not int(costs[where].get("level", 1)) in range(1, levels.size() + 1):
			e.append("%s: level은 1~%d" % [where, levels.size()])


static func _validate_rig(e: PackedStringArray, rig: Dictionary) -> void:
	var size := int(rig.texture_size)
	var ids: Array = rig.parts.map(func(p): return p.id)
	for want in PART_IDS:
		if not want in ids:
			e.append("character_rig: 파츠 '%s' 없음" % want)
	for p in rig.parts:
		if p.parent != "" and not p.parent in ids:
			e.append("character_rig/%s: parent '%s' 없음" % [p.id, p.parent])
		for key in ["uv", "outer_uv"]:
			# 박스 전개도 폭 = 2*(w+d), 높이 = d+h
			if p[key][0] + 2 * (p.size[0] + p.size[2]) > size or p[key][1] + p.size[2] + p.size[1] > size:
				e.append("character_rig/%s: %s가 %dx%d 텍스처를 벗어남" % [p.id, key, size, size])
	for sk in rig.sockets:
		if not sk.part in ids:
			e.append("character_rig: 소켓 '%s'의 part 없음" % sk.id)


static func _ref(e: PackedStringArray, items: Dictionary, where: String, id, category := "") -> void:
	if not items.has(id):
		e.append("%s: 아이템 '%s' 없음" % [where, id])
	elif category != "" and items[id].category != category:
		e.append("%s: '%s'는 %s가 아님" % [where, id, category])
