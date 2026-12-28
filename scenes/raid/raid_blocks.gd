## 레이드의 땅·벽·엄폐물·건물·지하 시설. 지붕 투명화(가까이 가면 지붕과 위층이 사라짐), 벽 컷어웨이, 층 전환을 맡는다.
## 지도(layout)와 플레이어가 있는 자리만 읽는다. 층마다 노드 하나(블록 묶음, 그리기 1번)라 나중에 3D 모델로 바꿀 때는 _layer만 고치면 된다.
extends Node3D

const Grid = preload("res://core/grid.gd")
const MapGen = preload("res://core/map_gen.gd")
const Style = preload("res://scenes/ui/ui_style.gd")

const WALL_HEIGHT := 2.0     # 야외의 담
const COVER_HEIGHT := 1.0    # 낮은 엄폐물·난간: 총구 높이보다 낮게
const STORY := 2.4           # 건물 한 층의 높이
const ROOF_NEAR := 3.0       # 건물에서 이 거리(m) 안이면 지붕이 걷힌다 (높은 건물은 가리는 만큼 더 멀리서부터)
const FADE_SEC := 0.25
const MAX_HOLES := 16        # cutaway.gdshader의 holes 크기와 같다
const STEPS := 6             # 반 층을 오르는 계단 단 수
const DOOR_HEIGHT := 2.1
const DOOR_THICK := 0.1
const SWING_SEC := 0.2       # 문짝이 다 열리는 시간
const SILL_HEIGHT := 0.9     # 창턱
const GLASS_TOP := 2.1
const CEILING := -0.15       # 지하 벽의 꼭대기: 땅(두께 0.12m) 위로 비치지 않게 그 밑에서 끝낸다
const CURB := 0.35           # 지하의 빈 곳 쪽 벽을 깎고 남긴 밑동 높이 (cutaway.gdshader의 STUB과 같다)

const WALL := Color(0.6, 0.6, 0.6)
const COVER := Color(0.48, 0.48, 0.48)
const GROUND := Color(0.32, 0.32, 0.32)
const FLOOR := Color(0.38, 0.38, 0.38)
const ROOF := Color(0.5, 0.5, 0.5)
const DOOR := Color(0.85, 0.85, 0.85)  # 벽보다 밝게: 닫힌 문이 뚫린 자리로 보이지 않게
const GLASS := Color(0.85, 0.85, 0.85, 0.35)

var _mat := ShaderMaterial.new()
var _layout: Dictionary
var _rows: int
var _houses: Array = []      # {rect, near, layers: [1층, 2층, ..., 지붕], fades: 층마다 0 보임 ~ 1 사라짐, signs: 층마다 [이름표], open}
var _wells: Array = []       # 계단실 [평면 Rect2, 맨 아래층, 맨 위층]
var _outdoor: Node3D         # 땅과 야외
var _under: Node3D           # 지하 시설 (없으면 null). 지하에 있거나 입구 건물이 열려 있을 때만 그린다
var _under_signs: Array = []
var _under_row := INF        # 지하의 첫 줄
var _ground_fade := 0.0
var _leaves: Array = []      # 문짝 {door: sim.doors의 항목, blocks: 그 층의 블록 묶음, i: 몇 번째 블록, swing: 0 닫힘 ~ 1 열림, sign: '잠김' 이름표나 null}
var _panes := {}             # 창유리 Vector3i(칸, LEFT면 -1 UP이면 0) -> [블록 묶음, 몇 번째 블록]
var _holes := {}             # 대상 이름 -> Vector4 (구멍이 서서히 열리고 닫히게)


