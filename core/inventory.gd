## 칸·무게 기반 컨테이너 연산.
## 순수 함수만 둔다: 입력 배열을 바꾸지 않고 새 배열을 담은 결과를 반환한다.
## 스택 형식: { "id": String, "qty": int, "dur"(선택): float, "mods"(선택, 총): {부착 칸: 부착물 id}, "charge"(선택, 드론): 남은 배터리(초) }
extends RefCounted


## 정의에 맞는 새 스택. 방어구·총·드론은 최대 내구도로, 여러 번 쓰는 약은 최대 횟수로, 드론은 배터리도 가득 채워 시작한다.
static func new_stack(defs: Dictionary, id: String, qty: int) -> Dictionary:
	var s := {"id": id, "qty": qty}
	var max_dur := max_durability(defs[id])
	if max_dur > 0.0:
		s.dur = max_dur
	if defs[id].has("drone"):
		s.charge = float(defs[id].drone.battery_sec)
	return s


## 내구도(여러 번 쓰는 약은 남은 횟수)가 있는 아이템의 최댓값 (없으면 0)
static func max_durability(def: Dictionary) -> float:
	if def.has("armor"):
		return float(def.armor.durability)
	if def.has("weapon") and def.weapon.has("durability"):
		return float(def.weapon.durability)
	if def.has("drone"):
		return float(def.drone.hp)
	return float(def.get("consumable", {}).get("uses", 0.0))


## 남은 내구도·횟수의 비율 0~1. 그런 것이 없는 물건이면 -1. 드론은 체력과 배터리 가운데 적게 남은 쪽
static func gauge(stack: Dictionary, def: Dictionary) -> float:
	var left := clampf(float(stack.dur) / max_durability(def), 0.0, 1.0) if stack.has("dur") and max_durability(def) > 0.0 else -1.0
	return minf(left, battery(stack, def)) if stack.has("charge") else left


## 드론의 남은 배터리 0~1
static func battery(stack: Dictionary, def: Dictionary) -> float:
	return clampf(float(stack.charge) / float(def.drone.battery_sec), 0.0, 1.0)


static func weight(stacks: Array, defs: Dictionary) -> float:
	var total := 0.0
	for s in stacks:
		total += float(defs[s.id].weight) * int(s.qty)
		for m in s.get("mods", {}).values():
			total += float(defs[m].weight)
	return total


static func count(stacks: Array, id: String) -> int:
	var n := 0
	for s in stacks:
		if s.id == id:
			n += int(s.qty)
	return n


## 전부 넣거나 아무것도 넣지 않는다.
static func add(stacks: Array, capacity: int, defs: Dictionary, stack: Dictionary) -> Dictionary:
	var out := stacks.duplicate(true)
	var max_stack := int(defs[stack.id].max_stack)
	var left := int(stack.qty)
	if left <= 0:
		return {"ok": false, "stacks": stacks, "reason": "수량 오류"}
	if not stack.has("dur"):  # 내구도가 다른 아이템끼리는 합치지 않는다
		for s in out:
			if left == 0:
				break
			if s.id == stack.id and not s.has("dur") and int(s.qty) < max_stack:
				var take := mini(max_stack - int(s.qty), left)
				s.qty = int(s.qty) + take
				left -= take
	while left > 0:
		if out.size() >= capacity:
			return {"ok": false, "stacks": stacks, "reason": "공간 부족"}
		var n := stack.duplicate(true)
		n.qty = mini(max_stack, left)
		left -= n.qty
		out.append(n)
	return {"ok": true, "stacks": out}


## id 기준으로 qty개를 뒤쪽 스택부터 뺀다. 부족하면 실패.
static func remove(stacks: Array, id: String, qty: int) -> Dictionary:
	if qty <= 0 or count(stacks, id) < qty:
		return {"ok": false, "stacks": stacks, "reason": "수량 부족"}
	var out := stacks.duplicate(true)
	var left := qty
	for i in range(out.size() - 1, -1, -1):
		if left == 0:
			break
		if out[i].id != id:
			continue
		var take := mini(int(out[i].qty), left)
		out[i].qty = int(out[i].qty) - take
		left -= take
		if out[i].qty == 0:
			out.remove_at(i)
	return {"ok": true, "stacks": out}


## index 위치의 스택을 통째로 꺼낸다.
static func take_at(stacks: Array, index: int) -> Dictionary:
	if index < 0 or index >= stacks.size():
		return {"ok": false, "stacks": stacks, "reason": "잘못된 칸"}
	var out := stacks.duplicate(true)
	var stack: Dictionary = out.pop_at(index)
	return {"ok": true, "stacks": out, "stack": stack}


## 정리: 같은 아이템을 합치고(내구도 있는 것은 그대로), order의 카테고리 순 -> id 순으로 줄 세운다. 칸 수는 늘지 않는다.
static func sorted(stacks: Array, defs: Dictionary, order: Array) -> Array:
	var out := []
	for s in stacks:
		out = add(out, stacks.size(), defs, s).stacks  # 합치기만 하므로 원래 칸 수 안에 항상 들어간다
	out.sort_custom(func(a, b):
		var ca := order.find(defs[a.id].category)
		var cb := order.find(defs[b.id].category)
		if ca != cb:
			return ca < cb
		return a.id < b.id if a.id != b.id else int(a.qty) > int(b.qty))
	return out
