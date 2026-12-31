## 거점: 디오라마형 탑뷰 로비. 걸어 다니다 시설 앞에서 상호작용하면 그 시설의 은신처 화면을 연다.
## 배치는 data/base.json, 해석은 core/base_layout.gd. 은신처 화면을 직접 모르고 신호로만 알린다.
extends Node3D

signal station_opened(page: String)  # data_validator.BASE_PAGES 중 하나 (title = 시작 화면으로, range = 사격장)

const BaseLayout = preload("res://core/base_layout.gd")
const Grid = preload("res://core/grid.gd")
const BlockCharacter = preload("res://scenes/actors/block_character.gd")
const TouchControls = preload("res://scenes/ui/touch_controls.gd")
const Style = preload("res://scenes/ui/ui_style.gd")
const DataRegistry = preload("res://systems/data_registry.gd")

const WALL_HEIGHT := 1.1   # 잘라낸 벽: 낮게 깎아 안이 들여다보이게
const SLAB_DEPTH := 0.8    # 바닥판 두께 (허공 위에 떠 있는 디오라마)
const CAMERA_YAW := 45.0   # 대각선에서 내려다보는 시점
const CAMERA_OFFSET := Vector3(0, 17, 12)
const CAMERA_FOV := 40.0
const HEEL := [1.0, 1.5]   # 함께 갈 동료가 거점에서 [멈춰 서는 거리, 나와 같은 빠르기로 따라오는 거리]. 그 사이에서는 가까울수록 느리다
const STEP_TURN := 2.5     # 1m를 옮길 때 걸음 위상이 도는 각도(라디안)
const TURN := 10.0         # 동료가 몸을 돌리는 빠르기

var db: Dictionary
var layout: Dictionary
var active := true:  # 은신처 화면이 떠 있으면 false: 조작과 거점 HUD를 멈춘다
	set(v):
		active = v
		if _hud:
			_hud.visible = v
			_stick.release()
var pos := Vector2.ZERO
var facing := Vector2(0, 1)

var _player: Node3D
var _labels := {}  # page -> [Label3D, 이름]
var _mate: Node3D          # 동료. 함께 가기로 했으면 따라다니고, 아니면 숙소 앞에 서 있다
var _steps := {}            # 캐릭터 -> 걸음 위상
var _heeling := false
var _trail := PackedVector2Array()  # 내가 지나온 자리: 동료가 그대로 밟는다
var _cam: Camera3D
var _hud: CanvasLayer
var _stick: TouchControls.Stick
var _pad: TouchControls.Pad
var _finger := {}  # 터치 index -> "stick" | "pad"
var _near := -1
var _opts := {}


## settings: 전역 설정 사전 (여기서는 fx_low와 조작키 설정)
func build(p_db: Dictionary, skin: Texture2D, settings := {}) -> void:
	db = p_db
	_opts = settings
	layout = BaseLayout.parse(db.base)
	pos = layout.spawn
	_build_world(skin)
	_build_hud()


func _process(dt: float) -> void:
	if not active:
		return
	var keys := Input.get_vector("ui_left", "ui_right", "ui_up", "ui_down")
	for k in [[KEY_A, Vector2.LEFT], [KEY_D, Vector2.RIGHT], [KEY_W, Vector2.UP], [KEY_S, Vector2.DOWN]]:
		if Input.is_physical_key_pressed(k[0]):
			keys += k[1]
	var stick := _stick.value() if _stick.active else keys.limit_length(1.0)
	var moving := stick.length() > float(db.rules.controls.move_dead)
	if moving:
		# 화면 방향 그대로 걷게 카메라 기준으로 돌린다
		var b := _cam.global_basis
		var right := Vector2(b.x.x, b.x.z).normalized()
		var down := -Vector2(-b.z.x, -b.z.z).normalized()
		var dir := right * stick.x + down * stick.y
		facing = dir.normalized()
		pos = Grid.move_box(layout.walls, layout.size, pos, dir * float(db.base.move_speed) * dt, float(db.rules.player.radius))
	_stride(_player, pos, dt)
	_player.rotation.y = atan2(facing.x, facing.y)
	_heel(dt)
	_cam.position = _cam.position.lerp(Vector3(pos.x, 0, pos.y) + _cam_offset(), minf(1.0, dt * 6.0))

	_near = BaseLayout.nearest_station(layout, pos, float(db.base.interact_range))
	_pad.enabled = _near >= 0
	_pad.text = layout.stations[_near].name if _near >= 0 else "상호작용"
	_pad.queue_redraw()
	if _pad.take_edge() and _near >= 0:
		station_opened.emit(layout.stations[_near].page)


