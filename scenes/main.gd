## 부트 씬 = 조립 지점(composition root).
## 데이터를 읽고 검증한 뒤 Game에 주입하고, 화면에 필요한 것만 연결한다.
extends Node

const DataRegistry = preload("res://systems/data_registry.gd")
const Hideout = preload("res://scenes/hideout/hideout.gd")
const PLAYER_SKIN := "res://skins/player.png"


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
	Game.setup(loaded.db, "user://save.json")
	var hideout := Hideout.new()
	add_child(hideout)
	hideout.bind(Game, loaded.db, load(PLAYER_SKIN))
