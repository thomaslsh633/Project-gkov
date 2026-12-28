## 레이드의 벽·엄폐물·건물. 지붕 투명화(가까이 가면 지붕과 위층이 사라짐), 벽 컷어웨이, 층 전환을 맡는다.
## 지도(layout)와 플레이어가 있는 자리만 읽는다. 층마다 노드 하나(블록 묶음, 그리기 1번)라 나중에 3D 모델로 바꿀 때는 _layer만 고치면 된다.
extends Node3D

const Grid = preload("res://core/grid.gd")
const Style = preload("res://scenes/ui/ui_style.gd")

const WALL_HEIGHT := 2.0     # 야외 벽
const COVER_HEIGHT := 1.0    # 낮은 엄폐물: 총구 높이보다 낮게
const STORY := 2.4           # 건물 한 층의 높이
const ROOF_NEAR := 3.0       # 건물에서 이 거리(m) 안이면 지붕이 걷힌다
const FADE_SEC := 0.25
const MAX_HOLES := 16        # cutaway.gdshader의 holes 크기와 같다
const STEPS := 8             # 계단 단 수

const WALL := Color(0.6, 0.6, 0.6)
const COVER := Color(0.48, 0.48, 0.48)
const FLOOR := Color(0.38, 0.38, 0.38)
const ROOF := Color(0.5, 0.5, 0.5)

var _mat := ShaderMaterial.new()
var _layout: Dictionary
var _rows: int
var _houses: Array = []      # {rect, layers: [1층, (2층,) 지붕], fades: 층마다 0 보임 ~ 1 사라짐, signs, open}
var _holes := {}             # 대상 이름 -> Vector4 (구멍이 서서히 열리고 닫히게)


func setup(layout: Dictionary) -> void:
	_layout = layout
	_rows = layout.get("rows", layout.size.y)
	_mat.shader = preload("res://scenes/raid/cutaway.gdshader")
	var used := {}  # 건물에 속한 칸
	for b in layout.get("buildings", []):
		var layers := []
		for f in (2 if b.has("stairs") else 1):
			layers.append(_layer(_story(b, f)))
		for y in range(b.rect.position.y, b.rect.end.y):
			for x in range(b.rect.position.x, b.rect.end.x):
				used[Vector2i(x, y)] = true
		var signs := []  # 계단 이름표: 내가 있는 층 것만
		if b.has("stairs"):
			for f in 2:
				signs.append(Style.world_sign("▲ 2층" if f == 0 else "▼ 1층", Vector3(Rect2(b.stairs).get_center().x, STORY + 1.0, b.stairs.position.y + f * b.stairs.size.y)))
				layers[f].add_child(signs[f])
		var c := Rect2(b.rect).get_center()
		layers.append(_layer([_box(Vector3(c.x, layers.size() * STORY + 0.075, c.y), Vector3(b.rect.size.x, 0.15, b.rect.size.y), ROOF)]))
		_houses.append({"rect": Rect2(b.rect), "layers": layers, "fades": layers.map(func(_l): return 0.0), "signs": signs, "open": false})
	var outdoor := []
	for y in _rows:
		for x in layout.size.x:
			if not used.has(Vector2i(x, y)):
				_wall_box(outdoor, Vector2i(x, y), 0, WALL_HEIGHT)
	_layer(outdoor)


## at: 플레이어의 평면 위치, story: 플레이어의 층
## show: 벽에 가려지면 안 되는 것들. 이름 -> 발밑에서 1m 위의 위치와 구멍 반지름(w). shortcut: 앞에서부터 16개까지만, 한 화면에 더 많아지면 셰이더 배열을 늘린다
func update(dt: float, at: Vector2, story: int, show: Dictionary) -> void:
	for h in _houses:
		h.open = h.rect.has_point(at) or (story == 0 and h.rect.grow(ROOF_NEAR).has_point(at))
		for f in h.layers.size():
			h.fades[f] = move_toward(h.fades[f], 1.0 if h.open and f > story else 0.0, dt / FADE_SEC)
			h.layers[f].visible = h.fades[f] < 1.0
			h.layers[f].set_instance_shader_parameter("fade", h.fades[f])
		for f in h.signs.size():
			h.signs[f].visible = f == story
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


