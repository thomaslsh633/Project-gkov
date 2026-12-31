## 부트 씬 = 조립 지점(composition root)이자 화면 전환 담당.
## 시작 화면 → (로딩) → 거점·은신처 화면 → (로딩) → 레이드 → 결과 화면 → 거점. 거점의 메인 메뉴 문으로 시작 화면.
## 데이터를 읽고 검증한 뒤 Game에 주입한다. 각 화면은 서로를 모르고, 여기서만 이어진다.
extends Node

const DataRegistry = preload("res://systems/data_registry.gd")
const GameState = preload("res://systems/game_state.gd")
const Title = preload("res://scenes/title/title.gd")
const Hideout = preload("res://scenes/hideout/hideout.gd")
const HideoutLogic = preload("res://scenes/hideout/hideout_logic.gd")
const Raid = preload("res://scenes/raid/raid.gd")
const Base = preload("res://scenes/base/base.gd")
const LoadingScreen = preload("res://scenes/ui/loading_screen.gd")
const ResultScreen = preload("res://scenes/ui/result_screen.gd")
const RaidRules = preload("res://core/raid_rules.gd")
const Weather = preload("res://core/weather.gd")
const Quests = preload("res://core/quests.gd")
const Facilities = preload("res://core/facilities.gd")
const Skills = preload("res://core/skills.gd")
const PLAYER_SKIN := "player"
const OLD_SAVE := "user://save.json"  # 슬롯 이전의 세이브: 1번 슬롯으로 옮긴다
const LOW_SCALE := 0.75  # 저사양 모드의 3D 해상도 배율

var _db: Dictionary
var _skin: Texture2D
var _slot := 1
var _title: Control
var _hideout: Control
var _base: Node3D
var _built := []  # 지금 거점을 지을 때의 _base_key


func _ready() -> void:
	var loaded := DataRegistry.load_db("res://data")
	if not loaded.errors.is_empty():
		var l := Label.new()
		l.position = Vector2(24, 24)
		l.text = "데이터 오류\n" + "\n".join(loaded.errors)
		add_child(l)
		for err in loaded.errors:
			push_error(err)
		return
	_db = loaded.db
	_skin = load(DataRegistry.SKIN_PATH % PLAYER_SKIN)
	if FileAccess.file_exists(OLD_SAVE) and not FileAccess.file_exists(GameState.slot_path(1)):
		DirAccess.rename_absolute(OLD_SAVE, GameState.slot_path(1))
	Game.load_settings(_db, "user://settings.json")
	Game.profile_changed.connect(_update_badges)
	_video(false)
	_show_title()


## 프레임과 3D 해상도: 메뉴는 늘 30프레임(발열·배터리), 걸어 다니는 동안(레이드·거점)은 설정대로. 저사양이면 3D를 작게 그려 늘린다
func _video(walking: bool) -> void:
	Engine.max_fps = 60 if walking and Game.settings.fps60 else 30
	get_viewport().scaling_3d_scale = LOW_SCALE if Game.settings.fx_low else 1.0


func _show_title() -> void:
	_title = Title.new()
	add_child(_title)
	_title.bind(Game, _db, _slot)
	_title.start_requested.connect(_start_game)


func _start_game(slot: int, fresh: bool) -> void:
	_slot = slot
	if fresh:
		GameState.delete_slot(GameState.slot_path(slot))
	await _loading("불러오는 중", func():
		_title.queue_free()
		Game.setup(_db, GameState.slot_path(slot))
		_hideout = Hideout.new()
		add_child(_hideout)
		_hideout.bind(Game, _db, _skin)
		_hideout.hide()
		_hideout.raid_requested.connect(_start_raid)
		_hideout.closed.connect(_resume_base)
		_enter_base())
	if not Game.notices.is_empty():  # 세이브 복구 알림 등은 은신처 화면에서 보여 준다
		_open_page("gear")


func _back_to_title() -> void:
	_video(false)
	_base.queue_free()
	_hideout.queue_free()
	_show_title()


