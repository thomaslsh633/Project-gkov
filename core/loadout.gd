## 프로필의 창고·배낭·안전 주머니·장착 슬롯 연산.
## 모든 연산은 새 프로필을 만들고, 마지막에 용량 불변식 하나로만 검사한다.
## (연산별 예외 규칙을 늘리지 않아서 규칙끼리 서로 엮이지 않는다)
extends RefCounted

const Inventory = preload("res://core/inventory.gd")
const Facilities = preload("res://core/facilities.gd")

const CONTAINERS := ["stash", "backpack", "pouch"]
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
			return 0 if bag == null else int(db.items[bag.id].bag.slots)
	return 0


## 컨테이너 사이 이동 (스택 통째로).
static func move(profile: Dictionary, db: Dictionary, from: String, index: int, to: String) -> Dictionary:
	if not (from in CONTAINERS and to in CONTAINERS) or from == to:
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
	if not db.rules.equipment_slots.has(slot) or not from in CONTAINERS:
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
	return _check(profile, p, db)


static func unequip(profile: Dictionary, db: Dictionary, slot: String, to: String) -> Dictionary:
	var item = profile.equipment.get(slot)
	if item == null or not to in CONTAINERS:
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
	return w != null and m != null and w["class"] in m.fits and m.slot in w.get("mod_slots", [m.slot])  # mod_slots가 있으면 그 칸만


## 컨테이너의 부착물을 장착한 총(slot)에 단다. 같은 부착 칸에 있던 것은 그 컨테이너로 돌아간다.
static func attach(profile: Dictionary, db: Dictionary, from: String, index: int, slot: String) -> Dictionary:
	if not from in CONTAINERS or profile.equipment.get(slot) == null:
		return _fail(profile, "무기를 먼저 장착하세요")
	var p := profile.duplicate(true)
	var taken := Inventory.take_at(p[from], index)
	if not taken.ok:
		return _fail(profile, taken.reason)
	var gun: Dictionary = p.equipment[slot]
	if not mod_fits(db, gun.id, taken.stack.id):
		return _fail(profile, "이 무기에 맞지 않는 부착물")
	p[from] = taken.stacks
	var mods: Dictionary = gun.get("mods", {})
	var mod_slot: String = db.items[taken.stack.id].mod.slot
	var old = mods.get(mod_slot)
	mods[mod_slot] = taken.stack.id
	gun.mods = mods
	if old != null:
		p[from].append(Inventory.new_stack(db.items, old, 1))  # 방금 한 칸을 비웠으므로 항상 들어간다
	return _check(profile, p, db)


static func detach(profile: Dictionary, db: Dictionary, slot: String, mod_slot: String, to: String) -> Dictionary:
	var gun = profile.equipment.get(slot)
	if gun == null or not gun.get("mods", {}).has(mod_slot) or not to in CONTAINERS:
		return _fail(profile, "부착물 없음")
	var p := profile.duplicate(true)
	var id: String = p.equipment[slot].mods[mod_slot]
	p.equipment[slot].mods.erase(mod_slot)
	if p.equipment[slot].mods.is_empty():
		p.equipment[slot].erase("mods")
	var added := Inventory.add(p[to], capacity(p, db, to), db.items, Inventory.new_stack(db.items, id, 1))
	if not added.ok:
		return _fail(profile, added.reason)
	p[to] = added.stacks
	return _check(profile, p, db)


## 컨테이너 정리 (합치기 + 카테고리 순)
static func sort(profile: Dictionary, db: Dictionary, container: String, order: Array) -> Dictionary:
	if not container in CONTAINERS:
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


## 수리 키트가 이 장비에 쓸모 있는지: 종류(weapon·armor 블록)가 맞고 닳아 있어야 한다
static func kit_fits(db: Dictionary, gear, kit_id: String) -> bool:
	var tool = db.items[kit_id].get("tool")
	return tool != null and gear != null and gear.has("dur") and db.items[gear.id].has(tool.repair) \
			and float(gear.dur) < Inventory.max_durability(db.items[gear.id])


## 컨테이너의 수리 키트 하나로 장착한 장비(slot)를 고친다
static func use_kit(profile: Dictionary, db: Dictionary, from: String, index: int, slot: String) -> Dictionary:
	if not from in CONTAINERS or index < 0 or index >= profile[from].size():
		return _fail(profile, "잘못된 칸")
	if not kit_fits(db, profile.equipment.get(slot), profile[from][index].id):
		return _fail(profile, "고칠 곳이 없는 장비")
	var p := profile.duplicate(true)
	var gear: Dictionary = p.equipment[slot]
	gear.dur = minf(Inventory.max_durability(db.items[gear.id]), float(gear.dur) + float(db.items[p[from][index].id].tool.amount))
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
static func _check(before: Dictionary, after: Dictionary, db: Dictionary) -> Dictionary:
	for c in CONTAINERS:
		var size: int = after[c].size()
		var cap_after := capacity(after, db, c)
		if size <= cap_after:
			continue
		var cap_before := capacity(before, db, c)
		if size > before[c].size() or cap_after < cap_before:
			var shrank: bool = c == "backpack" and cap_after < cap_before
			return _fail(before, "배낭을 먼저 비우세요" if shrank else "공간 부족")
	return {"ok": true, "profile": after}


static func _fail(profile: Dictionary, reason: String) -> Dictionary:
	return {"ok": false, "profile": profile, "reason": reason}
