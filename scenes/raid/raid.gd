## 레이드 화면: RaidSim을 고정 주기로 돌리고 상태를 3D로 그린다.
## 게임 상태(Game)를 모른다. 끝나면 finished(outcome, loadout)만 보내고 정산은 받는 쪽이 한다.
## 테마 미정: 지형은 회색 블록, 마커는 흰색 반투명.
extends Node3D

signal finished(outcome: String, loadout: Dictionary)

const RaidSim = preload("res://core/raid_sim.gd")
const BlockCharacter = preload("res://scenes/actors/block_character.gd")
const RaidHud = preload("res://scenes/raid/raid_hud.gd")

const WALL_HEIGHT := 2.0
const CAMERA_OFFSET := Vector3(0, 15, 10)
const TRACER_SEC := 0.05
const AIM_HEIGHT := 1.2  # 총구·궤적 높이

var sim: RaidSim
var hud: RaidHud
var _player: Node3D
var _enemies: Array = []
var _crates: Array = []  # sim.crates와 같은 순서. 시체는 null (쓰러진 캐릭터가 대신 보인다)
var _cam: Camera3D
var _phase := {}         # 캐릭터 노드 -> 걸음 위상
var _input := {}
var _state := {}         # 마지막 sim.hud()
var _outlined: Node3D
var _outline_mats: Array = []


func start(db: Dictionary, map_id: String, loadout: Dictionary, player_skin: Texture2D, seed: int) -> void:
	sim = RaidSim.new(db, map_id, loadout, seed)
	hud = RaidHud.new()
	hud.db = db
	add_child(hud)
	hud.bag_requested.connect(_show_window)
	hud.transfer_requested.connect(func(from: String, index: int): sim.transfer(from, index); _after_transfer())
	hud.take_all_requested.connect(func():
		while sim.opened >= 0 and not sim.crates[sim.opened].items.is_empty() and sim.transfer("loot", 0).ok:
			pass
		_after_transfer())
	hud.window_closed.connect(sim.close)
	hud.abandon_requested.connect(func(): sim.abandon(); finished.emit(sim.outcome, sim.loadout))
	_build_world(db, player_skin)


func _physics_process(dt: float) -> void:
	if sim == null or sim.outcome != "" or hud.paused:
		return
	_input = {} if hud.window_open else hud.read_input()  # 창이 열려 있으면 서 있는다 (적은 계속 움직인다)
	sim.tick(dt, _input)
	_state = sim.hud()
	hud.show_state(_state, sim.events)
	for e in sim.events:
		if e.type == "shot":
			_tracer(e.from, e.to)
		elif e.type == "opened":
			_show_window()
	if sim.outcome != "":
		finished.emit(sim.outcome, sim.loadout)


func _process(dt: float) -> void:
	if sim == null:
		return
	_place(_player, sim.player, dt, _input.get("fire", false))
	for i in _enemies.size():
		var e: Dictionary = sim.enemies[i]
		if e.hp > 0.0:
			_place(_enemies[i], e, dt, e.state == "attack")
		elif _enemies[i].rotation.x == 0.0:
			_enemies[i].rotation.x = -PI / 2.0  # 쓰러짐
			_enemies[i].position.y = 0.2
	while _crates.size() < sim.crates.size():  # 새로 생긴 시체
		_crates.append(null)
	for i in _crates.size():
		if _crates[i] != null and sim.crates[i].items != null and sim.crates[i].items.is_empty():
			_crates[i].visible = false
	var target := _player.position + CAMERA_OFFSET
	_cam.position = target if _cam.position == Vector3.ZERO else _cam.position.lerp(target, minf(1.0, dt * 8.0))
	var aim := sim.aim()
	hud.show_crosshair(_cam.unproject_position(Vector3(aim.pos.x, AIM_HEIGHT, aim.pos.y)) if not aim.is_empty() else null,
			aim.get("enemy", -2) >= 0)
	_outline(_interactable_node())
	for m in _outline_mats:
		m.stencil_outline_thickness = 0.04 + 0.02 * sin(Time.get_ticks_msec() / 150.0)  # 숨쉬듯 굵기가 변해 눈에 띄게


func _show_window() -> void:
	hud.show_window(sim.loadout, sim.crates[sim.opened].items if sim.opened >= 0 else null)


func _after_transfer() -> void:
	hud.show_state(sim.hud(), sim.events)  # 획득 알림·배낭 칸 수
	sim.events.clear()
	_show_window()


## 상호작용할 수 있는 가장 가까운 상자 또는 시체의 노드
func _interactable_node() -> Node3D:
	var i: int = _state.get("interact_index", -1)
	if i < 0 or i >= sim.crates.size():
		return null
	return _enemies[sim.crates[i].enemy] if sim.crates[i].body else _crates[i]


