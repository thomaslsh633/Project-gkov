## 들고 다니며 쓰는 것: 탄 고르기·꺼내기, 약 고르기·쓰기, 치료·투척·퀵슬롯 버튼에 보일 것. sim = RaidSim (loadout을 바꾼다).
extends RefCounted

const Combat = preload("res://core/combat.gd")
const Inventory = preload("res://core/inventory.gd")
const Loadout = preload("res://core/loadout.gd")


static func _ammo_count(sim, id: String) -> int:
	return Inventory.count(sim.loadout.backpack, id) + Inventory.count(sim.loadout.pouch, id)


## 예비탄: 배낭·주머니의 구경이 맞는 탄 전부
static func reserve(sim, ws: Dictionary) -> int:
	var n := 0
	for s in sim.loadout.backpack + sim.loadout.pouch:
		if Combat.ammo_fits(sim.db.items, ws, s.id):
			n += int(s.qty)
	return n


## 넣을 탄: 지금 넣은 종류가 남아 있으면 그것, 아니면 기본 탄, 아니면 배낭·주머니 앞쪽부터 구경이 맞는 탄. 없으면 ""
## (탄 고르는 버튼을 따로 두지 않는다: 모바일 조작 한계. 원하는 탄만 챙겨 가면 그 탄을 쓴다)
static func pick_ammo(sim, ws: Dictionary, loaded: String) -> String:
	if loaded != "" and _ammo_count(sim, loaded) > 0:
		return loaded
	if _ammo_count(sim, ws.ammo) > 0:
		return ws.ammo
	for s in sim.loadout.backpack + sim.loadout.pouch:
		if Combat.ammo_fits(sim.db.items, ws, s.id):
			return s.id
	return ""


## 배낭 -> 주머니 순서로 최대 n발을 꺼내고 꺼낸 수를 돌려준다
static func take_ammo(sim, id: String, n: int) -> int:
	var take := mini(n, _ammo_count(sim, id))
	remove_carried(sim, id, take)
	return take


static func remove_carried(sim, id: String, n: int) -> void:
	var left := n
	for c in ["backpack", "pouch"]:
		var k := mini(left, Inventory.count(sim.loadout[c], id))
		if k > 0:
			sim.loadout[c] = Inventory.remove(sim.loadout[c], id, k).stacks
			left -= k


## 치료 버튼이 쓸 물건: 모자란 체력을 채우는 것 중 가장 작은 것, 모두 모자라면 가장 큰 것. 쓸 데가 없으면 ""
## 피를 흘리면 출혈을 멈추는 물건만 고른다 (체력이 가득해도 버튼이 켜진다). 효과만 있는 약은 그 효과가 필요할 때:
## 지혈대는 피를 흘리면 가장 먼저, 진통제는 다친 데 없이 무게로 느려졌을 때
static func pick_heal(sim) -> String:
	var need: float = float(sim.rules.player.hp) - sim.player.hp
	var slowed: bool = need <= 0.0 and not sim.player.bleeding and sim.player.numb_t <= 0.0 and Loadout.speed_mult(sim.loadout, sim.db) < 1.0
	for s in sim.loadout.backpack + sim.loadout.pouch:
		var med: Dictionary = sim.db.items[s.id].get("consumable", {})
		if med.get("heal", 1) <= 0 and ((sim.player.bleeding and med.get("stop_bleed", false)) or (slowed and med.has("numb_sec"))):
			return s.id
	if need <= 0.0 and not sim.player.bleeding:
		return ""
	var best := ""
	var best_heal := 0.0
	for s in sim.loadout.backpack + sim.loadout.pouch:
		if sim.db.items[s.id].get("consumable", {}).get("heal", 0) <= 0:
			continue
		if sim.player.bleeding and not sim.db.items[s.id].consumable.get("stop_bleed", false):
			continue
		var h := heal_amount(sim, s.id)
		var covers: bool = h >= need
		var best_covers: bool = best_heal >= need
		if best == "" or (covers and (not best_covers or h < best_heal)) or (not covers and not best_covers and h > best_heal):
			best = s.id
			best_heal = h
	return best


static func heal_amount(sim, id: String) -> float:
	return float(sim.db.items[id].consumable.heal) * float(sim.rules.me.heal)


static func heal_sec(sim, id: String) -> float:
	return float(sim.db.items[id].consumable.use_sec) * float(sim.rules.me.heal_time)


## 지금 써서 얻는 것이 있는 약인지
static func med_useful(sim, id: String) -> bool:
	var med: Dictionary = sim.db.items.get(id, {}).get("consumable", {})
	return (float(med.get("heal", 0)) > 0.0 and sim.player.hp < float(sim.rules.player.hp)) or (med.get("stop_bleed", false) and sim.player.bleeding) \
			or (med.has("numb_sec") and sim.player.numb_t <= 0.0)


## 약을 한 번 쓴다. 여러 번 쓰는 약(uses)은 남은 횟수(dur)만 줄이고, 쓰다 만 것부터 쓴다
static func use_med(sim, id: String) -> void:
	if not sim.db.items[id].consumable.has("uses"):
		remove_carried(sim, id, 1)
		return
	var used = null
	for s in sim.loadout.backpack + sim.loadout.pouch:
		if s.id == id and (used == null or s.dur < used.dur):
			used = s
	used.dur -= 1.0
	if used.dur <= 0.0:
		for c in ["backpack", "pouch"]:
			sim.loadout[c].erase(used)


## 누른 퀵슬롯의 물건. 비었거나 들고 있지 않으면 ""
static func quick_id(sim, i: int) -> String:
	var id: String = Loadout.quick(sim.loadout, sim.db)[i] if i >= 0 else ""
	return id if _ammo_count(sim, id) > 0 else ""


## 치료·투척·퀵슬롯 버튼에 보일 것 {id, label, enabled, throw}. 빈 칸은 {}
static func quick_state(sim, id: String) -> Dictionary:
	if id == "":
		return {}
	var held := _ammo_count(sim, id) > 0
	return {"id": id, "label": _count_label(sim, id), "throw": sim.db.items[id].has("throw"), "enabled": held and (sim.db.items[id].has("throw") or med_useful(sim, id))}


## 치료·투척·퀵슬롯 버튼 글자: 짧은 이름과 들고 있는 개수 (여러 번 쓰는 약은 남은 횟수)
static func _count_label(sim, id: String) -> String:
	var n := 0
	for s in sim.loadout.backpack + sim.loadout.pouch:
		if s.id == id:
			n += int(s.get("dur", s.qty))
	return "%s %d" % [sim.db.items[id].short, n]
