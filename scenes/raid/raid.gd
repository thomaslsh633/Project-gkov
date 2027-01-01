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
const RaidBlocks = preload("res://scenes/raid/raid_blocks.gd")
const RaidLight = preload("res://scenes/raid/raid_light.gd")
const RaidSky = preload("res://scenes/raid/raid_sky.gd")
const SiteView = preload("res://scenes/raid/site_view.gd")
const Grid = preload("res://core/grid.gd")
const MapGen = preload("res://core/map_gen.gd")
const Heights = preload("res://core/heights.gd")
const FxOverlay = preload("res://scenes/raid/fx_overlay.gd")
const Throwables = preload("res://core/throwables.gd")
const RaidRules = preload("res://core/raid_rules.gd")
const Lift = preload("res://core/lift.gd")
const Bag = preload("res://core/bag.gd")
const Gunplay = preload("res://core/gunplay.gd")
const RaidPlayer = preload("res://core/raid_player.gd")
const Lighting = preload("res://core/lighting.gd")
const Senses = preload("res://core/senses.gd")
const Drone = preload("res://core/drone.gd")
const Ally = preload("res://core/ally.gd")
const Props = preload("res://core/props.gd")
const AllyBag = preload("res://core/ally_bag.gd")
const DroneView = preload("res://scenes/raid/drone_view.gd")
const Style = preload("res://scenes/ui/ui_style.gd")

const CAMERA_OFFSET := Vector3(0, 19, 9.5)  # 가파른 탑뷰: 화면 위아래로도 넓게, 캐릭터는 잘 보이게
const CAMERA_YAW := deg_to_rad(25.0)  # 비스듬히 내려다본다: 북쪽 벽과 서쪽 벽의 면이 함께 보인다. 화면 방향 = 지도 방향을 이만큼 돌린 것
const CAMERA_FOV := 48.0
const FAR := 60.0         # 화면이 보는 자리에서 이보다 먼 것은 화면에 들어올 수 없다 (m)
const MASK_PX := 10.0     # 시야 mask의 1m당 화소
const MASK_M := 96.0      # mask가 덮는 한 변(m). 이보다 큰 지도에서는 눈을 따라 옮겨 다닌다
const MASK_SLACK := 8.0   # 눈이 mask의 가운데에서 이만큼(m) 벗어나면 옮긴다. 1m 단위로 옮겨 그림이 떨리지 않는다
const MASK_BLUR := 0.25   # 시야 경계를 흐리는 간격(m). 경계의 폭은 이것의 네 배쯤
const FOG_DARK := 0.5      # 시야 밖을 어둡게 하는 정도 (밝기 50%)
const BRIGHTER := Color(1.7, 1.6, 1.3)  # 어두운 곳에서 캐릭터를 둘레보다 밝게 그리는 배율: 묻히지 않게
const SHOW_NEAR := 8.0    # 이 거리(m) 안의 상자·시체는 벽에 가리지 않게 깎아 보여 준다
const PAINT_EVERY := 8    # 상자의 밝기는 이만큼의 프레임마다 다시 본다
const HOLE_BODY := 1.7    # 벽을 깎는 구멍 반지름(m)
const HOLE_CRATE := 1.2
const AIM_HEIGHT := 1.2  # 총구·궤적 높이
const LOOK_IDLE := 2.0   # 카메라가 바라보는 쪽으로 늘 앞서 나가는 거리(m)
const LOOK_AIM := 4.5    # 겨누거나 쏘는 동안. 배율 조준경은 여기에 더한다 (mod.look_ahead)
const LOOK_THROW := 0.6  # 던지려고 겨누는 동안: 터질 자리까지 거리의 이만큼
const LOOK_RATE := 4.0   # 바라보는 쪽을 바꿀 때 따라 도는 빠르기
const GLIDE_SEC := 0.5    # 드론을 띄우거나 회수할 때 카메라가 드론과 나 사이를 옮겨 가는 시간
const STORY_SEC := 0.7    # 스토리 연출: 카메라가 얼굴 앞까지 다가가고 돌아오는 시간
const STORY_FOV := 34.0
const STORY_AT := Vector3(0, 1.5, 2.1)  # 말하는 사람의 앞(+Z)에서 본 카메라 자리
const STORY_TURN := deg_to_rad(38.0)    # 비스듬히: 마주 선 내 등에 가리지 않게
const STEP_TURN := 2.5    # 1m를 옮길 때 걸음 위상이 도는 각도(라디안). 실제로 옮긴 거리에 맞춰 발이 미끄러지지 않는다
const HEAD_HEIGHT := 1.9  # 머리 꼭대기. 체력 막대는 화면에서 여기보다 조금 위에 그린다
const VOID := Color.BLACK  # 지하 시설 바깥의 빈 곳
const SHAKE_SEC := 0.12   # 피격 화면 흔들림
const SHAKE_M := 0.12
const BAR_LINGER := 0.8   # 쓰러진 적의 체력 막대가 마저 깎이는 동안 남아 있는 시간
const SPOT_SEC := 3.0     # 동료가 알린 적의 자리 표시가 남아 있는 시간
const BUZZ_GAP := 0.1     # 연사 중 진동 간격

var sim: RaidSim
var hud: RaidHud
var _player: Node3D
var _enemies: Array = []
var _crates: Array = []  # sim.crates와 같은 순서. 시체는 null (쓰러진 캐릭터가 대신 보인다)
var _cam: Camera3D
var _fallen := {}        # 방금 쓰러진 적의 번호 -> 체력 막대가 남아 있을 시간
var _lead := Vector2.ZERO  # 카메라가 캐릭터보다 앞서 나간 거리 (지도 방향)
var _phase := {}         # 캐릭터 노드 -> 걸음 위상
var _input := {}
var _lift := {}          # 층 선택 창을 연 엘리베이터 (sim.lifts의 항목)
var _ride := -1          # 나를 태우고 움직이는 엘리베이터의 번호
var _fog_fan: FogFan     # 시야 mask 뷰포트 안의 보이는 영역
var _mask_at := Vector2.ZERO  # mask의 왼쪽 위가 놓인 지도 자리
var _sky := RaidSky.new()  # 해와 그늘, 안개
var _glow := Texture2DArray.new()  # 등불의 밝기: 격자의 층마다 한 장 (sim.glow)
var _soft: ShaderMaterial  # 시야 mask를 거르는 재질
var _surface := Node3D.new()  # 땅 위에만 있는 것 (풀, 탈출 지점, 바닥 글씨). 지하에서는 안 보인다
var _ground_fog: MeshInstance3D
var _blocks: RaidBlocks  # 벽·엄폐물·건물
var _lights: Array = []  # 등불 지도(RaidLight) 둘: 내가 있는 층과, 위층에서 내려다보이는 땅이나 땅에서 겨눈 위층
var _plan := ImageTexture.new()  # 벽 칸 그림 (RaidLight.plan)
var _replan := false     # 문이 여닫혀 낡았다
var _pile_mesh := BoxMesh.new()  # 버린 물건 더미
var _fx: RaidFx                  # 예광·화염·파편·바닥 자국
var _opts := {}                  # 전역 설정 (start 참고)
var _throw_mark: MeshInstance3D  # 던질 자리와 범위
var _ticked := -1                # 마지막 tick이 돈 물리 프레임
var _part := 1.0                 # 이 화면이 앞 tick(0)과 마지막 tick(1)의 어디쯤인지
var _lamp: SpotLight3D           # 손전등
var _drone := DroneView.new()
var _flying := false             # 화면이 드론을 따라가는지 (Drone.piloting)
var _glide := 0.0                # 옮겨 가는 카메라: 1 막 떠남 ~ 0 도착
var _glide_from := Vector3.ZERO
var _focus := Vector3.ZERO       # 카메라가 따라가는 것의 자리: 내 발 또는 드론
var _story := 0                  # 화면이 보는 층. 드론이면 그 고도의 층
var _shake_t := 0.0
var _buzz_t := 0.0
var _state := {}         # 마지막 sim.hud()
var _npcs: Array = []    # sim.npcs와 같은 순서
var _mate: Node3D        # 함께 온 동료 (없으면 null)
var _spotted := {}       # 동료가 알린 적의 번호 -> [본 자리, 표시가 남아 있을 시간]
var _mate_seen := []     # 창에 그린 동료의 [닿는 거리인지, 짐의 rev]: 달라지면 다시 그린다
var _shot := {}          # 스토리 연출 {from: 카메라의 처음 자리, look: 그때 보던 곳, eye·face: 다가갈 자리와 볼 곳, k: 0~1 다가간 정도}. 비어 있지 않으면 레이드는 멈춰 있다