## at으로 옮기고 옮긴 만큼 다리를 움직인다: 천천히 걸으면 천천히, 작게
func _stride(who: Node3D, at: Vector2, dt: float) -> void:
	var gone := at.distance_to(Vector2(who.position.x, who.position.z))
	who.position = Vector3(at.x, 0, at.y)
	_steps[who] = _steps.get(who, 0.0) + gone * STEP_TURN
	who.pose(_steps[who], 0.7 * minf(1.0, gone / maxf(dt, 0.001) / 1.5), 0.0)


## 동료가 HEEL만큼 뒤에서 따라온다. 벽이 막으면 내가 지나온 자리를 밟는다
func _heel(dt: float) -> void:
	var at := Vector2(_mate.position.x, _mate.position.z)
	if not _heeling or Grid.fits(layout.walls, layout.size, at, pos, float(db.rules.player.radius)):
		_trail = [pos]
	elif _trail[-1].distance_to(pos) > 0.2:
		_trail.append(pos)
	var pull := (at.distance_to(pos) - HEEL[0]) / (HEEL[1] - HEEL[0]) if _heeling else 0.0
	if pull > 0.0:
		while _trail.size() > 1 and at.distance_to(_trail[0]) < 0.2:
			_trail.remove_at(0)
		var to := _trail[0] - at
		_mate.rotation.y = lerp_angle(_mate.rotation.y, atan2(to.x, to.y), minf(1.0, dt * TURN))
		at = at.move_toward(_trail[0], float(db.base.move_speed) * dt * pull)
	_stride(_mate, at, dt)


## 동료가 함께 가기로 했으면 지금부터 따라다니고, 그만두면 숙소 앞으로 돌아간다
func set_heeling(on: bool) -> void:
	if on == _heeling:
		return
	_heeling = on
	var home: Vector2 = layout.stations.filter(func(s): return s.page == "ally").map(func(s): return Vector2(s.cell) + Vector2(1.5, 0.5))[0]
	var at := pos if on else home
	_trail = [at]
	_mate.position = Vector3(at.x, 0, at.y)


func _unhandled_input(event: InputEvent) -> void:
	if not active:
		return
	if event is InputEventKey and event.pressed and not event.echo and event.physical_keycode == KEY_E:
		_pad.set_held(true)
		_pad.set_held(false)
	elif event is InputEventScreenTouch:
		if event.pressed:
			if _pad.hit(event.position):
				_finger[event.index] = "pad"
				_pad.set_held(true)
			elif _on_right(event.position) == _on_right(_stick.home):
				_finger[event.index] = "stick"
				_stick.press(event.position)
		else:
			match _finger.get(event.index):
				"stick":
					_stick.release()
				"pad":
					_pad.set_held(false)
			_finger.erase(event.index)
	elif event is InputEventScreenDrag and _finger.get(event.index) == "stick":
		_stick.drag(event.position)


func _on_right(p: Vector2) -> bool:
	return p.x > get_viewport().get_visible_rect().size.x * 0.5


func _cam_offset() -> Vector3:
	return Basis(Vector3.UP, deg_to_rad(CAMERA_YAW)) * CAMERA_OFFSET


# ---------- 디오라마 만들기 ----------

