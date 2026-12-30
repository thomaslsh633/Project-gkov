## 사격장: data/range.json의 글자 지도로 RaidSim용 고정 배치를 만든다 (적 대신 움직이지 않는 표적).
## 연습용 휴대품: 장착·배낭·주머니 사본에 장착한 총의 기본 탄을 공짜로 더한다. 결과는 정산하지 않는다.
extends RefCounted

const Inventory = preload("res://core/inventory.gd")


static func build(range_def: Dictionary) -> Dictionary:
	var rows: Array = range_def.layout
	var size := Vector2i(str(rows[0]).length(), rows.size())
	var walls := PackedByteArray()
	walls.resize(size.x * size.y)
	var out := {"size": size, "walls": walls, "spawn": Vector2i.ONE, "extracts": [], "crates": [], "enemies": [], "map": range_def}
	for y in size.y:
		for x in size.x:
			var ch := str(rows[y])[x]
			var cell := Vector2i(x, y)
			match ch:
				"P":
					out.spawn = cell
				"E":
					out.extracts.append(cell)
				"T", "2", "3":  # 숫자는 그 층 높이의 받침에 선 표적
					out.enemies.append({"id": range_def.target, "cell": cell, "perch": maxi(int(ch) - 1, 0)})
	return out


static func practice_loadout(profile: Dictionary, db: Dictionary) -> Dictionary:
	var lo := {"equipment": profile.equipment.duplicate(true), "backpack": profile.backpack.duplicate(true), "pouch": profile.pouch.duplicate(true), "quick": profile.get("quick", []).duplicate(), "facilities": profile.get("facilities", {}).duplicate()}
	# shortcut: 공짜 탄은 배낭 칸 수를 무시하고 붙인다 (연습용 사본이라 정산되지 않음)
	for slot in ["primary", "secondary"]:
		var gun = lo.equipment.get(slot)
		if gun != null and db.items[gun.id].weapon.has("ammo"):
			var ammo: String = db.items[gun.id].weapon.ammo
			for i in int(db.range.free_ammo_stacks):
				lo.backpack.append(Inventory.new_stack(db.items, ammo, int(db.items[ammo].max_stack)))
	return lo
