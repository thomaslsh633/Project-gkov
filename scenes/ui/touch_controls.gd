## 화면 터치 조작 부품: 원형 버튼(Pad)과 떠 있는 조이스틱(Stick). 레이드·거점 HUD가 함께 쓴다.
## 손가락 추적은 쓰는 쪽이 하고, 여기서는 상태와 그리기만 맡는다.
extends RefCounted

const STICK_RADIUS := 70.0


## 원형 터치 버튼
class Pad extends Control:
	var text := ""
	var radius := 40.0
	var held := false
	var enabled := true
	var _edge := false
	var _drop := false

	func _init(p_text: String, p_radius: float) -> void:
		text = p_text
		radius = p_radius
		custom_minimum_size = Vector2.ONE * radius * 2.0
		size = custom_minimum_size
		mouse_filter = MOUSE_FILTER_IGNORE

	func hit(p: Vector2) -> bool:
		return enabled and visible and p.distance_to(global_position + size / 2.0) <= radius

	func set_held(v: bool) -> void:
		if v and not held:
			_edge = true
		if held and not v:
			_drop = true
		held = v
		queue_redraw()

	## 눌린 순간 한 번만 true
	func take_edge() -> bool:
		var e := _edge
		_edge = false
		return e

	## 눌렀다 뗀 순간 한 번만 true
	func take_drop() -> bool:
		var d := _drop
		_drop = false
		return d

	func _draw() -> void:
		var a := 1.0 if enabled else 0.35
		draw_circle(size / 2.0, radius, Color(1, 1, 1, (0.28 if held else 0.10) * a))
		draw_arc(size / 2.0, radius, 0, TAU, 48, Color(1, 1, 1, 0.45 * a), 2.0, true)
		var font := get_theme_default_font()
		var fs := 16 if radius < 60 else 22
		var w := font.get_string_size(text, HORIZONTAL_ALIGNMENT_CENTER, -1, fs).x
		draw_string(font, size / 2.0 + Vector2(-w / 2.0, fs * 0.35), text, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, Color(1, 1, 1, 0.9 * a))


## 떠 있는 조이스틱: 왼쪽 영역 아무 곳이나 누른 자리가 중심이 된다
class Stick extends Control:
	var origin := Vector2.ZERO
	var knob := Vector2.ZERO
	var active := false
	var home := Vector2.ZERO
	var zone := 0.0     # 안쪽 링 (왼쪽: 걷기 구간, 오른쪽: 사격 시작 경계)
	var hot := false    # 사격 중이면 바깥 링을 굵게

	func value() -> Vector2:
		return (knob - origin) / STICK_RADIUS if active else Vector2.ZERO

	func press(p: Vector2) -> void:
		active = true
		origin = p
		knob = p
		queue_redraw()

	func drag(p: Vector2) -> void:
		knob = origin + (p - origin).limit_length(STICK_RADIUS)
		queue_redraw()

	func release() -> void:
		active = false
		queue_redraw()

	func _draw() -> void:
		var o := origin if active else home
		var k := knob if active else home
		draw_circle(o - global_position, STICK_RADIUS, Color(1, 1, 1, 0.08))
		draw_arc(o - global_position, STICK_RADIUS, 0, TAU, 48, Color(1, 1, 1, 0.85 if hot else 0.3), 5.0 if hot else 2.0, true)
		if zone > 0.0:
			draw_arc(o - global_position, STICK_RADIUS * zone, 0, TAU, 40, Color(1, 1, 1, 0.15), 1.5, true)
		draw_circle(k - global_position, 28, Color(1, 1, 1, 0.35 if active else 0.18))
