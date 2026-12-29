## 레이드 HUD: 정보 표시 + 터치 입력. 시뮬레이션을 모르고 값만 받아 그리며, read_input()으로 입력을 넘긴다.
## 멀티터치는 손가락 번호별로 직접 추적한다 (이동하면서 사격하기 위해).
## 조작: 왼쪽 스틱 이동(안쪽 = 조용히 걷기), 오른쪽 스틱 조준(방향만), 사격 버튼(상호작용 바로 위, 누르는 동안),
## 버튼 상호작용·재장전·구르기·퀵 1~3. 퀵 버튼에 지정한 약은 누르면 쓰고, 투척물은 누른 채 끌어 방향을 정하고 떼면 던진다.
## 취소는 치료·재장전 중에만. 투척을 그만두려면 취소 버튼 위까지 끌어가서 뗀다. 상호작용 버튼은 대상 가까이에서만 켜지고, 무기 교체는 오른쪽 위 무기 정보를 누른다.
## 조작키의 종류·자리·크기는 설정의 조작키 편집을 따른다 (touch_controls.gd의 layout). 왼손 모드는 조작부 전체를 좌우로 뒤집는다.
## 데스크톱 확인용 키: WASD 이동(Ctrl 걷기), 방향키 조준+사격, Space 바라보는 쪽 사격, Shift 구르기,
## R 재장전, X 취소, E 수색, 1~3 퀵슬롯, Tab 무기 교체, I 가방, Esc 일시정지.
## 창(가방·총기 모딩·전리품)과 일시정지 메뉴도 여기서 그린다. 칸을 고르는 것만 여기서 하고, 옮기기·장착·부착은 신호로 보내면 받는 쪽이 다시 넘겨준다.
extends CanvasLayer

signal transfer_requested(from: String, index: int)  # from: loot | backpack | pouch
signal window_closed
signal bag_requested
signal take_all_requested
signal move_requested(from: String, index: int, to: String, to_index: int)  # 끌어 놓기
signal drop_requested(from: String, index: int)                           # 창 밖으로 끌어 버리기
signal gear_requested(action: Dictionary)  # 장착·해제·부착·퀵슬롯 지정: HideoutLogic의 동작 (RaidSim.gear로 실행)
signal abandon_requested
signal lift_requested(floor: int)  # 층 선택 창: 그 층으로 (지금 층이면 문 열기)
signal lift_shut_requested

const Style = preload("res://scenes/ui/ui_style.gd")
const TouchControls = preload("res://scenes/ui/touch_controls.gd")
const Pad = TouchControls.Pad
const Stick = TouchControls.Stick
const ItemCell = preload("res://scenes/ui/item_cell.gd")
const ModPanel = preload("res://scenes/ui/mod_panel.gd")
const HideoutLogic = preload("res://scenes/hideout/hideout_logic.gd")
const Loadout = preload("res://core/loadout.gd")
const FxOverlay = preload("res://scenes/raid/fx_overlay.gd")

const STORM_SEC := 60.0  # 남은 시간이 이보다 적으면 폭풍 경고 (raid.gd의 폭풍 연출과 같이 켜진다)
const LOB_PADS := ["throw", "quick1", "quick2", "quick3"]  # 투척물이 들어갈 수 있는 버튼
const THROW_AIM := 0.4   # 투척물 버튼에서 이만큼(스틱 반지름 비율) 끌면 그 방향으로 던진다
const LIFT_W := 260.0    # 층 선택 창의 폭
const COLS := 5          # 가방·전리품 창 한 줄 칸 수 (가운데에 상세 판이 들어갈 자리를 남긴다)
const DETAIL_W := 440.0  # 가운데 판의 가장 넓은 폭


