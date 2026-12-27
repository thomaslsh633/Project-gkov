## 레이드 화면: RaidSim을 고정 주기로 돌리고 상태를 3D로 그린다.
## 게임 상태(Game)를 모른다. 끝나면 finished(outcome, loadout)만 보내고 정산은 받는 쪽이 한다.
## 테마 미정: 지형은 회색 블록, 마커는 흰색 반투명.
extends Node3D

signal finished(outcome: String, loadout: Dictionary)

const RaidSim = preload("res://core/raid_sim.gd")
const BlockCharacter = preload("res://scenes/actors/block_character.gd")
const RaidHud = preload("res://scenes/raid/raid_hud.gd")
const DataRegistry = preload("res://systems/data_registry.gd")
const RaidFx = preload("res://scenes/raid/raid_fx.gd")

const WALL_HEIGHT := 2.0
const CAMERA_OFFSET := Vector3(0, 19, 9.5)  # 가파른 탑뷰: 화면 위아래로도 넓게, 캐릭터는 잘 보이게
const CAMERA_FOV := 48.0
const FOG_MASK_PX := Vector2i(256, 256)  # 시야 mask 해상도 (지도 전체)
const AIM_HEIGHT := 1.2  # 총구·궤적 높이
const LOOK_AHEAD := 3.0  # 겨누는 동안 카메라가 조준 방향으로 미는 거리(m)
const HEAD_HEIGHT := 1.9  # 머리 꼭대기. 체력 막대는 화면에서 여기보다 조금 위에 그린다
const SHAKE_SEC := 0.12   # 피격 화면 흔들림
const SHAKE_M := 0.12
const BUZZ_GAP := 0.1     # 연사 중 진동 간격

var sim: RaidSim
var hud: RaidHud
var _player: Node3D
var _enemies: Array = []
var _crates: Array = []  # sim.crates와 같은 순서. 시체는 null (쓰러진 캐릭터가 대신 보인다)
var _cam: Camera3D
var _phase := {}         # 캐릭터 노드 -> 걸음 위상
var _input := {}
var _fog_fan: FogFan     # 시야 mask 뷰포트 안의 보이는 영역
var _pile_mesh := BoxMesh.new()  # 버린 물건 더미
var _fx: RaidFx                  # 예광·화염·파편·바닥 자국
var _opts := {}                  # 설정: vibration, screen_shake, damage_numbers, fx_low
var _shake_t := 0.0
var _buzz_t := 0.0


## 보이는 영역을 플레이어 중심 삼각형 부채로 그린다. 경계가 벽에 붙어 점이 겹쳐도 다각형 분할이 실패하지 않는다.
class FogFan extends Node2D:
	var center := Vector2.ZERO
	var pts := PackedVector2Array()
	const WHITE := [Color.WHITE, Color.WHITE, Color.WHITE]

	func _draw() -> void:
		var cols := PackedColorArray(WHITE)
		for i in pts.size():
			draw_primitive(PackedVector2Array([center, pts[i], pts[(i + 1) % pts.size()]]), cols, PackedVector2Array())
var _state := {}         # 마지막 sim.hud()


## settings: 전역 설정 사전 (difficulty, vibration, screen_shake, damage_numbers, fx_low). 빠진 키는 기본값
## layout을 주면 지도를 만들지 않고 그 배치를 쓴다 (사격장: 배치에 "map" 정의가 딸려 오고 결과는 정산하지 않는다)
func start(db: Dictionary, map_id: String, loadout: Dictionary, player_skin: Texture2D, seed: int, settings := {}, layout := {}) -> void:
	_opts = settings
	sim = RaidSim.new(db, map_id, loadout, seed, layout, settings.get("difficulty", "normal"))
	hud = RaidHud.new()
	hud.db = db
	hud.practice = layout.has("map")
	hud.vibration = settings.get("vibration", true)
	hud.damage_numbers = settings.get("damage_numbers", true)
	add_child(hud)
	hud.bag_requested.connect(_show_window)
	hud.transfer_requested.connect(func(from: String, index: int): sim.transfer(from, index); _after_transfer())
	hud.take_all_requested.connect(func():
		while sim.opened >= 0 and not sim.crates[sim.opened].items.is_empty() and sim.transfer("loot", 0).ok:
			pass
		_after_transfer())
	hud.window_closed.connect(sim.close)
	hud.move_requested.connect(func(from: String, index: int, to: String, to_index: int):
		sim.move(from, index, to, to_index)
		_after_transfer())
	hud.drop_requested.connect(func(from: String, index: int):
		sim.drop(from, index)
		_after_transfer())
	hud.abandon_requested.connect(func(): sim.abandon(); finished.emit(sim.outcome, sim.loadout))
	_build_world(db, player_skin)


