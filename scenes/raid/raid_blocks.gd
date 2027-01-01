## 레이드의 땅·벽·엄폐물·건물·지하 시설. 지붕 투명화(가까운 건물과 겨눈 건물은 지붕과 위층이 사라짐), 벽 컷어웨이, 층 전환을 맡는다.
## 지도(layout)와 플레이어가 있는 자리만 읽는다. 층마다 노드 하나(블록 묶음, 그리기 1번)라 나중에 3D 모델로 바꿀 때는 props만 고치면 된다.
extends Node3D

const Grid = preload("res://core/grid.gd")
const MapGen = preload("res://core/map_gen.gd")
const Heights = preload("res://core/heights.gd")
const SiteMap = preload("res://core/site_map.gd")
const Style = preload("res://scenes/ui/ui_style.gd")
const SiteView = preload("res://scenes/raid/site_view.gd")
const RaidFx = preload("res://scenes/raid/raid_fx.gd")
const Shapes = preload("res://scenes/raid/shapes.gd")

const WALL_HEIGHT := 2.0     # 야외의 담
const COVER_HEIGHT := 1.0    # 낮은 엄폐물·난간: 총구 높이보다 낮게
const GOODS_GAP := 0.05      # 벽에 붙은 물건의 면이 벽과 겹쳐 깜빡이지 않게
const STORY := Grid.STORY
const NEAR := 8.0            # 이 거리(m) 안의 건물은 안이 보인다. 카메라가 비스듬해 3층 건물이 그 뒤의 땅을 3.7m 가리니, 그보다는 넓어야 내가 안 가린다
const KEEP := 1.0            # 열린 건물은 이만큼(m) 더 멀어지고
const CLOSE_SEC := 1.0       # 이만큼(초) 지나야 닫힌다 (경계에서 깜빡이지 않게)
const BLOCKING := 40.0    # 이보다 먼 건물(m)은 카메라를 가리지 못한다
const CLEAR := 5.0           # 카메라와 나 사이에서 비워 두는 둘레 (m): 땅에서는 이만큼, 카메라 쪽으로 갈수록 좁아져
const CLEAR_TOP := 0.8       # 카메라 높이에서는 이만큼
const SIGN_NEAR := 3.0       # 건물에서 이 거리(m) 안이면 계단·엘리베이터 이름표가 보인다
const FADE_SEC := 0.25
const CHUNK := 48            # 야외와 지하의 물건을 나눠 묶는 너비 (m)
const MAX_HOLES := 16        # cutaway.gdshader의 holes 크기와 같다
const STEPS := 6             # 반 층을 오르는 계단 단 수
const RAMP_STEPS := 12       # 거점의 한 층짜리 곧은 계단
const RAIL := 0.95           # 계단 난간의 높이
const BAR := 0.07            # 난간 봉의 굵기
const DOOR_HEIGHT := 2.0     # 문·창·출입구의 윗선. 그 위는 벽이 이어진다
const DOOR_THICK := 0.1
const SWING_SEC := 0.2       # 문짝이 다 열리는 시간
const SLIDE_SEC := 0.5       # 엘리베이터 문이 다 열리는 시간 (rules.lift.door_sec보다 짧게)
const SILL_HEIGHT := Grid.SILL_HEIGHT
const PARAPET := 0.45        # 지붕 둘레의 턱
const SKIN := 0.12           # 바깥벽은 안의 벽(0.24m)보다 이만큼 밖으로 두껍게 그린다: 1.5배. 판정은 그대로다
const EAVE := 0.3 + SKIN     # 지붕의 처마
const BROW := 0.9            # 피라미드 지붕의 처마
const SHEET := 1.0           # ∧자 지붕의 슬레이트 판 폭
const CEILING := -0.15       # 지하 벽의 꼭대기: 땅(두께 0.12m) 위로 비치지 않게 그 밑에서 끝낸다

const WALL := Color(0.6, 0.6, 0.6)
const COVER := Color(0.48, 0.48, 0.48)
const BOARD := Color(0.68, 0.68, 0.68)     # 석고 벽
const BORE := Color(0.16, 0.16, 0.16)      # 총알구멍
const LOOK := {"plaster": 1.0, "sandbag": 3.0, "lamp": 4.0, "shape": 5.0, "concrete": 6.0, "asphalt": 7.0, "epoxy": 8.0, "lino": 9.0, "vinyl": 10.0, "raised": 11.0, "metlakh": 12.0, "white": 13.0, "terrazzo": 14.0, "mat": 15.0, "grating": 16.0, "checker": 17.0}  # 재질마다의 무늬 (cutaway.gdshader). lamp는 상한 정도 대신 켜졌는지(1)
const TIERS := 4             # 모래주머니의 층
const BORES := 48
const LAMP_Y := 1.95          # 벽등의 높이
const POLE := 4.0             # 가로등의 높이
const BULBS := {"room": Vector3(0.34, 0.16, 0.1), "hall": Vector3(1.2, 0.08, 0.1), "bay": Vector3(0.6, 0.22, 0.2), "bunker": Vector3(0.44, 0.2, 0.12)}  # 벽등의 [길이, 높이, 두께] (m)
const GANG := [[-0.35, -0.42, 0.34], [-0.35, 0.42, 0.34], [0.25, -0.42, 0.0], [0.25, 0.42, 0.0]]  # 투광등 네 개의 자리 [앞, 옆, 위] (m)
const POST := Color(0.54, 0.54, 0.54)      # 가로등의 기둥
const GROUND := Color(0.32, 0.32, 0.32)
const FLOOR := Color(0.38, 0.38, 0.38)
const ROOF := Color(0.5, 0.5, 0.5)
const DOOR := Color(0.85, 0.85, 0.85)  # 벽보다 밝게: 닫힌 문이 뚫린 자리로 보이지 않게
const GLASS := Color(0.85, 0.85, 0.85, 0.35)

var mat := ShaderMaterial.new()  # 시야 그림자의 값은 raid.gd가 넣어 준다 (바닥의 안개 판과 같은 것)
var _layout: Dictionary
var _rows: int
var _solid: PackedByteArray   # 계단 사이의 난간을 뺀 벽: 난간은 봉으로 따로 그린다 (_rail)
var _over: PackedByteArray    # 문·창·출입구 윗선보다 위의 벽: 뚫린 자리 없이 이어진다
var _houses: Array = []      # {rect, layers: [1층, 2층, ..., 지붕], fades: 층마다 0 보임 ~ 1 사라짐, signs: 층마다 [이름표], open: 안이 보이는지, top: 그때 보이는 맨 위층, left: 닫히기까지 남은 초, kin: 벽을 맞댄 건물까지의 자리들, lid: 닫힌 채 위층이 걷힌 자리를 덮는 판}
var _cars: Array = []        # 엘리베이터 칸 [RaidSim.lifts의 항목, 블록 묶음]. 첫 블록은 바닥, 나머지(벽과 닫힌 문)는 나를 태우고 움직일 때만 그린다
var _outdoor: Node3D         # 땅과 야외
var _cellars: Array = []     # 지하층마다 {node, fade}: 앞이 지하 1층. 내가 있는 층만 그린다
var _under_row := INF        # 지하의 첫 줄 = 맨 아래층의 첫 줄
var _ground_fade := 0.0
var _over_cell := {}         # 1층 칸 -> 그 자리에 선 건물 (_houses의 항목)
var _steps := {}             # 바닥 높이가 달라지는 칸: 계단실
var _leaves: Array = []      # 문짝 {door: sim.doors의 항목, blocks: 그 층의 블록 묶음, i: 몇 번째 블록, swing: 0 닫힘 ~ 1 열림, sign: '잠김' 이름표나 null}
var _things := {}            # 물건(layout.props의 번호) -> [블록 묶음, 첫 블록, 블록 수]
var _racks: Array = []       # 키 큰 가구와 커튼: 물건(layout.props)이 아니라 부서지지 않는 것
var _meshes := {}            # 모양(shapes.gd) -> 메쉬
var _inner := {}             # 층의 블록 묶음 -> 그 층 안의 물건들 (창틀은 아님). 천장이 덮은 동안은 그리지 않는다
var _built := {}             # 건물이 선 평면 칸
var _mine := {}              # 물건이 차지한 칸: 콘크리트 엄폐물과 겹쳐 그리지 않게
var _bores := {}             # 층의 블록 묶음 -> [그 층 석고 벽의 총알구멍 묶음, 다음 자리]
var _lamps := {}             # 등(layout.lamps의 번호) -> [블록 묶음, 몇 번째 블록부터, 몇 개]. 차단기의 표시등은 "b0", "b1"…
var _panes := {}             # 창유리 Vector3i(칸, LEFT면 -1 UP이면 0) -> [블록 묶음, 몇 번째 블록]
var _holes := {}             # 대상 이름 -> Vector4 (구멍이 서서히 열리고 닫히게)