## doors: 여닫는 문들 (RaidSim.doors). 열렸는지를 매 프레임 읽는다
func setup(layout: Dictionary, doors := []) -> void:
	_layout = layout
	_rows = layout.get("rows", layout.size.y)
	_mat.shader = preload("res://scenes/raid/cutaway.gdshader")
	var under: Dictionary = layout.get("under", {})
	if not under.is_empty():
		_under_row = layout.size.y - _rows
	var rest: PackedByteArray = layout.walls.duplicate()  # 건물을 뺀 야외
	for b in layout.get("buildings", []):
		var layers := []
		var signs := []  # 계단 이름표: 내가 있는 층 것만 보인다
		for f in b.floors:
			layers.append(_furnish(_story(b, f), Rect2i(b.rect.position + Vector2i(0, f * _rows), b.rect.size), doors))
			signs.append([])
			for p in b.stairs:
				if f < b.floors - 1:
					signs[f].append(Style.world_sign("▲ %d층" % (f + 2), Vector3(p.x + 1, (f + 0.5) * STORY + 0.8, p.y + 1)))
				if f > _lowest(b):
					signs[f].append(Style.world_sign("▼ %d층" % f if f > 0 else "▼ 지하", Vector3(p.x + 3, (f - 0.5) * STORY + 0.8, p.y + 1)))
			for s in signs[f]:
				layers[f].add_child(s)
		for p in b.stairs:
			_wells.append([Rect2(p, MapGen.WELL), _lowest(b), b.floors - 1])
		layers.append(_layer([_box(Rect2(b.rect).grow(Grid.HALF), b.floors * STORY, b.floors * STORY + 0.15, ROOF)]))
		_houses.append({"rect": Rect2(b.rect), "near": maxf(ROOF_NEAR, b.floors * STORY / 2.0 + 0.5), "layers": layers, "fades": layers.map(func(_l): return 0.0), "signs": signs, "open": false})
		for y in range(b.rect.position.y, b.rect.end.y + 1):
			for x in range(b.rect.position.x, b.rect.end.x + 1):
				rest[y * layout.size.x + x] = 0
	var ground := Rect2i(0, 0, layout.size.x, _rows)
	var outdoor := []
	var hatches: Array = layout.get("buildings", []).filter(func(b): return _lowest(b) < 0)
	_slab(outdoor, ground, func(c): return hatches.any(func(b): return _shaft(b, 0, c)), -0.12, 0.0, GROUND)
	for q in Grid.runs(rest, layout.size, ground, Grid.WALL):
		outdoor.append(_box(q, 0.0, WALL_HEIGHT, WALL))
	for i in ground.get_area():
		if rest[i] & 3 == Grid.COVER:
			outdoor.append(_box(Rect2(i % ground.size.x, i / ground.size.x, 1, 1), 0.0, COVER_HEIGHT, COVER))
	var thick := Grid.HALF * 2.0  # 지도 둘레의 담: 걸을 수 있는 칸 바로 바깥
	for q in [Rect2(-thick, -thick, ground.size.x + thick * 2.0, thick), Rect2(-thick, ground.size.y, ground.size.x + thick * 2.0, thick),
			Rect2(-thick, 0, thick, ground.size.y), Rect2(ground.size.x, 0, thick, ground.size.y)]:
		outdoor.append(_box(q, 0.0, WALL_HEIGHT, WALL))
	_outdoor = _layer(outdoor)
	if not under.is_empty():
		var dug := _dig(under)
		_under = _furnish(dug[0], Rect2i(0, int(_under_row), layout.size.x, _rows), doors)
		_layer(dug[1], QuadMesh.new(), _under)
		for p in under.stairs:
			_under_signs.append(Style.world_sign("▲ 지상", Vector3(p.x + 1, -STORY / 2.0 + 0.8, p.y + 1)))
			_under.add_child(_under_signs[-1])


## at: 플레이어의 평면 위치, story: 플레이어의 층 (-1 = 지하: 땅 위의 것은 모두 걷힌다)
## show: 벽에 가려지면 안 되는 것들. 이름 -> 발밑에서 1m 위의 위치와 구멍 반지름(w). shortcut: 앞에서부터 16개까지만, 한 화면에 더 많아지면 셰이더 배열을 늘린다
func update(dt: float, at: Vector2, story: int, show: Dictionary) -> void:
	_ground_fade = move_toward(_ground_fade, 1.0 if story < 0 else 0.0, dt / FADE_SEC)
	_outdoor.visible = _ground_fade < 1.0
	_outdoor.set_instance_shader_parameter("fade", _ground_fade)
	for h in _houses:
		h.open = story < 0 or h.rect.has_point(at) or (story == 0 and h.rect.grow(h.near).has_point(at))
		for f in h.layers.size():
			h.fades[f] = move_toward(h.fades[f], 1.0 if h.open and f > story else 0.0, dt / FADE_SEC)
			h.layers[f].visible = h.fades[f] < 1.0
			h.layers[f].set_instance_shader_parameter("fade", h.fades[f])
		for f in h.signs.size():
			for s in h.signs[f]:
				s.visible = h.open and f == story
	if _under:
		_under.visible = story < 0 or _wells.any(func(w): return w[1] < 0 and w[0].grow(ROOF_NEAR * 2.0).has_point(at))
		for s in _under_signs:
			s.visible = story < 0
	for l in _leaves:
		var goal := 1.0 if l.door.open else 0.0
		if l.swing != goal:
			l.swing = move_toward(l.swing, goal, dt / SWING_SEC)
			l.blocks.set_instance_transform(l.i, _leaf(l.door, l.swing)[0])
			if l.sign:
				l.sign.visible = false
	for k in show.keys() + _holes.keys().filter(func(o): return not show.has(o)):
		var old: Vector4 = _holes.get(k, Vector4.ZERO)
		_holes[k] = show.get(k, old)
		_holes[k].w = move_toward(old.w, show[k].w if show.has(k) else 0.0, dt * 2.0 / FADE_SEC)
		if _holes[k].w <= 0.0:
			_holes.erase(k)
	var list := PackedVector4Array(_holes.values().slice(0, MAX_HOLES))
	_mat.set_shader_parameter("hole_count", list.size())
	list.resize(MAX_HOLES)
	_mat.set_shader_parameter("holes", list)


