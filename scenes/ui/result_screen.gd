## 출격 결과 화면: 생환/사망/포기, 생존 시간·처치·경험치·가치 변화, 획득·손실 목록. "거점으로"를 누르면 closed.
extends Control

signal closed

const Style = preload("res://scenes/ui/ui_style.gd")
const TITLES := {"extracted": "생환", "died": "사망", "abandoned": "레이드 포기"}


## summary: HideoutLogic.raid_summary 결과. stats: {map, time_sec, kills}
func setup(db: Dictionary, outcome: String, summary: Dictionary, stats: Dictionary) -> void:
	theme = Style.make_theme()
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	var bg := ColorRect.new()
	bg.color = Color(Style.BG, 0.92)
	add_child(bg)
	bg.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	var margin := MarginContainer.new()
	add_child(margin)
	margin.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	var m := Style.safe_margins(self)
	for side in m:
		margin.add_theme_constant_override("margin_" + side, m[side] + 24)
	var root := VBoxContainer.new()
	root.add_theme_constant_override("separation", 16)
	margin.add_child(root)

	root.add_child(Style.label(TITLES.get(outcome, outcome), 56))
	var sub := "%s · 장비를 가지고 돌아왔습니다" if outcome == "extracted" else "%s · 안전 주머니 밖의 장비를 잃었습니다"
	root.add_child(Style.label(sub % stats.map, 18, Style.DIM))

	var body := HBoxContainer.new()
	body.size_flags_vertical = SIZE_EXPAND_FILL
	body.add_theme_constant_override("separation", 16)
	root.add_child(body)
	var left := Style.section(body, "기록")
	left.get_parent().custom_minimum_size.x = 320
	var t := int(stats.time_sec)
	var lv: Array = summary.levels
	var level_text := "레벨 업! %d → %d" % lv if lv[1] > lv[0] else "레벨 %d" % lv[1]
	if int(summary.to_next) > 0:
		level_text += " · 다음까지 %d" % int(summary.to_next)
	for row in [["생존 시간", "%d:%02d" % [t / 60, t % 60]], ["처치", "%d" % int(stats.kills)], ["경험치 · " + level_text, "+%d" % int(summary.xp)],
			["가치 변화", "%s%d 크레딧" % ["+" if summary.delta_value >= 0 else "−", absi(int(summary.delta_value))]]]:
		left.add_child(Style.label(row[0], 15, Style.DIM))
		left.add_child(Style.label(row[1], 30))
	for kind in [["gained", "획득", "+"], ["lost", "손실", "−"]]:
		var col := Style.section(body, kind[1])
		col.get_parent().size_flags_horizontal = SIZE_EXPAND_FILL
		if summary[kind[0]].is_empty():
			col.add_child(Style.label("없음", 17, Style.DIM))
		for e in summary[kind[0]]:
			col.add_child(Style.label("%s %s ×%d" % [kind[2], db.items[e[0]].name, e[1]], 17))

	var go := Button.new()
	go.text = "거점으로"
	go.custom_minimum_size = Vector2(0, 68)
	go.add_theme_font_size_override("font_size", 24)
	go.pressed.connect(func(): queue_free(); closed.emit())
	root.add_child(go)
