## 출격·정산 규칙. 장비가 '위험 상태'가 되는 시점을 한곳에서 정한다.
##  - 출격: profile.raid를 채운 프로필을 즉시 저장한다 (호출 측 책임).
##  - 레이드 중 변화(루팅, 소모)는 loadout 사본에만 쌓이고 저장되지 않는다.
##  - 정산: extracted = 사본 그대로 반영, 동료가 든 짐은 창고로 / died = 안전 주머니만 보존 /
##          abandoned(앱 강제 종료 뒤 재실행) = 출격 전 안전 주머니만 보존.
extends RefCounted

const Facilities = preload("res://core/facilities.gd")
const Inventory = preload("res://core/inventory.gd")

const OUTCOMES := ["extracted", "died", "abandoned"]


## 다음 출격의 시간·날씨: 지역의 conditions를 출격 횟수대로 돌아가며 쓴다 (저장할 것 없이 출격 전에 보여 줄 수 있다)
static func condition(db: Dictionary, map_id: String, raids: int) -> Dictionary:
	var cycle: Array = db.maps[map_id].conditions
	return db.conditions[cycle[raids % cycle.size()]]


## 전역 설정에서 고른 난이도의 값. range가 있는 난이도(직접 설정)는 값마다 설정에서 고른 비율을 곱한다
static func difficulty(db: Dictionary, settings: Dictionary) -> Dictionary:
	var d := _chosen(db, settings)
	if not d.has("range"):
		return d
	var out := d.duplicate()
	for k in enemy_keys(d):
		out[k] = float(d[k]) * custom(db, settings, k)
	return out


## 난이도 '직접 설정'이 바꾸는 내 능력치의 비율 {능력치 id: 배} (Skills.tune). 다른 난이도면 빈 사전
static func mine(db: Dictionary, settings: Dictionary) -> Dictionary:
	var out := {}
	for k in _chosen(db, settings).get("mine", []):
		out[k] = custom(db, settings, k)
	return out


## 직접 설정에서 고른 비율 하나 (1 = 100%)
static func custom(db: Dictionary, settings: Dictionary, key: String) -> float:
	var limit: Array = db.difficulty.custom.range
	return clampf(float(settings.get("custom", {}).get(key, 1.0)), float(limit[0]), float(limit[1]))


static func enemy_keys(d: Dictionary) -> Array:
	return d.keys().filter(func(k): return k.begins_with("enemy_"))


static func _chosen(db: Dictionary, settings: Dictionary) -> Dictionary:
	return db.difficulty.get(settings.get("difficulty", ""), db.difficulty.normal)


## 동료 id가 이번 출격에 함께 가지 못하는 이유. 갈 수 있으면 "" (고른 동료는 profile.ally.id)
## shortcut: 쉬는 판 수는 하나뿐이다, 둘째 대원이 생기면 대원마다 따로 센다
static func ally_lack(profile: Dictionary, db: Dictionary, id: String) -> String:
	if not db.allies.has(id):
		return "동료 없음"
	if int(profile.ally.rest) > 0:
		return "%d판 쉬는 중" % int(profile.ally.rest)
	return Facilities.lack(profile, db, {"level": db.allies[id].level, "credits": db.allies[id].cost})


## 함께 갈 동료를 고른다 ("" = 혼자)
static func pick_ally(profile: Dictionary, db: Dictionary, id: String) -> Dictionary:
	if id != "" and not db.allies.has(id):
		return {"ok": false, "profile": profile, "reason": "알 수 없는 동료"}
	var p := profile.duplicate(true)
	p.ally.id = id
	return {"ok": true, "profile": p}


static func deploy(profile: Dictionary, db: Dictionary, map_id: String) -> Dictionary:
	if profile.raid != null:
		return {"ok": false, "profile": profile, "reason": "이미 레이드 중"}
	if not db.maps.has(map_id):
		return {"ok": false, "profile": profile, "reason": "알 수 없는 지역"}
	var p := profile.duplicate(true)
	p.raid = {"map_id": map_id}
	var loadout := {
		"equipment": p.equipment.duplicate(true),
		"backpack": p.backpack.duplicate(true),
		"pouch": p.pouch.duplicate(true),
		"quick": p.get("quick", []).duplicate(),
		"facilities": p.get("facilities", {}).duplicate(),  # 안전 주머니 칸 수
	}
	if ally_lack(p, db, p.ally.id) == "":
		var def: Dictionary = db.allies[p.ally.id]
		p.credits = int(p.credits) - int(def.cost)
		p.raid.ally_rest = int(def.rest_raids[0])  # 정산하지 못하고 끝나면 (앱 강제 종료) 내가 쓰러진 것과 같다
		loadout.ally = p.ally.id
	return {"ok": true, "profile": p, "loadout": loadout}


static func settle(profile: Dictionary, db: Dictionary, outcome: String, loadout: Dictionary) -> Dictionary:
	if profile.raid == null or not outcome in OUTCOMES:
		return {"ok": false, "profile": profile, "reason": "정산할 레이드 없음"}
	var p := profile.duplicate(true)
	match outcome:
		"extracted":
			p.equipment = loadout.equipment.duplicate(true)
			p.backpack = loadout.backpack.duplicate(true)
			p.pouch = loadout.pouch.duplicate(true)
			for s in loadout.get("ally_loot", []):  # 창고가 가득이어도 잃지 않는다: 넘친 창고는 비우기 전까지 더 넣지 못할 뿐이다
				p.stash = Inventory.add(p.stash, 1 << 20, db.items, s).stacks
			p.stats.extracted = int(p.stats.extracted) + 1
		"died", "abandoned":
			for slot in p.equipment:
				p.equipment[slot] = null
			p.backpack = []
			if outcome == "died":
				p.pouch = loadout.pouch.duplicate(true)
			p.stats.died = int(p.stats.died) + 1
	if outcome != "abandoned" and loadout.has("quick"):  # 등록만 남는다 (물건이 아니다)
		p.quick = loadout.quick.duplicate()
	p.ally.rest = int(loadout.get("ally_rest", p.raid.ally_rest)) if p.raid.has("ally_rest") else maxi(0, int(p.ally.rest) - 1)  # 동료 없이 나간 판마다 한 판씩 쉰다
	p.stats.raids = int(p.stats.raids) + 1
	p.raid = null
	return {"ok": true, "profile": p}
