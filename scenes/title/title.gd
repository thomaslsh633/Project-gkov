## 시작 화면: 새 게임/계속하기, 세이브 슬롯, 설정(화면·조작, 난이도, 조작키), 게임 종료.
## 세이브를 직접 불러오지 않고 start_requested로 알린다 (main이 Game을 슬롯에 연결한다).
extends Control

signal start_requested(slot: int, fresh: bool)  # fresh = 슬롯을 지우고 새로 시작

const Style = preload("res://scenes/ui/ui_style.gd")
const GameState = preload("res://systems/game_state.gd")
const RaidRules = preload("res://core/raid_rules.gd")
const Progress = preload("res://core/progress.gd")
const ControlsEditor = preload("res://scenes/title/controls_editor.gd")

const SLOTS := 3
const BUTTON_W := 420.0

var game: Node
var db: Dictionary
var slot := 1

var _menu: VBoxContainer
var _info: Label
var _overlay: Control
var _up := Callable()  # Android 뒤로 가기로 돌아갈 곳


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
	return "  레벨 %d · 크레딧 %d · 출격 %d회 (생환 %d)" % [Progress.level(p, db), int(p.credits), int(p.stats.raids), int(p.stats.extracted)]


func _button(text: String, font: int, height: float, on_press: Callable) -> Button:
	var b := Button.new()
	b.text = text
	b.alignment = HORIZONTAL_ALIGNMENT_LEFT
	b.custom_minimum_size = Vector2(BUTTON_W, height)
	b.add_theme_font_size_override("font_size", font)
	b.pressed.connect(on_press)
	_menu.add_child(b)
	return b


# ---------- 설정: 큰 분류 → 세부 창 ----------

const OPTIONS := [["vibration", "진동"], ["screen_shake", "화면 흔들림"], ["damage_numbers", "데미지 숫자"],
	["fps60", "레이드 60프레임"], ["fx_low", "저사양 모드"]]
const CUSTOM_NAMES := {"enemy_count": "적의 수", "enemy_hp": "적의 체력", "enemy_damage": "적의 피해", "enemy_vision": "적의 시야",
	"enemy_hearing": "적의 청력", "enemy_reaction": "적 반응 시간", "enemy_spread": "적 탄 퍼짐", "enemy_bullet_speed": "적 총알 속도"}
const CUSTOM_STEP := 0.1

func _settings() -> void:
	var box := _modal("설정", _close)
	var m := Style.safe_margins(self)
	var scroll := ScrollContainer.new()
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.custom_minimum_size = Vector2(760, minf(540.0, get_viewport_rect().size.y - m.top - m.bottom - 140.0))  # 140 = 제목과 닫기
	box.add_child(scroll)
	var list := VBoxContainer.new()
	list.add_theme_constant_override("separation", 12)
	list.size_flags_horizontal = SIZE_EXPAND_FILL
	scroll.add_child(list)
	_category(list, "화면 · 조작", "진동, 화면 흔들림, 데미지 숫자\n프레임, 저사양 모드", _settings_screen)
	_category(list, "난이도", "지금 : %s" % db.difficulty[game.settings.difficulty].name, _settings_difficulty)
	_category(list, "조작키", "위치와 크기, 추가와 삭제\n왼손 모드", _settings_controls)
	_close_button(box, "닫기", _close)


## 큰 분류 버튼: 가운데 이름, 아래에 들어 있는 것
func _category(list: Control, title: String, text: String, open: Callable) -> void:
	var b := Button.new()
	b.text = title
	b.custom_minimum_size = Vector2(0, 190)
	b.add_theme_font_size_override("font_size", 32)
	b.pressed.connect(open)
	b.mouse_filter = MOUSE_FILTER_PASS  # 버튼 위에서 끌어도 목록이 스크롤되게
	list.add_child(b)
	var l := Style.label(text, 16, Style.DIM)
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	b.add_child(l)
	l.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	l.set_anchor_and_offset(SIDE_TOP, 0.66, 0)


func _settings_screen() -> void:
	var box := _modal("화면 · 조작", _settings)
	var grid := _grid2(box)
	for o in OPTIONS:
		var key: String = o[0]
		var t := CheckButton.new()
		t.text = o[1]
		t.button_pressed = game.settings[key]
		t.custom_minimum_size = Vector2(0, 64)
		t.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		t.toggled.connect(func(on: bool): game.set_option(key, on))
		grid.add_child(t)
	var note := Style.label("저사양: 그림자를 끄고 3D 해상도와 효과를 낮춥니다. 메뉴와 거점은 늘 30프레임입니다.", 14, Style.DIM)
	note.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	box.add_child(note)
	_close_button(box, "‹  뒤로", _settings)


