## 레이드에서 여는 창: 가방(장비·주머니·배낭) + 고른 물건의 상세·총기 모딩 + 전리품이나 동료의 인벤토리, 그리고 엘리베이터의 층 선택.
## 칸을 고르는 것만 여기서 하고, 옮기기·장착·부착은 신호로 보내면 받는 쪽(raid.gd)이 실행한 뒤 show_bag으로 다시 넘겨준다.
extends Control

signal closed
signal transfer_requested(from: String, index: int)  # from: loot | backpack | pouch | mate(동료의 배낭)
signal take_all_requested
signal move_requested(from: String, index: int, to: String, to_index: int)  # 끌어 놓기
signal drop_requested(from: String, index: int)                           # 창 밖으로 끌어 버리기
signal gear_requested(action: Dictionary)  # 장착·해제·부착·퀵슬롯 지정: HideoutLogic의 동작 (Bag.gear로 실행)
signal lift_requested(floor: int)  # 층 선택 창: 그 층으로 (지금 층이면 문 열기)
signal lift_shut_requested

const Style = preload("res://scenes/ui/ui_style.gd")
const ItemCell = preload("res://scenes/ui/item_cell.gd")
const ModPanel = preload("res://scenes/ui/mod_panel.gd")
const HideoutLogic = preload("res://scenes/hideout/hideout_logic.gd")
const Loadout = preload("res://core/loadout.gd")
const AllyBag = preload("res://core/ally_bag.gd")

const LIFT_W := 260.0    # 층 선택 창의 폭
const COLS := 5          # 가방·전리품 창 한 줄 칸 수 (가운데에 상세 판이 들어갈 자리를 남긴다)
const DETAIL_W := 440.0  # 가운데 판의 가장 넓은 폭


## 가방·전리품 창의 칸: 끌어서 다른 칸에 놓으면 그 자리로 옮기거나 장착·부착한다
class DragCell extends ItemCell:
	var window: Control
	var at := {}  # 자리 (Loadout.at)
	var stack = null

	func _get_drag_data(_at: Vector2) -> Variant:
		if stack == null:
			return null
		var preview := ItemCell.new()
		preview.setup(stack, window.db, false)
		preview.modulate.a = 0.8
		set_drag_preview(preview)
		return at

	func _can_drop_data(_at: Vector2, data: Variant) -> bool:
		return data is Dictionary and data.has("src")

	func _drop_data(_at: Vector2, data: Variant) -> void:
		var a := HideoutLogic.drop_action(data, at, window.shown(), window.db)
		if not a.is_empty():
			window.gear_requested.emit(a)
		elif data != at and data.src in Loadout.CONTAINERS and at.src in Loadout.CONTAINERS:
			window.move_requested.emit(data.src, data.index, at.src, at.index)


## 창 바깥(게임 화면 쪽): 가방 칸을 여기에 놓으면 바닥에 버린다 (장비는 상자가 열려 있으면 상자로)
class DropZone extends Control:
	var window: Control

	func _can_drop_data(_at: Vector2, data: Variant) -> bool:
		return data is Dictionary and data.get("src") in ["backpack", "pouch", "slot", "mate"]

	func _drop_data(_at: Vector2, data: Variant) -> void:
		if data.src == "slot":
			window.gear_requested.emit({"method": "unequip", "args": [data.slot, "loot"]})
		else:
			window.drop_requested.emit(data.src, data.index)


var db: Dictionary
var is_open := false
var page: Control        # 지금 그린 창 (다시 그릴 때마다 새로 만든다). 닫혀 있으면 null
var sel := {}            # 고른 칸 (Loadout.at의 자리). 총이면 가운데에 모딩 판이 뜬다
var time := "":          # 제목 줄의 남은 시간 (가운데 판이 위쪽 시간을 가려서)
	set(v):
		time = v
		if is_instance_valid(_clock):
			_clock.text = v
var _clock: Label
var _shown := [{}, null, {}, false]  # 창에 그린 [휴대품, 전리품, 동료의 짐, 동료의 인벤토리를 띄웠는지]
var _mod_slot := ""       # 모딩 판에서 고른 부착 칸


