## 은신처 화면: [장비] [상인] [출격] 탭.
## 조작은 한 가지 방식뿐이다: 칸을 눌러 선택 -> 오른쪽 상세 패널의 버튼으로 실행.
## game(GameState)과 db는 bind()로 주입받고, 프로필이 바뀌면 화면을 통째로 다시 그린다.
extends Control

## 출격이 저장된 뒤 보낸다. 받는 쪽(main)이 레이드 화면으로 넘긴다.
signal raid_requested(map_id: String, loadout: Dictionary, before: Dictionary)
## "거점으로" 버튼: 화면을 닫고 거점으로 돌아간다
signal closed

const Style = preload("res://scenes/ui/ui_style.gd")
const ItemCell = preload("res://scenes/ui/item_cell.gd")
const CharacterPreview = preload("res://scenes/ui/character_preview.gd")
const HideoutLogic = preload("res://scenes/hideout/hideout_logic.gd")
const Inventory = preload("res://core/inventory.gd")
const Loadout = preload("res://core/loadout.gd")

const PAGES := [["gear", "장비"], ["trader", "상인"], ["deploy", "출격"]]

var game: Node
var db: Dictionary
var page := "gear"
var sel := {}
var filter_index := 0
var map_id := ""
var trader_id := ""

var _credits: Label
var _tabs := {}
var _body: HBoxContainer
var _preview: CharacterPreview
var _toast: PanelContainer
var _overlay: Control


func bind(p_game: Node, p_db: Dictionary, skin: Texture2D) -> void:
	game = p_game
	db = p_db
	map_id = db.maps.keys()[0]
	trader_id = db.traders.keys()[0]
	theme = Style.make_theme()
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	_build_frame(skin)
	game.profile_changed.connect(func(_p): refresh())
	refresh()
	if not game.notices.is_empty():
		toast("\n".join(game.notices), 4.0)


# ---------- 골격 ----------

func _build_frame(skin: Texture2D) -> void:
	var bg := ColorRect.new()
	bg.color = Style.BG
	add_child(bg)
	bg.set_anchors_and_offsets_preset(PRESET_FULL_RECT)

	var margin := MarginContainer.new()
	add_child(margin)
	margin.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	var m := Style.safe_margins(self)
	for side in ["left", "top", "right", "bottom"]:
		margin.add_theme_constant_override("margin_" + side, m[side])
	var root := VBoxContainer.new()
	root.add_theme_constant_override("separation", 12)
	margin.add_child(root)

	var top := HBoxContainer.new()
	top.add_theme_constant_override("separation", 8)
	root.add_child(top)
	var back := Button.new()
	back.text = "← 거점"
	back.custom_minimum_size = Vector2(110, 52)
	back.pressed.connect(func(): hide(); closed.emit())
	top.add_child(back)
	var group := ButtonGroup.new()
	for p in PAGES:
		var b := Button.new()
		b.text = p[1]
		b.toggle_mode = true
		b.button_group = group
		b.custom_minimum_size = Vector2(120, 52)
		b.pressed.connect(func(): _open(p[0]))
		top.add_child(b)
		_tabs[p[0]] = b
	var spacer := Control.new()
	spacer.size_flags_horizontal = SIZE_EXPAND_FILL
	top.add_child(spacer)
	_credits = Style.label("", 22, Style.ACCENT)
	top.add_child(_credits)

	_body = HBoxContainer.new()
	_body.size_flags_vertical = SIZE_EXPAND_FILL
	_body.add_theme_constant_override("separation", 12)
	root.add_child(_body)

	# 3D 미리보기는 한 번만 만들고 장비 탭으로 옮겨 다닌다 (매번 다시 만들지 않음)
	_preview = CharacterPreview.new()
	_preview.custom_minimum_size = Vector2(230, 250)
	_preview.setup(db.rig, skin)

	_toast = PanelContainer.new()
	_toast.add_theme_stylebox_override("panel", Style.box(Color(0, 0, 0, 0.8), Style.ACCENT, 1))
	_toast.add_child(Style.label("", 18))
	_toast.visible = false
	_toast.mouse_filter = MOUSE_FILTER_IGNORE
	add_child(_toast)


func _notification(what: int) -> void:
	# 미리보기가 다른 탭에 있어 트리 밖이면 직접 해제한다
	if what == NOTIFICATION_PREDELETE and is_instance_valid(_preview) and _preview.get_parent() == null:
		_preview.free()


