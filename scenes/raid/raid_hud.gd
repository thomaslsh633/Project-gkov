## 레이드 HUD: 정보 표시 + 터치 입력. 시뮬레이션을 모르고 값만 받아 그리며, read_input()으로 입력을 넘긴다.
## 멀티터치는 손가락 번호별로 직접 추적한다 (이동하면서 사격하기 위해).
## 조작: 왼쪽 스틱 이동(안쪽 = 조용히 걷기), 오른쪽 스틱 조준·사격(바깥 링 = 사격), 버튼 상호작용·재장전·치료·구르기.
## 상호작용 버튼은 대상 가까이에서만 켜지고, 무기 교체는 오른쪽 위 무기 정보를 누른다.
## 데스크톱 확인용 키: WASD 이동(Ctrl 걷기), 방향키 조준+사격, Space 바라보는 쪽 사격, Shift 구르기,
## R 재장전, H 치료, E 수색, Tab 무기 교체, I 가방, Esc 일시정지.
## 창(가방·전리품)과 일시정지 메뉴도 여기서 그린다. 칸을 누르면 transfer_requested만 보내고 결과는 받는 쪽이 다시 넘겨준다.
extends CanvasLayer

signal transfer_requested(from: String, index: int)  # from: loot | backpack | pouch
signal window_closed
signal bag_requested
signal take_all_requested
signal move_requested(from: String, index: int, to: String, to_index: int)  # 끌어 놓기
signal drop_requested(from: String, index: int)                           # 창 밖으로 끌어 버리기
signal abandon_requested

const Style = preload("res://scenes/ui/ui_style.gd")
const ItemCell = preload("res://scenes/ui/item_cell.gd")
const HideoutLogic = preload("res://scenes/hideout/hideout_logic.gd")
const Loadout = preload("res://core/loadout.gd")

const STICK_RADIUS := 70.0
const WINDOW_W := 380.0  # 가방·전리품 창 너비 (칸 5개)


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


## 사격각: 탄퍼짐만큼 벌어진 반투명 부채꼴 하나. 멈춰 겨눌수록 좁아져 끝내 한 줄의 사격선이 된다.
## 면은 아주 옅게, 테두리 선은 조금 진하게. 맞는 적이 있으면 진해진다. 조준 중이 아니면 그리지 않는다.
class AimView extends Control:
	const LINE_PX := 3.0  # 끝 폭이 이보다 좁으면 선으로 그린다
	var origin := Vector2.ZERO
	var left := Vector2.ZERO
	var right := Vector2.ZERO
	var end := Vector2.ZERO
	var on_enemy := false

	func _draw() -> void:
		var edge := Color(1, 1, 1, 0.6 if on_enemy else 0.42)
		if left.distance_to(right) < LINE_PX:
			draw_line(origin, end, edge, 2.0, true)
			return
		draw_colored_polygon(PackedVector2Array([origin, left, right]), Color(1, 1, 1, 0.12 if on_enemy else 0.07))
		draw_polyline(PackedVector2Array([origin, left, right, origin]), edge, 1.5, true)


## 상호작용 표시: 대상 한가운데 작은 흰 원. 수색이 진행되면 차오르고 끝나면 꽉 찬 원
class Ring extends Control:
	const R := 10.0
	var ratio := -1.0

	func _draw() -> void:
		draw_circle(Vector2.ZERO, R, Color(0, 0, 0, 0.3))
		draw_arc(Vector2.ZERO, R, 0, TAU, 32, Color(1, 1, 1, 0.95), 2.0, true)
		if ratio >= 1.0:
			draw_circle(Vector2.ZERO, R, Color(1, 1, 1, 0.9))
		elif ratio > 0.0:
			var pts := PackedVector2Array([Vector2.ZERO])
			for i in 25:
				pts.append(Vector2.from_angle(-PI / 2.0 + TAU * ratio * i / 24.0) * (R - 1.0))
			draw_colored_polygon(pts, Color(1, 1, 1, 0.8))


