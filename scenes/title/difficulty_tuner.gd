## 난이도 '직접 설정': 위에서 적이나 나의 수치를 고르고, 아래 막대로 10~300%를 정한다. 값은 game.set_custom이 저장한다.
extends VBoxContainer

const Style = preload("res://scenes/ui/ui_style.gd")
const RaidRules = preload("res://core/raid_rules.gd")

const ENEMY_NAMES := {"enemy_count": "수", "enemy_hp": "체력", "enemy_damage": "피해", "enemy_vision": "시야", "enemy_hearing": "청력",
	"enemy_reaction": "반응 시간", "enemy_spread": "탄퍼짐", "enemy_bullet_speed": "총알 속도", "enemy_speed": "이동 속도", "enemy_shooters": "함께 쏘는 수"}
const COLUMNS := 4

var _game: Node
var _db: Dictionary
var _tiles := {}  # 값의 이름 -> 버튼
var _names := {}
var _key := ""
var _name: Label
var _value: Label
var _slider: HSlider


func bind(game: Node, db: Dictionary) -> void:
	_game = game
	_db = db
	add_theme_constant_override("separation", 10)
	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	add_child(scroll)
	var list := VBoxContainer.new()
	list.size_flags_horizontal = SIZE_EXPAND_FILL
	list.add_theme_constant_override("separation", 6)
	scroll.add_child(list)
	var custom: Dictionary = db.difficulty.custom
	var group := ButtonGroup.new()
	for part in [["적", RaidRules.enemy_keys(custom)], ["나", custom.mine]]:
		list.add_child(Style.label(part[0], 16, Style.DIM))
		var grid := GridContainer.new()
		grid.columns = COLUMNS
		grid.add_theme_constant_override("h_separation", 6)
		grid.add_theme_constant_override("v_separation", 6)
		list.add_child(grid)
		for key in part[1]:
			_names[key] = ENEMY_NAMES[key] if ENEMY_NAMES.has(key) else db.stats[key].name
			var b := Button.new()
			b.toggle_mode = true
			b.button_group = group
			b.custom_minimum_size = Vector2(0, 60)
			b.size_flags_horizontal = SIZE_EXPAND_FILL
			b.mouse_filter = MOUSE_FILTER_PASS  # 버튼 위에서 끌어도 스크롤되게
			b.pressed.connect(_pick.bind(key))
			grid.add_child(b)
			_tiles[key] = b
			_write(key, _percent(key))

	var bar := HBoxContainer.new()
	bar.add_theme_constant_override("separation", 8)
	add_child(bar)
	_name = Style.label("", 18)
	_name.custom_minimum_size.x = 170
	bar.add_child(_name)
	bar.add_child(_button("−", func(): _change(_slider.value - 1.0)))
	_slider = HSlider.new()
	_slider.min_value = float(custom.range[0]) * 100.0
	_slider.max_value = float(custom.range[1]) * 100.0
	_slider.size_flags_horizontal = SIZE_EXPAND_FILL
	_slider.size_flags_vertical = SIZE_FILL  # 손가락이 닿는 높이는 줄 전체
	_look(_slider)
	_slider.value_changed.connect(func(v: float): _write(_key, v))
	_slider.drag_ended.connect(func(_changed: bool): _change(_slider.value))  # 끄는 동안에는 저장하지 않는다
	bar.add_child(_slider)
	bar.add_child(_button("+", func(): _change(_slider.value + 1.0)))
	_value = Style.label("", 20)
	_value.custom_minimum_size.x = 64
	_value.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	bar.add_child(_value)
	bar.add_child(_button("100%", func(): _change(100.0)))
	bar.add_child(_button("모두 100%", func():
		_game.reset_custom()
		for key in _tiles:
			_write(key, 100.0)
		_pick(_key)))
	_pick(_tiles.keys()[0])


func _percent(key: String) -> float:
	return roundf(RaidRules.custom(_db, _game.settings, key) * 100.0)


func _pick(key: String) -> void:
	_key = key
	_tiles[key].set_pressed_no_signal(true)
	_name.text = "%s · %s" % ["적" if ENEMY_NAMES.has(key) else "나", _names[key]]  # 이름이 같은 값이 양쪽에 있다
	_slider.set_value_no_signal(_percent(key))
	_write(key, _percent(key))


func _change(percent: float) -> void:
	_game.set_custom(_key, percent / 100.0)
	_pick(_key)


func _write(key: String, percent: float) -> void:
	_tiles[key].text = "%s\n%d%%" % [_names[key], roundi(percent)]
	_tiles[key].modulate.a = 0.6 if percent == 100.0 else 1.0  # 바꾼 값이 눈에 띄게
	if key == _key:
		_value.text = "%d%%" % roundi(percent)


func _button(text: String, on_press: Callable) -> Button:
	var b := Button.new()
	b.text = text
	b.custom_minimum_size = Vector2(60, 60)
	b.pressed.connect(on_press)
	return b


## 무채색 막대와 손가락으로 잡을 만한 둥근 손잡이
static func _look(s: HSlider) -> void:
	s.add_theme_stylebox_override("slider", Style.box(Style.LINE))
	s.add_theme_stylebox_override("grabber_area", Style.box(Style.DIM))
	s.add_theme_stylebox_override("grabber_area_highlight", Style.box(Style.DIM))
	var g := Gradient.new()
	g.colors = PackedColorArray([Style.ACCENT, Style.ACCENT, Color(1, 1, 1, 0)])
	g.offsets = PackedFloat32Array([0.0, 0.92, 1.0])
	var dot := GradientTexture2D.new()
	dot.gradient = g
	dot.fill = GradientTexture2D.FILL_RADIAL
	dot.fill_from = Vector2(0.5, 0.5)
	dot.fill_to = Vector2(1.0, 0.5)
	dot.width = 40
	dot.height = 40
	for k in ["grabber", "grabber_highlight", "grabber_disabled"]:
		s.add_theme_icon_override(k, dot)