## 왼쪽에 가방(장비·주머니·배낭), 가운데에 누른 물건의 상세(총이면 모딩 판), 오른쪽에 전리품.
## loot가 null이면 열린 상자가 없어 전리품은 안 뜬다. trade면 그 자리에 동료의 인벤토리(mate: AllyBag.view). 열려 있으면 내용만 다시 그린다. note: 하지 못한 이유 한 줄
func show_bag(loadout: Dictionary, loot, note := "", mate := {}, trade := false) -> void:
	_shown = [loadout, loot, mate, trade]
	_open()
	var view := get_viewport_rect().size
	var m := Style.safe_margins(self)
	var side_w := _panel_w(COLS)

	var bag := _panel(Vector2(m.left, m.top), Vector2(side_w, view.y - m.top - m.bottom))
	bag.add_theme_constant_override("separation", 6)
	var head := HBoxContainer.new()
	head.add_theme_constant_override("separation", 16)
	bag.add_child(head)
	var title := Style.label("가방" if note == "" else "⚠ " + note, 22)
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	title.clip_text = true
	head.add_child(title)
	_clock = Style.label(time, 22)
	head.add_child(_clock)
	var shut := Button.new()
	shut.text = "닫기"
	shut.custom_minimum_size = Vector2(96, 48)
	shut.pressed.connect(close)
	head.add_child(shut)
	var eq := _cell_grid(bag, COLS)
	for slot in HideoutLogic.SLOT_NAMES:
		if not slot in ["bag", "drone"]:
			_cell(eq, {"src": "slot", "slot": slot}, HideoutLogic.SLOT_NAMES[slot])
	# 배낭·드론 칸 옆에 안전 주머니: 줄을 따로 두면 화면 높이를 넘는다
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 6)
	bag.add_child(row)
	for slot in ["bag", "drone"]:
		_cell(row, {"src": "slot", "slot": slot}, HideoutLogic.SLOT_NAMES[slot]).size_flags_vertical = Control.SIZE_SHRINK_END
	var pouch := VBoxContainer.new()
	pouch.add_theme_constant_override("separation", 0)
	row.add_child(pouch)
	var pouch_cap := Loadout.capacity(loadout, db, "pouch")
	pouch.add_child(Style.label("안전 주머니  %d/%d" % [loadout.pouch.size(), pouch_cap], 14, Style.DIM))
	_grid(pouch, loadout.pouch.size(), pouch_cap, "pouch", COLS - 2)
	var cap := Loadout.capacity(loadout, db, "backpack")
	bag.add_child(Style.label("배낭  %d/%d" % [loadout.backpack.size(), cap], 14, Style.DIM))
	_grid(bag, loadout.backpack.size(), cap, "backpack", COLS)
	var tall: float = view.y - m.top - m.bottom
	_fit(bag.get_parent(), tall)

	var free_end: float = view.x - m.right
	if loot != null or trade:
		free_end -= side_w + 8.0
	if loot != null:
		_loot_panel(loot, Vector2(free_end + 8.0, m.top))
	elif trade:
		var hers := _mate_panel(mate, Vector2(free_end + 8.0, m.top))
		hers.pivot_offset.x = _panel_w(COLS)  # 줄어도 오른쪽 끝에 붙는다
		_fit(hers, tall)
	_detail_panel(m.left + side_w + 8.0, free_end, m.top, tall)


## 배낭이 커서 화면보다 길어진 판은 그만큼만 줄인다
func _fit(whole: Control, tall: float) -> void:
	whole.scale = Vector2.ONE * minf(1.0, tall / whole.get_combined_minimum_size().y)


## 창에 그린 것을 Loadout.at으로 찾을 수 있는 한 묶음으로 (전리품은 loot, 동료의 배낭은 mate, 장비 칸은 mate_gear)
func shown() -> Dictionary:
	var p: Dictionary = _shown[0] if _shown[1] == null else _shown[0].merged({"loot": _shown[1]})
	var mate: Dictionary = _shown[2]
	return p if mate.is_empty() else p.merged({"mate": mate.backpack, "mate_slots": mate.slots, "mate_gear": mate.equipment, "mate_near": mate.near, "mate_name": mate.name})


## 동료의 인벤토리: 장비 칸 6개와 배낭. 귀속품은 흐리게 보이고 꺼낼 수 없다. 손이 닿지 않으면 모두 흐리다
func _mate_panel(mate: Dictionary, at: Vector2) -> Control:
	var v := _panel(at, Vector2(_panel_w(COLS), 0))
	v.add_theme_constant_override("separation", 6)
	var head := HBoxContainer.new()
	head.custom_minimum_size.y = 48
	v.add_child(head)
	var title := Style.label(mate.name if mate.near else mate.name + " · 멀리 있음", 22)
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	head.add_child(title)
	head.add_child(Style.label("%s%.1f / %dkg" % ["⚠ " if mate.weight > mate.limit else "", mate.weight, mate.limit], 16, Style.TEXT if mate.weight > mate.limit else Style.DIM))
	var body := VBoxContainer.new()
	body.add_theme_constant_override("separation", 6)
	body.modulate.a = 1.0 if mate.near else 0.4
	v.add_child(body)
	var eq := _cell_grid(body, COLS)
	for slot in AllyBag.SLOTS:
		var c := _cell(eq, {"src": "mate_slot", "slot": slot}, HideoutLogic.SLOT_NAMES[slot])
		if c.stack == null and mate.own.has(slot):
			_bound(c, mate.own[slot])
	body.add_child(Style.label("배낭  %d/%d" % [mate.backpack.size(), mate.slots], 14, Style.DIM))
	var grid := _cell_grid(body, COLS)
	for g in mate.gifts:
		_bound(_cell(grid, {"src": "mate", "index": mate.backpack.size()}), g)
	for i in maxi(mate.backpack.size(), mate.slots):
		_cell(grid, {"src": "mate", "index": mini(i, mate.backpack.size())})
	return v.get_parent()


