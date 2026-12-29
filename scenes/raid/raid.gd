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
const Grid = preload("res://core/grid.gd")
const FxOverlay = preload("res://scenes/raid/fx_overlay.gd")
const Throwables = preload("res://core/throwables.gd")
const RaidRules = preload("res://core/raid_rules.gd")
const Lift = preload("res://core/lift.gd")
const Bag = preload("res://core/bag.gd")
const Gunplay = preload("res://core/gunplay.gd")
const Senses = preload("res://core/senses.gd")
const Style = preload("res://scenes/ui/ui_style.gd")

const CAMERA_OFFSET := Vector3(0, 19, 9.5)  # 가파른 탑뷰: 화면 위아래로도 넓게, 캐릭터는 잘 보이게
const CAMERA_YAW := deg_to_rad(25.0)  # 비스듬히 내려다본다: 북쪽 벽과 서쪽 벽의 면이 함께 보인다. 화면 방향 = 지도 방향을 이만큼 돌린 것
const CAMERA_FOV := 48.0
const FOG_MASK_PX := 320  # 시야 mask 해상도
const FOG_DARK := 0.4      # 시야 밖을 어둡게 하는 정도
const FOG_EDGE := 2.0     # mask가 시야 거리보다 더 덮는 여유(m)
const SHOW_NEAR := 8.0    # 이 거리(m) 안의 상자·시체는 벽에 가리지 않게 깎아 보여 준다
const HOLE_BODY := 1.7    # 벽을 깎는 구멍 반지름(m)
const HOLE_CRATE := 1.2
const AIM_HEIGHT := 1.2  # 총구·궤적 높이
const LOOK_IDLE := 2.0   # 카메라가 바라보는 쪽으로 늘 앞서 나가는 거리(m)
const LOOK_AIM := 4.5    # 겨누거나 쏘는 동안. 배율 조준경은 여기에 더한다 (mod.look_ahead)
const LOOK_RATE := 4.0   # 바라보는 쪽을 바꿀 때 따라 도는 빠르기
const HEAD_HEIGHT := 1.9  # 머리 꼭대기. 체력 막대는 화면에서 여기보다 조금 위에 그린다
const SKY := Color(0.05, 0.05, 0.05)
const VOID := Color.BLACK  # 지하 시설 바깥의 빈 곳
const UPPER_DARK := 0.5   # 위층에 있을 때 아래층을 어둡게 하는 정도
const SHAKE_SEC := 0.12   # 피격 화면 흔들림
const SHAKE_M := 0.12
const BAR_LINGER := 0.8   # 쓰러진 적의 체력 막대가 마저 깎이는 동안 남아 있는 시간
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
var _fog_span: float     # mask 한 변(m). 나를 따라다닌다
var _env: Environment
var _surface := Node3D.new()  # 땅 위에만 있는 것 (풀, 탈출 지점, 바닥 글씨). 지하에서는 안 보인다
var _ground_fog: MeshInstance3D
var _upper_fog: MeshInstance3D  # 위층의 안개 판. 위층에 있는 동안 아래층을 한 번 더 어둡게 한다
var _blocks: RaidBlocks  # 벽·엄폐물·건물
var _pile_mesh := BoxMesh.new()  # 버린 물건 더미
var _fx: RaidFx                  # 예광·화염·파편·바닥 자국
var _opts := {}                  # 전역 설정 (start 참고)
var _throw_mark: MeshInstance3D  # 던질 자리와 범위
var _lamp: SpotLight3D           # 손전등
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


