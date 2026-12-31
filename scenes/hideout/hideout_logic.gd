## 은신처 화면의 판단 로직 (순수 함수). 화면 코드는 이 결과를 그리기만 한다.
## 선택(sel) 형식: Loadout.at의 자리 / {src: "trader", id}
## 동작(action) 형식: {label, method, args} -> 화면이 game.callv(method, args)로 실행한다.
extends RefCounted

const Inventory = preload("res://core/inventory.gd")
const Loadout = preload("res://core/loadout.gd")
const Shop = preload("res://core/shop.gd")
const Combat = preload("res://core/combat.gd")
const Quests = preload("res://core/quests.gd")
const Facilities = preload("res://core/facilities.gd")
const Progress = preload("res://core/progress.gd")
const AllyBag = preload("res://core/ally_bag.gd")

const CATEGORY_NAMES := {
	"weapon": "무기", "mod": "부착물", "ammo": "탄약", "helmet": "헬멧", "armor": "방어구",
	"bag": "배낭", "consumable": "의약품", "tool": "수리 도구", "throw": "투척물", "key": "열쇠", "loot": "전리품", "drone": "드론",
}
const SLOT_NAMES := {"primary": "주무기", "secondary": "보조무기", "melee": "근접", "helmet": "헬멧", "armor": "방어구", "bag": "배낭", "drone": "드론"}
const MOD_SLOT_NAMES := {"scope": "조준경", "muzzle": "총구", "grip": "손잡이", "stock": "개머리판", "tactical": "전술", "mag": "탄창"}
const CLASS_NAMES := {"pistol": "권총", "smg": "기관단총", "rifle": "소총", "dmr": "지정사수 소총", "shotgun": "산탄총", "melee": "근접"}
const TRIGGER_NAMES := {"auto": "연사", "semi": "단발", "burst": "점사"}
## 부착물 조작감 효과: 키 -> [문구, 곱할 값, 더할 값]
const MOD_EFFECTS := {"focus_mult": ["조준 모이는 시간 %+.0f%%", 100.0, -100.0], "move_spread_mult": ["이동 중 퍼짐 %+.0f%%", 100.0, -100.0],
	"kick_mult": ["반동 %+.0f%%", 100.0, -100.0], "kick_decay_mult": ["반동 회복 %+.0f%%", 100.0, -100.0],
	"assist_deg": ["자동 조준 ±%.0f°", 1.0, 0.0], "look_ahead": ["시야 앞당김 %+.0fm", 1.0, 0.0]}
const CONTAINER_NAMES := {"stash": "창고", "backpack": "배낭", "pouch": "안전 주머니", "loot": "전리품", "mate": "동료"}
const MOVE_LABELS := {"stash": "창고로", "backpack": "배낭으로", "pouch": "주머니로", "loot": "상자로"}
## 창고 필터: 이름 -> 포함 카테고리 (빈 배열 = 전체)
const FILTERS := [
	["전체", []], ["무기", ["weapon", "mod"]], ["탄약", ["ammo"]], ["장비", ["helmet", "armor", "bag", "drone"]],
	["소모품", ["consumable", "tool", "throw"]], ["전리품", ["loot", "key"]],
]