## doors, lifts: 여닫는 문과 엘리베이터 (RaidSim의 것). 상태를 매 프레임 읽는다
func setup(layout: Dictionary, doors := [], lifts := []) -> void:
	for l in lifts:
		doors = doors + l.doors
	_layout = layout
	_rows = layout.get("rows", layout.size.y)
	mat.shader = preload("res://scenes/raid/cutaway.gdshader")
	mat.set_shader_parameter("floors", preload("res://textures/floors.png"))
	mat.set_shader_parameter("bumps", preload("res://textures/floors_n.png"))
	mat.set_shader_parameter("stains", preload("res://textures/stains.png"))
	var under: Dictionary = layout.get("under", {})
	if not under.is_empty():
		_under_row = layout.size.y - _rows * under.depth
	if layout.get("inside", false):
		_solid = layout.walls
		_over = layout.walls.duplicate()
		for g in layout.get("gaps", []):
			Grid.put_side(_over, layout.size, g.cell, g.dir, Grid.WALL)
		_outdoor = props(_rooms())
		return
	_solid = layout.walls.duplicate()
	for b in layout.get("buildings", []).filter(func(o): return o.floors > 1):
		for p in b.stairs:
			for i in b.floors * MapGen.WELL.y:
				Grid.put_side(_solid, layout.size, p + Vector2i(MapGen.WELL.x / 2, i / b.floors + i % b.floors * _rows), Vector2i.LEFT, Grid.OPEN)
	_over = layout.walls.duplicate()
	for d in doors:
		var along := Vector2i(absi(d.dir.y), absi(d.dir.x))
		var thin := [d.cell + along, d.cell - along].any(func(c): return Grid.side(layout.walls, layout.size, c, d.dir) == Grid.THIN)
		Grid.put_side(_over, layout.size, d.cell, d.dir, Grid.THIN if thin else Grid.WALL)
	for p in layout.get("props", []):
		for i in p.rect.get_area():
			_mine[p.rect.position + Vector2i(i % p.rect.size.x, i / p.rect.size.x)] = true
	for b in layout.get("buildings", []):
		for i in b.rect.get_area():
			_built[b.rect.position + Vector2i(i % b.rect.size.x, i / b.rect.size.x)] = true
	_racks = racks(layout) + SiteMap.goods(layout.get("buildings", []), {}).filter(func(g): return g.has("flat")).map(func(g): return _placed(layout, g))
	for b in layout.get("buildings", []):
		for dir in MapGen.SIDES:
			for c in MapGen.face(b.rect, dir):
				for f in MapGen.covered(b):
					Grid.put_side(_over, layout.size, c + Vector2i(0, f * _rows), dir, Grid.WALL)
	var rest: PackedByteArray = layout.walls.duplicate()  # 건물을 뺀 야외
	for b in layout.get("buildings", []):
		var layers := []
		var signs := []  # 계단 이름표: 내가 있는 층 것만 보인다
		for f in b.floors:
			layers.append(_furnish(_story(b, f), Rect2i(b.rect.position + Vector2i(0, f * _rows), b.rect.size), doors))
			signs.append([])
			for p in b.stairs:
				if f < b.floors - 1:
					signs[f].append(Style.world_sign("▲ 옥상" if MapGen.on_deck(b, f + 1) else "▲ %d층" % (f + 2), Vector3(p.x + 1, (f + 0.5) * STORY + 0.8, p.y + 1)))
				if f > 0:
					signs[f].append(Style.world_sign("▼ %d층" % f, Vector3(p.x + 3, (f - 0.5) * STORY + 0.8, p.y + 1)))
			if f == 0:
				signs[f].append_array(b.get("cellars", []).map(func(s): return _down_sign(s.at, 0)))
			if b.has("lift"):
				signs[f].append(Style.world_sign("엘리베이터", Vector3(b.lift.get_center().x, f * STORY + DOOR_HEIGHT + 0.4, b.lift.end.y + 0.2)))
			for s in signs[f]:
				layers[f].add_child(s)
			if not MapGen.on_deck(b, f):
				_bare(layers[f], false)
		if MapGen.tall(b) > b.floors:
			layers.append(props([_upper(b)[1], _upper(b)[3]]))
		var lid := props([_box(_outline(b), 0.0, 0.02, ROOF.darkened(0.3))])
		match b.get("roof", ""):
			"gable":
				layers.append(props(_gable(b), PrismMesh.new()))
			"pyramid":
				layers.append(props(_pyramid(b), _spire()))
			_:
				layers.append(props(_roof(b)))
		_houses.append({"rect": Rect2(b.rect), "layers": layers, "fades": layers.map(func(_l): return 0.0), "signs": signs, "open": false, "top": 0, "left": 0.0, "lid": lid, "dim": 0.0, "lit": -2, "cut": -1, "caps": [_cap(b.rect), _cap(b.rect)]})
		for p in b.stairs:
			for i in MapGen.WELL.x * MapGen.WELL.y:
				_steps[p + Vector2i(i % MapGen.WELL.x, i / MapGen.WELL.x)] = true
		for i in b.rect.get_area():
			_over_cell[b.rect.position + Vector2i(i % b.rect.size.x, i / b.rect.size.x)] = _houses[-1]
		for y in range(b.rect.position.y, b.rect.end.y + 1):
			for x in range(b.rect.position.x, b.rect.end.x + 1):
				rest[y * layout.size.x + x] = 0
	for h in _houses:  # 벽을 맞댄 건물은 한 건물이라 함께 열린다
		h.kin = _houses.filter(func(o): return o.rect.grow(Grid.HALF).intersects(h.rect)).map(func(o): return o.rect)
	var ground := Rect2i(0, 0, layout.size.x, _rows)
	var outdoor := []
	var scenery: Dictionary = layout.get("scenery", {})  # 도면대로 세운 맵: 땅과 길이 지도 밖으로 이어진다
	for c in scenery.get("trees", []):  # SiteView가 그린다
		rest[c.y * layout.size.x + c.x] = 0
	for w in scenery.get("ways", []):
		if w.kind == "fence":
			for s in SiteMap.fence_sides(w.line):
				Grid.put_side(rest, layout.size, s[0], s[1], Grid.OPEN)
	for s in under.get("stairs", []):
		for i in MapGen.WELL.x * MapGen.WELL.y:
			_steps[s.at + Vector2i(i % MapGen.WELL.x, i / MapGen.WELL.x)] = true
	var shafts := MapGen.wells(under, 0)
	if scenery.is_empty():
		_slab(outdoor, ground, func(c): return shafts.any(func(s): return _hole(s.at, c)), -0.12, 0.0, GROUND)
	else:
		var land := ground.grow(SiteView.BEYOND)
		var from := land.position.y  # 지하로 가는 계단이 있는 줄만 칸으로 끊어 깐다
		for y in ground.size.y:
			if shafts.any(func(s): return y >= s.at.y and y < s.at.y + MapGen.WELL.y):
				if y > from:
					outdoor.append(_box(Rect2(land.position.x, from, land.size.x, y - from), -0.12, 0.0, GROUND))
				_slab(outdoor, Rect2i(land.position.x, y, land.size.x, 1), func(c): return shafts.any(func(s): return _hole(s.at, c)), -0.12, 0.0, GROUND)
				from = y + 1
		outdoor.append(_box(Rect2(land.position.x, from, land.size.x, land.end.y - from), -0.12, 0.0, GROUND))
		outdoor.append_array(SiteView.blocks(scenery))
	for q in Grid.runs(rest, layout.size, ground, Grid.WALL):
		outdoor.append(_box(q, 0.0, WALL_HEIGHT, WALL))
	for i in ground.get_area():
		if rest[i] & 3 == Grid.COVER and not _mine.has(Vector2i(i % ground.size.x, i / ground.size.x)):
			outdoor.append(_box(Rect2(i % ground.size.x, i / ground.size.x, 1, 1), 0.0, COVER_HEIGHT, COVER))
	if scenery.is_empty():  # 지도 둘레의 담: 걸을 수 있는 칸 바로 바깥
		outdoor.append_array(_rim(Rect2(ground), Grid.HALF * 2.0, 0.0, WALL_HEIGHT, WALL))
	_outdoor = props(outdoor, BoxMesh.new(), ground)
	if not scenery.is_empty():
		var paint := MeshInstance3D.new()
		paint.mesh = SiteView.ground(scenery)
		paint.material_override = mat
		_outdoor.add_child(paint)
	for l in lifts:
		var car := [_box(Rect2(l.rect), -0.12, 0.012, FLOOR.lightened(0.12))]
		_walls(car, l.rect, 0.0, STORY)
		_cars.append([l, props(car + l.doors.slice(0, 2).map(func(d): return _leaf(d, 0.0)))])
	for k in under.get("depth", 0):
		var story: int = -1 - k
		var node := _furnish(_dig(under, story), Rect2i(MapGen.origin(layout.size, _rows, story), ground.size), doors)
		for s in MapGen.wells(under, story):
			if s.top <= k:
				node.add_child(Style.world_sign("▲ 지하 %d층" % k if k > 0 else "▲ 지상", Vector3(s.at.x + 1, (story + 0.5) * STORY + 0.8, s.at.y + 1)))
			if s.deep > k + 1:
				node.add_child(_down_sign(s.at, story))
		for c in under.get("breakers", []):
			if _level(c.y) == story:
				node.add_child(Style.world_sign("차단기", Vector3(c.x + 0.5, story * STORY + 2.2, c.y % _rows + 0.3)))
		_cellars.append({"node": node, "fade": 1.0})


