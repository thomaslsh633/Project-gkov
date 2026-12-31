## 도면대로 세운 맵(layout.scenery)의 야외 모습. 바닥 그림(도로·철길·마당·잔디밭)은 색 있는 판 하나라 한 번에 그리고,
## 서 있는 것(레일·담·나무·탱크·굴뚝·급수탑)은 RaidBlocks.props가 그릴 블록 [Transform3D, 색]으로 돌려준다. 나중에 3D 모델로 바꿀 때는 여기만 고치면 된다.
extends RefCounted

const RaidFx = preload("res://scenes/raid/raid_fx.gd")
const Heights = preload("res://core/heights.gd")

const BEYOND := 40.0       # 지도 밖으로 더 그리는 땅 (m): 길이 이어져 보인다. sites.json의 길도 이만큼 밖에서 시작한다
const ASPHALT := Color(0.25, 0.25, 0.25)
const CURB := Color(0.44, 0.44, 0.44)
const LINE := Color(0.7, 0.7, 0.7)
const CONCRETE := Color(0.4, 0.4, 0.4)
const FENCE := Color(0.56, 0.56, 0.55)
const PATH := Color(0.38, 0.38, 0.38)
const GRAVEL := Color(0.27, 0.26, 0.25)
const SLEEPER := Color(0.15, 0.14, 0.13)
const STEEL := Color(0.62, 0.62, 0.62)
const TRUNK := Color(0.3, 0.27, 0.24)
const BIRCH := Color(0.8, 0.8, 0.78)
const NEEDLE := Color(0.2, 0.27, 0.22)
const LAYER := 0.004       # 겹치는 바닥끼리의 높이 차(m). 가장 위도 안개 판(0.03)보다 낮아야 한다
const CURB_WIDTH := 0.3
const SLAB := 8.0          # 콘크리트 마당의 줄눈 간격
const GAUGE := 0.75        # 철길 가운데에서 레일까지
const PANEL := 4.0         # 콘크리트 담의 판 하나 (m)
const POST := 0.3          # 판 사이의 기둥
const TANK_HEIGHT := 3.6
const CHIMNEY_HEIGHT := 14.0
const TOWER_HEIGHT := 10.0   # 급수탑의 기둥 (그 위에 넓은 물통)


static func ground(scenery: Dictionary) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for a in scenery.lawns:
		_patch(st, a, 1, RaidFx.GRASS.darkened(0.3))
	for y in scenery.yards:
		_patch(st, y.area, 1, RaidFx.GRASS.darkened(0.3) if y.grass else CONCRETE)
		if not y.grass:
			_joints(st, y.area)
		if y.marks:  # 연병장의 줄 맞춤 선
			var box := _bound(y.area).grow(-3.0)
			_strip(st, PackedVector2Array([box.position, Vector2(box.end.x, box.position.y), box.end, Vector2(box.position.x, box.end.y), box.position]), 0.15, 3, LINE)
			for k in range(1, 4):
				var row := lerpf(box.position.y, box.end.y, k / 4.0)
				_bars(st, PackedVector2Array([Vector2(box.position.x, row), Vector2(box.end.x, row)]), 4.0, Vector2(2.0, 0.15), 3, LINE)
	for h in scenery.helipads:
		var at := Vector2(h[0], h[1])
		_patch(st, _ring(at, h[2]), 2, LINE)
		_patch(st, _ring(at, h[2] - 0.6), 3, CONCRETE)
		for q in [Rect2(-3.5, -4.5, 1.4, 9), Rect2(2.1, -4.5, 1.4, 9), Rect2(-2.1, -0.7, 4.2, 1.4)]:
			_patch(st, PackedVector2Array([q.position, Vector2(q.end.x, q.position.y), q.end, Vector2(q.position.x, q.end.y)]) * Transform2D(0.0, -at), 4, LINE)
	for w in scenery.ways:
		match w.kind:
			"path":
				_strip(st, w.line, w.width, 2, PATH)
			"road":
				_strip(st, w.line, w.width + CURB_WIDTH * 2.0, 3, CURB)
				_strip(st, w.line, w.width, 4, ASPHALT)
			"rail":
				_strip(st, w.line, w.width, 3, GRAVEL)
				_bars(st, w.line, 0.8, Vector2(0.25, 2.4), 5, SLEEPER)
	return st.commit()