## 거점 시설에서 호출: 해당 탭으로 화면을 연다
func open_page(p: String) -> void:
	show()
	_open(p)


func _open(p: String) -> void:
	page = p
	sel = {}
	refresh()


# ---------- 다시 그리기 ----------

func refresh() -> void:
	var profile: Dictionary = game.profile
	_credits.text = "크레딧 %s" % _num(int(profile.credits))
	_tabs[page].button_pressed = true
	if _preview.get_parent():
		_preview.get_parent().remove_child(_preview)
	for c in _body.get_children():
		_body.remove_child(c)
		c.queue_free()
	if HideoutLogic.selected_stack(sel, profile) == null and sel.get("src") != "trader":
		sel = {}
	match page:
		"gear":
			_gear_page(profile)
		"trader":
			_trader_page(profile)
		"deploy":
			_deploy_page(profile)


func _gear_page(profile: Dictionary) -> void:
	var left := _column(230)
	left.add_child(_preview)
	var slots := Style.section(left, "장착")
	var grid := GridContainer.new()
	grid.columns = 3
	slots.add_child(grid)
	for slot in db.rules.equipment_slots:
		var box := VBoxContainer.new()
		grid.add_child(box)
		_cell(box, profile.equipment[slot], {"src": "slot", "slot": slot})
		box.add_child(Style.label(HideoutLogic.SLOT_NAMES.get(slot, slot), 12, Style.DIM))
	var weight := Loadout.carry_weight(profile, db)
	var limit := float(db.rules.base_carry_weight)
	slots.add_child(Style.label("무게 %.1f / %.0fkg" % [weight, limit], 16, Style.NEGATIVE if weight > limit else Style.TEXT))

	var mid := _column(4 * Style.CELL_SIZE + 3 * 6 + 16)
	var bag := Style.section(mid, "배낭  %d / %d칸" % [profile.backpack.size(), Loadout.capacity(profile, db, "backpack")])
	if Loadout.capacity(profile, db, "backpack") == 0:
		bag.add_child(Style.label("배낭을 장착하세요", 14, Style.DIM))
	_grid(bag, profile.backpack, Loadout.capacity(profile, db, "backpack"), "backpack", 4)
	var pouch := Style.section(mid, "안전 주머니 (사망해도 보존)")
	pouch.size_flags_vertical = SIZE_SHRINK_END
	pouch.get_parent().size_flags_vertical = SIZE_SHRINK_END
	_grid(pouch, profile.pouch, Loadout.capacity(profile, db, "pouch"), "pouch", 4)

	_stash_column(profile)
	_detail_column(profile)


func _trader_page(profile: Dictionary) -> void:
	var col := _column(330)
	var trader: Dictionary = db.traders[trader_id]
	var list := Style.section(col, "%s — 구매할 물건을 고르세요" % trader.name)
	var scroll := _scroll(list)
	var rows := VBoxContainer.new()
	scroll.add_child(rows)
	for id in trader.stock:
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 10)
		rows.add_child(row)
		_cell(row, Inventory.new_stack(db.items, id, 1), {"src": "trader", "id": id})
		var info := VBoxContainer.new()
		info.add_child(Style.label(db.items[id].name, 16))
		info.add_child(Style.label("%s 크레딧" % _num(int(db.items[id].price)), 14, Style.ACCENT))
		row.add_child(info)
	_stash_column(profile)
	_detail_column(profile)


