## 레이드 HUD: 체력·시간·무기·진행·알림을 표시하고, 조작부(raid_controls)·창(raid_window)·일시정지 메뉴(pause_menu)를 한 화면으로 묶는다.
## 시뮬레이션을 모르고 값만 받아 그린다. 입력은 controls.read(), 창에서 고른 일은 window의 신호로 나간다.
## 데스크톱 확인용 키: I 가방, Esc 일시정지·닫기 (나머지는 raid_controls.gd).
extends CanvasLayer

signal bag_requested
signal mate_requested  # 동료의 인벤토리

const Style = preload("res://scenes/ui/ui_style.gd")
const TouchControls = preload("res://scenes/ui/touch_controls.gd")
const Marks = preload("res://scenes/raid/raid_marks.gd")
const FxOverlay = preload("res://scenes/raid/fx_overlay.gd")
const RaidControls = preload("res://scenes/raid/raid_controls.gd")
const RaidWindow = preload("res://scenes/raid/raid_window.gd")
const StoryPanel = preload("res://scenes/raid/story_panel.gd")
const PauseMenu = preload("res://scenes/raid/pause_menu.gd")

const DRONE_NOTES := {"signal": "여기서는 드론 신호가 닿지 않습니다", "empty": "드론 배터리가 없습니다", "broken": "드론이 고장 났습니다 · 수리 키트 필요", "docked": "드론을 회수했습니다",
	"dead": "드론 배터리가 떨어져 내려앉았습니다", "crash": "드론이 부서져 떨어졌습니다"}
const ORDER_W := 104.0
const STORM_SEC := 60.0  # 남은 시간이 이보다 적으면 폭풍 경고 (raid.gd의 폭풍 연출과 같이 켜진다)

var db: Dictionary       # add_child 전에 넣는다
var vibration := true    # 설정: 진동 (add_child 전에 넣는다)
var home := false        # 거점: 시간 자리에 방 이름(place)을 보여 주고, 일시정지 메뉴에서 메인 메뉴로 나간다 (add_child 전에 넣는다)
var place := ""
var calm := false:       # 거점의 사격장 밖: 무기 정보와 무기를 쓰는 버튼을 숨긴다
	set(v):
		calm = v
		controls.calm = v
		for c in _armed:
			c.visible = not v
var damage_numbers := true  # 설정: 데미지 숫자 (add_child 전에 넣는다)
var mate := false        # 동료와 함께 나왔는지 (add_child 전에 넣는다)
var condition := ""      # 시간·날씨 이름
var settings := {}       # 조작키 설정: left_hand, button_scale, controls (add_child 전에 넣는다)
var fx: FxOverlay        # 히트마커·데미지 숫자·피격 방향·화면 밖 화살표 (raid.gd가 채운다)
var stage := Rect2()     # 캐릭터의 발이 머물 화면 영역: 조작키와 위쪽 정보에 가리지 않는 안쪽 (raid.gd가 카메라를 밀 때 쓴다)
var controls := RaidControls.new()  # 스틱·버튼. 입력은 controls.read()
var window := RaidWindow.new()      # 가방·전리품·층 선택 창
var story := StoryPanel.new()       # 스토리 연출의 대사. 보이는 동안 나머지 HUD는 숨는다
var menu := PauseMenu.new()