## settings: 전역 설정 사전 (GameState.SETTINGS_DEFAULT). 빠진 키는 기본값
## layout을 주면 지도를 만들지 않고 그 배치를 쓴다 (사격장: 배치에 "map" 정의가 딸려 오고 결과는 정산하지 않는다)
## condition: 시간·날씨 (data/conditions.json의 한 항목). 비우면 맑은 낮
func start(db: Dictionary, map_id: String, loadout: Dictionary, player_skin: Texture2D, seed: int, settings := {}, layout := {}, condition := {}) -> void:
	_opts = settings
	sim = RaidSim.new(db, map_id, loadout, seed, layout, RaidRules.difficulty(db, settings), condition)
	hud = RaidHud.new()
	hud.db = db
	hud.practice = layout.has("map")
	hud.condition = condition.get("name", "")
	hud.vibration = settings.get("vibration", true)
	hud.damage_numbers = settings.get("damage_numbers", true)
	hud.settings = settings
	add_child(hud)
	hud.bag_requested.connect(_open_bag)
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
		var r: Dictionary = Bag.gear(sim, a.method, a.args)
		if a.method == "set_quick":  # 지정은 물건을 옮기지 않으니 계속 고르고 있는다
			r.sel = hud.window.sel
		_after_transfer(r))
	hud.window.lift_requested.connect(func(floor: int): Lift.go(sim, _lift, floor))
	hud.window.lift_shut_requested.connect(func(): Lift.shut(sim, _lift))
	hud.menu.abandon_requested.connect(func(): sim.abandon(); finished.emit(sim.outcome, sim.loadout))
	_build_world(db, player_skin)


func _physics_process(dt: float) -> void:
	if sim == null or sim.outcome != "" or hud.menu.is_open:
		return
	_input = {} if hud.window.is_open else hud.controls.read()  # 창이 열려 있으면 서 있는다 (적은 계속 움직인다)
	for k in ["move", "aim"]:  # 스틱은 화면 방향이다
		if _input.has(k):
			_input[k] = _input[k].rotated(-CAMERA_YAW)
	sim.tick(dt, _input)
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
			"enemy_hit":
				hud.fx.hit(_screen(e.at), e.damage, sim.enemies[e.index].hp <= 0.0)
				_enemies[e.index].flash()
			"enemy_died":
				_fallen[e.index] = BAR_LINGER
			"player_hit":
				_shake()
				_buzz(40)
			"explosion":
				if e.at.distance_to(sim.player.pos) < e.radius * 3.0:
					_shake()
					_buzz(60)
			"noise":
				_hear(e)
			"glass":
				_blocks.shatter(e.cell, e.dir)
			"shot":
				if e.by == -1 and _buzz_t <= 0.0:
					_buzz(15)
					_buzz_t = BUZZ_GAP
	if sim.outcome != "":
		finished.emit(sim.outcome, sim.loadout)


