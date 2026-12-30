## 스킬 화면: 왼쪽 페이지 버튼 / 가운데 왼쪽에서 오른쪽으로 이어지는 트리(좌우 스크롤) / 아래 고른 스킬의 정보와 해금 버튼.
## 은신처 화면(hideout.gd)이 한 번만 만들어 두고 show_tree로 다시 그린다. 해금은 unlock_pressed로 알린다.
extends VBoxContainer

signal unlock_pressed(id: String)

const Style = preload("res://scenes/ui/ui_style.gd")
const Icons = preload("res://scenes/ui/stat_icon.gd")
const Skills = preload("res://core/skills.gd")
const Progress = preload("res://core/progress.gd")

const PITCH := 128.0  # 열 사이
const LANE := 116.0   # 줄 사이
const NODE := 66.0    # 네모의 한 변. 손가락이 닿는 자리는 Style.CELL_SIZE
const EDGE := 76.0    # 첫 열 앞과 마지막 열 뒤의 여백

var _profile: Dictionary
var _db: Dictionary
var _page := ""
var _sel := ""
var _tabs := {}
var _light := GradientTexture2D.new()  # 고른 스킬 뒤의 은은한 빛
var _scroll: ScrollContainer
var _tree: Tree2D
var _icon: Icons
var _name: Label
var _effect: Label
var _needs: HBoxContainer
var _go: Button


func _init() -> void:
	size_flags_horizontal = SIZE_EXPAND_FILL
	size_flags_vertical = SIZE_EXPAND_FILL
	add_theme_constant_override("separation", 0)
	var row := HBoxContainer.new()
	row.size_flags_vertical = SIZE_EXPAND_FILL
	row.add_theme_constant_override("separation", 8)
	add_child(row)
	var side := VBoxContainer.new()
	side.name = "Pages"
	side.add_theme_constant_override("separation", 8)
	row.add_child(side)
	var g := Gradient.new()
	g.colors = PackedColorArray([Color(1, 1, 1, 0.13), Color(1, 1, 1, 0.05), Color(1, 1, 1, 0.0)])
	g.offsets = PackedFloat32Array([0.0, 0.45, 1.0])
	_light.gradient = g
	_light.fill = GradientTexture2D.FILL_RADIAL
	_light.fill_from = Vector2(0.5, 0.5)
	_light.fill_to = Vector2(1.0, 0.5)
	_scroll = ScrollContainer.new()
	_scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_SHOW_NEVER
	_scroll.size_flags_horizontal = SIZE_EXPAND_FILL
	row.add_child(_scroll)
	_tree = Tree2D.new()
	_tree.size_flags_horizontal = SIZE_SHRINK_CENTER | SIZE_EXPAND  # 화면이 넓으면 가운데
	_tree.size_flags_vertical = SIZE_EXPAND_FILL
	_scroll.add_child(_tree)
	_tree.resized.connect(queue_redraw)
	_scroll.get_h_scroll_bar().value_changed.connect(func(_v): queue_redraw())

	var bar := PanelContainer.new()
	bar.custom_minimum_size.y = 112
	add_child(bar)
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 20)
	bar.add_child(h)
	_icon = Icons.new()
	_icon.custom_minimum_size = Vector2(80, 80)
	h.add_child(_icon)
	var v := VBoxContainer.new()
	v.alignment = BoxContainer.ALIGNMENT_CENTER
	v.size_flags_horizontal = SIZE_EXPAND_FILL
	h.add_child(v)
	_name = Style.label("", 24)
	v.add_child(_name)
	_effect = Style.label("", 17, Color(1, 1, 1, 0.7))
	_effect.clip_text = true
	v.add_child(_effect)
	_needs = HBoxContainer.new()
	_needs.add_theme_constant_override("separation", 34)
	h.add_child(_needs)
	_go = Button.new()
	_go.custom_minimum_size = Vector2(220, 72)
	_go.size_flags_vertical = SIZE_SHRINK_CENTER
	_go.add_theme_font_size_override("font_size", 21)
	_go.add_theme_stylebox_override("normal", Style.box(Color(0.92, 0.92, 0.92), Style.ACCENT, 1))
	_go.add_theme_stylebox_override("hover", Style.box(Style.ACCENT, Style.ACCENT, 1))
	_go.add_theme_stylebox_override("pressed", Style.box(Color(0.7, 0.7, 0.7), Style.ACCENT, 1))
	for k in ["font_color", "font_hover_color", "font_pressed_color"]:
		_go.add_theme_color_override(k, Color(0.06, 0.06, 0.06))
	_go.pressed.connect(func(): unlock_pressed.emit(_sel))
	h.add_child(_go)


