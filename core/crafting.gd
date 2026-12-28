## 작업대 제작: 창고의 재료를 쓰고 결과물을 창고에 넣는다. data/recipes.json의 id가 곧 만드는 아이템. 순수 함수만.
extends RefCounted

const Inventory = preload("res://core/inventory.gd")
const Loadout = preload("res://core/loadout.gd")
const Facilities = preload("res://core/facilities.gd")


static func craft(profile: Dictionary, db: Dictionary, id: String) -> Dictionary:
	if not db.recipes.has(id):
		return {"ok": false, "profile": profile, "reason": "알 수 없는 제작법"}
	var r := Facilities.pay(profile, db, db.recipes[id])
	if not r.ok:
		return r
	var added := Inventory.add(r.profile.stash, Loadout.capacity(profile, db, "stash"), db.items,
			Inventory.new_stack(db.items, id, int(db.recipes[id].qty)))
	if not added.ok:
		return {"ok": false, "profile": profile, "reason": "창고 공간 부족"}
	r.profile.stash = added.stacks
	return r