func _process(dt: float) -> void:
	if sim == null:
		return
	_ride = Lift.riding(sim)
	_place(_player, sim.player, dt, sim.player.aiming or sim.player.trigger)
	for i in _enemies.size():
		var e: Dictionary = sim.enemies[i]
		if e.hp > 0.0:
			_place(_enemies[i], e, dt, e.state == "attack")
		else:
			_enemies[i].rotation.x = -PI / 2.0  # 쓰러짐
			_enemies[i].position = _at(e.pos, 0.2)
	while _crates.size() < sim.crates.size():  # 새로 생긴 시체(쓰러진 캐릭터가 대신 보임)나 버린 물건 더미
		var c: Dictionary = sim.crates[_crates.size()]
		_crates.append(null if c.body else _add_mesh(_pile_mesh, _mat(Color(0.7, 0.7, 0.7)), _at(c.pos, 0.1)))
	# 내 층보다 위는 건물이 걷혀 있어도 그리지 않는다. 가려지면 안 되는 것(나, 보이는 적, 가까운 상자·시체)은 벽을 깎아 보여 준다
	var story := sim.floor_of(sim.player.pos)
	var show := {"me": _hole(sim.player.pos, HOLE_BODY)}
	for i in _enemies.size():
		_enemies[i].visible = sim.enemies[i].seen or (sim.enemies[i].hp <= 0.0 and _on_view(sim.enemies[i].pos))  # 시야 밖의 적은 그리지 않는다 (시체는 남김)
		if sim.enemies[i].seen:
			show["enemy%d" % i] = _hole(sim.enemies[i].pos, HOLE_BODY)
	for i in _crates.size():
		var c: Dictionary = sim.crates[i]
		var full: bool = c.items == null or not c.items.is_empty()
		if _crates[i] != null:
			_crates[i].visible = full and _on_view(c.pos)
			if c.get("pile", false):  # 엘리베이터 안에 버린 것은 함께 움직인다
				_crates[i].position = _at(c.pos, 0.1)
		if full and c.pos.distance_to(sim.player.pos) < SHOW_NEAR and not _blocks.roofed(sim.flat(c.pos)):
			show["crate%d" % i] = _hole(c.pos, HOLE_CRATE)
	_blocks.update(dt, sim.flat(sim.player.pos), story, Senses.vision_range(sim), show, _ride)
	_update_fog(dt, story)
	var aim := Gunplay.aim(sim)
	var far: float = LOOK_AIM + aim.get("look", 0.0) if aim.get("aiming", false) or sim.player.trigger else LOOK_IDLE
	_lead = _lead.lerp(_on_stage(sim.player.facing * far), minf(1.0, dt * LOOK_RATE))
	var home := _player.position + CAMERA_OFFSET.rotated(Vector3.UP, CAMERA_YAW)
	var target := home + Vector3(_lead.x, 0, _lead.y)
	_cam.position = _cam.position.lerp(target, minf(1.0, dt * 6.0))
	var off := _on_stage(Vector2(_cam.position.x - home.x, _cam.position.z - home.z))  # 구르며 물러나면 카메라가 뒤처진다: 그래도 화면 안에
	_cam.position.x = home.x + off.x
	_cam.position.z = home.z + off.y
	if _shake_t > 0.0:
		_shake_t -= dt
		_cam.position += Vector3(randf_range(-1, 1), 0, randf_range(-1, 1)) * SHAKE_M * _shake_t / SHAKE_SEC
	hud.fx.set_origin(_screen(sim.player.pos))
	if aim.is_empty() or not (aim.aiming or sim.player.trigger):
		hud.show_aim({})
	else:
		hud.show_aim({
			"origin": _screen(sim.player.pos), "fan": PackedVector2Array(Array(aim.fan).map(_gun_level)), "end": _gun_level(aim.pos), "on_enemy": aim.enemy >= 0, "laser": aim.get("laser", false),
		})
	_lamp.visible = Senses.lit(sim) and not _opts.get("fx_low", false)
	var held: String = hud.controls.throwing()
	var spot := Throwables.spot(sim, held) if held != "" else {}
	for g in sim.throws:  # 던진 수류탄은 터질 때까지 범위를 보여 준다 (물러설 수 있게)
		if sim.db.items[g.id]["throw"].kind == "frag":
			spot = {"pos": g.pos + g.dir * g.left, "radius": float(sim.db.items[g.id]["throw"].radius)}
	_throw_mark.visible = not spot.is_empty()
	if not spot.is_empty():
		_throw_mark.position = _at(spot.pos, 0.04)
		_throw_mark.scale = Vector3(spot.radius, 1.0, spot.radius)
	var i: int = _state.get("interact_index", -1)
	if _state.get("door", -1) >= 0:
		hud.show_ring(_cam.unproject_position(_at(sim.doors[_state.door].pos, 1.0)), -1.0)
	elif _state.get("lift", -1) >= 0 and _ride < 0:
		hud.show_ring(_cam.unproject_position(_at(Lift.door_pos(sim, sim.lifts[_state.lift], story), 1.0)), -1.0)
	elif i >= 0 and i < sim.crates.size():
		var c: Dictionary = sim.crates[i]
		var center: Vector3 = _enemies[c.enemy].to_global(Vector3(0, 0.9, 0)) if c.body else _crates[i].global_position  # 시체는 누운 몸의 가운데
		hud.show_ring(_cam.unproject_position(center), _state.search_ratio)
	else:
		hud.show_ring(null, -1.0)
	# 체력 막대: 플레이어는 늘, 적은 맞은 뒤부터. 보이는 적은 상태(의심·발견·재장전)를 머리 위에 표시
	var bars := [{"id": -1, "pos": _cam.unproject_position(_player.position + Vector3(0, HEAD_HEIGHT, 0)), "ratio": sim.player.hp / float(sim.rules.player.hp)}]
	for k in _enemies.size():
		var e: Dictionary = sim.enemies[k]
		if _fallen.get(k, 0.0) > 0.0 and _on_view(e.pos):
			_fallen[k] -= dt
			bars.append({"id": k, "pos": _cam.unproject_position(_at(e.pos, HEAD_HEIGHT)), "ratio": 0.0})
		if not e.seen:
			continue
		var mark: String = "reload" if e.reload_left > 0.0 else {"search": "?", "attack": "!"}.get(e.state, "")
		var lines: Array = sim.db.enemies[e.id].get("callouts", {}).get(e.say, []) if e.say_t > 0.0 else []
		if e.hp < e.hp_max or mark != "" or not lines.is_empty():
			bars.append({"id": k, "pos": _cam.unproject_position(_enemies[k].position + Vector3(0, HEAD_HEIGHT, 0)),
				"ratio": e.hp / e.hp_max if e.hp < e.hp_max else -1.0, "mark": mark, "say": "" if lines.is_empty() else lines[k % lines.size()]})
	hud.show_health_bars(bars)
	_fx.draw_bullets(sim.bullets, func(p: Vector2): return Senses.can_see(sim, p))
	_fx.draw_throws(sim.throws.filter(func(g): return _on_view(g.pos)))
	_fx.draw_smokes(sim.smokes.filter(func(s): return _on_view(s.pos)))
	for f in sim.layout.size.y / sim.rows:  # 바닥 자국: 지하에서는 땅 위의 것을 모두 뺀다
		_cam.set_cull_mask_value(f + 2, story >= f and _ride < 0)
	var outside := story >= 0 and _ride < 0
	_surface.visible = outside
	_env.background_color = SKY if outside else VOID
	_fx.follow_weather(sim.flat(sim.player.pos) + _lead, not hud.practice and sim.time_left <= RaidHud.STORM_SEC, outside)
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
	var exit: Vector2 = _state.get("extract_vec", Vector2.ZERO)
	var exit_seen := exit.length() < 30.0 and view.has_point(_screen((sim.flat(sim.player.pos) if story >= 0 else sim.player.pos) + exit))  # 멀면 카메라 뒤로 넘어가 좌표를 믿을 수 없다
	hud.fx.set_exit(Vector2.ZERO if exit_seen else exit.normalized().rotated(CAMERA_YAW), ("출구 %dm" if hud.practice else ("탈출 %dm" if story >= 0 else "계단 %dm")) % int(exit.length()))


