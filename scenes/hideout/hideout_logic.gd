## 은신처 화면의 판단 로직 (순수 함수). 화면 코드는 이 결과를 그리기만 한다.
## 선택(sel) 형식: {src: "stash"|"backpack"|"pouch", index} / {src: "slot", slot} / {src: "trader", id}
## 동작(action) 형식: {label, method, args} -> 화면이 game.callv(method, args)로 실행한다.
extends RefCounted

const Inventory = preload("res://core/inventory.gd")
const Loadout = preload("res://core/loadout.gd")
const Shop = preload("res://core/shop.gd")
const Combat = preload("res://core/combat.gd")
const Quests = preload("res://core/quests.gd")
const Facilities = preload("res://core/facilities.gd")

const CATEGORY_NAMES := {
	"weapon": "무기", "mod": "부착물", "ammo": "탄약", "helmet": "헬멧", "armor": "방어구",
	"bag": "배낭", "consumable": "의약품", "loot": "전리품",
}
const SLOT_NAMES := {"primary": "주무기", "secondary": "보조무기", "melee": "근접", "helmet": "헬멧", "armor": "방어구", "bag": "배낭"}
const MOD_SLOT_NAMES := {"muzzle": "총구", "grip": "손잡이", "mag": "탄창"}
const CLASS_NAMES := {"pistol": "권총", "smg": "기관단총", "rifle": "소총", "shotgun": "산탄총", "melee": "근접"}
const CONTAINER_NAMES := {"stash": "창고", "backpack": "배낭", "pouch": "안전 주머니"}
const MOVE_LABELS := {"stash": "창고로", "backpack": "배낭으로", "pouch": "주머니로"}
## 창고 필터: 이름 -> 포함 카테고리 (빈 배열 = 전체)
const FILTERS := [
	["전체", []], ["무기", ["weapon", "mod"]], ["탄약", ["ammo"]], ["장비", ["helmet", "armor", "bag"]],
	["의료", ["consumable"]], ["전리품", ["loot"]],
]


## 선택된 대상의 스택 (없으면 null)
static func selected_stack(sel: Dictionary, profile: Dictionary):
	match sel.get("src", ""):
		"stash", "backpack", "pouch":
			var list: Array = profile[sel.src]
			return list[sel.index] if sel.index < list.size() else null
		"slot":
			return profile.equipment.get(sel.slot)
	return null


## page: "gear" | "trader"
static func actions(sel: Dictionary, profile: Dictionary, db: Dictionary, page: String, trader_id: String) -> Array:
	var out := []
	var src: String = sel.get("src", "")
	if src == "trader":
		var def: Dictionary = db.items[sel.id]
		var left := Shop.stock_left(profile, db, trader_id, sel.id)
		if left >= 1:
			out.append(_act("구매 ×1  (-%d)" % int(def.price), "buy", [trader_id, sel.id, 1]))
		var n := mini(int(def.max_stack), left)  # 묶음: 한 스택 또는 남은 재고
		if n > 1:
			out.append(_act("구매 ×%d  (-%d)" % [n, int(def.price) * n], "buy", [trader_id, sel.id, n]))
		return out
	var stack = selected_stack(sel, profile)
	if stack == null:
		return out
	if page == "trader":
		if src == "stash":
			out.append(_act("판매  (+%d)" % Shop.sell_value(db, stack), "sell", [sel.index]))
		return out
	var repair := Shop.repair_cost(db, stack)
	if src == "slot":
		out.append(_act("해제 → 창고", "unequip", [sel.slot, "stash"]))
		if sel.slot != "bag" and Loadout.capacity(profile, db, "backpack") > 0:
			out.append(_act("해제 → 배낭", "unequip", [sel.slot, "backpack"]))
		if repair > 0:
			out.append(_act("수리  (-%d)" % repair, "repair", ["slot", sel.slot]))
		for mod_slot in stack.get("mods", {}):
			out.append(_act("%s 떼기" % db.items[stack.mods[mod_slot]].short, "detach", [sel.slot, mod_slot, "stash"]))
		return out
	if repair > 0:
		out.append(_act("수리  (-%d)" % repair, "repair", [src, sel.index]))
	if db.items[stack.id].has("mod"):
		for slot in ["primary", "secondary"]:
			var gun = profile.equipment.get(slot)
			if gun != null and Loadout.mod_fits(db, gun.id, stack.id):
				out.append(_act("%s에 부착" % SLOT_NAMES[slot], "attach", [src, sel.index, slot]))
	for slot in db.rules.equipment_slots:
		if Loadout.fits(db, slot, stack.id):
			out.append(_act("%s 장착" % SLOT_NAMES.get(slot, slot), "equip", [src, sel.index, slot]))
	for to in ["backpack", "pouch", "stash"]:
		if to != src and (to != "backpack" or Loadout.capacity(profile, db, "backpack") > 0):
			out.append(_act(MOVE_LABELS[to], "move", [src, sel.index, to]))
	return out