func _build_world(skin: Texture2D) -> void:
	var env := WorldEnvironment.new()
	env.environment = Environment.new()
	env.environment.background_mode = Environment.BG_COLOR
	env.environment.background_color = Color(0.03, 0.03, 0.035)  # 디오라마 바깥 허공
	env.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.environment.ambient_light_color = Color(0.35, 0.35, 0.38)
	add_child(env)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-55, 20, 0)
	sun.light_energy = 0.6
	sun.shadow_enabled = not _opts.get("fx_low", false)
	sun.shadow_bias = 0.08  # 얇은 바닥 타일의 줄무늬 그림자 방지
	sun.shadow_normal_bias = 2.0
	add_child(sun)

	var size: Vector2i = layout.size
	var slab := []
	var tiles := [[], []]  # 체크 무늬 두 톤
	for y in size.y:
		for x in size.x:
			var i := y * size.x + x
			var at := Vector3(x + 0.5, 0, y + 0.5)
			var ch: String = db.base.layout[y][x]
			if ch == " ":
				continue
			slab.append(at + Vector3(0, -SLAB_DEPTH / 2.0 - 0.03, 0))  # 타일보다 살짝 아래 (겹침 깜빡임 방지)
			if layout.tiles[i] == 1:
				tiles[(x + y) % 2].append(at + Vector3(0, -0.02, 0))
	_multi(_box(Vector3(1, SLAB_DEPTH, 1)), _mat(Color(0.16, 0.16, 0.17)), slab, false)
	_multi(_box(Vector3(0.96, 0.04, 0.96)), _mat(Color(0.34, 0.34, 0.35)), tiles[0], false)
	_multi(_box(Vector3(0.96, 0.04, 0.96)), _mat(Color(0.30, 0.30, 0.31)), tiles[1], false)
	for q in Grid.runs(layout.walls, size, Rect2i(Vector2i.ZERO, size), Grid.WALL):
		var c: Vector2 = q.get_center()
		_add(_box(Vector3(q.size.x, WALL_HEIGHT, q.size.y)), _mat(Color(0.24, 0.24, 0.26)), Vector3(c.x, WALL_HEIGHT / 2.0, c.y))
		# 잘린 면: 벽 꼭대기를 밝게 칠해 단면처럼 보이게
		_add(_box(Vector3(q.size.x, 0.02, q.size.y)), _mat(Color(0.82, 0.82, 0.84), true), Vector3(c.x, WALL_HEIGHT + 0.01, c.y))

	for s in layout.stations:
		_station(s)

	_player = BlockCharacter.new()
	add_child(_player)
	_player.build(db.rig, skin)
	_mate = BlockCharacter.new()  # shortcut: 대원이 한 명이라 하나만 세운다, 둘째 대원이 생기면 대원마다
	add_child(_mate)
	_mate.build(db.rig, load(DataRegistry.SKIN_PATH % db.allies.values()[0].skin))
	_heeling = true
	set_heeling(false)
	var lamp := OmniLight3D.new()  # 캐릭터 주변을 비추는 작은 빛
	lamp.position = Vector3(0, 2.2, 0)
	lamp.omni_range = 4.0
	lamp.light_energy = 0.6
	_player.add_child(lamp)

	_cam = Camera3D.new()
	_cam.fov = CAMERA_FOV
	add_child(_cam)
	_cam.position = Vector3(pos.x, 0, pos.y) + _cam_offset()
	_cam.look_at_from_position(_cam.position, Vector3(pos.x, 0, pos.y))


## 시설: 모양은 page별 블록 소품, 위에 스포트 조명과 이름표
func _station(s: Dictionary) -> void:
	var at := Vector3(s.cell.x + 0.5, 0, s.cell.y + 0.5)
	match s.page:
		"gear":  # 보관함: 키 큰 사물함
			_add(_box(Vector3(0.9, 1.7, 0.6)), _mat(Color(0.45, 0.45, 0.47)), at + Vector3(0, 0.85, 0))
			_add(_box(Vector3(0.02, 1.5, 0.02)), _mat(Color(0.2, 0.2, 0.2)), at + Vector3(0, 0.85, 0.31))
		"trader":  # 상인: 계산대
			_add(_box(Vector3(0.95, 0.9, 0.95)), _mat(Color(0.5, 0.5, 0.5)), at + Vector3(0, 0.45, 0))
			_add(_box(Vector3(0.5, 0.1, 0.35)), _mat(Color(0.75, 0.75, 0.75)), at + Vector3(0, 0.95, 0))
		"workbench":  # 작업대: 다리 둘, 두꺼운 상판, 바이스와 공구 상자
			for x in [-0.4, 0.4]:
				_add(_box(Vector3(0.12, 0.75, 0.6)), _mat(Color(0.3, 0.3, 0.32)), at + Vector3(x, 0.38, 0))
			_add(_box(Vector3(1.0, 0.14, 0.75)), _mat(Color(0.52, 0.52, 0.53)), at + Vector3(0, 0.82, 0))
			_add(_box(Vector3(0.22, 0.22, 0.3)), _mat(Color(0.25, 0.25, 0.27)), at + Vector3(-0.28, 1.0, 0.1))
			_add(_box(Vector3(0.36, 0.2, 0.24)), _mat(Color(0.7, 0.7, 0.72)), at + Vector3(0.24, 0.99, -0.08))
		"quests":  # 의뢰 게시판: 세운 판과 종이
			_add(_box(Vector3(1.0, 1.2, 0.08)), _mat(Color(0.4, 0.4, 0.42)), at + Vector3(0, 1.1, 0))
			_add(_box(Vector3(0.3, 0.4, 0.02)), _mat(Color(0.9, 0.9, 0.9), true), at + Vector3(-0.2, 1.15, 0.05))
			_add(_box(Vector3(0.3, 0.35, 0.02)), _mat(Color(0.8, 0.8, 0.8), true), at + Vector3(0.22, 1.05, 0.05))
			_add(_box(Vector3(0.06, 0.6, 0.06)), _mat(Color(0.3, 0.3, 0.3)), at + Vector3(0, 0.3, 0))
		"ally":  # 대원 숙소: 이층 침대
			for x in [-0.46, 0.46]:
				for z in [-0.4, 0.4]:
					_add(_box(Vector3(0.08, 1.5, 0.08)), _mat(Color(0.3, 0.3, 0.32)), at + Vector3(x, 0.75, z))
			for y in [0.35, 1.15]:
				_add(_box(Vector3(1.0, 0.12, 0.88)), _mat(Color(0.55, 0.55, 0.57)), at + Vector3(0, y, 0))
				_add(_box(Vector3(0.24, 0.1, 0.6)), _mat(Color(0.8, 0.8, 0.82)), at + Vector3(-0.32, y + 0.1, 0))
		"range":  # 사격장 입구: 표적판
			_add(_box(Vector3(0.6, 0.6, 0.06)), _mat(Color(0.85, 0.85, 0.85)), at + Vector3(0, 1.2, 0))
			_add(_box(Vector3(0.3, 0.3, 0.07)), _mat(Color(0.25, 0.25, 0.25)), at + Vector3(0, 1.2, 0))
			_add(_box(Vector3(0.06, 0.9, 0.06)), _mat(Color(0.3, 0.3, 0.3)), at + Vector3(0, 0.45, 0))
		"title":  # 메인 메뉴: 벽에 낸 문 (밝은 문틈)
			_add(_box(Vector3(1.0, 1.9, 1.0)), _mat(Color(0.2, 0.2, 0.22)), at + Vector3(0, 0.95, 0))
			_add(_box(Vector3(1.02, 1.6, 0.7)), _mat(Color(0.85, 0.85, 0.9), true), at + Vector3(0, 0.8, 0))
		_:  # 출격 터미널·시설 단말: 기울어진 화면
			_add(_box(Vector3(0.7, 1.0, 0.5)), _mat(Color(0.35, 0.35, 0.37)), at + Vector3(0, 0.5, 0))
			var screen := _add(_box(Vector3(0.6, 0.4, 0.05)), _mat(Color(0.9, 0.9, 0.95), true), at + Vector3(0, 1.15, 0.1))
			screen.rotation.x = -0.5
	var spot := SpotLight3D.new()
	spot.position = at + Vector3(0, 3.2, 0)
	spot.rotation.x = -PI / 2.0
	spot.spot_range = 4.5
	spot.spot_angle = 35.0
	spot.light_energy = 2.0
	add_child(spot)
	var name := Label3D.new()
	name.text = s.name
	name.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	name.no_depth_test = true
	name.pixel_size = 0.008
	name.font_size = 48
	name.outline_size = 10
	name.modulate = Color(1, 1, 1, 0.9)
	name.position = at + Vector3(0, 2.2, 0)
	add_child(name)
	_labels[s.page] = [name, s.name]