func _settings_difficulty() -> void:
	var box := _modal("난이도", _settings)
	box.add_child(Style.label("다음 출격부터 적용됩니다.", 15, Style.DIM))
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 8)
	box.add_child(row)
	var detail := VBoxContainer.new()
	detail.custom_minimum_size.y = 232  # 난이도를 바꿔도 창 크기가 그대로이게
	box.add_child(detail)
	var group := ButtonGroup.new()
	for id in db.difficulty:
		var b := Button.new()
		b.toggle_mode = true
		b.button_group = group
		b.text = db.difficulty[id].name
		b.custom_minimum_size = Vector2(150, 64)
		b.size_flags_horizontal = SIZE_EXPAND_FILL
		b.button_pressed = id == game.settings.difficulty
		b.pressed.connect(func():
			game.set_difficulty(id)
			_show_difficulty(detail, id))
		row.add_child(b)
	_show_difficulty(detail, game.settings.difficulty)
	_close_button(box, "‹  뒤로", _settings)


func _settings_controls() -> void:
	_close()
	var editor := ControlsEditor.new()
	_overlay = editor
	add_child(editor)
	editor.bind(game)
	editor.closed.connect(_settings)


func _grid2(parent: Control) -> GridContainer:
	var grid := GridContainer.new()
	grid.columns = 2
	grid.add_theme_constant_override("h_separation", 16)
	grid.add_theme_constant_override("v_separation", 8)
	parent.add_child(grid)
	return grid


## 고른 난이도의 설명. 직접 설정(limits가 있는 난이도)이면 배율마다 [−] 값 [+]
func _show_difficulty(box: Control, id: String) -> void:
	for c in box.get_children():
		box.remove_child(c)
		c.queue_free()
	if not db.difficulty[id].has("limits"):
		var desc := Style.label(_difficulty_text(id), 16)
		desc.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		box.add_child(desc)
		return
	var grid := _grid2(box)
	for key in db.difficulty[id].limits:
		_stepper(grid, key)


func _stepper(parent: Control, key: String) -> void:
	var row := HBoxContainer.new()
	row.size_flags_horizontal = SIZE_EXPAND_FILL
	parent.add_child(row)
	var caption := Style.label(CUSTOM_NAMES[key], 16)
	caption.size_flags_horizontal = SIZE_EXPAND_FILL
	row.add_child(caption)
	var value := Style.label("", 17)
	value.custom_minimum_size.x = 54
	value.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	var refresh := func(): value.text = "%d%%" % roundi(RaidRules.difficulty(db, game.settings)[key] * 100.0)
	for step in [-CUSTOM_STEP, CUSTOM_STEP]:
		var b := Button.new()
		b.text = "−" if step < 0.0 else "+"
		b.custom_minimum_size = Vector2(52, 50)
		b.pressed.connect(func():
			game.set_custom(key, snappedf(RaidRules.difficulty(db, game.settings)[key] + step, CUSTOM_STEP))
			refresh.call())
		row.add_child(b)
		if step < 0.0:
			row.add_child(value)
	refresh.call()


func _difficulty_text(id: String) -> String:
	var d: Dictionary = db.difficulty[id]
	return "%s\n적의 피해 %d%% · 적의 체력 %d%% · 적의 수 %d%%\n적의 시야 %d%% · 반응 속도 %d%% · 적 총알 속도 %d%%" % [
		d.desc, roundi(d.enemy_damage * 100), roundi(d.enemy_hp * 100), roundi(d.enemy_count * 100),
		roundi(d.enemy_vision * 100), roundi(100.0 / float(d.enemy_reaction)), roundi(d.enemy_bullet_speed * 100)]


# ---------- 창 ----------

func _confirm(text: String, ok_text: String, on_ok: Callable) -> void:
	var box := _modal("확인", _close)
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


func _close_button(box: VBoxContainer, text: String, on_press: Callable) -> void:
	var b := Button.new()
	b.text = text
	b.custom_minimum_size = Vector2(0, 56)
	b.pressed.connect(on_press)
	box.add_child(b)


func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_GO_BACK_REQUEST and _up.is_valid():
		_up.call_deferred()


func _close() -> void:
	_up = Callable()
	if _overlay:
		remove_child(_overlay)
		_overlay.queue_free()
		_overlay = null


func _modal(title: String, up: Callable) -> VBoxContainer:
	_close()
	_up = up
	_overlay = ColorRect.new()
	_overlay.color = Color(0.04, 0.04, 0.04)  # 불투명: 반투명 창 뒤로 큰 메뉴 글자가 비치면 읽기 어렵다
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