## 사격각: 탄퍼짐만큼 벌어진 반투명 부채꼴 하나. 멈춰 겨눌수록 좁아져 끝내 한 줄의 사격선이 된다.
## 내 총알 위에 겹치므로 총알이 비쳐 보일 만큼만: 면은 거의 투명하게, 테두리 선은 조금 진하게. 맞는 적이 있으면 진해진다. 조준 중이 아니면 그리지 않는다.
## 부채꼴 끝의 눈금 4개는 퍼짐만큼 벌어지고, 모일수록 붙는다 (십자선이 아니라 부채꼴의 일부).
class AimView extends Control:
	const LINE_PX := 3.0  # 끝 폭이 이보다 좁으면 선으로 그린다
	const TICK := 10.0
	const TICK_PX := 300.0  # 총의 사거리 끝은 화면 밖일 수 있어 눈금은 이 거리 안에 그린다
	var origin := Vector2.ZERO
	var left := Vector2.ZERO
	var right := Vector2.ZERO
	var end := Vector2.ZERO
	var on_enemy := false
	var laser := false  # 레이저 부착물: 가운데 사격선을 늘 그린다

	func _draw() -> void:
		var edge := Color(1, 1, 1, 0.3 if on_enemy else 0.18)
		if laser:
			draw_line(origin, end, Color(1, 1, 1, 0.35), 1.5, true)
			draw_circle(end, 3.5, Color(1, 1, 1, 0.8))
		if left.distance_to(right) < LINE_PX:
			draw_line(origin, end, edge, 2.0, true)
		else:
			draw_colored_polygon(PackedVector2Array([origin, left, right]), Color(1, 1, 1, 0.05 if on_enemy else 0.03))
			draw_polyline(PackedVector2Array([origin, left, right, origin]), edge, 1.5, true)
		var far := minf(TICK_PX, origin.distance_to(end))
		for i in 4:
			var d := origin.direction_to(left.lerp(right, i / 3.0))
			draw_line(origin + d * (far - TICK), origin + d * far, Color(1, 1, 1, 0.45), 2.5, true)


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


## 가방·전리품 창의 칸: 끌어서 다른 칸에 놓으면 그 자리로 옮기거나 장착·부착한다
class DragCell extends ItemCell:
	var hud: CanvasLayer
	var at := {}  # 자리 (Loadout.at)
	var stack = null

	func _get_drag_data(_at: Vector2) -> Variant:
		if stack == null:
			return null
		var preview := ItemCell.new()
		preview.setup(stack, hud.db, false)
		preview.modulate.a = 0.8
		set_drag_preview(preview)
		return at

	func _can_drop_data(_at: Vector2, data: Variant) -> bool:
		return data is Dictionary and data.has("src")

	func _drop_data(_at: Vector2, data: Variant) -> void:
		var a := HideoutLogic.drop_action(data, at, hud.shown(), hud.db)
		if not a.is_empty():
			hud.gear_requested.emit(a)
		elif data != at and data.src in Loadout.CONTAINERS and at.src in Loadout.CONTAINERS:
			hud.move_requested.emit(data.src, data.index, at.src, at.index)


## 창 바깥(게임 화면 쪽): 가방 칸을 여기에 놓으면 바닥에 버린다 (장비는 상자가 열려 있으면 상자로)
class DropZone extends Control:
	var hud: CanvasLayer

	func _can_drop_data(_at: Vector2, data: Variant) -> bool:
		return data is Dictionary and data.get("src") in ["backpack", "pouch", "slot"]

	func _drop_data(_at: Vector2, data: Variant) -> void:
		if data.src == "slot":
			hud.gear_requested.emit({"method": "unequip", "args": [data.slot, "loot"]})
		else:
			hud.drop_requested.emit(data.src, data.index)


