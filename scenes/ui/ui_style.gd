## 화면 공통 색과 테마. 화면 코드는 색을 직접 적지 않고 여기 값을 쓴다.
extends RefCounted

const BG := Color("#0D1218")
const PANEL := Color("#151D26")
const CELL := Color("#1E2835")
const LINE := Color("#2C3A4A")
const TEXT := Color("#E6EBF0")
const DIM := Color("#8A97A6")
const AMBER := Color("#FFB020")
const MINT := Color("#2ED3A8")
const CORAL := Color("#FF5A5F")

## 아이템 칸 배경 (카테고리 구분용, 어둡게)
const CATEGORY := {
	"weapon": Color("#4A3B22"), "ammo": Color("#3E3A24"), "helmet": Color("#22384C"),
	"armor": Color("#22384C"), "bag": Color("#2C3B2A"), "consumable": Color("#1E4038"), "loot": Color("#3A2A42"),
}

const CELL_SIZE := 64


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
	t.set_stylebox("hover", "Button", box(CELL.lightened(0.08), LINE, 1))
	t.set_stylebox("pressed", "Button", box(CELL.darkened(0.2), AMBER, 2))
	t.set_stylebox("hover_pressed", "Button", box(CELL.darkened(0.2), AMBER, 2))
	t.set_stylebox("disabled", "Button", box(CELL.darkened(0.3), LINE, 1))
	t.set_stylebox("focus", "Button", StyleBoxEmpty.new())
	t.set_color("font_color", "Button", TEXT)
	t.set_color("font_pressed_color", "Button", AMBER)
	t.set_color("font_hover_pressed_color", "Button", AMBER)
	t.set_color("font_disabled_color", "Button", DIM)
	return t


static func label(text: String, size := 18, color := TEXT) -> Label:
	var l := Label.new()
	l.text = text
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", color)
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