## 지붕이 덮고 있어 안이 보이지 않는 자리인지
func roofed(at: Vector2) -> bool:
	return _houses.any(func(h): return not h.open and h.rect.has_point(at))


## 그 자리의 바닥 높이: 층 높이 + 계단을 오른 만큼. pos는 지도 좌표(2층은 rows줄 아래)
func height(pos: Vector2) -> float:
	var story := floori(pos.y / _rows)
	if story > 0:
		return story * STORY
	for b in _layout.get("buildings", []):
		if b.has("stairs") and Rect2(b.stairs).grow_side(SIDE_TOP, 1.0).has_point(pos):
			return STORY * clampf((b.stairs.end.y - pos.y) / b.stairs.size.y, 0.0, 1.0)
	return 0.0


## 건물 한 층의 블록: 벽, 난간, 바닥판, 출입구 위 문틀, 계단
func _story(b: Dictionary, f: int) -> Array:
	var out := []
	var base := f * STORY
	var stairs: Rect2i = b.get("stairs", Rect2i())
	var well := Rect2i(stairs.position + Vector2i(0, -1), stairs.size + Vector2i(0, 1)) if f == 0 else Rect2i(stairs.position, Vector2i(stairs.size.x, 1))
	for y in range(b.rect.position.y, b.rect.end.y):
		for x in range(b.rect.position.x, b.rect.end.x):
			var c := Vector2i(x, y)
			var kind := _wall_box(out, c, f, STORY)
			if kind == Grid.WALL:
				continue
			if f == 0:
				out.append(_box(Vector3(x + 0.5, 0.0, y + 0.5), Vector3(1, 0.02, 1), FLOOR))
			elif not well.has_point(c) and not Rect2i(well.position + Vector2i(0, -1), well.size).has_point(c):  # 계단 구멍, 그 위 끝은 1층의 층계참
				out.append(_box(Vector3(x + 0.5, base - 0.06, y + 0.5), Vector3(1, 0.12, 1), FLOOR))
			if not b.rect.grow(-1).has_point(c):
				out.append(_box(Vector3(x + 0.5, base + STORY - 0.2, y + 0.5), Vector3(1, 0.4, 1), WALL))
	if f == 0 and b.has("stairs"):
		var x := Rect2(stairs).get_center().x
		for i in STEPS:
			var h := STORY * (i + 1) / STEPS
			var deep := float(stairs.size.y) / STEPS
			out.append(_box(Vector3(x, h / 2.0, stairs.end.y - deep * (i + 0.5)), Vector3(stairs.size.x, h, deep), FLOOR.lightened(0.05 * (i % 2 + 1))))
		out.append(_box(Vector3(x, STORY / 2.0, stairs.position.y - 0.5), Vector3(stairs.size.x, STORY, 1), FLOOR))  # 층계참
	return out


## 칸이 벽이나 엄폐물이면 블록을 더한다. 칸 종류를 돌려준다
func _wall_box(out: Array, c: Vector2i, f: int, wall_height: float) -> int:
	var kind := Grid.at(_layout.walls, _layout.size, c + Vector2i(0, f * _rows))
	if kind == Grid.WALL or kind == Grid.COVER:
		var h := wall_height if kind == Grid.WALL else COVER_HEIGHT
		out.append(_box(Vector3(c.x + 0.5, f * STORY + h / 2.0, c.y + 0.5), Vector3(1, h, 1), WALL if kind == Grid.WALL else COVER))
	return kind


func _box(center: Vector3, size: Vector3, color: Color) -> Array:
	return [Transform3D(Basis.from_scale(size), center), color]


func _layer(boxes: Array) -> MultiMeshInstance3D:
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_colors = true
	mm.mesh = BoxMesh.new()
	mm.instance_count = boxes.size()
	for i in boxes.size():
		mm.set_instance_transform(i, boxes[i][0])
		mm.set_instance_color(i, boxes[i][1])
	var mi := MultiMeshInstance3D.new()
	mi.multimesh = mm
	mi.material_override = _mat
	add_child(mi)
	return mi
