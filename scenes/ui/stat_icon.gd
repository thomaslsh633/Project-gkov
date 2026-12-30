## 내 능력치(data/stats.json)의 그림. 능력치 id마다 하나이고 선과 면만으로 그린다 (나중에 그림 파일로 바꿀 자리).
extends Control

var key := ""


func _draw() -> void:
	pict(self, key, size / 2.0, minf(size.x, size.y) * 0.32, Color(1, 1, 1, 0.92))


## ci 위의 at에 반폭 r로 그린다
static func pict(ci: CanvasItem, key: String, at: Vector2, r: float, c: Color) -> void:
	var v := func(list: Array) -> PackedVector2Array:
		var out := PackedVector2Array()
		for i in range(0, list.size(), 2):
			out.append(at + Vector2(list[i], list[i + 1]) * r)
		return out
	var w := maxf(2.0, r * 0.16)
	var line := func(list: Array, k := 1.0): ci.draw_polyline(v.call(list), c, w * k, true)
	var fill := func(list: Array): ci.draw_colored_polygon(v.call(list), c)
	var ring := func(x: float, y: float, q: float, a := 0.0, b := TAU): ci.draw_arc(at + Vector2(x, y) * r, q * r, a, b, 32, c, w, true)
	match key:
		"hp":
			fill.call([-0.3, -0.95, 0.3, -0.95, 0.3, -0.3, 0.95, -0.3, 0.95, 0.3, 0.3, 0.3, 0.3, 0.95, -0.3, 0.95, -0.3, 0.3, -0.95, 0.3, -0.95, -0.3, -0.3, -0.3])
		"stamina":
			fill.call([0.25, -1.0, -0.6, 0.15, -0.05, 0.15, -0.25, 1.0, 0.6, -0.2, 0.05, -0.2])
		"stamina_regen":
			fill.call([0.14, -0.55, -0.34, 0.1, -0.03, 0.1, -0.14, 0.55, 0.34, -0.1, 0.03, -0.1])
			ring.call(0, 0, 0.85, -PI * 0.35, PI * 1.25)
			fill.call([0.1, -1.0, 0.75, -0.95, 0.45, -0.4])
		"weight":
			ring.call(0, -0.55, 0.3)
			fill.call([-0.5, -0.25, 0.5, -0.25, 0.85, 0.9, -0.85, 0.9])
		"melee":
			fill.call([0.95, -0.95, 0.75, -0.2, -0.1, 0.5, -0.45, 0.15])
			line.call([-0.65, 0.0, 0.05, 0.7])
			line.call([-0.35, 0.35, -0.85, 0.85], 1.6)
		"sprint_cost":
			for x in [-0.8, -0.2, 0.4]:
				line.call([x, -0.6, x + 0.45, 0.0, x, 0.6], 1.3)
		"move":
			fill.call([-0.55, -0.9, 0.05, -0.9, 0.1, -0.1, 0.85, 0.2, 0.9, 0.55, -0.55, 0.55])
			line.call([-0.6, 0.82, 0.92, 0.82])
		"reload":
			fill.call([-0.75, -0.9, -0.1, -0.9, 0.0, 0.0, 0.25, 0.75, -0.35, 0.95, -0.65, 0.1])
			line.call([0.6, 0.8, 0.6, -0.6])
			line.call([0.28, -0.3, 0.6, -0.7, 0.92, -0.3])
		"recoil":
			line.call([-0.9, 0.75, 0.9, 0.75])
			line.call([-0.55, 0.25, 0.0, -0.3, 0.55, 0.25], 1.3)
			line.call([-0.55, -0.35, 0.0, -0.9, 0.55, -0.35], 1.3)
		"fov":
			var top := []
			for i in 17:
				top.append_array([-1.0 + i / 8.0, -0.62 * sin(PI * i / 16.0)])
			var low := []
			for i in 17:
				low.append_array([-1.0 + i / 8.0, 0.62 * sin(PI * i / 16.0)])
			line.call(top)
			line.call(low)
			ci.draw_circle(at, r * 0.3, c, true, -1.0, true)
		"spread":
			for y in [-0.7, 0.0, 0.7]:
				line.call([-0.9, 0.0, 0.55, y])
			for y in [-0.7, 0.0, 0.7]:
				ci.draw_circle(at + Vector2(0.75, y) * r, r * 0.16, c, true, -1.0, true)
		"bag":
			line.call([-0.4, -0.6, -0.4, -0.95, 0.4, -0.95, 0.4, -0.6])
			line.call([-0.7, -0.6, 0.7, -0.6, 0.7, 0.9, -0.7, 0.9, -0.7, -0.6])
			fill.call([-0.4, 0.15, 0.4, 0.15, 0.4, 0.6, -0.4, 0.6])
		"gun":
			fill.call([-0.3, -0.3, -0.2, -0.75, 0.0, -1.0, 0.2, -0.75, 0.3, -0.3])
			fill.call([-0.3, -0.15, 0.3, -0.15, 0.3, 0.7, -0.3, 0.7])
			line.call([-0.4, 0.9, 0.4, 0.9])
		"head":
			ci.draw_circle(at + Vector2(0, -0.1) * r, r * 0.5, c, true, -1.0, true)
			for d in [[-1, 0], [1, 0], [0, -1], [0, 1]]:
				line.call([d[0] * 0.68, d[1] * 0.68 - 0.1, d[0] * 0.98, d[1] * 0.98 - 0.1])
		"focus":
			ring.call(0, 0, 0.62)
			for d in [[-1, 0], [1, 0], [0, -1], [0, 1]]:
				line.call([d[0] * 0.4, d[1] * 0.4, d[0], d[1]])
		"heal_time", "heal":
			line.call([-0.7, -0.5, 0.7, -0.5, 0.7, 0.8, -0.7, 0.8, -0.7, -0.5])
			line.call([-0.3, -0.55, -0.3, -0.9, 0.3, -0.9, 0.3, -0.55])
			line.call([0, -0.2, 0, 0.5], 1.3)
			line.call([-0.35, 0.15, 0.35, 0.15], 1.3)
		"step":
			for p in [[-0.4, 0.35], [0.4, -0.35]]:
				fill.call([p[0] - 0.25, p[1] - 0.5, p[0] + 0.25, p[1] - 0.5, p[0] + 0.2, p[1] + 0.1, p[0] - 0.2, p[1] + 0.1])
				fill.call([p[0] - 0.2, p[1] + 0.25, p[0] + 0.2, p[1] + 0.25, p[0] + 0.15, p[1] + 0.5, p[0] - 0.15, p[1] + 0.5])
		"search":
			ring.call(-0.2, -0.2, 0.6)
			line.call([0.25, 0.25, 0.9, 0.9], 1.6)
		"hear":
			for q in [0.35, 0.7, 1.05]:
				ring.call(-0.6, 0, q, -PI / 3, PI / 3)
			ci.draw_circle(at + Vector2(-0.7, 0) * r, r * 0.18, c, true, -1.0, true)
		"bleed":
			fill.call([0, -1.0, 0.45, -0.1, 0.6, 0.35, 0.45, 0.75, 0, 0.95, -0.45, 0.75, -0.6, 0.35, -0.45, -0.1])
		"throw":
			ci.draw_circle(at + Vector2(-0.45, 0.45) * r, r * 0.4, c, true, -1.0, true)
			ring.call(0.0, 0.6, 1.0, -PI * 0.55, -PI * 0.08)
			fill.call([0.75, 0.1, 1.15, 0.1, 0.98, 0.55])
		"repair":
			line.call([-0.7, 0.7, 0.35, -0.35], 2.0)
			ring.call(0.5, -0.5, 0.35, -PI * 0.1, PI * 1.6)
		"drone":
			for p in [[-0.65, -0.55], [0.65, -0.55], [-0.65, 0.55], [0.65, 0.55]]:
				ring.call(p[0], p[1], 0.28)
				line.call([0, 0, p[0], p[1]])
			fill.call([-0.25, -0.25, 0.25, -0.25, 0.25, 0.25, -0.25, 0.25])
		"wear":
			line.call([-0.7, -0.8, 0.7, -0.8, 0.7, 0.1, 0.0, 0.95, -0.7, 0.1, -0.7, -0.8])
		"sell":
			ring.call(0, 0, 0.85)
			line.call([0, -0.45, 0, 0.45], 1.3)
			line.call([-0.3, -0.2, 0, -0.5, 0.3, -0.2])
		"extract":
			line.call([0.1, -0.9, -0.8, -0.9, -0.8, 0.9, 0.1, 0.9])
			line.call([-0.3, 0, 0.9, 0])
			line.call([0.5, -0.4, 0.9, 0, 0.5, 0.4])