## 보이는 영역을 플레이어 중심 삼각형 부채로 그린다. 경계가 벽에 붙어 점이 겹쳐도 다각형 분할이 실패하지 않는다.
## 방금 전까지의 부채들을 옅게 겹쳐 더한 평균이라, 시야가 바뀐 곳은 BLEND_SEC에 걸쳐 부드럽게 밝아지고 어두워진다
class FogFan extends Node2D:
	const BLEND_SEC := 0.12
	var _fans := []  # [지난 시간, 점들(맨 앞이 가운데), 창턱 너머로 다시 보이는 띠의 점들(안쪽·바깥쪽 번갈아), 담 뒤의 그림자들]
	var _shade := Node2D.new()  # 그림자는 부채 위에서 뺀다
	var _order := PackedInt32Array()
	var _strip := PackedInt32Array()

	func _init() -> void:
		material = CanvasItemMaterial.new()
		material.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
		_shade.material = CanvasItemMaterial.new()
		_shade.material.blend_mode = CanvasItemMaterial.BLEND_MODE_SUB
		_shade.draw.connect(_draw_shade)
		add_child(_shade)

	## dark: 창턱에 가린 띠 (Senses.below_sill), shade: 담 뒤의 그림자 (Senses.shadows)
	func push(dt: float, center: Vector2, pts: PackedVector2Array, dark := [], shade := []) -> void:
		for f in _fans:
			f[0] += dt
		_fans = _fans.filter(func(f): return f[0] < BLEND_SEC)
		var fan := PackedVector2Array([center])
		fan.append_array(pts if dark.is_empty() else dark[0])
		fan.append(fan[1])
		var beyond := PackedVector2Array()
		if not dark.is_empty():
			for i in pts.size() + 1:
				beyond.append_array([dark[1][i % pts.size()], pts[i % pts.size()]])
			for i in range(_strip.size() / 6, pts.size()):
				_strip.append_array([2 * i, 2 * i + 1, 2 * i + 3, 2 * i, 2 * i + 3, 2 * i + 2])
		_fans.append([0.0, fan, beyond, shade])
		for i in range(_order.size() / 3 + 1, fan.size() - 1):
			_order.append_array([0, i, i + 1])
		queue_redraw()
		_shade.queue_redraw()

	func _draw() -> void:
		var one := PackedColorArray([Color(Color.WHITE / _fans.size(), 1.0)])
		for f in _fans:
			RenderingServer.canvas_item_add_triangle_array(get_canvas_item(), _order.slice(0, (f[1].size() - 2) * 3), f[1], one)
			if not f[2].is_empty():
				RenderingServer.canvas_item_add_triangle_array(get_canvas_item(), _strip.slice(0, (f[2].size() / 2 - 1) * 6), f[2], one)

	func _draw_shade() -> void:
		var one := PackedColorArray([Color(Color.WHITE / _fans.size(), 1.0)])
		for f in _fans:
			for p in f[3]:
				var order := Geometry2D.triangulate_polygon(p)
				if not order.is_empty():
					RenderingServer.canvas_item_add_triangle_array(_shade.get_canvas_item(), order, p, one)


## settings: 전역 설정 사전 (GameState.SETTINGS_DEFAULT). 빠진 키는 기본값
## layout을 주면 지도를 만들지 않고 그 배치를 쓴다 (거점: core/base_map.gd)
## condition: 시간·날씨 (data/conditions.json의 한 항목). 비우면 맑은 낮
func start(db: Dictionary, map_id: String, loadout: Dictionary, player_skin: Texture2D, seed: int, settings := {}, layout := {}, condition := {}) -> void:
	_opts = settings
	sim = RaidSim.new(db, map_id, loadout, seed, layout, RaidRules.difficulty(db, settings), condition)
	hud = RaidHud.new()
	hud.db = db
	hud.home = layout.get("inside", false)
	hud.mate = not sim.ally.is_empty()
	hud.condition = condition.get("name", "")
	hud.vibration = settings.get("vibration", true)
	hud.damage_numbers = settings.get("damage_numbers", true)
	hud.settings = settings
	add_child(hud)
	hud.bag_requested.connect(_open_bag)
	hud.mate_requested.connect(func():
		sim.trade = true
		_open_bag())
	hud.window.transfer_requested.connect(func(from: String, index: int): _after_transfer(Bag.transfer(sim, from, index)))
	hud.window.take_all_requested.connect(func():
		while sim.opened >= 0 and not sim.crates[sim.opened].items.is_empty() and Bag.transfer(sim, "loot", 0).ok:
			pass
		_after_transfer({"ok": true}))
	hud.window.closed.connect(sim.close)
	hud.window.move_requested.connect(func(from: String, index: int, to: String, to_index: int):
		_after_transfer(Bag.move(sim, from, index, to, to_index)))
	hud.window.drop_requested.connect(func(from: String, index: int):
		_after_transfer(Bag.drop(sim, from, index)))
	hud.window.gear_requested.connect(func(a: Dictionary):
		if a.method == "use":
			var used := RaidPlayer.use(sim, a.args[0])
			if used.ok:
				hud.window.close()  # 치료·장전이 되는 동안 움직일 수 있게
			else:
				_show_window(used.reason)
			return
		var r: Dictionary = Bag.gear(sim, a.method, a.args)
		if a.method == "set_quick":  # 지정은 물건을 옮기지 않으니 계속 고르고 있는다
			r.sel = hud.window.sel
		_after_transfer(r))
	hud.window.lift_requested.connect(func(floor: int): Lift.go(sim, _lift, floor))
	hud.window.lift_shut_requested.connect(func(): Lift.shut(sim, _lift))
	hud.menu.abandon_requested.connect(_leave)
	_build_world(db, player_skin)


## 일시정지 메뉴에서 나간다
func _leave() -> void:
	sim.abandon()
	finished.emit(sim.outcome, sim.loadout)


## 이번 tick의 조작
func _read() -> Dictionary:
	return hud.controls.read()


## 거점의 시설을 썼다 (scenes/base/base.gd)
func _use_station(_i: int) -> void:
	pass


