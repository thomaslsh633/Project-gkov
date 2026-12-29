## 부팅 시 데이터 전체를 한 번에 검사한다.
## 잘못된 참조는 게임 도중이 아니라 시작할 때, 어느 파일의 무엇인지 메시지로 드러난다.
extends RefCounted

const BaseLayout = preload("res://core/base_layout.gd")
const Loadout = preload("res://core/loadout.gd")
const CATEGORIES := ["weapon", "mod", "ammo", "helmet", "armor", "bag", "consumable", "tool", "throw", "key", "loot"]
const WEAPON_CLASSES := ["melee", "pistol", "smg", "rifle", "dmr", "shotgun"]
const QUICK_SLOTS := 3  # 화면의 조작키 수와 같아야 한다 (touch_controls.gd의 quick1~3)
const MOD_SLOTS := ["scope", "muzzle", "grip", "stock", "tactical", "mag"]
## 카테고리마다 반드시 있어야 하는 블록과 필드 (상속 대신 조합)
const BLOCKS := {
	"weapon": ["weapon", ["class", "damage", "penetration", "rpm", "range"]],
	"helmet": ["armor", ["class", "durability"]],
	"armor": ["armor", ["class", "durability"]],
	"bag": ["bag", ["slots"]],
	"consumable": ["consumable", ["heal", "use_sec"]],
	"ammo": ["ammo", ["caliber"]],  # 선택: damage_mult, penetration(더함), armor_mult, speed_mult, bleed, pellets·damage(통째로 바꿈), spread_mult, range_mult
	"mod": ["mod", ["slot", "fits"]],  # 선택: spread_mult, mag_mult, reload_add, speed_mult, noise, laser, Combat.HANDLING_*
	"tool": ["tool", ["repair", "amount"]],
	"throw": ["throw", ["kind", "fuse_sec", "radius"]],  # frag: damage, penetration, bleed / smoke·lure: sec
}
const RULE_KEYS := ["save_version", "start_credits", "stash_slots", "safe_pouch_slots", "base_carry_weight",
	"overweight_speed_mult", "armor_block_mult", "armor_wear_per_damage", "sell_price_mult",
	"repair_price_mult", "weapon_wear_per_shot", "worn_spread_max", "bleed_dps",
	"starter_kit_credit_threshold", "starter_kit", "equipment_slots", "player", "headshot_chance",
	"interact_range", "extract_radius", "enemy_reaction_sec", "enemy_spread_mult", "controls", "vision", "noise", "lift", "mod_slots_by_rarity", "quick_slots", "start_quick", "xp"]
const PLAYER_KEYS := ["hp", "stamina", "move_speed", "walk_mult", "stamina_regen", "radius",
	"roll_sec", "roll_speed", "roll_stamina", "step_noise_range", "throw_range", "throw_speed"]
## 총기만 / 근접 무기만 있어야 하는 weapon 필드
const GUN_KEYS := ["mag_size", "reload_sec", "spread_deg", "ammo", "bullet_speed", "durability", "mod_slots"]
const MELEE_KEYS := ["arc_deg"]
const DIFFICULTY_KEYS := ["enemy_count", "enemy_hp", "enemy_damage", "enemy_vision", "enemy_hearing",
	"enemy_reaction", "enemy_spread", "enemy_bullet_speed"]
const CONTROL_KEYS := ["move_dead", "walk_zone", "aim_dead",
	"assist_deg", "focus_sec", "move_spread_mult", "still_spread_mult", "recoil_focus", "kick_spread", "kick_decay"]
