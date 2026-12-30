## 전투 계산. 수치는 모두 data/에서 오고 여기에는 공식만 둔다.
extends RefCounted


## 한 알의 피해 = 무기 피해 × 탄 계수(with_ammo) ÷ 알 수 × 난이도(scale) × 사거리 × 치명타 × 방어. 최소 1
## weapon: 아이템 정의의 "weapon" 블록 / armor_stack: 피격 부위 장착 스택(없으면 null)
## armor: 그 아이템 정의의 "armor" 블록(없으면 null) / rules: data/rules.json
## flown: 총알이 날아온 거리(근접·폭발은 0) / head: 총알이 머리에 맞음
static func hit(weapon: Dictionary, armor_stack, armor, rules: Dictionary, flown := 0.0, head := false, scale := 1.0) -> Dictionary:
	var base := float(weapon.damage) / int(weapon.get("pellets", 1))
	var damage := base * scale
	if flown > 0.0 and flown > full_range(weapon, rules):
		damage *= float(rules.falloff_mult)
	if head:
		damage *= float(weapon.crit_mult)
	var dur := -1.0  # -1 = 방어구 없음
	if armor_stack != null and armor != null and float(armor_stack.dur) > 0.0:
		var lack := maxi(int(armor.class) - int(weapon.penetration), 0)  # 모자란 관통: 1이면 2/3, 2면 1/2
		damage *= float(rules.armor_curve) / (lack + float(rules.armor_curve))
		dur = maxf(0.0, float(armor_stack.dur) - base * float(rules.armor_wear_per_damage) * float(weapon.get("armor_mult", 1.0)))
	return {"damage": maxf(damage, 1.0), "armor_dur": dur}


## 제 피해가 들어가는 거리. 이보다 멀면 falloff_mult배
static func full_range(weapon: Dictionary, rules: Dictionary) -> float:
	return float(weapon.range) * float(rules.falloff_from)


## 연사 간격(초). 점사 무기는 한 묶음이 끝나고 다음 묶음까지의 간격이다.
static func fire_interval(weapon: Dictionary) -> float:
	return 60.0 / float(weapon.rpm)


## 탄 종류를 반영한 무기 수치. ammo: 탄 아이템의 "ammo" 블록 (구경이 맞는 탄만 들어온다)
## 피해는 한 번 쏠 때의 합이라, 슬러그처럼 알 수(pellets)를 1로 바꾸면 한 알에 모두 실린다
static func with_ammo(weapon: Dictionary, ammo: Dictionary) -> Dictionary:
	var w := weapon.duplicate()
	w.pellets = int(ammo.get("pellets", weapon.get("pellets", 1)))
	w.damage = float(weapon.damage) * float(ammo.get("damage_mult", 1.0))
	w.crit_mult = float(weapon.crit_mult) + float(ammo.get("crit_add", 0.0))
	w.spread_deg = float(weapon.spread_deg) * float(ammo.get("spread_mult", 1.0))
	w.range = float(weapon.range) * float(ammo.get("range_mult", 1.0))
	w.penetration = int(weapon.penetration) + int(ammo.get("penetration", 0))
	w.armor_mult = float(ammo.get("armor_mult", 1.0))
	w.bullet_speed = float(weapon.bullet_speed) * float(ammo.get("speed_mult", 1.0))
	w.bleed = float(ammo.get("bleed", 0.0))
	return w


## 총의 구경 = 기본 탄(weapon.ammo)의 구경. 같은 구경의 탄은 모두 쓸 수 있다
static func caliber(items: Dictionary, weapon: Dictionary) -> String:
	return str(items[weapon.ammo].ammo.caliber) if weapon.has("ammo") else ""


static func ammo_fits(items: Dictionary, weapon: Dictionary, ammo_id: String) -> bool:
	var a: Dictionary = items.get(ammo_id, {})
	return a.get("category") == "ammo" and weapon.has("ammo") and str(a.ammo.caliber) == caliber(items, weapon)


## 부착물이 바꾸는 조작감. 무기에 같은 이름으로 쌓이고, 쓰는 쪽(gunplay.gd의 handling)이 rules.controls 값에 곱하거나 더한다
const HANDLING_MULT := ["focus_mult", "move_spread_mult", "kick_mult", "kick_decay_mult"]
const HANDLING_ADD := ["assist_deg", "look_ahead", "light"]


## 부착물을 반영한 총 수치. mods: 부착물 아이템의 "mod" 블록 배열
static func apply_mods(weapon: Dictionary, mods: Array) -> Dictionary:
	var w := weapon.duplicate()
	for m in mods:
		w.spread_deg = float(w.spread_deg) * float(m.get("spread_mult", 1.0))
		w.mag_size = maxi(1, roundi(float(w.mag_size) * float(m.get("mag_mult", 1.0))))
		w.reload_sec = maxf(0.1, float(w.reload_sec) + float(m.get("reload_add", 0.0)))
		w.bullet_speed = float(w.bullet_speed) * float(m.get("speed_mult", 1.0))
		if m.has("noise"):  # 총소리가 들리는 거리 (없으면 무제한)
			w.noise = minf(float(w.get("noise", INF)), float(m.noise))
		for k in HANDLING_MULT:
			w[k] = float(w.get(k, 1.0)) * float(m.get(k, 1.0))
		for k in HANDLING_ADD:
			w[k] = float(w.get(k, 0.0)) + float(m.get(k, 0.0))
		w.laser = w.get("laser", false) or m.get("laser", false)
	return w


## 내 능력치(rules.me)를 반영한 내 무기. 적의 무기에는 쓰지 않는다
static func in_my_hands(weapon: Dictionary, me: Dictionary) -> Dictionary:
	var w := weapon.duplicate()
	if w["class"] == "melee":
		w.damage = float(w.damage) * float(me.melee)
		return w
	for k in [["damage", "gun"], ["crit_mult", "head"], ["range", "range"], ["bullet_speed", "bullet_speed"], ["spread_deg", "spread"], ["reload_sec", "reload"]]:
		w[k[0]] = float(w[k[0]]) * float(me[k[1]])
	return w


## 닳은 총의 퍼짐 배율: 새것 1.0 -> 내구도 0이면 1 + worn_spread_max
static func wear_spread(dur: float, max_dur: float, rules: Dictionary) -> float:
	if max_dur <= 0.0:
		return 1.0
	return 1.0 + (1.0 - clampf(dur / max_dur, 0.0, 1.0)) * float(rules.worn_spread_max)
