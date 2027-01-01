## 시각과 날씨: 프로필의 sky {hour, weather}. 다음 출격의 시야·소리·밝기를 정한다 (RaidSim의 condition).
## data/conditions.json에서 from이 있는 것은 그 시각부터의 시간대, weight가 있는 것은 날씨(뽑힐 무게)다.
## 시각은 출격에서 돌아올 때 rules.sky.raid_hours만큼 흐르고, 침대에서 자면 고른 시각이 된다. 그때마다 날씨를 새로 뽑는다.
extends RefCounted

const DAY := 24


static func fresh(db: Dictionary) -> Dictionary:
	return {"hour": int(db.rules.sky.start_hour), "weather": _weathers(db)[0].id}


## 저장된 값을 정리한다: 없어진 날씨나 틀린 값은 처음 값으로
static func clean(raw, db: Dictionary) -> Dictionary:
	var out := fresh(db)
	if typeof(raw) == TYPE_DICTIONARY:
		if typeof(raw.get("hour")) in [TYPE_FLOAT, TYPE_INT]:
			out.hour = posmod(int(raw.hour), DAY)
		if _weathers(db).any(func(w): return w.id == raw.get("weather")):
			out.weather = raw.weather
	return out


## 그 시각의 시간대: from이 지난 것 가운데 가장 늦은 것. 첫 시간대보다 이르면 어제의 마지막 시간대가 이어진다
static func band(db: Dictionary, hour: int) -> Dictionary:
	var bands: Array = db.conditions.values().filter(func(c): return c.has("from"))
	bands.sort_custom(func(a, b): return a.from < b.from)
	var past := bands.filter(func(c): return int(c.from) <= hour)
	return bands[-1] if past.is_empty() else past[-1]


## 다음 출격의 condition. 시야와 밝기는 시간대와 날씨 중 나쁜 쪽(곱하면 밤안개에는 코앞도 안 보인다), 적의 청각은 곱한다
static func condition(db: Dictionary, sky: Dictionary) -> Dictionary:
	var a := band(db, int(sky.hour))
	var b: Dictionary = db.conditions[sky.weather]
	var out := {"name": "%s · %s" % [a.name, b.name], "band": a.id, "weather": b.id, "enemy_hearing": a.enemy_hearing * b.enemy_hearing}
	for k in ["vision", "enemy_vision", "light"]:
		out[k] = minf(a[k], b[k])
	out.clear_vision = b.vision  # 등불 아래에서도 날씨는 가린다 (core/lighting.gd)
	out.clear_enemy_vision = b.enemy_vision
	for k in ["dark", "rain", "lamps"]:
		out[k] = a.get(k, false) or b.get(k, false)
	return out


## 그 시각으로 바꾸고 날씨를 새로 뽑는다. roll: 0 이상 1 미만의 난수
static func at(db: Dictionary, hour: int, roll: float) -> Dictionary:
	var all := _weathers(db)
	var left: float = roll * all.reduce(func(sum, w): return sum + w.weight, 0.0)
	for w in all:
		left -= w.weight
		if left < 0.0:
			return {"hour": posmod(hour, DAY), "weather": w.id}
	return {"hour": posmod(hour, DAY), "weather": all[-1].id}


## 침대: hour시까지 잔다 (지금과 같은 시각이면 하루)
static func sleep(profile: Dictionary, db: Dictionary, hour: int, roll: float) -> Dictionary:
	if hour < 0 or hour >= DAY:
		return {"ok": false, "profile": profile, "reason": "없는 시각"}
	var p := profile.duplicate(true)
	p.sky = at(db, hour, roll)
	return {"ok": true, "profile": p}


static func _weathers(db: Dictionary) -> Array:
	return db.conditions.values().filter(func(c): return c.has("weight"))