## 귀속품을 그린 칸: 고르거나 끌 수 없다. 물건을 놓는 자리로는 쓴다
func _bound(c: DragCell, stack: Dictionary) -> void:
	c.setup(stack, db, false)
	c.disabled = true
	c.modulate.a = 0.55
	var tag := Style.label("귀속", 12, Style.ACCENT)
	tag.mouse_filter = MOUSE_FILTER_IGNORE
	c.add_child(tag)
	tag.position = Vector2(6, Style.CELL_SIZE - 28)


func _loot_panel(loot: Array, at: Vector2) -> void:
	var right := _panel(at, Vector2(_panel_w(COLS), 0))
	right.add_child(Style.label("전리품 (%d)" % loot.size(), 22))
	_grid(right, loot.size(), ceili((loot.size() + 1) / float(COLS)) * COLS, "loot", COLS)  # 빈 칸을 남겨 끌어 놓을 자리를 둔다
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
	var gun: bool = HideoutLogic.moddable(stack, db) and not sel.src.begins_with("mate")  # 동료의 총은 내 가방에서 모딩한다
	var v := _panel(Vector2((from + to - w) / 2.0, top), Vector2(w, height if gun else 0.0))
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
		panel.slot_picked.connect(func(s): _mod_slot = s; pick(sel))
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
func pick(at: Dictionary) -> void:
	sel = at
	show_bag(_shown[0], _shown[1], "", _shown[2], _shown[3])


## 엘리베이터 안의 층 선택: 층 버튼(위층이 위)과 문 열기·닫기. 무엇을 누르든 창은 닫힌다
func show_lift(floors: int, at: int) -> void:
	_open()
	var view := get_viewport_rect().size
	var m := Style.safe_margins(self)
	var v := _panel(Vector2(view.x - m.right - LIFT_W, m.top), Vector2(LIFT_W, 0))
	v.add_child(Style.label("엘리베이터 · %d층" % (at + 1), 22))
	var add := func(parent: Control, text: String, act: Callable) -> Button:
		var b := Button.new()
		b.text = text
		b.custom_minimum_size = Vector2(0, 64)
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		b.pressed.connect(func():
			close()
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


func _open() -> void:
	is_open = true
	if page:
		page.queue_free()
	page = DropZone.new()
	page.window = self
	add_child(page)
	page.set_anchors_and_offsets_preset(PRESET_FULL_RECT)


func close() -> void:
	if page:
		page.queue_free()
		page = null
	is_open = false
	closed.emit()


## 어두운 반투명 판 하나. 반환값은 내용을 넣을 VBox. size.y가 0이면 내용 높이에 맞춘다.
func _panel(pos: Vector2, size: Vector2) -> VBoxContainer:
	var panel := PanelContainer.new()
	panel.add_theme_stylebox_override("panel", Style.box(Color(0, 0, 0, 0.72), Style.LINE, 1, 8))
	page.add_child(panel)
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
func _grid(parent: Control, count: int, capacity: int, src: String, cols: int) -> void:
	# shortcut: 스크롤 없이 칸을 그대로 펼친다 (터치 스크롤과 끌어 놓기가 겹치지 않게). 25칸이 넘는 배낭이 생기면 페이지 넘김을 붙인다
	var grid := _cell_grid(parent, cols)
	for i in maxi(count, capacity):
		_cell(grid, {"src": src, "index": mini(i, count)})  # 빈 칸에 놓으면 맨 뒤로


## 누르면 가운데에 상세 (다시 누르면 닫기), 두 번 누르면 빠른 이동
func _cell(parent: Control, at: Dictionary, hint := "") -> DragCell:
	var p := shown()
	var c := DragCell.new()
	c.window = self
	c.at = at
	c.stack = Loadout.at(p, at)
	parent.add_child(c)
	c.setup(c.stack, db, c.stack != null and at == sel, hint, Loadout.quick(p, db))
	c.long_pressed.connect(func(): pick(at))
	c.double_tapped.connect(func():
		if at.src == "slot":
			gear_requested.emit({"method": "unequip", "args": [at.slot, "mate" if _shown[3] else "backpack"]})
		elif at.src == "mate_slot":
			gear_requested.emit({"method": "mate_take", "args": [at.slot]})
		else:
			transfer_requested.emit(at.src, at.index))
	c.pressed.connect(func():
		if not c.long_done:
			pick({} if at == sel else at))
	return c