## 가방·전리품 창의 칸: 누르면 빠른 이동, 끌어서 다른 칸에 놓으면 그 자리로 옮긴다
class DragCell extends ItemCell:
	var hud: CanvasLayer
	var src := ""
	var index := -1
	var stack = null

	func _get_drag_data(_at: Vector2) -> Variant:
		if stack == null:
			return null
		var preview := ItemCell.new()
		preview.setup(stack, hud.db, false)
		preview.modulate.a = 0.8
		set_drag_preview(preview)
		return {"src": src, "index": index}

	func _can_drop_data(_at: Vector2, data: Variant) -> bool:
		return data is Dictionary and data.has("src")

	func _drop_data(_at: Vector2, data: Variant) -> void:
		if data.src != src or data.index != index:
			hud.move_requested.emit(data.src, data.index, src, index)


## 창 바깥(게임 화면 쪽): 가방 칸을 여기에 놓으면 바닥에 버린다
class DropZone extends Control:
	var hud: CanvasLayer

	func _can_drop_data(_at: Vector2, data: Variant) -> bool:
		return data is Dictionary and data.get("src") in ["backpack", "pouch"]

	func _drop_data(_at: Vector2, data: Variant) -> void:
		hud.drop_requested.emit(data.src, data.index)


## 캐릭터 머리 위 체력 막대들. items: [{pos: 머리 꼭대기의 화면 좌표, ratio: 0~1}]
## 머리에서 GAP만큼 띄워 캐릭터를 가리지 않는다.
class HealthBars extends Control:
	const W := 40.0
	const H := 4.0
	const GAP := 14.0
	var items: Array = []

	func _draw() -> void:
		for it in items:
			var r := Rect2(it.pos - Vector2(W / 2.0, H + GAP), Vector2(W, H))
			draw_rect(r, Color(0, 0, 0, 0.55))
			draw_rect(Rect2(r.position, Vector2(W * clampf(it.ratio, 0.0, 1.0), H)), Color(1, 1, 1, 0.9))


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


var db: Dictionary       # 아이템 이름 표시용. add_child 전에 넣는다
var paused := false
var window_open := false

var _root: Control
var _aim_view: AimView
var _ring: Ring
var _bars: HealthBars
var _aim_stick: Stick
var _aim_release := false
var _swap_edge := false
var _was_armed := false
var _gear_panel: Control
var _window: Control
var _menu: Control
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
	_gear_panel = gear.get_parent()  # 누르면 무기 교체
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

	_aim_view = AimView.new()
	_aim_view.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root.add_child(_aim_view)
	_aim_view.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_ring = Ring.new()
	_ring.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_ring.visible = false
	_root.add_child(_ring)
	_bars = HealthBars.new()
	_bars.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root.add_child(_bars)
	_bars.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

	# 오른쪽 위, 정보 패널 옆: 일시정지·가방
	_button("Ⅱ", Vector2(view.x - m.right - 240 - 68, m.top), _open_menu)
	_button("가방", Vector2(view.x - m.right - 240 - 68, m.top + 64), bag_requested.emit)

	# 조작부
	_stick = Stick.new()
	_stick.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root.add_child(_stick)
	_stick.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_stick.home = Vector2(m.left + 130, view.y - m.bottom - 130)
	_stick.zone = float(db.rules.controls.walk_zone)
	_aim_stick = Stick.new()
	_aim_stick.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root.add_child(_aim_stick)
	_aim_stick.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_aim_stick.home = Vector2(view.x - m.right - 150, view.y - m.bottom - 130)
	_aim_stick.zone = float(db.rules.controls.fire_on)
	# 버튼은 조준 스틱 왼쪽 위로 둥글게: 엄지를 스틱에서 살짝 옮겨 누른다
	var at := _aim_stick.home
	_pad("reload", "재장전", 40, at + Vector2(-175, 40))
	_pad("roll", "구르기", 40, at + Vector2(-150, -95))
	_pad("heal", "치료", 40, at + Vector2(-30, -175))
	_pad("interact", "상호작용", 44, at + Vector2(70, -175))  # 치료 오른쪽 옆