func _physics_process(dt: float) -> void:
	if sim == null or sim.outcome != "" or hud.paused:
		return
	_input = {} if hud.window_open else hud.read_input()  # 창이 열려 있으면 서 있는다 (적은 계속 움직인다)
	sim.tick(dt, _input)
	_state = sim.hud()
	hud.show_state(_state, sim.events)
	_fx.consume(sim.events, sim)
	_buzz_t -= dt
	for e in sim.events:
		match e.type:
			"opened":
				_show_window()
			"enemy_hit":
				hud.fx.hit(_screen(e.at), e.damage, sim.enemies[e.index].hp <= 0.0)
			"player_hit":
				hud.fx.hurt(-e.dir)
				if _opts.get("screen_shake", true):
					_shake_t = SHAKE_SEC
				_buzz(40)
			"shot":
				if e.by == -1 and _buzz_t <= 0.0:
					_buzz(15)
					_buzz_t = BUZZ_GAP
	if sim.outcome != "":
		finished.emit(sim.outcome, sim.loadout)


func _process(dt: float) -> void:
	if sim == null:
		return
	_place(_player, sim.player, dt, sim.player.aiming or sim.player.trigger)
	for i in _enemies.size():
		var e: Dictionary = sim.enemies[i]
		if e.hp > 0.0:
			_place(_enemies[i], e, dt, e.state == "attack")
		elif _enemies[i].rotation.x == 0.0:
			_enemies[i].rotation.x = -PI / 2.0  # 쓰러짐
			_enemies[i].position.y = 0.2
	while _crates.size() < sim.crates.size():  # 새로 생긴 시체(쓰러진 캐릭터가 대신 보임)나 버린 물건 더미
		var c: Dictionary = sim.crates[_crates.size()]
		_crates.append(null if c.body else _add_mesh(_pile_mesh, _mat(Color(0.7, 0.7, 0.7)), Vector3(c.pos.x, 0.1, c.pos.y)))
	for i in _crates.size():
		if _crates[i] != null:
			_crates[i].visible = sim.crates[i].items == null or not sim.crates[i].items.is_empty()
	for i in _enemies.size():
		_enemies[i].visible = sim.enemies[i].seen or sim.enemies[i].hp <= 0.0  # 시야 밖의 적은 그리지 않는다 (시체는 남김)
	_update_fog()
	var aim := sim.aim()
	var target := _player.position + CAMERA_OFFSET
	if aim.get("aiming", false):
		target += Vector3(sim.player.facing.x, 0, sim.player.facing.y) * (LOOK_AHEAD + aim.get("look", 0.0))
	_cam.position = target if _cam.position == Vector3.ZERO else _cam.position.lerp(target, minf(1.0, dt * 6.0))
	if _shake_t > 0.0:
		_shake_t -= dt
		_cam.position += Vector3(randf_range(-1, 1), 0, randf_range(-1, 1)) * SHAKE_M * _shake_t / SHAKE_SEC
	if aim.is_empty() or not (aim.aiming or sim.player.trigger):
		hud.show_aim({})
	else:
		hud.show_aim({
			"origin": _screen(sim.player.pos), "left": _screen(aim.left), "right": _screen(aim.right),
			"end": _screen(aim.pos), "on_enemy": aim.enemy >= 0, "laser": aim.get("laser", false),
		})
	var i: int = _state.get("interact_index", -1)
	if i >= 0 and i < sim.crates.size():
		var c: Dictionary = sim.crates[i]
		var center: Vector3 = _enemies[c.enemy].to_global(Vector3(0, 0.9, 0)) if c.body else _crates[i].global_position  # 시체는 누운 몸의 가운데
		hud.show_ring(_cam.unproject_position(center), _state.search_ratio)
	else:
		hud.show_ring(null, -1.0)
	# 체력 막대: 플레이어는 늘, 적은 맞은 뒤부터. 보이는 적은 상태(의심·발견·재장전)를 머리 위에 표시
	var bars := [{"pos": _cam.unproject_position(_player.position + Vector3(0, HEAD_HEIGHT, 0)), "ratio": sim.player.hp / float(sim.rules.player.hp)}]
	for k in _enemies.size():
		var e: Dictionary = sim.enemies[k]
		if not e.seen:
			continue
		var mark: String = "reload" if e.reload_left > 0.0 else {"search": "?", "attack": "!"}.get(e.state, "")
		if e.hp < e.hp_max or mark != "":
			bars.append({"pos": _cam.unproject_position(_enemies[k].position + Vector3(0, HEAD_HEIGHT, 0)),
				"ratio": e.hp / e.hp_max if e.hp < e.hp_max else -1.0, "mark": mark})
	hud.show_health_bars(bars)
	_fx.draw_bullets(sim.bullets, sim.can_see)
	# 화면 밖에서 나를 노리는 적: 가장자리 화살표
	var view := get_viewport().get_visible_rect()
	var away := PackedVector2Array()
	for k in _enemies.size():
		var e: Dictionary = sim.enemies[k]
		if e.hp > 0.0 and e.state == "attack":
			var p := _screen(e.pos)
			if not view.has_point(p):
				away.append(p)
	hud.fx.set_attackers(away)