## 캐릭터 머리 위 체력 막대와 상태 표시. items: [{id: 누구인지, pos: 머리 꼭대기의 화면 좌표, ratio: 0~1 (없으면 막대 없음),
## mark: "" | "?"(의심) | "!"(발견) | "reload"(재장전 중), say: 외침 말풍선}]. 머리에서 GAP만큼 띄워 캐릭터를 가리지 않는다.
## 줄어든 체력은 옅은 잔상으로 잠깐 남는다.
class HealthBars extends Control:
	const W := 48.0
	const H := 6.0
	const GAP := 14.0
	const HOLD := 0.12        # 맞은 만큼을 밝고 굵게 보여 주며 멈춰 있는 시간
	const DRAIN := 1.2        # 그 뒤 깎여 나가는 빠르기 (초당 비율)
	const HIT := 0.01         # 이보다 작게 줄면 맞은 것이 아니다 (출혈은 조금씩 줄어든다)
	var items: Array = []
	var _cuts := {}           # id -> {ratio: 지난번 체력, ghost: 깎이는 중인 막대, t: 맞고 지난 시간}

	func _process(dt: float) -> void:
		for it in items:
			var r: float = it.get("ratio", -1.0)
			var c: Dictionary = _cuts.get_or_add(it.id, {"ratio": 1.0, "ghost": 1.0, "t": HOLD})  # 막대가 없던 적은 가득 찬 상태에서 줄어든다
			r = 1.0 if r < 0.0 else r
			c.t = 0.0 if c.ratio - r > HIT else c.t + dt
			c.ratio = r
			c.ghost = maxf(r, c.ghost - (DRAIN * dt if c.t >= HOLD else 0.0))

	func _draw() -> void:
		for it in items:
			var top: Vector2 = it.pos - Vector2(0, GAP)
			if it.get("ratio", -1.0) >= 0.0:
				var r := Rect2(top - Vector2(W / 2.0, H), Vector2(W, H))
				draw_rect(r, Color(0, 0, 0, 0.55))
				var left := W * clampf(it.ratio, 0.0, 1.0)
				draw_rect(Rect2(r.position, Vector2(left, H)), Color(1, 1, 1, 0.8))
				var c: Dictionary = _cuts.get(it.id, {"ghost": 0.0, "t": HOLD})
				var pop := maxf(0.0, 1.0 - c.t / HOLD)  # 맞은 순간 굵게 튀어나왔다가 가라앉는다
				if W * c.ghost > left:
					draw_rect(Rect2(r.position + Vector2(left, 0), Vector2(W * c.ghost - left, H)).grow_individual(0, 3.0 * pop, 0, 3.0 * pop), Color(1, 1, 1, lerpf(0.45, 1.0, pop)))
				top.y -= H + 4.0
			var mark: String = it.get("mark", "")
			if it.get("say", "") != "":
				_bubble(top - Vector2(0, 28.0 if mark != "" else 0.0), it.say)
			if mark == "":
				continue
			var c := top - Vector2(0, 13)  # 지름 24 배지
			draw_circle(c, 12.0, Color(0, 0, 0, 0.6))
			draw_arc(c, 12.0, 0, TAU, 24, Color(1, 1, 1, 0.9), 2.0 if mark == "!" else 1.5, true)
			if mark == "reload":  # 돌아가는 화살표
				draw_arc(c, 6.0, -PI * 0.4, PI * 1.2, 16, Color.WHITE, 2.0, true)
				var tip := c + Vector2.from_angle(-PI * 0.4) * 6.0
				draw_colored_polygon(PackedVector2Array([tip + Vector2(-4, -3), tip + Vector2(3, -4), tip + Vector2(1, 3)]), Color.WHITE)
			else:
				var font := get_theme_default_font()
				var w := font.get_string_size(mark, HORIZONTAL_ALIGNMENT_LEFT, -1, 18).x
				draw_string(font, c + Vector2(-w / 2.0, 6.5), mark, HORIZONTAL_ALIGNMENT_LEFT, -1, 18, Color.WHITE)

	## 말풍선: at = 아래쪽 가운데
	func _bubble(at: Vector2, text: String) -> void:
		var font := get_theme_default_font()
		var w := font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, 16).x
		draw_rect(Rect2(at - Vector2(w / 2.0 + 8.0, 26.0), Vector2(w + 16.0, 24.0)), Color(0, 0, 0, 0.65))
		draw_string(font, at + Vector2(-w / 2.0, -8.5), text, HORIZONTAL_ALIGNMENT_LEFT, -1, 16, Color(1, 1, 1, 0.95))


var db: Dictionary       # 아이템 이름 표시용. add_child 전에 넣는다
var vibration := true    # 설정: 진동
var damage_numbers := true  # 설정: 데미지 숫자 (add_child 전에 넣는다)
var condition := ""      # 시간·날씨 이름 (add_child 전에 넣는다)
var settings := {}       # 조작키 설정: left_hand, button_scale, controls (add_child 전에 넣는다)
var fx: FxOverlay        # 히트마커·데미지 숫자·피격 방향·화면 밖 화살표 (raid.gd가 채운다)
var stage := Rect2()     # 캐릭터의 발이 머물 화면 영역: 조작키와 위쪽 정보에 가리지 않는 안쪽 (raid.gd가 카메라를 밀 때 쓴다)
var paused := false
var window_open := false
var sel := {}            # 창에서 고른 칸 (Loadout.at의 자리). 총이면 가운데에 모딩 판이 뜬다