func _deploy_page(profile: Dictionary) -> void:
	var left := _column(300)
	var maps := Style.section(left, "작전 지역")
	for id in db.maps:
		var md: Dictionary = db.maps[id]
		var b := Button.new()
		b.toggle_mode = true
		b.button_pressed = id == map_id
		b.custom_minimum_size = Vector2(0, 96)
		b.alignment = HORIZONTAL_ALIGNMENT_LEFT
		b.text = "%s\n제한 %d분 · 위험도 %s" % [md.name, int(md.time_limit_sec) / 60, "★".repeat(int(md.danger)) + "☆".repeat(3 - int(md.danger))]
		b.pressed.connect(func(): map_id = id; refresh())
		maps.add_child(b)
	var m: Dictionary = db.maps[map_id]
	var enemies := PackedStringArray()
	for e in m.enemies:
		enemies.append(db.enemies[e].name)
	maps.add_child(Style.label("출현: " + ", ".join(enemies), 14, Style.DIM))
	maps.add_child(Style.label("탈출: 구역 안에서 %d초 버티기" % int(m.extract_hold_sec), 14, Style.DIM))
	var diff := Style.section(left, "난이도")
	var row := HBoxContainer.new()
	diff.add_child(row)
	for id in db.difficulty:
		var d := Button.new()
		d.toggle_mode = true
		d.button_pressed = id == profile.difficulty
		d.text = db.difficulty[id].name
		d.custom_minimum_size = Vector2(0, 52)
		d.size_flags_horizontal = SIZE_EXPAND_FILL
		d.pressed.connect(func():
			var r: Dictionary = game.set_difficulty(id)
			if not r.ok:
				toast(r.reason))
		row.add_child(d)
	var desc := Style.label(db.difficulty[profile.difficulty].desc, 14, Style.DIM)
	desc.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	diff.add_child(desc)

	var mid := _column(0)
	mid.size_flags_horizontal = SIZE_EXPAND_FILL
	var check := Style.section(mid, "출격 점검")
	for slot in db.rules.equipment_slots:
		var s = profile.equipment[slot]
		check.add_child(Style.label("%s   %s" % [HideoutLogic.SLOT_NAMES.get(slot, slot), "—" if s == null else db.items[s.id].name], 17, Style.TEXT if s else Style.DIM))
	check.add_child(Style.label("배낭 %d / %d칸 · 무게 %.1fkg" % [profile.backpack.size(), Loadout.capacity(profile, db, "backpack"), Loadout.carry_weight(profile, db)], 17))
	check.add_child(Style.label("잃을 수 있는 가치  %s 크레딧 (안전 주머니 제외)" % _num(HideoutLogic.value_at_risk(profile, db)), 17, Style.ACCENT))
	var warnings := HideoutLogic.deploy_warnings(profile, db)
	for w in warnings:
		check.add_child(Style.label("⚠ " + w, 17, Style.NEGATIVE))
	if warnings.is_empty():
		check.add_child(Style.label("준비 완료", 17, Style.POSITIVE))
	var go := Button.new()
	go.text = "출격 개시"
	go.custom_minimum_size = Vector2(0, 72)
	go.add_theme_font_size_override("font_size", 26)
	go.add_theme_stylebox_override("normal", Style.box(Style.ACCENT * Color(1, 1, 1, 0.85), Style.ACCENT, 2))
	go.add_theme_color_override("font_color", Style.BG)
	go.pressed.connect(_deploy)
	mid.add_child(go)


# ---------- 공용 열 ----------

func _stash_column(profile: Dictionary) -> void:
	var col := _column(6 * Style.CELL_SIZE + 5 * 6 + 28)
	col.size_flags_horizontal = SIZE_EXPAND_FILL
	var stash := Style.section(col, "창고  %d / %d칸" % [profile.stash.size(), Loadout.capacity(profile, db, "stash")])
	var chips := HBoxContainer.new()
	stash.add_child(chips)
	for i in HideoutLogic.FILTERS.size():
		var b := Button.new()
		b.text = HideoutLogic.FILTERS[i][0]
		b.toggle_mode = true
		b.button_pressed = i == filter_index
		b.custom_minimum_size = Vector2(0, 48)
		b.add_theme_font_size_override("font_size", 15)
		b.pressed.connect(func(): filter_index = i; refresh())
		chips.add_child(b)
	_grid(_scroll(stash), profile.stash, Loadout.capacity(profile, db, "stash"), "stash", 6, HideoutLogic.FILTERS[filter_index][1])


func _detail_column(profile: Dictionary) -> void:
	var col := _column(230)
	var box := Style.section(col, "상세")
	var stack = Inventory.new_stack(db.items, sel.id, 1) if sel.get("src") == "trader" else HideoutLogic.selected_stack(sel, profile)
	if stack == null:
		box.add_child(Style.label("아이템을 눌러 선택하세요", 15, Style.DIM))
		return
	var title := Style.label(db.items[stack.id].name, 22, Style.ACCENT)
	title.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	box.add_child(title)
	for line in HideoutLogic.describe(stack, db):
		box.add_child(Style.label(line, 15))
	var gap := Control.new()
	gap.size_flags_vertical = SIZE_EXPAND_FILL
	box.add_child(gap)
	for a in HideoutLogic.actions(sel, profile, db, page, trader_id):
		var b := Button.new()
		b.text = a.label
		b.custom_minimum_size = Vector2(0, 52)
		b.pressed.connect(_run.bind(a))
		box.add_child(b)