const VISION_KEYS := ["range", "deg", "near_radius", "grass_mult"]
const NOISE_KEYS := ["walk", "step", "talk", "door", "shot"]  # 적이 내는 소리 (RaidSim.noise)
## 종류마다 더 있어야 하는 필드
const THROW_KINDS := {"frag": ["damage", "penetration"], "smoke": ["sec"], "lure": ["sec"]}
const CONDITION_KEYS := ["vision", "enemy_vision", "enemy_hearing", "light"]
const CALLOUTS := ["spot", "reload", "lost", "hear"]
const TRIGGERS := ["auto", "semi", "burst"]  # 연사: 누르고 있으면 계속 / 단발: 한 번 누를 때 한 발 / 점사: burst_count발씩, 누르고 있으면 묶음 반복
const PART_IDS := ["head", "body", "arm_r", "arm_l", "leg_r", "leg_l"]
## 거점 시설이 여는 화면 (title = 시작 화면으로, range = 사격장)
const BASE_PAGES := ["mod", "gear", "trader", "workbench", "quests", "facilities", "deploy", "title", "range"]
const QUEST_GOALS := ["collect", "kill", "extract"]
const FACILITY_EFFECTS := ["stash_slots", "safe_pouch_slots"]


## resource_exists: 스킨 id -> bool (스킨 파일 확인용, 테스트에서 바꿔 끼울 수 있다)
## 총의 부착 칸: 희귀도가 정한 수만큼, 칸마다 맞는 부착물이 하나 이상
static func _mod_slots(e: PackedStringArray, db: Dictionary, id: String) -> void:
	var slots: Array = db.items[id].weapon.get("mod_slots", [])
	var want := int(db.rules.get("mod_slots_by_rarity", [0, 0, 0, 0, 0])[clampi(int(db.items[id].get("rarity", 1)), 1, 5) - 1])
	if slots.size() != want or slots.any(func(s): return not s in MOD_SLOTS or slots.count(s) > 1):
		e.append("items/%s: weapon.mod_slots는 %s 중 서로 다른 %d개 (rules의 mod_slots_by_rarity)" % [id, MOD_SLOTS, want])
	for s in slots:
		if not db.items.values().any(func(m): return m.get("mod", {}).get("slot") == s and Loadout.mod_fits(db, id, m.id)):
			e.append("items/%s: '%s' 칸에 맞는 부착물이 없음" % [id, s])