var _root: Control
var _aim_view: AimView
var _ring: Ring
var _bars: HealthBars
var _aim_stick: Stick
var _swap_edge := false
var _was_armed := false
var _gear_panel: Control
var _window: Control
var _clock: Label         # 가방 창 제목 줄의 남은 시간 (가운데 판이 위쪽 시간을 가려서)
var _shown := [{}, null]  # 창에 그린 [휴대품, 전리품]
var _mod_slot := ""       # 모딩 판에서 고른 부착 칸
var _menu: Control
var _stick: Stick
var _pads := {}          # 이름 -> Pad
var _fingers := {}       # 손가락 번호 -> "stick" | 패드 이름
var _keys_prev := {}
var _lobs := {}          # 투척물이 든 버튼 -> 투척물 id
var _throw_aim := Vector2.ZERO  # 투척물 버튼에서 끈 방향 (길이 1 = 스틱 반지름)
var _hp: ProgressBar
var _hp_text: Label
var _status: Label
## 사격장: 일시정지 메뉴가 '나가기'(잃는 것 없음)가 된다
var practice := false
var _stamina: ProgressBar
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
	_flash.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root.add_child(_flash)
	_flash.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

	# 왼쪽 위: 체력·스태미나
	var vitals := _panel(Vector2(m.left, m.top), 260)
	_hp = _bar(vitals, "체력")
	_hp_text = vitals.get_child(0)
	_stamina = _bar(vitals, "스태미나")
	_status = Style.label("", 15)  # 출혈·진통제·과적 중 가장 급한 것 한 줄
	vitals.add_child(_status)

	# 가운데 위: 시간·날씨, 남은 시간
	var mid := VBoxContainer.new()
	mid.alignment = BoxContainer.ALIGNMENT_CENTER
	_root.add_child(mid)
	mid.add_theme_constant_override("separation", 0)
	mid.position = Vector2(view.x / 2.0 - 100, m.top - 4)
	mid.size = Vector2(200, 80)
	_caption = _center_label(mid, 15)
	_caption.visible = not practice
	_time = _center_label(mid, 30)

	# 오른쪽 위: 무기·탄약·배낭
	var gear := _panel(Vector2(view.x - m.right - 240, m.top), 240)
	_gear_panel = gear.get_parent()  # 누르면 무기 교체
	_weapon = Style.label("", 16, Style.DIM)
	gear.add_child(_weapon)
	_ammo = Style.label("", 30)
	gear.add_child(_ammo)
	_bag = Style.label("", 15, Style.DIM)
	_bag.visible = not practice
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
	fx = FxOverlay.new()
	fx.numbers = damage_numbers
	fx.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root.add_child(fx)
	fx.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

	# 오른쪽 위, 정보 패널 옆: 일시정지·가방
	_button("Ⅱ", Vector2(view.x - m.right - 240 - 68, m.top), _open_menu)
	_button("가방", Vector2(view.x - m.right - 240 - 68, m.top + 64), bag_requested.emit)

	# 조작부: 자리와 크기는 설정의 조작키 편집과 같은 계산을 쓴다
	var keys := TouchControls.layout(view, m, settings)
	_stick = _add_stick(keys.move.at, float(db.rules.controls.walk_zone))
	_aim_stick = _add_stick(keys.aim.at, 0.0)  # 조준 스틱은 방향만: 안쪽 구간 없음
	for id in TouchControls.KEYS:
		if TouchControls.KEYS[id].has("stick"):
			continue
		var p := Pad.new(TouchControls.KEYS[id].name, keys.get(id, TouchControls.KEYS[id]).r)
		_root.add_child(p)
		p.position = keys[id].at - p.size / 2.0 if keys.has(id) else Vector2(-9999, -9999)  # 지운 키는 화면 밖: 보이지도 눌리지도 않는다
		_pads[id] = p
	fx.exit_area = _free_area(view, Rect2(m.left + 20.0, m.top + 110.0, view.x - m.left - m.right - 40.0, view.y - m.top - m.bottom - 280.0), keys)
	stage = Rect2(fx.exit_area.position.x, m.top + 150.0, fx.exit_area.size.x, view.y - m.top - m.bottom - 194.0)  # 맨 아래에 서면 진행 막대보다 아래고, 발밑에 뒤쪽 적 화살표가 들어갈 자리가 남는다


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
					if target in LOB_PADS:
						_throw_aim = Vector2.ZERO
					elif target == "bag":
						bag_requested.emit()
		elif _fingers.has(event.index):
			var target: String = _fingers[event.index]
			_fingers.erase(event.index)
			match target:
				"stick":
					_stick.release()
				"aim":
					_aim_stick.release()
				"gear":
					pass
				_:
					_pads[target].set_held(false)
					if target in LOB_PADS and _pads.cancel.hit(event.position):
						_pads[target].take_drop()  # 취소 버튼 위에서 뗐다: 던지지 않는다
	elif event is InputEventScreenDrag:
		var target: String = _fingers.get(event.index, "")
		match target:
			"stick":
				_stick.drag(event.position)
			"aim":
				_aim_stick.drag(event.position)
			"throw", "quick1", "quick2", "quick3":
				_throw_aim = ((event.position - _pads[target].get_global_rect().get_center()) / TouchControls.STICK_RADIUS).limit_length(1.0)