func _physics_process(dt: float) -> void:
	if sim == null or sim.outcome != "" or hud.menu.is_open or not _shot.is_empty():
		return
	_input = {} if hud.window.is_open else _read()  # 창이 열려 있으면 서 있는다 (적은 계속 움직인다)
	for k in ["move", "aim"]:  # 스틱은 화면 방향이다
		if _input.has(k):
			_input[k] = _input[k].rotated(-CAMERA_YAW)
	sim.tick(dt, _input)
	_ticked = Engine.get_physics_frames()
	_state = sim.hud()
	hud.show_state(_state, sim.events)
	_fx.consume(sim.events, sim)
	_buzz_t -= dt
	for e in sim.events:
		match e.type:
			"opened":
				_open_bag()
			"lift":
				_lift = sim.lifts[e.index]
				hud.show_lift(_lift.floors, _lift.at)
			"talk":
				_talk(e.index)
			"station":
				_use_station(e.index)
			"enemy_hit":
				if e.by == -1:  # 동료가 맞힌 것은 번쩍이기만 한다
					hud.fx.hit(_screen(e.at, sim.enemies[e.index].perch), e.damage, sim.enemies[e.index].hp <= 0.0, e.head)
				_enemies[e.index].flash()
			"enemy_died":
				_fallen[e.index] = BAR_LINGER
			"player_hit":
				_shake()
				_buzz(40)
			"ally_hit":
				_mate.flash()
			"spotted":
				_spotted[e.index] = [e.at, SPOT_SEC]
				_buzz(20)
			"drone_hit":
				_buzz(30)
				if _flying:
					_shake()
			"explosion":
				if e.at.distance_to(sim.player.pos) < e.radius * 3.0:
					_shake()
					_buzz(60)
			"noise":
				_hear(e)
			"glass":
				_blocks.shatter(e.cell, e.dir)
			"pierce":
				if e.line != Vector2i.ZERO:
					_blocks.bore(e.at, e.alt, e.line)
			"light":
				_glow.update_layer(_glow_image(e.layer), e.layer)
				_replan = true
				_lights.map(func(l): l.change(e.layer, e.area))
			"lamp":
				_blocks.light(e.index, false)
			"power":
				_show_lamps()
			"chipped", "broken":
				_blocks.wear(e.index, Props.left(sim, sim.props[e.index]))
			"shot":
				if e.by == -1 and _buzz_t <= 0.0:
					_buzz(15)
					_buzz_t = BUZZ_GAP
	if hud.window.is_open and not sim.ally.is_empty() and not get_viewport().gui_is_dragging() and _mate_seen != [AllyBag.near(sim), sim.ally.rev]:
		_show_window()  # 창을 연 동안 동료가 다가오거나 탄을 썼다
	if sim.outcome != "":
		finished.emit(sim.outcome, sim.loadout)