static func validate(db: Dictionary, resource_exists: Callable) -> PackedStringArray:
	var e := PackedStringArray()
	var items: Dictionary = db.items

	for id in items:
		var it: Dictionary = items[id]
		for k in ["name", "desc", "category", "rarity", "weight", "price", "max_stack"]:
			if not it.has(k):
				e.append("items/%s: '%s' 없음" % [id, k])
		if not it.get("category") in CATEGORIES:
			e.append("items/%s: 알 수 없는 category '%s'" % [id, it.get("category")])
			continue
		if float(it.get("weight", 0)) < 0 or int(it.get("price", 0)) < 0 or int(it.get("max_stack", 0)) < 1:
			e.append("items/%s: weight/price/max_stack 범위 오류" % id)
		if not int(it.get("rarity", 1)) in range(1, 6):
			e.append("items/%s: rarity는 1~5" % id)
		if BLOCKS.has(it.category):
			var block: String = BLOCKS[it.category][0]
			if typeof(it.get(block)) != TYPE_DICTIONARY:
				e.append("items/%s: '%s' 블록 없음" % [id, block])
				continue
			for k in BLOCKS[it.category][1]:
				if not it[block].has(k):
					e.append("items/%s: %s.%s 없음" % [id, block, k])
			if (not it.category in ["consumable", "ammo", "tool", "throw"] or it[block].has("uses")) and int(it.max_stack) != 1:
				e.append("items/%s: 장착 아이템과 여러 번 쓰는 약은 max_stack 1" % id)
		if it.category == "tool" and not it.tool.get("repair") in ["weapon", "armor"]:
			e.append("items/%s: tool.repair는 weapon 또는 armor" % id)
		if it.category == "throw":
			for k in THROW_KINDS.get(it["throw"].get("kind"), ["kind(%s 중 하나)" % [THROW_KINDS.keys()]]):
				if not it["throw"].has(k):
					e.append("items/%s: throw.%s 없음" % [id, k])
			if float(it["throw"].get("radius", 0)) <= 0:
				e.append("items/%s: throw.radius는 0보다 커야 함" % id)
		if it.category == "mod":
			if not it.mod.get("slot") in MOD_SLOTS:
				e.append("items/%s: mod.slot은 %s 중 하나" % [id, MOD_SLOTS])
			for c in it.mod.get("fits", []):
				if not c in WEAPON_CLASSES and not items.get(c, {}).has("weapon"):
					e.append("items/%s: mod.fits의 '%s'는 없는 무기 종류나 무기" % [id, c])
		if it.category == "weapon" and it.has("weapon"):
			for k in (MELEE_KEYS if it.weapon.get("class") == "melee" else GUN_KEYS):
				if not it.weapon.has(k):
					e.append("items/%s: weapon.%s 없음" % [id, k])
			if it.weapon.get("class") != "melee":
				_ref(e, items, "items/%s: weapon.ammo" % id, it.weapon.get("ammo"), "ammo")
				_mod_slots(e, db, id)
			if int(it.weapon.get("pellets", 1)) < 1:
				e.append("items/%s: weapon.pellets는 1 이상" % id)
			if not it.weapon.get("class") in WEAPON_CLASSES:
				e.append("items/%s: weapon.class는 %s 중 하나" % [id, WEAPON_CLASSES])
			if not it.weapon.get("trigger", "auto") in TRIGGERS:
				e.append("items/%s: weapon.trigger는 %s 중 하나" % [id, TRIGGERS])
			if it.weapon.get("trigger") == "burst" and (int(it.weapon.get("burst_count", 0)) < 2 or float(it.weapon.get("burst_gap", 0)) <= 0):
				e.append("items/%s: 점사 무기는 burst_count >= 2, burst_gap > 0" % id)

	for id in db.traders:
		if int(db.traders[id].get("restock_raids", 0)) < 1:
			e.append("traders/%s: restock_raids는 1 이상" % id)
		for entry in db.traders[id].get("stock", []):
			if typeof(entry) != TYPE_DICTIONARY or int(entry.get("qty", 0)) < 1:
				e.append("traders/%s: stock 항목은 {id, qty>=1}" % id)
				continue
			_ref(e, items, "traders/%s: stock" % id, entry.id)

	for id in db.loot_tables:
		var t: Dictionary = db.loot_tables[id]
		if not _range_ok(t.get("rolls")):
			e.append("loot_tables/%s: rolls는 [최소, 최대]" % id)
		if t.get("entries", []).is_empty():
			e.append("loot_tables/%s: entries 비어 있음" % id)
		for en in t.get("entries", []):
			_ref(e, items, "loot_tables/%s: entries" % id, en.get("id"))
			if float(en.get("weight", 0)) <= 0 or not _range_ok(en.get("qty")):
				e.append("loot_tables/%s: %s weight/qty 오류" % [id, en.get("id")])

	for id in db.enemies:
		var en: Dictionary = db.enemies[id]
		_ref(e, items, "enemies/%s: weapon" % id, en.get("weapon"), "weapon")
		if items.has(en.get("weapon", "")) and items[en.weapon].get("weapon", {}).get("class") == "melee":
			e.append("enemies/%s: 적 무기는 총기만 (근접 AI 없음)" % id)
		if en.has("armor"):
			_ref(e, items, "enemies/%s: armor" % id, en.armor, "armor")
		if not db.loot_tables.has(en.get("drop_table")):
			e.append("enemies/%s: drop_table '%s' 없음" % [id, en.get("drop_table")])
		for k in en.get("callouts", {}):
			if not k in CALLOUTS or typeof(en.callouts[k]) != TYPE_ARRAY or en.callouts[k].is_empty():
				e.append("enemies/%s: callouts.%s는 %s 중 하나이고 빈 배열이 아니어야 함" % [id, k, CALLOUTS])
		if not resource_exists.call(str(en.get("skin", ""))):
			e.append("enemies/%s: skin 파일 없음 '%s'" % [id, en.get("skin")])

	var max_vision := 1.0  # 가장 어려운 난이도의 적 시야 배율로 시작 안전 거리를 검사한다
	var diffs: Dictionary = db.get("difficulty", {})
	if not diffs.has("normal"):
		e.append("difficulty: 'normal' 없음")
	for id in diffs:
		for k in DIFFICULTY_KEYS:
			if float(diffs[id].get(k, 0)) <= 0:
				e.append("difficulty/%s: %s 없음 또는 0 이하" % [id, k])
		max_vision = maxf(max_vision, float(diffs[id].get("enemy_vision", 1)))
		var limits: Dictionary = diffs[id].get("limits", {})  # 직접 설정: 배율마다 고를 수 있는 범위
		for k in limits:
			if not k in DIFFICULTY_KEYS or not _range_ok(limits[k]) or float(limits[k][0]) <= 0.0:
				e.append("difficulty/%s: limits.%s는 0보다 큰 [최소, 최대]" % [id, k])
			elif k == "enemy_vision":
				max_vision = maxf(max_vision, float(limits[k][1]))
	var conds: Dictionary = db.get("conditions", {})
	for id in conds:
		for k in CONDITION_KEYS:
			if float(conds[id].get(k, 0)) <= 0:
				e.append("conditions/%s: %s 없음 또는 0 이하" % [id, k])
		if float(conds[id].get("enemy_vision", 1)) > 1.0:
			e.append("conditions/%s: enemy_vision은 1 이하 (시작 안전 거리가 깨짐)" % id)
	for id in db.maps:
		var m: Dictionary = db.maps[id]
		if m.get("conditions", []).is_empty():
			e.append("maps/%s: conditions 비어 있음" % id)
		for c in m.get("conditions", []):
			if not conds.has(c):
				e.append("maps/%s: conditions '%s' 없음" % [id, c])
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
		for k in ["enemy_per_1000_cells", "buildings", "two_story", "crate_count", "fences", "cover", "grass"]:
			if not _range_ok(m.get(k)):
				e.append("maps/%s: %s는 [최소, 최대]" % [id, k])
		var large: Dictionary = m.get("large", {})
		if not _range_ok(large.get("count")) or not _range_ok(large.get("length")) or int(large.length[0]) < 28 or int(large.get("floors", 0)) < 2:
			e.append("maps/%s: large는 {count: [최소, 최대], floors: 2 이상, length: [28 이상, 최대]}" % id)
		elif typeof(m.get("size")) == TYPE_ARRAY and m.size.size() == 2 and int(large.length[1]) + 8 > int(m.size[0]):
			e.append("maps/%s: large.length가 지도보다 길다" % id)
		if m.has("under"):
			for k in ["stairs", "crates", "enemies"]:
				if not _range_ok(m.under.get(k)):
					e.append("maps/%s: under.%s는 [최소, 최대]" % [id, k])
			if _range_ok(m.under.get("stairs")) and (int(m.under.stairs[0]) < 1 or int(m.under.stairs[1]) > 3):
				e.append("maps/%s: under.stairs는 1~3" % id)
			if typeof(m.get("size")) == TYPE_ARRAY and m.size.size() == 2 and (int(m.size[0]) < 84 or int(m.size[1]) < 68):
				e.append("maps/%s: under가 있는 지도의 size는 84×68 이상" % id)
			if m.under.get("crate_tables", []).is_empty():
				e.append("maps/%s: under.crate_tables 비어 있음" % id)
			for t in m.under.get("crate_tables", []):
				if not db.loot_tables.has(t):
					e.append("maps/%s: under.crate_tables '%s' 없음" % [id, t])
		for k in ["time_limit_sec", "extract_hold_sec", "crate_search_sec", "body_search_sec", "spawn_safe_radius", "enemy_spacing"]:
			if float(m.get(k, 0)) <= 0:
				e.append("maps/%s: %s 없음 또는 0 이하" % [id, k])
		var size = m.get("size")
		if typeof(size) != TYPE_ARRAY or size.size() != 2 or size[0] < 24 or size[1] < 24:
			e.append("maps/%s: size는 [가로, 세로] 24 이상" % id)
		for en in m.get("enemies", []):
			if db.enemies.has(en) and float(db.enemies[en].get("vision_range", 0)) * max_vision >= float(m.get("spawn_safe_radius", 0)):
				e.append("maps/%s: spawn_safe_radius가 '%s'의 시야보다 작아 시작하자마자 발견됨" % [id, en])
		if m.get("crate_tables", []).is_empty() or m.get("enemies", []).is_empty():
			e.append("maps/%s: crate_tables/enemies 비어 있음" % id)

	var rules: Dictionary = db.rules
	for k in RULE_KEYS:
		if not rules.has(k):
			e.append("rules: '%s' 없음" % k)
	for k in PLAYER_KEYS:
		if not rules.get("player", {}).has(k):
			e.append("rules: player.%s 없음" % k)
	var ctl: Dictionary = rules.get("controls", {})
	for k in CONTROL_KEYS:
		if not ctl.has(k):
			e.append("rules: controls.%s 없음" % k)
	if ctl.has_all(["move_dead", "walk_zone"]) and not (0.0 <= float(ctl.move_dead) and ctl.move_dead < ctl.walk_zone and ctl.walk_zone < 1.0):
		e.append("rules: controls는 0 <= move_dead < walk_zone < 1")
	if ctl.has("aim_dead") and not (0.0 <= float(ctl.aim_dead) and ctl.aim_dead < 1.0):
		e.append("rules: controls는 0 <= aim_dead < 1")
	var vis: Dictionary = rules.get("vision", {})
	for k in VISION_KEYS:
		if not vis.has(k):
			e.append("rules: vision.%s 없음" % k)
	if vis.has_all(VISION_KEYS) and not (0.0 < float(vis.near_radius) and vis.near_radius < vis.range and 0.0 < float(vis.deg) and vis.deg <= 360):
		e.append("rules: vision은 0 < near_radius < range, 0 < deg <= 360")
	for k in NOISE_KEYS:
		if float(rules.get("noise", {}).get(k, 0)) <= 0:
			e.append("rules: noise.%s 없음 또는 0 이하" % k)
	var by_rarity = rules.get("mod_slots_by_rarity")
	if typeof(by_rarity) != TYPE_ARRAY or by_rarity.size() != 5:
		e.append("rules: mod_slots_by_rarity는 희귀도 1~5의 부착 칸 수")
	if int(rules.get("quick_slots", 0)) != QUICK_SLOTS:
		e.append("rules: quick_slots는 %d (조작키 quick1~%d)" % [QUICK_SLOTS, QUICK_SLOTS])
	for k in ["floor_sec", "door_sec"]:  # 한 층을 가는 시간, 문이 닫히는 시간
		if float(rules.get("lift", {}).get(k, 0)) <= 0:
			e.append("rules: lift.%s 없음 또는 0 이하" % k)
	for id in rules.get("start_quick", []):
		if not items.get(id, {}).get("category") in Loadout.QUICK_CATEGORIES:
			e.append("rules: start_quick의 '%s'는 의약품이나 투척물이 아님" % id)
	for entry in rules.get("starter_kit", []):
		_ref(e, items, "rules: starter_kit", entry.get("id"))
	for slot in rules.get("equipment_slots", {}):
		if not rules.equipment_slots[slot] in CATEGORIES:
			e.append("rules: equipment_slots.%s 카테고리 오류" % slot)

	_validate_rig(e, db.rig)
	_validate_base(e, db.get("base", {}))
	_validate_quests(e, db)
	_validate_facilities(e, db)
	_validate_recipes(e, db)
	_validate_levels(e, db)
	_validate_range(e, db)
	return e