## page: 은신처 화면의 탭 | "raid"(레이드의 가방 창. profile = 휴대품, 상자가 열려 있으면 loot가 있다)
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
	var stack = Loadout.at(profile, sel)
	if stack == null:
		return out
	if src == "slot" and sel.slot == "drone":
		out.append_array(_care_actions(stack, profile, db))
	if page == "raid":
		if src == "mate_slot":
			return [_act(MOVE_LABELS.backpack, "mate_take", [sel.slot])] if profile.mate_near else out
		if src == "mate":
			if profile.mate_near:
				for to in ["backpack", "pouch"]:
					out.append(_act(MOVE_LABELS[to], "move", [src, sel.index, to]))
				for slot in AllyBag.SLOTS:
					if Loadout.fits(db, slot, stack.id):
						out.append(_act("%s %s 장착" % [profile.mate_name, SLOT_NAMES[slot]], "mate_wear", [src, sel.index, slot]))
			return out
		if profile.get("mate_near", false):
			out.append(_act("%s에게" % profile.mate_name, "unequip", [sel.slot, "mate"]) if src == "slot" else _act("%s에게" % profile.mate_name, "move", [src, sel.index, "mate"]))
		if src == "slot":
			out.append(_act("해제 → 배낭", "unequip", [sel.slot, "backpack"]))
		else:
			var d: Dictionary = db.items[stack.id]
			if src != "loot" and (d.has("consumable") or d.has("throw") or _loads(profile, db, stack.id)):
				out.append(_act("던지기" if d.has("throw") else "장전" if d.has("ammo") else "사용", "use", [sel]))  # 레이드에서만: RaidPlayer.use
			out.append_array(_use_actions(sel, stack, profile, db))
			for to in ["backpack", "pouch"]:
				if to != src:
					out.append(_act(MOVE_LABELS[to], "move", [src, sel.index, to]))
		if src != "loot":
			var label: String = MOVE_LABELS.loot if profile.has("loot") else "버리기"
			out.append(_act(label, "unequip", [sel.slot, "loot"]) if src == "slot" else _act(label, "move", [src, sel.index, "loot"]))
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
			out.append(_act("%s 떼기" % db.items[stack.mods[mod_slot]].short, "detach", [sel, mod_slot, "stash"]))
		return out
	if repair > 0:
		out.append(_act("수리  (-%d)" % repair, "repair", [src, sel.index]))
	out.append_array(_use_actions(sel, stack, profile, db))
	for to in ["backpack", "pouch", "stash"]:
		if to != src and (to != "backpack" or Loadout.capacity(profile, db, "backpack") > 0):
			out.append(_act(MOVE_LABELS[to], "move", [src, sel.index, to]))
	return out


## 장착한 총 가운데 이 탄을 쓰는 것이 있는지
static func _loads(profile: Dictionary, db: Dictionary, id: String) -> bool:
	return ["primary", "secondary"].any(func(s): return profile.equipment.get(s) != null and Combat.ammo_fits(db.items, db.items[profile.equipment[s].id].weapon, id))


## 컨테이너에 있는 물건을 쓰는 동작: 부착, 장착, 장비 고치기, 퀵슬롯 지정 (거점과 레이드 공통)
static func _use_actions(sel: Dictionary, stack: Dictionary, profile: Dictionary, db: Dictionary) -> Array:
	var out := []
	for slot in ["primary", "secondary"]:
		var gun = profile.equipment.get(slot)
		if gun != null and Loadout.mod_fits(db, gun.id, stack.id):
			out.append(_act("%s에 부착" % SLOT_NAMES[slot], "attach", [sel.src, sel.index, {"src": "slot", "slot": slot}]))
	for slot in db.rules.equipment_slots:
		if Loadout.fits(db, slot, stack.id):
			out.append(_act("%s 장착" % SLOT_NAMES.get(slot, slot), "equip", [sel.src, sel.index, slot]))
		if Loadout.kit_fits(db, profile.equipment.get(slot), stack.id):
			out.append(_kit_act(db.items[stack.id].tool, sel.src, sel.index, slot))
	if db.items[stack.id].category in Loadout.QUICK_CATEGORIES:
		var list := Loadout.quick(profile, db)
		for i in list.size():
			var mine: bool = list[i] == stack.id
			var label: String = " 해제" if mine else "" if list[i] == "" else " · " + db.items[list[i]].short
			out.append(_act("퀵 %d%s" % [i + 1, label], "set_quick", [i, "" if mine else stack.id]))
	return out


static func _kit_act(tool: Dictionary, src: String, index: int, slot: String) -> Dictionary:
	return _act(("%s 충전 +%d초" if tool.repair == "battery" else "%s 고치기 +%d") % [SLOT_NAMES.get(slot, slot), int(tool.amount)], "use_kit", [src, index, slot])


## 장착한 드론을 골랐을 때: 가진 배터리와 수리 키트로 바로 충전하고 고친다 (종류마다 하나씩). 거점에서는 창고의 것부터 써서 챙긴 짐을 아낀다
static func _care_actions(drone: Dictionary, profile: Dictionary, db: Dictionary) -> Array:
	var acts := {}
	for src in ["stash", "backpack", "pouch"]:
		var list: Array = profile.get(src, [])
		for i in list.size():
			if not acts.has(list[i].id) and Loadout.kit_fits(db, drone, list[i].id):
				acts[list[i].id] = _kit_act(db.items[list[i].id].tool, src, i, "drone")
	return acts.values()


