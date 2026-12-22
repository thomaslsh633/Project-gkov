## 전투 계산. 수치는 모두 data/에서 오고 여기에는 공식만 둔다.
extends RefCounted


## weapon: 아이템 정의의 "weapon" 블록 / armor_stack: 피격 부위 장착 스택(없으면 null)
## armor: 그 아이템 정의의 "armor" 블록(없으면 null) / rules: data/rules.json
static func hit(weapon: Dictionary, armor_stack, armor, rules: Dictionary) -> Dictionary:
	var damage := float(weapon.damage)
	var dur := -1.0  # -1 = 방어구 없음
	if armor_stack != null and armor != null and float(armor_stack.dur) > 0.0:
		if int(weapon.penetration) < int(armor.class):
			damage *= float(rules.armor_block_mult)
		dur = maxf(0.0, float(armor_stack.dur) - float(weapon.damage) * float(rules.armor_wear_per_damage) * float(weapon.get("armor_mult", 1.0)))
	return {"damage": damage, "armor_dur": dur}


## 연사 간격(초).
static func fire_interval(weapon: Dictionary) -> float:
	return 60.0 / float(weapon.rpm)


## 탄 종류를 반영한 무기 수치. ammo: 탄 아이템의 "ammo" 블록 (구경이 맞는 탄만 들어온다)
static func with_ammo(weapon: Dictionary, ammo: Dictionary) -> Dictionary:
	var w := weapon.duplicate()
	w.damage = float(weapon.damage) * float(ammo.get("damage_mult", 1.0))
	w.penetration = int(weapon.penetration) + int(ammo.get("penetration", 0))
	w.armor_mult = float(ammo.get("armor_mult", 1.0))
	w.bullet_speed = float(weapon.bullet_speed) * float(ammo.get("speed_mult", 1.0))
	return w


## 총의 구경 = 기본 탄(weapon.ammo)의 구경. 같은 구경의 탄은 모두 쓸 수 있다
static func caliber(items: Dictionary, weapon: Dictionary) -> String:
	return str(items[weapon.ammo].ammo.caliber) if weapon.has("ammo") else ""


static func ammo_fits(items: Dictionary, weapon: Dictionary, ammo_id: String) -> bool:
	var a: Dictionary = items.get(ammo_id, {})
	return a.get("category") == "ammo" and weapon.has("ammo") and str(a.ammo.caliber) == caliber(items, weapon)
