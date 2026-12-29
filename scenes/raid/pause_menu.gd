## 레이드의 일시정지 메뉴: 계속하기, 포기(한 번 더 확인). 사격장(practice)에서는 잃는 것이 없어 '나가기'가 된다.
extends Control

signal abandon_requested

const Style = preload("res://scenes/ui/ui_style.gd")

var is_open := false
var practice := false
var _page: Control


func open() -> void:
	is_open = true
	if practice:
		_show("사격장", [["계속하기", close], ["나가기", abandon_requested.emit]])
		return
	_show("일시정지", [["계속하기", close], ["레이드 포기", _confirm_abandon]])


func close() -> void:
	if _page:
		_page.queue_free()
		_page = null
	is_open = false


func _confirm_abandon() -> void:
	_show("레이드를 포기할까요?\n가져온 장비와 전리품을 모두 잃습니다.", [["포기", abandon_requested.emit], ["취소", open]])


## 화면을 덮는 반투명 판 가운데에 제목과 버튼들. items: [[글자, 누르면 할 일], ...]
func _show(title: String, items: Array) -> void:
	if _page:
		_page.queue_free()
	_page = ColorRect.new()
	_page.color = Color(0, 0, 0, 0.6)
	add_child(_page)
	_page.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	var center := CenterContainer.new()
	_page.add_child(center)
	center.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	var v := VBoxContainer.new()
	v.custom_minimum_size.x = 360
	v.add_theme_constant_override("separation", 12)
	var panel := PanelContainer.new()
	panel.add_child(v)
	center.add_child(panel)
	var l := Style.label(title, 22)
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	v.add_child(l)
	for it in items:
		var b := Button.new()
		b.text = it[0]
		b.custom_minimum_size = Vector2(0, 60)
		b.pressed.connect(it[1])
		v.add_child(b)
