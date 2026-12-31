## 동료의 인벤토리: 넣어 준 장비와 배낭(sim.ally.kit), 꺼낼 수 없는 귀속품(sim.ally.own), 스스로 바꿔 입기, 준 탄, 무게, 둘레의 물건 줍기(수집 명령). sim = RaidSim.
## kit은 내 휴대품(sim.loadout)과 같은 모양이라 칸·무게·탄 계산은 loadout.gd와 supplies.gd를 그대로 쓴다. 가방 창에서 칸을 옮기는 일은 bag.gd가 한다.
extends RefCounted

const Grid = preload("res://core/grid.gd")
const Combat = preload("res://core/combat.gd")
const Inventory = preload("res://core/inventory.gd")
const Loadout = preload("res://core/loadout.gd")
const Supplies = preload("res://core/supplies.gd")
const Interact = preload("res://core/interact.gd")
const Bag = preload("res://core/bag.gd")

const SLOTS := ["primary", "secondary", "melee", "helmet", "armor", "bag"]  # 드론 칸과 안전 주머니는 없다
const GUNS := ["primary", "secondary"]  # 쓰는 순서
const OWN := ""        # 귀속 총을 쓰는 중 (sim.ally.using)
const REACH := 3.0     # 이 안에서만 물건을 주고받는다


## 처음 상태 (Ally.join이 sim.ally에 합친다)
static func make(sim, id: String) -> Dictionary:
	var def: Dictionary = sim.db.allies[id]
	var own := {}
	for k in [["primary", "weapon"], ["helmet", "helmet"], ["armor", "armor"], ["bag", "bag"]]:
		own[k[0]] = Inventory.new_stack(sim.db.items, def[k[1]], 1)
	own.primary.mods = {}
	for m in def.mods:
		own.primary.mods[sim.db.items[m].mod.slot] = m
	var gun := _gun(sim, own.primary, "")
	return {
		"own": own, "kit": {"equipment": {}, "backpack": [], "pouch": []}, "pin": [],  # pin: 내가 직접 놓아 준 칸. 스스로 바꾸지 않는다
		"using": OWN, "gun": gun, "mag": int(gun.mag_size), "load": "",  # using: 쓰는 총의 칸, load: 탄창에 든 탄 (귀속 총은 "", 떨어지지 않는다)
		"pick": -1, "pick_t": 0.0, "tried": {}, "news": "", "rev": 0,  # pick: 주우러 가는 상자, tried: 닿지 못했거나 다 못 담은 상자와 다시 볼 때(남은 시간), news: 알릴 말, rev: 짐이 바뀔 때마다 오른다
	}


# ---------- 장비 ----------

## 그 칸에서 실제로 쓰는 것: 넣어 준 것, 없거나 부서졌으면 귀속품 (없으면 null)
static func worn(sim, slot: String):
	var st = sim.ally.kit.equipment.get(slot)
	return st if st != null and float(st.get("dur", 1.0)) > 0.0 else sim.ally.own.get(slot)


static func slots(sim) -> int:
	return int(sim.db.items[worn(sim, "bag").id].bag.slots)


static func weight(sim) -> float:
	return Loadout.carry_weight(sim.ally.kit, sim.db)


static func limit(sim) -> float:
	return float(sim.db.allies[sim.ally.id].carry)


## 걸음 빠르기의 배율: 과적과 무거운 방어구. 규칙은 나와 같고 한도만 다르다
static func pace(sim) -> float:
	var mult := float(sim.rules.overweight_speed_mult) if weight(sim) > limit(sim) else 1.0
	for slot in ["helmet", "armor"]:
		mult *= float(sim.db.items[worn(sim, slot).id].armor.get("speed_mult", 1.0))
	return mult


