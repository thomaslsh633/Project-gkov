## 은신처 화면: [장비] [상인] [작업대] [의뢰] [시설] [출격] 탭과, 탭 없이 화면 전체를 쓰는 총기 모딩(page "mod")·스킬(page "skills")·동료(page "ally")·침대(page "sleep").
## 2단 틀: 왼쪽 = 내 것, 오른쪽 = 상대(장비 탭: 장착·배낭 | 창고, 상인 탭: 창고 | 상인 물건). 아래 = 선택한 물건의 동작 바.
## 칸 누르기 = 선택, 두 번 누르기 = 빠른 이동, 길게 누르기 = 상세 창. 실행은 동작 바(또는 상세 창)의 버튼으로만 한다.
## game(GameState)과 db는 bind()로 주입받고, 프로필이 바뀌면 화면을 통째로 다시 그린다.
extends Control

## 출격이 저장된 뒤 보낸다. 받는 쪽(main)이 레이드 화면으로 넘긴다.
signal raid_requested(map_id: String, loadout: Dictionary, before: Dictionary)
## "거점으로" 버튼: 화면을 닫고 거점으로 돌아간다
signal closed

const Style = preload("res://scenes/ui/ui_style.gd")
const ItemCell = preload("res://scenes/ui/item_cell.gd")
const ModPanel = preload("res://scenes/ui/mod_panel.gd")
const CharacterPreview = preload("res://scenes/ui/character_preview.gd")
const SkillPage = preload("res://scenes/hideout/skill_page.gd")
const AllyPage = preload("res://scenes/hideout/ally_page.gd")
const SleepPage = preload("res://scenes/hideout/sleep_page.gd")
const HideoutLogic = preload("res://scenes/hideout/hideout_logic.gd")
const Inventory = preload("res://core/inventory.gd")
const Loadout = preload("res://core/loadout.gd")
const Shop = preload("res://core/shop.gd")
const Quests = preload("res://core/quests.gd")
const RaidRules = preload("res://core/raid_rules.gd")
const Facilities = preload("res://core/facilities.gd")
const Weather = preload("res://core/weather.gd")
const Progress = preload("res://core/progress.gd")

const PAGES := [["gear", "장비"], ["trader", "상인"], ["workbench", "작업대"], ["quests", "의뢰"], ["facilities", "시설"], ["deploy", "출격"]]
const FULL_PAGES := {"mod": "총기 모딩", "skills": "스킬 트리", "ally": "동료", "sleep": "침대"}  # 탭 대신 제목이 보이는 화면
const GAP := 6        # 칸 사이
const SEP := 12       # 열 사이
const PAD := 16       # 패널 안쪽 여백 (좌우 합)
const SCROLL_W := 14  # 세로 스크롤 막대 자리
const BAR_H := 76     # 아래 동작 바 높이
const BAR_ACTIONS := 5  # 동작 바에 보이는 버튼 수. 나머지는 상세 창에 있다

var game: Node
var db: Dictionary
var page := "gear"
var sel := {}
var filter_index := 0
var map_id := ""
var trader_id := ""
var quest_id := ""  # 의뢰 탭에서 고른 의뢰
var recipe_id := ""  # 작업대 탭에서 고른 제작법
var mod_slot := ""  # 모딩 화면에서 고른 부착 칸 ("" = 모든 칸)

var _credits: Label
var _status: Label  # 레벨·과적·무게
var _tabs := {}
var _title: Label   # 탭 대신 보이는 제목 (모딩 화면)
var _back := ""     # 모딩 화면에서 돌아갈 탭 ("" = 거점)
var _body: HBoxContainer
var _bar_panel: PanelContainer
var _bar: HBoxContainer
var _detail: Control
var _preview: CharacterPreview
var _skills: SkillPage
var _ally: AllyPage
var _bed: SleepPage
var _toast: PanelContainer
var _margins := {}
var _scrolls: Array[ScrollContainer] = []  # 지금 그린 화면의 스크롤 (만든 순서)
var _drawn := ""                           # 마지막으로 그린 탭


