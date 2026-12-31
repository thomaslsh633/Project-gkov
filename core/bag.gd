## 가방 창에서 하는 일: 칸 옮기기, 바닥에 버리기, 장비·부착물 바꾸기, 탄을 배낭에 돌려놓기. sim = RaidSim (loadout, crates, defs, 동료의 짐을 바꾼다).
## 자리 이름은 backpack, pouch, loot(열린 상자), mate(동료의 배낭: 곁에 있을 때만). 칸과 무게의 규칙은 inventory.gd와 loadout.gd에 있다. 결과는 {ok, reason}.
extends RefCounted

const Combat = preload("res://core/combat.gd")
const Inventory = preload("res://core/inventory.gd")
const Loadout = preload("res://core/loadout.gd")
const AllyBag = preload("res://core/ally_bag.gd")

const WEAPON_SLOTS := ["primary", "secondary", "melee"]  # 교체 순서


## 창에서 칸 하나를 누름: 전리품과 동료의 배낭 -> 배낭(가득이면 주머니), 배낭 -> 열린 상자(없으면 주머니), 주머니 -> 배낭. 동료의 창을 열었으면 내 것은 동료에게
static func transfer(sim, from: String, index: int) -> Dictionary:
	var src = container(sim, from)
	if sim.outcome != "" or src == null:
		return {"ok": false, "reason": _out_of_reach(from)}
	if index < 0 or index >= src.size():
		return {"ok": false, "reason": "잘못된 칸"}
	var stack: Dictionary = src[index]
	var dests: Array = {"loot": ["backpack", "pouch"], "mate": ["backpack", "pouch"], "pouch": ["backpack"],
			"backpack": ["loot"] if sim.opened >= 0 else ["pouch"]}[from]
	if sim.trade and from != "mate":
		dests = ["mate"]
	for to in dests:
		var dst = container(sim, to)
		if dst == null:
			return {"ok": false, "reason": _out_of_reach(to)}
		if to == "loot":
			dst.append(stack)
		else:
			var added := Inventory.add(dst, _slots(sim, to), sim.db.items, stack)
			if not added.ok:
				continue
			refill(sim, to, added.stacks)
		src.remove_at(index)
		_moved(sim, from, to, stack)
		return {"ok": true}
	sim.events.append({"type": "bag_full"})
	return {"ok": false, "reason": "공간 부족"}


## 끌어 놓기: from의 index 칸을 to의 to_index 자리로 옮긴다. 같은 곳이면 순서만 바꾼다.
## 다른 칸으로 가면 같은 물건끼리 합쳐지고, 새 칸이 생기면 놓은 자리에 둔다.
static func move(sim, from: String, index: int, to: String, to_index: int) -> Dictionary:
	var src = container(sim, from)
	var dst = container(sim, to)
	if sim.outcome != "" or src == null or dst == null:
		return {"ok": false, "reason": _out_of_reach(from if src == null else to)}
	if index < 0 or index >= src.size():
		return {"ok": false, "reason": "잘못된 칸"}
	var stack: Dictionary = src[index]
	if from == to:
		src.remove_at(index)
		src.insert(clampi(to_index, 0, src.size()), stack)
		return {"ok": true}
	if to == "loot":
		dst.insert(clampi(to_index, 0, dst.size()), stack)
	else:
		var added := Inventory.add(dst, _slots(sim, to), sim.db.items, stack)
		if not added.ok:
			sim.events.append({"type": "bag_full"})
			return {"ok": false, "reason": "공간 부족"}
		if added.stacks.size() > dst.size():
			added.stacks.insert(clampi(to_index, 0, added.stacks.size() - 1), added.stacks.pop_back())
		refill(sim, to, added.stacks)
	src.remove_at(index)
	_moved(sim, from, to, stack)
	return {"ok": true}


## 다른 곳으로 옮긴 뒤: 상자에서 내가 꺼낸 것은 알리고, 동료의 짐이 바뀌었으면 동료가 바꿔 입는다
static func _moved(sim, from: String, to: String, stack: Dictionary) -> void:
	if from == "loot":
		sim.events.append({"type": "loot", "id": stack.id, "name": sim.db.items[stack.id].name, "qty": int(stack.qty)})
	if "mate" in [from, to]:
		AllyBag.traded(sim)


## 버리기: 가방 칸의 물건을 발밑 더미(없으면 새로 만든 더미)에 내려놓는다. 다시 주울 수 있다.
static func drop(sim, from: String, index: int) -> Dictionary:
	var src = container(sim, from)
	if sim.outcome != "" or from == "loot" or src == null or index < 0 or index >= src.size():
		return {"ok": false, "reason": "버릴 수 없음"}
	var stack: Dictionary = src[index]
	src.remove_at(index)
	put_down(sim, stack, sim.player.pos)
	if from == "mate":
		AllyBag.traded(sim)
	return {"ok": true}


## 그 자리의 더미에 내려놓는다. 없으면 새로 만든다
static func put_down(sim, stack: Dictionary, at: Vector2) -> void:
	var pile := -1
	for i in sim.crates.size():
		if sim.crates[i].get("pile", false) and sim.crates[i].pos.distance_to(at) < 0.6:
			pile = i
	if pile < 0:
		sim.crates.append({"pos": at, "table": "", "items": [], "search_sec": 0.0, "body": false, "pile": true})
		pile = sim.crates.size() - 1
	sim.crates[pile].items.append(stack)
	sim.events.append({"type": "dropped", "index": pile})


