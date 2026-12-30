## 조작키 편집: 레이드와 같은 자리·크기로 조작키를 띄우고 끌어 옮기기, 크기, 추가, 삭제를 한다. 바꾸면 바로 저장된다.
## 목록과 자리 계산은 레이드 HUD와 같은 TouchControls.layout이라 여기서 본 그대로 나온다.
## 도구 줄은 레이드에서 체력·시간·무기 정보가 뜨는 위쪽 띠에 둔다 (조작키를 둘 수 없는 자리라 가리지 않는다).
extends ColorRect

signal closed

const Style = preload("res://scenes/ui/ui_style.gd")
const TouchControls = preload("res://scenes/ui/touch_controls.gd")
const GameState = preload("res://systems/game_state.gd")

const DRAG_START := 8.0  # 고르려고 눌렀을 때 손 떨림으로 옮겨지지 않게
const SIZE_STEP := 0.1
const GRID := 10       # 추가한 키가 놓일 빈자리를 찾는 간격
const GAP := 6.0       # 추가한 키와 옆 키 사이
const MIDDLE := 220.0  # 화면 가운데에서 이만큼은 추가한 키를 놓지 않는다

var game: Node
var selected := ""

var _controls := {}  # 고치는 중인 settings.controls
var _keys := {}      # 지금 화면의 배치 (TouchControls.layout)
var _margins := {}
var _canvas: Control
var _press = null    # 누른 자리 (null = 안 누름)
var _grab := Vector2.ZERO
var _dragging := false
var _popup: Control
var _hint: Label
var _name: Label
var _size_text: Label
var _scale_b: Button
var _add_b: Button
var _delete_b: Button
var _smaller: Button
var _bigger: Button


func bind(p_game: Node) -> void:
	game = p_game
	_controls = game.settings.controls.duplicate(true)
	color = Color(0.09, 0.09, 0.09)
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	_margins = Style.safe_margins(self)
	_canvas = Control.new()
	_canvas.mouse_filter = MOUSE_FILTER_IGNORE
	add_child(_canvas)
	_canvas.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	_build_tools()
	refresh()


func _build_tools() -> void:
	var tools := VBoxContainer.new()
	tools.add_theme_constant_override("separation", 6)
	add_child(tools)
	tools.position = Vector2(_margins.left, _margins.top)
	tools.size.x = get_viewport_rect().size.x - _margins.left - _margins.right
	var top := _row(tools)
	_tool(top, "‹  뒤로", 130, closed.emit)
	_hint = _text(top, 15, Style.DIM)
	var left := CheckButton.new()
	left.text = "왼손 모드"
	left.button_pressed = game.settings.left_hand
	left.toggled.connect(func(on: bool):
		game.set_option("left_hand", on)
		refresh())
	top.add_child(left)
	_scale_b = _tool(top, "", 190, func():
		var bigger := GameState.BUTTON_SCALES.filter(func(s): return s > game.settings.button_scale + 0.01)
		game.set_option("button_scale", GameState.BUTTON_SCALES[0] if bigger.is_empty() else bigger[0])
		refresh())
	_tool(top, "처음 배치로", 150, func(): _ask("옮기고 지운 조작키를 모두 처음 배치로 되돌릴까요?", [["되돌리기", _reset]]))
	var bottom := _row(tools)
	_add_b = _tool(bottom, "＋  조작키 추가", 200, func(): _ask("추가할 조작키", _hidden().map(func(id): return [TouchControls.KEYS[id].name, _add.bind(id)])))
	_name = _text(bottom, 18, Style.TEXT)
	_smaller = _tool(bottom, "−", 64, _resize.bind(-SIZE_STEP))
	_size_text = _text(bottom, 18, Style.TEXT)
	_size_text.size_flags_horizontal = SIZE_FILL
	_size_text.custom_minimum_size.x = 70
	_bigger = _tool(bottom, "+", 64, _resize.bind(SIZE_STEP))
	_delete_b = _tool(bottom, "삭제", 130, func():
		_controls[selected] = []
		selected = ""
		_save())


