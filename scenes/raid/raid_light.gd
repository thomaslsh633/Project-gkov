## 어두운 곳(밤, 지하)의 등불: 등마다 벽에 막힌 모양을 구해 종류마다의 색으로 그림 한 장(rays)에 겹쳐 그린다. 벽·바닥의 셰이더(cutaway)가 이것을 읽는다.
## 그림은 시야 그림(mask)과 같은 자리를 덮고, 한 층만, 바뀔 때만 다시 그린다(내 층과 땅에 하나씩). 그 밖의 층은 밝기(sim.glow)만 쓴다. 보이는 것만 다루고, 누가 보이는지는 core/lighting.gd가 정한다
extends Node3D

const Grid = preload("res://core/grid.gd")
const Lighting = preload("res://core/lighting.gd")
const RaidFx = preload("res://scenes/raid/raid_fx.gd")
const RaidBlocks = preload("res://scenes/raid/raid_blocks.gd")

const PX := 8.0              # 1m를 그리는 픽셀 수
const SPREAD := 0.28         # 등의 길이의 절반(m): 이만큼 벌린 세 점에서 비춰 그림자의 가장자리가 부드럽다
const FORCE := {"gate": 1.1, "fence": 1.5, "bunker": 0.7}  # 등의 세기. 없으면 1
const LOCK_R := 2.6          # 잠긴 문의 붉은 등이 닿는 거리 (m)
const ARM := 0.9             # 기둥에서 등까지 (RaidBlocks의 모양과 같다)
const TURNS := 32            # 모퉁이가 없는 쪽으로도 둘레를 나누는 수
const BUDGET := 4000         # 한 프레임에 모양을 구하는 데 쓰는 시간 (마이크로초)
const MARGIN := 10.0         # 그림 밖의 등도 이 거리까지는 그림 안을 비춘다

var sim
var pen := Node2D.new()      # rays 그림을 그리는 것. 뷰포트는 raid.gd가 만든다
var mat: ShaderMaterial      # 벽과 바닥의 재질
var slot := ""               # 셰이더의 rays와 here의 뒤에 붙는 이름
var around: Array = []       # 지금 그린 등 [색, 자리(지도), r, 기둥인지(잠긴 문은 null), 번호]
var _shapes := {}            # 등의 번호(잠긴 문은 "d번호") -> [turn, 모양들 [점, 비율, 순서]]
var _halo := MultiMeshInstance3D.new()
var row := -99              # 그린 층 (격자의 몇째 층)
var _corner := Vector2.INF   # 그림의 왼쪽 위가 놓인 자리
var _dirty := true
var _left := false           # 아직 모양을 구하지 못한 등이 있다


func setup(p_sim, p_mat: ShaderMaterial, p_slot: String) -> void:
	sim = p_sim
	mat = p_mat
	slot = p_slot
	pen.material = _shader("res://scenes/raid/lamp_rays.gdshader")
	pen.draw.connect(_draw_rays)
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


## 격자의 f째 층에서 등이 깨지거나 켜지고 꺼졌다, 또는 문이 여닫혔다
func change(f: int) -> void:
	_dirty = _dirty or f == row


## 격자의 f째 층(-1이면 끈다)을 corner에서부터 그린다. 바뀐 것이 없으면 아무 일도 하지 않는다
func update(f: int, corner: Vector2, window: Vector2) -> void:
	if sim.glow.is_empty() or not (_dirty or _left or f != row or corner != _corner):
		return
	_dirty = false
	row = f
	_corner = corner
	mat.set_shader_parameter("here" + slot, row if row >= 0 else -99)
	_halo.visible = row >= 0
	if row < 0:
		around.clear()
		_left = false
		return
	_gather(Rect2(corner, window).grow(MARGIN))
	pen.position = -corner * PX
	pen.scale = Vector2.ONE * PX
	pen.queue_redraw()
	pen.get_parent().render_target_update_mode = SubViewport.UPDATE_ONCE


