## 프로필의 창고·배낭·안전 주머니·장착 슬롯 연산.
## 모든 연산은 새 프로필을 만들고, 마지막에 용량 불변식 하나로만 검사한다.
## (연산별 예외 규칙을 늘리지 않아서 규칙끼리 서로 엮이지 않는다)
extends RefCounted

const Inventory = preload("res://core/inventory.gd")
const Facilities = preload("res://core/facilities.gd")

const CONTAINERS := ["stash", "backpack", "pouch", "loot", "mate"]  # loot: 레이드에서 열어 둔 상자, mate: 동료의 배낭 (bag.gd의 gear가 잠깐 넣어 준다)
const QUICK_CATEGORIES := ["consumable", "throw"]  # 퀵슬롯에 등록할 수 있는 물건
const MELEE_SLOT := "melee"


## 이 칸에 이 아이템을 장착할 수 있는지: 칸의 카테고리가 맞고, 근접 무기는 근접 칸에만, 총은 근접 칸 밖에만
static func fits(db: Dictionary, slot: String, id: String) -> bool:
	var def: Dictionary = db.items[id]
	if db.rules.equipment_slots.get(slot) != def.category:
		return false
	return not def.has("weapon") or (slot == MELEE_SLOT) == (def.weapon["class"] == "melee")


static func capacity(profile: Dictionary, db: Dictionary, container: String) -> int:
	match container:
		"stash":
			return Facilities.rule(profile, db, "stash_slots")
		"pouch":
			return Facilities.rule(profile, db, "safe_pouch_slots")
		"backpack":
			var bag = profile.equipment.get("bag")
			return 0 if bag == null else int(db.items[bag.id].bag.slots) + int(db.rules.me.bag_slots)
		"loot":
			return 1 << 20  # 상자에는 얼마든지 되돌려 놓는다
		"mate":
			return int(profile.mate_slots)
	return 0


static func _has(profile: Dictionary, container: String) -> bool:
	return container in CONTAINERS and profile.has(container)


## 자리(sel)에 있는 스택. 없으면 null
## sel: {src: 컨테이너, index} / {src: "slot", slot: 장비 칸} / {src: "mate_slot", slot: 동료의 장비 칸 (profile.mate_gear)}
static func at(profile: Dictionary, sel: Dictionary):
	var src: String = sel.get("src", "")
	if src == "slot":
		return profile.equipment.get(sel.slot)
	if src == "mate_slot":
		return profile.get("mate_gear", {}).get(sel.slot)
	var list: Array = profile[src] if _has(profile, src) else []
	if sel.get("index", -1) < 0 or sel.index >= list.size():
		return null
	return list[sel.index]


## 컨테이너 사이 이동 (스택 통째로).
static func move(profile: Dictionary, db: Dictionary, from: String, index: int, to: String) -> Dictionary:
	if not (_has(profile, from) and _has(profile, to)) or from == to:
		return _fail(profile, "잘못된 이동")
	var p := profile.duplicate(true)
	var taken := Inventory.take_at(p[from], index)
	if not taken.ok:
		return _fail(profile, taken.reason)
	p[from] = taken.stacks
	var added := Inventory.add(p[to], capacity(p, db, to), db.items, taken.stack)
	if not added.ok:
		return _fail(profile, added.reason)
	p[to] = added.stacks
	return _check(profile, p, db)


## 컨테이너의 아이템을 슬롯에 장착. 기존 장착품은 같은 컨테이너로 돌아간다.
static func equip(profile: Dictionary, db: Dictionary, from: String, index: int, slot: String) -> Dictionary:
	if not db.rules.equipment_slots.has(slot) or not _has(profile, from):
		return _fail(profile, "잘못된 슬롯")
	var p := profile.duplicate(true)
	var taken := Inventory.take_at(p[from], index)
	if not taken.ok:
		return _fail(profile, taken.reason)
	var stack: Dictionary = taken.stack
	if not fits(db, slot, stack.id):
		return _fail(profile, "이 슬롯에 장착할 수 없는 아이템")
	p[from] = taken.stacks
	var old = p.equipment.get(slot)
	p.equipment[slot] = stack
	if old != null:
		p[from].append(old)  # 방금 한 칸을 비웠으므로 같은 컨테이너에는 항상 들어간다
	return _check(profile, p, db, {"src": "slot", "slot": slot})


static func unequip(profile: Dictionary, db: Dictionary, slot: String, to: String) -> Dictionary:
	var item = profile.equipment.get(slot)
	if item == null or not _has(profile, to):
		return _fail(profile, "장착된 아이템 없음")
	var p := profile.duplicate(true)
	p.equipment[slot] = null
	var added := Inventory.add(p[to], capacity(p, db, to), db.items, item)
	if not added.ok:
		return _fail(profile, added.reason)
	p[to] = added.stacks
	return _check(profile, p, db)