## from 자리의 물건을 to 자리에 놓았을 때 할 일. 나와 동료의 장비 칸이 낀 경우만 (칸끼리 옮기기는 core/bag.gd의 move). 할 게 없으면 {}
static func drop_action(from: Dictionary, to: Dictionary, profile: Dictionary, db: Dictionary) -> Dictionary:
	var stack = Loadout.at(profile, from)
	if stack == null or from == to:
		return {}
	if from.src == "mate_slot":
		return _act("해제", "mate_take", [from.slot]) if to.src in ["backpack", "pouch"] else {}
	if to.src == "mate_slot":
		return _act("동료에게", "unequip", [from.slot, "mate"]) if from.src == "slot" else _act("동료 장착", "mate_wear", [from.src, from.index, to.slot])
	if from.src == "slot":
		return {} if to.src == "slot" else _act("해제", "unequip", [from.slot, to.src])
	if to.src != "slot":
		return {}
	return _act("부착", "attach", [from.src, from.index, to]) if db.items[stack.id].has("mod") else _act("장착", "equip", [from.src, from.index, to.slot])


# ---------- 총기 모딩 ----------

## 부착물을 달 수 있는 총인지
static func moddable(stack, db: Dictionary) -> bool:
	return stack != null and db.items[stack.id].get("weapon", {}).has("mod_slots")


## 모딩할 수 있는 총의 자리들: 장착한 총 먼저
static func guns(profile: Dictionary, db: Dictionary) -> Array:
	var out: Array = ["primary", "secondary"].map(func(s): return {"src": "slot", "slot": s})
	for src in ["backpack", "pouch", "stash"]:
		for i in profile[src].size():
			out.append({"src": src, "index": i})
	return out.filter(func(at): return moddable(Loadout.at(profile, at), db))


static func gun_summary(stack: Dictionary, db: Dictionary) -> String:
	var d: Dictionary = db.items[stack.id]
	return "%d레벨 · %s · 구경 %s · 내구도 %d/%d · 부착 %d/%d칸" % [int(d.rarity), CLASS_NAMES[d.weapon["class"]], Combat.caliber(db.items, d.weapon),
			int(stack.get("dur", d.weapon.durability)), int(d.weapon.durability), stack.get("mods", {}).size(), d.weapon.mod_slots.size()]


## 총 수치 표 [[이름, 값(부착물로 달라졌으면 차이도), 달라졌는지], ...]
static func gun_stats(stack: Dictionary, db: Dictionary) -> Array:
	var base: Dictionary = db.items[stack.id].weapon
	var w := Combat.apply_mods(base, stack.get("mods", {}).values().map(func(m): return db.items[m].mod))
	var out := []
	var extra := {"damage": " (치명타 ×%.1f)" % float(w.crit_mult), "range": " (유효 %dm)" % int(Combat.full_range(w, db.rules))}
	for s in [["피해", "damage", "%d", "%+d"], ["관통", "penetration", "%d", "%+d"], ["분당 발사", "rpm", "%d", "%+d"], ["탄창", "mag_size", "%d발", "%+d"],
			["재장전", "reload_sec", "%.1f초", "%+.1f"], ["탄퍼짐", "spread_deg", "%.1f°", "%+.1f"], ["사거리", "range", "%dm", "%+d"], ["탄속", "bullet_speed", "%dm/s", "%+d"]]:
		var d := float(w[s[1]]) - float(base[s[1]])
		var changed := absf(d) > 0.001
		out.append([s[0], s[2] % w[s[1]] + (" (%s)" % (s[3] % d) if changed else "") + extra.get(s[1], ""), changed])
	for s in [["조준 시간", "focus_mult"], ["반동", "kick_mult"], ["반동 회복", "kick_decay_mult"], ["이동 중 퍼짐", "move_spread_mult"]]:
		var v := roundi(float(w.get(s[1], 1.0)) * 100.0)
		out.append([s[0], "%d%%" % v, v != 100])
	if w.has("noise"):
		out.append(["총소리", "%dm까지" % int(w.noise), true])
	return out


## 이 총의 부착 칸(""이면 모든 칸)에 맞는 부착물 id
static func mods_for(db: Dictionary, weapon_id: String, mod_slot: String) -> Array:
	return db.items.keys().filter(func(id): return Loadout.mod_fits(db, weapon_id, id) and (mod_slot == "" or db.items[id].mod.slot == mod_slot))