static func _validate_base(e: PackedStringArray, base: Dictionary) -> void:
	var rows = base.get("layout")
	var stations = base.get("stations")
	if typeof(rows) != TYPE_ARRAY or rows.is_empty() or typeof(stations) != TYPE_DICTIONARY:
		e.append("base: layout(문자열 배열)과 stations 필요")
		return
	for k in ["interact_range", "move_speed"]:
		if float(base.get(k, 0)) <= 0:
			e.append("base: %s 없음 또는 0 이하" % k)
	var spawns := 0
	for r in rows:
		if typeof(r) != TYPE_STRING or r.length() != str(rows[0]).length():
			e.append("base: layout 줄 길이가 모두 같아야 함")
			return
		for ch in r:
			if ch == "P":
				spawns += 1
			elif not ch in ["#", ".", "|", "-", " "] and not stations.has(ch):
				e.append("base: '%s' 글자가 stations에 없음" % ch)
	if spawns != 1:
		e.append("base: 시작 위치 P는 정확히 하나")
		return
	for key in stations:
		if not stations[key].get("page") in BASE_PAGES:
			e.append("base: stations.%s.page는 %s 중 하나" % [key, BASE_PAGES])
	var cut := BaseLayout.unreachable(BaseLayout.parse(base))
	if not cut.is_empty():
		e.append("base: 시작 위치에서 닿지 않는 시설 %s" % [cut])


