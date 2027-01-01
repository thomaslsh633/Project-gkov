## 어두운 곳(밤, 지하, 새벽과 저녁)의 등불 지도. 한 층 전체를 덮는 그림 한 장에 등마다의 색과 벽에 가린 그늘을 담고, 벽·바닥의 셰이더(cutaway)가 읽는다.
## 등은 움직이지 않으니 그림을 조각(TILE)으로 나눠 가까운 것부터 한 번씩만 그려 둔다. 걷는 동안에는 새로 가까워진 조각만, 등이 깨지거나 문이 여닫히면 그 둘레만 다시 그린다.
## 그늘은 GPU가 잰다 (lamp_map.gdshader). 보이는 것만 다루고, 누가 보이는지는 core/lighting.gd가 정한다
extends Node3D

const Grid = preload("res://core/grid.gd")
const Lighting = preload("res://core/lighting.gd")
const RaidFx = preload("res://scenes/raid/raid_fx.gd")
const RaidBlocks = preload("res://scenes/raid/raid_blocks.gd")

const PX := 8                # 1m를 그리는 화소 수. 오는 방향은 그 절반
const TILE := 16             # 조각의 한 변 (m)
const MOST := 40             # 한 조각에 닿는 등의 가장 많은 수 (lamp_map.gdshader의 MAX). 넘치면 먼 것부터 뺀다
const AHEAD := 34.0          # 보는 자리에서 이 거리(m) 안의 조각을 그려 둔다. 화면 구석까지의 거리보다 길다
const QUICK := 4             # 층을 옮긴 직후 한 프레임에 그리는 조각 수. 그 뒤로는 하나씩
const SPREAD := 0.4          # 등의 크기의 절반(m): 그늘의 가장자리가 부드러운 정도
const FORCE := {"gate": 1.1, "fence": 1.5, "bunker": 0.7}  # 등의 세기. 없으면 1
const GLINTS := 12           # 바닥에 비치는 등의 가장 많은 수 (cutaway.gdshader의 bulbs)
const REACH := 16.0          # 보는 자리에서 이 거리(m) 안의 벽등이 바닥에 비친다
const LOCK_R := 2.6          # 잠긴 문의 붉은 등이 닿는 거리 (m)

var sim
var mats: Array = []         # 지도를 읽는 재질: 벽과 바닥, 안개 판
var slot := ""               # 셰이더의 rays와 here의 뒤에 붙는 이름
var row := -99               # 그린 층 (격자의 몇째 층)
var _view := SubViewport.new()
var _pens: Array = []        # 조각을 그리는 판 [색, 방향]
var _near := {}              # 조각 -> 닿는 등 [색, 자리(지도), r, 번호(잠긴 문은 -1 - 문의 번호), 보는 쪽, 그쪽만 비추는지]
var _done := {}              # 그려 둔 조각
var _fresh := 0              # 빠르게 그릴 남은 조각 수
var _halo := MultiMeshInstance3D.new()
var _bulbs: Array = []       # 켜진 벽등 [자리(월드), 보는 쪽 × 등 길이의 절반]


## walls: 벽 칸 그림 (plan). 두 지도가 함께 쓴다
func setup(p_sim, p_mats: Array, p_slot: String, walls: Texture2D) -> void:
	sim = p_sim
	mats = p_mats
	slot = p_slot
	_view.size = Vector2i(sim.layout.size.x, sim.rows * 3 / 2) * PX  # 위에 색, 아래에 오는 방향
	_view.disable_3d = true
	_view.transparent_bg = true  # 네 채널을 모두 쓴다
	_view.render_target_clear_mode = SubViewport.CLEAR_MODE_NEVER
	_view.render_target_update_mode = SubViewport.UPDATE_DISABLED
	add_child(_view)
	for i in QUICK:
		var pair := []
		for ways in [false, true]:
			var pen := ColorRect.new()
			pen.material = _shader("res://scenes/raid/lamp_map.gdshader")
			pen.material.set_shader_parameter("walls", walls)
			pen.material.set_shader_parameter("ways", ways)
			_view.add_child(pen)
			pair.append(pen)
		_pens.append(pair)
	for m in mats:
		m.set_shader_parameter("rays" + slot, _view.get_texture())
	var quad := QuadMesh.new()
	quad.material = _shader("res://scenes/raid/halo.gdshader")
	_halo.multimesh = MultiMesh.new()
	_halo.multimesh.transform_format = MultiMesh.TRANSFORM_3D
	_halo.multimesh.use_colors = true
	_halo.multimesh.mesh = quad
	_halo.custom_aabb = AABB(Vector3(-500, -50, -500), Vector3(1500, 100, 1500))
	add_child(_halo)


static func _shader(path: String) -> ShaderMaterial:
	var out := ShaderMaterial.new()
	out.shader = load(path)
	return out