## db: 스킬을 반영하지 않은 데이터 (지금 값과 다음 값을 여기서 계산한다)
func show_tree(profile: Dictionary, db: Dictionary) -> void:
	_profile = profile
	_db = db
	if _tabs.is_empty():
		for id in db.skills:
			var b := Button.new()
			b.toggle_mode = true
			b.custom_minimum_size = Vector2(134, 84)
			b.pressed.connect(_open.bind(id))
			get_child(0).get_node("Pages").add_child(b)
			_tabs[id] = b
		_open(db.skills.keys()[0])
	else:
		_draw_all()


## 페이지를 펴고, 지금 열 수 있는 첫 스킬(없으면 아직 안 연 첫 스킬)을 고른다
func _open(page: String) -> void:
	_page = page
	var nodes: Array = _db.skills[page].nodes
	var next := nodes.filter(func(n): return Skills.lack(_profile, _db, n) == "")
	var left := nodes.filter(func(n): return not n.id in _profile.skills)
	_sel = (next + left + nodes)[0].id
	_tree.fill(nodes, _pick)
	_draw_all()
	_show_sel.call_deferred()


func _pick(id: String) -> void:
	_sel = id
	_draw_all()


## 고른 스킬이 화면 가운데쯤 오게 민다 (크기가 정해진 다음)
func _show_sel() -> void:
	_scroll.scroll_horizontal = int(_tree.spot(_node()).x - _scroll.size.x / 2.0)


func _node() -> Dictionary:
	return _tree.nodes[_tree.nodes.find_custom(func(n): return n.id == _sel)]


func _draw() -> void:
	var s := Vector2(1500, _tree.size.y)
	draw_texture_rect(_light, Rect2(_tree.global_position - global_position + _tree.spot(_node()) - s / 2.0, s), false)


func _draw_all() -> void:
	for id in _tabs:
		var nodes: Array = _db.skills[id].nodes
		_tabs[id].set_pressed_no_signal(id == _page)
		_tabs[id].text = "%s\n%d / %d" % [_db.skills[id].name, nodes.filter(func(n): return n.id in _profile.skills).size(), nodes.size()]
	_tree.owned = _profile.skills
	_tree.level = Progress.level(_profile, _db)
	_tree.sel = _sel
	_tree.queue_redraw()
	queue_redraw()

	var n := _node()
	_icon.key = n.effect.keys()[0]
	_icon.queue_redraw()
	_name.text = n.name
	_effect.text = "    ".join(n.effect.keys().map(func(k): return effect_text(_profile.skills, _db, n, k)))
	for c in _needs.get_children():
		_needs.remove_child(c)
		c.queue_free()
	var why := Skills.lack(_profile, _db, n)
	var done: bool = n.id in _profile.skills
	if not done:
		_need("필요 레벨", str(int(n.level)), _tree.level >= int(n.level))
		_need("크레딧", Style.comma(int(n.credits)), int(_profile.credits) >= int(n.credits))
	_go.text = "해금" if why == "" else why
	_go.disabled = why != ""


func _need(title: String, value: String, ok: bool) -> void:
	var v := VBoxContainer.new()
	v.alignment = BoxContainer.ALIGNMENT_CENTER
	_needs.add_child(v)
	for l in [Style.label(title, 15, Style.DIM), Style.label(value, 19, Style.TEXT if ok else Style.DIM)]:
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		v.add_child(l)


## "최대 체력  200 → 210", "반동  0% → -5%". 이미 연 스킬이면 지금 값만
static func effect_text(owned: Array, db: Dictionary, n: Dictionary, stat: String) -> String:
	var s: Dictionary = db.stats[stat]
	var percent: bool = s.unit == "%"
	var had := Skills.bonus(owned, db, stat)
	var write := func(add: float) -> String:
		return ("%+d%%" % roundi(add) if add != 0.0 else "0%") if percent else "%d%s" % [roundi(Skills.rule(db.rules, s.rules[0]) + add), s.unit]
	var now: String = write.call(had)
	return "%s  %s" % [s.name, now if n.id in owned else "%s → %s" % [now, write.call(had + float(n.effect[stat]))]]