## 시설 이름표 옆 배지 (예: 받을 보상 수). text가 비면 이름만
func set_badge(page: String, text: String) -> void:
	if _labels.has(page):
		_labels[page][0].text = _labels[page][1] + ("  · " + text if text != "" else "")


func _box(size: Vector3) -> BoxMesh:
	var b := BoxMesh.new()
	b.size = size
	return b


func _multi(mesh: Mesh, mat: Material, at: Array, shadow := true) -> void:
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.mesh = mesh
	mm.instance_count = at.size()
	for i in at.size():
		mm.set_instance_transform(i, Transform3D(Basis(), at[i]))
	var mi := MultiMeshInstance3D.new()
	mi.multimesh = mm
	mi.material_override = mat
	if not shadow:  # 납작한 바닥은 그림자를 드리우지 않는다 (줄무늬 방지)
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mi)


func _add(mesh: Mesh, mat: Material, at: Vector3) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.material_override = mat
	mi.position = at
	add_child(mi)
	return mi


func _mat(color: Color, unshaded := false) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = color
	if unshaded:
		m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	return m


# ---------- 거점 HUD: 이동 스틱 + 상호작용 버튼 ----------

func _build_hud() -> void:
	_hud = CanvasLayer.new()
	add_child(_hud)
	var root := Control.new()
	root.theme = Style.make_theme()
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_hud.add_child(root)
	root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var view := get_viewport().get_visible_rect().size
	var m := Style.safe_margins(root)
	var title := Style.label("거점", 26)
	title.position = Vector2(m.left, m.top)
	root.add_child(title)
	_stick = TouchControls.Stick.new()
	_stick.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(_stick)
	_stick.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_stick.home = TouchControls.layout(view, m, _opts).move.at
	_stick.zone = float(db.rules.controls.walk_zone)
	_pad = TouchControls.Pad.new("상호작용", 62 * float(_opts.get("button_scale", 1.0)))
	root.add_child(_pad)
	_pad.position = Vector2(m.left + 128 if _on_right(_stick.home) else view.x - m.right - 128, view.y - m.bottom - 128) - _pad.size / 2.0