func bind(p_game: Node, p_db: Dictionary, skin: Texture2D) -> void:
	game = p_game
	db = p_db
	map_id = db.maps.keys()[0]
	trader_id = db.traders.keys()[0]
	recipe_id = db.recipes.keys()[0]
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
	_margins = Style.safe_margins(self)
	for side in ["left", "top", "right", "bottom"]:
		margin.add_theme_constant_override("margin_" + side, _margins[side])
	var root := VBoxContainer.new()
	root.add_theme_constant_override("separation", 10)
	margin.add_child(root)

	var top := HBoxContainer.new()
	top.add_theme_constant_override("separation", 8)
	root.add_child(top)
	var back := Button.new()
	back.text = "← 뒤로"
	back.custom_minimum_size = Vector2(110, 60)
	back.pressed.connect(func():
		if page == "mod" and _back != "":
			_open(_back)
		else:
			hide()
			closed.emit())
	top.add_child(back)
	_title = Style.label("", 24)
	top.add_child(_title)
	var group := ButtonGroup.new()
	for p in PAGES:
		var b := Button.new()
		b.text = p[1]
		b.toggle_mode = true
		b.button_group = group
		b.custom_minimum_size = Vector2(96, 60)
		b.pressed.connect(func(): _open(p[0]))
		top.add_child(b)
		_tabs[p[0]] = b
	var spacer := Control.new()
	spacer.size_flags_horizontal = SIZE_EXPAND_FILL
	top.add_child(spacer)
	_status = Style.label("", 17)
	top.add_child(_status)
	var gap := Control.new()
	gap.custom_minimum_size.x = 20
	top.add_child(gap)
	_credits = Style.label("", 22, Style.ACCENT)
	top.add_child(_credits)

	_body = HBoxContainer.new()
	_body.size_flags_vertical = SIZE_EXPAND_FILL
	_body.add_theme_constant_override("separation", SEP)
	root.add_child(_body)

	_bar_panel = PanelContainer.new()
	_bar_panel.custom_minimum_size.y = BAR_H
	root.add_child(_bar_panel)
	_bar = HBoxContainer.new()
	_bar.add_theme_constant_override("separation", 8)
	_bar_panel.add_child(_bar)

	# 3D 미리보기는 한 번만 만들고 출격 탭에서만 붙인다 (매번 다시 만들지 않음)
	_preview = CharacterPreview.new()
	_preview.custom_minimum_size = Vector2(230, 280)
	_preview.setup(db.rig, skin)
	_skills = SkillPage.new()  # 보던 페이지와 스크롤을 지키게 이것도 한 번만
	_skills.unlock_pressed.connect(func(id: String): _run({"method": "unlock_skill", "args": [id]}))
	_ally = AllyPage.new()
	_ally.pick_pressed.connect(func(id: String): _run({"method": "pick_ally", "args": [id]}))
	_bed = SleepPage.new()
	_bed.sleep_pressed.connect(func(hour: int): _run({"method": "sleep", "args": [hour]}))

	_toast = PanelContainer.new()
	_toast.add_theme_stylebox_override("panel", Style.box(Color(0, 0, 0, 0.8), Style.ACCENT, 1))
	_toast.add_child(Style.label("", 18))
	_toast.visible = false
	_toast.mouse_filter = MOUSE_FILTER_IGNORE
	add_child(_toast)


func _notification(what: int) -> void:
	# 다른 탭에 있어 트리 밖이면 직접 해제한다
	if what == NOTIFICATION_PREDELETE:
		for kept in [_preview, _skills, _ally, _bed]:
			if is_instance_valid(kept) and kept.get_parent() == null:
				kept.free()


## 거점 시설에서 호출: 해당 탭으로 화면을 연다
func open_page(p: String) -> void:
	show()
	_back = ""
	_open(p)


