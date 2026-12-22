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
const PLAYER_SKIN := "res://skins/player.png"
const OLD_SAVE := "user://save.json"  # 슬롯 이전의 세이브: 1번 슬롯으로 옮긴다

var _db: Dictionary
var _skin: Texture2D
var _slot := 1
var _title: Control
var _hideout: Control
var _base: Node3D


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
	_skin = load(PLAYER_SKIN)
	if FileAccess.file_exists(OLD_SAVE) and not FileAccess.file_exists(GameState.slot_path(1)):
		DirAccess.rename_absolute(OLD_SAVE, GameState.slot_path(1))
	Game.load_settings(_db, "user://settings.json")
	_show_title()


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
		_hideout.closed.connect(func(): _base.active = true)
		_enter_base())
	if not Game.notices.is_empty():  # 세이브 복구 알림 등은 은신처 화면에서 보여 준다
		_base.active = false
		_hideout.open_page("gear")


func _back_to_title() -> void:
	_base.queue_free()
	_hideout.queue_free()
	_show_title()


## 거점은 레이드마다 새로 짓는다 (카메라가 겹치지 않게 레이드 동안은 없앤다)
func _enter_base() -> void:
	_base = Base.new()
	add_child(_base)
	move_child(_base, 0)  # 은신처 화면이 위에 그려지게
	_base.build(_db, _skin)
	_base.station_opened.connect(func(page: String):
		if page == "title":
			_back_to_title()
			return
		_base.active = false
		_hideout.open_page(page))


func _start_raid(map_id: String, loadout: Dictionary, before: Dictionary) -> void:
	var raid := Raid.new()
	await _loading("출격 준비", func():
		_hideout.hide()
		_base.queue_free()
		add_child(raid)
		raid.start(_db, map_id, loadout, _skin, randi(), Game.settings.difficulty))
	raid.finished.connect(func(outcome: String, final_loadout: Dictionary):
		var stats := {
			"map": _db.maps[map_id].name,
			"time_sec": float(_db.maps[map_id].time_limit_sec) - maxf(0.0, raid.sim.time_left),
			"kills": raid.sim.enemies.filter(func(e): return e.hp <= 0.0).size(),
		}
		var r := Game.finish_raid(outcome, final_loadout)
		await _loading("귀환 중", func():
			raid.queue_free()
			_enter_base())
		if not r.ok:
			_hideout.toast(r.reason)
			return
		_base.active = false
		var result := ResultScreen.new()
		add_child(result)
		result.setup(_db, outcome, HideoutLogic.raid_summary(before, Game.profile, _db), stats)
		result.closed.connect(func(): _base.active = true))


func _loading(title: String, work: Callable) -> void:
	var l := LoadingScreen.new()
	add_child(l)
	await l.run(title, work)
