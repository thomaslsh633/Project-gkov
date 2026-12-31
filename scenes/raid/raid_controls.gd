## 레이드 조작부: 멀티터치 스틱·버튼과 데스크톱 키를 받아 시뮬레이션 입력(read)으로 바꾼다. 시뮬레이션은 모른다.
## 손가락 번호별로 직접 추적한다 (이동하면서 사격하기 위해).
## 조작: 왼쪽 스틱 이동(안쪽 = 조용히 걷기), 오른쪽 스틱 조준(방향만), 사격 버튼(오른쪽 위, 누르는 동안. 위아래로 끌면 겨누는 층이 바뀐다),
## 버튼 상호작용·재장전·구르기·퀵 1~3. 퀵 버튼에 지정한 약은 누르면 쓰고, 투척물은 누른 채 끌어 방향을 정하고 떼면 던진다.
## 취소는 치료·재장전 중에만. 투척을 그만두려면 취소 버튼 위까지 끌어가서 뗀다. 상호작용 버튼은 대상 가까이에서만 켜지고, 무기 교체는 오른쪽 위 무기 정보를 누른다. 왼쪽 위 동료 판을 누르면 동료의 인벤토리가 열리고, 그 옆의 명령 버튼은 누를 때마다 명령이 바뀐다.
## 드론을 조종하는 동안은 왼쪽 스틱이 이동, 오른쪽 스틱의 위아래가 상승·하강이고, 버튼은 드론(회수) 하나만 남는다.
## 조작키의 종류·자리·크기는 설정의 조작키 편집을 따른다 (touch_controls.gd의 layout). 왼손 모드는 조작부 전체를 좌우로 뒤집는다.
## 데스크톱 확인용 키: WASD 이동(Ctrl 걷기), 방향키 조준+사격, Space 바라보는 쪽 사격, PgUp·PgDn 겨누는 층, Shift 구르기, R 재장전, X 취소, E 수색, 1~3 퀵슬롯, Tab 무기 교체, F 드론, Q 동료 명령.
extends Control

signal bag_requested
signal pause_requested
signal mate_requested

const TouchControls = preload("res://scenes/ui/touch_controls.gd")
const Bag = preload("res://core/bag.gd")
const Pad = TouchControls.Pad
const Stick = TouchControls.Stick

const LOB_PADS := ["throw", "quick1", "quick2", "quick3"]  # 투척물이 들어갈 수 있는 버튼
const RAISE_PX := 55.0   # 사격 버튼을 이만큼 위아래로 끌 때마다 겨누는 층이 하나씩 바뀐다
const CALM_KEYS := ["interact", "run", "walk"]
const ORDER_NAMES := {"follow": "따라오기", "collect": "수집", "hold": "기다리기"}  # 동료의 명령
const THROW_AIM := 0.4   # 투척물 버튼에서 이만큼(스틱 반지름 비율) 끌면 그 방향으로 던진다

var vibration := true    # 설정: 진동
var stick: Stick
var aim_stick: Stick
var pads := {}           # 이름 -> Pad
var calm := false        # 거점의 사격장 밖: 걷기와 상호작용만
var _quick_slots: int
var _gear_panel: Control  # 무기 정보: 누르면 무기 교체
var _ally_panel: Control  # 동료의 상태: 누르면 인벤토리
var _order_key: Control   # 그 옆의 명령 버튼
var _fingers := {}       # 손가락 번호 -> "stick" | 패드 이름
var _keys_prev := {}
var _lobs := {}          # 투척물이 든 버튼 -> 투척물 id
var _throw_aim := Vector2.ZERO  # 투척물 버튼에서 끈 방향 (길이 1 = 스틱 반지름)
var _swap_edge := false
var _order_edge := false
var _raise := 0          # 아직 읽어 가지 않은 층 바꾸기
var _raise_y := 0.0      # 사격 버튼을 누른 자리, 또는 마지막으로 층이 바뀐 자리
var _was_armed := false
var _was_pick := -1
var _dead := 0.0         # 이동 스틱이 이보다 조금 밀리면 서 있는 것


## keys: TouchControls.layout의 결과. 트리에 넣고 화면에 꽉 채운 뒤에 부른다
func setup(keys: Dictionary, rules: Dictionary, gear_panel: Control, ally_panel: Control, order_key: Control) -> void:
	_quick_slots = int(rules.quick_slots)
	_gear_panel = gear_panel
	_ally_panel = ally_panel
	_order_key = order_key
	_dead = float(rules.controls.move_dead)
	stick = _add_stick(keys.move.at, float(rules.controls.walk_zone))
	aim_stick = _add_stick(keys.aim.at, 0.0)  # 조준 스틱은 방향만: 안쪽 구간 없음
	for id in TouchControls.KEYS:
		if TouchControls.KEYS[id].has("stick"):
			continue
		var p := Pad.new(TouchControls.KEYS[id].name, keys.get(id, TouchControls.KEYS[id]).r)
		add_child(p)
		p.position = keys[id].at - p.size / 2.0 if keys.has(id) else Vector2(-9999, -9999)  # 지운 키는 화면 밖: 보이지도 눌리지도 않는다
		pads[id] = p


