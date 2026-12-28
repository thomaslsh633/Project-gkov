## 의뢰(퀘스트). 목표 3종: collect(창고에서 제출), kill(적 처치), extract(지역에서 생환).
## 프로필에는 받은 의뢰만 둔다: profile.quests = {id: {state: "active"|"claimed", progress: int}}.
## 상태(status): locked(선행 미완) / available / active / ready(목표 달성) / claimed. 순수 함수만.
extends RefCounted

const Inventory = preload("res://core/inventory.gd")
const Loadout = preload("res://core/loadout.gd")

const GOALS := ["collect", "kill", "extract"]


static func status(profile: Dictionary, db: Dictionary, id: String) -> String:
	var q: Dictionary = db.quests[id]
	var st = profile.quests.get(id)
	if st == null:
		var req: String = q.get("requires", "")
		return "available" if req == "" or profile.quests.get(req, {}).get("state") == "claimed" else "locked"
	if st.state == "claimed":
		return "claimed"
	return "ready" if progress(profile, db, id) >= int(q.goal.qty) else "active"


## 수집 목표는 창고에 있는 수, 처치·생환은 쌓인 진행도
static func progress(profile: Dictionary, db: Dictionary, id: String) -> int:
	var goal: Dictionary = db.quests[id].goal
	if goal.type == "collect":
		return mini(Inventory.count(profile.stash, goal.id), int(goal.qty))
	return int(profile.quests.get(id, {}).get("progress", 0))


static func accept(profile: Dictionary, db: Dictionary, id: String) -> Dictionary:
	if not db.quests.has(id) or status(profile, db, id) != "available":
		return {"ok": false, "profile": profile, "reason": "받을 수 없는 의뢰"}
	var p := profile.duplicate(true)
	p.quests[id] = {"state": "active", "progress": 0}
	return {"ok": true, "profile": p}


## 레이드 결과로 처치·생환 진행도를 올린다. report: {outcome, map, kills: {적 id: 수}}
static func on_raid(profile: Dictionary, db: Dictionary, report: Dictionary) -> Dictionary:
	var p := profile.duplicate(true)
	for id in p.quests:
		var st: Dictionary = p.quests[id]
		if st.state != "active" or not db.quests.has(id):
			continue
		var goal: Dictionary = db.quests[id].goal
		var add := 0
		if goal.type == "kill":
			add = int(report.get("kills", {}).get(goal.id, 0))
		elif goal.type == "extract" and report.get("outcome") == "extracted" and report.get("map") == goal.id:
			add = 1
		st.progress = mini(int(st.progress) + add, int(goal.qty))
	return {"ok": true, "profile": p}


## 보상 수령: 수집 목표면 창고에서 물건을 낸다. 보상 물건이 창고에 다 들어가야 받는다.
static func claim(profile: Dictionary, db: Dictionary, id: String) -> Dictionary:
	if not db.quests.has(id) or status(profile, db, id) != "ready":
		return {"ok": false, "profile": profile, "reason": "아직 완료되지 않은 의뢰"}
	var q: Dictionary = db.quests[id]
	var p := profile.duplicate(true)
	if q.goal.type == "collect":
		p.stash = Inventory.remove(p.stash, q.goal.id, int(q.goal.qty)).stacks
	for it in q.reward.get("items", []):
		var added := Inventory.add(p.stash, Loadout.capacity(p, db, "stash"), db.items, Inventory.new_stack(db.items, it.id, int(it.qty)))
		if not added.ok:
			return {"ok": false, "profile": profile, "reason": "창고 공간 부족"}
		p.stash = added.stacks
	p.credits = int(p.credits) + int(q.reward.get("credits", 0))
	p.xp += int(q.reward.get("xp", 0))
	p.quests[id].state = "claimed"
	return {"ok": true, "profile": p}


## 완료된 의뢰 모두 수령. 하나라도 받으면 ok, claimed에 받은 수
static func claim_all(profile: Dictionary, db: Dictionary) -> Dictionary:
	var p := profile
	var n := 0
	for id in db.quests:
		if status(p, db, id) == "ready":
			var r := claim(p, db, id)
			if r.ok:
				p = r.profile
				n += 1
	if n == 0:
		return {"ok": false, "profile": profile, "reason": "받을 보상이 없습니다"}
	return {"ok": true, "profile": p, "claimed": n}


## 거점 배지용: 받을 수 있는 보상 수
static func ready_count(profile: Dictionary, db: Dictionary) -> int:
	return db.quests.keys().filter(func(id): return status(profile, db, id) == "ready").size()