## 지금 설정으로 조작키와 도구 줄을 다시 그린다
func refresh() -> void:
	_keys = TouchControls.layout(get_viewport_rect().size, _margins, _settings())
	for c in _canvas.get_children():
		_canvas.remove_child(c)
		c.queue_free()
	for id in _keys:
		var at: Vector2 = _keys[id].at
		if TouchControls.KEYS[id].has("stick"):
			var s := TouchControls.Stick.new()
			s.mouse_filter = MOUSE_FILTER_IGNORE
			s.home = at
			s.hot = id == selected
			_canvas.add_child(s)
		else:
			var p := TouchControls.Pad.new(TouchControls.KEYS[id].name, _keys[id].r)
			p.held = id == selected
			_canvas.add_child(p)
			p.position = at - p.size / 2.0
	queue_redraw()

	var over := _overlaps()
	_hint.text = "" if over.is_empty() else "⚠ 겹침: " + ", ".join(over)
	_scale_b.text = "전체 크기 : %d%%" % roundi(game.settings.button_scale * 100.0)
	_add_b.disabled = _hidden().is_empty()
	var key: Dictionary = TouchControls.KEYS.get(selected, {})
	var sizable := selected != "" and not key.has("stick")
	_name.text = "" if selected == "" else key.name + ("  (필수)" if key.has("locked") else "")
	_size_text.text = "%d%%" % roundi(_keys[selected].size * 100.0) if sizable else ""
	_smaller.disabled = not sizable or _keys[selected].size <= TouchControls.SIZES[0] + 0.01
	_bigger.disabled = not sizable or _keys[selected].size >= TouchControls.SIZES[1] - 0.01
	_delete_b.disabled = selected == "" or key.has("locked")


## 레이드에서 같은 자리에 있는 것들을 흐리게: 가운데 캐릭터, 아래 진행 막대. 스틱에는 이름을 적는다
func _draw() -> void:
	var view := get_viewport_rect().size
	var font := get_theme_default_font()
	draw_line(Vector2(0, _margins.top + TouchControls.TOP), Vector2(view.x, _margins.top + TouchControls.TOP), Style.LINE)
	var bar := Rect2(view.x / 2.0 - 120, view.y - _margins.bottom - 150, 240, 40)
	draw_rect(bar, Style.PANEL)
	for t in [["진행 막대", bar.get_center(), Style.DIM], ["내 캐릭터", view / 2.0, Style.DIM]] \
			+ ["move", "aim"].map(func(id): return ["이동" if id == "move" else "조준", _keys[id].at, Style.TEXT]):
		var w := font.get_string_size(t[0], HORIZONTAL_ALIGNMENT_LEFT, -1, 15).x
		draw_string(font, t[1] + Vector2(-w / 2.0, 5), t[0], HORIZONTAL_ALIGNMENT_LEFT, -1, 15, t[2])


## 끌어 옮기기. 터치도 마우스 이벤트로 들어온다 (첫 손가락만)
func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
		if event.pressed:
			_press = event.position
			_dragging = false
			selected = _key_at(event.position)
			_grab = _keys[selected].at if selected != "" else Vector2.ZERO
			refresh()
		else:
			_press = null
			if _dragging:
				_save()
	elif event is InputEventMouseMotion and _press != null and selected != "":
		_dragging = _dragging or event.position.distance_to(_press) > DRAG_START
		if _dragging:
			_put(_grab + event.position - _press, _keys[selected].size)
			refresh()
			_put(_keys[selected].at, _keys[selected].size)  # 화면 끝에서 멈춘 자리로 저장되게


func _key_at(p: Vector2) -> String:
	for id in ([selected] if selected != "" else []) + _keys.keys():  # 겹쳐 있으면 고른 것부터: 다시 끌어낼 수 있게
		if p.distance_to(_keys[id].at) <= _keys[id].r:
			return id
	return ""


func _put(at: Vector2, size: float) -> void:
	_controls[selected] = TouchControls.entry(get_viewport_rect().size, _settings(), at, size)