## 짐이 바뀔 때마다 부른다. 칸마다 가진 것 가운데 가장 비싼 것을 스스로 쓴다. 귀속품보다 싼 것은 배낭에 둔다
static func changed(sim) -> void:
	var a: Dictionary = sim.ally
	a.rev += 1
	for slot in SLOTS:
		if slot in a.pin:
			continue
		var best := -1
		var top := _worth(sim, slot, a.kit.equipment.get(slot), true)
		for i in a.kit.backpack.size():
			var w := _worth(sim, slot, a.kit.backpack[i], false)
			if w > top:
				best = i
				top = w
		if best < 0:
			continue
		var old = a.kit.equipment.get(slot)
		a.kit.equipment[slot] = a.kit.backpack[best]
		if old == null:
			a.kit.backpack.remove_at(best)
		else:
			a.kit.backpack[best] = old
		_let_go(sim, slot)
		a.news = "swap"
	_draw(sim)


## 바꿔 입을지 견주는 값: 가격. 쏠 탄이 없는 총, 부서진 방어구, 짐이 다 안 들어가는 배낭은 고르지 않는다
static func _worth(sim, slot: String, st, held: bool) -> float:
	var base = sim.ally.own.get("primary" if slot in GUNS else slot)
	var least := float(sim.db.items[base.id].price) if base != null else 0.0
	if st == null:
		return least
	if not Loadout.fits(sim.db, slot, st.id):
		return -1.0
	var useful := true
	if slot in GUNS:
		useful = (held and sim.ally.using == slot and sim.ally.mag > 0) or Supplies.reserve(_as_me(sim), sim.db.items[st.id].weapon) > 0
	elif slot == "bag":
		useful = int(sim.db.items[st.id].bag.slots) >= sim.ally.kit.backpack.size()
	elif st.has("dur"):
		useful = st.dur > 0.0
	return float(sim.db.items[st.id].price) if useful else least if held else -1.0


# ---------- 총과 탄 ----------

## Supplies의 함수들이 동료의 짐을 보게 한다
static func _as_me(sim) -> Dictionary:
	return {"loadout": sim.ally.kit, "db": sim.db, "rules": sim.rules, "player": sim.player}


static func _gun(sim, st: Dictionary, ammo: String) -> Dictionary:
	var w := Combat.apply_mods(sim.db.items[st.id].weapon, st.get("mods", {}).values().map(func(m): return sim.db.items[m].mod))
	return Combat.with_ammo(w, sim.db.items[ammo if ammo != "" else w.ammo].ammo)


## 쏠 수 있는 첫 총을 든다: 주무기, 보조무기, 둘 다 탄이 없으면 귀속 총
static func _draw(sim) -> void:
	var a: Dictionary = sim.ally
	var to := OWN
	for slot in GUNS:
		var st = a.kit.equipment.get(slot)
		if st != null and to == OWN and ((a.using == slot and a.mag > 0) or Supplies.reserve(_as_me(sim), sim.db.items[st.id].weapon) > 0):
			to = slot
	if to == a.using:
		return
	_unload(sim)
	a.using = to
	a.gun = _gun(sim, a.own.primary if to == OWN else a.kit.equipment[to], "")
	a.mag = int(a.gun.mag_size) if to == OWN else 0
	a.reload_left = 0.0 if to == OWN else float(a.gun.reload_sec)
	a.burst = 0


## 그 칸의 물건이 바뀌었다: 들고 있던 총이면 탄을 돌려놓고 귀속 총으로 돌아간다 (다음 _draw가 새로 고른다)
static func _let_go(sim, slot: String) -> void:
	var a: Dictionary = sim.ally
	if slot != a.using or slot == OWN:
		return
	_unload(sim)
	a.using = OWN
	a.gun = _gun(sim, a.own.primary, "")
	a.mag = int(a.gun.mag_size)
	a.reload_left = 0.0


