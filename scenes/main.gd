## 부트 씬 = 조립 지점(composition root)이자 화면 전환 담당.
## 데이터를 읽고 검증한 뒤 Game에 주입한다. 은신처와 레이드는 서로를 모르고, 여기서만 이어진다.
extends Node

const DataRegistry = preload("res://systems/data_registry.gd")
const Hideout = preload("res://scenes/hideout/hideout.gd")
const HideoutLogic = preload("res://scenes/hideout/hideout_logic.gd")
const Raid = preload("res://scenes/raid/raid.gd")
const Base = preload("res://scenes/base/base.gd")
const PLAYER_SKIN := "res://skins/player.png"

var _db: Dictionary
var _skin: Texture2D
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
	Game.setup(_db, "user://save.json")
	_hideout = Hideout.new()
	add_child(_hideout)
	_hideout.bind(Game, _db, _skin)
	_hideout.hide()
	_hideout.raid_requested.connect(_start_raid)
	_hideout.closed.connect(func(): _base.active = true)
	_enter_base()
	if not Game.notices.is_empty():  # 세이브 복구 알림 등은 은신처 화면에서 보여 준다
		_base.active = false
		_hideout.open_page("gear")


## 거점은 레이드마다 새로 짓는다 (카메라가 겹치지 않게 레이드 동안은 없앤다)
func _enter_base() -> void:
	_base = Base.new()
	add_child(_base)
	move_child(_base, 0)  # 은신처 화면이 위에 그려지게
	_base.build(_db, _skin)
	_base.station_opened.connect(func(page: String):
		_base.active = false
		_hideout.open_page(page))


func _start_raid(map_id: String, loadout: Dictionary, before: Dictionary) -> void:
	_hideout.hide()
	_base.queue_free()
	var raid := Raid.new()
	add_child(raid)
	raid.start(_db, map_id, loadout, _skin, randi(), Game.profile.difficulty)
	raid.finished.connect(func(outcome: String, final_loadout: Dictionary):
		raid.queue_free()
		var r := Game.finish_raid(outcome, final_loadout)
		_enter_base()
		_base.active = false
		_hideout.show()
		if r.ok:
			_hideout.show_result(outcome, HideoutLogic.raid_summary(before, Game.profile, _db))
		else:
			_hideout.toast(r.reason)
	)