## 누르고 있는 버튼의 투척물 id (떨어질 자리를 보여 준다). 없으면 ""
func throwing() -> String:
	for id in _lobs:
		if _pads[id].held:
			return _lobs[id]
	return ""


func _target_at(p: Vector2) -> String:
	for name in _pads:
		if _pads[name].hit(p):
			return name
	if _gear_panel.get_global_rect().has_point(p):
		return "gear"
	for s in [["stick", _stick], ["aim", _aim_stick]]:
		if p.distance_to(s[1].home) <= TouchControls.STICK_RADIUS:
			return s[0]
	# 스틱은 자기 쪽 절반 어디를 눌러도 그 자리에서 시작한다
	var w := _root.get_viewport_rect().size.x
	if p.y <= 160 or absf(p.x - w / 2.0) < w * 0.05:
		return ""
	return "stick" if (p.x < w / 2.0) == (_stick.home.x < _aim_stick.home.x) else "aim"


func _release_all() -> void:
	_fingers.clear()
	_stick.release()
	_aim_stick.release()
	for p in _pads.values():
		p.set_held(false)
		p.take_edge()
		p.take_drop()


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
	elif not Input.is_physical_key_pressed(KEY_ALT):  # Alt = 스틱을 끝까지 민 것 (전력질주)
		keys *= 0.9
	var arrows := Vector2(
		float(Input.is_physical_key_pressed(KEY_RIGHT)) - float(Input.is_physical_key_pressed(KEY_LEFT)),
		float(Input.is_physical_key_pressed(KEY_DOWN)) - float(Input.is_physical_key_pressed(KEY_UP))).limit_length(1.0)
	var aim := _aim_stick.value() if _aim_stick.active else arrows
	var quick := -1
	var lob: bool = _pads["throw"].take_drop()
	var aiming_throw := lob or throwing() != ""
	for i in int(db.rules.quick_slots):  # 약은 누른 순간, 투척물은 뗀 순간
		var edge: bool = _pads["quick%d" % (i + 1)].take_edge()
		var drop: bool = _pads["quick%d" % (i + 1)].take_drop()
		var is_throw := _lobs.has("quick%d" % (i + 1))
		if (drop if is_throw else edge) or _key_edge(KEY_1 + i):
			quick = i
			aiming_throw = aiming_throw or (is_throw and drop)
	if aiming_throw and _throw_aim.length() > THROW_AIM:
		aim = _throw_aim
	var input := {
		"move": _stick.value() if _stick.active else keys,
		"aim": aim,
		"fire": _pads.fire.held or _pads.fire2.held or Input.is_physical_key_pressed(KEY_SPACE),
		"interact": _pads.interact.take_edge() or Input.is_physical_key_pressed(KEY_E),
		"swap": _swap_edge or _pads.swap.take_edge() or _key_edge(KEY_TAB),
		"reload": _pads.reload.take_edge() or _key_edge(KEY_R),
		"heal": _pads.heal.take_edge() or _key_edge(KEY_H),
		"throw": lob or _key_edge(KEY_G),
		"roll": _pads.roll.take_edge() or _key_edge(KEY_SHIFT),
		"cancel": _pads.cancel.take_edge() or _key_edge(KEY_X),
		"quick": quick,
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
	_hp_text.text = "체력 %d" % maxi(0, ceili(s.hp))
	_status.text = s.status
	_status.visible = s.status != ""
	_stamina.max_value = s.stamina_max
	_stamina.value = s.stamina
	_stamina.modulate.a = 0.4 if s.tired else 1.0  # 지침: 다시 밝아질 때까지 전력질주 못 함
	if _stick.hot != s.sprinting:
		_stick.hot = s.sprinting
		_stick.queue_redraw()
	var t := maxi(0, int(ceil(s.time_left)))
	_time.text = "%02d:%02d" % [t / 60, t % 60]
	_caption.text = "⚠ 폭풍이 몰려온다" if s.time_left <= STORM_SEC else ("%s · 폭풍까지" % condition if condition != "" else "폭풍까지")
	if window_open and is_instance_valid(_clock):
		_clock.text = ("⚠ " if s.time_left <= STORM_SEC else "") + _time.text
	_weapon.text = s.weapon
	_ammo.text = "근접" if s.melee else "%d / %d" % [s.mag, s.reserve]
	_pads.fire.text = "공격" if s.melee else "사격"
	_pads.fire2.text = _pads.fire.text
	_bag.text = "배낭 " + s.bag
	_pads.interact.enabled = s.can_interact
	_pads.interact.text = "상호작용" if s.interact_label == "" else s.interact_label
	_pads.roll.enabled = s.can_roll
	_pads.heal.enabled = not s.heal.is_empty()
	_pads.heal.text = s.heal.get("label", "치료")
	_pads["throw"].visible = not s["throw"].is_empty() and not window_open
	_pads["throw"].text = s["throw"].get("label", "")
	_lobs = {} if s["throw"].is_empty() else {"throw": s["throw"].id}
	for i in s.quick.size():
		if s.quick[i].get("throw", false):
			_lobs["quick%d" % (i + 1)] = s.quick[i].id
		var pad: Pad = _pads["quick%d" % (i + 1)]
		pad.visible = not s.quick[i].is_empty() and not window_open
		pad.enabled = s.quick[i].get("enabled", false)
		pad.text = s.quick[i].get("label", "")
	_pads.cancel.visible = (s.progress.get("cancel", false) or throwing() != "") and not window_open
	if s.armed and not _was_armed and vibration:
		Input.vibrate_handheld(20)  # 사격 버튼을 누른 순간 짧게
	_was_armed = s.armed
	for p in _pads.values():
		p.queue_redraw()
	_progress.get_parent().visible = not s.progress.is_empty() and not window_open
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
			"lift_blocked":
				_notify("문간이 비어야 문이 닫힙니다")
			"locked":
				_notify("잠겨 있습니다 · %s 필요" % e.name)
			"unlocked":
				_notify("%s로 문을 열었습니다" % e.name)
	_flash.color.a = maxf(0.0, _flash.color.a - 0.03)


## 화면 좌표로 받은 사격각. 빈 사전이면 숨긴다.
func show_aim(a: Dictionary) -> void:
	_aim_view.visible = not a.is_empty() and not window_open and not paused
	if not _aim_view.visible:
		return
	for k in ["origin", "left", "right", "end", "on_enemy", "laser"]:
		_aim_view.set(k, a[k])
	_aim_view.queue_redraw()


func show_health_bars(items: Array) -> void:
	_bars.visible = not window_open and not paused
	fx.visible = _bars.visible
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

## 왼쪽에 가방(장비·주머니·배낭), 가운데에 누른 물건의 상세(총이면 모딩 판), 오른쪽에 전리품.
## loot가 null이면 열린 상자가 없어 전리품은 안 뜬다. 열려 있으면 내용만 다시 그린다. note: 하지 못한 이유 한 줄
func show_window(loadout: Dictionary, loot, note := "") -> void:
	_shown = [loadout, loot]
	_open_window()
	var view := _root.get_viewport_rect().size
	var m := Style.safe_margins(_root)
	var side_w := _panel_w(COLS)

	var bag := _window_panel(Vector2(m.left, m.top), Vector2(side_w, view.y - m.top - m.bottom))
	bag.add_theme_constant_override("separation", 6)
	var head := HBoxContainer.new()
	head.add_theme_constant_override("separation", 16)
	bag.add_child(head)
	var title := Style.label("가방" if note == "" else "⚠ " + note, 22)
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	title.clip_text = true
	head.add_child(title)
	_time.get_parent().visible = false
	_clock = Style.label(_time.text, 22)
	head.add_child(_clock)
	var close := Button.new()
	close.text = "닫기"
	close.custom_minimum_size = Vector2(96, 48)
	close.pressed.connect(close_window)
	head.add_child(close)
	var eq := _cell_grid(bag, COLS)
	for slot in HideoutLogic.SLOT_NAMES:
		if slot != "bag":
			_window_cell(eq, {"src": "slot", "slot": slot}, HideoutLogic.SLOT_NAMES[slot])
	# 배낭 칸 옆에 안전 주머니: 줄을 따로 두면 화면 높이를 넘는다
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 6)
	bag.add_child(row)
	var bag_cell := _window_cell(row, {"src": "slot", "slot": "bag"}, HideoutLogic.SLOT_NAMES.bag)
	bag_cell.size_flags_vertical = Control.SIZE_SHRINK_END
	var pouch := VBoxContainer.new()
	pouch.add_theme_constant_override("separation", 0)
	row.add_child(pouch)
	var pouch_cap := Loadout.capacity(loadout, db, "pouch")
	pouch.add_child(Style.label("안전 주머니  %d/%d" % [loadout.pouch.size(), pouch_cap], 14, Style.DIM))
	_window_grid(pouch, loadout.pouch.size(), pouch_cap, "pouch", COLS - 1)
	var cap := Loadout.capacity(loadout, db, "backpack")
	bag.add_child(Style.label("배낭  %d/%d" % [loadout.backpack.size(), cap], 14, Style.DIM))
	_window_grid(bag, loadout.backpack.size(), cap, "backpack", COLS)

	var free_end: float = view.x - m.right
	if loot != null:
		free_end -= side_w + 8.0
		_loot_panel(loot, Vector2(free_end + 8.0, m.top))
	_detail_panel(m.left + side_w + 8.0, free_end, m.top, view.y - m.top - m.bottom)


