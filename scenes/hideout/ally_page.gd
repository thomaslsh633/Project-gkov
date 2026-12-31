## 동료 화면: 왼쪽 대원 / 가운데 3D 모습 / 오른쪽 수치 / 아래 상태와 "함께 출격".
## 은신처 화면(hideout.gd)이 한 번만 만들어 두고 show_ally로 다시 그린다. 고르기는 pick_pressed로 알린다 ("" = 혼자).
extends VBoxContainer

signal pick_pressed(id: String)

const Style = preload("res://scenes/ui/ui_style.gd")
const CharacterPreview = preload("res://scenes/ui/character_preview.gd")
const RaidRules = preload("res://core/raid_rules.gd")
const DataRegistry = preload("res://systems/data_registry.gd")

var _id := ""
var _picked := false
var _list: VBoxContainer
var _stage: HBoxContainer
var _stats: VBoxContainer
var _name: Label
var _state: Label
var _cost: Label
var _go: Button


func _init() -> void:
	size_flags_horizontal = SIZE_EXPAND_FILL
	size_flags_vertical = SIZE_EXPAND_FILL
	add_theme_constant_override("separation", 8)
	_stage = HBoxContainer.new()
	_stage.size_flags_vertical = SIZE_EXPAND_FILL
	add_child(_stage)
	_list = VBoxContainer.new()
	_list.custom_minimum_size.x = 150
	_stage.add_child(_list)
	_stats = VBoxContainer.new()
	_stats.custom_minimum_size.x = 420
	_stats.alignment = BoxContainer.ALIGNMENT_CENTER
	_stats.add_theme_constant_override("separation", 14)
	_stage.add_child(_stats)

	var bar := PanelContainer.new()
	bar.custom_minimum_size.y = 104
	add_child(bar)
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 28)
	bar.add_child(h)
	var who := _pair(h)
	who.size_flags_horizontal = SIZE_EXPAND_FILL
	_name = Style.label("", 24)
	who.add_child(_name)
	_state = Style.label("", 17, Style.DIM)
	who.add_child(_state)
	var cost := _pair(h)
	cost.add_child(Style.label("출격 비용", 15, Style.DIM))
	_cost = Style.label("", 19)
	cost.add_child(_cost)
	_go = Button.new()
	_go.custom_minimum_size = Vector2(230, 72)
	_go.size_flags_vertical = SIZE_SHRINK_CENTER
	_go.add_theme_font_size_override("font_size", 21)
	_go.pressed.connect(func(): pick_pressed.emit("" if _picked else _id))
	h.add_child(_go)


func show_ally(profile: Dictionary, db: Dictionary) -> void:
	if _id == "":
		_id = db.allies.keys()[0]
		for id in db.allies:  # shortcut: 대원이 한 명이라 고르는 동작이 없다, 둘째 대원이 생기면 누를 때 _id와 모습을 바꾼다
			var b := Button.new()
			b.toggle_mode = true
			b.button_pressed = true
			b.action_mode = BaseButton.ACTION_MODE_BUTTON_PRESS
			b.pressed.connect(func(): b.set_pressed_no_signal(true))
			b.custom_minimum_size = Vector2(150, 84)
			b.text = "%s\n%s" % [db.allies[id].name, db.allies[id].role]
			_list.add_child(b)
		var body := CharacterPreview.new()
		body.size_flags_horizontal = SIZE_EXPAND_FILL
		_stage.add_child(body)
		_stage.move_child(body, 1)
		body.setup(db.rig, load(DataRegistry.SKIN_PATH % db.allies[_id].skin))
	var def: Dictionary = db.allies[_id]
	var gun: String = db.items[def.weapon].name
	for m in def.mods:
		gun += " + " + db.items[m].name
	for c in _stats.get_children():
		_stats.remove_child(c)
		c.queue_free()
	for row in [["체력", str(int(def.hp))], ["총", gun], ["헬멧", db.items[def.helmet].name], ["방탄복", db.items[def.armor].name],
			["배낭", "%s %d칸 · %dkg" % [db.items[def.bag].name, int(db.items[def.bag].bag.slots), int(def.carry)]],
			["탄약 건네기", "%d번" % int(def.ammo_gifts)], ["치료제 건네기", "%s %d번" % [db.items[def.med].name, int(def.med_gifts)]]]:
		var h := HBoxContainer.new()
		_stats.add_child(h)
		var title := Style.label(row[0], 17, Style.DIM)
		title.size_flags_horizontal = SIZE_EXPAND_FILL
		h.add_child(title)
		h.add_child(Style.label(row[1], 19))
	_picked = profile.ally.id == _id
	var why := RaidRules.ally_lack(profile, db, _id)
	_name.text = def.name
	_state.text = why if why != "" else "함께 출격" if _picked else "출격 가능"
	_cost.text = Style.comma(int(def.cost))
	_go.text = "혼자 출격" if _picked else "함께 출격"
	for k in [["normal", 0.92], ["hover", 1.0], ["pressed", 0.7]]:  # 고르기 전에는 흰 버튼, 고른 뒤에는 보통 버튼
		if _picked:
			_go.remove_theme_stylebox_override(k[0])
		else:
			_go.add_theme_stylebox_override(k[0], Style.box(Color(k[1], k[1], k[1]), Style.ACCENT, 1))
	for k in ["font_color", "font_hover_color", "font_pressed_color"]:
		if _picked:
			_go.remove_theme_color_override(k)
		else:
			_go.add_theme_color_override(k, Color(0.06, 0.06, 0.06))


func _pair(parent: Control) -> VBoxContainer:
	var v := VBoxContainer.new()
	v.alignment = BoxContainer.ALIGNMENT_CENTER
	parent.add_child(v)
	return v
