## 시작 화면: 새 게임/계속하기, 세이브 슬롯, 설정(난이도), 게임 종료.
## 세이브를 직접 불러오지 않고 start_requested로 알린다 (main이 Game을 슬롯에 연결한다).
extends Control

signal start_requested(slot: int, fresh: bool)  # fresh = 슬롯을 지우고 새로 시작

const Style = preload("res://scenes/ui/ui_style.gd")
const GameState = preload("res://systems/game_state.gd")

const SLOTS := 3
const BUTTON_W := 420.0

var game: Node
var db: Dictionary
var slot := 1

var _menu: VBoxContainer
var _info: Label
var _overlay: Control


func bind(p_game: Node, p_db: Dictionary, p_slot: int) -> void:
	game = p_game
	db = p_db
	slot = p_slot
	theme = Style.make_theme()
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	var bg := ColorRect.new()
	bg.color = Style.BG
	add_child(bg)
	bg.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	var m := Style.safe_margins(self)
	var logo := Style.label("BLOCKFALL", 64)
	logo.position = Vector2(m.left + 64, m.top + 40)
	add_child(logo)
	add_child(_at(Style.label("블록 회수업자", 20, Style.DIM), Vector2(m.left + 68, m.top + 126)))
	_menu = VBoxContainer.new()
	_menu.add_theme_constant_override("separation", 12)
	_menu.position = Vector2(m.left + 64, m.top + 190)
	add_child(_menu)
	_build_menu()


func _build_menu() -> void:
	for c in _menu.get_children():
		_menu.remove_child(c)
		c.queue_free()
	var saved := GameState.peek(GameState.slot_path(slot), db)
	if saved.is_empty():
		_button("▶  새 게임", 30, 84, func(): start_requested.emit(slot, true))
	else:
		_button("▶  계속하기", 30, 84, func(): start_requested.emit(slot, false))
		_button("새 게임", 20, 56, func(): _confirm("슬롯 %d의 진행을 지우고 새로 시작할까요?" % slot, "새로 시작", func(): start_requested.emit(slot, true)))
	_button("세이브 슬롯 : %d" % slot, 20, 56, func():
		slot = slot % SLOTS + 1
		_build_menu())
	_info = Style.label(_slot_text(saved), 15, Style.DIM)
	_menu.add_child(_info)
	if not saved.is_empty():
		_button("세이브 삭제", 20, 56, func(): _confirm("슬롯 %d의 세이브를 지울까요? 되돌릴 수 없습니다." % slot, "삭제", func():
			GameState.delete_slot(GameState.slot_path(slot))
			_build_menu()))
	_button("설정", 20, 56, _settings)
	_button("게임 종료", 20, 56, func(): get_tree().quit())


func _slot_text(p: Dictionary) -> String:
	if p.is_empty():
		return "  비어 있음"
	return "  크레딧 %d · 출격 %d회 (생환 %d)" % [int(p.credits), int(p.stats.raids), int(p.stats.extracted)]


func _button(text: String, font: int, height: float, on_press: Callable) -> Button:
	var b := Button.new()
	b.text = text
	b.alignment = HORIZONTAL_ALIGNMENT_LEFT
	b.custom_minimum_size = Vector2(BUTTON_W, height)
	b.add_theme_font_size_override("font_size", font)
	b.pressed.connect(on_press)
	_menu.add_child(b)
	return b


# ---------- 설정: 난이도, 연출 ----------

const OPTIONS := [["vibration", "진동"], ["screen_shake", "화면 흔들림"], ["damage_numbers", "데미지 숫자"], ["fx_low", "효과 낮게 (저사양)"]]

func _settings() -> void:
	var box := _modal("설정")
	box.add_child(Style.label("난이도", 16, Style.DIM))
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 8)
	box.add_child(row)
	var desc := Style.label("", 16)
	desc.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	desc.custom_minimum_size = Vector2(0, 110)
	var group := ButtonGroup.new()
	for id in db.difficulty:
		var b := Button.new()
		b.toggle_mode = true
		b.button_group = group
		b.text = db.difficulty[id].name
		b.custom_minimum_size = Vector2(150, 64)
		b.button_pressed = id == game.settings.difficulty
		b.pressed.connect(func():
			game.set_difficulty(id)
			desc.text = _difficulty_text(id))
		row.add_child(b)
	desc.text = _difficulty_text(game.settings.difficulty)
	box.add_child(desc)
	box.add_child(Style.label("난이도는 다음 출격부터 적용됩니다.", 14, Style.DIM))
	box.add_child(Style.label("연출", 16, Style.DIM))
	var grid := GridContainer.new()
	grid.columns = 2
	grid.add_theme_constant_override("h_separation", 8)
	grid.add_theme_constant_override("v_separation", 8)
	box.add_child(grid)
	for o in OPTIONS:
		var key: String = o[0]
		var t := CheckButton.new()
		t.text = o[1]
		t.button_pressed = game.settings[key]
		t.custom_minimum_size = Vector2(300, 56)
		t.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		t.toggled.connect(func(on: bool): game.set_option(key, on))
		grid.add_child(t)
	_close_button(box, "확인")


func _difficulty_text(id: String) -> String:
	var d: Dictionary = db.difficulty[id]
	return "%s\n적의 피해 %d%% · 적의 체력 %d%% · 적의 수 %d%%\n적의 시야 %d%% · 반응 속도 %d%% · 적 총알 속도 %d%%" % [
		d.desc, roundi(d.enemy_damage * 100), roundi(d.enemy_hp * 100), roundi(d.enemy_count * 100),
		roundi(d.enemy_vision * 100), roundi(100.0 / float(d.enemy_reaction)), roundi(d.enemy_bullet_speed * 100)]


# ---------- 창 ----------

func _confirm(text: String, ok_text: String, on_ok: Callable) -> void:
	var box := _modal("확인")
	var l := Style.label(text, 18)
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	box.add_child(l)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 8)
	box.add_child(row)
	for spec in [["취소", Callable()], [ok_text, on_ok]]:
		var b := Button.new()
		b.text = spec[0]
		b.custom_minimum_size = Vector2(0, 56)
		b.size_flags_horizontal = SIZE_EXPAND_FILL
		var cb: Callable = spec[1]
		b.pressed.connect(func():
			_close()
			if cb.is_valid():
				cb.call())
		row.add_child(b)


func _close_button(box: VBoxContainer, text: String) -> void:
	var b := Button.new()
	b.text = text
	b.custom_minimum_size = Vector2(0, 56)
	b.pressed.connect(_close)
	box.add_child(b)


func _close() -> void:
	if _overlay:
		_overlay.queue_free()
		_overlay = null


func _modal(title: String) -> VBoxContainer:
	_close()
	_overlay = ColorRect.new()
	_overlay.color = Color(0, 0, 0, 0.7)
	add_child(_overlay)
	_overlay.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	var center := CenterContainer.new()
	_overlay.add_child(center)
	center.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	var panel := PanelContainer.new()
	panel.custom_minimum_size = Vector2(620, 0)
	center.add_child(panel)
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 12)
	panel.add_child(box)
	box.add_child(Style.label(title, 28))
	return box


func _at(c: Control, p: Vector2) -> Control:
	c.position = p
	return c
