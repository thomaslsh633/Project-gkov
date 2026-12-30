## 거점 시설 업그레이드. 레벨마다 비용(플레이어 레벨 조건 + 크레딧 + 창고의 재료)과 효과(규칙 값 덮어쓰기)가 있다.
## 프로필에는 시설별 레벨만 둔다: profile.facilities = {id: level}. 순수 함수만.
extends RefCounted

const Inventory = preload("res://core/inventory.gd")
const Progress = preload("res://core/progress.gd")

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


## 비용 {level, credits, items: 모두 선택}을 치르지 못하는 이유. 치를 수 있으면 "" (시설, 제작, 스킬이 함께 쓴다)
static func lack(profile: Dictionary, db: Dictionary, cost: Dictionary) -> String:
	if Progress.level(profile, db) < int(cost.get("level", 1)):
		return "레벨 %d부터" % int(cost.level)
	if int(profile.credits) < int(cost.get("credits", 0)):
		return "크레딧 부족"
	if cost.get("items", []).any(func(it): return Inventory.count(profile.stash, it.id) < int(it.qty)):
		return "재료 부족"
	return ""


## 비용을 뺀 새 프로필
static func pay(profile: Dictionary, db: Dictionary, cost: Dictionary) -> Dictionary:
	var why := lack(profile, db, cost)
	if why != "":
		return {"ok": false, "profile": profile, "reason": why}
	var p := profile.duplicate(true)
	for it in cost.get("items", []):
		p.stash = Inventory.remove(p.stash, it.id, int(it.qty)).stacks
	p.credits = int(p.credits) - int(cost.get("credits", 0))
	return {"ok": true, "profile": p}


static func upgrade(profile: Dictionary, db: Dictionary, id: String) -> Dictionary:
	if not db.facilities.has(id):
		return {"ok": false, "profile": profile, "reason": "알 수 없는 시설"}
	var next = next_level(profile, db, id)
	if next == null:
		return {"ok": false, "profile": profile, "reason": "최고 레벨"}
	var r := pay(profile, db, next)
	if r.ok:
		r.profile.facilities[id] = level(profile, id) + 1
	return r