func _process(dt: float) -> void:
	if sim == null:
		return
	if not _shot.is_empty():
		_film(dt)
		return
	_part = Engine.get_physics_interpolation_fraction() if Engine.get_physics_frames() == _ticked else 1.0  # 멈춘 동안은 마지막 자리
	_ride = Lift.riding(sim)
	_place(_player, sim.player, sim.player.aiming or sim.player.trigger)
	for i in _enemies.size():
		var e: Dictionary = sim.enemies[i]
		if e.hp > 0.0:
			if e.seen:  # 안 보이는 적은 그리지 않으니 자세도 잡지 않는다
				_place(_enemies[i], e, e.state == "attack")
		else:
			_enemies[i].rotation.x = -PI / 2.0  # 쓰러짐
			_enemies[i].position = _at(e.pos, e.perch * RaidBlocks.STORY + 0.2)
	if _mate:
		if sim.ally.hp > 0.0:
			_place(_mate, sim.ally, Ally.fighting(sim))
		else:
			_mate.rotation.x = -PI / 2.0
			_mate.position = _at(sim.ally.pos, 0.2)
	while _crates.size() < sim.crates.size():  # 새로 생긴 시체(쓰러진 캐릭터가 대신 보임)나 버린 물건 더미
		var c: Dictionary = sim.crates[_crates.size()]
		_crates.append(null if c.body else _add_mesh(_pile_mesh, _mat(Color(0.7, 0.7, 0.7)), _at(c.pos, 0.1)))
		if not c.body and c.items.any(func(s): return sim.db.items[s.id].has("drone")):
			_crates[-1].add_child(Style.world_sign("드론", Vector3(0, 0.8, 0)))  # 멀리 내려앉은 것을 찾을 수 있게
	if _flying != Drone.piloting(sim):
		_flying = not _flying
		_glide = 1.0
		_glide_from = _cam.position
		hud.controls.release_all()  # 드론을 몰던 스틱이 그대로 내 걸음이 되지 않게
	var eye := Senses.eye(sim)
	var body: Dictionary = sim.drone if _flying else sim.player
	var slip: Vector2 = _between(body) - body.pos  # 화면의 나(드론)는 마지막 tick의 자리보다 이만큼 뒤에 있다
	var here: Vector2 = sim.flat(eye.pos) + slip
	_story = Drone.band(sim) if _flying else sim.floor_of(sim.player.pos)
	if _sky.change(sim.cond, Lighting.dark(sim, _story < 0, "light"), _story < 0):
		_show_sky()
	var drone := Vector3.ZERO
	if not sim.drone.is_empty():
		var p := sim.flat(_between(sim.drone))
		drone = Vector3(p.x, lerpf(sim.drone.get("was_alt", sim.drone.alt), sim.drone.alt, _part), p.y)
	_focus = drone if _flying else _player.position
	# 내 층보다 위는 건물이 걷혀 있어도 그리지 않는다. 가려지면 안 되는 것(나, 드론, 보이는 적, 가까운 상자·시체)은 벽을 깎아 보여 준다
	var story := _story
	var show := {"me": _hole(sim.player.pos, HOLE_BODY)}
	_player.visible = not _flying or _on_view(sim.player.pos)  # 드론이 나보다 아래층 높이에 있으면 내 층은 걷혀 있다
	_drone.visible = not sim.drone.is_empty() and sim.drone.story <= story and story >= 0 and _ride < 0
	if _drone.visible:
		_drone.follow(sim.drone, drone, Drone.ground(sim), dt)
		if _flying:
			show.drone = Vector4(_focus.x, _focus.y, _focus.z, HOLE_BODY)
	if _mate:
		_mate.visible = _on_view(sim.ally.pos)
		if _mate.visible:
			show.ally = _hole(sim.ally.pos, HOLE_BODY)
	for i in _enemies.size():
		_enemies[i].visible = sim.enemies[i].seen or (sim.enemies[i].hp <= 0.0 and _on_view(sim.enemies[i].pos))  # 시야 밖의 적은 그리지 않는다 (시체는 남김)
		if sim.enemies[i].seen:
			show["enemy%d" % i] = _hole(sim.enemies[i].pos, HOLE_BODY)
	for i in _crates.size():
		var c: Dictionary = sim.crates[i]
		var full: bool = c.items == null or not c.items.is_empty()
		if _crates[i] != null:
			_crates[i].visible = full and _crates[i].position.distance_squared_to(_focus) < FAR * FAR and _on_view(c.pos)
			if _crates[i].visible:
				if (Engine.get_process_frames() + i) % PAINT_EVERY == 0:
					_crates[i].material_override.albedo_color = _paint(c.pos) * lerpf(0.5 if c.get("pile", false) else 0.6, 0.4, _sky.gloom)
			if c.get("pile", false):  # 엘리베이터 안에 버린 것은 함께 움직인다
				_crates[i].position = _at(c.pos, 0.1)
		if full and c.pos.distance_to(sim.player.pos) < SHOW_NEAR and not _blocks.roofed(c.pos):
			show["crate%d" % i] = _hole(c.pos, HOLE_CRATE)
	for i in _npcs.size():
		_place(_npcs[i], sim.npcs[i], false)
		_npcs[i].visible = _on_view(sim.npcs[i].pos)
		if sim.npcs[i].pos.distance_to(sim.player.pos) < SHOW_NEAR:
			show["npc%d" % i] = _hole(sim.npcs[i].pos, HOLE_BODY)
	for i in sim.breakers.size():
		if sim.breakers[i].pos.distance_to(sim.player.pos) < SHOW_NEAR:
			show["breaker%d" % i] = _hole(sim.breakers[i].pos, HOLE_CRATE)
	for i in sim.stations.size():
		if sim.stations[i].pos.distance_to(sim.player.pos) < SHOW_NEAR:
			show["station%d" % i] = _hole(sim.stations[i].pos, HOLE_CRATE)
	var tops := _aimed_floor() + sim.enemies.filter(func(e): return e.seen and sim.floor_of(e.pos) > 0).map(func(e): return Vector3(e.pos.x, sim.flat(e.pos).y, sim.floor_of(e.pos)))
	_blocks.update(dt, here, story, eye.far if _flying else minf(eye.far, RaidBlocks.NEAR), show, _ride, tops, _cam.position, _focus + Vector3(_lead.x, 0, _lead.y))
	_update_fog(dt, story, eye, slip, tops)
	var aim := Gunplay.aim(sim)
	var far: float = LOOK_AIM + aim.get("look", 0.0) if aim.get("aiming", false) or sim.player.trigger else LOOK_IDLE
	var held: String = hud.controls.throwing()
	var spot := Throwables.spot(sim, held, hud.controls.reach()) if held != "" else {}
	if not spot.is_empty():  # 터질 자리가 화면에 들어오게
		far = maxf(far, sim.toward(sim.player.pos, spot.pos).length() * LOOK_THROW)
	_lead = _lead.lerp(Vector2.ZERO if _flying else _on_stage(sim.player.facing * far), minf(1.0, dt * LOOK_RATE))
	var home := _focus + CAMERA_OFFSET.rotated(Vector3.UP, CAMERA_YAW)
	var target := home + Vector3(_lead.x, 0, _lead.y)
	_cam.position = target if _glide > 0.0 else _cam.position.lerp(target, minf(1.0, dt * 6.0))
	var off := _on_stage(Vector2(_cam.position.x - home.x, _cam.position.z - home.z))  # 구르며 물러나면 카메라가 뒤처진다: 그래도 화면 안에
	_cam.position.x = home.x + off.x
	_cam.position.z = home.z + off.y
	if _glide > 0.0:
		_glide = move_toward(_glide, 0.0, dt / GLIDE_SEC)
		_cam.position = _cam.position.lerp(_glide_from, smoothstep(0.0, 1.0, _glide))
	if _shake_t > 0.0:
		_shake_t -= dt
		_cam.position += Vector3(randf_range(-1, 1), 0, randf_range(-1, 1)) * SHAKE_M * _shake_t / SHAKE_SEC
	sim.lens = _cam.position
	var me := _screen(_between(sim.player))
	hud.fx.set_origin(me)
	if aim.is_empty() or not (aim.aiming or sim.player.trigger):
		hud.show_aim({})
	else:
		hud.show_aim({
			"origin": me, "fan": PackedVector2Array(Array(aim.fan).map(_gun_level)), "end": _gun_level(aim.pos), "on_enemy": aim.enemy >= 0, "laser": aim.get("laser", false),
			"foot": _cam.unproject_position(Vector3(aim.pos.x, Heights.feet(sim, sim.enemies[aim.enemy].pos) if aim.enemy >= 0 and sim.player.aim_in else 0.0, sim.flat(aim.pos).y)),
			"story": "%d층" % (sim.player.aim_story + 1) if sim.player.aim_story != maxi(sim.floor_of(sim.player.pos), 0) or (sim.top_story > 0 and sim.player.story_pick >= 0) else "",
		})
	_lamp.visible = Senses.lit(sim) and not _opts.get("fx_low", false)
	_throw_mark.visible = not spot.is_empty()
	if not spot.is_empty():
		_throw_mark.position = _at(spot.pos, spot.y + 0.04)
		_throw_mark.scale = Vector3(spot.radius, 1.0, spot.radius)
	_fx.draw_way(spot.get("way", []))
	var i: int = _state.get("interact_index", -1)
	if _state.get("ally", {}).get("help", false):
		hud.show_ring(_cam.unproject_position(_mate.to_global(Vector3(0, 0.9, 0))), sim.player.help_t / Ally.raise_sec(sim) if sim.player.help_t > 0.0 else -1.0)
	elif _state.get("door", -1) >= 0:
		hud.show_ring(_cam.unproject_position(_at(sim.doors[_state.door].pos, 1.0)), -1.0)
	elif _state.get("lift", -1) >= 0 and _ride < 0:
		hud.show_ring(_cam.unproject_position(_at(Lift.door_pos(sim, sim.lifts[_state.lift], story), 1.0)), -1.0)
	elif _state.get("npc", -1) >= 0:
		hud.show_ring(_cam.unproject_position(_at(sim.npcs[_state.npc].pos, 1.0)), -1.0)
	elif _state.get("breaker", -1) >= 0:
		hud.show_ring(_cam.unproject_position(_at(sim.breakers[_state.breaker].pos, 1.2)), -1.0)
	elif _state.get("station", -1) >= 0:
		hud.show_ring(_cam.unproject_position(_at(sim.stations[_state.station].pos, 1.0)), -1.0)
	elif i >= 0 and i < sim.crates.size():
		var c: Dictionary = sim.crates[i]
		var center: Vector3 = _enemies[c.enemy].to_global(Vector3(0, 0.9, 0)) if c.body else _crates[i].global_position  # 시체는 누운 몸의 가운데
		hud.show_ring(_cam.unproject_position(center), _state.search_ratio)
	else:
		hud.show_ring(null, -1.0)
	# 체력 막대: 플레이어는 늘, 적은 맞은 뒤부터. 보이는 적은 상태(의심·발견·재장전)를 머리 위에 표시
	var bars := [] if not (_player.visible and _fx.in_view.call(_player.position)) else [{"id": -1, "pos": _cam.unproject_position(_player.position + Vector3(0, HEAD_HEIGHT, 0)), "ratio": sim.player.hp / float(sim.rules.player.hp)}]
	if _mate:
		var a: Dictionary = sim.ally
		var head := _screen_edge(_mate.position + Vector3(0, HEAD_HEIGHT if a.hp > 0.0 else 0.6, 0), _mate.visible, a.hp <= 0.0 and a.down > 0.0)
		if head != Vector2.INF:
			bars.append({"id": Gunplay.ALLY, "pos": head, "ratio": a.hp / a.hp_max, "mark": "reload" if a.reload_left > 0.0 and a.hp > 0.0 else "",
				"say": "%s %d초" % [_state.ally.name, ceili(a.down)] if a.hp <= 0.0 and a.say_t <= 0.0 else a.say if a.say_t > 0.0 else ""})
	if _drone.visible:
		var above := Vector3(sim.drone.pos.x, sim.drone.alt + 0.3, sim.drone.pos.y)
		if _fx.in_view.call(above):
			bars.append({"id": -2, "pos": _cam.unproject_position(above), "ratio": _state.get("drone", {}).get("hp", 0.0)})
	for k in _enemies.size():
		var e: Dictionary = sim.enemies[k]
		if _fallen.get(k, 0.0) > 0.0 and _on_view(e.pos):
			_fallen[k] -= dt
			bars.append({"id": k, "pos": _cam.unproject_position(_at(e.pos, HEAD_HEIGHT)), "ratio": 0.0})
		if not e.seen:
			continue
		var mark: String = "" if e.act == "flee" else "reload" if e.reload_left > 0.0 else "?" if e.glimpse else {"search": "?", "attack": "!"}.get(e.state, "")
		var lines: Array = sim.db.enemies[e.id].get("callouts", {}).get(e.say, []) if e.say_t > 0.0 else []
		var aimed: bool = aim.get("enemy", -1) == k and (aim.aiming or sim.player.trigger)  # 겨누는 적은 사격각의 층 표시가 대신한다
		var level: int = sim.floor_of(e.pos)
		var under: bool = level < story and not _flying and is_same(Heights.house(sim, e.pos), Heights.house(sim, sim.player.pos))  # 계단 너머의 아래층
		var up: String = "" if aimed else "▲%d층" % (level + 1) if level > maxi(story, 0) else "▼%d층" % (level + 1) if under else ""
		if e.hp < e.hp_max or mark != "" or up != "" or not lines.is_empty():
			bars.append({"id": k, "pos": _cam.unproject_position(_enemies[k].position + Vector3(0, HEAD_HEIGHT, 0)),
				"ratio": e.hp / e.hp_max if e.hp < e.hp_max else -1.0, "mark": mark, "story": up, "fill": e.sus if e.glimpse else 1.0, "say": "" if lines.is_empty() else lines[k % lines.size()]})
	hud.show_health_bars(bars)
	_fx.draw_bullets(sim.bullets, func(b): return Senses.can_see_bullet(sim, b),
			sim.flak.filter(func(b): return _flying or Senses.can_see(sim, Vector2(b.pos.x, b.pos.z))), (1.0 - _part) / Engine.physics_ticks_per_second)
	_fx.draw_throws(sim.throws.filter(func(g): return _on_view(g.pos)))
	_fx.draw_blasts(sim.blasts.filter(func(b): return _on_view(b.pos)))
	_fx.draw_smokes(sim.smokes.filter(func(s): return _on_view(s.pos)))
	for f in sim.layout.size.y / sim.rows:  # 바닥 자국: 지하에서는 그 층의 것만
		var level: int = sim.floor_of(Vector2(0, f * sim.rows))
		_cam.set_cull_mask_value(f + 2, (level == story if story < 0 else level >= 0 and level <= story) and _ride < 0)
	var outside := story >= 0 and _ride < 0
	_surface.visible = outside
	_sky.env.background_color = _sky.away if outside and not hud.home else VOID.lerp(RaidFx.ABYSS, _sky.gloom)
	_fx.follow_weather(here + _lead, sim.time_left <= RaidHud.STORM_SEC, outside and not hud.home)
	# 화면 밖에서 나를 노리는 적: 가장자리 화살표
	var view := get_viewport().get_visible_rect()
	var away := PackedVector2Array()
	for k in _enemies.size():
		var e: Dictionary = sim.enemies[k]
		if e.hp <= 0.0:
			continue
		e.shown = sim.flat(e.pos).distance_squared_to(here) < FAR * FAR and _fx.in_view.call(_at(e.pos, AIM_HEIGHT))  # 화면 밖의 적은 멀리서 쏘지 못한다
		if e.state == "attack" and e.act != "flee" and not e.aerial and not _flying:
			var p := _screen(e.pos)
			if not view.has_point(p):
				away.append(p)
	hud.fx.set_attackers(away)
	var spots := []
	for k in _spotted.keys():
		var at: Vector2 = _spotted[k][0]
		_spotted[k][1] -= dt
		if _spotted[k][1] <= 0.0 or sim.enemies[k].seen or sim.enemies[k].hp <= 0.0:  # 이제 내 눈에 보인다
			_spotted.erase(k)
		else:
			var there := _at(at, AIM_HEIGHT)
			spots.append([_screen_edge(there, _on_view(at), true), "%dm" % roundi(sim.toward(sim.player.pos, at).length()), minf(1.0, _spotted[k][1]), not (_on_view(at) and _fx.in_view.call(there))])
	hud.fx.set_spots(spots)
	if _flying:  # 탈출 지점 대신 내 몸이 있는 쪽
		var back: Vector2 = _state.drone.body
		hud.fx.set_exit(Vector2.ZERO if _fx.in_view.call(_player.position) else back.normalized().rotated(CAMERA_YAW), "나 %dm" % int(back.length()))
		return
	var exit: Vector2 = _state.get("extract_vec", Vector2.ZERO)
	var exit_seen := exit.length() < 30.0 and view.has_point(_screen((sim.flat(sim.player.pos) if story >= 0 else sim.player.pos) + exit))  # 멀면 카메라 뒤로 넘어가 좌표를 믿을 수 없다
	hud.fx.set_exit(Vector2.ZERO if exit_seen else exit.normalized().rotated(CAMERA_YAW), ("탈출 %dm" if story >= 0 else "계단 %dm") % int(exit.length()))