## 보이는 영역을 mask 뷰포트에 흰 다각형으로 그린다. 바닥의 안개 판이 이것을 흐리게 읽는다.
func _update_fog(dt: float, story: int) -> void:
	var scale := FOG_MASK_PX / _fog_span
	var origin := ((sim.flat(sim.player.pos) - Vector2.ONE * _fog_span / 2.0) * scale).floor() / scale  # 픽셀에 맞춰 옮겨야 경계가 떨리지 않는다
	var lift: Vector2 = origin + sim.player.pos - sim.flat(sim.player.pos)
	var pts := Senses.vision_polygon(sim)
	for i in pts.size():
		pts[i] = (pts[i] - lift) * scale
	_fog_fan.center = (sim.player.pos - lift) * scale
	_fog_fan.pts = pts
	_fog_fan.queue_redraw()
	_ground_fog.visible = _ride < 0  # 움직이는 엘리베이터는 칸 전체가 보인다
	_ground_fog.position.y = minf(story, 0) * RaidBlocks.STORY + 0.03  # 지하에서는 지하 바닥에 깐다
	_ground_fog.material_override.set_shader_parameter("origin", origin if story <= 0 else Vector2(-1000, -1000))  # 위층에 있으면 땅은 모두 시야 밖
	var m: ShaderMaterial = _upper_fog.material_override
	m.set_shader_parameter("origin", origin)
	var dark: float = move_toward(m.get_shader_parameter("darkness"), UPPER_DARK if story > 0 else 0.0, dt * UPPER_DARK / RaidBlocks.FADE_SEC)
	m.set_shader_parameter("darkness", dark)
	_upper_fog.visible = dark > 0.0 and _ride < 0
	if story > 0:
		_upper_fog.position.y = story * RaidBlocks.STORY + 0.2  # 옆 건물의 지붕보다 위
	_blocks.mat.set_shader_parameter("origin", origin)
	_blocks.mat.set_shader_parameter("darkness", 0.0 if _ride >= 0 else dark if story > 0 else FOG_DARK)
	_blocks.mat.set_shader_parameter("fog_y", (_upper_fog if story > 0 else _ground_fog).position.y)