## 창에 그린 것을 Loadout.at으로 찾을 수 있는 한 묶음으로 (전리품은 loot)
func shown() -> Dictionary:
	return _shown[0] if _shown[1] == null else _shown[0].merged({"loot": _shown[1]})


func _loot_panel(loot: Array, at: Vector2) -> void:
	var right := _window_panel(at, Vector2(_panel_w(COLS), 0))
	right.add_child(Style.label("전리품 (%d)" % loot.size(), 22))
	_window_grid(right, loot.size(), ceili((loot.size() + 1) / float(COLS)) * COLS, "loot", COLS)  # 빈 칸을 남겨 끌어 놓을 자리를 둔다
	if not loot.is_empty():
		var all := Button.new()
		all.text = "모두 가져가기"
		all.custom_minimum_size = Vector2(0, 52)
		all.pressed.connect(take_all_requested.emit)
		right.add_child(all)


## 가운데 판: 누른 물건의 상세와 동작. 총이면 부착 칸과 수치가 뜨고, 부착 칸을 누르면 아래에 그 칸의 부착물 목록이 뜬다
func _detail_panel(from: float, to: float, top: float, height: float) -> void:
	var p := shown()
	var stack = Loadout.at(p, sel)
	if stack == null:
		return
	var w := minf(to - from, DETAIL_W)
	var gun := HideoutLogic.moddable(stack, db)
	var v := _window_panel(Vector2((from + to - w) / 2.0, top), Vector2(w, height if gun else 0.0))
	if gun:
		var scroll := ScrollContainer.new()
		scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
		scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
		var parts := VBoxContainer.new()
		parts.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		scroll.add_child(parts)
		var panel := ModPanel.new()
		var picked := _mod_slot if _mod_slot in db.items[stack.id].weapon.mod_slots else ""
		panel.setup(p, db, sel, picked, parts if picked != "" else null)
		panel.slot_picked.connect(func(s): _mod_slot = s; _pick(sel))
		panel.action_picked.connect(gear_requested.emit)
		v.add_child(panel)
		if picked != "":
			v.add_child(Style.label(ModPanel.parts_title(picked), 14, Style.DIM))
		v.add_child(scroll)
	else:
		v.add_child(Style.label(db.items[stack.id].name, 22, Style.ACCENT))
		for line in HideoutLogic.describe(stack, db):
			var l := Style.label(line, 14)
			l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			v.add_child(l)
	var row := HFlowContainer.new()
	v.add_child(row)
	for a in HideoutLogic.actions(sel, p, db, "raid", ""):
		var b := Button.new()
		b.text = a.label
		b.custom_minimum_size = Vector2(0, 52)
		b.pressed.connect(gear_requested.emit.bind(a))
		row.add_child(b)