## 보이는 영역을 mask 뷰포트에 흰 다각형으로 그린다. 바닥의 안개 판이 이것을 흐리게 읽는다.
func _update_fog(dt: float, story: int, eye: Dictionary, slip: Vector2, tops: Array) -> void:
	if hud.home:  # 거점은 어디든 다 보인다
		_ground_fog.visible = false
		return
	var at := sim.flat(eye.pos) + slip
	var room := Vector2(sim.layout.size.x, sim.rows) - _mask_size()
	var off := at - _mask_at - _mask_size() / 2.0
	if maxf(absf(off.x), absf(off.y)) > MASK_SLACK:
		_mask_at = (_mask_at + off).round().clamp(Vector2.ZERO, room)
		_blocks.mat.set_shader_parameter("corner", _mask_at)
		_soft.set_shader_parameter("corner", _mask_at)
		_ground_fog.material_override.set_shader_parameter("corner", _mask_at)
	_fog_fan.position = (at - eye.pos - _mask_at) * MASK_PX
	_fog_fan.scale = Vector2.ONE * MASK_PX
	var seen := Senses.vision_polygon(sim)
	_fog_fan.push(dt, eye.pos, seen, Senses.below_sill(sim, eye, seen), Senses.shadows(sim, eye))
	_soft.set_shader_parameter("eye", at)
	_soft.set_shader_parameter("layer", float(story if story >= 0 else story + sim.layout.size.y / sim.rows))
	_soft.set_shader_parameter("dark", eye.dark if eye.dark < eye.far else 1e6)
	_soft.set_shader_parameter("full", eye.full)
	_ground_fog.visible = _ride < 0  # 움직이는 엘리베이터는 칸 전체가 보인다
	_ground_fog.position.y = minf(story, 0) * RaidBlocks.STORY + 0.03  # 지하에서는 지하 바닥에, 위층에서는 창밖의 땅에 깐다 (위층 바닥은 벽 재질이 어둡게 한다)
	_blocks.mat.set_shader_parameter("darkness", 0.0 if _ride >= 0 else FOG_DARK)
	var rows := []  # 해가 비추는 땅 위에서는 비운다: 지하에서 켠 등의 번짐이 바닥으로 비치지 않는다
	if _sky.night > 0.0:
		rows = [posmod(story, sim.layout.size.y / sim.rows)]
		if story > 0 or story == 0 and not tops.is_empty() and tops[0].z > 0.0:
			rows.append(0 if story > 0 else int(tops[0].z))
		if _replan:
			_replan = false
			_plan.update(RaidLight.plan(sim))
	RaidLight.follow(_lights, rows, Vector2(_focus.x + _lead.x, _focus.z + _lead.y))
	_blocks.mat.set_shader_parameter("fog_y", _ground_fog.position.y)
	_ground_fog.material_override.set_shader_parameter("layer", posmod(mini(story, 0), sim.layout.size.y / sim.rows))


