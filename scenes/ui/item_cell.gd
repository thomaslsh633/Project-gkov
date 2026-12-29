## 아이템 한 칸: 짧은 이름, 수량, 내구도 막대, 레벨 점(오른쪽 위, 1레벨은 없음), 지정한 퀵슬롯 번호. 빈 칸도 같은 크기로 그린다.
## 누르기(pressed) 외에 두 번 누르기(double_tapped)와 길게 누르기(long_pressed)를 알린다.
extends Button

signal double_tapped
signal long_pressed

const Style = preload("res://scenes/ui/ui_style.gd")
const HideoutLogic = preload("res://scenes/hideout/hideout_logic.gd")
const Inventory = preload("res://core/inventory.gd")
const LONG_SEC := 0.5
const SLOP := 14.0  # 이만큼 움직이면 스크롤·끌기로 보고 길게 누르기를 취소
const DOUBLE_MS := 350

## 첫 번째 누름 뒤 화면이 다시 그려져 칸이 새로 만들어져도 두 번 누르기를 알아보도록, 마지막 누름은 칸 밖에 둔다
static var _last_ms := -100000
static var _last_at := Vector2.INF

## 길게 누르기가 이미 처리됐으면 true: 손을 뗄 때의 pressed는 무시해야 한다
var long_done := false
var _hold := -1.0
var _down_at := Vector2.ZERO
var _dots := 0  # 레벨 - 1


func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
		if event.pressed:
			long_done = false
			_down_at = event.position
			_hold = 0.0 if not disabled else -1.0
			set_process(_hold >= 0.0)
			var now := Time.get_ticks_msec()
			var again: bool = now - _last_ms < DOUBLE_MS and event.global_position.distance_to(_last_at) < SLOP * 2.0
			_last_ms = -100000 if again else now  # 세 번째 누름이 또 두 번 누르기가 되지 않게
			_last_at = event.global_position
			if (event.double_click or again) and not disabled:
				double_tapped.emit()
		else:
			_hold = -1.0
	elif event is InputEventMouseMotion and _hold >= 0.0 and event.position.distance_to(_down_at) > SLOP:
		_hold = -1.0


## 목록을 끄는 동안에는 칸이 손가락을 따라가 움직인 거리로는 알 수 없다: 스크롤이 시작되면 길게 누르기를 그만둔다
func _notification(what: int) -> void:
	if what == NOTIFICATION_SCROLL_BEGIN:
		_hold = -1.0


func _process(dt: float) -> void:
	if _hold < 0.0:
		set_process(false)
		return
	_hold += dt
	if _hold >= LONG_SEC:
		_hold = -1.0
		long_done = true
		long_pressed.emit()


func _draw() -> void:
	for i in _dots:
		draw_rect(Rect2(Style.CELL_SIZE - 9, 6 + i * 7, 4, 4), Color(1, 1, 1, 0.45 + 0.13 * _dots))


## stack이 null이면 빈 칸. hint는 빈 슬롯에 흐리게 보일 글자(예: "주무기"). quick은 Loadout.quick
func setup(stack, db: Dictionary, selected: bool, hint := "", quick := []) -> void:
	set_process(false)
	custom_minimum_size = Vector2(Style.CELL_SIZE, Style.CELL_SIZE)
	toggle_mode = true
	button_pressed = selected
	disabled = stack == null
	clip_text = true
	for c in get_children():
		c.queue_free()
	_dots = 0 if stack == null else int(db.items[stack.id].rarity) - 1
	queue_redraw()
	if stack == null:
		add_theme_stylebox_override("disabled", Style.box(Color(1, 1, 1, 0.03), Style.LINE, 1, 4))
		if hint != "":
			_corner(hint, 12, Style.DIM, PRESET_CENTER)
		return
	var def: Dictionary = db.items[stack.id]
	var bg := Color(Style.CELL, Style.CELL.a + 0.02 * _dots)  # 레벨이 높을수록 조금 밝게
	add_theme_stylebox_override("normal", Style.box(bg, Style.LINE, 1, 4))
	add_theme_stylebox_override("hover", Style.box(bg * Color(1, 1, 1, 1.6), Style.LINE, 1, 4))
	add_theme_stylebox_override("pressed", Style.box(bg, Style.ACCENT, 2, 4))
	add_theme_stylebox_override("hover_pressed", Style.box(bg, Style.ACCENT, 2, 4))
	_corner(HideoutLogic.short_name(def), 13, Style.TEXT, PRESET_TOP_LEFT)
	if int(stack.qty) > 1:
		_corner(str(stack.qty), 13, Style.ACCENT, PRESET_BOTTOM_RIGHT)
	if not stack.get("mods", {}).is_empty():
		_corner("+%d" % stack.mods.size(), 12, Style.DIM, PRESET_BOTTOM_LEFT)  # 부착물 수
	if stack.id in quick:
		_corner("퀵%d" % (quick.find(stack.id) + 1), 12, Style.DIM, PRESET_BOTTOM_LEFT)
	if stack.has("dur") and Inventory.max_durability(def) > 0.0:
		var ratio := clampf(float(stack.dur) / Inventory.max_durability(def), 0.0, 1.0)
		var bar := ColorRect.new()
		bar.color = Style.POSITIVE if ratio > 0.3 else Style.NEGATIVE
		bar.mouse_filter = MOUSE_FILTER_IGNORE
		bar.position = Vector2(4, Style.CELL_SIZE - 7)
		bar.size = Vector2((Style.CELL_SIZE - 8) * ratio, 3)
		add_child(bar)


func _corner(text: String, size: int, color: Color, preset: int) -> void:
	var l := Style.label(text, size, color)
	l.mouse_filter = MOUSE_FILTER_IGNORE
	add_child(l)
	l.set_anchors_and_offsets_preset(preset, PRESET_MODE_MINSIZE, 5)