var _root: Control
var _armed: Array = []   # calm이면 숨는 것
var _aim_view: Marks.AimView
var _ring: Marks.Ring
var _bars: Marks.HealthBars
var _hp: ProgressBar
var _hp_text: Label
var _status: Label
var _stamina: ProgressBar
var _battery: ProgressBar  # 떠 있는 드론의 배터리
var _ally: PanelContainer   # 함께 온 동료: 이름, 하는 일, 체력. 누르면 인벤토리 (raid_controls.gd)
var _order: PanelContainer  # 그 옆의 명령 버튼: 지금 명령을 보여 주고, 누를 때마다 바뀐다
var _order_name: Label
var _ally_name: Label
var _ally_what: Label
var _ally_hp: ProgressBar
var _caption: Label
var _time: Label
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
	_fill(_flash)

	# 왼쪽 위: 체력·스태미나
	var vitals := _panel(Vector2(m.left, m.top), 260)
	_hp = _bar(vitals, "체력")
	_hp_text = vitals.get_child(0)
	_stamina = _bar(vitals, "스태미나")
	_battery = _bar(vitals, "드론 배터리")
	_status = Style.label("", 15)  # 출혈·진통제·과적 중 가장 급한 것 한 줄
	vitals.add_child(_status)

	# 그 아래: 동료. 체력 판의 줄 수가 달라지면 따라 움직인다 (show_state)
	var pal := _panel(Vector2(m.left, m.top + 100), 260)
	_ally = pal.get_parent()
	var line := HBoxContainer.new()
	pal.add_child(line)
	_ally_name = Style.label("", 16)
	_ally_name.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	line.add_child(_ally_name)
	_ally_what = Style.label("", 14, Style.DIM)
	line.add_child(_ally_what)
	_ally_hp = _bar(pal, "")
	pal.get_child(1).free()  # 막대의 제목은 윗줄이 대신한다
	_ally_hp.custom_minimum_size.y = 14
	_ally.visible = false
	_order = PanelContainer.new()
	_order.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_order.custom_minimum_size = Vector2(ORDER_W, 0)
	_root.add_child(_order)
	_order_name = Style.label("", 17)
	_order_name.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_order_name.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_order.add_child(_order_name)
	_order.visible = false

	# 가운데 위: 시간·날씨, 남은 시간
	var mid := VBoxContainer.new()
	mid.alignment = BoxContainer.ALIGNMENT_CENTER
	_root.add_child(mid)
	mid.add_theme_constant_override("separation", 0)
	mid.position = Vector2(view.x / 2.0 - 100, m.top - 4)
	mid.size = Vector2(200, 80)
	_caption = _center_label(mid, 15)
	_time = _center_label(mid, 30)

	# 오른쪽 위: 무기·탄약·배낭
	var gear := _panel(Vector2(view.x - m.right - 240, m.top), 240)
	_weapon = Style.label("", 16, Style.DIM)
	gear.add_child(_weapon)
	_ammo = Style.label("", 30)
	gear.add_child(_ammo)
	_bag = Style.label("", 15, Style.DIM)
	_bag.visible = not home
	gear.add_child(_bag)

	# 가운데 위, 시간 아래: 획득 알림 (오른쪽은 사격 버튼 자리)
	_feed = VBoxContainer.new()
	_feed.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_feed.alignment = BoxContainer.ALIGNMENT_BEGIN
	_root.add_child(_feed)
	_feed.position = Vector2(view.x / 2.0 - 160, m.top + 74)
	_feed.size = Vector2(320, 0)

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

	_aim_view = Marks.AimView.new()
	_fill(_aim_view)
	_ring = Marks.Ring.new()
	_ring.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_ring.visible = false
	_root.add_child(_ring)
	_bars = Marks.HealthBars.new()
	_fill(_bars)
	fx = FxOverlay.new()
	fx.numbers = damage_numbers
	_fill(fx)

	# 오른쪽 위, 정보 패널 옆: 일시정지·가방
	_armed = [gear.get_parent(), _button("Ⅱ", Vector2(view.x - m.right - 240 - 68, m.top), _open_menu),
			_button("가방", Vector2(view.x - m.right - 240 - 68, m.top + 64), bag_requested.emit)]

	# 조작부: 자리와 크기는 설정의 조작키 편집과 같은 계산을 쓴다
	var keys := TouchControls.layout(view, m, settings)
	_fill(controls)
	controls.vibration = vibration
	controls.setup(keys, db.rules, gear.get_parent(), _ally, _order)  # 무기 정보를 누르면 무기 교체, 동료 판을 누르면 동료의 인벤토리
	controls.bag_requested.connect(bag_requested.emit)
	controls.pause_requested.connect(_open_menu)
	controls.mate_requested.connect(mate_requested.emit)
	fx.exit_area = _free_area(view, Rect2(m.left + 20.0, m.top + 140.0, view.x - m.left - m.right - 40.0, view.y - m.top - m.bottom - 310.0), keys)
	stage = Rect2(fx.exit_area.position.x, m.top + 150.0, fx.exit_area.size.x, view.y - m.top - m.bottom - 194.0)  # 맨 아래에 서면 진행 막대보다 아래고, 발밑에 뒤쪽 적 화살표가 들어갈 자리가 남는다
	if mate:  # 동료 판 아래에서만
		fx.exit_area = fx.exit_area.grow_side(SIDE_TOP, -80.0)

	# 창과 메뉴는 맨 위. 비어 있을 때는 화면을 막지 않는다
	_fill(window)
	window.db = db
	window.closed.connect(_cover.bind(false))
	_fill(story)
	_fill(menu)
	menu.home = home


## 화면 전체를 덮는 부품 하나. 누르는 것은 뒤로 흘려보낸다
func _fill(c: Control) -> void:
	c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root.add_child(c)
	c.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)