func _grid(parent: Control, stacks: Array, capacity: int, src: String, columns: int, only := []) -> void:
	var grid := GridContainer.new()
	grid.columns = columns
	grid.add_theme_constant_override("h_separation", 6)
	grid.add_theme_constant_override("v_separation", 6)
	parent.add_child(grid)
	for i in stacks.size():
		if only.is_empty() or db.items[stacks[i].id].category in only:
			_cell(grid, stacks[i], {"src": src, "index": i})
	if only.is_empty():
		for i in range(stacks.size(), capacity):
			_cell(grid, null, {})


func _cell(parent: Control, stack, cell_sel: Dictionary, hint := "") -> void:
	var c := ItemCell.new()
	parent.add_child(c)
	c.setup(stack, db, not cell_sel.is_empty() and cell_sel == sel, hint)
	c.pressed.connect(func(): sel = {} if cell_sel == sel else cell_sel; refresh())


func _column(width: int) -> VBoxContainer:
	var v := VBoxContainer.new()
	v.custom_minimum_size.x = width
	v.add_theme_constant_override("separation", 12)
	_body.add_child(v)
	return v


func _scroll(parent: Control) -> ScrollContainer:
	var s := ScrollContainer.new()
	s.size_flags_vertical = SIZE_EXPAND_FILL
	s.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	parent.add_child(s)
	return s


# ---------- 동작 ----------

func _run(action: Dictionary) -> void:
	var r: Dictionary = game.callv(action.method, action.args)
	if r.ok:
		sel = {}
		refresh()
	else:
		toast(r.reason)


func _deploy() -> void:
	var before: Dictionary = game.profile.duplicate(true)
	var r: Dictionary = game.deploy(map_id)
	if not r.ok:
		toast(r.reason)
		return
	raid_requested.emit(map_id, r.loadout, before)


func show_result(outcome: String, summary: Dictionary) -> void:
	var ok := outcome == "extracted"
	var box := _modal("생환" if ok else "사망 — 장비 손실", Style.POSITIVE if ok else Style.NEGATIVE)
	for kind in [["gained", "획득", Style.POSITIVE, "+"], ["lost", "손실", Style.NEGATIVE, "-"]]:
		if summary[kind[0]].is_empty():
			continue
		box.add_child(Style.label(kind[1], 16, Style.DIM))
		for e in summary[kind[0]]:
			box.add_child(Style.label("%s%s ×%d" % [kind[3], db.items[e[0]].name, e[1]], 17, kind[2]))
	var delta: int = summary.delta_value
	box.add_child(Style.label("가치 변화  %s%s 크레딧" % ["+" if delta >= 0 else "-", _num(absi(delta))], 20, Style.ACCENT))
	var b := Button.new()
	b.text = "확인"
	b.custom_minimum_size = Vector2(0, 56)
	b.pressed.connect(func(): _overlay.queue_free(); _overlay = null; refresh())
	box.add_child(b)


## 화면을 덮는 창. 반환값은 내용을 넣을 VBox.
func _modal(title: String, color := Style.ACCENT) -> VBoxContainer:
	if _overlay:
		_overlay.queue_free()
	_overlay = ColorRect.new()
	_overlay.color = Color(0, 0, 0, 0.7)
	add_child(_overlay)
	_overlay.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	var center := CenterContainer.new()
	_overlay.add_child(center)
	center.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	var panel := PanelContainer.new()
	panel.custom_minimum_size = Vector2(520, 0)
	center.add_child(panel)
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 10)
	panel.add_child(box)
	box.add_child(Style.label(title, 26, color))
	move_child(_toast, -1)
	return box


func toast(text: String, seconds := 2.5) -> void:
	_toast.get_child(0).text = text
	_toast.visible = true
	_toast.reset_size()
	_toast.position = Vector2((size.x - _toast.size.x) / 2.0, size.y - _toast.size.y - 24)
	move_child(_toast, -1)
	get_tree().create_timer(seconds).timeout.connect(func():
		if _toast.get_child(0).text == text:  # 그사이 새 알림이 떴으면 그대로 둔다
			_toast.visible = false
	)


static func _num(n: int) -> String:
	var s := str(n)
	var out := ""
	while s.length() > 3:
		out = "," + s.right(3) + out
		s = s.left(s.length() - 3)
	return s + out