## 두 번 누르기 = 빠른 이동: 창고 -> 배낭, 배낭·주머니 -> 창고, 장착 칸 -> 창고. 할 게 없으면 {}
static func quick_action(sel: Dictionary, profile: Dictionary, db: Dictionary) -> Dictionary:
	match sel.get("src", ""):
		"stash":
			if Loadout.capacity(profile, db, "backpack") > 0:
				return _act(MOVE_LABELS.backpack, "move", ["stash", sel.index, "backpack"])
		"backpack", "pouch":
			return _act(MOVE_LABELS.stash, "move", [sel.src, sel.index, "stash"])
		"slot":
			return _act("해제 → 창고", "unequip", [sel.slot, "stash"])
	return {}


## 정리 버튼: 카테고리 표시 순서대로
static func sort_action(container: String) -> Dictionary:
	return _act("정리", "sort", [container, CATEGORY_NAMES.keys()])


## 상세 정보 줄 목록
static func describe(stack: Dictionary, db: Dictionary) -> PackedStringArray:
	var d: Dictionary = db.items[stack.id]
	var lines := PackedStringArray([
		"%s · 무게 %.2fkg · 가치 %d" % [CATEGORY_NAMES.get(d.category, d.category), float(d.weight) * int(stack.qty), int(d.price) * int(stack.qty)],
	])
	if d.has("weapon"):
		var mods: Array = stack.get("mods", {}).values()
		var w: Dictionary = Combat.apply_mods(d.weapon, mods.map(func(m): return db.items[m].mod)) if d.weapon.has("mag_size") else d.weapon
		lines.append("피해 %d · 관통 %d" % [w.damage, w.penetration])
		if w["class"] == "melee":
			lines.append("근접 · 초당 %.1f회 · 거리 %.1fm · 범위 %d°" % [float(w.rpm) / 60.0, float(w.range), int(w.arc_deg)])
		else:
			lines.append("%s %drpm · 탄창 %d발%s" % ["단발" if w.get("trigger") == "semi" else "연사", w.rpm, w.mag_size,
					" · 한 발에 %d알" % int(w.pellets) if int(w.get("pellets", 1)) > 1 else ""])
			lines.append("재장전 %.1f초 · 사거리 %dm · 탄속 %dm/s" % [w.reload_sec, w.range, int(w.bullet_speed)])
			lines.append("구경 %s · 같은 구경 탄은 모두 사용" % Combat.caliber(db.items, w))
			if stack.has("dur"):
				lines.append("내구도 %d / %d (닳을수록 퍼짐 증가)" % [int(stack.dur), int(w.durability)])
			if not mods.is_empty():
				lines.append("부착물: " + ", ".join(mods.map(func(m): return db.items[m].name)) + (" · 소음 %dm" % int(w.noise) if w.has("noise") else ""))
	if d.has("mod"):
		var m: Dictionary = d.mod
		var fx := PackedStringArray(["%s 칸" % MOD_SLOT_NAMES.get(m.slot, m.slot)])
		if m.has("spread_mult"):
			fx.append("퍼짐 ×%.2f" % float(m.spread_mult))
		if m.has("mag_mult"):
			fx.append("탄창 ×%.1f" % float(m.mag_mult))
		if m.has("reload_add"):
			fx.append("재장전 %+.1f초" % float(m.reload_add))
		if m.has("noise"):
			fx.append("총소리 %dm까지만" % int(m.noise))
		if m.has("speed_mult"):
			fx.append("탄속 ×%.2f" % float(m.speed_mult))
		lines.append(" · ".join(fx))
		lines.append("맞는 무기: " + ", ".join(m.fits.map(func(c): return CLASS_NAMES.get(c, c))))
	if d.has("ammo"):
		var a: Dictionary = d.ammo
		var mods := PackedStringArray(["구경 %s" % a.caliber])
		if float(a.get("damage_mult", 1.0)) != 1.0:
			mods.append("피해 ×%.2f" % float(a.damage_mult))
		if int(a.get("penetration", 0)) != 0:
			mods.append("관통 %+d" % int(a.penetration))
		if float(a.get("armor_mult", 1.0)) != 1.0:
			mods.append("방어구 마모 ×%.1f" % float(a.armor_mult))
		lines.append(" · ".join(mods))
	if d.has("armor"):
		lines.append("방어 등급 %d" % d.armor["class"])
		lines.append("내구도 %d / %d" % [int(stack.get("dur", d.armor.durability)), int(d.armor.durability)])
	if d.has("bag"):
		lines.append("용량 %d칸" % d.bag.slots)
	if d.has("consumable"):
		lines.append("회복 %d · 사용 %.1f초%s" % [d.consumable.heal, d.consumable.use_sec, " · 출혈 멈춤" if d.consumable.get("stop_bleed", false) else ""])
	if int(stack.qty) > 1 or int(d.max_stack) > 1:
		lines.append("수량 %d / %d" % [int(stack.qty), int(d.max_stack)])
	return lines