func _open(p: String, p_sel := {}) -> void:
	page = p
	sel = p_sel
	refresh()


# ---------- 다시 그리기 ----------

func refresh() -> void:
	var profile: Dictionary = game.profile
	db = game.db  # 스킬을 열면 바뀐다
	_close_detail()
	_credits.text = "크레딧 %s" % Style.comma(int(profile.credits))
	var weight := Loadout.carry_weight(profile, db)
	var limit := float(db.rules.base_carry_weight)
	_status.text = "레벨 %d   %s무게 %.1f / %.0fkg" % [Progress.level(profile, db), "⚠ 과적 " if weight > limit else "", weight, limit]
	for p in _tabs:
		_tabs[p].visible = not FULL_PAGES.has(page)
		_tabs[p].set_pressed_no_signal(p == page)
	_title.visible = FULL_PAGES.has(page)
	_title.text = FULL_PAGES.get(page, "")
	var keep := _scrolls.map(func(s): return s.scroll_vertical) if page == _drawn else []
	_drawn = page
	_scrolls.clear()
	for kept in [_preview, _skills, _ally, _bed]:
		if kept.get_parent():
			kept.get_parent().remove_child(kept)
	for c in _body.get_children():
		_body.remove_child(c)
		c.queue_free()
	if Loadout.at(profile, sel) == null and sel.get("src") != "trader":
		sel = {}
	match page:
		"gear":
			_gear_page(profile)
		"mod":
			_mod_page(profile)
		"skills":
			_body.add_child(_skills)
			_skills.show_tree(profile, game.base_db)
		"ally":
			_body.add_child(_ally)
			_ally.show_ally(profile, db)
		"sleep":
			_body.add_child(_bed)
			_bed.show_sky(profile, db)
		"trader":
			_trader_page(profile)
		"workbench":
			_workbench_page(profile)
		"quests":
			_quests_page(profile)
		"facilities":
			_facilities_page(profile)
		"deploy":
			_deploy_page(profile)
	_fill_bar(profile)
	for s in _scrolls:  # 칸 위에서 끌어도 목록이 스크롤되게
		for b in s.find_children("*", "BaseButton", true, false):
			b.mouse_filter = MOUSE_FILTER_PASS
	# 다시 그려도 보던 자리를 지킨다. 스크롤 범위는 정렬이 끝나야 정해지므로 바로 정렬시킨 뒤 넣는다
	_body.propagate_notification(Container.NOTIFICATION_SORT_CHILDREN)
	for i in mini(keep.size(), _scrolls.size()):
		_scrolls[i].scroll_vertical = keep[i]


func _gear_page(profile: Dictionary) -> void:
	# 왼쪽: 장착 + 안전 주머니 | 배낭
	var col_a := _column(3 * _step() - GAP + PAD + SCROLL_W)
	var slots := _section(col_a, "장착")
	slots.get_parent().size_flags_vertical = SIZE_SHRINK_BEGIN
	var grid := _new_grid(slots, 3)
	for slot in db.rules.equipment_slots:
		var box := VBoxContainer.new()
		box.add_theme_constant_override("separation", 2)
		grid.add_child(box)
		_cell(box, profile.equipment[slot], {"src": "slot", "slot": slot})
		box.add_child(Style.label(HideoutLogic.SLOT_NAMES.get(slot, slot), 13, Style.DIM))
	_grid(_scroll(_section(col_a, "안전 주머니")), profile.pouch, Loadout.capacity(profile, db, "pouch"), "pouch", 3)

	var cap := Loadout.capacity(profile, db, "backpack")
	var col_b := _column(4 * _step() - GAP + PAD + SCROLL_W)
	var bag := _section(col_b, "배낭  %d / %d칸" % [profile.backpack.size(), cap],
			{"label": "전체 보관", "method": "store_all", "args": []} if not profile.backpack.is_empty() else {})
	_grid(_scroll(bag), profile.backpack, cap, "backpack", 4)

	# 오른쪽: 창고 (남은 너비에 맞춰 열 수를 정한다)
	var right := _column(0)
	right.size_flags_horizontal = SIZE_EXPAND_FILL
	_stash_section(profile, right, _inner_width() - col_a.custom_minimum_size.x - col_b.custom_minimum_size.x - 2 * SEP)


