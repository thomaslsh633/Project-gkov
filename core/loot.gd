## 드롭 테이블 추첨. RNG를 인자로 받아 테스트에서 결과를 고정할 수 있다.
extends RefCounted

const Inventory = preload("res://core/inventory.gd")


## 쓰러진 적 e가 지니고 있던 것: 들고 싸우던 총, 탄창에 남은 탄과 예비 탄, 입고 있던 방어구.
## 쓰던 물건이라 내구도가 gear_dur 비율이고, 방어구는 내가 맞힌 만큼 더 닳았다. 다 부서진 방어구는 남지 않는다
static func carried(db: Dictionary, e: Dictionary, rng: RandomNumberGenerator) -> Array:
	var def: Dictionary = db.enemies[e.id]
	if not def.has("gear_dur"):
		return []
	var out := [Inventory.new_stack(db.items, def.weapon, 1)]
	for slot in ["armor", "helmet"]:
		if def.has(slot) and e[slot + "_dur"] >= 1.0:
			out.append(Inventory.new_stack(db.items, def[slot], 1))
			out[-1].dur = e[slot + "_dur"]
	for s in out:
		s.dur = maxf(1.0, roundf(float(s.dur) * rng.randf_range(float(def.gear_dur[0]), float(def.gear_dur[1]))))
	var ammo: String = db.items[def.weapon].weapon.ammo
	var rounds := int(e.mag) + rng.randi_range(int(def.spare_ammo[0]), int(def.spare_ammo[1]))
	if rounds > 0:
		out.insert(1, Inventory.new_stack(db.items, ammo, mini(rounds, int(db.items[ammo].max_stack))))
	return out


static func roll(table: Dictionary, rng: RandomNumberGenerator) -> Array:
	var total := 0.0
	for e in table.entries:
		total += float(e.weight)
	var out := []
	for i in rng.randi_range(int(table.rolls[0]), int(table.rolls[1])):
		var pick := rng.randf() * total
		var chosen: Dictionary = table.entries[-1]  # 부동소수 오차로 끝까지 가면 마지막 항목
		for e in table.entries:
			pick -= float(e.weight)
			if pick <= 0.0:
				chosen = e
				break
		out.append({"id": chosen.id, "qty": rng.randi_range(int(chosen.qty[0]), int(chosen.qty[1]))})
	return out