static func _validate_quests(e: PackedStringArray, db: Dictionary) -> void:
	var quests: Dictionary = db.get("quests", {})
	for id in quests:
		var q: Dictionary = quests[id]
		var goal = q.get("goal")
		if typeof(goal) != TYPE_DICTIONARY or not goal.get("type") in QUEST_GOALS or int(goal.get("qty", 0)) < 1:
			e.append("quests/%s: goal은 {type: %s, id, qty>=1}" % [id, QUEST_GOALS])
			continue
		var table: Dictionary = {"collect": db.items, "kill": db.enemies, "extract": db.maps}[goal.type]
		if not table.has(str(goal.get("id", ""))):
			e.append("quests/%s: goal.id '%s' 없음" % [id, goal.get("id")])
		for it in q.get("reward", {}).get("items", []):
			_ref(e, db.items, "quests/%s: reward" % id, it.get("id"))
		if q.has("requires") and not quests.has(q.requires):
			e.append("quests/%s: requires '%s' 없음" % [id, q.requires])


static func _validate_facilities(e: PackedStringArray, db: Dictionary) -> void:
	for id in db.get("facilities", {}):
		var levels = db.facilities[id].get("levels", [])
		if typeof(levels) != TYPE_ARRAY or levels.is_empty():
			e.append("facilities/%s: levels 비어 있음" % id)
			continue
		for lv in levels:
			if int(lv.get("credits", -1)) < 0 or typeof(lv.get("items")) != TYPE_ARRAY or typeof(lv.get("effect")) != TYPE_DICTIONARY:
				e.append("facilities/%s: 레벨은 {credits, items, effect}" % id)
				continue
			for it in lv.items:
				_ref(e, db.items, "facilities/%s: items" % id, it.get("id"))
			for k in lv.effect:
				if not k in FACILITY_EFFECTS:
					e.append("facilities/%s: 효과 '%s'는 %s 중 하나" % [id, k, FACILITY_EFFECTS])