## 총기 모딩: 왼쪽 가진 총 / 가운데 고른 총의 부착 칸과 수치 / 오른쪽 맞는 부착물
func _mod_page(profile: Dictionary) -> void:
	var guns := HideoutLogic.guns(profile, db)
	if not sel in guns:
		sel = guns[0] if not guns.is_empty() else {}
	var left := _column(3 * _step() - GAP + PAD + SCROLL_W)
	var grid := _new_grid(_scroll(_section(left, "총기  %d정" % guns.size())), 3)
	for at in guns:
		var box := VBoxContainer.new()
		box.add_theme_constant_override("separation", 2)
		grid.add_child(box)
		_cell(box, Loadout.at(profile, at), at)
		box.add_child(Style.label(HideoutLogic.SLOT_NAMES[at.slot] if at.src == "slot" else HideoutLogic.CONTAINER_NAMES[at.src], 13, Style.DIM))
	var mid := _column(0)
	mid.size_flags_horizontal = SIZE_EXPAND_FILL
	var card := _section(mid, "부착 칸")
	var right := _column(400)
	if guns.is_empty():
		_section(right, "부착물")
		return
	var picked := mod_slot if mod_slot in db.items[Loadout.at(profile, sel).id].weapon.mod_slots else ""
	var panel := ModPanel.new()
	panel.size_flags_vertical = SIZE_EXPAND_FILL  # 남는 높이는 총 그림 자리가 쓴다
	card.add_child(panel)
	panel.setup(profile, db, sel, picked, _rows(_section(right, ModPanel.parts_title(picked))))
	panel.slot_picked.connect(func(s): mod_slot = s; refresh())
	panel.action_picked.connect(_run)


func _trader_page(profile: Dictionary) -> void:
	var half := (_inner_width() - SEP) / 2.0
	var left := _column(int(half))
	_stash_section(profile, left, half)

	var right := _column(0)
	right.size_flags_horizontal = SIZE_EXPAND_FILL
	var trader: Dictionary = db.traders[trader_id]
	var only: Array = HideoutLogic.FILTERS[filter_index][1]  # 창고 필터를 상인 물건에도 같이 쓴다
	var list := _section(right, "%s%s · 재고 갱신 %d회" % [trader.name, "" if only.is_empty() else " · " + HideoutLogic.FILTERS[filter_index][0],
			Shop.restock_in(profile, db, trader_id)])
	if db.traders.size() > 1:
		var chips := HBoxContainer.new()
		list.add_child(chips)
		for id in db.traders:
			var b := _button(db.traders[id].name, func(): trader_id = id; sel = {}; refresh())
			b.toggle_mode = true
			b.button_pressed = id == trader_id
			chips.add_child(b)
	var grid := _new_grid(_scroll(list), _cols(half))
	for entry in trader.stock:
		if not (only.is_empty() or db.items[entry.id].category in only):
			continue
		var left_n := Shop.stock_left(profile, db, trader_id, entry.id)
		var box := VBoxContainer.new()
		box.add_theme_constant_override("separation", 2)
		grid.add_child(box)
		_cell(box, Inventory.new_stack(db.items, entry.id, 1), {"src": "trader", "id": entry.id})
		if left_n == 0:
			box.modulate.a = 0.4
		var price := Style.label(Style.comma(int(db.items[entry.id].price)), 14, Style.ACCENT)
		box.add_child(price)
		box.add_child(Style.label("품절" if left_n == 0 else "남음 %d" % left_n, 12, Style.DIM))