## 화면을 누르고 끌고 뗀 사건 하나
func touch(event: InputEvent) -> void:
	if event is InputEventScreenTouch:
		if event.pressed:
			var target := target_at(event.position)
			if target == "":
				return
			_fingers[event.index] = target
			match target:
				"stick":
					stick.press(event.position)
				"aim":
					aim_stick.press(event.position)
				"gear":
					_swap_edge = true
				"order":
					_order_edge = true
				"mate":
					mate_requested.emit()
				_:
					pads[target].set_held(true)
					if target in LOB_PADS:
						_throw_aim = Vector2.ZERO
					elif target == "bag":
						bag_requested.emit()
					elif target == "pause":
						pause_requested.emit()
					elif target in ["fire", "fire2"]:
						_raise_y = event.position.y
		elif _fingers.has(event.index):
			var target: String = _fingers[event.index]
			_fingers.erase(event.index)
			match target:
				"stick":
					stick.release()
				"aim":
					aim_stick.release()
				"gear", "order", "mate":
					pass
				_:
					pads[target].set_held(false)
					if target in LOB_PADS and pads.cancel.hit(event.position):
						pads[target].take_drop()  # 취소 버튼 위에서 뗐다: 던지지 않는다
	elif event is InputEventScreenDrag:
		var target: String = _fingers.get(event.index, "")
		match target:
			"stick":
				stick.drag(event.position)
			"aim":
				aim_stick.drag(event.position)
			"fire", "fire2":
				var steps := int((_raise_y - event.position.y) / RAISE_PX)
				_raise += steps
				_raise_y -= steps * RAISE_PX
			"throw", "quick1", "quick2", "quick3":
				_throw_aim = ((event.position - pads[target].get_global_rect().get_center()) / TouchControls.STICK_RADIUS).limit_length(1.0)


## 누르고 있는 버튼의 투척물 id (떨어질 자리를 보여 준다). 없으면 ""
func throwing() -> String:
	for id in _lobs:
		if pads[id].held:
			return _lobs[id]
	return ""


## 투척물이 날아갈 거리 (0 가까이 ~ 1 멀리): 버튼에서 멀리 끌수록 멀다. 끌지 않으면 가장 멀리
func reach() -> float:
	return clampf(inverse_lerp(THROW_AIM, 1.0, _throw_aim.length()), 0.0, 1.0) if _throw_aim.length() > THROW_AIM else 1.0


## 화면의 p를 누르면 쓰는 것: 패드 이름 | "gear" | "mate" | "order" | "stick" | "aim" | ""
func target_at(p: Vector2) -> String:
	for name in pads:
		if pads[name].hit(p):
			return name
	if _gear_panel.visible and _gear_panel.get_global_rect().has_point(p):
		return "gear"
	for k in [["mate", _ally_panel], ["order", _order_key]]:
		if k[1].visible and k[1].get_global_rect().has_point(p):
			return k[0]
	for s in [["stick", stick], ["aim", aim_stick]]:
		if s[1].visible and p.distance_to(s[1].home) <= TouchControls.STICK_RADIUS:
			return s[0]
	# 스틱은 자기 쪽 절반 어디를 눌러도 그 자리에서 시작한다
	var w := get_viewport_rect().size.x
	if p.y <= 160 or absf(p.x - w / 2.0) < w * 0.05:
		return ""
	return "stick" if (p.x < w / 2.0) == (stick.home.x < aim_stick.home.x) else "" if calm else "aim"


func release_all() -> void:
	_fingers.clear()
	_raise = 0
	stick.release()
	aim_stick.release()
	for p in pads.values():
		p.set_held(false)
		p.take_edge()
		p.take_drop()