## 탄창에 남은 준 탄을 배낭으로. 자리가 없으면 발밑에
static func _unload(sim) -> void:
	var a: Dictionary = sim.ally
	if a.load != "" and a.mag > 0:
		var stack := Inventory.new_stack(sim.db.items, a.load, a.mag)
		var added := Inventory.add(a.kit.backpack, slots(sim), sim.db.items, stack)
		if added.ok:
			a.kit.backpack = added.stacks
		else:
			Bag.put_down(sim, stack, a.pos)
	a.load = ""
	a.mag = 0


## 지금 든 총에 더 넣을 탄이 있는지
static func can_fill(sim) -> bool:
	return sim.ally.mag < int(sim.ally.gun.mag_size) and (sim.ally.using == OWN or Supplies.reserve(_as_me(sim), sim.ally.gun) > 0)


## 재장전이 끝났다
static func fill(sim) -> void:
	var a: Dictionary = sim.ally
	if a.using == OWN:
		a.mag = int(a.gun.mag_size)
		return
	var id := Supplies.pick_ammo(_as_me(sim), a.gun, a.load)
	if id == "":
		_dry(sim)
		return
	if id != a.load:
		_unload(sim)
		a.load = id
		a.gun = _gun(sim, a.kit.equipment[a.using], id)
	a.mag += Supplies.take_ammo(_as_me(sim), id, int(a.gun.mag_size) - a.mag)
	a.rev += 1


## 한 발 쐈다: 준 총은 닳는다. 탄창이 비었으면 다시 채우거나 다른 총으로 바꾼다
static func spent(sim) -> void:
	var a: Dictionary = sim.ally
	if a.using != OWN:
		var st: Dictionary = a.kit.equipment[a.using]
		st.dur = maxf(0.0, float(st.dur) - float(sim.rules.weapon_wear_per_shot))
	if a.mag > 0:
		return
	if can_fill(sim):
		a.reload_left = float(a.gun.reload_sec)
		a.news = "reload"
	else:
		_dry(sim)


## 준 총의 탄이 떨어졌다: 다른 총을 고른다
static func _dry(sim) -> void:
	changed(sim)
	sim.ally.news = "dry"


## 내가 짐을 넣거나 뺐다: 바꿔 입고, 다 못 담고 온 상자에 다시 가 본다. 좋은 총이 있는데 탄이 없으면 말한다
static func traded(sim) -> void:
	var a: Dictionary = sim.ally
	a.tried = {}
	changed(sim)
	for st in a.kit.backpack:
		var w: Dictionary = sim.db.items[st.id].get("weapon", {})
		if w.has("ammo") and sim.db.items[st.id].price > sim.db.items[a.own.primary.id].price and Supplies.reserve(_as_me(sim), w) == 0:
			a.news = "dry"


## 닳은 총은 더 퍼진다
static func wear_spread(sim) -> float:
	var st = worn(sim, sim.ally.using) if sim.ally.using != OWN else null
	return 1.0 if st == null else Combat.wear_spread(float(st.dur), Inventory.max_durability(sim.db.items[st.id]), sim.rules)


## 한 번에 끊어 쏠 발 수의 배율: 센 총일수록 적게 쏴서, 한 번에 주는 피해가 귀속 총과 비슷하다 (좋은 총을 줘도 서너 배로 세지지 않는다)
static func burst_mult(sim) -> float:
	return minf(1.0, float(_gun(sim, sim.ally.own.primary, "").damage) / float(sim.ally.gun.damage))


# ---------- 건네기 ----------

## 귀속 보급품을 다 준 뒤 내가 맡긴 것에서 건넬 것 {kind, id, qty, from}. 없으면 {}. gun: 내 총, qty: 많아야 이만큼 (둘 다 탄일 때)
static func spare(sim, kind: String, gun: Dictionary, qty: int) -> Dictionary:
	var me := _as_me(sim)
	if kind == "med":
		var id := Supplies.pick_heal(me)
		return {} if id == "" else {"kind": kind, "id": id, "qty": 1, "from": "kit"}
	var id := Supplies.pick_ammo(me, gun, "")
	if id == "":
		return {}
	var left := Inventory.count(sim.ally.kit.backpack, id)
	if sim.ally.using != OWN and Combat.ammo_fits(sim.db.items, sim.ally.gun, id):  # 제가 쏠 한 탄창은 남긴다
		left -= int(sim.ally.gun.mag_size)
	return {} if left <= 0 else {"kind": kind, "id": id, "qty": mini(qty, left), "from": "kit"}