static func blocks(scenery: Dictionary) -> Array:
	var out := []
	for w in scenery.ways.filter(func(o): return o.kind == "fence"):
		for i in w.line.size() - 1:
			var a: Vector2 = w.line[i]
			var b: Vector2 = w.line[i + 1]
			var many := maxi(1, roundi(a.distance_to(b) / PANEL))
			var turn := Basis(Vector3.UP, -a.angle_to_point(b))
			for k in many + 1:
				var p := a.lerp(b, float(k) / many)
				out.append([Transform3D(turn.scaled_local(Vector3(POST, Heights.TOP + 0.1, POST)), Vector3(p.x, Heights.TOP / 2.0 + 0.05, p.y)), CURB])
				if k < many:
					p = a.lerp(b, (k + 0.5) / many)
					out.append([Transform3D(turn.scaled_local(Vector3(a.distance_to(b) / many - POST, Heights.TOP, POST / 2.0)), Vector3(p.x, Heights.TOP / 2.0, p.y)), FENCE])
	for w in scenery.ways:
		if w.kind == "rail":
			for i in w.line.size() - 1:
				var a: Vector2 = w.line[i]
				var b: Vector2 = w.line[i + 1]
				var side := a.direction_to(b).orthogonal() * GAUGE
				for s in [-side, side]:
					var c: Vector2 = (a + b) / 2.0 + s
					out.append([Transform3D(Basis(Vector3.UP, -a.angle_to_point(b)).scaled_local(Vector3(a.distance_to(b) + 0.05, 0.12, 0.09)), Vector3(c.x, 0.07, c.y)), STEEL])
	for d in scenery.drums:
		var high: float = {"tanks": TANK_HEIGHT, "chimneys": CHIMNEY_HEIGHT, "towers": TOWER_HEIGHT}[d[2]]
		_drum(out, d[0], d[1], 0.0, high, STEEL)
		if d[2] == "towers":
			_drum(out, d[0], d[1] * 1.7, high, high + 3.0, STEEL)
			_drum(out, d[0], d[1] * 1.1, high + 3.0, high + 3.6, CURB)
			continue
		_drum(out, d[0], d[1] * 0.75, high, high + 0.15, CURB)
	for c in scenery.trees:
		var h := hash(c)
		var p := Vector3(c.x + 0.5, 0, c.y + 0.5)
		var turn := Basis(Vector3.UP, h % 90 * PI / 180.0)
		var wide := 2.0 + h / 90 % 5 * 0.2
		var leaf := RaidFx.GRASS.darkened(h / 450 % 4 * 0.08)
		var parts := [[0.3, 0.0, 1.0, BIRCH], [0.31, 1.0, 1.2, TRUNK], [0.3, 1.2, 2.2, BIRCH], [0.31, 2.2, 2.35, TRUNK], [0.3, 2.35, 3.0, BIRCH],  # 자작나무: 흰 줄기에 검은 마디
				[wide * 0.8, 2.7, 3.9, leaf], [wide, 3.9, 4.9, leaf.lightened(0.05)], [wide * 0.55, 4.9, 5.8, leaf.lightened(0.1)]]  # [폭, 밑, 꼭대기, 색]
		if h / 1800 % 5 < 2:  # 가문비나무: 위로 갈수록 좁아지는 층
			parts = [[0.4, 0.0, 0.9, TRUNK]] + range(5).map(func(i): return [wide * (1.35 - i * 0.26), 0.8 + i * 1.05, 1.9 + i * 1.05, NEEDLE.lightened(i * 0.03)])
		for q in parts:
			out.append([Transform3D(turn.scaled_local(Vector3(q[0], q[2] - q[1], q[0])), p + Vector3(0, (q[1] + q[2]) / 2.0, 0)), q[3]])
	return out