## at: 보는 눈(나, 드론)의 평면 위치, story: 그 층 (-1 = 지하 1층: 지하에서는 땅 위의 것이 모두 걷힌다). 그보다 높은 건물은 그 층까지 걷히고 낮은 건물은 지붕이 보인다
## near: 이 거리(m) 안의 건물은 천장이 걷혀 구조가 드러난다(나는 NEAR, 드론은 시야 거리). 안 보이는 곳은 시야 그림자가 덮는다. 그 밖의 건물은 지붕과 외벽이 선다
## tops: 멀어도 여는 자리 (평면 x, 평면 y, 보여 줄 맨 위층): 겨눈 위층, 보이는 적이 있는 위층. 앞의 것이 먼저다
## ride: 나를 태우고 움직이는 엘리베이터의 번호 (-1 없음). 그동안은 그 칸만 남기고 모두 걷어 빈 곳으로 만든다
## lens: 카메라의 자리, focus: 화면이 보는 자리 (둘 다 월드 좌표). 닫힌 건물도 카메라를 가리는 위층은 걷는다
## show: 벽에 가려지면 안 되는 것들. 이름 -> 발밑에서 1m 위의 위치와 구멍 반지름(w). shortcut: 앞에서부터 16개까지만, 한 화면에 더 많아지면 셰이더 배열을 늘린다
func update(dt: float, at: Vector2, story: int, near: float, show: Dictionary, ride := -1, tops := [], lens := Vector3.INF, focus := Vector3.ZERO) -> void:
	for i in _cars.size():
		var l: Dictionary = _cars[i][0]
		_cars[i][1].position.y = l.y * STORY
		_cars[i][1].visible = ride == i or (ride < 0 and l.y <= story)
		_cars[i][1].multimesh.visible_instance_count = -1 if ride == i else 1
	_ground_fade = move_toward(_ground_fade, 1.0 if story < 0 or ride >= 0 else 0.0, dt / FADE_SEC)
	_outdoor.visible = _ground_fade < 1.0
	_fade(_outdoor, _ground_fade)
	for h in _houses:
		var gap := INF
		for r in h.kin:
			gap = minf(gap, at.distance_to(at.clamp(r.position, r.end)))
		var k := -1 if gap == 0.0 or tops.is_empty() else tops.find_custom(func(p): return h.kin.any(func(r): return r.has_point(Vector2(p.x, p.y))))
		h.left = maxf(0.0, h.left - dt)
		if k >= 0 or story < 0 or gap <= near + (KEEP if h.open else 0.0):
			h.top = int(tops[k].z) if k >= 0 else story
			h.left = CLOSE_SEC
		h.open = h.left > 0.0
		var dim := 1.0 if story < h.layers.size() - 1 else 0.0  # 올려다보는 지붕에는 땅의 시야가 얼룩지지 않게
		if h.dim != dim:
			h.dim = dim
			h.layers[-1].set_instance_shader_parameter("dim", dim)
		var cut: int = h.top + 1 if h.open else _cut(h, story, lens, [focus, Vector3(at.x, focus.y, at.y)]) if gap < BLOCKING and lens.is_finite() else h.layers.size()
		h.lid.visible = not h.open and cut < h.layers.size() and ride < 0
		h.lid.position.y = cut * STORY
		if h.cut != cut:
			h.cut = cut
			_shade(h)
		for f in h.layers.size():
			var goal := 1.0 if ride >= 0 or f >= cut else 0.0
			if h.fades[f] == goal:
				continue
			h.fades[f] = move_toward(h.fades[f], goal, dt / FADE_SEC)
			h.layers[f].visible = h.fades[f] < 1.0
			_fade(h.layers[f], h.fades[f])
			if f > 0:
				_bare(h.layers[f - 1], h.fades[f] > 0.0)
		var lit: int = h.top if h.open and gap <= SIGN_NEAR and ride < 0 else -1  # 이름표를 켤 층
		if h.lit != lit:
			h.lit = lit
			for f in h.signs.size():
				for s in h.signs[f]:
					s.visible = f == lit
	for k in _cellars.size():
		var u: Dictionary = _cellars[k]
		u.fade = move_toward(u.fade, 0.0 if story == -1 - k else 1.0, dt / FADE_SEC)
		u.node.visible = u.fade < 1.0
		_fade(u.node, u.fade)
	for l in _leaves:
		var goal := 1.0 if l.door.open else 0.0
		if l.swing != goal:
			l.swing = move_toward(l.swing, goal, dt / (SLIDE_SEC if l.door.has("slide") else SWING_SEC))
			l.blocks.set_instance_transform(l.i, _leaf(l.door, l.swing)[0])
		if l.sign:
			l.sign.visible = l.door.key != "" and not roofed(Vector2(l.door.cell) + Vector2(0.5, 0.5))
	for k in show.keys() + _holes.keys().filter(func(o): return not show.has(o)):
		var old: Vector4 = _holes.get(k, Vector4.ZERO)
		_holes[k] = show.get(k, old)
		_holes[k].w = move_toward(old.w, show[k].w if show.has(k) else 0.0, dt * 2.0 / FADE_SEC)
		if _holes[k].w <= 0.0:
			_holes.erase(k)
	var list := PackedVector4Array(_holes.values().slice(0, MAX_HOLES))
	mat.set_shader_parameter("hole_count", list.size())
	var low := INF
	for o in list:
		low = minf(low, o.y)
	mat.set_shader_parameter("hole_low", low - 1.0 if list.size() > 0 else 0.0)
	list.resize(MAX_HOLES)
	mat.set_shader_parameter("holes", list)


## 층의 블록 묶음과 거기 딸린 물건들을 함께 흐린다
func _fade(layer: Node3D, v: float) -> void:
	if layer.get_instance_shader_parameter("fade") != v:
		for n in [layer] + layer.get_children().filter(func(c): return c is MultiMeshInstance3D):
			n.set_instance_shader_parameter("fade", v)


## 층의 천장이 걷혔으면 그 안의 물건을 보인다
func _bare(layer: Node3D, on: bool) -> void:
	for n in _inner.get(layer, []):
		n.visible = on


## 닫힌 건물 h에서 걷어야 하는 맨 아래층: 카메라(lens)와 보여야 할 자리(marks) 사이를 가리는 첫 층. 없으면 층의 수
func _cut(h: Dictionary, story: int, lens: Vector3, marks: Array) -> int:
	for f in range(maxi(story, 0) + 1, h.layers.size()):
		for m in marks:
			var up := clampf(((f + 1) * STORY - m.y) / (lens.y - m.y), 0.0, 1.0)  # 그 층의 꼭대기가 카메라까지의 어디쯤인지
			var p := Vector2(m.x, m.z).lerp(Vector2(lens.x, lens.z), up)
			if p.distance_to(p.clamp(h.rect.position, h.rect.end)) < CLEAR * (1.0 - up) + CLEAR_TOP:
				return f
	return h.layers.size()