## 칸을 골라 다시 그린다
func _pick(at: Dictionary) -> void:
	sel = at
	show_window(_shown[0], _shown[1])


## 엘리베이터 안의 층 선택: 층 버튼(위층이 위)과 문 열기·닫기. 무엇을 누르든 창은 닫힌다
func show_lift(floors: int, at: int) -> void:
	_open_window()
	var view := _root.get_viewport_rect().size
	var m := Style.safe_margins(_root)
	var v := _window_panel(Vector2(view.x - m.right - LIFT_W, m.top), Vector2(LIFT_W, 0))
	v.add_child(Style.label("엘리베이터 · %d층" % (at + 1), 22))
	var add := func(parent: Control, text: String, act: Callable) -> Button:
		var b := Button.new()
		b.text = text
		b.custom_minimum_size = Vector2(0, 64)
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		b.pressed.connect(func():
			close_window()
			act.call())
		parent.add_child(b)
		return b
	for f in range(floors - 1, -1, -1):
		add.call(v, "%d층" % (f + 1), lift_requested.emit.bind(f)).disabled = f == at
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 8)
	v.add_child(row)
	add.call(row, "문 열기", lift_requested.emit.bind(at))
	add.call(row, "문 닫기", lift_shut_requested.emit)
	add.call(v, "돌아가기", func(): pass)