## 작업대: 왼쪽 제작 목록 / 오른쪽 고른 물건의 정보·재료·제작 버튼
func _workbench_page(profile: Dictionary) -> void:
	var left := _column(int((_inner_width() - SEP) / 2.0))
	var rows := _rows(_section(left, "제작  %d가지" % db.recipes.size()))
	for id in db.recipes:
		var why := Facilities.lack(profile, db, db.recipes[id])
		_row(rows, "%s ×%d\n%s" % [db.items[id].name, int(db.recipes[id].qty), "만들 수 있음" if why == "" else why],
				id == recipe_id, why != "", func(): recipe_id = id; refresh())
	var right := _column(0)
	right.size_flags_horizontal = SIZE_EXPAND_FILL
	_card(right, HideoutLogic.recipe_card(profile, db, recipe_id))


## 의뢰: 왼쪽 목록(모두 수령) / 오른쪽 고른 의뢰의 내용·목표·보상·버튼
func _quests_page(profile: Dictionary) -> void:
	var half := (_inner_width() - SEP) / 2.0
	var left := _column(int(half))
	var ids := HideoutLogic.quest_list(profile, db)
	if quest_id == "" or not quest_id in ids:
		quest_id = ids[0] if not ids.is_empty() else ""
	var ready := Quests.ready_count(profile, db)
	var list := _section(left, "의뢰  %d개" % ids.size(), {"label": "모두 수령 (%d)" % ready, "method": "claim_all_quests", "args": []} if ready > 0 else {})
	var rows := _rows(list)
	for id in ids:
		var st := Quests.status(profile, db, id)
		_row(rows, "%s\n%s" % [db.quests[id].name, HideoutLogic.QUEST_STATUS[st]], id == quest_id, st == "claimed", func(): quest_id = id; refresh())

	var right := _column(0)
	right.size_flags_horizontal = SIZE_EXPAND_FILL
	var box := _section(right, "의뢰 내용")
	if quest_id == "":
		box.add_child(Style.label("없음", 16, Style.DIM))
		return
	var q: Dictionary = db.quests[quest_id]
	box.add_child(Style.label(q.name, 24, Style.ACCENT))
	box.add_child(Style.label("의뢰인: " + q.get("giver", "—"), 15, Style.DIM))
	var text := Style.label(q.text, 17)
	text.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	box.add_child(text)
	box.add_child(Style.label("목표: " + HideoutLogic.quest_goal(profile, db, quest_id), 17))
	box.add_child(Style.label("보상: " + HideoutLogic.quest_reward(db, quest_id), 17, Style.ACCENT))
	var gap := Control.new()
	gap.size_flags_vertical = SIZE_EXPAND_FILL
	box.add_child(gap)
	var a := HideoutLogic.quest_action(profile, db, quest_id)
	if not a.is_empty():
		var go := _button(a.label, _run.bind(a))
		go.custom_minimum_size.y = 64
		box.add_child(go)
	else:
		box.add_child(Style.label(HideoutLogic.QUEST_STATUS[Quests.status(profile, db, quest_id)], 16, Style.DIM))


## 시설: 왼쪽 시설 카드(지금·다음 효과, 비용, 업그레이드) / 오른쪽 창고(재료 확인)
func _facilities_page(profile: Dictionary) -> void:
	var half := (_inner_width() - SEP) / 2.0
	var left := _column(int(half))
	for id in db.facilities:
		_card(left, HideoutLogic.facility_card(profile, db, id))
	var right := _column(0)
	right.size_flags_horizontal = SIZE_EXPAND_FILL
	_stash_section(profile, right, half)