## 하늘이 바뀌었다: 지하로 내려가면 해가 없다
func _show_sky() -> void:
	for k in ["level", "night", "away"]:
		_blocks.mat.set_shader_parameter(k, _sky.get(k))
		_ground_fog.material_override.set_shader_parameter(k, _sky.get(k))


## 그 자리에 선 것을 둘레의 햇빛보다 몇 배 밝게, 어떤 색으로 그릴지 (등불 아래)
func _paint(pos: Vector2) -> Color:
	var c: Color = _lights[int(int(pos.y) / sim.rows == _lights[1].row)].tint(pos) * 0.8 * _sky.night if _sky.night > 0.0 else Color.BLACK
	var tone := Color.WHITE.lerp(RaidFx.GLOOM, _sky.gloom)
	return Color.WHITE.lerp(BRIGHTER, _sky.gloom) + Color(c.r / tone.r, c.g / tone.g, c.b, 0.0)


func _show_lamps() -> void:
	for i in sim.lamps.size():
		_blocks.light(i, Lighting.on(sim, sim.lamps[i]))
	for i in sim.breakers.size():
		_blocks.light("b%d" % i, sim.breakers[i].on)


func _glow_image(layer: int) -> Image:
	return Image.create_from_data(sim.layout.size.x, sim.rows, false, Image.FORMAT_R8, sim.glow[layer])


## 칸마다 그 위의 건물: 외벽이 덮는 층수 + 바닥판의 수 * 16 (cutaway.gdshader의 roofs)
func _roofs() -> Image:
	var out := Image.create_empty(sim.layout.size.x, sim.rows, false, Image.FORMAT_R8)
	for b in sim.layout.get("buildings", []):
		out.fill_rect(b.rect, Color8(MapGen.covered(b) + b.floors * 16, 0, 0))
	return out


func _mask_size() -> Vector2:
	return Vector2(sim.layout.size.x, sim.rows).min(Vector2(MASK_M, MASK_M))


## 지도 좌표 -> 월드. 위층은 격자에서 rows줄씩 아래에 있지만 화면에서는 1층 바로 위에 놓인다. y는 그 자리 바닥에서의 높이
func _at(p: Vector2, y := 0.0) -> Vector3:
	var f := sim.flat(p)
	return Vector3(f.x, _blocks.height(p) + y, f.y)


## 벽을 깎아 보여 줄 자리 (RaidBlocks.update의 show)
func _hole(p: Vector2, radius: float) -> Vector4:
	var at := _at(p, 1.0)
	return Vector4(at.x, at.y, at.z, radius)


## 위층을 겨누고 있으면 조준선이 처음 닿는 건물의 그 층 (RaidBlocks.update의 tops)
func _aimed_floor() -> Array:
	var p: Dictionary = sim.player
	if _flying or p.aim_story < 1 or p.aim_in or not (p.aiming or p.trigger):
		return []
	var far := Heights.front(sim, p.pos, p.facing, p.aim_story)
	var at: Vector2 = sim.flat(p.pos) + p.facing * (far + 0.05)
	return [Vector3(at.x, at.y, p.aim_story)] if far <= Senses.vision_range(sim) else []


## 화면이 보는 층이거나 그 아래인지 (위층의 물건은 그리지 않는다. 지상에서는 지하의 것도). 엘리베이터로 움직이는 동안에는 그 안만
func _on_view(p: Vector2) -> bool:
	if _ride >= 0:
		return Lift.inside(sim, sim.lifts[_ride], p)
	return sim.floor_of(p) <= _blocks.top(p, _story) and not sim.apart(p, sim.player.pos)


func _screen(p: Vector2, perch := 0) -> Vector2:
	return _cam.unproject_position(_at(p, perch * RaidBlocks.STORY + AIM_HEIGHT))


## 머리 위에 뜰 것의 화면 자리. 화면 밖이거나 다른 층이라 안 그리면(shown) Vector2.INF이고, always면 그쪽 가장자리로 당겨 온다 (쓰러져 기다리는 동료를 찾아갈 수 있게)
func _screen_edge(at: Vector3, shown: bool, always: bool) -> Vector2:
	if shown and _fx.in_view.call(at):
		return _cam.unproject_position(at)
	if not always:
		return Vector2.INF
	var to := (Vector2(at.x, at.z) - Vector2(_focus.x, _focus.z)).normalized().rotated(CAMERA_YAW)
	var from := _cam.unproject_position(_focus).clamp(hud.fx.exit_area.position, hud.fx.exit_area.end)
	return FxOverlay.edge_point(hud.fx.exit_area, from, from + to * 2000.0, 0.0)


## 사격각의 점: 닿은 곳이 계단이어도 위아래로 꺾이지 않게 내 총구에서 총의 기울기대로 뻗은 자리에 놓는다
func _gun_level(p: Vector2) -> Vector2:
	var off: Vector2 = p - sim.player.pos
	return _cam.unproject_position(_at(_between(sim.player), AIM_HEIGHT) + Vector3(off.x, sim.player.slope * off.length(), off.y))


## 보이지 않는 적의 소리: 캐릭터 둘레에 그 방향을 띄운다. 가까울수록, 큰 소리일수록 선명하다
func _hear(e: Dictionary) -> void:
	var off := sim.flat(e.at) - sim.flat(sim.player.pos)
	if off.length() < 1.0 or not _fx.in_view.call(_player.position):  # 바로 위아래층: 방향이 없다 (바닥 파형의 ▲▼가 알려 준다). 드론을 보느라 내가 화면 밖일 때도
		return
	off = off.normalized()  # 바닥의 한 직선은 화면에서도 한 직선이라, 가까운 점으로 재도 방향이 같다. 먼 점은 카메라 뒤로 넘어간다
	var to := _cam.unproject_position(_player.position + Vector3(off.x, 0, off.y)) - _cam.unproject_position(_player.position)
	hud.fx.sound(to.angle(), e.volume * sqrt(sim.rules.noise[e.kind] / float(sim.rules.noise.shot)))


