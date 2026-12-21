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
		dur = maxf(0.0, float(armor_stack.dur) - float(weapon.damage) * float(rules.armor_wear_per_damage))
	return {"damage": damage, "armor_dur": dur}


## 연사 간격(초).
static func fire_interval(weapon: Dictionary) -> float:
	return 60.0 / float(weapon.rpm)