## 창유리 하나가 깨져 사라진다
func shatter(cell: Vector2i, dir: Vector2i) -> void:
	var key := Vector3i(cell.x, cell.y, dir.x)
	_panes[key][0].set_instance_transform(_panes[key][1], Transform3D(Basis.from_scale(Vector3.ZERO), Vector3.ZERO))
	_panes.erase(key)


## 지붕이나 위층이 덮고 있어 안이 보이지 않는 자리인지. pos는 지도 좌표
func roofed(pos: Vector2) -> bool:
	var h: Dictionary = _over_cell.get(Vector2i(int(pos.x), posmod(int(pos.y), _rows)), {})
	return not h.is_empty() and (not h.open or h.top > _level(pos.y))


## 그 자리에서 보이는 맨 위층. story: 건물 밖과 닫힌 건물에서 쓰는 화면의 층
func top(pos: Vector2, story: int) -> int:
	var h: Dictionary = _over_cell.get(Vector2i(int(pos.x), posmod(int(pos.y), _rows)), {})
	return h.top if h.get("open", false) else story


## 그 자리의 바닥 높이: 층 높이 + 계단을 오르내린 만큼. pos는 지도 좌표 (위층은 rows줄씩 아래)
func height(pos: Vector2) -> float:
	var story := _level(pos.y)
	var flat := Vector2(pos.x, fposmod(pos.y, _rows))
	for c in _cars:
		if c[0].at == story and Rect2(c[0].rect).has_point(flat):
			return c[0].y * STORY
	return MapGen.height(_layout, story, flat) if _steps.has(Vector2i(flat)) or _layout.has("ramps") else story * STORY


## 지도의 줄이 몇 층인지 (0 = 1층, -1 = 지하 1층)
func _level(row: float) -> int:
	return floori((row - (_layout.size.y if row >= _under_row else 0)) / _rows)


## 블록 묶음 하나를 만들고, 그 자리(칸 범위 part)의 문짝과 창유리, 물건을 뒤에 덧붙인다
func _furnish(boxes: Array, part: Rect2i, doors: Array) -> MultiMeshInstance3D:
	var fixed := boxes.size()
	var here := doors.filter(func(d): return part.has_point(d.cell))
	boxes.append_array(here.map(func(d): return _leaf(d, 1.0 if d.open else 0.0)))
	var glass := _glass(part)
	boxes.append_array(glass.values())
	var shapes := {"frame": _frames(part)}
	for g in _racks:
		if part.has_point(g.rect.position):
			shapes.get_or_add(_bundle(g.get("piece", "rack"), g.rect, part), []).append_array(_pieces(g, g.get("piece", "rack")))
	var node := props(boxes, BoxMesh.new(), part, shapes)
	for k in here.size():
		var sign = null
		if here[k].key != "":
			sign = Style.world_sign("잠김", boxes[fixed + k][0].origin + Vector3(0, 1.6, 0))
			node.add_child(sign)
		_leaves.append({"door": here[k], "blocks": node.multimesh, "i": fixed + k, "swing": 1.0 if here[k].open else 0.0, "sign": sign})
	for k in glass.size():
		_panes[glass.keys()[k]] = [node.multimesh, fixed + here.size() + k]
	return node


## 지하의 한 층. 판 칸에만 바닥을 깔고 그 둘레에 벽을 세운다. 나머지는 빈 곳(보이드)
func _dig(under: Dictionary, story: int) -> Array:
	var base := story * STORY
	var part := Rect2i(MapGen.origin(_layout.size, _rows, story), Vector2i(_layout.size.x, _rows))
	var empty := MapGen.voids(_layout.walls, _layout.size, _rows, under, story)
	var stairs := MapGen.wells(under, story)
	var lower: Array = stairs.filter(func(s): return s.deep > -story)  # 더 내려가는 계단
	var out := []
	var r: Rect2i = (under.digs[-1 - story] + stairs.map(func(s): return Rect2i(s.at, MapGen.WELL))).reduce(func(a, b): return a.merge(b))
	for p in under.tunnels + under.bunkers:
		empty.merge(_pave(out, p.get("paving", []), story, base - 0.12, base))
	_slab(out, r, func(c): return empty.has(c) or lower.any(func(s): return _hole(s.at, c) if s.top == -story else Rect2i(s.at + Vector2i(2, 0), Vector2i(2, MapGen.WELL.y)).has_point(c)), base - 0.12, base, FLOOR, "concrete")
	_walls(out, Rect2i(r.position + part.position, r.size), base, base + STORY + CEILING)
	for i in r.get_area():
		var c: Vector2i = r.position + Vector2i(i % r.size.x, i / r.size.x)
		if Grid.at(_layout.walls, _layout.size, c + part.position) == Grid.COVER and not _mine.has(c + part.position):
			out.append(_box(Rect2(c, Vector2.ONE), base, base + COVER_HEIGHT, COVER))
	for s in stairs:
		if s.top < -story:
			_flight(out, Rect2(s.at, Vector2(2, 5)), base, base, base + STORY / 2.0)
		if s in lower:
			_pit(out, s.at, story)
		else:  # 맨 아래층: 위층으로 돌아 오르는 반 층의 밑이 막혀 있다
			_flight(out, Rect2(s.at + Vector2i(2, 0), Vector2(2, 5)), base, base + STORY, base + STORY / 2.0)
	return out


## story층에서 내려다보이는 지하 계단: 동쪽의 내려가는 줄, 층계참, 둘레의 벽
func _pit(out: Array, p: Vector2i, story: int) -> void:
	var base := story * STORY
	_walls(out, Rect2i(p + MapGen.origin(_layout.size, _rows, story - 1), MapGen.WELL), base - STORY, base + CEILING)
	_flight(out, Rect2(p + Vector2i(2, 0), Vector2(2, 5)), base - STORY, base, base - STORY / 2.0)
	out.append(_box(Rect2(p, Vector2(2, MapGen.LANDING)), base - STORY, base - STORY / 2.0, FLOOR))


func _down_sign(p: Vector2i, story: int) -> Label3D:
	return Style.world_sign("▼ 지하 %d층" % (1 - story), Vector3(p.x + 3, (story + 0.5) * STORY + 0.8, p.y + 1))


## 거점: 땅도 하늘도 없이 방에만 바닥을 깔고 벽을 세운다. 나머지는 빈 곳(보이드). 계단은 둘레의 벽이 함께 오르내린다
func _rooms() -> Array:
	var part := Rect2i(Vector2i.ZERO, _layout.size)
	var ramps: Array = _layout.get("ramps", [])
	var out := []
	_slab(out, part, func(c): return Grid.at(_layout.walls, _layout.size, c) == Grid.WALL or ramps.any(func(r): return r.rise < 0.0 and r.rect.has_point(c)), -0.12, 0.0, FLOOR)
	_walls(out, part, 0.0, STORY)
	for r in ramps:
		_walls(out, r.rect, minf(r.rise, STORY), maxf(r.rise + STORY, 0.0))
		var q := Rect2(r.rect)
		var side := Vector2(r.dir).abs()
		var deep: float = q.size.dot(side) / RAMP_STEPS
		for i in RAMP_STEPS:
			var step := Rect2(q.position + side * deep * i, q.size - side * (q.size - Vector2.ONE * deep))
			var high := MapGen.height(_layout, 0, step.get_center())
			out.append(_box(step, minf(0.0, high) - 0.12, high, FLOOR.lightened(0.05 * (i % 2 + 1))))
		var end := q.get_center() + Vector2(r.dir) * (q.size.dot(side) / 2.0 - Grid.HALF - 0.03)  # 끝의 벽에 난 문
		out.append(_box(Rect2(end, Vector2.ZERO).grow_individual(0.5 if side.y else 0.03, 0.5 if side.x else 0.03, 0.5 if side.y else 0.03, 0.5 if side.x else 0.03), r.rise, r.rise + DOOR_HEIGHT, DOOR))
	return out