## 맡긴 것에서 하나를 꺼낸다. 여러 번 쓰는 약은 쓰던 그대로. 그새 없어졌으면 {}
static func pull(sim, id: String, qty: int) -> Dictionary:
	var kit: Dictionary = sim.ally.kit
	var i: int = kit.backpack.find_custom(func(s): return s.id == id)
	if i < 0:
		return {}
	var out: Dictionary
	if kit.backpack[i].has("dur"):
		out = kit.backpack[i]
		kit.backpack.remove_at(i)
	else:
		out = Inventory.new_stack(sim.db.items, id, mini(qty, Inventory.count(kit.backpack, id)))
		kit.backpack = Inventory.remove(kit.backpack, id, out.qty).stacks
	traded(sim)
	return out


# ---------- 가방 창 ----------

## 물건을 주고받을 수 있는지: 같은 층, 벽 없이 REACH 안. 쓰러져 있어도 된다
static func near(sim) -> bool:
	var a: Dictionary = sim.ally
	return not a.is_empty() and sim.floor_of(a.pos) == sim.floor_of(sim.player.pos) and a.pos.distance_to(sim.player.pos) <= REACH \
			and Grid.line_of_sight(sim.layout.walls, sim.layout.size, sim.player.pos, a.pos)


## 창이 그릴 것. 혼자면 {}
static func view(sim) -> Dictionary:
	var a: Dictionary = sim.ally
	if a.is_empty():
		return {}
	var def: Dictionary = sim.db.allies[a.id]
	var mine: Dictionary = sim.defs.get(sim.player.slot, {}).get("weapon", {})
	var gun: Dictionary = mine if mine.has("ammo") else a.gun
	var gifts := []  # 귀속 보급품
	for g in [[gun.ammo, int(a.gifts.ammo) * int(def.ammo_mags) * int(gun.mag_size)], [def.med, int(a.gifts.med)]]:
		if g[1] > 0:
			gifts.append({"id": g[0], "qty": g[1]})
	return {"name": def.name, "near": near(sim), "rev": a.rev, "weight": weight(sim), "limit": limit(sim), "slots": slots(sim),
			"equipment": a.kit.equipment, "backpack": a.kit.backpack, "own": a.own, "gifts": gifts}


## 동료의 장비 칸에서 빼서 내 배낭(가득이면 주머니)으로
static func take(sim, slot: String) -> Dictionary:
	var kit: Dictionary = sim.ally.get("kit", {})
	if sim.outcome != "" or not near(sim) or kit.equipment.get(slot) == null:
		return {"ok": false, "reason": "손이 닿지 않습니다"}
	if slot == "bag" and kit.backpack.size() > int(sim.db.items[sim.ally.own.bag.id].bag.slots):
		return {"ok": false, "reason": "배낭을 먼저 비우세요"}
	for c in ["backpack", "pouch"]:
		var added := Inventory.add(sim.loadout[c], Loadout.capacity(sim.loadout, sim.db, c), sim.db.items, kit.equipment[slot])
		if added.ok:
			sim.loadout[c] = added.stacks
			kit.equipment[slot] = null
			sim.ally.pin.erase(slot)
			_let_go(sim, slot)
			traded(sim)
			return {"ok": true}
	return {"ok": false, "reason": "공간 부족"}


