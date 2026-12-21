## 부트 씬 = 조립 지점(composition root).
## 데이터를 읽고 검증한 뒤 Game에 주입하고, 화면에 필요한 것만 연결한다.
## 지금은 은신처 대신 캐릭터 프리뷰(드래그 회전)와 프로필 요약을 보여 준다.
extends Node3D

const DataRegistry = preload("res://systems/data_registry.gd")
const BlockCharacter = preload("res://scenes/actors/block_character.gd")
const PLAYER_SKIN := "res://skins/player.png"

var _character: Node3D
var _label: Label
var _phase := 0.0


func _ready() -> void:
	_label = Label.new()
	_label.position = Vector2(24, 24)
	_label.add_theme_font_size_override("font_size", 22)
	var ui := CanvasLayer.new()
	ui.add_child(_label)
	add_child(ui)

	var loaded := DataRegistry.load_db("res://data")
	if not loaded.errors.is_empty():
		_label.text = "데이터 오류\n" + "\n".join(loaded.errors)
		for err in loaded.errors:
			push_error(err)
		return

	Game.profile_changed.connect(_on_profile_changed)
	Game.setup(loaded.db, "user://save.json")
	_build_preview(loaded.db.rig)


func _build_preview(rig: Dictionary) -> void:
	var env := WorldEnvironment.new()
	env.environment = Environment.new()
	env.environment.background_mode = Environment.BG_COLOR
	env.environment.background_color = Color("#0D1218")
	env.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.environment.ambient_light_color = Color(0.55, 0.6, 0.7)
	add_child(env)

	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-50, 35, 0)
	add_child(sun)

	var cam := Camera3D.new()
	cam.position = Vector3(0, 1.5, 3.4)
	add_child(cam)
	cam.look_at(Vector3(0, 0.9, 0))

	_character = BlockCharacter.new()
	add_child(_character)
	_character.build(rig, load(PLAYER_SKIN))
	_character.rotation_degrees.y = 25


func _process(delta: float) -> void:
	if _character:
		_phase += delta * 6.0
		_character.pose(_phase, 0.6, 0.0)


func _unhandled_input(event: InputEvent) -> void:
	if _character and (event is InputEventScreenDrag or (event is InputEventMouseMotion and event.button_mask & MOUSE_BUTTON_MASK_LEFT)):
		_character.rotation.y += event.relative.x * 0.01


func _on_profile_changed(profile: Dictionary) -> void:
	var lines := PackedStringArray([
		"크레딧  %d" % profile.credits,
		"창고  %d / %d칸" % [profile.stash.size(), Game.db.rules.stash_slots],
		"레이드  %d회 (탈출 %d · 사망 %d)" % [profile.stats.raids, profile.stats.extracted, profile.stats.died],
	])
	lines.append_array(Game.notices)
	_label.text = "\n".join(lines)