## 한 층(칸 범위 part)의 벽, 난간, 창턱. 문·창·출입구는 벽에 난 구멍이라 그 위로는 벽이 top까지 끊기지 않는다
func _walls(out: Array, part: Rect2i, low: float, top: float, thin := false, outer := false) -> void:
	var board := [[_layout.walls, Grid.THIN, low, low + DOOR_HEIGHT, BOARD], [_over, Grid.THIN, low + DOOR_HEIGHT, top, BOARD]] if thin else []
	for k in board + [[_layout.walls, Grid.WALL, low, low + DOOR_HEIGHT, WALL], [_over, Grid.WALL, low + DOOR_HEIGHT, top, WALL],
			[_solid, Grid.COVER, low, low + COVER_HEIGHT, COVER], [_layout.walls, Grid.WINDOW, low, low + SILL_HEIGHT, WALL]]:
		for q in Grid.runs(k[0], _layout.size, part, k[1]):
			q.position.y -= part.position.y / _rows * _rows
			out.append(_box(q, k[2], k[3], k[4]) + ([Color(LOOK.plaster, 0, 0)] if k[1] == Grid.THIN else []))
			if outer:
				out.append_array(_skin(q, Rect2i(part.position.x, part.position.y % _rows, part.size.x, part.size.y)).map(func(s): return _box(s, k[2], k[3], k[4])))


## 건물 r의 둘레에 선 벽 q의 바깥 면에 덧대는 겉. 옆 건물과 맞댄 자리에는 없다
func _skin(q: Rect2, r: Rect2i) -> Array[Rect2]:
	var out: Array[Rect2] = []
	var a := int(q.size.y < q.size.x)  # 벽을 가로지르는 축
	var o := 1 - a
	var way := -1 if absf(q.get_center()[a] - r.position[a]) < 0.01 else 1 if absf(q.get_center()[a] - r.end[a]) < 0.01 else 0
	if way == 0:
		return out
	var along := Vector2i(a, o)
	var over := Vector2i(o, a) * way
	var c := Vector2i.ZERO
	c[a] = r.position[a] - 1 if way < 0 else r.end[a]
	var from := INF
	for k in range(ceili(q.position[o]), floori(q.end[o]) + 1):
		c[o] = k
		var on := k < floori(q.end[o]) and not _built.has(c)
		if on and from == INF:
			from = q.position[o] if k == ceili(q.position[o]) else float(k)
			if k == r.position[o] and not _built.has(c - along - over):
				from -= SKIN  # 모퉁이: 옆 벽의 겉까지
		elif not on and from < INF:
			var to := q.end[o] if k == floori(q.end[o]) else float(k)
			if k == r.end[o] and not _built.has(c - over):
				to += SKIN
			var s := Rect2()
			s.position[o] = from
			s.size[o] = to - from
			s.position[a] = q.end[a] if way > 0 else q.position[a] - SKIN
			s.size[a] = SKIN
			out.append(s)
			from = INF
	return out


## 건물 b의 평면에 바깥벽을 더한 것. 옆 건물과 맞댄 쪽은 벽이 두껍지 않다
func _outline(b: Dictionary) -> Rect2:
	var r := Rect2(b.rect).grow(Grid.HALF)
	for side in [[SIDE_LEFT, Rect2i(b.rect.position.x - 1, b.rect.position.y, 1, b.rect.size.y)], [SIDE_RIGHT, Rect2i(b.rect.end.x, b.rect.position.y, 1, b.rect.size.y)],
			[SIDE_TOP, Rect2i(b.rect.position.x, b.rect.position.y - 1, b.rect.size.x, 1)], [SIDE_BOTTOM, Rect2i(b.rect.position.x, b.rect.end.y, b.rect.size.x, 1)]]:
		if not _layout.buildings.any(func(h): return h.rect.intersects(side[1])):
			r = r.grow_side(side[0], SKIN)
	return r


## 바닥판: 줄마다 뚫린 칸(hole)에서 끊는다
func _slab(out: Array, r: Rect2i, hole: Callable, low: float, high: float, color: Color, paved := "") -> void:
	for y in range(r.position.y, r.end.y):
		var x := r.position.x
		for k in range(x, r.end.x + 1):
			if k == r.end.x or hole.call(Vector2i(k, y)):
				if k > x:
					out.append(_box(Rect2(x, y, k - x, 1), low, high, color) + ([Color(LOOK[paved], 0, 0)] if paved else []))
				x = k + 1


## story층의 바닥재를 깐 방들. 돌려주는 것: 깐 칸들 {평면 칸: true} (_slab은 그 자리를 비운다)
func _pave(out: Array, zones: Array, story: int, low: float, high: float) -> Dictionary:
	var done := {}
	for z in zones.filter(func(o): return o.story == story):
		out.append(_box(Rect2(z.rect), low, high, FLOOR) + [Color(LOOK[z.floor], 0, 0)])
		for i in z.rect.get_area():
			done[z.rect.position + Vector2i(i % z.rect.size.x, i / z.rect.size.x)] = true
	return done


## 건물 한 층에서 방이 아닌 자리(홀, 복도, 계단실)의 바닥재
func _hall(b: Dictionary, f: int) -> String:
	return "terrazzo" if f > 0 else b.get("floor", "concrete" if MapGen.tall(b) > b.floors else "terrazzo")


## 바닥 위에 얹는 것: 출입문 안쪽의 고무 매트, 지하 계단 앞과 정비실 가운데 배수로의 철 그레이팅. 시야 안개 판(바닥에서 3cm 위)보다 낮아야 한다
func _trims(out: Array, b: Dictionary, f: int) -> void:
	var low := f * STORY + 0.01
	for z in b.get("paving", []).filter(func(o): return o.story == f and o.floor == "epoxy" and mini(o.rect.size.x, o.rect.size.y) > 4):
		var long := int(z.rect.size.y > z.rect.size.x)
		var half := Vector2(0.2, 0.2)
		half[long] = z.rect.size[long] / 2.0 - 2.0
		var strip := Rect2(Rect2(z.rect).get_center() - half, half * 2.0)
		if range(strip.size[long] + 1.0).any(func(i): return Grid.at(_layout.walls, _layout.size, Vector2i(strip.position + half * Vector2(1 - long, long).orthogonal().abs() + Vector2(1 - long, long) * i) + Vector2i(0, f * _rows)) != Grid.OPEN):
			continue
		out.append(_box(Rect2(Rect2(z.rect).get_center() - half, half * 2.0), low, low + 0.012, FLOOR) + [Color(LOOK.grating, 0, 0)])
	if f > 0:
		return
	for dir in MapGen.SIDES if _hall(b, f) == "terrazzo" else []:  # 차와 짐이 드나드는 건물에는 깔지 않는다
		for c in MapGen.face(b.rect, dir):
			if Grid.side(_layout.walls, _layout.size, c, dir) in [Grid.OPEN, Grid.DOOR] and not _built.has(c + dir):
				var half := Vector2(0.5, 0.4) if dir.x == 0 else Vector2(0.4, 0.5)
				out.append(_box(Rect2(Vector2(c) + Vector2(0.5, 0.5) - half, half * 2.0), low, low + 0.012, FLOOR) + [Color(LOOK.mat, 0, 0)])
	for s in b.get("cellars", []):
		out.append(_box(Rect2(s.at.x + 2.15, s.at.y + MapGen.WELL.y + 0.1, 1.7, 0.6), low, low + 0.012, FLOOR) + [Color(LOOK.grating, 0, 0)])


## 건물 한 층의 블록: 벽, 난간, 창턱, 바닥판, 계단
func _story(b: Dictionary, f: int) -> Array:
	var out := []
	var base := f * STORY
	_walls(out, Rect2i(b.rect.position + Vector2i(0, f * _rows), b.rect.size), base, base + STORY, b.get("thin", false), true)
	var paved := _pave(out, b.get("paving", []), f, base - 0.12 if f > 0 else 0.0, base + 0.01)
	_slab(out, b.rect, func(c): return paved.has(c) or _shaft(b, f, c), base - 0.12 if f > 0 else 0.0, base + 0.01, ROOF.darkened(0.12) if MapGen.on_deck(b, f) else FLOOR, "" if MapGen.on_deck(b, f) else _hall(b, f))  # 아래층 벽 꼭대기와 겹쳐 깜빡이지 않게 1cm 위
	if f == 0:
		for s in b.get("cellars", []):
			_pit(out, s.at, 0)
	_trims(out, b, f)
	if MapGen.tall(b) > b.floors:
		out.append_array([_upper(b)[0], _upper(b)[2]])
	for p in b.stairs:
		var mid: float = p.x + 2.0
		var foot := base if f == 0 else INF  # 1층의 계단은 속이 찼고, 그 위의 계단은 얇은 판이라 밑이 보인다
		if f < b.floors - 1:
			_flight(out, Rect2(p, Vector2(2, 5)), foot, base, base + STORY / 2.0)
			_rail(out, Vector3(mid - BAR, base, p.y + 5), Vector3(mid - BAR, base + STORY / 2.0, p.y + MapGen.LANDING))
		elif f > 0:  # 맨 위층의 뚫린 곳 앞
			_rail(out, Vector3(p.x, base, p.y + 5), Vector3(mid, base, p.y + 5))
		# 돌아서 오르는 반 층은 위층의 것이다: 이 층에서 내려가는 계단 위를 덮지 않게. 맨 아래층에는 내려가는 계단이 없으니 그 층에 둔다
		if f != 1:
			var high := STORY if f == 0 else base
			_flight(out, Rect2(p + Vector2i(2, 0), Vector2(2, 5)), foot, high, high - STORY / 2.0)
			_rail(out, Vector3(mid + BAR, high, p.y + 5), Vector3(mid + BAR, high - STORY / 2.0, p.y + MapGen.LANDING))
	return out