## 그 자리의 스택 배열. 열린 상자가 없거나 동료가 멀면 null
static func container(sim, name: String):
	if name == "loot":
		return sim.crates[sim.opened].items if sim.opened >= 0 else null
	if name == "mate":
		return sim.ally.kit.backpack if AllyBag.near(sim) else null
	return sim.loadout[name] if name in ["backpack", "pouch"] else null


static func refill(sim, name: String, stacks: Array) -> void:
	if name == "loot":
		sim.crates[sim.opened].items = stacks
	elif name == "mate":
		sim.ally.kit.backpack = stacks
	else:
		sim.loadout[name] = stacks


static func _slots(sim, name: String) -> int:
	return AllyBag.slots(sim) if name == "mate" else Loadout.capacity(sim.loadout, sim.db, name)


static func _out_of_reach(name: String) -> String:
	return "손이 닿지 않습니다" if name == "mate" else "열린 상자 없음"


## 창에서 장비·부착물·퀵슬롯 바꾸기. method: Loadout의 함수 이름, args: 그 함수의 profile·db 뒤 인자. "loot" = 열린 상자, 없으면 발밑에 버리기, "mate" = 곁에 있는 동료의 배낭.
## 동료의 장비 칸은 mate_take [칸]과 mate_wear [자리, 번호, 칸] (AllyBag).
## 총을 바꾼 칸은 넣어 둔 탄을 돌려놓고 빈 탄창으로 시작한다 (재장전해야 쏜다)
static func gear(sim, method: String, args: Array) -> Dictionary:
	if sim.outcome != "":
		return {"ok": false, "reason": "레이드가 끝났습니다"}
	if method == "mate_take":
		return AllyBag.take(sim, args[0])
	if method == "mate_wear":
		return AllyBag.put_on(sim, args[0], args[1], args[2])
	var p: Dictionary = sim.loadout.duplicate()
	p.loot = sim.crates[sim.opened].items if sim.opened >= 0 else []
	var mate = container(sim, "mate")
	if mate != null:
		p.mate = mate
		p.mate_slots = AllyBag.slots(sim)
	var r: Dictionary = Callable(Loadout, method).callv([p, sim.db] + args)
	if not r.ok:
		return r
	sim.loadout = r.profile
	if mate != null:
		if sim.loadout.mate != mate:
			sim.ally.kit.backpack = sim.loadout.mate
			AllyBag.traded(sim)
		sim.loadout.erase("mate")
		sim.loadout.erase("mate_slots")
	if sim.opened >= 0:
		sim.crates[sim.opened].items = sim.loadout.loot
	else:
		for stack in sim.loadout.loot:
			put_down(sim, stack, sim.player.pos)
	sim.loadout.erase("loot")
	if not method in ["equip", "unequip", "attach", "detach"]:
		return r
	var swapped: String = args[2] if method == "equip" else args[0] if method == "unequip" else ""
	if sim.player.mag.has(swapped):
		return_rounds(sim, sim.player.ammo[swapped], sim.player.mag[swapped])
		sim.player.mag.erase(swapped)
	for s in WEAPON_SLOTS:
		fit_gun(sim, s)
	if not sim.player.mag.has(sim.player.slot):
		sim.player.slot = WEAPON_SLOTS.filter(func(s): return sim.player.mag.has(s)).reduce(func(a, b): return a if a != "" else b, "")
	sim.player.reload_left = 0.0
	sim.player.burst_left = 0
	return r


## 무기 칸의 수치를 부착물과 내 능력치까지 넣어 다시 계산한다. 탄창이 작아졌으면 넘치는 탄을 돌려놓고, 빈 칸이면 지운다
static func fit_gun(sim, slot: String) -> void:
	var st = sim.loadout.equipment.get(slot)
	if st == null:
		sim.defs.erase(slot)
		sim.player.mag.erase(slot)
		sim.player.ammo.erase(slot)
		return
	var d: Dictionary = sim.db.items[st.id].duplicate()
	if d.weapon.has("mag_size"):
		d.weapon = Combat.apply_mods(d.weapon, st.get("mods", {}).values().map(func(m): return sim.db.items[m].mod))
	d.weapon = Combat.in_my_hands(d.weapon, sim.rules.me)
	sim.defs[slot] = d
	if not sim.player.mag.has(slot):
		sim.player.mag[slot] = 0
		sim.player.ammo[slot] = ""
	var extra: int = sim.player.mag[slot] - int(d.weapon.get("mag_size", 0))
	if extra > 0:
		sim.player.mag[slot] -= extra
		return_rounds(sim, sim.player.ammo[slot], extra)


## 탄창의 탄을 배낭(없으면 주머니)으로 돌려놓는다. 자리가 없으면 발밑에 내려놓는다 (레이드가 끝났으면 버려진다)
static func return_rounds(sim, id: String, n: int) -> void:
	if n > 0 and id != "":
		stow(sim, Inventory.new_stack(sim.db.items, id, n))


## 배낭(없으면 주머니)에 넣는다. 자리가 없으면 발밑에 내려놓는다
static func stow(sim, stack: Dictionary) -> void:
	for c in ["backpack", "pouch"]:
		var added := Inventory.add(sim.loadout[c], Loadout.capacity(sim.loadout, sim.db, c), sim.db.items, stack)
		if added.ok:
			sim.loadout[c] = added.stacks
			return
	if sim.outcome == "":
		put_down(sim, stack, sim.player.pos)