func _deploy_page(profile: Dictionary) -> void:
	var left := _column(300)
	var maps := _section(left, "작전 지역")
	for id in db.maps:
		var md: Dictionary = db.maps[id]
		var b := Button.new()
		b.toggle_mode = true
		b.button_pressed = id == map_id
		b.custom_minimum_size = Vector2(0, 96)
		b.alignment = HORIZONTAL_ALIGNMENT_LEFT
		b.text = "%s\n제한 %d분 · 위험도 %s" % [md.name, int(md.time_limit_sec) / 60, "★".repeat(int(md.danger)) + "☆".repeat(maxi(0, 3 - int(md.danger)))]
		b.pressed.connect(func(): map_id = id; refresh())
		maps.add_child(b)
	var m: Dictionary = db.maps[map_id]
	var enemies := PackedStringArray()
	for e in m.enemies:  # 같은 적이 여러 번 적혀 있으면 그만큼 자주 나온다
		if not db.enemies[e].name in enemies:
			enemies.append(db.enemies[e].name)
	maps.add_child(Style.label("출현: " + ", ".join(enemies), 14, Style.DIM))
	maps.add_child(Style.label("%02d시 · %s" % [int(profile.sky.hour), Weather.condition(db, profile.sky).name], 17, Style.ACCENT))

	var mid := _column(0)
	mid.size_flags_horizontal = SIZE_EXPAND_FILL
	var check := _section(mid, "출격 점검")
	for slot in db.rules.equipment_slots:
		var s = profile.equipment[slot]
		check.add_child(Style.label("%s   %s" % [HideoutLogic.SLOT_NAMES.get(slot, slot), "—" if s == null else db.items[s.id].name], 17, Style.TEXT if s else Style.DIM))
	check.add_child(Style.label("배낭 %d / %d칸 · 무게 %.1fkg" % [profile.backpack.size(), Loadout.capacity(profile, db, "backpack"), Loadout.carry_weight(profile, db)], 17))
	check.add_child(Style.label("잃을 수 있는 가치  %s 크레딧" % Style.comma(HideoutLogic.value_at_risk(profile, db)), 17, Style.ACCENT))
	var mate: String = profile.ally.id
	var why := RaidRules.ally_lack(profile, db, mate)
	check.add_child(Style.label("동료   %s" % ("—" if mate == "" else "%s · %s" % [db.allies[mate].name, "출격 비용 %s" % Style.comma(int(db.allies[mate].cost)) if why == "" else why]), 17, Style.TEXT if why == "" else Style.DIM))
	var next := Progress.to_next(profile, db)
	check.add_child(Style.label("레벨 %d%s" % [Progress.level(profile, db), " · 다음까지 경험치 %s" % Style.comma(next) if next > 0 else " (최고)"], 17))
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

	var right := _column(230)
	right.add_child(_preview)


# ---------- 공용 ----------

## width: 이 창고 패널이 차지할 바깥 너비 -> 그 안에 들어가는 만큼 열을 만든다
func _stash_section(profile: Dictionary, parent: Control, width: float) -> void:
	var stash := _section(parent, "창고  %d / %d칸" % [profile.stash.size(), Loadout.capacity(profile, db, "stash")],
			HideoutLogic.sort_action("stash"))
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
	_grid(_scroll(stash), profile.stash, Loadout.capacity(profile, db, "stash"), "stash", _cols(width), HideoutLogic.FILTERS[filter_index][1])


## 아래 동작 바: 선택한 물건의 이름·요약 + 동작 버튼 + 상세
func _fill_bar(profile: Dictionary) -> void:
	for c in _bar.get_children():
		_bar.remove_child(c)
		c.queue_free()
	_bar_panel.visible = page in ["gear", "trader", "facilities"]
	var stack = _selected(profile)
	if stack == null:
		return
	var info := Style.label("%s   %s" % [db.items[stack.id].name, HideoutLogic.describe(stack, db)[0]], 17)
	info.size_flags_horizontal = SIZE_EXPAND_FILL
	info.clip_text = true
	info.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	_bar.add_child(info)
	var acts := HideoutLogic.actions(sel, profile, db, page, trader_id)
	for a in acts.slice(0, BAR_ACTIONS):
		_bar.add_child(_button(a.label, _run.bind(a)))
	if page == "gear" and HideoutLogic.moddable(stack, db):
		_bar.add_child(_button("총기 모딩", func():
			_back = "gear"
			_open("mod", sel)))
	_bar.add_child(_button("상세", func(): _open_detail(sel)))