func read() -> Dictionary:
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
	var move := stick.value() if stick.active else keys
	for id in ["run", "walk"]:
		if pads[id].take_edge():
			pads[id].lit = not pads[id].lit
			pads["walk" if id == "run" else "run"].lit = false
	if pads.run.lit and pads.run.visible and move.length() > _dead:  # 드론을 조종하는 동안은 버튼이 숨고, 드론의 빠르기는 그대로다
		move = move.normalized()
	elif pads.walk.lit and pads.walk.visible:
		move = move.limit_length(stick.zone * 0.9)
	var weapon := ""
	for slot in Bag.WEAPON_SLOTS:
		if pads[slot].take_edge():
			weapon = slot
	var aim := aim_stick.value() if aim_stick.active else arrows
	var quick := -1
	var lob: bool = pads["throw"].take_drop()
	var aiming_throw := lob or throwing() != ""
	for i in _quick_slots:  # 약은 누른 순간, 투척물은 뗀 순간
		var edge: bool = pads["quick%d" % (i + 1)].take_edge()
		var drop: bool = pads["quick%d" % (i + 1)].take_drop()
		var is_throw := _lobs.has("quick%d" % (i + 1))
		if (drop if is_throw else edge) or _key_edge(KEY_1 + i):
			quick = i
			aiming_throw = aiming_throw or (is_throw and drop)
	if aiming_throw and _throw_aim.length() > THROW_AIM:
		aim = _throw_aim
	var input := {
		"move": move,
		"aim": aim,
		"fire": pads.fire.held or pads.fire2.held or Input.is_physical_key_pressed(KEY_SPACE),
		"raise": _raise + int(pads.raise.take_edge() or _key_edge(KEY_PAGEUP)) - int(pads.lower.take_edge() or _key_edge(KEY_PAGEDOWN)),
		"interact": pads.interact.take_edge() or Input.is_physical_key_pressed(KEY_E),
		"swap": _swap_edge or pads.swap.take_edge() or _key_edge(KEY_TAB),
		"weapon": weapon,
		"reload": pads.reload.take_edge() or _key_edge(KEY_R),
		"heal": pads.heal.take_edge() or _key_edge(KEY_H),
		"throw": lob or _key_edge(KEY_G),
		"reach": reach() if aiming_throw else 1.0,
		"roll": pads.roll.take_edge() or _key_edge(KEY_SHIFT),
		"cancel": pads.cancel.take_edge() or _key_edge(KEY_X),
		"quick": quick,
		"ally": _order_edge or pads.ally.take_edge() or _key_edge(KEY_Q),
		"drone": pads.drone.take_edge() or _key_edge(KEY_F),
		"climb": -aim.y,
	}
	_swap_edge = false
	_order_edge = false
	_raise = 0
	return input


func _key_edge(key: Key) -> bool:
	var now := Input.is_physical_key_pressed(key)
	var edge: bool = now and not _keys_prev.get(key, false)
	_keys_prev[key] = now
	return edge


## s: RaidSim.hud()의 값. covered: 창이 떠 있어 조작부가 가려졌는지
func show_state(s: Dictionary, covered: bool) -> void:
	if stick.hot != s.sprinting:
		stick.hot = s.sprinting
		stick.queue_redraw()
	var fly: bool = s.drone.get("state") == "fly"
	for id in pads:
		pads[id].visible = not fly and (not calm or id in CALM_KEYS)
	aim_stick.visible = not calm
	covered = covered or fly or calm
	pads.drone.visible = s.drone.get("state", "down") != "down" and not calm
	pads.drone.text = {"fly": "회수", "home": "조종"}.get(s.drone.get("state"), "드론")
	pads.ally.visible = not s.ally.is_empty() and not covered
	pads.ally.enabled = s.ally.get("up", false)
	pads.ally.text = ORDER_NAMES.get(s.ally.get("order"), "동료")
	pads.fire.text = "공격" if s.melee else "사격"
	pads.fire2.text = pads.fire.text
	pads.fire.notes = {}
	if s.top_story > 0 and not s.melee:
		pads.fire.notes = {-0.62: "▲" if s.aim_story < s.top_story else "", 0.45: "%d층" % (s.aim_story + 1), 0.76: "▼" if s.aim_story > 0 else ""}
	pads.fire2.notes = pads.fire.notes
	pads.raise.enabled = s.aim_story < s.top_story and not s.melee
	pads.lower.enabled = s.aim_story > 0 and not s.melee
	for slot in Bag.WEAPON_SLOTS:
		pads[slot].enabled = slot in s.weapons
		pads[slot].lit = slot == s.slot
	if s.story_pick != _was_pick and s.story_pick >= 0 and s.top_story > 0 and vibration:
		Input.vibrate_handheld(30)  # 층이 바뀌었다: 손가락에 가려 버튼은 보이지 않는다
	_was_pick = s.story_pick
	pads.interact.enabled = s.can_interact
	pads.interact.text = "상호작용" if s.interact_label == "" else s.interact_label
	pads.roll.enabled = s.can_roll
	pads.heal.enabled = not s.heal.is_empty()
	pads.heal.text = s.heal.get("label", "치료")
	pads["throw"].visible = not s["throw"].is_empty() and not covered
	pads["throw"].text = s["throw"].get("label", "")
	_lobs = {} if s["throw"].is_empty() else {"throw": s["throw"].id}
	for i in s.quick.size():
		if s.quick[i].get("throw", false):
			_lobs["quick%d" % (i + 1)] = s.quick[i].id
		var pad: Pad = pads["quick%d" % (i + 1)]
		pad.visible = not s.quick[i].is_empty() and not covered
		pad.enabled = s.quick[i].get("enabled", false)
		pad.text = s.quick[i].get("label", "")
	pads.cancel.visible = (s.progress.get("cancel", false) or throwing() != "") and not covered
	if s.armed and not _was_armed and vibration:
		Input.vibrate_handheld(20)  # 사격 버튼을 누른 순간 짧게
	_was_armed = s.armed
	for p in pads.values():
		p.queue_redraw()


func _add_stick(home: Vector2, zone: float) -> Stick:
	var s := Stick.new()
	s.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(s)
	s.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	s.home = home
	s.zone = zone
	return s