## 지도 좌표 -> 월드. 위층은 격자에서 rows줄씩 아래에 있지만 화면에서는 1층 바로 위에 놓인다. y는 그 자리 바닥에서의 높이
func _at(p: Vector2, y := 0.0) -> Vector3:
	var f := sim.flat(p)
	return Vector3(f.x, _blocks.height(p) + y, f.y)


## 벽을 깎아 보여 줄 자리 (RaidBlocks.update의 show)
func _hole(p: Vector2, radius: float) -> Vector4:
	var at := _at(p, 1.0)
	return Vector4(at.x, at.y, at.z, radius)


## 내가 있는 층이거나 그 아래인지 (위층의 물건은 그리지 않는다. 지상에서는 지하의 것도). 엘리베이터로 움직이는 동안에는 그 안만
func _on_view(p: Vector2) -> bool:
	if _ride >= 0:
		return Lift.inside(sim, sim.lifts[_ride], p)
	return sim.floor_of(p) <= sim.floor_of(sim.player.pos) and not sim.apart(p, sim.player.pos)


func _screen(p: Vector2) -> Vector2:
	return _cam.unproject_position(_at(p, AIM_HEIGHT))


## 사격각의 점: 닿은 곳이 계단이어도 위아래로 꺾이지 않게 내 총 높이의 평면에 놓는다
func _gun_level(p: Vector2) -> Vector2:
	var off: Vector2 = p - sim.player.pos
	return _cam.unproject_position(_at(sim.player.pos, AIM_HEIGHT) + Vector3(off.x, 0, off.y))


## 보이지 않는 적의 소리: 캐릭터 둘레에 그 방향을 띄운다. 가까울수록, 큰 소리일수록 선명하다
func _hear(e: Dictionary) -> void:
	var off := sim.flat(e.at) - sim.flat(sim.player.pos)
	if off.length() < 1.0:  # 바로 위아래층: 방향이 없다 (바닥 파형의 ▲▼가 알려 준다)
		return
	off = off.normalized()  # 바닥의 한 직선은 화면에서도 한 직선이라, 가까운 점으로 재도 방향이 같다. 먼 점은 카메라 뒤로 넘어간다
	var to := _cam.unproject_position(_player.position + Vector3(off.x, 0, off.y)) - _cam.unproject_position(_player.position)
	hud.fx.sound(to.angle(), e.volume * sqrt(sim.rules.noise[e.kind] / float(sim.rules.noise.shot)))


## 카메라를 lead만큼 밀면 캐릭터는 화면에서 반대로 간다: 조작키 없는 안쪽(hud.stage)을 벗어나지 않을 만큼만 민다
func _on_stage(lead: Vector2) -> Vector2:
	var now := _cam.position
	var feet := _player.position
	_cam.position = feet + CAMERA_OFFSET.rotated(Vector3.UP, CAMERA_YAW)  # 밀지 않은 자리에서 잰다
	var p := _cam.unproject_position(feet - Vector3(lead.x, 0, lead.y))
	if not hud.stage.has_point(p):
		p = FxOverlay.edge_point(hud.stage, _cam.unproject_position(feet), p, 0.0)
		var at: Vector3 = Plane(Vector3.UP, feet.y).intersects_ray(_cam.project_ray_origin(p), _cam.project_ray_normal(p))
		lead = Vector2(feet.x - at.x, feet.z - at.z)
	_cam.position = now
	return lead


## 창을 새로 연다: 가운데는 물건을 누를 때까지 비워 둔다
func _open_bag() -> void:
	hud.window.sel = {}
	_show_window()


func _show_window(note := "") -> void:
	hud.show_window(sim.loadout, sim.crates[sim.opened].items if sim.opened >= 0 else null, note)


