## 스토리 연출의 글: 화면 위아래의 검은 띠, 말하는 사람의 이름, 한 글자씩 나오는 대사. 화면을 누르면 다음 대사로 넘어간다.
## 카메라는 모른다: 대사가 끝나면 is_open이 꺼지고, 카메라를 되돌린 쪽(raid.gd)이 이 화면을 숨긴다.
extends Control

const Style = preload("res://scenes/ui/ui_style.gd")

const TOP := 70.0      # 위아래 검은 띠의 높이
const BOTTOM := 190.0
const LETTERS := 28.0  # 1초에 나오는 글자 수

var is_open := false
var _lines: Array = []
var _at := 0
var _shown := 0.0  # 지금 대사에서 나온 글자 수
var _name: Label
var _text: Label
var _more: Label


func _ready() -> void:
	mouse_filter = MOUSE_FILTER_STOP
	visible = false
	var m := Style.safe_margins(self)
	for h in [TOP, -BOTTOM]:
		var bar := ColorRect.new()
		bar.color = Color.BLACK
		bar.mouse_filter = MOUSE_FILTER_IGNORE
		add_child(bar)
		bar.set_anchors_and_offsets_preset(PRESET_TOP_WIDE if h > 0.0 else PRESET_BOTTOM_WIDE)
		bar.offset_top = minf(h, 0.0)
		bar.offset_bottom = maxf(h, 0.0)
	var v := VBoxContainer.new()
	v.mouse_filter = MOUSE_FILTER_IGNORE
	v.add_theme_constant_override("separation", 8)
	add_child(v)
	v.set_anchors_and_offsets_preset(PRESET_BOTTOM_WIDE)
	v.offset_top = 20.0 - BOTTOM
	v.offset_left = m.left + 140.0
	v.offset_right = -m.right - 140.0
	_name = Style.label("", 18, Style.DIM)
	v.add_child(_name)
	_text = Style.label("", 26)
	_text.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_text.visible_characters_behavior = TextServer.VC_CHARS_AFTER_SHAPING  # 나오는 도중에 줄이 바뀌지 않는다
	v.add_child(_text)
	_more = Style.label("▼", 18, Style.DIM)
	add_child(_more)
	_more.set_anchors_and_offsets_preset(PRESET_BOTTOM_RIGHT)
	_more.position = size - Vector2(m.right + 120.0, m.bottom + 44.0)


func open(who: String, lines: Array) -> void:
	is_open = true
	visible = true
	_name.text = who
	_lines = lines
	_show(0)


func close() -> void:
	is_open = false


## 나오는 중이면 마저 보여 주고, 다 나왔으면 다음 대사로. 마지막이면 닫는다
func advance() -> void:
	if _shown < _text.text.length():
		_shown = _text.text.length()
	elif _at + 1 < _lines.size():
		_show(_at + 1)
	else:
		close()


func _show(i: int) -> void:
	_at = i
	_shown = 0.0
	_text.text = _lines[i]
	_text.visible_characters = 0


func _process(dt: float) -> void:
	_shown += dt * LETTERS
	_text.visible_characters = int(_shown)
	_more.visible = is_open and _shown >= _text.text.length()


func _gui_input(event: InputEvent) -> void:
	if is_open and event is InputEventMouseButton and event.pressed:  # 터치도 마우스 누름으로 들어온다
		advance()