## 벽 칸 그림: 칸마다 Grid의 한 바이트. 선반의 칸은 벽 칸에 없는 창턱으로 표시한다: 제 윗면에는 빛이 닿는다
static func plan(sim) -> Image:
	var size: Vector2i = sim.layout.size
	var walls: PackedByteArray = sim.layout.walls.duplicate()
	for g in RaidBlocks.racks(sim.layout):
		var r: Rect2i = g.rect
		for i in r.get_area():
			var k: int = (r.position.y + i / r.size.x) * size.x + r.position.x + i % r.size.x
			for side in [2, 5]:
				if walls[k] >> side & 7 == Grid.OPEN:
					walls[k] |= Grid.SILL << side
	return Image.create_from_data(size.x, size.y, false, Image.FORMAT_R8, walls)


## lights(지도 두 장)로 층 rows(격자의 몇째 층들, 둘까지)를 보인다. 이미 그려 둔 층은 그대로 쓴다. at: 화면이 보는 자리(평면)
static func follow(lights: Array, rows: Array, at: Vector2) -> void:
	for r in rows:
		if not lights.any(func(l): return l.row == r):
			lights.filter(func(l): return not l.row in rows)[0]._turn(r)
	for l in lights:
		l._halo.visible = l.row in rows
		if l._halo.visible:
			l._paint(at)
	_reflect(lights, at)


## 바닥에 비칠 등: at에서 가까운 것부터. 자리가 바뀌는 등은 세기가 0이라 툭 나타나지 않는다
static func _reflect(lights: Array, at: Vector2) -> void:
	var near := []
	for l in lights:
		if l._halo.visible:
			for b in l._bulbs:
				var d := at.distance_to(Vector2(b[0].x, b[0].z))
				if d < REACH:
					near.append([d, b])
	near.sort_custom(func(a, b): return a[0] < b[0])
	var end: float = near[GLINTS][0] if near.size() > GLINTS else REACH
	var spots := PackedVector4Array()
	var faces := PackedVector2Array()
	for n in near.slice(0, GLINTS):
		var p: Vector3 = n[1][0]
		spots.append(Vector4(p.x, p.y, p.z, minf(1.0, (end - n[0]) / 2.0)))
		faces.append(n[1][1])
	var mat: ShaderMaterial = lights[0].mats[0]  # 벽과 바닥
	mat.set_shader_parameter("bulb_count", spots.size())
	spots.resize(GLINTS)
	faces.resize(GLINTS)
	mat.set_shader_parameter("bulbs", spots)
	mat.set_shader_parameter("bulb_faces", faces)


## 등이 깨지거나 켜지고 꺼졌다, 또는 문이 여닫혔다. area: 달라진 자리(평면)
func change(f: int, area: Rect2) -> void:
	if f == row:
		for t in _done.keys():
			if area.intersects(Rect2(t * TILE, Vector2.ONE * TILE)):
				_done.erase(t)
		_shine()


func _turn(r: int) -> void:
	row = r
	_done.clear()
	_near.clear()
	var top := Vector2(0, row * sim.rows)
	for i in sim.lamps.size():
		var l: Dictionary = sim.lamps[i]
		if l.row == row:
			_spread([RaidFx.GLOW[l.kind] * FORCE.get(l.kind, 1.0), l.head, l.r + 1.0, i, l.face if l.dir == Vector2i.ZERO else -Vector2(l.dir), l.kind == "fence"], top)
	for i in sim.doors.size():
		var d: Dictionary = sim.doors[i]
		if d.key != "" and d.cell.y / sim.rows == row:
			for side in [1.0, -1.0]:
				_spread([RaidFx.LOCKED, sim.center(d.cell) + Vector2(d.dir) * (0.5 + side * 0.25), LOCK_R, -1 - i, Vector2(d.dir) * side, false], top)
	for m in mats:
		m.set_shader_parameter("here" + slot, row)
	_view.render_target_clear_mode = SubViewport.CLEAR_MODE_ONCE
	_fresh = QUICK * 4
	_shine()


func _spread(a: Array, top: Vector2) -> void:
	var r := Rect2(a[1] - top, Vector2.ZERO).grow(a[2])
	for y in range(maxi(0, floori(r.position.y / TILE)), ceili(r.end.y / TILE)):
		for x in range(maxi(0, floori(r.position.x / TILE)), ceili(r.end.x / TILE)):
			_near.get_or_add(Vector2i(x, y), []).append(a)


## 앱을 내렸다 올리면 그려 둔 그림이 사라지는 기기가 있다
func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_RESUMED:
		_done.clear()


func _on(a: Array) -> bool:
	return Lighting.on(sim, sim.lamps[a[3]]) if a[3] >= 0 else not sim.doors[-1 - a[3]].open