## r: 방금 한 일의 결과. 다룬 물건의 새 자리(sel)를 이어서 고르고, 칸이 밀렸을 수 있으면 고르기를 푼다
func _after_transfer(r: Dictionary) -> void:
	if r.ok:
		hud.window.sel = r.get("sel", hud.window.sel if hud.window.sel.get("src") == "slot" else {})
	hud.show_state(sim.hud(), sim.events)  # 획득 알림·배낭 칸 수
	sim.events.clear()
	_show_window(r.get("reason", ""))


func _place(node: Node3D, actor: Dictionary, dt: float, aim: bool) -> void:
	node.position = _at(actor.pos)
	node.rotation.y = atan2(actor.facing.x, actor.facing.y)  # 모델 앞면 = +Z
	_phase[node] = _phase.get(node, 0.0) + (dt * (15.0 if actor.get("sprinting", false) else 10.0) if actor.moving else 0.0)
	node.pose(_phase[node], 0.7 if actor.moving else 0.0, 1.0 if aim else 0.0)
	node.rotation.x = 0.6 if actor.get("roll_left", 0.0) > 0.0 else 0.0  # 구르기: 앞으로 숙인 자세


# ---------- 월드 만들기 ----------

func _build_world(db: Dictionary, player_skin: Texture2D) -> void:
	var L: Dictionary = sim.layout
	var ground := Vector2(L.size.x, sim.rows)  # 한 층의 크기
	var light: float = sim.cond.get("light", 1.0)
	var env := WorldEnvironment.new()
	_env = Environment.new()
	env.environment = _env
	_env.background_mode = Environment.BG_COLOR
	_env.background_color = SKY
	_env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	_env.ambient_light_color = Color(0.5, 0.5, 0.5) * light
	add_child(env)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-60, 30, 0)
	sun.light_energy = light
	add_child(sun)
	_cam = Camera3D.new()
	_cam.fov = CAMERA_FOV
	_cam.rotation = Vector3(-atan2(CAMERA_OFFSET.y, CAMERA_OFFSET.z), CAMERA_YAW, 0)
	add_child(_cam)

	add_child(_surface)
	_blocks = RaidBlocks.new()
	add_child(_blocks)
	_blocks.setup(L, sim.doors, sim.lifts)
	_grass()

	var zone := CylinderMesh.new()
	zone.top_radius = float(db.rules.extract_radius)
	zone.bottom_radius = zone.top_radius
	zone.height = 0.02
	for c in L.extracts:
		_add_mesh(zone, _mat(Color(1, 1, 1, 0.25), true), Vector3(c.x + 0.5, 0.02, c.y + 0.5), _surface).add_child(Style.world_sign("출구" if hud.practice else "탈출", Vector3(0, 0.6, 0)))

	var mask := SubViewport.new()
	mask.size = Vector2i(FOG_MASK_PX, FOG_MASK_PX)
	_fog_span = 2.0 * (float(db.rules.vision.range) + FOG_EDGE)
	mask.disable_3d = true
	mask.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	add_child(mask)
	var black := ColorRect.new()
	black.color = Color.BLACK
	black.size = Vector2(mask.size)
	mask.add_child(black)
	_fog_fan = FogFan.new()
	mask.add_child(_fog_fan)
	_blocks.mat.set_shader_parameter("mask", mask.get_texture())
	_blocks.mat.set_shader_parameter("span", _fog_span)
	var fog_mesh := PlaneMesh.new()
	fog_mesh.size = ground
	for upper in [false, true]:
		var fog_mat := ShaderMaterial.new()
		fog_mat.shader = preload("res://scenes/raid/vision_fog.gdshader")
		fog_mat.set_shader_parameter("mask", mask.get_texture())
		fog_mat.set_shader_parameter("span", _fog_span)
		fog_mat.set_shader_parameter("darkness", FOG_DARK)
		var fog := _add_mesh(fog_mesh, fog_mat, Vector3(ground.x / 2.0, 0.03, ground.y / 2.0))
		if upper:
			fog_mat.set_shader_parameter("darkness", 0.0)
			_upper_fog = fog
		else:
			_ground_fog = fog

	_pile_mesh.size = Vector3(0.5, 0.2, 0.5)
	_fx = RaidFx.new()
	add_child(_fx)
	_fx.place = _at
	_fx.story = sim.floor_of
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