# ---------- 입력 ----------

func _input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo:
		if event.physical_keycode == KEY_ESCAPE:
			_back()
		elif event.physical_keycode == KEY_I and not paused:
			if window_open:
				close_window()
			else:
				bag_requested.emit()
	if paused or window_open:
		return
	if event is InputEventScreenTouch:
		if event.pressed:
			var target := _target_at(event.position)
			if target == "":
				return
			_fingers[event.index] = target
			match target:
				"stick":
					_stick.press(event.position)
				"aim":
					_aim_stick.press(event.position)
				"gear":
					_swap_edge = true
				_:
					_pads[target].set_held(true)
		elif _fingers.has(event.index):
			var target: String = _fingers[event.index]
			_fingers.erase(event.index)
			match target:
				"stick":
					_stick.release()
				"aim":
					_aim_release = true  # 마지막 위치는 read_input이 한 번 더 넘긴다 (단발형 발사)
				"gear":
					pass
				_:
					_pads[target].set_held(false)
	elif event is InputEventScreenDrag:
		match _fingers.get(event.index):
			"stick":
				_stick.drag(event.position)
			"aim":
				_aim_stick.drag(event.position)


func _target_at(p: Vector2) -> String:
	for name in _pads:
		if _pads[name].hit(p):
			return name
	if _gear_panel.get_global_rect().has_point(p):
		return "gear"
	var w := _root.get_viewport_rect().size.x
	if p.y > 160 and p.x < w * 0.45:
		return "stick"
	if p.y > 160 and p.x > w * 0.55:
		return "aim"
	return ""


func _release_all() -> void:
	_fingers.clear()
	_stick.release()
	_aim_stick.release()
	_aim_release = false
	for p in _pads.values():
		p.set_held(false)
		p.take_edge()


## 앱이 뒤로 가면 자동으로 일시정지
func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_PAUSED or what == NOTIFICATION_APPLICATION_FOCUS_OUT:
		if _root and not paused:
			_open_menu()
	elif what == NOTIFICATION_WM_GO_BACK_REQUEST:  # Android 뒤로 가기
		_back()


func _back() -> void:
	if paused:
		_close_menu()
	elif window_open:
		close_window()
	else:
		_open_menu()


func read_input() -> Dictionary:
	var keys := Vector2(
		float(Input.is_physical_key_pressed(KEY_D)) - float(Input.is_physical_key_pressed(KEY_A)),
		float(Input.is_physical_key_pressed(KEY_S)) - float(Input.is_physical_key_pressed(KEY_W))).limit_length(1.0)
	if Input.is_physical_key_pressed(KEY_CTRL):
		keys *= 0.4
	var arrows := Vector2(
		float(Input.is_physical_key_pressed(KEY_RIGHT)) - float(Input.is_physical_key_pressed(KEY_LEFT)),
		float(Input.is_physical_key_pressed(KEY_DOWN)) - float(Input.is_physical_key_pressed(KEY_UP))).limit_length(1.0)
	var release := _aim_release
	var aim := _aim_stick.value() if _aim_stick.active else arrows
	if release:
		_aim_release = false
		_aim_stick.release()
	var input := {
		"move": _stick.value() if _stick.active else keys,
		"aim": aim,
		"aim_release": release,
		"fire": Input.is_physical_key_pressed(KEY_SPACE),
		"interact": _pads.interact.take_edge() or Input.is_physical_key_pressed(KEY_E),
		"swap": _swap_edge or _key_edge(KEY_TAB),
		"reload": _pads.reload.take_edge() or _key_edge(KEY_R),
		"heal": _pads.heal.take_edge() or _key_edge(KEY_H),
		"roll": _pads.roll.take_edge() or _key_edge(KEY_SHIFT),
	}
	_swap_edge = false
	return input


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
	_pads.heal.enabled = s.can_heal
	_pads.interact.enabled = s.can_interact
	_pads.roll.enabled = s.can_roll
	if s.armed and not _was_armed:
		Input.vibrate_handheld(20)  # 사격 구간에 들어선 순간 짧게
	_was_armed = s.armed
	if _aim_stick.hot != s.armed:
		_aim_stick.hot = s.armed
		_aim_stick.queue_redraw()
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


