## 스킬 트리(data/skills.json)와 내 능력치(data/stats.json). 프로필에는 연 스킬의 id만 둔다: profile.skills = [id]. 순수 함수만.
## 능력치는 저마다 규칙 값(rules.json) 몇 개를 가리킨다. 스킬과 난이도 '직접 설정'을 반영한 규칙의 사본(tune)을 만들어,
## 거점과 레이드의 나머지 코드는 스킬이 있는지 모르고 그 규칙만 읽는다.
extends RefCounted

const Facilities = preload("res://core/facilities.gd")


## 모든 페이지의 스킬
static func all(db: Dictionary) -> Array:
	var out := []
	for page in db.skills:
		out.append_array(db.skills[page].nodes)
	return out


## 열지 못하는 이유. 열 수 있으면 ""
static func lack(profile: Dictionary, db: Dictionary, n: Dictionary) -> String:
	if n.id in profile.skills:
		return "해금함"
	if not n.after.all(func(id): return id in profile.skills):  # 갈래가 합쳐지는 곳은 앞 스킬을 모두
		return "앞 스킬 먼저"
	return Facilities.lack(profile, db, n)


static func unlock(profile: Dictionary, db: Dictionary, id: String) -> Dictionary:
	var found := all(db).filter(func(n): return n.id == id)
	var why: String = "알 수 없는 스킬" if found.is_empty() else lack(profile, db, found[0])
	if why != "":
		return {"ok": false, "profile": profile, "reason": why}
	var r := Facilities.pay(profile, db, found[0])
	r.profile.skills.append(id)
	return r


## 연 스킬이 이 능력치에 더하는 값의 합
static func bonus(owned: Array, db: Dictionary, stat: String) -> float:
	return all(db).filter(func(n): return n.id in owned).reduce(func(sum, n): return sum + float(n.effect.get(stat, 0)), 0.0)


## 규칙 하나의 값. path: "player.hp"처럼 점으로 이은 이름 (배열은 번호). to를 주면 바꾼다
static func rule(rules: Dictionary, path: String, to = null) -> float:
	var keys := path.split(".")
	var box = rules
	for k in keys.slice(0, -1):
		box = box[k]
	var last = int(keys[-1]) if box is Array else keys[-1]
	if to != null:
		box[last] = to
	return float(box[last])


## 내 능력치를 반영한 데이터: rules만 사본이고 나머지는 그대로다. owned: 연 스킬, scale: 난이도 직접 설정의 비율 {능력치: 배} (RaidRules.mine)
static func tune(db: Dictionary, owned: Array, scale := {}) -> Dictionary:
	var out := db.duplicate()
	var r: Dictionary = db.rules.duplicate(true)
	for id in db.stats:
		var s: Dictionary = db.stats[id]
		var add := bonus(owned, db, id)
		for path in s.rules:
			var base := rule(r, path)
			rule(r, path, (base * (1.0 + add / 100.0) if s.unit == "%" else base + add) * float(scale.get(id, 1.0)))
	var p: Dictionary = r.player
	p.roll_stamina = minf(p.roll_stamina, p.stamina)  # 스태미나를 아주 낮춰도 구르고, 지쳤다가 다시 달릴 수 있게
	p.sprint_recover = minf(p.sprint_recover, p.stamina)
	p.throw_range[0] = minf(p.throw_range[0], p.throw_range[1])
	for id in db.items:  # 멀리 던져도 떨어진 뒤에 터지게
		if db.items[id].has("throw"):
			p.throw_speed = maxf(p.throw_speed, p.throw_range[1] / float(db.items[id]["throw"].fuse_sec))
	r.vision.deg = minf(r.vision.deg, 360.0)
	r.vision.near_radius = minf(r.vision.near_radius, r.vision.range)
	out.rules = r
	return out