## from(내 배낭·주머니, 열린 상자, 동료의 배낭)의 물건을 동료의 장비 칸에 직접 놓는다. 있던 것은 그 자리로 돌아온다. 값이 싸도 그것을 쓴다
static func put_on(sim, from: String, index: int, slot: String) -> Dictionary:
	var src = Bag.container(sim, from)
	if sim.outcome != "" or not near(sim) or src == null or not slot in SLOTS:
		return {"ok": false, "reason": "손이 닿지 않습니다"}
	var kit: Dictionary = sim.ally.kit
	var r := Loadout.equip({"equipment": kit.equipment, "loot": src}, sim.db, "loot", index, slot)
	if not r.ok:
		return r
	var held: int = kit.backpack.size() if from != "mate" else r.profile.loot.size()
	if slot == "bag" and held > int(sim.db.items[r.profile.equipment.bag.id].bag.slots):
		return {"ok": false, "reason": "배낭을 먼저 비우세요"}
	kit.equipment = r.profile.equipment
	Bag.refill(sim, from, r.profile.loot)
	if not slot in sim.ally.pin:
		sim.ally.pin.append(slot)
	_let_go(sim, slot)
	traded(sim)
	return {"ok": true}


# ---------- 줍기 ----------

## 수집 명령: 다음에 주울 상자나 시체 (-1 없음). 나를 기준으로 같은 층 collect_range 안, 동료에게 가까운 것부터. 내가 버린 더미와 내가 뒤지는 상자는 건드리지 않는다
static func seek(sim) -> int:
	var a: Dictionary = sim.ally
	if full(sim):
		return -1
	var far := float(sim.db.allies[a.id].collect_range)
	var best := -1
	var best_d := INF
	for i in sim.crates.size():
		var c: Dictionary = sim.crates[i]
		if sim.time_left > a.tried.get(i, INF) or c.get("pile", false) or i == sim.opened or i == sim.player.search or (c.items != null and c.items.is_empty()) \
				or sim.floor_of(c.pos) != sim.floor_of(sim.player.pos) or c.pos.distance_to(sim.player.pos) > far:
			continue
		var d: float = c.pos.distance_to(a.pos) - (2.0 if i == a.pick else 0.0)
		if d < best_d:
			best = i
			best_d = d
	return best


## 더 담을 칸이나 무게가 없는지
static func full(sim) -> bool:
	return sim.ally.kit.backpack.size() >= slots(sim) or weight(sim) >= limit(sim)


## 손이 닿는 상자의 물건을 비싼 것부터 담는다. 칸이나 무게 한도를 넘는 것은 두고 온다
static func loot(sim, i: int) -> void:
	var a: Dictionary = sim.ally
	Interact.fill(sim, i)
	var c: Dictionary = sim.crates[i]
	var room := limit(sim) - weight(sim)
	var all: Array = c.items.duplicate()
	all.sort_custom(func(x, y): return float(sim.db.items[x.id].price) * x.qty > float(sim.db.items[y.id].price) * y.qty)
	for st in all:
		var kg := Inventory.weight([st], sim.db.items)
		var added := Inventory.add(a.kit.backpack, slots(sim), sim.db.items, st)
		if kg > room or not added.ok:
			continue
		room -= kg
		a.kit.backpack = added.stacks
		c.items.remove_at(c.items.find_custom(func(s): return is_same(s, st)))
		sim.events.append({"type": "mate_loot", "name": sim.db.items[st.id].name, "qty": int(st.qty)})
	changed(sim)
	a.pick = -1
	if not c.items.is_empty():
		a.tried[i] = -INF  # 짐이나 명령이 바뀔 때까지
		a.news = "full"


## 함께 탈출했을 때 내 것이 되는 짐: 배낭과 입은 것, 탄창의 준 탄 (귀속품은 빼고)
static func haul(sim) -> Array:
	var a: Dictionary = sim.ally
	var out: Array = a.kit.equipment.values().filter(func(s): return s != null) + a.kit.backpack
	return out + [Inventory.new_stack(sim.db.items, a.load, a.mag)] if a.load != "" and a.mag > 0 else out