## 거점은 레이드마다 새로 짓는다 (카메라가 겹치지 않게 레이드 동안은 없앤다). was: 이어받을 내 자리 (Base.build)
func _enter_base(was := {}) -> void:
	_video(true)
	_built = _base_key()
	_base = Base.new()
	add_child(_base)
	move_child(_base, 0)  # 은신처 화면이 위에 그려지게
	_base.build(Game.db, _skin, Game.settings, Game.profile, _built[1], was)
	_base.station_opened.connect(func(page: String):
		if page == "title":
			_back_to_title()
		else:
			_open_page(page))
	_base.finished.connect(func(_outcome: String, _loadout: Dictionary):  # 사격장에서 자기 수류탄에 쓰러졌다
		_base.queue_free()
		_enter_base())
	_update_badges()


func _open_page(page: String) -> void:
	_video(false)
	_base.active = false
	_hideout.open_page(page)


## 시설 화면을 닫았다. 스킬이나 함께 다닐 동료가 바뀌었으면 선 자리에서 거점을 새로 짓는다
func _resume_base() -> void:
	if _built == _base_key():
		_video(true)
		_base.active = true
		return
	_base.queue_free()
	_enter_base(_base.sim.player)


## 거점의 규칙과 사람을 정하는 것: 연 스킬, 데리고 다닐 동료의 id (없거나 쉬는 중이면 "")
func _base_key() -> Array:
	var mate: String = Game.profile.ally.id
	return [Game.profile.skills.duplicate(true), mate if RaidRules.ally_lack(Game.profile, _db, mate) == "" else ""]


## 거점의 시각·날씨와 이름표 배지: 받을 의뢰 보상, 지금 할 수 있는 시설 업그레이드와 스킬
func _update_badges(_p = null) -> void:
	if not is_instance_valid(_base):
		return
	_base.profile = Game.profile
	_base.hud.condition = "%02d시 · %s" % [int(Game.profile.sky.hour), Weather.condition(_db, Game.profile.sky).name]
	var ready := Quests.ready_count(Game.profile, _db)
	_base.set_badge("quests", "보상 %d" % ready if ready > 0 else "")
	var can: int = _db.facilities.keys().filter(func(id):
		var next = Facilities.next_level(Game.profile, _db, id)
		return next != null and Facilities.lack(Game.profile, _db, next) == "").size()
	_base.set_badge("facilities", "가능 %d" % can if can > 0 else "")
	var skills := Skills.all(_db).filter(func(n): return Skills.lack(Game.profile, _db, n) == "").size()
	var rest := int(Game.profile.ally.rest)
	_base.set_badge("ally", "%d판 쉬는 중" % rest if rest > 0 else "")
	_base.set_badge("skills", "가능 %d" % skills if skills > 0 else "")


func _start_raid(map_id: String, loadout: Dictionary, before: Dictionary) -> void:
	var raid := Raid.new()
	await _loading("출격 준비", func():
		_video(true)
		_hideout.hide()
		_base.queue_free()
		add_child(raid)
		raid.start(Game.db, map_id, loadout, _skin, randi(), Game.settings, {}, Weather.condition(_db, Game.profile.sky)))
	raid.finished.connect(func(outcome: String, final_loadout: Dictionary):
		var stats := {
			"map": _db.maps[map_id].name,
			"time_sec": float(_db.maps[map_id].time_limit_sec) - maxf(0.0, raid.sim.time_left),
			"kills": raid.sim.enemies.filter(func(e): return e.hp <= 0.0).size(),
		}
		if final_loadout.has("ally"):
			stats.ally = "%s · %s" % [_db.allies[final_loadout.ally].name, "무사" if final_loadout.ally_rest == 0 else "%d판 쉼" % final_loadout.ally_rest]
			if not final_loadout.ally_loot.is_empty():
				stats.ally += " · 짐 %d개" % final_loadout.ally_loot.size()
		var kills := {}
		for e in raid.sim.enemies:
			if e.hp <= 0.0:
				kills[e.id] = kills.get(e.id, 0) + 1
		var r := Game.finish_raid(outcome, final_loadout, {"map": map_id, "kills": kills})
		await _loading("귀환 중", func():
			raid.queue_free()
			_enter_base())
		if not r.ok:
			_hideout.toast(r.reason)
			return
		_video(false)
		_base.active = false
		var result := ResultScreen.new()
		add_child(result)
		result.setup(_db, outcome, HideoutLogic.raid_summary(before, Game.profile, _db, final_loadout.get("ally_loot", [])), stats)
		result.closed.connect(_resume_base))


func _loading(title: String, work: Callable) -> void:
	var l := LoadingScreen.new()
	add_child(l)
	await l.run(title, work)