## 창유리 하나가 깨져 사라진다
func shatter(cell: Vector2i, dir: Vector2i) -> void:
	var key := Vector3i(cell.x, cell.y, dir.x)
	_panes[key][0].set_instance_transform(_panes[key][1], Transform3D(Basis.from_scale(Vector3.ZERO), Vector3.ZERO))
	_panes.erase(key)


## 지붕이 덮고 있어 안이 보이지 않는 자리인지
func roofed(at: Vector2) -> bool:
	return _houses.any(func(h): return not h.open and h.rect.has_point(at))


## 그 자리의 바닥 높이: 층 높이 + 계단을 오르내린 만큼. pos는 지도 좌표 (위층은 rows줄씩 아래)
func height(pos: Vector2) -> float:
	var story := _level(pos.y)
	var flat := Vector2(pos.x, fposmod(pos.y, _rows))
	for w in _wells:
		if story >= w[1] and story <= w[2] and w[0].has_point(flat):
			var half := STORY / 2.0 * clampf((w[0].end.y - flat.y) / (MapGen.WELL.y - MapGen.LANDING), 0.0, 1.0)
			if flat.x >= w[0].get_center().x:  # 동쪽 두 칸은 아래층에서 올라온 계단
				return story * STORY - (half if story > w[1] else 0.0)
			return story * STORY + (half if story < w[2] else 0.0)
	return story * STORY


## 지도의 줄이 몇 층인지 (0 = 1층, -1 = 지하)
func _level(row: float) -> int:
	return -1 if row >= _under_row else floori(row / _rows)


## 건물의 맨 아래층
func _lowest(b: Dictionary) -> int:
	return -1 if b.kind == "hatch" else 0


## 블록 묶음 하나를 만들고, 그 자리(칸 범위 part)의 문짝과 창유리를 뒤에 덧붙인다
func _furnish(boxes: Array, part: Rect2i, doors: Array) -> MultiMeshInstance3D:
	var fixed := boxes.size()
	var here := doors.filter(func(d): return part.has_point(d.cell))
	boxes.append_array(here.map(func(d): return _leaf(d, 1.0 if d.open else 0.0)))
	var glass := _glass(part)
	boxes.append_array(glass.values())
	var node := _layer(boxes)
	for k in here.size():
		var sign = null
		if here[k].key != "":
			sign = Style.world_sign("잠김", boxes[fixed + k][0].origin + Vector3(0, 1.6, 0))
			node.add_child(sign)
		_leaves.append({"door": here[k], "blocks": node.multimesh, "i": fixed + k, "swing": 1.0 if here[k].open else 0.0, "sign": sign})
	for k in glass.size():
		_panes[glass.keys()[k]] = [node.multimesh, fixed + here.size() + k]
	return node