## 화면 좌표로 받은 사격각. 빈 사전이면 숨긴다.
func show_aim(a: Dictionary) -> void:
	_aim_view.visible = not a.is_empty() and not window_open and not paused
	if not _aim_view.visible:
		return
	for k in ["origin", "left", "right", "end", "on_enemy"]:
		_aim_view.set(k, a[k])
	_aim_view.queue_redraw()


func show_health_bars(items: Array) -> void:
	_bars.visible = not window_open and not paused
	_bars.items = items
	_bars.queue_redraw()


## screen_pos가 null이면 숨긴다. ratio: -1 대기, 0~1 수색 진행
func show_ring(screen_pos, ratio: float) -> void:
	_ring.visible = screen_pos != null and not window_open and not paused
	if _ring.visible:
		_ring.position = screen_pos
		_ring.ratio = ratio
		_ring.queue_redraw()


# ---------- 가방·전리품 창 ----------

## 왼쪽 가장자리에 가방(장비·배낭·주머니), 오른쪽 위에 전리품을 따로 띄우고 가운데는 게임 화면을 그대로 보여 준다.
## loot가 null이면 열린 상자가 없어 가방만 뜬다. 열려 있으면 내용만 다시 그린다.
func show_window(loadout: Dictionary, loot) -> void:
	_release_all()
	window_open = true
	if _window:
		_window.queue_free()
	_window = DropZone.new()
	_window.hud = self
	_root.add_child(_window)
	_window.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_set_controls_visible(false)
	var view := _root.get_viewport_rect().size
	var m := Style.safe_margins(_root)

	var bag := _window_panel(Vector2(m.left, m.top), Vector2(WINDOW_W, view.y - m.top - m.bottom))
	var head := HBoxContainer.new()
	bag.add_child(head)
	var title := Style.label("가방", 22)
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	head.add_child(title)
	var close := Button.new()
	close.text = "닫기"
	close.custom_minimum_size = Vector2(96, 48)
	close.pressed.connect(close_window)
	head.add_child(close)
	var eq := HBoxContainer.new()
	bag.add_child(eq)
	for slot in HideoutLogic.SLOT_NAMES:
		var c := ItemCell.new()
		eq.add_child(c)
		c.setup(loadout.equipment.get(slot), db, false, HideoutLogic.SLOT_NAMES[slot])
		c.mouse_filter = Control.MOUSE_FILTER_IGNORE  # 레이드 중 장비 교체는 하지 않는다
	for cont in ["backpack", "pouch"]:
		var cap := Loadout.capacity(loadout, db, cont)
		bag.add_child(Style.label("%s  %d/%d" % [HideoutLogic.CONTAINER_NAMES[cont], loadout[cont].size(), cap], 14, Style.DIM))
		_window_grid(bag, loadout[cont], cap, cont)
	bag.add_child(Style.label("누르면: 배낭 → %s, 주머니 → 배낭\n끌면: 원하는 칸으로 · 창 밖에 놓으면 바닥에 버림" % ("상자" if loot != null else "주머니"), 13, Style.DIM))

	if loot == null:
		return
	var right := _window_panel(Vector2(view.x - m.right - WINDOW_W, m.top), Vector2(WINDOW_W, 0))
	right.add_child(Style.label("전리품 (%d)" % loot.size(), 22))
	_window_grid(right, loot, ceili((loot.size() + 1) / 5.0) * 5, "loot")  # 빈 칸을 남겨 끌어 놓을 자리를 둔다
	if not loot.is_empty():
		right.add_child(Style.label("누르면 배낭으로 (가득 차면 주머니로)", 13, Style.DIM))
		var all := Button.new()
		all.text = "모두 가져가기"
		all.custom_minimum_size = Vector2(0, 52)
		all.pressed.connect(take_all_requested.emit)
		right.add_child(all)