## 탈출 표시가 움직일 영역: 위쪽 정보와 진행 막대 사이(area)에서, 걸리는 조작키마다 가장 적게 잃는 쪽을 잘라 낸다.
## 화면 가운데(캐릭터 둘레)는 남긴다: 조작키를 거기 두었을 때만 겹칠 수 있다
static func _free_area(view: Vector2, area: Rect2, keys: Dictionary) -> Rect2:
	var keep := Rect2(view / 2.0 - Vector2(200, 110), Vector2(400, 220))
	for k in keys.values():
		var r := Rect2(k.at, Vector2.ZERO).grow(k.r + 20.0)
		if not area.intersects(r):
			continue
		var cuts := []  # [잃는 넓이, 변, 줄일 길이]
		if r.end.x <= keep.position.x:
			cuts.append([(r.end.x - area.position.x) * area.size.y, SIDE_LEFT, r.end.x - area.position.x])
		if r.position.x >= keep.end.x:
			cuts.append([(area.end.x - r.position.x) * area.size.y, SIDE_RIGHT, area.end.x - r.position.x])
		if r.end.y <= keep.position.y:
			cuts.append([(r.end.y - area.position.y) * area.size.x, SIDE_TOP, r.end.y - area.position.y])
		if r.position.y >= keep.end.y:
			cuts.append([(area.end.y - r.position.y) * area.size.x, SIDE_BOTTOM, area.end.y - r.position.y])
		cuts.sort_custom(func(x, y): return x[0] < y[0])
		if not cuts.is_empty():
			area = area.grow_side(cuts[0][1], -cuts[0][2])
	return area


# ---------- 입력 ----------

func _input(event: InputEvent) -> void:
	if not visible:  # 거점 위에 시설 화면이 떠 있다
		return
	if event is InputEventKey and event.pressed and not event.echo:
		if event.physical_keycode == KEY_ESCAPE:
			_back()
		elif event.physical_keycode == KEY_I and not menu.is_open and not story.visible and not calm:
			if window.is_open:
				window.close()
			else:
				bag_requested.emit()
	if not _covered():
		controls.touch(event)


## 앱이 뒤로 가면 자동으로 일시정지
func _notification(what: int) -> void:
	if not visible:
		return
	if what == NOTIFICATION_APPLICATION_PAUSED or what == NOTIFICATION_APPLICATION_FOCUS_OUT:
		if _root and not menu.is_open:
			_open_menu()
	elif what == NOTIFICATION_WM_GO_BACK_REQUEST:  # Android 뒤로 가기
		_back()


func _back() -> void:
	if menu.is_open:
		menu.close()
	elif story.visible:
		story.close()
	elif window.is_open:
		window.close()
	else:
		_open_menu()


# ---------- 표시 ----------

func show_state(s: Dictionary, events: Array) -> void:
	_hp.max_value = s.hp_max
	_hp.value = s.hp
	_hp_text.text = "체력 %d" % maxi(0, ceili(s.hp))
	_status.text = s.status
	_status.visible = s.status != ""
	_stamina.max_value = s.stamina_max
	_stamina.value = s.stamina
	_stamina.modulate.a = 0.4 if s.tired else 1.0  # 지침: 다시 밝아질 때까지 전력질주 못 함
	_battery.value = s.drone.get("charge", 0.0) * 100.0
	_battery.visible = s.drone.get("state", "") != ""
	_battery.get_parent().get_child(_battery.get_index() - 1).visible = _battery.visible
	_ally.visible = not s.ally.is_empty() and not window.is_open and not calm
	_order.visible = _ally.visible
	if _ally.visible:
		var above: Control = _hp.get_parent().get_parent()
		_ally.position.y = above.position.y + above.get_combined_minimum_size().y + 10.0
		_ally_name.text = s.ally.name
		_ally_what.text = s.ally.what
		_ally_hp.value = s.ally.hp * 100.0
		_order.position = _ally.position + Vector2(_ally.size.x + 8.0, 0)
		_order.size.y = _ally.size.y
		if _order_name.text != RaidControls.ORDER_NAMES[s.ally.order]:
			_order_name.text = RaidControls.ORDER_NAMES[s.ally.order]
			_order.add_theme_stylebox_override("panel", Style.box(Style.CELL, Style.LINE if s.ally.order == "follow" else Style.ACCENT, 1))
		_order.modulate.a = 1.0 if s.ally.up else 0.4
	var t := maxi(0, int(ceil(s.time_left)))
	_time.text = place if home else "%02d:%02d" % [t / 60, t % 60]
	_caption.text = condition if home else "⚠ 폭풍이 몰려온다" if s.time_left <= STORM_SEC else ("%s · 폭풍까지" % condition if condition != "" else "폭풍까지")
	window.time = "" if home else ("⚠ " if s.time_left <= STORM_SEC else "") + _time.text
	_weapon.text = s.weapon
	_ammo.text = "근접" if s.melee else "%d / %d" % [s.mag, s.reserve]
	_bag.text = "배낭 " + s.bag
	controls.show_state(s, window.is_open)
	_progress.get_parent().visible = not s.progress.is_empty() and not window.is_open
	if not s.progress.is_empty():
		_progress_label.text = s.progress.label
		_progress.value = s.progress.ratio * 100.0
	for e in events:
		match e.type:
			"player_hit":
				_flash.color.a = 0.45
			"loot":
				_notify("+%s ×%d" % [e.name, e.qty])
			"mate_loot":
				_notify("%s +%s ×%d" % [s.ally.name, e.name, e.qty])
			"bag_full":
				_notify("배낭이 가득 찼습니다")
			"lift_blocked":
				_notify("문간이 비어야 문이 닫힙니다")
			"locked":
				_notify("잠겨 있습니다 · %s 필요" % e.name)
			"power":
				if e.here:
					_notify("전원 켜짐" if e.on else "전원 꺼짐")
			"unlocked":
				_notify("%s로 문을 열었습니다" % e.name)
			"ally":
				_notify("%s %s" % [s.ally.name, "쓰러짐" if e.what == "down" else "부상"])
			"drone":
				_notify(DRONE_NOTES[e.what])
	_flash.color.a = maxf(0.0, _flash.color.a - 0.03)


