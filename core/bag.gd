## 가방 창에서 하는 일: 칸 옮기기, 바닥에 버리기, 장비·부착물 바꾸기, 탄을 배낭에 돌려놓기. sim = RaidSim (loadout, crates, defs를 바꾼다).
## 칸과 무게의 규칙은 inventory.gd와 loadout.gd에 있다. 결과는 {ok, reason}.
extends RefCounted

const Combat = preload("res://core/combat.gd")
const Inventory = preload("res://core/inventory.gd")
const Loadout = preload("res://core/loadout.gd")

const WEAPON_SLOTS := ["primary", "secondary", "melee"]  # 교체 순서


## 창에서 칸 하나를 누름: 전리품 -> 배낭(가득이면 주머니), 배낭 -> 열린 상자(없으면 주머니), 주머니 -> 배낭
static func transfer(sim, from: String, index: int) -> Dictionary:
	if sim.outcome != "" or (from == "loot" and sim.opened < 0):
		return {"ok": false, "reason": "열린 상자 없음"}
	var src: Array = sim.crates[sim.opened].items if from == "loot" else sim.loadout[from]
	if index < 0 or index >= src.size():
		return {"ok": false, "reason": "잘못된 칸"}
	var stack: Dictionary = src[index]
	var dests: Array = {"loot": ["backpack", "pouch"], "pouch": ["backpack"],
			"backpack": ["loot"] if sim.opened >= 0 else ["pouch"]}[from]
	for to in dests:
		if to == "loot":
			sim.crates[sim.opened].items.append(stack)
		else:
			var added := Inventory.add(sim.loadout[to], Loadout.capacity(sim.loadout, sim.db, to), sim.db.items, stack)
			if not added.ok:
				continue
			sim.loadout[to] = added.stacks
		src.remove_at(index)
		if from == "loot":
			sim.events.append({"type": "loot", "id": stack.id, "name": sim.db.items[stack.id].name, "qty": int(stack.qty)})
		return {"ok": true}
	sim.events.append({"type": "bag_full"})
	return {"ok": false, "reason": "공간 부족"}


## 끌어 놓기: from의 index 칸을 to의 to_index 자리로 옮긴다. 같은 곳이면 순서만 바꾼다.
## 다른 칸으로 가면 같은 물건끼리 합쳐지고, 새 칸이 생기면 놓은 자리에 둔다.
static func move(sim, from: String, index: int, to: String, to_index: int) -> Dictionary:
	var src = _container(sim, from)
	var dst = _container(sim, to)
	if sim.outcome != "" or src == null or dst == null:
		return {"ok": false, "reason": "열린 상자 없음"}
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
		var added := Inventory.add(dst, Loadout.capacity(sim.loadout, sim.db, to), sim.db.items, stack)
		if not added.ok:
			sim.events.append({"type": "bag_full"})
			return {"ok": false, "reason": "공간 부족"}
		sim.loadout[to] = added.stacks
		if added.stacks.size() > dst.size():
			sim.loadout[to].insert(clampi(to_index, 0, sim.loadout[to].size() - 1), sim.loadout[to].pop_back())
	src.remove_at(index)
	if from == "loot":
		sim.events.append({"type": "loot", "id": stack.id, "name": sim.db.items[stack.id].name, "qty": int(stack.qty)})
	return {"ok": true}


## 버리기: 가방 칸의 물건을 발밑 더미(없으면 새로 만든 더미)에 내려놓는다. 다시 주울 수 있다.
static func drop(sim, from: String, index: int) -> Dictionary:
	if sim.outcome != "" or not from in ["backpack", "pouch"] or index < 0 or index >= sim.loadout[from].size():
		return {"ok": false, "reason": "버릴 수 없음"}
	var stack: Dictionary = sim.loadout[from][index]
	sim.loadout[from].remove_at(index)
	put_down(sim, stack, sim.player.pos)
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


static func _container(sim, name: String):
	if name == "loot":
		return sim.crates[sim.opened].items if sim.opened >= 0 else null
	return sim.loadout[name] if name in ["backpack", "pouch"] else null


## 창에서 장비·부착물·퀵슬롯 바꾸기. method: Loadout의 함수 이름, args: 그 함수의 profile·db 뒤 인자. "loot" = 열린 상자, 없으면 발밑에 버리기.
## 총을 바꾼 칸은 넣어 둔 탄을 돌려놓고 빈 탄창으로 시작한다 (재장전해야 쏜다)
static func gear(sim, method: String, args: Array) -> Dictionary:
	if sim.outcome != "":
		return {"ok": false, "reason": "레이드가 끝났습니다"}
	var p: Dictionary = sim.loadout.duplicate()
	p.loot = sim.crates[sim.opened].items if sim.opened >= 0 else []
	var r: Dictionary = Callable(Loadout, method).callv([p, sim.db] + args)
	if not r.ok:
		return r
	sim.loadout = r.profile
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
