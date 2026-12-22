## 은신처 화면의 판단 로직 (순수 함수). 화면 코드는 이 결과를 그리기만 한다.
## 선택(sel) 형식: {src: "stash"|"backpack"|"pouch", index} / {src: "slot", slot} / {src: "trader", id}
## 동작(action) 형식: {label, method, args} -> 화면이 game.callv(method, args)로 실행한다.
extends RefCounted

const Inventory = preload("res://core/inventory.gd")
const Loadout = preload("res://core/loadout.gd")
const Shop = preload("res://core/shop.gd")

const CATEGORY_NAMES := {
	"weapon": "무기", "ammo": "탄약", "helmet": "헬멧", "armor": "방어구",
	"bag": "배낭", "consumable": "의약품", "loot": "전리품",
}
const SLOT_NAMES := {"primary": "주무기", "secondary": "보조무기", "helmet": "헬멧", "armor": "방어구", "bag": "배낭"}
const CONTAINER_NAMES := {"stash": "창고", "backpack": "배낭", "pouch": "안전 주머니"}
## 창고 필터: 이름 -> 포함 카테고리 (빈 배열 = 전체)
const FILTERS := [
	["전체", []], ["무기", ["weapon", "ammo"]], ["장비", ["helmet", "armor", "bag"]],
	["의약품", ["consumable"]], ["전리품", ["loot"]],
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
		out.append(_act("구매 ×1  (-%d)" % int(def.price), "buy", [trader_id, sel.id, 1]))
		if int(def.max_stack) > 1:
			var n := int(def.max_stack)
			out.append(_act("구매 ×%d  (-%d)" % [n, int(def.price) * n], "buy", [trader_id, sel.id, n]))
		return out
	var stack = selected_stack(sel, profile)
	if stack == null:
		return out
	if page == "trader":
		if src == "stash":
			out.append(_act("판매  (+%d)" % Shop.sell_value(db, stack), "sell", [sel.index]))
		return out
	if src == "slot":
		out.append(_act("해제 → 창고", "unequip", [sel.slot, "stash"]))
		if sel.slot != "bag" and Loadout.capacity(profile, db, "backpack") > 0:
			out.append(_act("해제 → 배낭", "unequip", [sel.slot, "backpack"]))
		return out
	var category: String = db.items[stack.id].category
	for slot in db.rules.equipment_slots:
		if db.rules.equipment_slots[slot] == category:
			out.append(_act("%s 장착" % SLOT_NAMES.get(slot, slot), "equip", [src, sel.index, slot]))
	for to in ["backpack", "pouch", "stash"]:
		if to != src and (to != "backpack" or Loadout.capacity(profile, db, "backpack") > 0):
			out.append(_act("%s(으)로 이동" % CONTAINER_NAMES[to], "move", [src, sel.index, to]))
	return out


## 상세 정보 줄 목록
static func describe(stack: Dictionary, db: Dictionary) -> PackedStringArray:
	var d: Dictionary = db.items[stack.id]
	var lines := PackedStringArray([
		"%s · 무게 %.2fkg · 가치 %d" % [CATEGORY_NAMES.get(d.category, d.category), float(d.weight) * int(stack.qty), int(d.price) * int(stack.qty)],
	])
	if d.has("weapon"):
		var w: Dictionary = d.weapon
		lines.append("피해 %d · 관통 %d" % [w.damage, w.penetration])
		if w["class"] == "melee":
			lines.append("근접 · 초당 %.1f회 · 거리 %.1fm · 범위 %d°" % [float(w.rpm) / 60.0, float(w.range), int(w.arc_deg)])
		else:
			lines.append("%s %drpm · 탄창 %d발" % ["단발" if w.get("trigger") == "semi" else "연사", w.rpm, w.mag_size])
			lines.append("재장전 %.1f초 · 사거리 %dm · 탄속 %dm/s" % [w.reload_sec, w.range, int(w.bullet_speed)])
			lines.append("탄약: %s" % db.items[w.ammo].name)
	if d.has("armor"):
		lines.append("방어 등급 %d" % d.armor["class"])
		lines.append("내구도 %d / %d" % [int(stack.get("dur", d.armor.durability)), int(d.armor.durability)])
	if d.has("bag"):
		lines.append("용량 %d칸" % d.bag.slots)
	if d.has("consumable"):
		lines.append("회복 %d · 사용 %.1f초" % [d.consumable.heal, d.consumable.use_sec])
	if int(stack.qty) > 1 or int(d.max_stack) > 1:
		lines.append("수량 %d / %d" % [int(stack.qty), int(d.max_stack)])
	return lines


## 출격 전 점검. 막지는 않고 알려만 준다.
static func deploy_warnings(profile: Dictionary, db: Dictionary) -> PackedStringArray:
	var w := PackedStringArray()
	var carried: Array = profile.backpack + profile.pouch
	var weapons := []
	for slot in ["primary", "secondary"]:
		if profile.equipment.get(slot) != null:
			weapons.append(db.items[profile.equipment[slot].id])
	if weapons.is_empty():
		w.append("장착한 무기가 없습니다")
	for def in weapons:
		if def.weapon["class"] != "melee" and Inventory.count(carried, def.weapon.ammo) == 0:
			w.append("%s의 탄약(%s)을 배낭이나 주머니에 넣으세요" % [def.name, db.items[def.weapon.ammo].name])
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