## 높은 창고의 위쪽 벽 [북, 남, 서, 동]. 화면 안쪽인 북쪽과 서쪽은 안에 들어가도 끝까지 서고, 앞쪽인 남쪽과 동쪽은 지붕과 함께 걷힌다
func _upper(b: Dictionary) -> Array:
	var thick := Grid.HALF * 2.0 + SKIN
	return _rim(_outline(b).grow(-thick), thick, b.floors * STORY, MapGen.tall(b) * STORY, WALL)


## 키 큰 선반과 가구들 (rect는 격자의 칸 범위)
static func racks(layout: Dictionary) -> Array:
	var out := []
	for g in SiteMap.goods(layout.get("buildings", []), layout.get("under", {})).filter(func(o): return o.tall):
		out.append(_placed(layout, g))
	return out


static func _placed(layout: Dictionary, g: Dictionary) -> Dictionary:
	return g.merged({"rect": Rect2i(g.rect.position + MapGen.origin(layout.size, layout.rows, g.story), g.rect.size)}, true)


## 칸 범위 r에 놓인 모양이 들어갈 묶음의 이름. 야외와 지하처럼 지도만큼 넓은 층(part)은 CHUNK마다 나눈다: 화면 밖의 묶음은 그리지 않는다
func _bundle(shape: String, r: Rect2i, part: Rect2i) -> String:
	return shape if part.size.x <= CHUNK else "%s %d" % [shape, r.position.x / CHUNK]


## 창 하나(2m)마다의 창틀
func _frames(part: Rect2i) -> Array:
	var base := part.position.y / _rows * STORY
	return Grid.runs(_layout.walls, _layout.size, part, Grid.WINDOW).map(func(q):
		var c: Vector2 = q.get_center()
		var a := int(q.size.y < q.size.x)
		c[a] += signf(c[a] - Rect2(part).get_center()[a]) * SKIN / 2.0  # 바깥벽은 밖으로만 두껍다
		return _piece("frame", 1 - a, Vector3(c.x, base + SILL_HEIGHT, c.y - part.position.y / _rows * _rows), 1.0))


## 모양 하나를 k번 직각으로 돌려 at에 놓은 블록. tone: 밝기
func _piece(shape: String, k: int, at: Vector3, tone: float) -> Array:
	return [Transform3D(Shapes.turn(k), at), Color(tone, tone, tone), Color(LOOK.shape, 0, 0)]


## 물건 p를 그리는 블록들. 벽에 댄 쪽(dir)이 있는 가구는 그쪽에 등을 대고 하나가 선다. 나머지는 모양을 칸마다 하나씩 이어 놓는다. 늘리지 않으니 어느 크기든 굵기가 같다. 짐은 칸마다, 상판이 이어지는 작업대는 물건마다 밝기가 조금 다르다
func _pieces(p: Dictionary, shape: String) -> Array:
	var r: Rect2i = p.rect
	if p.has("dir"):
		var mid := Rect2(r).get_center() - (Vector2.ZERO if r.position.y >= _rows or _built.has(r.position) else Vector2(p.dir) * SKIN)  # 건물 밖의 것은 두꺼운 벽만큼 나온다
		return [_piece(shape, [Vector2i.UP, Vector2i.LEFT, Vector2i.DOWN, Vector2i.RIGHT].find(p.dir), Vector3(mid.x, _level(mid.y) * STORY, fposmod(mid.y, _rows)), 0.9 + 0.05 * (hash(r.position) / 4 % 5))]
	return range(r.get_area()).map(func(i):
		var c := r.position + Vector2i(i % r.size.x, i / r.size.x)
		var dice := hash(c)
		var k := dice % 4 if shape == "crate" else dice % 2 * 2 + int(r.size.y > r.size.x)
		return _piece(shape, k, Vector3(c.x + 0.5, _level(c.y) * STORY, c.y % _rows + 0.5), 0.9 + 0.05 * ((dice if shape in ["crate", "rack"] else hash(r.position)) / 4 % 5)))


## 재질이 있는 낮은 엄폐물 p(layout.props의 항목)의 모양. ""면 블록으로 쌓는다. 실내의 좁고 긴 것은 작업대, 나머지 나무는 상자
func _shape(p: Dictionary) -> String:
	if p.has("piece"):
		return p.piece
	if p.kind != "wood":
		return ""
	var flat := Vector2i(p.rect.position.x, p.rect.position.y % _rows)
	var long: bool = mini(p.rect.size.x, p.rect.size.y) == 1 and p.rect.get_area() > 1
	return "bench" if long and (p.rect.position.y >= _rows or _layout.get("buildings", []).any(func(b): return b.rect.has_point(flat))) else "crate"


## 낮은 엄폐물 p의 블록들. 모래주머니는 위로 갈수록 좁아지는 층이고, 모양이 없는 나머지는 상자 하나다
func _thing(p: Dictionary) -> Array:
	if _shape(p):
		return _pieces(p, _shape(p))
	var base := _level(p.rect.position.y) * STORY
	var q := Rect2(p.rect.position.x, p.rect.position.y % _rows, p.rect.size.x, p.rect.size.y).grow(-GOODS_GAP)
	var many := TIERS if p.kind == "sandbag" else 1
	return range(many).map(func(k): return _box(q.grow(-0.05 * k), base + COVER_HEIGHT * k / many, base + COVER_HEIGHT * (k + 1) / many, COVER) + [Color(LOOK.get(p.kind, 0.0), 0, k)])


## 해를 가리는 것은 보이는 맨 위층뿐이고, 그 아래와 걷힌 위는 상자(caps)가 대신 가린다. 층마다 블록이 수천 개라 모두 그림자로 그리면 느리다.
## 지붕을 걷어도 방은 그늘지고 창으로만 볕이 든다
func _shade(h: Dictionary) -> void:
	for f in h.layers.size():
		h.layers[f].cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if f == h.cut - 1 else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var spans := [[0.0, (h.cut - 1) * STORY - 0.1], [h.cut * STORY, (h.layers.size() - 1) * STORY + 0.2]]
	for k in 2:
		var high: float = spans[k][1] - spans[k][0]
		h.caps[k].visible = high > 0.0
		if h.caps[k].visible:
			h.caps[k].scale.y = high
			h.caps[k].position.y = spans[k][0] + high / 2.0


## 그림자만 드리우는 상자
func _cap(r: Rect2i) -> MeshInstance3D:
	var out := MeshInstance3D.new()
	out.mesh = BoxMesh.new()
	out.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY
	out.scale = Vector3(r.size.x, 1.0, r.size.y)
	out.position = Vector3(r.position.x + r.size.x / 2.0, 0.0, r.position.y + r.size.y / 2.0)
	out.visible = false
	add_child(out)
	return out