## 윤곽선: 노드의 재질에 스텐실 윤곽을 켠다 (평평한 상자 면에서도 끊기지 않는다)
func _outline(node: Node3D) -> void:
	if node == _outlined:
		return
	_outline_mats.clear()
	for n in [_outlined, node]:
		if n == null:
			continue
		var on: bool = n == node
		for mi in ([n] if n is MeshInstance3D else []) + n.find_children("*", "MeshInstance3D", true, false):
			var m: BaseMaterial3D = mi.material_override
			m.stencil_mode = BaseMaterial3D.STENCIL_MODE_OUTLINE if on else BaseMaterial3D.STENCIL_MODE_DISABLED
			m.stencil_color = Color.WHITE
			if on and not m in _outline_mats:
				_outline_mats.append(m)
	_outlined = node


func _place(node: Node3D, actor: Dictionary, dt: float, aim: bool) -> void:
	node.position = Vector3(actor.pos.x, 0, actor.pos.y)
	node.rotation.y = atan2(actor.facing.x, actor.facing.y)  # 모델 앞면 = +Z
	_phase[node] = _phase.get(node, 0.0) + (dt * 10.0 if actor.moving else 0.0)
	node.pose(_phase[node], 0.7 if actor.moving else 0.0, 1.0 if aim else 0.0)


# ---------- 월드 만들기 ----------

func _build_world(db: Dictionary, player_skin: Texture2D) -> void:
	var L: Dictionary = sim.layout
	var env := WorldEnvironment.new()
	env.environment = Environment.new()
	env.environment.background_mode = Environment.BG_COLOR
	env.environment.background_color = Color(0.05, 0.05, 0.05)
	env.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.environment.ambient_light_color = Color(0.5, 0.5, 0.5)
	add_child(env)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-60, 30, 0)
	add_child(sun)
	_cam = Camera3D.new()
	_cam.fov = 45
	_cam.rotation.x = -atan2(CAMERA_OFFSET.y, CAMERA_OFFSET.z)
	add_child(_cam)

	var floor_mesh := PlaneMesh.new()
	floor_mesh.size = Vector2(L.size)
	_add_mesh(floor_mesh, _mat(Color(0.32, 0.32, 0.32)), Vector3(L.size.x / 2.0, 0, L.size.y / 2.0))

	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	var box := BoxMesh.new()
	box.size = Vector3(1, WALL_HEIGHT, 1)
	mm.mesh = box
	var cells := []
	for y in L.size.y:
		for x in L.size.x:
			if L.walls[y * L.size.x + x] == 1:
				cells.append(Vector3(x + 0.5, WALL_HEIGHT / 2.0, y + 0.5))
	mm.instance_count = cells.size()
	for i in cells.size():
		mm.set_instance_transform(i, Transform3D(Basis(), cells[i]))
	var walls := MultiMeshInstance3D.new()
	walls.multimesh = mm
	walls.material_override = _mat(Color(0.6, 0.6, 0.6))
	add_child(walls)

	var zone := CylinderMesh.new()
	zone.top_radius = float(db.rules.extract_radius)
	zone.bottom_radius = zone.top_radius
	zone.height = 0.02
	for c in L.extracts:
		_add_mesh(zone, _mat(Color(1, 1, 1, 0.25), true), Vector3(c.x + 0.5, 0.02, c.y + 0.5))

	var crate := BoxMesh.new()
	crate.size = Vector3(0.7, 0.7, 0.7)
	for c in sim.crates:
		_crates.append(_add_mesh(crate, _mat(Color(0.8, 0.8, 0.8)), Vector3(c.pos.x, 0.35, c.pos.y)))

	_player = _character(db.rig, player_skin)
	var skins := {}
	for e in sim.enemies:
		var path: String = db.enemies[e.id].skin
		if not skins.has(path):
			skins[path] = load(path)
		_enemies.append(_character(db.rig, skins[path]))


func _character(rig: Dictionary, skin: Texture2D) -> Node3D:
	var c := BlockCharacter.new()
	add_child(c)
	c.build(rig, skin)
	return c


func _add_mesh(mesh: Mesh, mat: Material, pos: Vector3) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.material_override = mat
	mi.position = pos
	add_child(mi)
	return mi


func _mat(color: Color, translucent := false) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = color
	if translucent:
		m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	return m


func _tracer(from: Vector2, to: Vector2) -> void:
	var a := Vector3(from.x, 1.2, from.y)
	var b := Vector3(to.x, 1.2, to.y)
	if a.distance_to(b) < 0.01:
		return
	var line := BoxMesh.new()
	line.size = Vector3(0.03, 0.03, a.distance_to(b))
	var mi := _add_mesh(line, _mat(Color(1, 1, 1, 0.8), true), (a + b) / 2.0)
	mi.basis = Basis.looking_at(b - a)
	get_tree().create_timer(TRACER_SEC).timeout.connect(mi.queue_free)