## 길게 누르기 / 상세 버튼: 가운데 창에 전체 정보와 같은 동작 버튼
func _open_detail(cell_sel: Dictionary) -> void:
	if sel != cell_sel:
		sel = cell_sel
		refresh()
	var profile: Dictionary = game.profile
	var stack = _selected(profile)
	if stack == null:
		return
	_detail = Control.new()
	add_child(_detail)
	_detail.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	var dim := ColorRect.new()
	dim.color = Color(0, 0, 0, 0.6)
	_detail.add_child(dim)
	dim.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	dim.gui_input.connect(func(e):
		if e is InputEventMouseButton and e.pressed:
			_close_detail())
	var center := CenterContainer.new()
	center.mouse_filter = MOUSE_FILTER_IGNORE  # 창 바깥을 누르면 dim이 받아서 닫는다
	_detail.add_child(center)
	center.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	var panel := PanelContainer.new()
	panel.add_theme_stylebox_override("panel", Style.box(Color(0.08, 0.08, 0.08, 0.97), Style.LINE, 1, 8))
	center.add_child(panel)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 8)
	v.custom_minimum_size.x = 460
	panel.add_child(v)
	v.add_child(Style.label(db.items[stack.id].name, 24, Style.ACCENT))
	for line in HideoutLogic.describe(stack, db):
		var l := Style.label(line, 16)
		l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		v.add_child(l)
	var row := HFlowContainer.new()
	row.add_theme_constant_override("h_separation", 8)
	row.add_theme_constant_override("v_separation", 8)
	v.add_child(row)
	for a in HideoutLogic.actions(sel, profile, db, page, trader_id):
		row.add_child(_button(a.label, _run.bind(a)))
	row.add_child(_button("닫기", _close_detail))
	move_child(_toast, -1)


func _close_detail() -> void:
	if _detail:
		_detail.queue_free()
		_detail = null


func _selected(profile: Dictionary):
	return Inventory.new_stack(db.items, sel.id, 1) if sel.get("src") == "trader" else Loadout.at(profile, sel)


## 세로 목록 (의뢰·제작): 스크롤되는 상자와 두 줄짜리 고르기 버튼
func _rows(parent: Control) -> VBoxContainer:
	var rows := VBoxContainer.new()
	rows.add_theme_constant_override("separation", 6)
	_scroll(parent).add_child(rows)
	rows.size_flags_horizontal = SIZE_EXPAND_FILL
	return rows


func _row(rows: Control, text: String, picked: bool, dim: bool, on_press: Callable) -> void:
	var b := Button.new()
	b.toggle_mode = true
	b.button_pressed = picked
	b.alignment = HORIZONTAL_ALIGNMENT_LEFT
	b.custom_minimum_size = Vector2(0, 72)
	b.text = text
	if dim:
		b.modulate.a = 0.45
	b.pressed.connect(on_press)
	rows.add_child(b)


## 시설·제작 카드 (HideoutLogic.facility_card, recipe_card)
func _card(parent: Control, card: Dictionary) -> void:
	var sec := _section(parent, card.title)
	sec.get_parent().size_flags_vertical = SIZE_SHRINK_BEGIN
	for line in card.lines:
		var l := Style.label(line, 16)
		l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		sec.add_child(l)
	if not card.action.is_empty():
		var b := _button(card.action.label, _run.bind(card.action))
		b.disabled = not card.can
		sec.add_child(b)