## 지하 시설. 방 사이의 벽은 얇은 블록이지만, 빈 곳(보이드)과 맞닿은 벽은 안쪽에서만 보이는 한 면짜리 판이다:
## 카메라를 등진 앞쪽(남쪽) 벽은 그려지지 않아 방을 가리지 않고, 바닥 끝의 낮은 밑동만 남는다. [블록들, 판들]
func _dig(under: Dictionary) -> Array:
	var down := Vector2i(0, int(_under_row))
	var part := Rect2i(down, Vector2i(_layout.size.x, _rows))
	var empty := func(c: Vector2i) -> bool: return MapGen.is_void(_layout.walls, _layout.size, under, c, down.y)
	var boxes := []
	var faces := []
	_slab(boxes, Rect2i(Vector2i.ZERO, part.size), empty, -STORY - 0.12, -STORY, FLOOR)
	for q in Grid.runs(_layout.walls, _layout.size, part, Grid.WALL):
		q.position -= Vector2(down)
		boxes.append(_box(q, -STORY, CEILING, WALL))
	for i in part.get_area():
		var c := Vector2i(i % part.size.x, i / part.size.x)
		if empty.call(c):
			continue
		if Grid.at(_layout.walls, _layout.size, c + down) == Grid.COVER:
			boxes.append(_box(Rect2(c, Vector2.ONE), -STORY, -STORY + COVER_HEIGHT, COVER))
		for dir in MapGen.SIDES:
			if empty.call(c + dir):
				var n := Vector3(-dir.x, 0, -dir.y)  # 방 안쪽
				faces.append([Transform3D(Basis(Vector3.UP.cross(n), Vector3.UP * (STORY + CEILING), n), Vector3(c.x + 0.5, (CEILING - STORY) / 2.0, c.y + 0.5) - n * 0.5), WALL])
				var along := Vector2(dir.abs().y, dir.abs().x)
				var from := Vector2(c + dir.max(Vector2i.ZERO))
				var q := Rect2(from, along).expand(from + Vector2(dir) * Grid.HALF)
				for side in [-1, 1]:  # 구석은 이어 붙인다
					if empty.call(c + Vector2i(along) * side):
						q = q.expand(from + along * (0.5 + side * (0.5 + Grid.HALF)))
				boxes.append(_box(q, -STORY, -STORY + CURB, WALL))
	for p in under.stairs:
		_flight(boxes, Rect2(p, Vector2(2, 5)), -STORY, -STORY, -STORY / 2.0)
		_flight(boxes, Rect2(p + Vector2i(2, 0), Vector2(2, 5)), -STORY, 0.0, -STORY / 2.0)
	return [boxes, faces]


## 바닥판: 줄마다 뚫린 칸(hole)에서 끊는다
func _slab(out: Array, r: Rect2i, hole: Callable, low: float, high: float, color: Color) -> void:
	for y in range(r.position.y, r.end.y):
		var x := r.position.x
		for k in range(x, r.end.x + 1):
			if k == r.end.x or hole.call(Vector2i(k, y)):
				if k > x:
					out.append(_box(Rect2(x, y, k - x, 1), low, high, color))
				x = k + 1


## 건물 한 층의 블록: 벽, 난간, 창턱, 바닥판, 계단
func _story(b: Dictionary, f: int) -> Array:
	var out := []
	var base := f * STORY
	var down := Vector2i(0, f * _rows)
	for kind in [[Grid.WALL, STORY, WALL], [Grid.COVER, COVER_HEIGHT, COVER], [Grid.WINDOW, SILL_HEIGHT, WALL]]:
		for q in Grid.runs(_layout.walls, _layout.size, Rect2i(b.rect.position + down, b.rect.size), kind[0]):
			q.position -= Vector2(down)
			out.append(_box(q, base, base + kind[1], kind[2]))
	_slab(out, b.rect, func(c): return _shaft(b, f, c), base - 0.12 if f > 0 else 0.0, base + 0.01, FLOOR)  # 아래층 벽 꼭대기와 겹쳐 깜빡이지 않게 1cm 위
	for p in b.stairs:
		if f < b.floors - 1:
			_flight(out, Rect2(p, Vector2(2, 5)), base, base, base + STORY / 2.0)
		# 돌아서 오르는 반 층은 위층의 것이다: 이 층에서 내려가는 계단 위를 덮지 않게. 맨 아래층에는 내려가는 계단이 없으니 그 층에 둔다
		if f == _lowest(b):
			_flight(out, Rect2(p + Vector2i(2, 0), Vector2(2, 5)), 0.0, STORY, STORY / 2.0)
		elif f > 1:
			_flight(out, Rect2(p + Vector2i(2, 0), Vector2(2, 5)), base - STORY / 2.0 - 0.2, base, base - STORY / 2.0)
	return out