## at 둘레의 아직 그리지 않은 조각을 가까운 것부터 몇 개 그린다
func _paint(at: Vector2) -> void:
	var want := []
	var from := Vector2i(((at - Vector2.ONE * AHEAD) / TILE).floor()).max(Vector2i.ZERO)
	var to := Vector2i(((at + Vector2.ONE * AHEAD) / TILE).ceil()).min(Vector2i(ceili(float(sim.layout.size.x) / TILE), ceili(float(sim.rows) / TILE)))
	for y in range(from.y, to.y):
		for x in range(from.x, to.x):
			if not _done.has(Vector2i(x, y)):
				want.append(Vector2i(x, y))
	if want.is_empty():
		return
	want.sort_custom(func(a, b): return (Vector2(a) + Vector2(0.5, 0.5)).distance_squared_to(at / TILE) < (Vector2(b) + Vector2(0.5, 0.5)).distance_squared_to(at / TILE))
	var n := mini(want.size(), QUICK if _fresh > 0 else 1)
	_fresh -= n
	var top := Vector2(0, row * sim.rows)
	for i in QUICK:
		for pen in _pens[i]:
			pen.visible = i < n
		if i < n:
			_done[want[i]] = true
			_fill(_pens[i], want[i], top)
	_view.render_target_update_mode = SubViewport.UPDATE_ONCE


func _fill(pair: Array, tile: Vector2i, top: Vector2) -> void:
	var near: Array = _near.get(tile, []).filter(_on)
	if near.size() > MOST:
		var mid := top + (Vector2(tile) + Vector2(0.5, 0.5)) * TILE
		near.sort_custom(func(a, b): return a[1].distance_squared_to(mid) < b[1].distance_squared_to(mid))
		near.resize(MOST)
	var spots := PackedVector4Array()
	var tones := PackedVector4Array()
	var faces := PackedVector4Array()
	for a in near:
		spots.append(Vector4(a[1].x, a[1].y - top.y, a[2], SPREAD if a[3] >= 0 else 0.1))
		tones.append(Vector4(a[0].r, a[0].g, a[0].b, float(a[5])))
		faces.append(Vector4(a[4].x, a[4].y, 0, 0))
	for list in [spots, tones, faces]:
		list.resize(MOST)
	var span := (Vector2(sim.layout.size.x, sim.rows) - Vector2(tile) * TILE).min(Vector2.ONE * TILE)
	pair[0].position = Vector2(tile) * TILE * PX
	pair[0].size = span * PX
	pair[1].position = Vector2(tile) * TILE * PX / 2.0 + Vector2(0, sim.rows * PX)
	pair[1].size = span * PX / 2.0
	for pen in pair:
		var set_to: Callable = pen.material.set_shader_parameter
		set_to.call("top", int(top.y))
		set_to.call("from", Vector2(tile) * TILE)
		set_to.call("span", span)
		set_to.call("count", near.size())
		set_to.call("spots", spots)
		set_to.call("tones", tones)
		set_to.call("faces", faces)


## 켜진 등마다의 번짐
func _shine() -> void:
	var bulbs := []  # [자리, 높이, 크기, 색]
	_bulbs.clear()
	for l in sim.lamps:
		if l.row != row or not Lighting.on(sim, l):
			continue
		var c: Color = RaidFx.GLOW[l.kind] * FORCE.get(l.kind, 1.0)
		if l.kind == "gate":
			bulbs.append_array(RaidBlocks.GANG.map(func(g): return [l.head + l.face * g[0] + l.face.orthogonal() * g[1], RaidBlocks.POLE + g[2], 2.0, c]))
		elif l.dir == Vector2i.ZERO:
			bulbs.append([l.head, RaidBlocks.POLE, 2.6, c])
		else:
			bulbs.append([l.head, RaidBlocks.LAMP_Y - 0.06 + sim.floor_of(l.pos) * Grid.STORY, 1.7, c])
			_bulbs.append([Vector3(l.head.x, bulbs[-1][1], l.head.y - row * sim.rows), -Vector2(l.dir) * RaidBlocks.BULBS[l.kind].x / 2.0])
	_halo.multimesh.instance_count = bulbs.size()
	for i in bulbs.size():
		var b: Array = bulbs[i]
		_halo.multimesh.set_instance_transform(i, Transform3D(Basis.from_scale(Vector3.ONE * b[2]), Vector3(b[0].x, b[1], b[0].y - row * sim.rows)))
		_halo.multimesh.set_instance_color(i, b[3])


## 그 자리에 선 것에 닿는 빛의 색. 어두울수록 검정
func tint(pos: Vector2) -> Color:
	var k := Lighting.at(sim, pos)
	var best := INF
	var c := Color.WHITE
	if k > 0.0:
		for a in _near.get(Vector2i(((pos - Vector2(0, row * sim.rows)) / TILE).floor()), []):
			var d: float = a[1].distance_squared_to(pos)
			if d < best and a[3] >= 0 and _on(a):
				best = d
				c = a[0]
	return Color(c.r * k, c.g * k, c.b * k)