## 모딩 판의 목록: 고른 칸의 것을 떼기 + 가진 것 중 맞는 부착물 달기. {label, note(효과), method, args}
static func mod_parts(profile: Dictionary, db: Dictionary, gun: Dictionary, mod_slot: String) -> Array:
	var stack: Dictionary = Loadout.at(profile, gun)
	var out := []
	if stack.get("mods", {}).has(mod_slot):
		var to := "stash" if profile.has("stash") else "backpack"
		out.append(_act("%s 떼기 → %s" % [db.items[stack.mods[mod_slot]].name, CONTAINER_NAMES[to]], "detach", [gun, mod_slot, to]))
		out[0].note = " · ".join(mod_effects(db.items[stack.mods[mod_slot]].mod))
	var fits := mods_for(db, stack.id, mod_slot)
	var seen := []
	for src in ["loot", "backpack", "pouch", "stash"]:
		for i in profile.get(src, []).size():
			var id: String = profile[src][i].id
			if id in fits and not id in seen:  # 같은 것이 여럿이면 하나만
				seen.append(id)
				out.append(_act("%s  (%s)" % [db.items[id].name, CONTAINER_NAMES[src]], "attach", [src, i, gun]))
				out[-1].note = " · ".join(mod_effects(db.items[id].mod))
	return out