## 화면 좌표로 받은 사격각. 빈 사전이면 숨긴다.
func show_aim(a: Dictionary) -> void:
	_aim_view.visible = not a.is_empty() and not _covered()
	if not _aim_view.visible:
		return
	for k in ["origin", "fan", "end", "foot", "story", "on_enemy", "laser"]:
		_aim_view.set(k, a[k])
	_aim_view.queue_redraw()


func show_health_bars(items: Array) -> void:
	_bars.visible = not _covered() and not calm
	fx.visible = _bars.visible
	_bars.items = items
	_bars.queue_redraw()


## screen_pos가 null이면 숨긴다. ratio: -1 대기, 0~1 수색 진행
func show_ring(screen_pos, ratio: float) -> void:
	_ring.visible = screen_pos != null and not _covered()
	if _ring.visible:
		_ring.position = screen_pos
		_ring.ratio = ratio
		_ring.queue_redraw()


# ---------- 창 ----------

## 가방 창. loot가 null이면 열린 상자가 없어 전리품은 안 뜬다. mate: 함께 온 동료의 짐 (AllyBag.view), trade: 그 자리에 동료의 인벤토리를 띄울지. 열려 있으면 내용만 다시 그린다. note: 하지 못한 이유 한 줄
func show_window(loadout: Dictionary, loot, note := "", mate_bag := {}, trade := false) -> void:
	_cover(true)
	_time.get_parent().visible = false  # 남은 시간은 창의 제목 줄에 있다
	window.show_bag(loadout, loot, note, mate_bag, trade)


## 엘리베이터 안의 층 선택
func show_lift(floors: int, at: int) -> void:
	_cover(true)
	window.show_lift(floors, at)


## 대사를 띄운다. 끝나면 story.is_open이 꺼지고, 카메라가 돌아온 뒤 hide_story를 부른다
func show_story(who: String, lines: Array) -> void:
	_cover(true)
	_time.get_parent().visible = false
	_flash.color.a = 0.0
	story.open(who, lines)


func hide_story() -> void:
	story.visible = false
	_cover(false)


func _open_menu() -> void:
	controls.release_all()
	menu.open()


## 창이나 메뉴가 떠 있어 게임 화면을 조작할 수 없는지
func _covered() -> bool:
	return window.is_open or menu.is_open or story.visible


## 창이 떠 있는 동안 남은 시간과 피격 표시만 남기고 HUD를 숨긴다
func _cover(on: bool) -> void:
	if on:
		controls.release_all()
	for c in _root.get_children():
		if c not in [window, story, menu, _flash, _time.get_parent()]:
			c.visible = not on and (mate or c not in [_ally, _order])
	_time.get_parent().visible = true
	_progress.get_parent().visible = false  # 다음 show_state가 상황에 맞게 다시 켠다


func _notify(text: String) -> void:
	var l := Style.label(text, 16)
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_feed.add_child(l)
	get_tree().create_timer(2.5).timeout.connect(l.queue_free)


# ---------- 만들기 도우미 ----------

func _button(text: String, pos: Vector2, on_press: Callable) -> Button:
	var b := Button.new()
	b.text = text
	b.focus_mode = Control.FOCUS_NONE
	b.custom_minimum_size = Vector2(60, 56)
	b.position = pos
	b.pressed.connect(on_press)
	_root.add_child(b)
	return b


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