## 카메라를 lead만큼 밀면 캐릭터(드론을 조종하면 드론)는 화면에서 반대로 간다: 조작키 없는 안쪽(hud.stage)을 벗어나지 않을 만큼만 민다
func _on_stage(lead: Vector2) -> Vector2:
	var now := _cam.position
	var feet := _focus
	_cam.position = feet + CAMERA_OFFSET.rotated(Vector3.UP, CAMERA_YAW)  # 밀지 않은 자리에서 잰다
	var p := _cam.unproject_position(feet - Vector3(lead.x, 0, lead.y))
	if not hud.stage.has_point(p):
		p = FxOverlay.edge_point(hud.stage, _cam.unproject_position(feet), p, 0.0)
		var at: Vector3 = Plane(Vector3.UP, feet.y).intersects_ray(_cam.project_ray_origin(p), _cam.project_ray_normal(p))
		lead = Vector2(feet.x - at.x, feet.z - at.z)
	_cam.position = now
	return lead


## 스토리 연출을 연다: 레이드를 멈추고 카메라가 말하는 사람의 얼굴 앞으로 다가간다
func _talk(i: int) -> void:
	var npc: Dictionary = sim.db.npcs[sim.npcs[i].id]
	_place(_player, sim.player, false)
	_place(_npcs[i], sim.npcs[i], false)
	var face: Vector3 = _npcs[i].position + Vector3(0, STORY_AT.y, 0)
	var eye: Vector3 = _npcs[i].position + STORY_AT.rotated(Vector3.UP, _npcs[i].rotation.y + STORY_TURN)
	_shot = {"from": _cam.position, "look": _cam.position - _cam.basis.z * _cam.position.distance_to(face), "eye": eye, "face": face, "k": 0.0}
	hud.show_story(npc.name, npc.lines)


## 스토리 연출의 한 프레임: 대사가 있는 동안 다가가고, 끝나면 돌아와 레이드를 이어 간다
func _film(dt: float) -> void:
	_shot.k = move_toward(_shot.k, 1.0 if hud.story.is_open else 0.0, dt / STORY_SEC)
	var k := smoothstep(0.0, 1.0, _shot.k)
	_cam.position = _shot.from.lerp(_shot.eye, k)
	_cam.look_at(_shot.look.lerp(_shot.face, k))  # 돌면서 다가가도 말하는 사람이 화면에서 벗어나지 않는다
	_cam.fov = lerpf(CAMERA_FOV, STORY_FOV, k)
	hud.story.modulate.a = k
	if _shot.k == 0.0 and not hud.story.is_open:
		_shot = {}
		hud.hide_story()


## 창을 새로 연다: 가운데는 물건을 누를 때까지 비워 둔다
func _open_bag() -> void:
	hud.window.sel = {}
	_show_window()


func _show_window(note := "") -> void:
	if not sim.ally.is_empty():
		_mate_seen = [AllyBag.near(sim), sim.ally.rev]
	hud.show_window(sim.loadout, sim.crates[sim.opened].items if sim.opened >= 0 else null, note, AllyBag.view(sim), sim.trade)


## r: 방금 한 일의 결과. 다룬 물건의 새 자리(sel)를 이어서 고르고, 칸이 밀렸을 수 있으면 고르기를 푼다
func _after_transfer(r: Dictionary) -> void:
	if r.ok:
		hud.window.sel = r.get("sel", hud.window.sel if hud.window.sel.get("src") in ["slot", "mate_slot"] else {})
	hud.show_state(sim.hud(), sim.events)  # 획득 알림·배낭 칸 수
	sim.events.clear()
	_show_window(r.get("reason", ""))


## 화면에 보일 자리: 앞 tick과 지금 tick의 사이. 화면의 프레임이 tick(초당 60번)과 어긋나도 걸음이 고르게 보인다. 층을 옮기면 바로 간다
func _between(actor: Dictionary) -> Vector2:
	var was: Vector2 = actor.get("was", actor.pos)
	return was.lerp(actor.pos, _part) if was.distance_squared_to(actor.pos) < 1.0 else actor.pos


func _place(node: Node3D, actor: Dictionary, aim: bool) -> void:
	var was := node.position
	node.position = _at(_between(actor), actor.get("perch", 0) * RaidBlocks.STORY)
	node.rotation.y = atan2(actor.facing.x, actor.facing.y)  # 모델 앞면 = +Z
	_phase[node] = _phase.get(node, 0.0) + Vector2(node.position.x - was.x, node.position.z - was.z).length() * STEP_TURN
	node.pose(_phase[node], 0.7 * (minf(1.0, actor.vel.length() / 1.5) if actor.has("vel") else float(actor.moving)), 1.0 if aim else 0.0)
	node.shine(_paint(actor.pos))
	node.rotation.x = 0.6 if actor.get("roll_left", 0.0) > 0.0 else 0.0  # 구르기: 앞으로 숙인 자세


# ---------- 월드 만들기 ----------