func close_window() -> void:
	if _window:
		_window.queue_free()
		_window = null
	window_open = false
	_set_controls_visible(true)
	window_closed.emit()


## 창이 떠 있는 동안 남은 시간과 피격 표시만 남기고 HUD를 숨긴다
func _set_controls_visible(v: bool) -> void:
	for c in _root.get_children():
		if c not in [_window, _menu, _flash, _time.get_parent()]:
			c.visible = v
	_progress.get_parent().visible = false  # 다음 show_state가 상황에 맞게 다시 켠다


## 어두운 반투명 판 하나. 반환값은 내용을 넣을 VBox. size.y가 0이면 내용 높이에 맞춘다.
func _window_panel(pos: Vector2, size: Vector2) -> VBoxContainer:
	var panel := PanelContainer.new()
	panel.add_theme_stylebox_override("panel", Style.box(Color(0, 0, 0, 0.72), Style.LINE, 1, 8))
	_window.add_child(panel)
	panel.position = pos
	panel.custom_minimum_size = size
	panel.size = size
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 8)
	panel.add_child(v)
	return v


## capacity만큼 빈 칸을 채운다
func _window_grid(parent: Control, stacks: Array, capacity: int, src: String) -> void:
	# shortcut: 스크롤 없이 칸을 그대로 펼친다 (터치 스크롤과 끌어 놓기가 겹치지 않게). 큰 배낭(4줄 넘게)이 생기면 페이지 넘김을 붙인다
	var holder: Control = parent
	var grid := GridContainer.new()
	grid.columns = 5
	grid.add_theme_constant_override("h_separation", 6)
	grid.add_theme_constant_override("v_separation", 6)
	holder.add_child(grid)
	for i in maxi(stacks.size(), capacity):
		var c := DragCell.new()
		c.hud = self
		c.src = src
		c.index = mini(i, stacks.size())  # 빈 칸에 놓으면 맨 뒤로
		c.stack = stacks[i] if i < stacks.size() else null
		grid.add_child(c)
		c.setup(c.stack, db, false)
		c.pressed.connect(func(): transfer_requested.emit(src, i))


# ---------- 일시정지 ----------

func _open_menu() -> void:
	_release_all()
	paused = true
	_show_menu("일시정지", [["계속하기", _close_menu], ["레이드 포기", _confirm_abandon]])


func _confirm_abandon() -> void:
	_show_menu("레이드를 포기할까요?\n가져온 장비와 전리품을 모두 잃습니다.",
			[["포기", func(): abandon_requested.emit()], ["취소", _open_menu]])


func _close_menu() -> void:
	if _menu:
		_menu.queue_free()
		_menu = null
	paused = false


func _show_menu(title: String, items: Array) -> void:
	if _menu:
		_menu.queue_free()
	_menu = _overlay()
	var v := VBoxContainer.new()
	v.custom_minimum_size.x = 360
	v.add_theme_constant_override("separation", 12)
	var panel := PanelContainer.new()
	panel.add_child(v)
	_menu.get_child(0).add_child(panel)
	var l := Style.label(title, 22)
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	v.add_child(l)
	for it in items:
		var b := Button.new()
		b.text = it[0]
		b.custom_minimum_size = Vector2(0, 60)
		b.pressed.connect(it[1])
		v.add_child(b)


## 화면을 덮는 반투명 판 + 가운데 정렬 상자. 내용은 get_child(0)에 넣는다.
func _overlay() -> Control:
	var o := ColorRect.new()
	o.color = Color(0, 0, 0, 0.6)
	_root.add_child(o)
	o.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var center := CenterContainer.new()
	o.add_child(center)
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	return o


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


func _button(text: String, pos: Vector2, on_press: Callable) -> void:
	var b := Button.new()
	b.text = text
	b.focus_mode = Control.FOCUS_NONE
	b.custom_minimum_size = Vector2(60, 56)
	b.position = pos
	b.pressed.connect(on_press)
	_root.add_child(b)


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