## 출격 전 점검. 막지는 않고 알려만 준다.
static func deploy_warnings(profile: Dictionary, db: Dictionary) -> PackedStringArray:
	var w := PackedStringArray()
	var carried: Array = profile.backpack + profile.pouch
	var weapons := []
	for slot in ["primary", "secondary", Loadout.MELEE_SLOT]:
		if profile.equipment.get(slot) != null:
			weapons.append(db.items[profile.equipment[slot].id])
	if weapons.is_empty():
		w.append("장착한 무기가 없습니다")
	for def in weapons:
		if def.weapon["class"] != "melee" and not carried.any(func(st): return Combat.ammo_fits(db.items, def.weapon, st.id)):
			w.append("%s의 탄약(%s 구경)을 배낭이나 주머니에 넣으세요" % [def.name, Combat.caliber(db.items, def.weapon)])
	if profile.equipment.get("bag") == null:
		w.append("배낭이 없어 전리품을 담을 수 없습니다")
	if Loadout.speed_mult(profile, db) < 1.0:
		w.append("과적: 이동 속도가 느려집니다")
	return w


## 잃을 수 있는 가치 (장착 + 배낭, 안전 주머니 제외)
static func value_at_risk(profile: Dictionary, db: Dictionary) -> int:
	var total := 0
	for s in _carried(profile, false):
		total += int(db.items[s.id].price) * int(s.qty)
	return total


## 출격 시점과 정산 후의 휴대품 차이 -> {gained: [[id, qty]], lost: [[id, qty]], delta_value}
static func raid_summary(before: Dictionary, after: Dictionary, db: Dictionary) -> Dictionary:
	var counts := {}
	for s in _carried(after, true):
		counts[s.id] = counts.get(s.id, 0) + int(s.qty)
	for s in _carried(before, true):
		counts[s.id] = counts.get(s.id, 0) - int(s.qty)
	var gained := []
	var lost := []
	var delta := 0
	for id in counts:
		if counts[id] > 0:
			gained.append([id, counts[id]])
		elif counts[id] < 0:
			lost.append([id, -counts[id]])
		delta += counts[id] * int(db.items[id].price)
	return {"gained": gained, "lost": lost, "delta_value": delta}