## 등의 블록들. 무늬가 있는 것이 빛나는 부분이고 맨 앞에 모여 있다
func _lamp(l: Dictionary) -> Array:
	var base := _level(l.cell.y) * STORY
	var at := Vector2(l.cell.x + 0.5, l.cell.y % _rows + 0.5)
	var off := [Color(LOOK.lamp, 0, 0)]
	var glass: Color = RaidFx.GLOW[l.kind]
	if BULBS.has(l.kind):
		at += Vector2(l.twin - l.cell) * 0.5 + Vector2(l.dir) * (0.5 - Grid.HALF - 0.05)
		var s: Vector3 = BULBS[l.kind] / 2.0
		var half := Vector2(s.x, s.z) if l.dir.x == 0 else Vector2(s.z, s.x)
		return [_box(Rect2(at, Vector2.ZERO).grow_individual(half.x, half.y, half.x, half.y), base + LAMP_Y - s.y * 2.0, base + LAMP_Y, glass) + off]
	var head: Vector2 = l.head
	var turn := Basis(Vector3.UP, -(head - l.foot).angle())  # x쪽이 비추는 쪽
	var mid: Vector2 = (l.foot + head) / 2.0
	var out := [[Transform3D(turn.scaled_local(Vector3(l.foot.distance_to(head) + 0.1, 0.08, 0.08)), Vector3(mid.x, POLE, mid.y)), POST], _box(Rect2(l.foot, Vector2.ZERO).grow(0.07), 0.0, POLE, POST)]
	if l.kind != "gate":
		return [[Transform3D(turn.scaled_local(Vector3(0.7, 0.08, 0.3)), Vector3(head.x, POLE - 0.06, head.y)), glass] + off] + out
	for g in GANG:  # 네 등이 저마다 조금씩 바깥으로 벌어진다
		var p: Vector2 = head + l.face * g[0] + l.face.orthogonal() * g[1]
		out.push_front([Transform3D((turn * Basis(Vector3.UP, -signf(g[1]) * 0.3)).scaled_local(Vector3(0.38, 0.12, 0.46)), Vector3(p.x, POLE + g[2] - 0.06, p.y)), glass] + off)
	for k in [0, 2]:  # 등 둘씩을 매단 가로대
		var p: Vector2 = head + l.face * GANG[k][0]
		out.append([Transform3D(turn.scaled_local(Vector3(0.07, 0.07, 1.1)), Vector3(p.x, POLE + GANG[k][2] + 0.04, p.y)), POST])
	return out


## 등 i(차단기는 "b번호")를 켜거나 끈다
func light(i, on: bool) -> void:
	for k in _lamps[i][2]:
		_lamps[i][0].set_instance_custom_data(_lamps[i][1] + k, Color(LOOK.lamp, float(on), 0))


## 물건 i가 상했다. left: 남은 내구도 (1 = 멀쩡함, 0 = 부서져 사라짐)
func wear(i: int, left: float) -> void:
	var t: Array = _things[i]
	for k in range(t[1], t[1] + t[2]):
		if left <= 0.0:
			t[0].set_instance_transform(k, Transform3D(Basis.from_scale(Vector3.ZERO), Vector3.ZERO))
		else:
			var look: Color = t[0].get_instance_custom_data(k)
			t[0].set_instance_custom_data(k, Color(look.r, 1.0 - left, look.b))


## 석고 벽에 난 총알구멍. at: 지도 좌표의 벽 자리, alt: 바닥에서의 높이, line: 그 벽이 선 경계(LEFT나 UP). 층마다 BORES개까지, 그다음은 오래된 것부터 옮겨 쓴다
func bore(at: Vector2, alt: float, line: Vector2i) -> void:
	var h: Dictionary = _over_cell.get(Vector2i(int(at.x), posmod(int(at.y), _rows)), {})
	if h.is_empty():
		return
	var layer: Node3D = h.layers[_level(at.y)]
	if not _bores.has(layer):
		var none := [Transform3D(Basis.from_scale(Vector3.ZERO), Vector3.ZERO), BORE]
		var node := props(range(BORES).map(func(_k): return none))
		node.reparent(layer)  # 층이 걷히면 함께 사라진다
		_bores[layer] = [node.multimesh, 0]
	var b: Array = _bores[layer]
	var deep := Grid.HALF + 0.015
	b[0].set_instance_transform(b[1], _box(Rect2(at.x, fposmod(at.y, _rows), 0, 0).grow_individual(deep if line.x else 0.04, deep if line.y else 0.04, deep if line.x else 0.04, deep if line.y else 0.04),
			_level(at.y) * STORY + alt - 0.04, _level(at.y) * STORY + alt + 0.04, BORE)[0])
	b[1] = (b[1] + 1) % BORES


## ∧자 지붕: 긴 쪽을 따라 놓은 세모 기둥(PrismMesh)들. 처마가 조금 나오고, 양 끝에 벽 색의 세모(박공)가 보인다. 골이 진 슬레이트 판처럼 기둥마다 높이와 색이 조금 다르고, 용마루에 덮개가 있다
func _gable(b: Dictionary) -> Array:
	var r := Rect2(b.rect)
	var long := r.size.y >= r.size.x  # 용마루가 남북으로
	var across := (r.size.x if long else r.size.y) + EAVE * 2.0
	var along := (r.size.y if long else r.size.x) + EAVE * 2.0
	var high := MapGen.ridge(b.rect, "gable") + 0.15
	var low: float = MapGen.tall(b) * STORY
	var turn := Basis.IDENTITY if long else Basis(Vector3.UP, PI / 2.0)
	var at := Vector3(r.get_center().x, low + high / 2.0, r.get_center().y)
	var many := maxi(1, roundi(along / SHEET))
	var out := []
	for i in many:
		var off := turn * Vector3(0, 0, ((i + 0.5) / many - 0.5) * along)
		out.append([Transform3D(turn.scaled_local(Vector3(across, high + 0.08 * (i % 2), along / many)), at + off + Vector3(0, 0.04 * (i % 2), 0)), ROOF.darkened(0.09 * (i % 2) + 0.04 * (hash(i) % 3))])
	out.append([Transform3D(turn.scaled_local(Vector3(0.7, 0.7 * high / across * 2.0, along)), at + Vector3(0, high / 2.0, 0)), ROOF.lightened(0.12)])
	out.append([Transform3D(turn.scaled_local(Vector3(across - EAVE * 3.0, high - EAVE, along + 0.04)), at - Vector3(0, EAVE / 2.0, 0)), WALL])
	return out


## 피라미드 지붕: 처마가 벽보다 BROW만큼 나온다. 꼭대기에 덮개
func _pyramid(b: Dictionary) -> Array:
	var c := Rect2(b.rect).get_center()
	var wide := Vector2(b.rect.size) + Vector2.ONE * BROW * 2.0
	var high := MapGen.ridge(b.rect, "pyramid") + 0.15
	var low: float = MapGen.tall(b) * STORY
	return [[Transform3D(Basis.from_scale(Vector3(wide.x, high, wide.y)), Vector3(c.x, low, c.y)), ROOF],
			[Transform3D(Basis.from_scale(Vector3(wide.x, high, wide.y) * 0.16), Vector3(c.x, low + high * 0.88, c.y)), ROOF.lightened(0.12)]]


## 밑면이 1×1이고 높이가 1인 네모 뿔 (밑면은 보일 일이 없어 뺐다)
static func _spire() -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	st.set_smooth_group(-1)  # 면마다 각지게
	for k in 4:
		var turn := Basis(Vector3.UP, k * PI / 2.0)
		for v in [Vector3(-0.5, 0, 0.5), Vector3(0, 1, 0), Vector3(0.5, 0, 0.5)]:
			st.add_vertex(turn * v)
	st.generate_normals()
	return st.commit()


## 평지붕: 판과 둘레의 턱. 옥상이면 계단탑과 옥탑방의 지붕만
func _roof(b: Dictionary) -> Array:
	var r := _outline(b)
	var low: float = MapGen.tall(b) * STORY + 0.15
	if MapGen.has_deck(b):
		var huts: Array = b.stairs.map(func(p): return Rect2(p, MapGen.WELL))
		for p in b.plan.filter(func(q): return float(b.floors) in q.floors):
			huts.append_array(p.get("rooms", []).map(func(q): return Rect2(b.rect.position.x + q.area[0], b.rect.position.y + q.area[1], q.area[2], q.area[3])))
		return huts.map(func(q): return _box(q.grow(EAVE), low - 0.15, low, ROOF))
	return [_box(r, low - 0.15, low, ROOF)] + _rim(r.grow(-Grid.HALF * 2.0), Grid.HALF * 2.0, low, low + PARAPET, WALL)


## 평면 r의 바깥에 두른 두께 thick의 턱이나 담
func _rim(r: Rect2, thick: float, low: float, high: float, color: Color) -> Array:
	return [Rect2(r.position - Vector2(thick, thick), Vector2(r.size.x + thick * 2.0, thick)), Rect2(r.position.x - thick, r.end.y, r.size.x + thick * 2.0, thick),
			Rect2(r.position.x - thick, r.position.y, thick, r.size.y), Rect2(r.end.x, r.position.y, thick, r.size.y)].map(func(q): return _box(q, low, high, color))