## 문짝 블록. swing: 0 닫힘 ~ 1 열림. 문이 선 칸의 옆벽 쪽에 경첩을 달아, 열면 그 벽에 붙는다 (옆벽이 없으면 방 안으로 직각)
func _leaf(d: Dictionary, swing: float) -> Array:
	var story := _level(d.cell.y)
	var along := Vector2i(absi(d.dir.y), absi(d.dir.x))
	var solid := func(dir: Vector2i) -> bool: return Grid.WALL in [Grid.side(_layout.walls, _layout.size, d.cell, dir), Grid.at(_layout.walls, _layout.size, d.cell + dir)]
	if not solid.call(along):
		along = -along
	var inset := Grid.HALF + DOOR_THICK / 2.0 if solid.call(along) else 0.0
	var hinge := Vector2(d.cell.x, d.cell.y % _rows) + Vector2(0.5, 0.5) + Vector2(d.dir) * 0.5 + Vector2(along) * (0.5 - inset)
	var out := -Vector2(along) * cos(swing * PI / 2.0) - Vector2(d.dir) * sin(swing * PI / 2.0)  # 경첩에서 문 끝으로
	var c := hinge + out * (1.0 - inset) / 2.0
	return [Transform3D(Basis(Vector3(out.x, 0, out.y) * (1.0 - inset), Vector3(0, DOOR_HEIGHT, 0), Vector3(-out.y, 0, out.x) * DOOR_THICK),
			Vector3(c.x, story * STORY + DOOR_HEIGHT / 2.0, c.y)), DOOR]


## 층 하나(칸 범위 part)의 창유리: Vector3i(칸, LEFT면 -1 UP이면 0) -> 블록
func _glass(part: Rect2i) -> Dictionary:
	var out := {}
	var base := part.position.y / _rows * STORY
	for y in range(part.position.y, part.end.y + 1):
		for x in range(part.position.x, part.end.x + 1):
			for dir in [Vector2i.LEFT, Vector2i.UP]:
				if Grid.side(_layout.walls, _layout.size, Vector2i(x, y), dir) == Grid.WINDOW:
					var q := Rect2(x, y % _rows, 0, 1) if dir.x < 0 else Rect2(x, y % _rows, 1, 0)
					out[Vector3i(x, y, dir.x)] = _box(q.grow_individual(-dir.x * 0.03, -dir.y * 0.03, -dir.x * 0.03, -dir.y * 0.03), base + SILL_HEIGHT, base + GLASS_TOP, GLASS)
	return out


## 층 바닥이 뚫려 있는 계단 칸인지. 맨 위층의 서쪽 줄은 오를 계단이 없어 바닥을 깐다 (층계참 위만 뚫림)
func _shaft(b: Dictionary, f: int, c: Vector2i) -> bool:
	return f > _lowest(b) and b.stairs.any(func(p): return Rect2i(p, MapGen.WELL).has_point(c) and not (f == b.floors - 1 and c.x < p.x + 2 and c.y >= p.y + MapGen.LANDING))


## 계단 한 줄: 남쪽 끝 높이 south에서 층계참 높이 landing까지. low: 블록의 밑면
func _flight(out: Array, r: Rect2, low: float, south: float, landing: float) -> void:
	out.append(_box(Rect2(r.position, Vector2(r.size.x, MapGen.LANDING)), low, landing, FLOOR))
	var deep := (r.size.y - MapGen.LANDING) / STEPS
	for i in STEPS:
		out.append(_box(Rect2(r.position.x, r.end.y - deep * (i + 1), r.size.x, deep), low, lerpf(south, landing, (i + 0.5) / STEPS), FLOOR.lightened(0.05 * (i % 2 + 1))))


## 평면 q 위에 low~high 높이로 선 블록
func _box(q: Rect2, low: float, high: float, color: Color) -> Array:
	var c := q.get_center()
	return [Transform3D(Basis.from_scale(Vector3(q.size.x, high - low, q.size.y)), Vector3(c.x, (low + high) / 2.0, c.y)), color]


func _layer(boxes: Array, mesh: Mesh = BoxMesh.new(), parent: Node3D = self) -> MultiMeshInstance3D:
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_colors = true
	mm.mesh = mesh
	mm.instance_count = boxes.size()
	for i in boxes.size():
		mm.set_instance_transform(i, boxes[i][0])
		mm.set_instance_color(i, boxes[i][1])
	var mi := MultiMeshInstance3D.new()
	mi.multimesh = mm
	mi.material_override = _mat
	parent.add_child(mi)
	return mi
