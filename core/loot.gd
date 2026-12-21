## 드롭 테이블 추첨. RNG를 인자로 받아 테스트에서 결과를 고정할 수 있다.
extends RefCounted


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