func _build_world(db: Dictionary, player_skin: Texture2D) -> void:
	var L: Dictionary = sim.layout
	var ground := Vector2(L.size.x, sim.rows)  # 한 층의 크기
	var window := _mask_size()
	add_child(_sky)
	_sky.setup(_opts.get("fx_low", false))
	_cam = Camera3D.new()
	_cam.fov = CAMERA_FOV
	_cam.rotation = Vector3(-atan2(CAMERA_OFFSET.y, CAMERA_OFFSET.z), CAMERA_YAW, 0)
	add_child(_cam)

	add_child(_surface)
	_blocks = RaidBlocks.new()
	add_child(_blocks)
	_blocks.setup(L, sim.doors, sim.lifts)
	if _opts.get("fx_low", false):
		_blocks.mat.set_shader_parameter("depth", 0.0)  # 바닥의 요철과 광택을 뺀다
	_glow.create_from_images([Image.create_empty(1, 1, false, Image.FORMAT_R8)] if sim.glow.is_empty() else range(sim.glow.size()).map(_glow_image))
	_blocks.mat.set_shader_parameter("glow", _glow)
	_blocks.mat.set_shader_parameter("ground", ground)
	_blocks.mat.set_shader_parameter("layers", maxi(sim.glow.size(), 1))
	_blocks.mat.set_shader_parameter("roofs", ImageTexture.create_from_image(_roofs()))
	_blocks.mat.set_shader_parameter("lamp", RaidFx.LAMP)
	_show_lamps()
	_grass()

	var zone := CylinderMesh.new()
	zone.top_radius = float(db.rules.extract_radius)
	zone.bottom_radius = zone.top_radius
	zone.height = 0.02
	for c in L.extracts:
		_add_mesh(zone, _mat(Color(1, 1, 1, 0.25), true), Vector3(c.x + 0.5, 0.02, c.y + 0.5), _surface).add_child(Style.world_sign("탈출", Vector3(0, 0.6, 0)))

	# 시야 mask: 보이는 영역을 또렷하게 그리고(sharp), 반 크기로 흐리게 거른 것(mask)을 바닥과 벽이 읽는다
	_fog_fan = FogFan.new()
	var sharp := _mask_view(window * MASK_PX, _fog_fan)
	var soft := ColorRect.new()
	soft.size = window * MASK_PX / 2.0
	soft.material = ShaderMaterial.new()
	soft.material.shader = preload("res://scenes/raid/vision_blur.gdshader")
	soft.material.set_shader_parameter("sharp", sharp)
	soft.material.set_shader_parameter("gap", Vector2.ONE * MASK_BLUR / window)
	soft.material.set_shader_parameter("glow", _glow)
	soft.material.set_shader_parameter("ground", ground)
	soft.material.set_shader_parameter("size", window)
	_soft = soft.material
	var mask := _mask_view(soft.size, soft)
	_blocks.mat.set_shader_parameter("mask", mask)
	_blocks.mat.set_shader_parameter("size", window)
	var fog_mat := ShaderMaterial.new()
	fog_mat.shader = preload("res://scenes/raid/vision_fog.gdshader")
	fog_mat.set_shader_parameter("mask", mask)
	fog_mat.set_shader_parameter("size", window)
	fog_mat.set_shader_parameter("ground", ground)
	fog_mat.set_shader_parameter("darkness", FOG_DARK)
	_plan.set_image(RaidLight.plan(sim))
	for name in ["", "_low"]:
		var light := RaidLight.new()
		add_child(light)
		light.setup(sim, [_blocks.mat, fog_mat], name, _plan)
		_lights.append(light)
	var fog_mesh := PlaneMesh.new()
	fog_mesh.size = ground + Vector2.ONE * (SiteView.BEYOND * 2.0 if L.has("scenery") else 0.0)
	_ground_fog = _add_mesh(fog_mesh, fog_mat, Vector3(ground.x / 2.0, 0.03, ground.y / 2.0))

	_pile_mesh.size = Vector3(0.5, 0.2, 0.5)
	_fx = RaidFx.new()
	add_child(_fx)
	add_child(_drone)
	_fx.place = _at
	_fx.block = func(p: Vector2) -> int: return int(p.y / sim.rows)
	_fx.in_view = func(at: Vector3) -> bool: return not _cam.is_position_behind(at) and get_viewport().get_visible_rect().has_point(_cam.unproject_position(at))
	_fx.turn = CAMERA_YAW
	_fx.setup(_opts.get("fx_low", false))
	_fx.setup_weather(sim.cond.get("rain", false))
	_fx.prewarm(sim.player.pos)
	var crate := BoxMesh.new()
	crate.size = Vector3(0.7, 0.7, 0.7)
	for c in sim.crates:
		_crates.append(_add_mesh(crate, _mat(Color(0.8, 0.8, 0.8)), _at(c.pos, 0.35)))

	var mark := CylinderMesh.new()
	mark.top_radius = 1.0
	mark.bottom_radius = 1.0
	mark.height = 0.02
	_throw_mark = _add_mesh(mark, _mat(Color(1, 1, 1, 0.16), true), Vector3.ZERO)
	_throw_mark.visible = false

	_player = _character(db.rig, player_skin)
	_player.position = _at(sim.player.pos)
	_focus = _player.position
	_cam.position = _player.position + CAMERA_OFFSET.rotated(Vector3.UP, CAMERA_YAW)  # 첫 tick의 소리도 화면 자리를 잰다
	_lamp = SpotLight3D.new()  # 모델 앞면(+Z)을 비춘다. 손 높이에서는 바닥에 거의 안 비쳐서 머리 위로 올렸다
	_lamp.rotation = Vector3(-0.24, PI, 0)
	_lamp.position = Vector3(0, 2.6, 0)
	_lamp.spot_range = 24.0
	_lamp.spot_angle = 36.0
	_lamp.light_energy = 9.0
	_lamp.visible = false
	_player.add_child(_lamp)
	var skins := {}
	for e in sim.enemies:
		var skin: String = db.enemies[e.id].skin
		if not skins.has(skin):
			skins[skin] = load(DataRegistry.SKIN_PATH % skin)
		_enemies.append(_character(db.rig, skins[skin]))
		_enemies[-1].position = _at(e.pos)
		if e.perch > 0:
			_stand(e.pos, e.perch)
	for n in sim.npcs:
		_npcs.append(_character(db.rig, load(DataRegistry.SKIN_PATH % db.npcs[n.id].skin)))
	if not sim.ally.is_empty():
		_mate = _character(db.rig, load(DataRegistry.SKIN_PATH % db.allies[sim.ally.id].skin))
		_mate.position = _at(sim.ally.pos)


## 검은 바탕에 what을 그리는 화면 밖 그림
func _mask_view(size: Vector2, what: CanvasItem) -> ViewportTexture:
	var v := SubViewport.new()
	v.size = Vector2i(size)
	v.disable_3d = true
	v.render_target_update_mode = SubViewport.UPDATE_DISABLED if hud.home else SubViewport.UPDATE_ALWAYS
	var black := ColorRect.new()
	black.color = Color.BLACK
	black.size = size
	v.add_child(black)
	v.add_child(what)
	add_child(v)
	return v.get_texture()


## 풀숲: 칸마다 어두운 바닥 한 장과 키가 다른 블록 풀 9포기. 자리는 칸 번호로 정해져 늘 같다
func _grass() -> void:
	var beds := []
	var at := []
	for i in sim.layout.walls.size():
		if sim.layout.walls[i] & 3 == Grid.GRASS:
			var c := Vector2(i % sim.layout.size.x, i / sim.layout.size.x)
			beds.append(Transform3D(Basis.from_scale(Vector3(1, 0.05, 1)), Vector3(c.x + 0.5, 0.025, c.y + 0.5)))
			for k in 9:
				var h := hash(Vector2i(i, k))
				var p := c + Vector2(h % 7 + 0.5, h / 7 % 7 + 0.5) / 7.0
				var tall := 0.25 + 0.1 * (h / 49 % 5)
				at.append(Transform3D(Basis.from_scale(Vector3(0.18, tall, 0.18)), Vector3(p.x, tall / 2.0, p.y)))
	_many(beds, RaidFx.GRASS.darkened(0.45))
	_many(at, RaidFx.GRASS)


## 높은 표적의 받침: 다리 넷과 발판. 밑으로 지나다닐 수 있고 총알도 막지 않는다
func _stand(p: Vector2, perch: int) -> void:
	var top := perch * RaidBlocks.STORY
	var parts := [Transform3D(Basis.from_scale(Vector3(1.0, 0.1, 1.0)), Vector3(p.x, top - 0.05, p.y))]
	for x in [-0.45, 0.45]:
		for z in [-0.45, 0.45]:
			parts.append(Transform3D(Basis.from_scale(Vector3(0.08, top - 0.1, 0.08)), Vector3(p.x + x, top / 2.0 - 0.05, p.y + z)))
	_many(parts, RaidBlocks.WALL)


## 벽과 같은 재질이라 시야 밖에서는 함께 어두워진다
func _many(at: Array, color: Color) -> void:
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_colors = true
	mm.mesh = BoxMesh.new()
	mm.instance_count = at.size()
	for i in at.size():
		mm.set_instance_transform(i, at[i])
		mm.set_instance_color(i, color)
	var mi := MultiMeshInstance3D.new()
	mi.multimesh = mm
	mi.material_override = _blocks.mat
	_surface.add_child(mi)


func _character(rig: Dictionary, skin: Texture2D) -> Node3D:
	var c := BlockCharacter.new()
	add_child(c)
	c.build(rig, skin)
	return c


func _add_mesh(mesh: Mesh, mat: Material, pos: Vector3, parent: Node3D = self) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.material_override = mat
	mi.position = pos
	parent.add_child(mi)
	return mi


func _mat(color: Color, translucent := false) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = color
	if translucent:
		m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	return m


func _shake() -> void:
	if _opts.get("screen_shake", true):
		_shake_t = SHAKE_SEC


## 진동 (설정에서 끌 수 있다)
func _buzz(ms: int) -> void:
	if _opts.get("vibration", true):
		Input.vibrate_handheld(ms)