## 제목 줄에 버튼 하나(action)를 붙일 수 있는 패널. 반환값은 내용을 넣을 VBox.
func _section(parent: Control, title: String, action := {}) -> VBoxContainer:
	var v := Style.section(parent, title)
	if action.is_empty():
		return v
	var head: Label = v.get_node("Title")
	var row := HBoxContainer.new()
	v.add_child(row)
	v.move_child(row, 0)
	head.reparent(row)
	head.size_flags_horizontal = SIZE_EXPAND_FILL
	head.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	var b := _button(action.label, _run.bind(action))
	b.custom_minimum_size = Vector2(110, 48)
	row.add_child(b)
	return v


func _grid(parent: Control, stacks: Array, capacity: int, src: String, columns: int, only := []) -> void:
	var grid := _new_grid(parent, columns)
	for i in stacks.size():
		if only.is_empty() or db.items[stacks[i].id].category in only:
			_cell(grid, stacks[i], {"src": src, "index": i})
	if only.is_empty():
		for i in range(stacks.size(), capacity):
			_cell(grid, null, {})


func _new_grid(parent: Control, columns: int) -> GridContainer:
	var grid := GridContainer.new()
	grid.columns = columns
	grid.add_theme_constant_override("h_separation", GAP)
	grid.add_theme_constant_override("v_separation", GAP)
	parent.add_child(grid)
	return grid


func _cell(parent: Control, stack, cell_sel: Dictionary, hint := "") -> void:
	var c := ItemCell.new()
	parent.add_child(c)
	c.setup(stack, db, not cell_sel.is_empty() and cell_sel == sel, hint, Loadout.quick(game.profile, db))
	c.pressed.connect(func():
		if c.long_done:  # 길게 누른 뒤 손을 뗀 것은 선택으로 치지 않는다
			return
		sel = {} if cell_sel == sel and page != "mod" else cell_sel
		refresh())
	if stack != null and not cell_sel.is_empty():
		c.long_pressed.connect(func(): _open_detail(cell_sel))
		c.double_tapped.connect(func(): _quick(cell_sel))


func _button(text: String, on_press: Callable) -> Button:
	var b := Button.new()
	b.text = text
	b.custom_minimum_size = Vector2(96, 56)
	b.pressed.connect(on_press)
	return b


func _column(width: int) -> VBoxContainer:
	var v := VBoxContainer.new()
	v.custom_minimum_size.x = width
	v.add_theme_constant_override("separation", SEP)
	_body.add_child(v)
	return v


func _scroll(parent: Control) -> ScrollContainer:
	var s := ScrollContainer.new()
	s.size_flags_vertical = SIZE_EXPAND_FILL
	s.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	parent.add_child(s)
	_scrolls.append(s)
	return s


static func _step() -> int:
	return Style.CELL_SIZE + GAP


## 바깥 너비 width인 패널에 들어가는 칸 열 수
static func _cols(width: float) -> int:
	return maxi(3, int((width - PAD - SCROLL_W + GAP) / _step()))


func _inner_width() -> float:
	# 트리 밖(헤드리스 테스트)에서는 기준 해상도 너비
	var w: float = get_viewport_rect().size.x if is_inside_tree() else float(ProjectSettings.get_setting("display/window/size/viewport_width"))
	return w - _margins.left - _margins.right


# ---------- 동작 ----------

## 두 번 누르기: 빠른 이동 (상인 물건은 실수로 사지 않게 아무것도 안 함)
func _quick(cell_sel: Dictionary) -> void:
	if page == "mod":  # 총을 고르는 화면이라 옮기지 않는다
		return
	var a := HideoutLogic.quick_action(cell_sel, game.profile, db)
	if not a.is_empty():
		_run(a)


func _run(action: Dictionary) -> void:
	var r: Dictionary = game.callv(action.method, action.args)
	if r.ok:
		if action.method != "set_quick":  # 지정은 물건을 옮기지 않으니 계속 고르고 있는다
			sel = r.get("sel", {}) if page == "mod" else {}  # 모딩 화면은 만지던 총을 계속 고르고 있는다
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