## 문짝 블록. swing: 0 닫힘 ~ 1 열림. 방 안으로 반 바퀴 돌아 문 옆의 벽에 붙는다. 엘리베이터 문은 벽 속으로 미끄러져 들어간다
func _leaf(d: Dictionary, swing: float) -> Array:
	if d.has("slide"):
		var low := _level(d.cell.y) * STORY
		return _box(Rect2(d.cell.x + 0.015 + d.slide * swing, d.cell.y % _rows - DOOR_THICK / 2.0, 0.97, DOOR_THICK), low, low + DOOR_HEIGHT, DOOR)
	var along := Vector2(absi(d.dir.y), absi(d.dir.x))
	var axis := Vector2(d.cell.x + 0.5, d.cell.y % _rows + 0.5) + Vector2(d.dir) * (0.5 - swing * (Grid.HALF + DOOR_THICK / 2.0)) + along * 0.5
	var out := -along * cos(swing * PI) - Vector2(d.dir) * sin(swing * PI)  # 경첩에서 문 끝으로
	var c := axis + out * 0.5
	return [Transform3D(Basis(Vector3(out.x, 0, out.y), Vector3(0, DOOR_HEIGHT, 0), Vector3(-out.y, 0, out.x) * DOOR_THICK),
			Vector3(c.x, _level(d.cell.y) * STORY + DOOR_HEIGHT / 2.0, c.y)), DOOR]


## 층 하나(칸 범위 part)의 창유리: Vector3i(칸, LEFT면 -1 UP이면 0) -> 블록
func _glass(part: Rect2i) -> Dictionary:
	var out := {}
	var base := part.position.y / _rows * STORY
	for y in range(part.position.y, part.end.y + 1):
		for x in range(part.position.x, part.end.x + 1):
			for dir in [Vector2i.LEFT, Vector2i.UP]:
				if Grid.side(_layout.walls, _layout.size, Vector2i(x, y), dir) == Grid.WINDOW:
					var q := Rect2(x, y % _rows, 0, 1) if dir.x < 0 else Rect2(x, y % _rows, 1, 0)
					out[Vector3i(x, y, dir.x)] = _box(q.grow_individual(-dir.x * 0.03, -dir.y * 0.03, -dir.x * 0.03, -dir.y * 0.03), base + SILL_HEIGHT, base + DOOR_HEIGHT, GLASS)
	return out


## 층 바닥이 뚫려 있는 계단이나 엘리베이터 칸인지
func _shaft(b: Dictionary, f: int, c: Vector2i) -> bool:
	return b.get("lift", Rect2i()).has_point(c) or f > 0 and b.stairs.any(func(p): return Rect2i(p, MapGen.WELL).has_point(c)) or f == 0 and b.get("cellars", []).any(func(s): return _hole(s.at, c))


## 땅에 뚫린 지하 계단 p의 칸인지. 서쪽 줄은 오를 계단이 없어 바닥을 깐다 (층계참 위만 뚫림)
func _hole(p: Vector2i, c: Vector2i) -> bool:
	return Rect2i(p, MapGen.WELL).has_point(c) and (c.x >= p.x + 2 or c.y < p.y + MapGen.LANDING)


## 계단 한 줄: 남쪽 끝 높이 south에서 층계참 높이 landing까지. low: 블록의 밑면 (INF면 얇은 판)
func _flight(out: Array, r: Rect2, low: float, south: float, landing: float) -> void:
	out.append(_box(Rect2(r.position, Vector2(r.size.x, MapGen.LANDING)), minf(low, landing - Heights.THICK), landing, FLOOR))
	var deep := (r.size.y - MapGen.LANDING) / STEPS
	for i in STEPS:
		var high := lerpf(south, landing, (i + 0.5) / STEPS)
		out.append(_box(Rect2(r.position.x, r.end.y - deep * (i + 1), r.size.x, deep), minf(low, high - Heights.THICK), high, FLOOR.lightened(0.05 * (i % 2 + 1))))


## 바닥의 a에서 b까지 봉으로 된 난간: 손잡이 하나와 기둥 셋
func _rail(out: Array, a: Vector3, b: Vector3) -> void:
	var up := Vector3(0, RAIL, 0)
	out.append([Transform3D(Basis.looking_at(b - a).scaled_local(Vector3(BAR, BAR, a.distance_to(b))), (a + b) / 2.0 + up), WALL])
	for k in [0.0, 0.5, 1.0]:
		out.append([Transform3D(Basis.from_scale(Vector3(BAR, RAIL, BAR)), a.lerp(b, k) + up / 2.0), WALL])


## 평면 q 위에 low~high 높이로 선 블록
func _box(q: Rect2, low: float, high: float, color: Color) -> Array:
	var c := q.get_center()
	return [Transform3D(Basis.from_scale(Vector3(q.size.x, high - low, q.size.y)), Vector3(c.x, (low + high) / 2.0, c.y)), color]


## 블록 묶음 [[Transform3D, 색, (무늬)], ...]을 벽과 같은 재질로 그린다. part: 이 칸 범위에 놓인 물건도 함께 (아직 그리지 않은 것만)
## 무늬 = Color(LOOK의 번호, 상한 정도 0~1, 몇째 층). shapes: 묶음의 이름(_bundle) -> 모양(shapes.gd)의 블록들. 이름마다 묶음 하나가 딸린다
func props(boxes: Array, mesh: Mesh = BoxMesh.new(), part := Rect2i(), shapes := {}) -> MultiMeshInstance3D:
	var mm := MultiMesh.new()
	var sets := {"": mm}
	var all: Array = _layout.get("props", []) if part.has_area() else []
	for i in all.size():
		if part.has_point(all[i].rect.position) and not _things.has(i):
			var made := _thing(all[i])
			var key := _bundle(_shape(all[i]), all[i].rect, part) if _shape(all[i]) else ""
			var list: Array = shapes.get_or_add(key, []) if key else boxes
			_things[i] = [sets.get_or_add(key, MultiMesh.new()), list.size(), made.size()]
			list.append_array(made)
	var lamps: Array = _layout.get("lamps", []) if part.has_area() else []
	for i in lamps.size():
		if part.has_point(lamps[i].cell) and not _lamps.has(i):
			_lamps[i] = [mm, boxes.size(), GANG.size() if lamps[i].kind == "gate" else 1]
			boxes.append_array(_lamp(lamps[i]))
	var breakers: Array = _layout.get("under", {}).get("breakers", []) if part.has_area() else []
	for i in breakers.size():
		if part.has_point(breakers[i]) and not _lamps.has("b%d" % i):
			var q := Rect2(breakers[i].x + 0.5, breakers[i].y % _rows + Grid.HALF + 0.1, 0, 0)
			var base := _level(breakers[i].y) * STORY
			_lamps["b%d" % i] = [mm, boxes.size(), 1]
			boxes.append_array([_box(q.grow_individual(0.08, -0.08, 0.08, 0.14), base + 1.6, base + 1.7, RaidFx.GLOW.room) + [Color(LOOK.lamp, 1, 0)], _box(q.grow_individual(0.4, 0.1, 0.4, 0.1), base + 0.7, base + 1.8, DOOR)])
	var out := _batch(mm, mesh, boxes)
	add_child(out)
	for key in shapes:
		if shapes[key].is_empty():
			continue
		var shape: String = key.get_slice(" ", 0)
		if not _meshes.has(shape):
			_meshes[shape] = Shapes.bake(shape)
		var node := _batch(sets.get_or_add(key, MultiMesh.new()), _meshes[shape], shapes[key])
		out.add_child(node)
		if shape in ["frame", "curtain"]:
			node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		if shape != "frame":
			_inner.get_or_add(out, []).append(node)
	return out


func _batch(mm: MultiMesh, mesh: Mesh, boxes: Array) -> MultiMeshInstance3D:
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_colors = true
	mm.use_custom_data = true
	mm.mesh = mesh
	mm.instance_count = boxes.size()
	for i in boxes.size():
		mm.set_instance_transform(i, boxes[i][0])
		mm.set_instance_color(i, boxes[i][1])
		mm.set_instance_custom_data(i, boxes[i][2] if boxes[i].size() > 2 else Color(0, 0, 0))
	var mi := MultiMeshInstance3D.new()
	mi.multimesh = mm
	mi.material_override = mat
	return mi