static func _validate_recipes(e: PackedStringArray, db: Dictionary) -> void:
	for id in db.get("recipes", {}):
		var r: Dictionary = db.recipes[id]
		_ref(e, db.items, "recipes/%s" % id, id)
		if int(r.get("qty", 0)) < 1 or typeof(r.get("items")) != TYPE_ARRAY or r.items.is_empty():
			e.append("recipes/%s: qty(1 이상)와 재료 items 필요" % id)
			continue
		for it in r.items:
			_ref(e, db.items, "recipes/%s: items" % id, it.get("id"))
			if it.get("id") == id or int(it.get("qty", 0)) < 1:
				e.append("recipes/%s: 재료는 자기 자신이 아니고 qty 1 이상" % id)


## 레벨 표는 0에서 시작해 늘어나야 하고, 레벨 조건은 최고 레벨을 넘을 수 없다 (영영 못 만드는 것 방지)
static func _validate_levels(e: PackedStringArray, db: Dictionary) -> void:
	var levels: Array = db.rules.get("xp", {}).get("levels", [])
	if levels.is_empty() or float(levels[0]) != 0.0 or float(db.rules.xp.get("extract", -1)) < 0.0:
		e.append("rules: xp는 {extract: 0 이상, levels: [0, ...]}")
	for i in range(1, levels.size()):
		if float(levels[i]) <= float(levels[i - 1]):
			e.append("rules: xp.levels는 점점 커져야 함")
	var costs := {}
	for id in db.get("recipes", {}):
		costs["recipes/%s" % id] = db.recipes[id]
	for id in db.get("facilities", {}):
		for i in db.facilities[id].get("levels", []).size():
			costs["facilities/%s %d단계" % [id, i + 1]] = db.facilities[id].levels[i]
	for where in costs:
		if not int(costs[where].get("level", 1)) in range(1, levels.size() + 1):
			e.append("%s: level은 1~%d" % [where, levels.size()])