func _open_window() -> void:
	_release_all()
	window_open = true
	if _window:
		_window.queue_free()
	_window = DropZone.new()
	_window.hud = self
	_root.add_child(_window)
	_window.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_set_controls_visible(false)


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
	_time.get_parent().visible = true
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


static func _panel_w(cols: int) -> float:
	return cols * (Style.CELL_SIZE + 6) - 6 + 16.0  # 칸 + 간격 + 패널 여백


func _cell_grid(parent: Control, cols: int) -> GridContainer:
	var grid := GridContainer.new()
	grid.columns = cols
	grid.add_theme_constant_override("h_separation", 6)
	grid.add_theme_constant_override("v_separation", 6)
	parent.add_child(grid)
	return grid


## 물건 count칸 뒤로 capacity까지 빈 칸을 채운다
func _window_grid(parent: Control, count: int, capacity: int, src: String, cols: int) -> void:
	# shortcut: 스크롤 없이 칸을 그대로 펼친다 (터치 스크롤과 끌어 놓기가 겹치지 않게). 25칸이 넘는 배낭이 생기면 페이지 넘김을 붙인다
	var grid := _cell_grid(parent, cols)
	for i in maxi(count, capacity):
		_window_cell(grid, {"src": src, "index": mini(i, count)})  # 빈 칸에 놓으면 맨 뒤로


## 누르면 가운데에 상세 (다시 누르면 닫기), 두 번 누르면 빠른 이동
func _window_cell(parent: Control, at: Dictionary, hint := "") -> DragCell:
	var p := shown()
	var c := DragCell.new()
	c.hud = self
	c.at = at
	c.stack = Loadout.at(p, at)
	parent.add_child(c)
	c.setup(c.stack, db, c.stack != null and at == sel, hint, Loadout.quick(p, db))
	c.long_pressed.connect(func(): _pick(at))
	c.double_tapped.connect(func():
		if at.src == "slot":
			gear_requested.emit({"method": "unequip", "args": [at.slot, "backpack"]})
		else:
			transfer_requested.emit(at.src, at.index))
	c.pressed.connect(func():
		if not c.long_done:
			_pick({} if at == sel else at))
	return c


# ---------- 일시정지 ----------

func _open_menu() -> void:
	_release_all()
	paused = true
	if practice:
		_show_menu("사격장", [["계속하기", _close_menu], ["나가기", func(): abandon_requested.emit()]])
		return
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
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_feed.add_child(l)
	get_tree().create_timer(2.5).timeout.connect(l.queue_free)


# ---------- 만들기 도우미 ----------

func _add_stick(home: Vector2, zone: float) -> Stick:
	var s := Stick.new()
	s.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root.add_child(s)
	s.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	s.home = home
	s.zone = zone
	return s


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