static func short_name(def: Dictionary) -> String:
	return str(def.get("short", str(def.name).left(4)))


static func _carried(profile: Dictionary, with_pouch: bool) -> Array:
	var out: Array = profile.equipment.values().filter(func(s): return s != null) + profile.backpack
	return out + profile.pouch if with_pouch else out


static func _act(label: String, method: String, args: Array) -> Dictionary:
	return {"label": label, "method": method, "args": args}


# ---------- 의뢰·시설 ----------

const QUEST_STATUS := {"ready": "완료 · 보상 받기", "active": "진행 중", "available": "받을 수 있음", "claimed": "끝남"}
const EFFECT_NAMES := {"stash_slots": "창고 %d칸", "safe_pouch_slots": "안전 주머니 %d칸"}


## 보이는 의뢰 (선행이 안 끝난 것은 숨김), 완료 -> 진행 중 -> 받을 수 있음 -> 끝남 순
static func quest_list(profile: Dictionary, db: Dictionary) -> Array:
	var order: Array = QUEST_STATUS.keys()
	var ids: Array = db.quests.keys().filter(func(id): return Quests.status(profile, db, id) != "locked")
	ids.sort_custom(func(a, b): return order.find(Quests.status(profile, db, a)) < order.find(Quests.status(profile, db, b)))
	return ids


static func quest_goal(profile: Dictionary, db: Dictionary, id: String) -> String:
	var g: Dictionary = db.quests[id].goal
	var n := "%d / %d" % [Quests.progress(profile, db, id), int(g.qty)]
	match g.type:
		"collect":
			return "%s 모으기  %s (창고에 있는 수)" % [db.items[g.id].name, n]
		"kill":
			return "%s 처치  %s" % [db.enemies[g.id].name, n]
	return "%s에서 생환  %s" % [db.maps[g.id].name, n]


static func quest_reward(db: Dictionary, id: String) -> String:
	var r: Dictionary = db.quests[id].reward
	var parts := PackedStringArray()
	if int(r.get("credits", 0)) > 0:
		parts.append("%d 크레딧" % int(r.credits))
	for it in r.get("items", []):
		parts.append("%s ×%d" % [db.items[it.id].name, int(it.qty)])
	return " · ".join(parts)


## 받을 수 있으면 수락, 완료면 보상 받기, 아니면 {}
static func quest_action(profile: Dictionary, db: Dictionary, id: String) -> Dictionary:
	match Quests.status(profile, db, id):
		"available":
			return _act("의뢰 수락", "accept_quest", [id])
		"ready":
			return _act("보상 받기", "claim_quest", [id])
	return {}


## 시설 카드: {title, lines, action(없으면 {}), can(지금 할 수 있는지)}
static func facility_card(profile: Dictionary, db: Dictionary, id: String) -> Dictionary:
	var f: Dictionary = db.facilities[id]
	var lv := Facilities.level(profile, id)
	var lines := PackedStringArray()
	if lv > 0:
		lines.append("지금: " + _effects(f.levels[lv - 1].effect))
	var next = Facilities.next_level(profile, db, id)
	if next == null:
		return {"title": "%s  Lv %d (최고)" % [f.name, lv], "lines": lines, "action": {}, "can": false}
	lines.append("다음: " + _effects(next.effect))
	var cost := PackedStringArray(["%d 크레딧" % int(next.credits)])
	for it in next.items:
		cost.append("%s %d/%d" % [db.items[it.id].name, mini(Inventory.count(profile.stash, it.id), int(it.qty)), int(it.qty)])
	lines.append("비용: " + " · ".join(cost) + "  (재료는 창고에서)")
	return {"title": "%s  Lv %d / %d" % [f.name, lv, f.levels.size()], "lines": lines,
		"action": _act("업그레이드", "upgrade_facility", [id]), "can": Facilities.can_afford(profile, next)}


static func _effects(effect: Dictionary) -> String:
	var out := PackedStringArray()
	for k in effect:
		out.append(EFFECT_NAMES.get(k, k + " %d") % int(effect[k]))
	return ", ".join(out)