static func _validate_range(e: PackedStringArray, db: Dictionary) -> void:
	var r: Dictionary = db.get("range", {})
	if r.is_empty():
		return
	var text := "".join(r.get("layout", []))
	if text.count("P") != 1 or text.count("E") < 1 or text.count("T") < 1:
		e.append("range: layout에 P 하나, E와 T 하나 이상")
	var dummy: Dictionary = db.enemies.get(str(r.get("target", "")), {})
	if dummy.get("behavior") != "dummy":
		e.append("range: target은 behavior가 dummy인 적")
	for k in ["time_limit_sec", "extract_hold_sec", "crate_search_sec", "body_search_sec"]:
		if float(r.get(k, 0)) <= 0:
			e.append("range: %s 없음 또는 0 이하" % k)


static func _validate_rig(e: PackedStringArray, rig: Dictionary) -> void:
	var size := int(rig.get("texture_size", 0))
	if size <= 0 or float(rig.get("meters_per_texel", 0)) <= 0:
		e.append("character_rig: texture_size/meters_per_texel 오류")
		return
	var ids := []
	for p in rig.get("parts", []):
		ids.append(p.get("id"))
	for want in PART_IDS:
		if not want in ids:
			e.append("character_rig: 파츠 '%s' 없음" % want)
	for p in rig.get("parts", []):
		if p.get("parent", "") != "" and not p.parent in ids:
			e.append("character_rig/%s: parent '%s' 없음" % [p.get("id"), p.parent])
		var s: Array = p.get("size", [0, 0, 0])
		for key in ["uv", "outer_uv"]:
			var uv: Array = p.get(key, [-1, -1])
			# 박스 전개도 폭 = 2*(w+d), 높이 = d+h
			if uv[0] < 0 or uv[1] < 0 or uv[0] + 2 * (s[0] + s[2]) > size or uv[1] + s[2] + s[1] > size:
				e.append("character_rig/%s: %s가 %dx%d 텍스처를 벗어남" % [p.get("id"), key, size, size])
	for sk in rig.get("sockets", []):
		if not sk.get("part") in ids:
			e.append("character_rig: 소켓 '%s'의 part 없음" % sk.get("id"))


static func _ref(e: PackedStringArray, items: Dictionary, where: String, id, category := "") -> void:
	if not items.has(id):
		e.append("%s: 아이템 '%s' 없음" % [where, id])
	elif category != "" and items[id].category != category:
		e.append("%s: '%s'는 %s가 아님" % [where, id, category])


static func _range_ok(r) -> bool:
	return typeof(r) == TYPE_ARRAY and r.size() == 2 and float(r[0]) <= float(r[1]) and float(r[0]) >= 0
