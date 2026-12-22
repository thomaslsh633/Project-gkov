## 거점 시설 업그레이드. 레벨마다 비용(크레딧 + 창고의 재료)과 효과(규칙 값 덮어쓰기)가 있다.
## 프로필에는 시설별 레벨만 둔다: profile.facilities = {id: level}. 순수 함수만.
extends RefCounted

const Inventory = preload("res://core/inventory.gd")

## 시설 효과로 바꿀 수 있는 규칙 키
const EFFECT_KEYS := ["stash_slots", "safe_pouch_slots"]


static func level(profile: Dictionary, id: String) -> int:
	return int(profile.get("facilities", {}).get(id, 0))


## 규칙 값 = rules의 기본값과 지은 레벨들의 효과 중 가장 큰 값
static func rule(profile: Dictionary, db: Dictionary, key: String) -> int:
	var value := int(db.rules[key])
	for id in db.get("facilities", {}):
		var levels: Array = db.facilities[id].levels
		for i in mini(level(profile, id), levels.size()):
			value = maxi(value, int(levels[i].effect.get(key, value)))
	return value


## 다음 레벨 정의 (최고 레벨이면 null)
static func next_level(profile: Dictionary, db: Dictionary, id: String):
	var levels: Array = db.facilities[id].levels
	var lv := level(profile, id)
	return levels[lv] if lv < levels.size() else null


static func can_afford(profile: Dictionary, cost: Dictionary) -> bool:
	if int(profile.credits) < int(cost.credits):
		return false
	return cost.items.all(func(it): return Inventory.count(profile.stash, it.id) >= int(it.qty))


static func upgrade(profile: Dictionary, db: Dictionary, id: String) -> Dictionary:
	if not db.facilities.has(id):
		return {"ok": false, "profile": profile, "reason": "알 수 없는 시설"}
	var next = next_level(profile, db, id)
	if next == null:
		return {"ok": false, "profile": profile, "reason": "최고 레벨"}
	if not can_afford(profile, next):
		return {"ok": false, "profile": profile, "reason": "크레딧이나 재료가 부족합니다"}
	var p := profile.duplicate(true)
	for it in next.items:
		p.stash = Inventory.remove(p.stash, it.id, int(it.qty)).stacks
	p.credits = int(p.credits) - int(next.credits)
	p.facilities[id] = level(profile, id) + 1
	return {"ok": true, "profile": p}