## 그릴 등을 모은다. 새로 구할 모양이 많으면 가까운 것부터 구하고 나머지는 다음 프레임으로 미룬다
func _gather(window: Rect2) -> void:
	var from := Time.get_ticks_usec()
	var top := Vector2(0, row * sim.rows)
	var want := []  # [번호, turn, 색, r, 빛이 나는 점들, 자리, 기둥인지]
	for i in sim.lamps.size():
		var l: Dictionary = sim.lamps[i]
		if l.row == row and window.has_point(l.pos - top) and Lighting.on(sim, l):
			var pole: bool = l.dir == Vector2i.ZERO
			var at: Vector2 = l.pos + (l.face * ARM if pole else Vector2(l.dir) * -0.15)
			var along: Vector2 = l.face.orthogonal() if pole else Vector2(l.dir).orthogonal()
			want.append([i, l.turn, RaidFx.GLOW[l.kind] * FORCE.get(l.kind, 1.0), l.r + 1.0, [-1, 0, 1].map(func(k): return at + along * SPREAD * k), at, pole])
	for i in sim.doors.size():
		var d: Dictionary = sim.doors[i]
		if d.key != "" and not d.open and d.cell.y / sim.rows == row and window.has_point(Vector2(d.cell) - top):
			var at: Vector2 = sim.center(d.cell) + Vector2(d.dir) * 0.5
			for side in [0.25, -0.25]:
				want.append(["d%d%s" % [i, side], 0, RaidFx.LOCKED, LOCK_R, [at + Vector2(d.dir) * side], at, null])
	var mid := window.get_center() + top
	want.sort_custom(func(a, b): return a[5].distance_squared_to(mid) < b[5].distance_squared_to(mid))
	around.clear()
	_left = false
	for w in want:
		if _shapes.get(w[0], [-1])[0] != w[1]:
			if Time.get_ticks_usec() - from > BUDGET:
				_left = true
				continue
			_shapes[w[0]] = [w[1], w[4].map(func(p): return _shape(p, w[3]))]
		around.append([w[2], w[5], w[3], w[6], w[0]])


## at에서 벽에 가리지 않고 닿는 자리의 둘레 [점들, 등에서 잰 비율, 삼각형의 순서]
func _shape(at: Vector2, r: float) -> Array:
	var angles := []
	for i in TURNS:
		angles.append(-PI + TAU * i / TURNS)
	var line: PackedVector2Array = sim.corners[floori(at.y / sim.rows)]
	for p in line.slice(line.bsearch(Vector2(at.x - r, -INF)), line.bsearch(Vector2(at.x + r, INF))):
		if p.distance_squared_to(at) < r * r:
			var a: float = (p - at).angle()
			angles.append_array([wrapf(a - 0.002, -PI, PI), wrapf(a + 0.002, -PI, PI)])
	angles.sort()
	var pts := PackedVector2Array([at])
	var uv := PackedVector2Array([Vector2.ZERO])
	var order := PackedInt32Array()
	for a in angles:
		var d := Vector2.from_angle(a)
		var go: float = minf(Grid.ray(sim.layout.walls, sim.layout.size, at, d, r) + 0.2, r)  # 벽 속까지 조금 들어가 벽면도 밝다
		pts.append(at + d * go)
		uv.append(d * go / r)
	for i in range(1, pts.size()):
		order.append_array([0, i, i % (pts.size() - 1) + 1])
	return [pts, uv, order]


func _draw_rays() -> void:
	var top := Vector2(0, row * sim.rows)
	for a in around:
		var shapes: Array = _shapes[a[4]][1]
		for s in shapes:
			RenderingServer.canvas_item_add_triangle_array(pen.get_canvas_item(), s[2], Transform2D(0, -top) * s[0], PackedColorArray([Color(a[0] / float(shapes.size()), 1.0)]), s[1])
	var bulbs := around.filter(func(a): return a[3] != null)  # 잠긴 문의 붉은 등은 번지지 않는다
	_halo.multimesh.instance_count = bulbs.size()
	for i in bulbs.size():
		var at: Vector2 = bulbs[i][1] - top
		var base: float = RaidBlocks.POLE if bulbs[i][3] else RaidBlocks.LAMP_Y - 0.06 + sim.floor_of(bulbs[i][1]) * Grid.STORY
		_halo.multimesh.set_instance_transform(i, Transform3D(Basis.from_scale(Vector3.ONE * (2.6 if bulbs[i][3] else 1.7)), Vector3(at.x, base, at.y)))
		_halo.multimesh.set_instance_color(i, bulbs[i][0])


## 그 자리에 선 것에 닿는 빛의 색. 어두울수록 검정
func tint(pos: Vector2) -> Color:
	var k := Lighting.at(sim, pos)
	var best := 400.0  # 20m보다 먼 등의 색은 쓰지 않는다
	var c := Color.WHITE
	if k > 0.0:
		for a in around:
			var d: float = a[1].distance_squared_to(pos)
			if d < best and a[3] != null:
				best = d
				c = a[0]
	return Color(c.r * k, c.g * k, c.b * k)