static func mod_fits(db: Dictionary, weapon_id: String, mod_id: String) -> bool:
	var w = db.items[weapon_id].get("weapon")
	var m = db.items[mod_id].get("mod")
	return w != null and m != null and m.slot in w.get("mod_slots", []) and (w["class"] in m.fits or weapon_id in m.fits)


## 컨테이너의 부착물을 총(gun: at의 자리)에 단다. 같은 부착 칸에 있던 것은 그 컨테이너로 돌아간다.
static func attach(profile: Dictionary, db: Dictionary, from: String, index: int, gun: Dictionary) -> Dictionary:
	var p := profile.duplicate(true)
	var target = at(p, gun)
	if target == null or not _has(p, from) or index < 0 or index >= p[from].size():
		return _fail(profile, "총과 부착물을 먼저 고르세요")
	var id: String = p[from][index].id
	if not mod_fits(db, target.id, id):
		return _fail(profile, "이 무기에 맞지 않는 부착물")
	p[from].remove_at(index)
	var mods: Dictionary = target.get("mods", {})
	var old = mods.get(db.items[id].mod.slot)
	mods[db.items[id].mod.slot] = id
	target.mods = mods
	if old != null:
		p[from].append(Inventory.new_stack(db.items, old, 1))  # 방금 한 칸을 비웠으므로 항상 들어간다
	var sel := gun.duplicate()
	if gun.src == from and index < gun.index:
		sel.index -= 1  # 앞 칸이 빠져 총이 한 칸 당겨졌다
	return _check(profile, p, db, sel)


static func detach(profile: Dictionary, db: Dictionary, gun: Dictionary, mod_slot: String, to: String) -> Dictionary:
	var p := profile.duplicate(true)
	var target = at(p, gun)
	if target == null or not target.get("mods", {}).has(mod_slot) or not _has(p, to):
		return _fail(profile, "부착물 없음")
	var id: String = target.mods[mod_slot]
	target.mods.erase(mod_slot)
	if target.mods.is_empty():
		target.erase("mods")
	var added := Inventory.add(p[to], capacity(p, db, to), db.items, Inventory.new_stack(db.items, id, 1))
	if not added.ok:
		return _fail(profile, added.reason)
	p[to] = added.stacks
	return _check(profile, p, db, gun)


## 퀵슬롯에 등록한 아이템 id 목록 (빈 칸은 ""). 저장된 값이 없거나 틀리면 빈 칸으로 채운다
static func quick(profile: Dictionary, db: Dictionary) -> Array:
	var raw = profile.get("quick")
	var out := []
	for i in int(db.rules.quick_slots):
		var id := str(raw[i]) if typeof(raw) == TYPE_ARRAY and i < raw.size() else ""
		out.append(id if db.items.get(id, {}).get("category") in QUICK_CATEGORIES and not id in out else "")
	return out


## 퀵슬롯 i에 아이템 id를 등록한다 (""이면 비운다). 이미 다른 칸에 있으면 두 칸을 맞바꾼다
static func set_quick(profile: Dictionary, db: Dictionary, i: int, id: String) -> Dictionary:
	var list := quick(profile, db)
	if i < 0 or i >= list.size() or (id != "" and not db.items.get(id, {}).get("category") in QUICK_CATEGORIES):
		return _fail(profile, "퀵슬롯에는 의약품과 투척물만")
	var was := list.find(id)
	if id != "" and was >= 0:
		list[was] = list[i]
	list[i] = id
	var p := profile.duplicate(true)
	p.quick = list
	return _check(profile, p, db)


## 컨테이너 정리 (합치기 + 카테고리 순)
static func sort(profile: Dictionary, db: Dictionary, container: String, order: Array) -> Dictionary:
	if not _has(profile, container):
		return _fail(profile, "잘못된 컨테이너")
	var p := profile.duplicate(true)
	p[container] = Inventory.sorted(p[container], db.items, order)
	return _check(profile, p, db)


## 전체 보관: 배낭의 스택을 창고로. 창고가 차면 들어가는 것만 옮긴다.
static func store_all(profile: Dictionary, db: Dictionary) -> Dictionary:
	if profile.backpack.is_empty():
		return _fail(profile, "배낭이 비어 있습니다")
	var p := profile.duplicate(true)
	var left := []
	for s in p.backpack:
		var added := Inventory.add(p.stash, capacity(p, db, "stash"), db.items, s)
		if added.ok:
			p.stash = added.stacks
		else:
			left.append(s)
	if left.size() == p.backpack.size():
		return _fail(profile, "창고 공간 부족")
	p.backpack = left
	return _check(profile, p, db)


static func carry_weight(profile: Dictionary, db: Dictionary) -> float:
	var equipped: Array = profile.equipment.values().filter(func(s): return s != null)
	return Inventory.weight(equipped, db.items) \
		+ Inventory.weight(profile.backpack, db.items) \
		+ Inventory.weight(profile.pouch, db.items)


