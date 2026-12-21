## 레이드 HUD: 정보 표시 + 터치 입력. 시뮬레이션을 모르고 값만 받아 그리며, read_input()으로 입력을 넘긴다.
## 멀티터치는 손가락 번호별로 직접 추적한다 (이동하면서 사격하기 위해).
## 데스크톱 확인용 키: WASD 이동, Space 사격, R 재장전, H 치료, E 수색, Tab 무기 교체.
extends CanvasLayer

const Style = preload("res://scenes/ui/ui_style.gd")

const STICK_RADIUS := 70.0


## 원형 터치 버튼
class Pad extends Control:
	var text := ""
	var radius := 40.0
	var held := false
	var enabled := true
	var _edge := false

	func _init(p_text: String, p_radius: float) -> void:
		text = p_text
		radius = p_radius
		custom_minimum_size = Vector2.ONE * radius * 2.0
		size = custom_minimum_size
		mouse_filter = MOUSE_FILTER_IGNORE

	func hit(p: Vector2) -> bool:
		return enabled and p.distance_to(global_position + size / 2.0) <= radius

	func set_held(v: bool) -> void:
		if v and not held:
			_edge = true
		held = v
		queue_redraw()

	## 눌린 순간 한 번만 true
	func take_edge() -> bool:
		var e := _edge
		_edge = false
		return e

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
		draw_arc(o - global_position, STICK_RADIUS, 0, TAU, 48, Color(1, 1, 1, 0.3), 2.0, true)
		draw_circle(k - global_position, 28, Color(1, 1, 1, 0.35 if active else 0.18))


var _root: Control
var _stick: Stick
var _pads := {}          # 이름 -> Pad
var _fingers := {}       # 손가락 번호 -> "stick" | 패드 이름
var _keys_prev := {}
var _hp: ProgressBar
var _stamina: ProgressBar
var _time: Label
var _arrow: Label
var _extract: Label
var _weapon: Label
var _ammo: Label
var _bag: Label
var _progress: ProgressBar
var _progress_label: Label
var _feed: VBoxContainer
var _flash: ColorRect


func _ready() -> void:
	_root = Control.new()
	_root.theme = Style.make_theme()
	_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_root)
	_root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var view := _root.get_viewport_rect().size
	var m := Style.safe_margins(_root)

	_flash = ColorRect.new()
	_flash.color = Color(0, 0, 0, 0)
	_flash.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root.add_child(_flash)
	_flash.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

	# 왼쪽 위: 체력·스태미나
	var vitals := _panel(Vector2(m.left, m.top), 260)
	_hp = _bar(vitals, "체력")
	_stamina = _bar(vitals, "스태미나")

	# 가운데 위: 남은 시간, 탈출 방향
	var mid := VBoxContainer.new()
	mid.alignment = BoxContainer.ALIGNMENT_CENTER
	_root.add_child(mid)
	mid.position = Vector2(view.x / 2.0 - 100, m.top)
	mid.size = Vector2(200, 80)
	_time = _center_label(mid, 30)
	var row := HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	mid.add_child(row)
	_arrow = Style.label("▲", 22)
	_arrow.pivot_offset = Vector2(8, 14)
	row.add_child(_arrow)
	_extract = Style.label("", 16, Style.DIM)
	row.add_child(_extract)

	# 오른쪽 위: 무기·탄약·배낭
	var gear := _panel(Vector2(view.x - m.right - 240, m.top), 240)
	_weapon = Style.label("", 16, Style.DIM)
	gear.add_child(_weapon)
	_ammo = Style.label("", 30)
	gear.add_child(_ammo)
	_bag = Style.label("", 15, Style.DIM)
	gear.add_child(_bag)

	# 오른쪽 가운데: 획득 알림
	_feed = VBoxContainer.new()
	_feed.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root.add_child(_feed)
	_feed.position = Vector2(view.x - m.right - 240, 200)

	# 가운데 아래: 진행 막대 (재장전·치료·수색·탈출)
	var prog := VBoxContainer.new()
	_root.add_child(prog)
	prog.position = Vector2(view.x / 2.0 - 120, view.y - m.bottom - 150)
	prog.size = Vector2(240, 50)
	_progress_label = _center_label(prog, 18)
	_progress = ProgressBar.new()
	_progress.show_percentage = false
	_progress.custom_minimum_size = Vector2(240, 8)
	_style_bar(_progress)
	prog.add_child(_progress)

	# 조작부
	_stick = Stick.new()
	_stick.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root.add_child(_stick)
	_stick.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_stick.home = Vector2(m.left + 130, view.y - m.bottom - 130)
	var fire_at := Vector2(view.x - m.right - 120, view.y - m.bottom - 120)
	_pad("fire", "사격", 72, fire_at)
	_pad("reload", "재장전", 38, fire_at + Vector2(-150, 30))
	_pad("interact", "수색", 38, fire_at + Vector2(-120, -100))
	_pad("heal", "치료", 38, fire_at + Vector2(-10, -160))
	_pad("swap", "교체", 32, fire_at + Vector2(-230, 60))