func _resize(step: float) -> void:
	_put(_keys[selected].at, clampf(snappedf(_keys[selected].size + step, SIZE_STEP), TouchControls.SIZES[0], TouchControls.SIZES[1]))
	_save()


func _add(id: String) -> void:
	selected = id
	_put(_free_spot(id), 1.0)
	_save()


## 추가한 키를 놓을 자리: 기본 자리에서 가장 가까운 빈 곳. 가운데(캐릭터·진행 막대)는 비워 두고, 빈 곳이 없으면 기본 자리
func _free_spot(id: String) -> Vector2:
	var view := get_viewport_rect().size
	var r: float = TouchControls.KEYS[id].r * game.settings.button_scale
	var home := TouchControls.home(id, view, _margins, _settings())
	if game.settings.left_hand:
		home.x = view.x - home.x
	var spots := [home]
	for x in range(ceili(_margins.left + r), int(view.x - _margins.right - r) + 1, GRID):
		for y in range(ceili(_margins.top + TouchControls.TOP + r), int(view.y - _margins.bottom - r) + 1, GRID):
			spots.append(Vector2(x, y))
	spots = spots.filter(func(p): return absf(p.x - view.x / 2.0) >= MIDDLE + r and _keys.values().all(func(k): return p.distance_to(k.at) >= k.r + r + GAP))
	return spots.reduce(func(a, b): return a if a.distance_to(home) <= b.distance_to(home) else b, home if spots.is_empty() else spots[0])


func _reset() -> void:
	_controls = {}
	selected = ""
	_save()


func _save() -> void:
	_dragging = false
	game.set_option("controls", _controls.duplicate(true))
	refresh()


func _settings() -> Dictionary:
	return game.settings.merged({"controls": _controls}, true)


func _hidden() -> Array:
	return TouchControls.KEYS.keys().filter(func(id): return not _keys.has(id))


## 서로 겹친 조작키 이름
func _overlaps() -> Array:
	return _keys.keys().filter(func(a): return _keys.keys().any(func(b):
		return a != b and _keys[a].at.distance_to(_keys[b].at) < _keys[a].r + _keys[b].r - 1.0)).map(func(id): return TouchControls.KEYS[id].name)


func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_GO_BACK_REQUEST:  # Android 뒤로 가기
		if _popup:
			_close_popup()
		else:
			closed.emit.call_deferred()


# ---------- 만들기 도우미 ----------

func _row(parent: Control) -> HBoxContainer:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 10)
	parent.add_child(row)
	return row


func _tool(row: Control, text: String, width: float, on_press: Callable) -> Button:
	var b := Button.new()
	b.text = text
	b.focus_mode = FOCUS_NONE
	b.custom_minimum_size = Vector2(width, 56)
	b.pressed.connect(on_press)
	row.add_child(b)
	return b


func _text(row: Control, font: int, tint: Color) -> Label:
	var l := Style.label("", font, tint)
	l.size_flags_horizontal = SIZE_EXPAND_FILL
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	row.add_child(l)
	return l


## 제목과 버튼 [[글자, 할 일], ...]이 있는 작은 창. 닫기는 늘 붙는다 ('취소'라는 조작키가 있어 이름을 달리한다)
func _ask(title: String, items: Array) -> void:
	_popup = ColorRect.new()
	_popup.color = Color(0, 0, 0, 0.9)
	add_child(_popup)
	_popup.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	var center := CenterContainer.new()
	_popup.add_child(center)
	center.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	var panel := PanelContainer.new()
	center.add_child(panel)
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 12)
	panel.add_child(box)
	box.add_child(Style.label(title, 22))
	var grid := GridContainer.new()
	grid.columns = 3 if items.size() > 4 else 2
	grid.add_theme_constant_override("h_separation", 8)
	grid.add_theme_constant_override("v_separation", 8)
	box.add_child(grid)
	for it in items + [["닫기", Callable()]]:
		_tool(grid, it[0], 250, func():
			_close_popup()
			if it[1].is_valid():
				it[1].call())


func _close_popup() -> void:
	remove_child(_popup)
	_popup.queue_free()
	_popup = null
