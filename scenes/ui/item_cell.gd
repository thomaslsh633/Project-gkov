## 아이템 한 칸: 짧은 이름, 수량, 내구도 막대. 빈 칸도 같은 크기로 그린다.
extends Button

const Style = preload("res://scenes/ui/ui_style.gd")
const HideoutLogic = preload("res://scenes/hideout/hideout_logic.gd")


## stack이 null이면 빈 칸. hint는 빈 슬롯에 흐리게 보일 글자(예: "주무기").
func setup(stack, db: Dictionary, selected: bool, hint := "") -> void:
	custom_minimum_size = Vector2(Style.CELL_SIZE, Style.CELL_SIZE)
	toggle_mode = true
	button_pressed = selected
	disabled = stack == null
	clip_text = true
	for c in get_children():
		c.queue_free()
	if stack == null:
		add_theme_stylebox_override("disabled", Style.box(Style.CELL.darkened(0.35), Style.LINE, 1, 4))
		if hint != "":
			_corner(hint, 12, Style.DIM, PRESET_CENTER)
		return
	var def: Dictionary = db.items[stack.id]
	var bg: Color = Style.CATEGORY.get(def.category, Style.CELL)
	add_theme_stylebox_override("normal", Style.box(bg, Style.LINE, 1, 4))
	add_theme_stylebox_override("hover", Style.box(bg.lightened(0.1), Style.LINE, 1, 4))
	add_theme_stylebox_override("pressed", Style.box(bg, Style.AMBER, 2, 4))
	add_theme_stylebox_override("hover_pressed", Style.box(bg, Style.AMBER, 2, 4))
	_corner(HideoutLogic.short_name(def), 13, Style.TEXT, PRESET_TOP_LEFT)
	if int(stack.qty) > 1:
		_corner(str(stack.qty), 13, Style.AMBER, PRESET_BOTTOM_RIGHT)
	if stack.has("dur") and def.has("armor"):
		var ratio := clampf(float(stack.dur) / float(def.armor.durability), 0.0, 1.0)
		var bar := ColorRect.new()
		bar.color = Style.MINT if ratio > 0.3 else Style.CORAL
		bar.mouse_filter = MOUSE_FILTER_IGNORE
		bar.position = Vector2(4, Style.CELL_SIZE - 7)
		bar.size = Vector2((Style.CELL_SIZE - 8) * ratio, 3)
		add_child(bar)


func _corner(text: String, size: int, color: Color, preset: int) -> void:
	var l := Style.label(text, size, color)
	l.mouse_filter = MOUSE_FILTER_IGNORE
	add_child(l)
	l.set_anchors_and_offsets_preset(preset, PRESET_MODE_MINSIZE, 5)
