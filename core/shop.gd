## 상인 거래. 순수 함수: 새 프로필을 담은 결과를 반환한다.
extends RefCounted

const Inventory = preload("res://core/inventory.gd")
const Loadout = preload("res://core/loadout.gd")


static func buy(profile: Dictionary, db: Dictionary, trader_id: String, item_id: String, qty: int) -> Dictionary:
	var trader = db.traders.get(trader_id)
	if trader == null or not item_id in trader.stock:
		return {"ok": false, "profile": profile, "reason": "판매하지 않는 물건"}
	if qty <= 0:
		return {"ok": false, "profile": profile, "reason": "수량 오류"}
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
	return {"ok": true, "profile": p}


static func sell_value(db: Dictionary, stack: Dictionary) -> int:
	return int(floor(int(db.items[stack.id].price) * int(stack.qty) * float(db.rules.sell_price_mult)))


## 창고의 index 스택을 통째로 판매.
static func sell(profile: Dictionary, db: Dictionary, index: int) -> Dictionary:
	var taken := Inventory.take_at(profile.stash, index)
	if not taken.ok:
		return {"ok": false, "profile": profile, "reason": taken.reason}
	var p := profile.duplicate(true)
	p.stash = taken.stacks
	p.credits = int(p.credits) + sell_value(db, taken.stack)
	return {"ok": true, "profile": p}
