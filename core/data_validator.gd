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
				if it.drone.alt_max < Drone.over_roof(int(m.large.floors)):
					e.append("items/%s: drone.alt_max는 %s의 가장 높은 지붕을 넘어야 함 (%.2f 이상)" % [id, m.id, Drone.over_roof(int(m.large.floors))])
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
		if int(m.large.length[0]) < 28 or int(m.large.floors) < 2:
			e.append("maps/%s: large.length는 28 이상, large.floors는 2 이상" % id)
		if int(m.large.length[1]) + 8 > int(m.size[0]):
			e.append("maps/%s: large.length가 지도보다 길다" % id)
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
		if m.size[0] < 24 or m.size[1] < 24:
			e.append("maps/%s: size는 [가로, 세로] 24 이상" % id)
		for en in m.get("enemies", []):
			if db.enemies.has(en) and float(db.enemies[en].get("vision_range", 0)) * max_vision >= float(m.get("spawn_safe_radius", 0)):
				e.append("maps/%s: spawn_safe_radius가 '%s'의 시야보다 작아 시작하자마자 발견됨" % [id, en])
		if m.get("crate_tables", []).is_empty() or m.get("enemies", []).is_empty():
			e.append("maps/%s: crate_tables/enemies 비어 있음" % id)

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
