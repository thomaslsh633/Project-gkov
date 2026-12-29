## 총기 모딩 판: 총 그림 자리와 이름, 부착 칸, 수치, 맞는 부착물 목록. 거점의 모딩 화면과 레이드 가방 창의 가운데가 함께 쓴다.
## 무엇을 할 수 있는지는 HideoutLogic이 정한다. 누르면 알리기만 하고 실행은 받는 쪽이 한다.
extends VBoxContainer

signal slot_picked(mod_slot: String)     # 고른 칸을 다시 누르면 "" (모든 칸의 부착물)
signal action_picked(action: Dictionary)

const Style = preload("res://scenes/ui/ui_style.gd")
const HideoutLogic = preload("res://scenes/hideout/hideout_logic.gd")
const Loadout = preload("res://core/loadout.gd")
const ART := "res://art/guns/%s.png"  # 총 그림: 아이템 id로 넣으면 나온다. 없으면 빈 자리로 둔다


## gun: 총의 자리 (Loadout.at). mod_slot: 고른 부착 칸. parts: 부착물 목록을 넣을 상자 (null이면 목록 없음)
func setup(profile: Dictionary, db: Dictionary, gun: Dictionary, mod_slot: String, parts: Control) -> void:
	var stack: Dictionary = Loadout.at(profile, gun)
	var def: Dictionary = db.items[stack.id]
	var mods: Dictionary = stack.get("mods", {})
	add_theme_constant_override("separation", 8)
	var frame := PanelContainer.new()  # 총 그림 위에 이름을 얹는다
	frame.custom_minimum_size.y = 130
	frame.size_flags_vertical = SIZE_EXPAND_FILL
	add_child(frame)
	if ResourceLoader.exists(ART % def.id):
		var art := TextureRect.new()
		art.texture = load(ART % def.id)
		art.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		art.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		frame.add_child(art)
	var head := VBoxContainer.new()
	frame.add_child(head)
	head.add_child(Style.label(def.name, 22, Style.ACCENT))
	var summary := Style.label(HideoutLogic.gun_summary(stack, db), 14, Style.DIM)
	summary.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	head.add_child(summary)

	var slots := _grid(3)
	for s in def.weapon.mod_slots:
		var b := Button.new()
		b.toggle_mode = true
		b.button_pressed = s == mod_slot
		b.text = "%s\n%s" % [HideoutLogic.MOD_SLOT_NAMES[s], db.items[mods[s]].name if mods.has(s) else "—"]
		b.custom_minimum_size = Vector2(0, 60)
		b.size_flags_horizontal = SIZE_EXPAND_FILL
		b.clip_text = true
		b.add_theme_font_size_override("font_size", 15)
		b.pressed.connect(func(): slot_picked.emit("" if s == mod_slot else s))
		slots.add_child(b)

	var stats := _grid(2)
	for row in HideoutLogic.gun_stats(stack, db):
		var line := HBoxContainer.new()
		line.size_flags_horizontal = SIZE_EXPAND_FILL
		stats.add_child(line)
		var name := Style.label(row[0], 14, Style.DIM)
		name.size_flags_horizontal = SIZE_EXPAND_FILL
		line.add_child(name)
		line.add_child(Style.label(row[1], 14, Style.ACCENT if row[2] else Style.DIM))

	if parts == null:
		return
	var list := HideoutLogic.mod_parts(profile, db, gun, mod_slot)
	for a in list:
		var b := Button.new()
		b.text = a.label + ("\n" + a.note if a.note != "" else "")
		b.alignment = HORIZONTAL_ALIGNMENT_LEFT
		b.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		b.custom_minimum_size = Vector2(0, 56)
		b.mouse_filter = MOUSE_FILTER_PASS  # 목록 위에서 끌면 스크롤되게
		b.add_theme_font_size_override("font_size", 14)
		b.pressed.connect(action_picked.emit.bind(a))
		parts.add_child(b)
	if list.is_empty():
		parts.add_child(Style.label("없음", 14, Style.DIM))


static func parts_title(mod_slot: String) -> String:
	return "부착물" if mod_slot == "" else "부착물 · " + HideoutLogic.MOD_SLOT_NAMES[mod_slot]


func _grid(columns: int) -> GridContainer:
	var g := GridContainer.new()
	g.columns = columns
	g.add_theme_constant_override("h_separation", 6 if columns == 3 else 20)
	g.add_theme_constant_override("v_separation", 6 if columns == 3 else 2)
	add_child(g)
	return g
