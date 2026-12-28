## 화면 공통 색과 테마. 화면 코드는 색을 직접 적지 않고 여기 값을 쓴다.
extends RefCounted

## 테마 미정: 무채색 + 반투명. 테마가 정해지면 이 값들만 바꾼다.
const BG := Color(0.05, 0.05, 0.05)
const PANEL := Color(1, 1, 1, 0.05)
const CELL := Color(1, 1, 1, 0.08)
const LINE := Color(1, 1, 1, 0.16)
const TEXT := Color(1, 1, 1, 0.92)
const DIM := Color(1, 1, 1, 0.5)
const ACCENT := Color(1, 1, 1, 1)       # 선택·주요 수치
const POSITIVE := Color(1, 1, 1, 0.92)  # 획득·준비 완료
const NEGATIVE := Color(1, 1, 1, 0.92)  # 손실·경고 (문구의 ⚠로 구분)

const CELL_SIZE := 76  # 1080p 폰에서 약 43dp (64는 약 37dp로 너무 작음)


static func box(color: Color, border := Color.TRANSPARENT, width := 0, radius := 6) -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color = color
	s.border_color = border
	s.set_border_width_all(width)
	s.set_corner_radius_all(radius)
	s.set_content_margin_all(8)
	return s


static func make_theme() -> Theme:
	var t := Theme.new()
	t.default_font_size = 18
	t.set_color("font_color", "Label", TEXT)
	t.set_stylebox("panel", "PanelContainer", box(PANEL, LINE, 1))
	t.set_stylebox("normal", "Button", box(CELL, LINE, 1))
	t.set_stylebox("hover", "Button", box(CELL * Color(1, 1, 1, 1.6), LINE, 1))
	t.set_stylebox("pressed", "Button", box(CELL, ACCENT, 2))
	t.set_stylebox("hover_pressed", "Button", box(CELL, ACCENT, 2))
	t.set_stylebox("disabled", "Button", box(Color(1, 1, 1, 0.03), LINE, 1))
	t.set_stylebox("focus", "Button", StyleBoxEmpty.new())
	t.set_color("font_color", "Button", TEXT)
	t.set_color("font_pressed_color", "Button", ACCENT)
	t.set_color("font_hover_pressed_color", "Button", ACCENT)
	t.set_color("font_disabled_color", "Button", DIM)
	return t


static func label(text: String, size := 18, color := TEXT) -> Label:
	var l := Label.new()
	l.text = text
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", color)
	return l


## 바닥에 눕힌 안내 글씨 (거점·사격장). 방의 가로 방향을 따라 적는다
static func floor_note(text: String, at: Array) -> Label3D:
	var l := Label3D.new()
	l.text = text
	l.font_size = 48
	l.pixel_size = 0.012
	l.outline_size = 0
	l.modulate = Color(1, 1, 1, 0.45)
	l.rotation_degrees.x = -90
	l.position = Vector3(at[0], 0.06, at[1])
	return l


## 월드에 떠서 늘 카메라를 보는 이름표 (문, 탈출 지점, 계단)
static func world_sign(text: String, at: Vector3) -> Label3D:
	var l := Label3D.new()
	l.text = text
	l.font_size = 48
	l.pixel_size = 0.008
	l.outline_size = 10
	l.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	l.position = at
	return l


## 제목 + 내용을 담는 패널. 반환값은 내용을 넣을 VBox.
static func section(parent: Control, title: String) -> VBoxContainer:
	var panel := PanelContainer.new()
	panel.size_flags_vertical = Control.SIZE_EXPAND_FILL
	parent.add_child(panel)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 8)
	panel.add_child(v)
	var head := label(title, 16, DIM)
	head.name = "Title"
	v.add_child(head)
	return v


## 노치·펀치홀·제스처 바를 피하는 여백 (모바일에서만)
static func safe_margins(node: CanvasItem) -> Dictionary:
	var m := {"left": 16, "top": 12, "right": 16, "bottom": 12}
	var screen := DisplayServer.screen_get_size()
	if not OS.has_feature("mobile") or screen.x <= 0:
		return m
	var safe := DisplayServer.get_display_safe_area()
	var k := node.get_viewport_rect().size / Vector2(screen)
	m.left += int(safe.position.x * k.x)
	m.top += int(safe.position.y * k.y)
	m.right += int((screen.x - safe.end.x) * k.x)
	m.bottom += int((screen.y - safe.end.y) * k.y)
	return m