static func mod_effects(m: Dictionary) -> PackedStringArray:
	var fx := PackedStringArray()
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
	for k in MOD_EFFECTS:
		if m.has(k):
			fx.append(MOD_EFFECTS[k][0] % (float(m[k]) * MOD_EFFECTS[k][1] + MOD_EFFECTS[k][2]))
	if m.has("laser"):
		fx.append("빛을 본 적이 의심함")
	if m.has("light"):
		fx.append("어두울 때 시야 거리 %d%%까지 · 적에게도 잘 보임" % roundi(float(m.light) * 100.0))
	return fx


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
		"%s · %d레벨 · 무게 %.2fkg · 가치 %d" % [CATEGORY_NAMES.get(d.category, d.category), int(d.rarity), float(d.weight) * int(stack.qty), int(d.price) * int(stack.qty)],
		d.desc,
	])
	if d.has("weapon"):
		var mods: Array = stack.get("mods", {}).values()
		var w: Dictionary = Combat.apply_mods(d.weapon, mods.map(func(m): return db.items[m].mod)) if d.weapon.has("mag_size") else d.weapon
		lines.append("피해 %d · 관통 %d" % [w.damage, w.penetration] + (" · 치명타 ×%.1f" % float(w.crit_mult) if w.has("crit_mult") else ""))
		if w["class"] == "melee":
			lines.append("근접 · 초당 %.1f회 · 거리 %.1fm · 범위 %d°" % [float(w.rpm) / 60.0, float(w.range), int(w.arc_deg)])
		else:
			var per: String = "%d발씩 분당 %d회" % [int(w.burst_count), int(w.rpm)] if w.get("trigger") == "burst" else "%drpm" % int(w.rpm)
			lines.append("%s %s · 탄창 %d발%s" % [TRIGGER_NAMES[w.get("trigger", "auto")], per, w.mag_size,
					" · %d알로 나뉨" % int(w.pellets) if int(w.get("pellets", 1)) > 1 else ""])
			lines.append("재장전 %.1f초 · 탄속 %dm/s" % [w.reload_sec, int(w.bullet_speed)])
			lines.append("사거리 %dm (%dm부터 피해 ×%.1f)" % [w.range, int(Combat.full_range(w, db.rules)), float(db.rules.falloff_mult)])
			lines.append("구경 %s · 같은 구경 탄은 모두 사용" % Combat.caliber(db.items, w))
			lines.append("부착 칸: " + ", ".join(w.mod_slots.map(func(s): return MOD_SLOT_NAMES[s])))
			if stack.has("dur"):
				lines.append("내구도 %d / %d (닳을수록 퍼짐 증가)" % [int(stack.dur), int(w.durability)])
			if not mods.is_empty():
				lines.append("부착물: " + ", ".join(mods.map(func(m): return db.items[m].name)) + (" · 소음 %dm" % int(w.noise) if w.has("noise") else ""))
	if d.has("mod"):
		lines.append(" · ".join(PackedStringArray(["%s 칸" % MOD_SLOT_NAMES[d.mod.slot]]) + mod_effects(d.mod)))
		lines.append("맞는 총: " + ", ".join(db.items.keys().filter(func(id): return Loadout.mod_fits(db, id, stack.id)).map(func(id): return db.items[id].name)))
	if d.has("ammo"):
		var a: Dictionary = d.ammo
		var mods := PackedStringArray(["구경 %s" % a.caliber])
		if float(a.get("damage_mult", 1.0)) != 1.0:
			mods.append("피해 ×%.2f" % float(a.damage_mult))
		if int(a.get("penetration", 0)) != 0:
			mods.append("관통 %+d" % int(a.penetration))
		if float(a.get("armor_mult", 1.0)) != 1.0:
			mods.append("방어구 마모 ×%.1f" % float(a.armor_mult))
		if a.has("crit_add"):
			mods.append("치명타 %+.1f" % float(a.crit_add))
		if a.has("pellets"):
			mods.append("알 %d개" % int(a.pellets))
		if a.has("range_mult"):
			mods.append("사거리 ×%.1f" % float(a.range_mult))
		lines.append(" · ".join(mods))
	if d.has("armor"):
		lines.append("방어 등급 %d" % d.armor["class"])
		lines.append("내구도 %d / %d" % [int(stack.get("dur", d.armor.durability)), int(d.armor.durability)])
		if d.armor.has("speed_mult"):
			lines.append("이동 속도 -%d%%" % roundi((1.0 - float(d.armor.speed_mult)) * 100.0))
		if d.armor.has("vision_mult"):
			lines.append("시야각 -%d%%" % roundi((1.0 - float(d.armor.vision_mult)) * 100.0))
	if d.has("bag"):
		lines.append("용량 %d칸" % d.bag.slots)
	if d.has("consumable"):
		var med := PackedStringArray()
		if int(d.consumable.heal) > 0:
			med.append("회복 %d" % int(d.consumable.heal))
		if d.consumable.get("stop_bleed", false):
			med.append("출혈 멈춤")
		if d.consumable.has("numb_sec"):
			med.append("%d초 동안 무게로 느려지지 않음" % int(d.consumable.numb_sec))
		if d.consumable.has("uses"):
			med.append("남은 횟수 %d / %d" % [int(stack.get("dur", d.consumable.uses)), int(d.consumable.uses)])
		med.append("사용 %.1f초" % float(d.consumable.use_sec))
		lines.append(" · ".join(med))
	if d.has("tool"):
		lines.append({"weapon": "장착한 총 내구도 +%d", "armor": "장착한 헬멧·방어구 내구도 +%d", "battery": "장착한 드론 배터리 +%d초", "drone": "장착한 드론 체력 +%d"}[d.tool.repair] % int(d.tool.amount))
	if d.has("drone"):
		lines.append("체력 %d / %d" % [ceili(stack.get("dur", d.drone.hp)), int(d.drone.hp)])
		lines.append("배터리 %d / %d초" % [int(stack.get("charge", d.drone.battery_sec)), int(d.drone.battery_sec)])
		lines.append("조종 거리 %dm · 고도 %dm · 시야 %dm" % [int(d.drone.signal), int(d.drone.alt_max), int(d.drone.vision)])
		lines.append("소리 %dm" % int(d.drone.noise))
	if d.has("throw"):
		var t: Dictionary = d["throw"]
		lines.append({"frag": "범위 %.1fm · 피해 최대 %d · %.1f초 뒤 폭발" % [float(t.radius), int(t.get("damage", 0)), float(t.fuse_sec)],
			"smoke": "범위 %.1fm · %d초 동안 시야를 가림" % [float(t.radius), int(t.get("sec", 0))],
			"lure": "%d초 동안 소리로 적을 끌어들임" % int(t.get("sec", 0))}[t.kind])
		lines.append("거리 %d~%dm" % db.rules.player.throw_range)
	if d.category == "key":
		for id in db.maps:
			if db.maps[id].get("vault", {}).get("key") == stack.id:
				lines.append("%s의 잠긴 방" % db.maps[id].name)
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
		w.append("무기 없음")
	for def in weapons:
		if def.weapon["class"] != "melee" and not carried.any(func(st): return Combat.ammo_fits(db.items, def.weapon, st.id)):
			w.append("%s 탄약 없음 (%s)" % [def.name, Combat.caliber(db.items, def.weapon)])
	if profile.equipment.get("bag") == null:
		w.append("배낭 없음")
	if Loadout.overweight(profile, db):
		w.append("과적")
	return w