## 다각형 하나를 layer번째 높이에 깐다
static func _patch(st: SurfaceTool, area: PackedVector2Array, layer: int, color: Color) -> void:
	var order := Geometry2D.triangulate_polygon(area)
	for i in range(0, order.size(), 3):
		var t := [area[order[i]], area[order[i + 1]], area[order[i + 2]]]
		if (t[1] - t[0]).cross(t[2] - t[0]) < 0.0:  # 위에서 보이는 쪽이 앞면
			t.reverse()
		for p in t:
			st.set_color(color)
			st.set_normal(Vector3.UP)
			st.add_vertex(Vector3(p.x, layer * LAYER, p.y))


## 선을 따라 폭 width의 띠. 꺾이는 점에서는 두 변의 가운데 방향으로 이어 틈이 없다
static func _strip(st: SurfaceTool, line: PackedVector2Array, width: float, layer: int, color: Color) -> void:
	var edge := []
	for i in line.size():
		var before := line[maxi(i - 1, 0)].direction_to(line[maxi(i, 1)])
		var after := line[mini(i, line.size() - 2)].direction_to(line[mini(i + 1, line.size() - 1)])
		var out := (before + after).normalized().orthogonal() * width / 2.0
		edge.append([line[i] - out, line[i] + out])
	for i in line.size() - 1:
		_patch(st, PackedVector2Array([edge[i][0], edge[i + 1][0], edge[i + 1][1], edge[i][1]]), layer, color)


## 선을 따라 gap마다 놓은 막대 (size: 선을 따라 x, 가로질러 y): 침목
static func _bars(st: SurfaceTool, line: PackedVector2Array, gap: float, size: Vector2, layer: int, color: Color) -> void:
	var next := 0.0  # 이 변의 처음에서 다음 막대까지
	for i in line.size() - 1:
		var dir := line[i].direction_to(line[i + 1])
		var along := dir * size.x / 2.0
		var side := dir.orthogonal() * size.y / 2.0
		var long := line[i].distance_to(line[i + 1])
		while next < long:
			var c := line[i] + dir * next
			_patch(st, PackedVector2Array([c - along - side, c + along - side, c + along + side, c - along + side]), layer, color)
			next += gap
		next -= long


## 콘크리트 마당의 줄눈: 지도 눈금에 맞춘 가로세로 선
static func _joints(st: SurfaceTool, area: PackedVector2Array) -> void:
	var box := _bound(area)
	for axis in [0, 1]:
		for k in range(ceili(box.position[axis] / SLAB), floori(box.end[axis] / SLAB) + 1):
			var a := box.position
			var b := box.end
			a[axis] = k * SLAB
			b[axis] = k * SLAB
			for l in Geometry2D.intersect_polyline_with_polygon(PackedVector2Array([a, b]), area):
				_strip(st, l, 0.08, 2, CONCRETE.darkened(0.25))


static func _bound(area: PackedVector2Array) -> Rect2:
	var box := Rect2(area[0], Vector2.ZERO)
	for p in area:
		box = box.expand(p)
	return box


static func _ring(at: Vector2, r: float) -> PackedVector2Array:
	return PackedVector2Array(range(24).map(func(i): return at + Vector2.from_angle(TAU * i / 24) * r))


## 둥근 기둥: 네모 여섯을 돌려 겹친 12각형
static func _drum(out: Array, at: Vector2, r: float, low: float, high: float, color: Color) -> void:
	for i in 6:
		out.append([Transform3D(Basis(Vector3.UP, i * PI / 6.0).scaled_local(Vector3(2.0 * r * cos(PI / 12.0), high - low, 2.0 * r * sin(PI / 12.0))), Vector3(at.x, (low + high) / 2.0, at.y)), color])