## 보이는 영역을 mask 뷰포트에 흰 다각형으로 그린다. 바닥의 안개 판이 이것을 흐리게 읽는다.
func _update_fog() -> void:
	var scale := Vector2(FOG_MASK_PX) / Vector2(sim.layout.size)
	var pts := sim.vision_polygon()
	for i in pts.size():
		pts[i] *= scale
	_fog_fan.center = sim.player.pos * scale
	_fog_fan.pts = pts
	_fog_fan.queue_redraw()


func _screen(p: Vector2) -> Vector2:
	return _cam.unproject_position(Vector3(p.x, AIM_HEIGHT, p.y))


func _show_window() -> void:
	hud.show_window(sim.loadout, sim.crates[sim.opened].items if sim.opened >= 0 else null)


func _after_transfer() -> void:
	hud.show_state(sim.hud(), sim.events)  # 획득 알림·배낭 칸 수
	sim.events.clear()
	_show_window()


func _place(node: Node3D, actor: Dictionary, dt: float, aim: bool) -> void:
	node.position = Vector3(actor.pos.x, 0, actor.pos.y)
	node.rotation.y = atan2(actor.facing.x, actor.facing.y)  # 모델 앞면 = +Z
	_phase[node] = _phase.get(node, 0.0) + (dt * 10.0 if actor.moving else 0.0)
	node.pose(_phase[node], 0.7 if actor.moving else 0.0, 1.0 if aim else 0.0)
	node.rotation.x = 0.6 if actor.get("roll_left", 0.0) > 0.0 else 0.0  # 구르기: 앞으로 숙인 자세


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
	_cam.fov = CAMERA_FOV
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

	var mask := SubViewport.new()
	mask.size = FOG_MASK_PX
	mask.disable_3d = true
	mask.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	add_child(mask)
	var black := ColorRect.new()
	black.color = Color.BLACK
	black.size = Vector2(FOG_MASK_PX)
	mask.add_child(black)
	_fog_fan = FogFan.new()
	mask.add_child(_fog_fan)
	var fog_mat := ShaderMaterial.new()
	fog_mat.shader = preload("res://scenes/raid/vision_fog.gdshader")
	fog_mat.set_shader_parameter("mask", mask.get_texture())
	fog_mat.set_shader_parameter("map_size", Vector2(L.size))
	var fog_mesh := PlaneMesh.new()
	fog_mesh.size = Vector2(L.size)
	_add_mesh(fog_mesh, fog_mat, Vector3(L.size.x / 2.0, 0.03, L.size.y / 2.0))

	_pile_mesh.size = Vector3(0.5, 0.2, 0.5)
	_fx = RaidFx.new()
	add_child(_fx)
	_fx.setup(_opts.get("fx_low", false))
	_fx.prewarm(sim.player.pos)
	var crate := BoxMesh.new()
	crate.size = Vector3(0.7, 0.7, 0.7)
	for c in sim.crates:
		_crates.append(_add_mesh(crate, _mat(Color(0.8, 0.8, 0.8)), Vector3(c.pos.x, 0.35, c.pos.y)))

	_player = _character(db.rig, player_skin)
	var skins := {}
	for e in sim.enemies:
		var skin: String = db.enemies[e.id].skin
		if not skins.has(skin):
			skins[skin] = load(DataRegistry.SKIN_PATH % skin)
		_enemies.append(_character(db.rig, skins[skin]))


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


## 진동 (설정에서 끌 수 있다)
func _buzz(ms: int) -> void:
	if _opts.get("vibration", true):
		Input.vibrate_handheld(ms)