## 트리: 선과 스킬을 그리고, 스킬마다 보이지 않는 버튼을 얹는다. 버튼 위에서 끌면 스크롤된다
class Tree2D extends Control:
	var nodes := []
	var owned := []
	var level := 1
	var sel := ""
	var _buttons := {}

	func _init() -> void:
		mouse_filter = MOUSE_FILTER_PASS
		resized.connect(_lay)

	func fill(p_nodes: Array, on_pick: Callable) -> void:
		nodes = p_nodes
		for b in _buttons.values():
			remove_child(b)
			b.queue_free()
		_buttons.clear()
		for n in nodes:
			var b := Button.new()
			b.name = n.id
			b.mouse_filter = MOUSE_FILTER_PASS
			b.size = Vector2.ONE * Style.CELL_SIZE
			for look in ["normal", "hover", "pressed", "hover_pressed"]:
				b.add_theme_stylebox_override(look, StyleBoxEmpty.new())
			b.pressed.connect(on_pick.bind(n.id))
			add_child(b)
			_buttons[n.id] = b
		custom_minimum_size.x = 2.0 * EDGE + PITCH * (nodes.map(func(n): return int(n.col)).max() - 1)
		_lay()

	func _lay() -> void:
		for n in nodes:
			_buttons[n.id].position = spot(n) - _buttons[n.id].size / 2.0

	func spot(n: Dictionary) -> Vector2:
		return Vector2(EDGE + (n.col - 1) * PITCH, size.y / 2.0 + (n.row - 2) * LANE)

	func _find(id: String) -> Dictionary:
		return nodes[nodes.find_custom(func(n): return n.id == id)]

	## 다음 차례인지: 앞 스킬을 모두 열었고 레벨이 된다 (크레딧은 보지 않는다)
	func _turn(n: Dictionary) -> bool:
		return n.after.all(func(a): return a in owned) and int(n.level) <= level

	## [변의 수(0 = 네모), 반지름, 돌린 각도]: 처음과 마지막은 마름모, 갈래가 모이는 곳은 육각, 나머지는 네모
	func _shape(n: Dictionary) -> Array:
		if n.after.is_empty():
			return [4, NODE * 0.72, 0.0]
		if not nodes.any(func(o): return n.id in o.after):
			return [4, NODE * 0.92, 0.0]
		return [6, NODE * 0.76, 0.0] if n.after.size() > 1 else [0, NODE / 2.0, 0.0]

	func _outline(n: Dictionary, grow := 0.0) -> PackedVector2Array:
		var s := _shape(n)
		var out := PackedVector2Array()
		var p := spot(n)
		if s[0] == 0:  # 귀를 자른 네모
			var h: float = s[1] + grow
			var k := h - 7.0
			for c in [[-h, -k], [-k, -h], [k, -h], [h, -k], [h, k], [k, h], [-k, h], [-h, k]]:
				out.append(p + Vector2(c[0], c[1]))
		else:
			for i in s[0]:
				out.append(p + Vector2.from_angle(TAU * i / s[0] - PI / 2.0) * (s[1] + grow * 1.2))
		return out

	func _glow(pts: PackedVector2Array, a: float, w: float, soft: float) -> void:
		for k in [[14.0, 0.07], [9.0, 0.1], [5.0, 0.2]]:
			draw_polyline(pts, Color(1, 1, 1, k[1] * a * soft), w + k[0], true)
		draw_polyline(pts, Color(1, 1, 1, a), w, true)

	func _draw() -> void:
		for n in nodes:
			for id in n.after:
				var pts := PackedVector2Array([spot(_find(id)), spot(n)])
				if id in owned and (n.id in owned or _turn(n)):
					_glow(pts, 0.95, 2.5, 1.0)
				else:
					draw_polyline(pts, Color(0, 0, 0, 0.9), 6.0, true)
					draw_polyline(pts, Color(1, 1, 1, 0.5 if id in owned else 0.34), 2.0, true)
		for n in nodes:
			var has: bool = n.id in owned
			var can: bool = not has and _turn(n)
			var pts := _outline(n)
			var ring := pts.duplicate()
			ring.append(ring[0])
			if can:
				_glow(ring, 1.0, 3.0, 1.6)
			draw_colored_polygon(_outline(n, 5.0), Color(0.03, 0.03, 0.03))
			draw_colored_polygon(pts, Color(0.9, 0.9, 0.9) if has else Color(0.23, 0.23, 0.23) if can else Color(0.115, 0.115, 0.115))
			if not has:
				draw_polyline(ring, Color(1, 1, 1, 1.0 if can else 0.22), 3.0 if can else 1.5, true)
			var s := _shape(n)
			Icons.pict(self, n.effect.keys()[0], spot(n), s[1] * (0.56 if s[0] == 0 else 0.42), Color(0.07, 0.07, 0.07) if has else Color(1, 1, 1, 0.95 if can else 0.34))
			if n.id == sel:
				var far := _outline(n, 10.0)
				far.append(far[0])
				draw_polyline(far, Color(1, 1, 1, 0.95), 2.0, true)
				var top: Vector2 = spot(n) - Vector2(0, s[1] + 26)
				for k in 2:
					draw_polyline(PackedVector2Array([top + Vector2(-10, -10 - k * 9), top + Vector2(0, -k * 9), top + Vector2(10, -10 - k * 9)]), Color(1, 1, 1, 1.0 - 0.5 * k), 3.0, true)