static func overweight(profile: Dictionary, db: Dictionary) -> bool:
	return carry_weight(profile, db) > float(db.rules.base_carry_weight)


## 이동 속도 배율: 과적이면 한 번에 느려지고, 무거운 방어구는 그 배율만큼 더 느려진다
static func speed_mult(profile: Dictionary, db: Dictionary) -> float:
	var mult := float(db.rules.overweight_speed_mult) if overweight(profile, db) else 1.0
	for s in profile.equipment.values():
		if s != null:
			mult *= float(db.items[s.id].get("armor", {}).get("speed_mult", 1.0))
	return mult


## 수리 키트나 배터리(kit_id)가 이 장비의 무엇을 어디까지 채우는지: [스택의 항목, 최댓값]. 종류가 다르면 []
static func _refill(db: Dictionary, gear, kit_id: String) -> Array:
	var tool = db.items[kit_id].get("tool")
	if tool == null or gear == null:
		return []
	var def: Dictionary = db.items[gear.id]
	if tool.repair == "battery":
		return ["charge", float(def.drone.battery_sec)] if def.has("drone") else []
	return ["dur", Inventory.max_durability(def)] if def.has(tool.repair) and gear.has("dur") else []


## 수리 키트나 배터리가 이 장비에 쓸모 있는지: 종류가 맞고 닳아 있어야 한다
static func kit_fits(db: Dictionary, gear, kit_id: String) -> bool:
	var fill := _refill(db, gear, kit_id)
	return not fill.is_empty() and float(gear[fill[0]]) < fill[1]


## 컨테이너의 수리 키트나 배터리 하나를 장착한 장비(slot)에 쓴다
static func use_kit(profile: Dictionary, db: Dictionary, from: String, index: int, slot: String) -> Dictionary:
	if not _has(profile, from) or index < 0 or index >= profile[from].size():
		return _fail(profile, "잘못된 칸")
	if not kit_fits(db, profile.equipment.get(slot), profile[from][index].id):
		return _fail(profile, "고칠 곳이 없는 장비")
	var p := profile.duplicate(true)
	var gear: Dictionary = p.equipment[slot]
	var fill := _refill(db, gear, p[from][index].id)
	gear[fill[0]] = minf(fill[1], float(gear[fill[0]]) + float(db.items[p[from][index].id].tool.amount))
	p[from][index].qty = int(p[from][index].qty) - 1
	if p[from][index].qty == 0:
		p[from].remove_at(index)
	return _check(profile, p, db)


## 크레딧이 기준 미만이고 무기가 하나도 없으면 기본 키트를 창고에 지급한다.
static func ensure_starter(profile: Dictionary, db: Dictionary) -> Dictionary:
	if int(profile.credits) >= int(db.rules.starter_kit_credit_threshold) or _has_weapon(profile, db):
		return {"ok": true, "profile": profile, "granted": false}
	var p := profile.duplicate(true)
	for entry in db.rules.starter_kit:
		var added := Inventory.add(p.stash, capacity(p, db, "stash"), db.items,
				Inventory.new_stack(db.items, entry.id, int(entry.qty)))
		if added.ok:
			p.stash = added.stacks
	return {"ok": true, "profile": p, "granted": true}


static func _has_weapon(profile: Dictionary, db: Dictionary) -> bool:
	var all: Array = profile.stash + profile.backpack + profile.pouch + profile.equipment.values()
	for s in all:
		if s != null and db.items[s.id].category == "weapon":
			return true
	return false


## 불변식: 연산 뒤 어떤 컨테이너도 용량을 넘어 '늘어나면' 안 된다.
## 데이터 변경으로 이미 넘쳐 있는 창고는 줄이는 연산만 허용해서 플레이가 막히지 않게 한다.
## sel: 다룬 물건이 지금 있는 자리 (화면이 이어서 고르고 있게)
static func _check(before: Dictionary, after: Dictionary, db: Dictionary, sel := {}) -> Dictionary:
	for c in CONTAINERS:
		if not after.has(c):  # 레이드 휴대품에는 창고가 없다
			continue
		var size: int = after[c].size()
		var cap_after := capacity(after, db, c)
		if size <= cap_after:
			continue
		var cap_before := capacity(before, db, c)
		if size > before[c].size() or cap_after < cap_before:
			var shrank: bool = c == "backpack" and cap_after < cap_before
			return _fail(before, "배낭을 먼저 비우세요" if shrank else "공간 부족")
	return {"ok": true, "profile": after} if sel.is_empty() else {"ok": true, "profile": after, "sel": sel}


static func _fail(profile: Dictionary, reason: String) -> Dictionary:
	return {"ok": false, "profile": profile, "reason": reason}
