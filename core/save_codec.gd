## 세이브 JSON <-> 프로필 변환.
## 데이터(아이템 표)가 바뀌어도 옛 세이브가 깨지지 않도록 불러올 때 정리(sanitize)한다.
extends RefCounted

const Inventory = preload("res://core/inventory.gd")
const Loadout = preload("res://core/loadout.gd")
const Skills = preload("res://core/skills.gd")
const Weather = preload("res://core/weather.gd")


static func new_profile(db: Dictionary) -> Dictionary:
	var equipment := {}
	for slot in db.rules.equipment_slots:
		equipment[slot] = null
	return {
		"version": int(db.rules.save_version),
		"credits": int(db.rules.start_credits),
		"xp": 0,
		"stash": [],
		"backpack": [],
		"pouch": [],
		"equipment": equipment,
		"quick": Loadout.quick({}, db),
		"raid": null,
		"traders": {},
		"quests": {},
		"facilities": {},
		"skills": [],
		"ally": {"id": "", "rest": 0},  # 함께 갈 동료와, 다쳐서 쉴 판 수
		"sky": Weather.fresh(db),
		"stats": {"raids": 0, "extracted": 0, "died": 0},
	}


static func encode(profile: Dictionary) -> String:
	return JSON.stringify(profile, "\t")


## 결과: { ok, profile, warnings } 또는 { ok: false, reason }
static func decode(text: String, db: Dictionary) -> Dictionary:
	var json := JSON.new()
	var data = json.data if json.parse(text) == OK else null
	if typeof(data) != TYPE_DICTIONARY:
		return {"ok": false, "reason": "세이브 형식 오류"}
	var version := int(data.get("version", 0))
	if version > int(db.rules.save_version):
		return {"ok": false, "reason": "더 최신 버전의 세이브"}
	# 버전별 마이그레이션은 여기에 순서대로 추가한다 (현재 v1 하나).
	var warnings := PackedStringArray()
	var p := new_profile(db)  # 빠진 필드는 기본값으로 채워진다
	p.credits = maxi(0, int(data.get("credits", p.credits)))
	var loose := []  # 무기에서 떼어 낸, 더는 맞지 않는 부착물 -> 버리지 않고 창고로
	for c in ["stash", "backpack", "pouch"]:
		p[c] = _clean_stacks(data.get(c, []), db, warnings, loose)
	var eq = data.get("equipment", {})
	if typeof(eq) == TYPE_DICTIONARY:
		for slot in eq:
			var cleaned := _clean_stacks([eq[slot]] if eq[slot] != null else [], db, warnings, loose)
			if cleaned.is_empty():
				continue
			var to := _slot_for(p.equipment, db, slot, cleaned[0].id)
			if to != "":
				p.equipment[to] = cleaned[0]
			else:
				p.stash.append(cleaned[0])  # 슬롯 규칙이 바뀐 장착품은 버리지 않고 창고로
				warnings.append("장착 해제되어 창고로 이동: %s" % cleaned[0].id)
	p.stash.append_array(loose)
	if data.has("quick"):  # 퀵슬롯이 없던 세이브는 처음 지정으로 시작한다
		p.quick = Loadout.quick(data, db)
	var traders = data.get("traders", {})
	if typeof(traders) == TYPE_DICTIONARY:
		for tid in traders:
			var t = traders[tid]
			if not db.traders.has(tid) or typeof(t) != TYPE_DICTIONARY or typeof(t.get("bought")) != TYPE_DICTIONARY:
				continue
			var bought := {}
			for id in t.bought:
				if db.items.has(id):
					bought[id] = maxi(0, int(t.bought[id]))
			p.traders[tid] = {"period": int(t.get("period", 0)), "bought": bought}
	var quests = data.get("quests", {})
	if typeof(quests) == TYPE_DICTIONARY:
		for id in quests:
			var q = quests[id]
			if db.quests.has(id) and typeof(q) == TYPE_DICTIONARY and q.get("state") in ["active", "claimed"]:
				p.quests[id] = {"state": q.state, "progress": clampi(int(q.get("progress", 0)), 0, int(db.quests[id].goal.qty))}
	var facilities = data.get("facilities", {})
	if typeof(facilities) == TYPE_DICTIONARY:
		for id in facilities:
			if db.facilities.has(id):
				p.facilities[id] = clampi(int(facilities[id]), 0, db.facilities[id].levels.size())
	var skills = data.get("skills", [])
	if typeof(skills) == TYPE_ARRAY:  # 없어진 스킬은 버린다
		p.skills = Skills.all(db).map(func(n): return n.id).filter(func(id): return id in skills)
	var ally = data.get("ally", {})
	if typeof(ally) == TYPE_DICTIONARY:
		p.ally = {"id": ally.id if db.allies.has(ally.get("id")) else "", "rest": clampi(int(ally.get("rest", 0)), 0, 2)}
	p.sky = Weather.clean(data.get("sky"), db)
	var raid = data.get("raid")
	p.raid = raid if typeof(raid) == TYPE_DICTIONARY else null
	var stats = data.get("stats", {})
	if typeof(stats) == TYPE_DICTIONARY:
		for k in p.stats:
			p.stats[k] = int(stats.get(k, 0))
	# 경험치가 없던 0.17까지의 세이브는 지금까지의 생환과 끝낸 의뢰만큼 쳐 준다
	var earned := int(p.stats.extracted) * int(db.rules.xp.extract)
	for id in p.quests:
		if p.quests[id].state == "claimed":
			earned += int(db.quests[id].reward.get("xp", 0))
	p.xp = maxi(0, int(data.get("xp", earned)))
	return {"ok": true, "profile": p, "warnings": warnings}


## 원래 칸이 맞으면 그 칸, 아니면 맞는 빈 칸 (예: 근접 칸이 생기기 전 주무기 칸의 근접 무기 → 근접 칸). 없으면 ""
static func _slot_for(equipment: Dictionary, db: Dictionary, slot: String, id: String) -> String:
	if equipment.get(slot, 0) == null and Loadout.fits(db, slot, id):
		return slot
	for s in equipment:
		if equipment[s] == null and Loadout.fits(db, s, id):
			return s
	return ""


static func _clean_stacks(raw, db: Dictionary, warnings: PackedStringArray, loose: Array) -> Array:
	var out := []
	if typeof(raw) != TYPE_ARRAY:
		return out
	for s in raw:
		if typeof(s) != TYPE_DICTIONARY or not db.items.has(str(s.get("id", ""))):
			warnings.append("알 수 없는 아이템 제거: %s" % str(s))
			continue
		var stack := Inventory.new_stack(db.items, str(s.id), clampi(int(s.get("qty", 1)), 1, int(db.items[s.id].max_stack)))
		for left in ["dur", "charge"]:
			if stack.has(left):
				stack[left] = clampf(float(s.get(left, stack[left])), 0.0, stack[left])
		var mods = s.get("mods")
		if typeof(mods) == TYPE_DICTIONARY:
			var kept := {}
			for mod_slot in mods:
				var mid := str(mods[mod_slot])
				if not db.items.has(mid):
					warnings.append("알 수 없는 부착물 제거: %s" % mid)
				elif db.items[mid].has("mod") and db.items[mid].mod.slot == mod_slot and Loadout.mod_fits(db, stack.id, mid):
					kept[mod_slot] = mid
				else:
					loose.append(Inventory.new_stack(db.items, mid, 1))
					warnings.append("맞지 않는 부착물을 떼어 창고로: %s" % mid)
			if not kept.is_empty():
				stack.mods = kept
		out.append(stack)
	return out