## 잃을 수 있는 가치 (장착 + 배낭, 안전 주머니 제외)
static func value_at_risk(profile: Dictionary, db: Dictionary) -> int:
	var total := 0
	for s in _carried(profile, false):
		total += int(db.items[s.id].price) * int(s.qty)
	return total


## 출격 시점과 정산 후의 차이 -> {gained: [[id, qty]], lost: [[id, qty]], delta_value, xp(얻은 경험치), levels: [전, 후], to_next}
static func raid_summary(before: Dictionary, after: Dictionary, db: Dictionary, hauled := []) -> Dictionary:
	var counts := {}
	for s in _carried(after, true) + hauled:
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
	return {"gained": gained, "lost": lost, "delta_value": delta, "xp": int(after.xp) - int(before.xp),
		"levels": [Progress.level(before, db), Progress.level(after, db)], "to_next": Progress.to_next(after, db)}


static func short_name(def: Dictionary) -> String:
	return str(def.get("short", str(def.name).left(4)))


static func _carried(profile: Dictionary, with_pouch: bool) -> Array:
	var out: Array = profile.equipment.values().filter(func(s): return s != null) + profile.backpack
	return out + profile.pouch if with_pouch else out


static func _act(label: String, method: String, args: Array) -> Dictionary:
	return {"label": label, "method": method, "args": args}


# ---------- 의뢰·시설·제작 ----------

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
			return "%s 모으기  %s" % [db.items[g.id].name, n]
		"kill":
			return "%s 처치  %s" % [db.enemies[g.id].name, n]
	return "%s에서 생환  %s" % [db.maps[g.id].name, n]


static func quest_reward(db: Dictionary, id: String) -> String:
	var r: Dictionary = db.quests[id].reward
	var parts := PackedStringArray()
	if int(r.get("credits", 0)) > 0:
		parts.append("%d 크레딧" % int(r.credits))
	if int(r.get("xp", 0)) > 0:
		parts.append("경험치 %d" % int(r.xp))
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
		return {"title": "%s  %d단계 (최고)" % [f.name, lv], "lines": lines, "action": {}, "can": false}
	lines.append("다음: " + _effects(next.effect))
	return _cost_card("%s  %d / %d단계" % [f.name, lv, f.levels.size()], lines, profile, db, next, _act("업그레이드", "upgrade_facility", [id]))


## 제작 카드: 만들 물건의 정보와 재료. 형식은 시설 카드와 같다
static func recipe_card(profile: Dictionary, db: Dictionary, id: String) -> Dictionary:
	var qty := int(db.recipes[id].qty)
	var lines := describe(Inventory.new_stack(db.items, id, qty), db)
	lines.append("보유 %d개" % Inventory.count(profile.stash, id))
	return _cost_card("%s ×%d" % [db.items[id].name, qty], lines, profile, db, db.recipes[id], _act("제작", "craft", [id]))


## 비용 줄을 붙인 카드. 치를 수 없으면 버튼 글자가 그 이유가 된다
static func _cost_card(title: String, lines: PackedStringArray, profile: Dictionary, db: Dictionary, cost: Dictionary, action: Dictionary) -> Dictionary:
	var parts := PackedStringArray()
	if int(cost.get("credits", 0)) > 0:
		parts.append("%d 크레딧" % int(cost.credits))
	for it in cost.items:
		parts.append("%s %d/%d" % [db.items[it.id].name, mini(Inventory.count(profile.stash, it.id), int(it.qty)), int(it.qty)])
	lines.append("비용: " + " · ".join(parts))
	var why := Facilities.lack(profile, db, cost)
	if why != "":
		action.label = why
	return {"title": title, "lines": lines, "action": action, "can": why == ""}


static func _effects(effect: Dictionary) -> String:
	var out := PackedStringArray()
	for k in effect:
		out.append(EFFECT_NAMES.get(k, k + " %d") % int(effect[k]))
	return ", ".join(out)
