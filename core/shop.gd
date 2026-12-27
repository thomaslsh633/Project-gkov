## 상인 거래. 순수 함수: 새 프로필을 담은 결과를 반환한다.
extends RefCounted

const Inventory = preload("res://core/inventory.gd")
const Loadout = preload("res://core/loadout.gd")


## 상인 재고는 출격 restock_raids회마다 다시 찬다 (시간이 아니라 레이드 횟수 기준, 결정).
## 프로필에는 상인별 {period: 갱신 주기 번호, bought: {id: 산 개수}}만 둔다. 주기가 바뀌면 bought는 무효.
static func _period(profile: Dictionary, trader: Dictionary) -> int:
	return int(profile.stats.raids) / int(trader.restock_raids)


static func restock_in(profile: Dictionary, db: Dictionary, trader_id: String) -> int:
	var n := int(db.traders[trader_id].restock_raids)
	return n - int(profile.stats.raids) % n


static func _entry(trader: Dictionary, item_id: String):
	for e in trader.stock:
		if e.id == item_id:
			return e
	return null


static func _bought(profile: Dictionary, trader_id: String, trader: Dictionary) -> Dictionary:
	var state: Dictionary = profile.traders.get(trader_id, {})
	return state.get("bought", {}) if int(state.get("period", -1)) == _period(profile, trader) else {}


static func stock_left(profile: Dictionary, db: Dictionary, trader_id: String, item_id: String) -> int:
	var trader = db.traders.get(trader_id)
	var entry = null if trader == null else _entry(trader, item_id)
	if entry == null:
		return 0
	return maxi(0, int(entry.qty) - int(_bought(profile, trader_id, trader).get(item_id, 0)))


static func buy(profile: Dictionary, db: Dictionary, trader_id: String, item_id: String, qty: int) -> Dictionary:
	var trader = db.traders.get(trader_id)
	if trader == null or _entry(trader, item_id) == null:
		return {"ok": false, "profile": profile, "reason": "판매하지 않는 물건"}
	if qty <= 0:
		return {"ok": false, "profile": profile, "reason": "수량 오류"}
	if qty > stock_left(profile, db, trader_id, item_id):
		return {"ok": false, "profile": profile, "reason": "재고 부족"}
	var cost := int(db.items[item_id].price) * qty
	if int(profile.credits) < cost:
		return {"ok": false, "profile": profile, "reason": "크레딧 부족"}
	var added := Inventory.add(profile.stash, Loadout.capacity(profile, db, "stash"), db.items,
			Inventory.new_stack(db.items, item_id, qty))
	if not added.ok:
		return {"ok": false, "profile": profile, "reason": added.reason}
	var p := profile.duplicate(true)
	p.stash = added.stacks
	p.credits = int(p.credits) - cost
	var bought := _bought(profile, trader_id, trader).duplicate()
	bought[item_id] = int(bought.get(item_id, 0)) + qty
	p.traders[trader_id] = {"period": _period(profile, trader), "bought": bought}
	return {"ok": true, "profile": p}


static func sell_value(db: Dictionary, stack: Dictionary) -> int:
	var def: Dictionary = db.items[stack.id]
	var price := int(def.price) * int(stack.qty)
	if def.has("consumable") and stack.has("dur"):  # 쓰다 만 약은 남은 횟수만큼만 쳐 준다
		price = int(price * float(stack.dur) / Inventory.max_durability(def))
	for m in stack.get("mods", {}).values():  # 달린 부착물도 함께 팔린다
		price += int(db.items[m].price)
	return int(floor(price * float(db.rules.sell_price_mult)))


## 총 수리비: 닳은 비율 × 가격 × repair_price_mult (수리할 게 없으면 0)
static func repair_cost(db: Dictionary, stack: Dictionary) -> int:
	var def: Dictionary = db.items[stack.id]
	if not def.has("weapon") or not stack.has("dur"):
		return 0
	var max_dur := Inventory.max_durability(def)
	return int(ceil((max_dur - float(stack.dur)) / max_dur * float(def.price) * float(db.rules.repair_price_mult)))


## src: "slot"(key = 장착 칸) 또는 컨테이너(key = 칸 번호)
static func repair(profile: Dictionary, db: Dictionary, src: String, key) -> Dictionary:
	var p := profile.duplicate(true)
	var stack = null
	if src == "slot":
		stack = p.equipment.get(str(key))
	elif src in Loadout.CONTAINERS and int(key) >= 0 and int(key) < p[src].size():
		stack = p[src][int(key)]
	if stack == null:
		return {"ok": false, "profile": profile, "reason": "잘못된 칸"}
	var cost := repair_cost(db, stack)
	if cost <= 0:
		return {"ok": false, "profile": profile, "reason": "수리할 필요 없음"}
	if int(p.credits) < cost:
		return {"ok": false, "profile": profile, "reason": "크레딧 부족"}
	stack.dur = Inventory.max_durability(db.items[stack.id])
	p.credits = int(p.credits) - cost
	return {"ok": true, "profile": p}


## 창고의 index 스택을 통째로 판매.
static func sell(profile: Dictionary, db: Dictionary, index: int) -> Dictionary:
	var taken := Inventory.take_at(profile.stash, index)
	if not taken.ok:
		return {"ok": false, "profile": profile, "reason": taken.reason}
	var p := profile.duplicate(true)
	p.stash = taken.stacks
	p.credits = int(p.credits) + sell_value(db, taken.stack)
	return {"ok": true, "profile": p}