# ---------- 입력 ----------

func _input(event: InputEvent) -> void:
	if event is InputEventScreenTouch:
		if event.pressed:
			var target := _target_at(event.position)
			if target == "":
				return
			_fingers[event.index] = target
			if target == "stick":
				_stick.press(event.position)
			else:
				_pads[target].set_held(true)
		elif _fingers.has(event.index):
			var target: String = _fingers[event.index]
			_fingers.erase(event.index)
			if target == "stick":
				_stick.release()
			else:
				_pads[target].set_held(false)
	elif event is InputEventScreenDrag and _fingers.get(event.index) == "stick":
		_stick.drag(event.position)


func _target_at(p: Vector2) -> String:
	for name in _pads:
		if _pads[name].hit(p):
			return name
	if p.x < _root.get_viewport_rect().size.x * 0.45 and p.y > 160:
		return "stick"
	return ""


func read_input() -> Dictionary:
	var keys := Vector2(
		float(Input.is_physical_key_pressed(KEY_D)) - float(Input.is_physical_key_pressed(KEY_A)),
		float(Input.is_physical_key_pressed(KEY_S)) - float(Input.is_physical_key_pressed(KEY_W)))
	var move := _stick.value() if _stick.active else keys.limit_length(1.0)
	return {
		"move": move,
		"fire": _pads.fire.held or Input.is_physical_key_pressed(KEY_SPACE),
		"interact": _pads.interact.held or Input.is_physical_key_pressed(KEY_E),
		"reload": _pads.reload.take_edge() or _key_edge(KEY_R),
		"heal": _pads.heal.take_edge() or _key_edge(KEY_H),
		"swap": _pads.swap.take_edge() or _key_edge(KEY_TAB),
	}


func _key_edge(key: Key) -> bool:
	var now := Input.is_physical_key_pressed(key)
	var edge: bool = now and not _keys_prev.get(key, false)
	_keys_prev[key] = now
	return edge


# ---------- 표시 ----------

func show_state(s: Dictionary, events: Array) -> void:
	_hp.max_value = s.hp_max
	_hp.value = s.hp
	_stamina.max_value = s.stamina_max
	_stamina.value = s.stamina
	var t := maxi(0, int(ceil(s.time_left)))
	_time.text = "%02d:%02d" % [t / 60, t % 60]
	var v: Vector2 = s.extract_vec
	_arrow.rotation = atan2(v.x, -v.y)  # 지도 +y = 화면 아래
	_extract.text = " 탈출 %dm" % int(v.length())
	_weapon.text = s.weapon
	_ammo.text = "%d / %d" % [s.mag, s.reserve]
	_bag.text = "배낭 " + s.bag
	_pads.interact.enabled = s.can_interact
	_pads.heal.enabled = s.can_heal
	_pads.swap.enabled = s.can_swap
	for p in _pads.values():
		p.queue_redraw()
	_progress.get_parent().visible = not s.progress.is_empty()
	if not s.progress.is_empty():
		_progress_label.text = s.progress.label
		_progress.value = s.progress.ratio * 100.0
	for e in events:
		match e.type:
			"player_hit":
				_flash.color.a = 0.45
			"loot":
				_notify("+%s ×%d" % [e.name, e.qty])
			"bag_full":
				_notify("배낭이 가득 찼습니다")
	_flash.color.a = maxf(0.0, _flash.color.a - 0.03)


func _notify(text: String) -> void:
	var l := Style.label(text, 16)
	_feed.add_child(l)
	get_tree().create_timer(2.5).timeout.connect(l.queue_free)


# ---------- 만들기 도우미 ----------

func _pad(name: String, text: String, radius: float, center: Vector2) -> void:
	var p := Pad.new(text, radius)
	_root.add_child(p)
	p.position = center - p.size / 2.0
	_pads[name] = p


func _panel(pos: Vector2, width: float) -> VBoxContainer:
	var panel := PanelContainer.new()
	panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root.add_child(panel)
	panel.position = pos
	panel.custom_minimum_size.x = width
	var v := VBoxContainer.new()
	panel.add_child(v)
	return v


func _bar(parent: Control, title: String) -> ProgressBar:
	parent.add_child(Style.label(title, 13, Style.DIM))
	var b := ProgressBar.new()
	b.show_percentage = false
	b.custom_minimum_size = Vector2(0, 10)
	_style_bar(b)
	parent.add_child(b)
	return b


func _style_bar(b: ProgressBar) -> void:
	for part in [["background", 0.1], ["fill", 0.85]]:
		var box := Style.box(Color(1, 1, 1, part[1]), Color.TRANSPARENT, 0, 2)
		box.set_content_margin_all(0)
		b.add_theme_stylebox_override(part[0], box)


func _center_label(parent: Control, size: int) -> Label:
	var l := Style.label("", size)
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	parent.add_child(l)
	return l
