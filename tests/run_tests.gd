## 헤드리스 테스트: godot --headless --path . --script res://tests/run_tests.gd
## 실패가 하나라도 있으면 종료 코드 1.
extends SceneTree

const DataRegistry = preload("res://systems/data_registry.gd")
const Inventory = preload("res://core/inventory.gd")
const Loadout = preload("res://core/loadout.gd")
const Shop = preload("res://core/shop.gd")
const RaidRules = preload("res://core/raid_rules.gd")
const Weather = preload("res://core/weather.gd")
const SleepPage = preload("res://scenes/hideout/sleep_page.gd")
const Combat = preload("res://core/combat.gd")
const Loot = preload("res://core/loot.gd")
const SaveCodec = preload("res://core/save_codec.gd")
const DataValidator = preload("res://core/data_validator.gd")
const PixelBox = preload("res://core/box_mesh.gd")
const GameState = preload("res://systems/game_state.gd")
const HideoutLogic = preload("res://scenes/hideout/hideout_logic.gd")
const Hideout = preload("res://scenes/hideout/hideout.gd")
const Grid = preload("res://core/grid.gd")
const MapGen = preload("res://core/map_gen.gd")
const Throwables = preload("res://core/throwables.gd")
const Flight = preload("res://core/flight.gd")
const RaidSim = preload("res://core/raid_sim.gd")
const Lift = preload("res://core/lift.gd")
const BaseMap = preload("res://core/base_map.gd")
const SiteMap = preload("res://core/site_map.gd")
const Base = preload("res://scenes/base/base.gd")
const Title = preload("res://scenes/title/title.gd")
const ResultScreen = preload("res://scenes/ui/result_screen.gd")
const SaveStore = preload("res://systems/save_store.gd")
const Raid = preload("res://scenes/raid/raid.gd")
const RaidFx = preload("res://scenes/raid/raid_fx.gd")
const RaidSky = preload("res://scenes/raid/raid_sky.gd")
const RaidLight = preload("res://scenes/raid/raid_light.gd")
const RaidBlocks = preload("res://scenes/raid/raid_blocks.gd")
const Shapes = preload("res://scenes/raid/shapes.gd")
const FxOverlay = preload("res://scenes/raid/fx_overlay.gd")
const RaidHud = preload("res://scenes/raid/raid_hud.gd")
const RaidWindow = preload("res://scenes/raid/raid_window.gd")
const RaidMarks = preload("res://scenes/raid/raid_marks.gd")
const TouchControls = preload("res://scenes/ui/touch_controls.gd")
const ControlsEditor = preload("res://scenes/title/controls_editor.gd")
const ItemCellScript = preload("res://scenes/ui/item_cell.gd")
const Quests = preload("res://core/quests.gd")
const Facilities = preload("res://core/facilities.gd")
const EnemyAI = preload("res://core/enemy_ai.gd")
const Cover = preload("res://core/cover.gd")
const Props = preload("res://core/props.gd")
const Lighting = preload("res://core/lighting.gd")
const LampPlan = preload("res://core/lamp_plan.gd")
const Furnish = preload("res://core/furnish.gd")
const Squad = preload("res://core/squad.gd")
const Progress = preload("res://core/progress.gd")
const Crafting = preload("res://core/crafting.gd")
const Bag = preload("res://core/bag.gd")
const Gunplay = preload("res://core/gunplay.gd")
const Heights = preload("res://core/heights.gd")
const Interact = preload("res://core/interact.gd")
const Senses = preload("res://core/senses.gd")
const Supplies = preload("res://core/supplies.gd")
const RaidPlayer = preload("res://core/raid_player.gd")
const Drone = preload("res://core/drone.gd")
const Skills = preload("res://core/skills.gd")
const SkillPage = preload("res://scenes/hideout/skill_page.gd")
const Ally = preload("res://core/ally.gd")
const AllyBag = preload("res://core/ally_bag.gd")

const SAVE := "user://test_save.json"


## 테스트 도중의 스크립트·엔진 오류도 실패로 센다 (오류가 난 함수만 멈추고 테스트는 그냥 지나가 버리므로)
class ErrorCounter extends Logger:
	var lines := PackedStringArray()
	func _log_error(_fn: String, file: String, line: int, code: String, why: String, _notify: bool, type: int, _trace: Array[ScriptBacktrace]) -> void:
		if type != ERROR_TYPE_WARNING:
			lines.append("%s:%d %s" % [file, line, why if why != "" else code])


var errors := ErrorCounter.new()
var failures := 0
var checks := 0
var db: Dictionary


func _initialize() -> void:
	OS.add_logger(errors)
	var loaded := DataRegistry.load_db("res://data")
	check(loaded.errors.is_empty(), "실제 데이터 검증 통과: %s" % "\n".join(loaded.errors))
	db = loaded.db
	if failures == 0:
		test_inventory()
		test_loadout()
		test_shop()
		test_combat_and_loot()
		test_raid_rules()
		test_save_codec()
		test_validator_catches_bad_refs()
		test_box_mesh_uv()
		test_game_state_persistence()
		test_hideout_logic()
		test_hideout_ui()
		test_grid()
		test_map_gen()
		test_raid_sim()
		_test_sprint_fcs_032()
		_test_sprint_noise_033()
		_test_data_shape_033()
		_test_new_data_033()
		_test_damage_037()
		_test_fog_038()
		_test_use_038()
		_test_npc_038()
		_test_drone_040()
		_test_drone_items_040()
		_test_drone_inside_041()
		_test_ai_fair_043()
		_test_ai_cover_043()
		_test_body_loot_043()
		_test_squad_044()
		_test_walk_045()
		_test_traits_046()
		_test_alarm_046()
		_test_reach_047()
		_test_dodge_047()
		_test_sill_049()
		_test_heights_051()
		_test_throw_054()
		_test_skills_052()
		_test_stats_in_raid_052()
		_test_custom_ends_052()
		_test_ally_rules_053()
		_test_ally_follow_053()
		_test_ally_fight_053()
		_test_ally_engage_056()
		_test_ally_report_056()
		_test_blast_corner_0561()
		_test_aim_down_057()
		_test_stairs_058()
		_test_ally_gifts_053()
		_test_ally_down_053()
		_test_ally_gear_055()
		_test_ally_trade_055()
		_test_ally_collect_055()
		_test_ally_settle_055()
		_test_smooth_steps_0551()
		_test_drone_enemies_041()
		_test_drone_repair_041()
		_test_props_065()
		_test_stuck_069()
		_test_lighting_066()
		test_architecture()
		root.content_scale_aspect = Window.CONTENT_SCALE_ASPECT_IGNORE  # 헤드리스 창은 정사각형이라, 늘 기준 화면(1280×720)으로
		await process_frame  # 여기부터는 창이 있어 화면이 실제로 배치된다
		_test_settings_018()
		_test_view_025()
		_test_lift_screen_026()
		await _test_mod_screen_027()
		await _test_raid_window_027()
		_test_heights_screen_051()
		_test_skill_screen_052()
		_test_combat_fx_029()
		_test_camera_030()
		_test_sound_dir_031()
		_test_sprint_hud_032()
		_test_hud_parts_034()
		_test_base_060()
		_test_sky_060()
		_test_site_061()
		_test_roofs_061()
		_test_big_raid_061()
		_test_site_data_061()
		_test_bunkers_062()
		_test_fences_062()
		_test_halls_063()
		_test_props_screen_065()
		_test_shapes_069()
		_test_furnish_070()
		_test_outer_walls_071()
		_test_floors_072()
		_test_lamps_066()
		_test_lamp_plan_067()
		_test_sky_068()
		_test_light_map_068()
		_test_between_068()
		_test_lighting_screen_066()
		_test_aim_fan_035()
		_test_height_aim_049()
		_test_extra_keys_050()
		_test_story_038()
		_test_drone_view_040()
		_test_ally_raid_screen_053()
		_test_ally_base_screen_053()
		await _test_ally_window_055()
		await test_stash_scroll()
		await test_hud_layout()
		await test_controls_editor()
	check(errors.lines.is_empty(), "테스트 도중 오류: %s" % "\n".join(errors.lines))
	print("%d개 검사 중 실패 %d" % [checks, failures])
	quit(1 if failures > 0 else 0)


func check(cond: bool, msg: String) -> void:
	checks += 1
	if not cond:
		failures += 1
		printerr("실패: " + msg)


## 창고 아래쪽 칸을 골라도 목록이 맨 위로 튀지 않는다
func test_stash_scroll() -> void:
	GameState.delete_slot(SAVE)
	var g := GameState.new()
	g.setup(db, SAVE)
	for i in 60:
		g.profile.stash.append(Inventory.new_stack(db.items, "fuel_can", 1))
	var h := Hideout.new()
	root.add_child(h)
	h.bind(g, db, null)
	h.open_page("trader")
	await process_frame
	h._scrolls[0].scroll_vertical = 200  # 상인 탭의 첫 스크롤이 창고
	h.sel = {"src": "stash", "index": 30}
	h.refresh()
	check(h._scrolls[0].scroll_vertical == 200, "창고 스크롤 유지: %d" % h._scrolls[0].scroll_vertical)
	h.open_page("gear")
	check(h._scrolls.all(func(x): return x.scroll_vertical == 0), "다른 탭은 맨 위부터")
	for dy in [-4.0, -120.0]:
		await process_frame
		h.sel = {}
		var stash: ScrollContainer = h._scrolls[-1]
		_swipe(stash.find_children("*", "BaseButton", true, false)[8].get_global_rect().get_center(), dy)
		if dy == -4.0:
			check(h.sel.get("src") == "stash", "창고 칸을 누르면(손 떨림 4px) 고르기: %s" % h.sel)
		else:
			check(h.sel.is_empty() and stash.scroll_vertical > 50, "창고 칸 위에서 끌면 스크롤만: %d" % stash.scroll_vertical)
	h.free()
	g.free()
	GameState.delete_slot(SAVE)


## 손가락으로 누른 채 세로로 dy만큼 끌고 뗀다 (기기와 같은 터치 이벤트)
func _swipe(at: Vector2, dy: float) -> void:
	var to_window := root.get_final_transform()
	for step in [[0.0, true], [dy, null], [dy, false]]:
		var ev = InputEventScreenDrag.new() if step[1] == null else InputEventScreenTouch.new()
		ev.position = to_window * (at + Vector2(0, step[0]))
		if step[1] == null:
			ev.relative = to_window.basis_xform(Vector2(0, dy))
			ev.screen_relative = ev.relative
		else:
			ev.pressed = step[1]
		Input.parse_input_event(ev)
		Input.flush_buffered_events()


## 버튼 크기·왼손 모드마다 버튼이 화면 안에 있고 서로, 진행 막대, 탈출 표시와 겹치지 않는다
func test_hud_layout() -> void:
	for left in [false, true]:
		for scale in GameState.BUTTON_SCALES:
			var hud := RaidHud.new()
			hud.db = db
			hud.settings = {"left_hand": left, "button_scale": scale}
			root.add_child(hud)
			await process_frame
			var view: Rect2 = hud._root.get_viewport_rect()
			var bar: Rect2 = hud._progress.get_parent().get_global_rect()
			var exit_mark: Rect2 = hud.fx.exit_area.grow(10)  # 꺾쇠는 구역 밖으로 10px 나온다
			var bad := ["진행 막대-탈출 표시"] if exit_mark.intersects(bar) else []
			var pads: Dictionary = hud.controls.pads.duplicate()
			for id in TouchControls.KEYS.keys().filter(func(k): return TouchControls.KEYS[k].has("extra")):  # 처음에는 꺼져 있는 키
				if view.intersects(pads[id].get_global_rect()):
					bad.append(id)
				pads.erase(id)
			for a in pads:
				var r: Rect2 = pads[a].get_global_rect()
				if not view.encloses(r) or r.intersects(bar) or r.intersects(exit_mark):
					bad.append(a)
				for b in pads:
					if a < b and r.get_center().distance_to(pads[b].get_global_rect().get_center()) < pads[a].radius + pads[b].radius:
						bad.append("%s-%s" % [a, b])
			check(view.size == Vector2(1280, 720) and bad.is_empty(), "버튼 배치 (왼손 %s, %d%%): %s" % [left, scale * 100, bad])
			hud.free()


## 조작키 편집: 끌기·크기·삭제·추가·되돌리기가 저장되고 레이드 HUD에 그대로 나온다
func test_controls_editor() -> void:
	var path := "user://test_controls_019.json"
	GameState.delete_slot(path)
	var g := GameState.new()
	g.load_settings(db, path)
	var t := Title.new()
	root.add_child(t)
	t.bind(g, db, 3)
	t._settings()
	check(["화면 · 조작", "난이도", "조작키"].all(func(x): return _find_button(t, x) != null) and _find_button(t, "진동") == null, "설정: 큰 분류 세 개만")
	await process_frame
	var list: ScrollContainer = t._overlay.find_children("*", "ScrollContainer", true, false)[0]
	_swipe(_find_button(t, "난이도").get_global_rect().get_center(), -100)
	check(list.scroll_vertical > 30 and _find_button(t, "직접 설정") == null, "큰 분류: 버튼 위에서 끌면 스크롤만: %d" % list.scroll_vertical)
	_find_button(t, "조작키").pressed.emit()
	var e = t._overlay
	await process_frame
	check(e.get_viewport_rect().size == Vector2(1280, 720) and e._keys.size() == 13, "편집기: 처음에는 기본 키 13개")

	# 끌어 옮기기: 살짝 떨린 것은 옮기지 않고, 화면 밖으로 끌면 끝에서 멈춘다
	var roll: Vector2 = e._keys.roll.at
	_drag(e, roll, roll + Vector2(4, 3))
	check(e.selected == "roll" and g.settings.controls.is_empty(), "편집기: 누르기만 하면 고르기")
	_drag(e, roll + Vector2(5, 5), Vector2(505, 305))
	check(e._keys.roll.at.is_equal_approx(Vector2(500, 300)) and g.settings.controls.has("roll"), "편집기: 끌어 옮기고 저장: %s" % e._keys.roll.at)
	_drag(e, e._keys.quick1.at, Vector2(3000, -500))
	check(e._keys.quick1.at.is_equal_approx(Vector2(1280 - 16 - 40, 12 + TouchControls.TOP + 40)), "편집기: 화면 안, 위쪽 정보 아래에서 멈춤: %s" % e._keys.quick1.at)
	_drag(e, e._keys.move.at, Vector2(400, 400))
	check(e._bigger.disabled and e._delete_b.disabled, "편집기: 스틱은 크기·삭제 없음")

	# 크기: 10%씩, 범위 끝에서 멈춤
	_drag(e, e._keys.roll.at, e._keys.roll.at)
	for i in 12:
		if not e._bigger.disabled:
			e._bigger.pressed.emit()
	check(is_equal_approx(e._keys.roll.r, 40.0 * TouchControls.SIZES[1]) and e._bigger.disabled and not e._smaller.disabled, "편집기: 크기 범위")

	# 삭제와 추가
	_drag(e, e._keys.reload.at, e._keys.reload.at)
	e._delete_b.pressed.emit()
	check(not e._keys.has("reload") and e._hidden() == ["reload", "fire2", "swap", "primary", "secondary", "melee", "run", "walk", "raise", "lower", "ally", "bag", "pause"], "편집기: 삭제: %s" % [e._hidden()])
	_drag(e, e._keys.fire.at, e._keys.fire.at)
	check(e._delete_b.disabled, "편집기: 필수 키는 지울 수 없음")
	for name in ["사격 2", "무기 교체", "가방"]:
		e._add_b.pressed.emit()
		_find_button(e, name).pressed.emit()
	check(e.selected == "bag" and e._keys.size() == 15 and e._overlaps().is_empty(), "편집기: 추가한 키가 골라지고 겹치지 않음: %s" % [e._overlaps()])
	_drag(e, e._keys.bag.at, e._keys.fire2.at)
	check(e._overlaps() == ["사격 2", "가방"] and e._hint.text.begins_with("⚠"), "편집기: 겹침 경고: %s" % [e._overlaps()])
	_drag(e, e._keys.bag.at, Vector2(300, 260))
	check(e._overlaps().is_empty(), "편집기: 겹친 키는 고른 것부터 끌린다: %s" % [e._overlaps()])

	# 키를 모두 추가해도 빈자리를 찾아 놓인다: 옮겨 둔 키가 있어도, 왼손 모드여도, 가장 크게 해도
	_test_add_all_keys_050(g)

	# 저장한 배치가 레이드 HUD에 그대로 나온다
	var g2 := GameState.new()
	g2.load_settings(db, path)
	check(g2.settings.controls.size() == g.settings.controls.size() and g2.settings.controls.has_all(g.settings.controls.keys()), "조작키 저장 왕복")
	var keys: Dictionary = e._keys
	var hud := RaidHud.new()
	hud.db = db
	hud.settings = g2.settings
	root.add_child(hud)
	await process_frame
	var same := keys.keys().all(func(id):
		if id in ["move", "aim"]:
			return (hud.controls.stick if id == "move" else hud.controls.aim_stick).home.is_equal_approx(keys[id].at)
		return hud.controls.pads[id].get_global_rect().get_center().is_equal_approx(keys[id].at) and is_equal_approx(hud.controls.pads[id].radius, keys[id].r))
	check(same, "편집기와 레이드의 배치가 같음")
	var mark: Rect2 = hud.fx.exit_area.grow(10)
	check(mark.has_point(Vector2(640, 360)) and mark.size.x > 300 and mark.size.y > 150, "탈출 표시 영역이 남음: %s" % mark)
	check(hud.controls.target_at(roll) == "aim" and hud.controls.target_at(Vector2(500, 300)) == "roll" and hud.controls.target_at(keys.move.at) == "stick", "옮긴 자리가 눌린다")
	_touch(hud, 0, keys.fire2.at, true)
	_touch(hud, 1, keys.swap.at, true)
	var input: Dictionary = hud.controls.read()
	check(input.fire and input.swap and not hud.controls.read().swap, "추가한 키: 사격 2는 누르는 동안, 무기 교체는 한 번")
	_touch(hud, 0, keys.fire2.at, false)
	check(not hud.controls.read().fire, "사격 2: 떼면 멈춤")
	var opened := [0]
	hud.bag_requested.connect(func(): opened[0] += 1)
	_touch(hud, 2, keys.bag.at, true)
	_touch(hud, 2, keys.bag.at, false)
	check(opened[0] == 1, "추가한 키: 가방")
	hud.free()

	# 왼손 모드는 옮긴 자리도 좌우로 뒤집고, 그 상태에서 옮겨도 손가락 밑에 놓인다
	_find_button(e, "왼손 모드").toggled.emit(true)
	check(e._keys.roll.at.is_equal_approx(Vector2(780, 300)), "왼손 모드: 옮긴 키도 뒤집힘")
	_drag(e, e._keys.roll.at, Vector2(700, 480))
	check(e._keys.roll.at.is_equal_approx(Vector2(700, 480)), "왼손 모드에서 옮기기")

	_find_button(e, "전체 크기 : 100%").pressed.emit()
	check(is_equal_approx(g.settings.button_scale, 1.2) and is_equal_approx(e._keys.fire.r, 52 * 1.3 * 1.2) and _find_button(e, "전체 크기 : 120%") != null, "전체 크기 바꾸기")

	_find_button(e, "처음 배치로").pressed.emit()
	_find_button(e, "닫기").pressed.emit()
	check(not g.settings.controls.is_empty(), "되돌리기: 닫으면 그대로")
	_find_button(e, "처음 배치로").pressed.emit()
	_find_button(e, "되돌리기").pressed.emit()
	check(g.settings.controls.is_empty() and e._keys.size() == 13, "되돌리기: 기본 키 13개로")

	# Android 뒤로 가기: 편집기 → 큰 분류 → 닫힘
	for left in [true, false]:
		root.propagate_notification(Node.NOTIFICATION_WM_GO_BACK_REQUEST)
		await process_frame
		check((_find_button(t, "난이도") != null) == left and (t._overlay != null) == left, "뒤로 가기로 한 단계씩")
	t.free()

	# 손으로 고친 설정 파일: 형식이 다른 항목은 버리고, 필수 키는 지워도 나오고, 모르는 이름과 화면 밖 자리를 견딘다
	SaveStore.write_atomic(path, JSON.stringify({"controls": {"fire": [], "roll": "x", "quick1": [1, 2], "quick2": [9, -9, 99], "zzz": [0.5, 0.5, 1]}}))
	var g3 := GameState.new()
	g3.load_settings(db, path)
	var m := {"left": 16, "top": 12, "right": 16, "bottom": 12}
	var fixed := TouchControls.layout(Vector2(1280, 720), m, g3.settings)
	var base := TouchControls.layout(Vector2(1280, 720), m, {})
	check(fixed.fire == base.fire and fixed.roll == base.roll and fixed.quick1 == base.quick1 and not fixed.has("zzz") \
			and fixed.quick2.r == 60.0 and fixed.quick2.at == Vector2(1280 - 16 - 60, 12 + TouchControls.TOP + 60), "망가진 조작키 설정 정리")
	for n in [g, g2, g3]:
		n.free()
	GameState.delete_slot(path)


func _test_add_all_keys_050(g: Node) -> void:
	var before: Dictionary = g.settings.duplicate(true)
	for left in [false, true]:
		for scale in GameState.BUTTON_SCALES:
			for controls in [{}, {"heal": [0.1, 0.5, 1.5], "roll": [0.2, 0.4, 1.0]}]:
				g.set_option("left_hand", left)
				g.set_option("button_scale", scale)
				g.set_option("controls", controls)
				var e := ControlsEditor.new()
				root.add_child(e)
				e.bind(g)
				var clash: Array = e._overlaps()
				var added: Array = e._hidden()
				for id in added:
					e._add(id)
				var middle := added.filter(func(id): return absf(e._keys[id].at.x - 640.0) < 220.0 + e._keys[id].r - 1.0)
				var side: bool = (e._keys.run.at.x > 640.0) == left and (e._keys.primary.at.x > 640.0) == left  # 이동 스틱 쪽
				check(added.size() == 12 and e._hidden().is_empty() and e._overlaps() == clash and middle.is_empty() and side,
						"모두 추가 (왼손 %s, %d%%, 옮긴 키 %d): 겹침 %s, 가운데 %s" % [left, scale * 100, controls.size(), e._overlaps(), middle])
				e.free()
	for k in ["left_hand", "button_scale", "controls"]:
		g.set_option(k, before[k])


## 추가한 키의 일: 무기 바로 들기, 전력질주·걷기 켜고 끄기, 층 올리고 내리기, 일시정지
func _test_extra_keys_050() -> void:
	var controls := {}
	var spot := 0
	for id in TouchControls.KEYS:
		if TouchControls.KEYS[id].has("extra"):
			controls[id] = [0.06 + 0.08 * (spot % 4), 0.3 + 0.12 * (spot / 4), 1.0]
			spot += 1
	var lo := _raid_loadout()
	lo.equipment.melee = Inventory.new_stack(db.items, "melee_pipe", 1)
	var raid := Raid.new()
	root.add_child(raid)
	raid.start(db, "factory", lo, null, 1, {"controls": controls}, _range_field())
	raid.set_process(false)
	raid.set_physics_process(false)
	var sim = raid.sim
	var con = raid.hud.controls
	var at := func(id: String) -> Vector2: return con.pads[id].get_global_rect().get_center()
	var tap := func(id: String) -> void:
		_touch(raid.hud, 5, at.call(id), true)
		_touch(raid.hud, 5, at.call(id), false)
	var step := func(n: int) -> void:
		for i in n:
			sim.tick(1.0 / 60.0, con.read())
			con.show_state(sim.hud(), false)
	step.call(1)

	check(con.pads.primary.lit and con.pads.melee.enabled and not con.pads.melee.lit and not con.pads.secondary.enabled, "무기 키: 든 것은 밝게, 없는 것은 흐리게")
	tap.call("melee")
	step.call(1)
	check(sim.player.slot == "melee" and con.pads.melee.lit and not con.pads.primary.lit, "근접무기를 바로 듦")
	step.call(1)
	tap.call("melee")
	step.call(1)
	check(sim.player.slot == "melee" and not sim.events.any(func(e): return e.type == "swap"), "든 무기를 다시 누르면 그대로")
	sim.tick(1.0 / 60.0, {"weapon": "secondary"})
	check(sim.player.slot == "melee", "없는 무기는 들지 않음")
	tap.call("primary")
	step.call(1)
	check(sim.player.slot == "primary", "주무기를 바로 듦")

	# 스틱을 반쯤만 밀어도 전력질주, 끝까지 밀어도 걷기
	var push := func(k: float) -> void:
		_touch(raid.hud, 0, con.stick.home, true)
		con.stick.drag(con.stick.home + Vector2(0, -TouchControls.STICK_RADIUS * k))
	push.call(0.7)
	step.call(2)
	check(not sim.player.sprinting and not sim.player.walking, "그냥 달리기")
	tap.call("run")
	step.call(2)
	check(sim.player.sprinting and con.pads.run.lit, "전력질주 켜기")
	con.stick.drag(con.stick.home + Vector2(0, -TouchControls.STICK_RADIUS * 0.1))
	step.call(2)
	check(not sim.player.moving, "스틱을 놓다시피 하면 켜져 있어도 섬")
	con.stick.drag(con.stick.home + Vector2(0, -TouchControls.STICK_RADIUS))
	tap.call("walk")
	step.call(2)
	check(sim.player.walking and con.pads.walk.lit and not con.pads.run.lit, "걷기를 켜면 전력질주는 꺼지고 끝까지 밀어도 걸음")
	con.pads.walk.visible = false
	check(con.read().move.length() > 0.99, "드론을 조종하는 동안은 걷기가 드론을 늦추지 않음")
	tap.call("run")
	step.call(1)
	tap.call("run")
	step.call(2)
	check(not con.pads.run.lit and not con.pads.walk.lit and sim.player.sprinting, "다시 누르면 꺼짐: 끝까지 민 스틱은 원래대로 전력질주")
	_touch(raid.hud, 0, con.stick.home, false)

	# 층: 조준하는 동안 누를 때마다 한 층씩, 끝 층에서 흐려진다
	_touch(raid.hud, 1, con.aim_stick.home, true)
	con.aim_stick.drag(con.aim_stick.home + Vector2(0, TouchControls.STICK_RADIUS))
	step.call(2)
	check(con.pads.raise.enabled and not con.pads.lower.enabled, "1층을 겨눌 때는 위층 조준만 켜짐")
	for i in 3:
		tap.call("raise")
		step.call(1)
	check(sim.player.story_pick == 2 and not con.pads.raise.enabled and con.pads.lower.enabled, "위층 조준으로 3층까지")
	tap.call("lower")
	step.call(1)
	check(sim.player.story_pick == 1, "아래층 조준으로 2층")
	_touch(raid.hud, 1, con.aim_stick.home, false)

	tap.call("pause")
	check(raid.hud.menu.is_open, "일시정지")
	raid.free()


func _drag(e: Control, from: Vector2, to: Vector2) -> void:
	for step in [[from, true], [to, null], [to, false]]:
		var ev = InputEventMouseMotion.new() if step[1] == null else InputEventMouseButton.new()
		ev.position = step[0]
		if step[1] != null:
			ev.button_index = MOUSE_BUTTON_LEFT
			ev.pressed = step[1]
		e._gui_input(ev)


func _touch(hud: Node, index: int, at: Vector2, pressed: bool) -> void:
	var ev := InputEventScreenTouch.new()
	ev.index = index
	ev.position = at
	ev.pressed = pressed
	hud._input(ev)


func test_inventory() -> void:
	var r := Inventory.add([], 2, db.items, {"id": "ammo_9mm", "qty": 150})
	check(r.ok and r.stacks.size() == 2 and r.stacks[0].qty == 120, "최대 스택 넘으면 나눠 담기")
	var full := Inventory.add(r.stacks, 2, db.items, {"id": "copper_wire", "qty": 1})
	check(not full.ok and full.stacks == r.stacks, "칸 부족이면 아무것도 안 넣음")
	var merged := Inventory.add(r.stacks, 2, db.items, {"id": "ammo_9mm", "qty": 90})
	check(merged.ok and Inventory.count(merged.stacks, "ammo_9mm") == 240, "기존 스택에 합치기")
	var over := Inventory.add(r.stacks, 2, db.items, {"id": "ammo_9mm", "qty": 91})
	check(not over.ok, "합쳐도 넘치면 실패(전부 아니면 무)")
	var rem := Inventory.remove(merged.stacks, "ammo_9mm", 200)
	check(rem.ok and Inventory.count(rem.stacks, "ammo_9mm") == 40 and rem.stacks.size() == 1, "뒤에서부터 빼기")
	check(not Inventory.remove(rem.stacks, "ammo_9mm", 41).ok, "부족하면 빼기 실패")
	var vest := Inventory.new_stack(db.items, "vest_light", 1)
	var two := Inventory.add(Inventory.add([], 5, db.items, vest).stacks, 5, db.items, vest)
	check(two.stacks.size() == 2, "내구도 아이템은 합치지 않음")
	check(is_equal_approx(Inventory.weight(rem.stacks, db.items), 0.4), "무게 계산")


func _profile_with(stash: Array) -> Dictionary:
	var p := SaveCodec.new_profile(db)
	for s in stash:
		p.stash.append(Inventory.new_stack(db.items, s, 1))
	return p


func test_loadout() -> void:
	var p := _profile_with(["bag_small", "pistol_p12", "copper_wire"])
	check(not Loadout.equip(p, db, "stash", 2, "primary").ok, "카테고리 다른 슬롯 장착 불가")
	check(not Loadout.move(p, db, "stash", 2, "backpack").ok, "가방 없으면 배낭 용량 0")
	var r := Loadout.equip(p, db, "stash", 0, "bag")
	check(r.ok and r.profile.equipment.bag.id == "bag_small", "가방 장착")
	check(p.equipment.bag == null, "원본 프로필은 바뀌지 않음")
	r = Loadout.move(r.profile, db, "stash", 1, "backpack")
	check(r.ok and r.profile.backpack[0].id == "copper_wire", "창고 -> 배낭")
	var blocked := Loadout.unequip(r.profile, db, "bag", "stash")
	check(not blocked.ok and blocked.reason == "배낭을 먼저 비우세요", "내용물 있는 가방 해제 불가")
	r = Loadout.equip(r.profile, db, "stash", 0, "primary")
	var swapped := Loadout.equip(Loadout.unequip(r.profile, db, "primary", "stash").profile, db, "stash", 0, "primary")
	check(swapped.ok and swapped.profile.equipment.primary.id == "pistol_p12", "장착 해제 후 재장착")
	# 데이터 변경으로 이미 넘친 창고: 줄이는 연산은 허용, 늘리는 연산은 거부
	var crowded := _profile_with([])
	for i in int(db.rules.stash_slots) + 3:
		crowded.stash.append(Inventory.new_stack(db.items, "fuel_can", 1))
	check(Shop.sell(crowded, db, 0).ok, "넘친 창고에서도 판매 가능")
	check(not Shop.buy(crowded, db, "quartermaster", "bandage", 1).ok, "넘친 창고에 구매 불가")
	var starter := Loadout.ensure_starter(SaveCodec.new_profile(db).merged({"credits": 0}, true), db)
	check(starter.granted and Inventory.count(starter.profile.stash, "pistol_p12") == 1, "무기·돈 없으면 기본 키트")
	check(not Loadout.ensure_starter(starter.profile, db).granted, "기본 키트는 무기가 있으면 다시 안 줌")


func test_shop() -> void:
	var p := SaveCodec.new_profile(db)
	var r := Shop.buy(p, db, "quartermaster", "bandage", 3)
	check(r.ok and r.profile.credits == int(db.rules.start_credits) - 180, "구매 시 크레딧 차감")
	check(not Shop.buy(p, db, "quartermaster", "rifle_r5", 1).ok, "크레딧 부족 구매 불가")
	check(not Shop.buy(p, db, "quartermaster", "gold_watch", 1).ok, "판매 목록에 없는 물건 구매 불가")
	var s := Shop.sell(r.profile, db, 0)
	check(s.ok and s.profile.credits == r.profile.credits + 90 and s.profile.stash.is_empty(), "판매가 = 가격 x 수량 x 배율")


func test_combat_and_loot() -> void:
	var pistol: Dictionary = db.items.pistol_p12.weapon
	var rifle: Dictionary = db.items.rifle_r5.weapon
	var plate := Inventory.new_stack(db.items, "vest_plate", 1)
	var hit := Combat.hit(pistol, plate, db.items.vest_plate.armor, db.rules)
	check(is_equal_approx(hit.damage, 22 * 2.0 / 5) and hit.armor_dur < plate.dur, "관통이 3 모자라면 2/5 + 내구도 소모")
	var light := Inventory.new_stack(db.items, "vest_light", 1)
	check(is_equal_approx(Combat.hit(rifle, light, db.items.vest_light.armor, db.rules).damage, 34.0), "관통하면 전체 피해")
	light.dur = 0.0
	check(Combat.hit(pistol, light, db.items.vest_light.armor, db.rules).damage == 22.0, "내구도 0 방어구는 무시")
	check(Combat.hit(pistol, null, null, db.rules).armor_dur == -1.0, "방어구 없음")
	var rng := RandomNumberGenerator.new()
	rng.seed = 7
	var a := Loot.roll(db.loot_tables.crate_rare, rng)
	rng.seed = 7
	check(a == Loot.roll(db.loot_tables.crate_rare, rng) and a.size() >= 2 and a.size() <= 3, "같은 시드 같은 드롭, rolls 범위")
	for s in a:
		check(db.items.has(s.id) and s.qty >= 1, "드롭 아이템 유효")


func test_raid_rules() -> void:
	var p := _profile_with(["bag_small", "pistol_p12"])
	p = Loadout.equip(p, db, "stash", 0, "bag").profile
	p = Loadout.equip(p, db, "stash", 0, "primary").profile
	p.pouch = [Inventory.new_stack(db.items, "gold_watch", 1)]
	check(not RaidRules.deploy(p, db, "nowhere").ok, "없는 지역 출격 불가")
	var d := RaidRules.deploy(p, db, "factory")
	check(d.ok and d.profile.raid != null, "출격하면 레이드 중 표시")
	check(not RaidRules.deploy(d.profile, db, "factory").ok, "중복 출격 불가")
	var lo: Dictionary = d.loadout
	lo.backpack.append(Inventory.new_stack(db.items, "circuit_board", 2))
	lo.pouch.append(Inventory.new_stack(db.items, "battery_cell", 1))
	check(d.profile.backpack.is_empty(), "레이드 중 획득은 프로필에 바로 반영되지 않음")

	var ex: Dictionary = RaidRules.settle(d.profile, db, "extracted", lo).profile
	check(ex.raid == null and ex.backpack.size() == 1 and ex.equipment.primary != null and ex.stats.extracted == 1, "탈출: 전부 유지")
	var died: Dictionary = RaidRules.settle(d.profile, db, "died", lo).profile
	check(died.equipment.primary == null and died.backpack.is_empty() and died.pouch.size() == 2 and died.stats.died == 1, "사망: 레이드 중 안전 주머니만 보존")
	var gone: Dictionary = RaidRules.settle(d.profile, db, "abandoned", {}).profile
	check(gone.equipment.bag == null and gone.pouch.size() == 1 and gone.pouch[0].id == "gold_watch", "강제 종료: 출격 전 안전 주머니만 보존")
	check(not RaidRules.settle(ex, db, "extracted", lo).ok, "레이드 없으면 정산 불가")


func test_save_codec() -> void:
	var p := _profile_with(["vest_light", "pistol_p12"])
	p.credits = 777
	var back := SaveCodec.decode(SaveCodec.encode(p), db)
	check(back.ok and back.profile == p, "저장 -> 불러오기 왕복이 같음")
	check(typeof(back.profile.stash[1].qty) == TYPE_INT, "JSON 숫자는 int로 정리")
	var raw := {"version": 1, "credits": 5, "stash": [{"id": "deleted_item", "qty": 1}, {"id": "bandage", "qty": 99}],
		"equipment": {"primary": {"id": "bandage", "qty": 1}, "old_slot": null}}
	var r := SaveCodec.decode(JSON.stringify(raw), db)
	check(r.ok and r.profile.stash.size() == 2 and r.warnings.size() == 2, "없어진 아이템 제거, 잘못 장착된 건 창고로")
	check(r.profile.stash[0].qty == 5, "수량은 max_stack으로 제한")
	check(r.profile.equipment.has("armor") and not r.profile.equipment.has("old_slot"), "슬롯은 현재 규칙 기준")
	check(not SaveCodec.decode("{\"version\": 99}", db).ok, "더 최신 세이브는 거부")
	check(not SaveCodec.decode("not json", db).ok, "깨진 세이브는 거부")


func _errs(bad: Dictionary) -> String:
	return "\n".join(DataValidator.validate(bad, func(_p): return true))


func test_validator_catches_bad_refs() -> void:
	var bad: Dictionary = db.duplicate(true)
	bad.items.smg_v9.weapon.ammo = "missing_ammo"
	bad.traders.quartermaster.stock[0].id = "nope"
	bad.rig.parts[0].uv = [100, 0]
	bad.rig.parts = bad.rig.parts.filter(func(p): return p.id != "leg_l")
	bad.enemies.scrapper.behavior = "rsh"
	bad.rules.player.radius = 0.6
	bad.base.stations[0].area = [40, 40, 1, 1]
	var errs := _errs(bad)
	for want in ["missing_ammo", "nope", "uv가 128x128", "파츠 'leg_l' 없음", "scrapper: behavior는", "player.radius는", "방 밖에 놓은 것"]:
		check(want in errs, "검증기: %s" % want)
	var bent := func(change: Callable) -> String:
		var d: Dictionary = db.duplicate(true)
		change.call(d.base)
		return _errs(d)
	check("page는" in bent.call(func(b): b.stations[0].page = "nowhere"), "거점: 없는 화면")
	check("겹침" in bent.call(func(b): b.rooms[1].areas[0] = [11, 1, 2, 14]), "거점: 겹친 방")
	check("닿지 않는 시설" in bent.call(func(b): b.openings.remove_at(0)) and "출격" in bent.call(func(b): b.openings.remove_at(0)), "거점: 막힌 출격 통로")
	check("behavior가 dummy" in bent.call(func(b): b.range.target = "scrapper") and "range.room 안에" in bent.call(func(b): b.range.targets[0] = [12, 20, 0]), "거점: 사격장 표적")


func test_box_mesh_uv() -> void:
	# 128 레이아웃 머리(16x16x16, uv 0,0): 앞면은 텍셀 (16,16)-(32,32)
	var mesh := PixelBox.build([16, 16, 16], [0, 0], [-8, 0, -8], 0.0, 128.0, 1.0)
	var arrays := mesh.surface_get_arrays(0)
	var verts: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var uvs: PackedVector2Array = arrays[Mesh.ARRAY_TEX_UV]
	var normals: PackedVector3Array = arrays[Mesh.ARRAY_NORMAL]
	check(verts.size() == 36, "박스 = 6면 x 2삼각형")
	var front_uv := []
	for i in verts.size():
		check(uvs[i].x >= 0.0 and uvs[i].x <= 0.5 and uvs[i].y >= 0.0 and uvs[i].y <= 0.25, "머리 UV는 128 텍스처의 (0,0)-(64,32) 안")
		if normals[i].distance_to(Vector3.BACK) < 0.01:  # 법선은 압축 저장되어 근사 비교
			front_uv.append(uvs[i] * 128.0)
	check(front_uv.size() == 6 and Vector2(16, 16) in front_uv and Vector2(32, 32) in front_uv, "앞면(+Z) UV = (16,16)-(32,32)")
	# 앞면 좌상단 정점은 캐릭터 오른쪽(-X) 위
	var i_tl := front_uv.find(Vector2(16, 16))
	var fronts := []
	for i in verts.size():
		if normals[i].distance_to(Vector3.BACK) < 0.01:  # 법선은 압축 저장되어 근사 비교
			fronts.append(verts[i])
	check(fronts[i_tl].is_equal_approx(Vector3(-8, 16, 8)), "앞면 텍스처 왼쪽 위 = 캐릭터 오른쪽 위")
	var inflated := PixelBox.build([16, 16, 16], [0, 0], [-8, 0, -8], 1.0, 128.0, 1.0)
	check(inflated.get_aabb().size.is_equal_approx(Vector3(18, 18, 18)), "바깥 레이어는 텍셀 1씩 팽창")


func test_game_state_persistence() -> void:
	for suffix in ["", ".bak", ".tmp"]:
		DirAccess.remove_absolute(SAVE + suffix)
	var g := GameState.new()
	g.setup(db, SAVE)
	check(FileAccess.file_exists(SAVE), "첫 실행에 세이브 생성")
	check(g.buy("quartermaster", "bag_small", 1).ok and g.equip("stash", g.profile.stash.size() - 1, "bag").ok, "명령 실행")
	var d := g.deploy("factory")
	check(d.ok, "출격")
	# 앱이 레이드 중에 강제 종료됐다고 보고 새 인스턴스로 다시 시작
	var g2 := GameState.new()
	g2.setup(db, SAVE)
	check(g2.profile.raid == null and g2.profile.equipment.bag == null and g2.profile.stats.died == 1, "재실행 시 사망 정산")
	check(g2.notices.size() >= 1, "비정상 종료 안내")
	# 메인 세이브가 깨져도 .bak으로 복구
	var f := FileAccess.open(SAVE, FileAccess.WRITE)
	f.store_string("{broken")
	f.close()
	var g3 := GameState.new()
	g3.setup(db, SAVE)
	check(g3.profile.stats.raids >= 1, "깨진 세이브는 .bak에서 복구")
	for n in [g, g2, g3]:
		n.free()


func _labels(actions: Array) -> String:
	return " | ".join(actions.map(func(a): return a.label))


func test_hideout_logic() -> void:
	var p := _profile_with(["pistol_p12", "bag_small"])
	var gear := _labels(HideoutLogic.actions({"src": "stash", "index": 0}, p, db, "gear", "quartermaster"))
	check("주무기 장착" in gear and "보조무기 장착" in gear and not "판매" in gear, "장비 탭: 무기는 두 슬롯 장착 가능, 판매 없음: " + gear)
	check(not "배낭으로" in gear, "배낭 없으면 배낭 이동 버튼 없음")
	var shop := _labels(HideoutLogic.actions({"src": "stash", "index": 0}, p, db, "trader", "quartermaster"))
	check(shop == "판매  (+175)", "상인 탭: 창고 아이템은 판매만: " + shop)
	var buy := _labels(HideoutLogic.actions({"src": "trader", "id": "ammo_9mm"}, p, db, "trader", "quartermaster"))
	check("구매 ×1" in buy and "구매 ×120" in buy, "묶음 구매 버튼")
	p = Loadout.equip(p, db, "stash", 1, "bag").profile
	check(_labels(HideoutLogic.actions({"src": "slot", "slot": "bag"}, p, db, "gear", "")) == "해제 → 창고", "가방 슬롯은 창고로만 해제")

	var w := "\n".join(HideoutLogic.deploy_warnings(SaveCodec.new_profile(db), db))
	check("무기 없음" in w and "배낭 없음" in w, "빈 장비 경고")
	p = Loadout.equip(p, db, "stash", 0, "primary").profile
	check("탄약 없음 (9mm)" in "".join(HideoutLogic.deploy_warnings(p, db)), "탄약 없음 경고")
	p.backpack = [Inventory.new_stack(db.items, "ammo_9mm", 30)]
	check(HideoutLogic.deploy_warnings(p, db).is_empty(), "준비되면 경고 없음")
	check(HideoutLogic.value_at_risk(p, db) == 350 + 400 + 120, "위험 가치 = 장착 + 배낭")

	var after := p.duplicate(true)
	after.backpack = [Inventory.new_stack(db.items, "gold_watch", 1)]
	var sum := HideoutLogic.raid_summary(p, after, db)
	check(sum.gained == [["gold_watch", 1]] and sum.lost == [["ammo_9mm", 30]] and sum.delta_value == 1500 - 120, "레이드 결과 요약")


func _find_button(node: Node, prefix: String) -> Button:
	if node is Button and node.text.begins_with(prefix):
		return node
	for c in node.get_children():
		var b := _find_button(c, prefix)
		if b:
			return b
	return null


## 실제 화면을 만들고 버튼을 눌러 명령이 프로필까지 가는지 확인한다.
func test_hideout_ui() -> void:
	for suffix in ["", ".bak"]:
		DirAccess.remove_absolute(SAVE + suffix)
	var g := GameState.new()
	g.setup(db, SAVE)
	var h := Hideout.new()
	root.add_child(h)
	h.bind(g, db, null)
	h.page = "trader"
	h.sel = {"src": "trader", "id": "bag_small"}
	h.refresh()
	_find_button(h, "구매 ×1").pressed.emit()
	check(g.profile.stash.size() == 1 and g.profile.stash[0].id == "bag_small", "UI 구매 버튼 -> 창고")
	h.page = "gear"
	h.sel = {"src": "stash", "index": 0}
	h.refresh()
	_find_button(h, "배낭 장착").pressed.emit()
	check(g.profile.equipment.bag != null and h.sel.is_empty(), "UI 장착 버튼 -> 슬롯, 선택 해제")
	h.sel = {"src": "slot", "slot": "bag"}
	h.refresh()
	check(_find_button(h, "해제 → 창고") != null, "슬롯 선택 시 해제 버튼")
	h.page = "deploy"
	h.refresh()
	var requested := []
	h.raid_requested.connect(func(m, lo, before): requested.append([m, lo, before]))
	_find_button(h, "출격 개시").pressed.emit()
	check(g.profile.raid != null and requested.size() == 1 and requested[0][1].equipment.bag != null, "UI 출격 -> 레이드 상태 저장 + 레이드 요청")
	g.finish_raid("died", requested[0][1])
	check(g.profile.raid == null and g.profile.equipment.bag == null, "사망 정산")
	var res := ResultScreen.new()
	root.add_child(res)
	res.setup(db, "died", HideoutLogic.raid_summary(requested[0][2], g.profile, db), {"map": "폐공장 지구", "time_sec": 95.0, "kills": 2})
	var closed := []
	res.closed.connect(func(): closed.append(true))
	_find_button(res, "거점으로").pressed.emit()
	check(closed.size() == 1, "결과 화면: 거점으로")
	h.free()
	g.free()


func _room_layout(w: int, h: int) -> Dictionary:
	var walls := PackedByteArray()
	walls.resize(w * h)
	for x in w:
		walls[x] = 1
		walls[(h - 1) * w + x] = 1
	for y in h:
		walls[y * w] = 1
		walls[y * w + w - 1] = 1
	return {"size": Vector2i(w, h), "walls": walls, "spawn": Vector2i(2, 2), "extracts": [Vector2i(w - 3, h - 3)], "crates": [], "enemies": []}


func test_grid() -> void:
	var L := _room_layout(16, 16)
	check(absf(Grid.ray(L.walls, L.size, Vector2(2.5, 2.5), Vector2.RIGHT, 50.0) - 12.5) < 0.01, "광선은 벽 면까지")
	check(is_equal_approx(Grid.ray(L.walls, L.size, Vector2(2.5, 2.5), Vector2.RIGHT, 5.0), 5.0), "사거리 안에 벽 없으면 사거리")
	var p := Grid.move_box(L.walls, L.size, Vector2(14.5, 5.5), Vector2(0.9, 0.0), 0.3)
	check(is_equal_approx(p.x, 15.0 - 0.3 - 0.001) and is_equal_approx(p.y, 5.5), "벽 앞에서 멈춤")
	check(Grid.move_box(L.walls, L.size, Vector2(5.5, 5.5), Vector2(0.5, 0.5), 0.3).is_equal_approx(Vector2(6, 6)), "빈 곳은 그대로 이동")
	L.walls[2 * 16 + 5] = 1
	check(not Grid.line_of_sight(L.walls, L.size, Vector2(2.5, 2.5), Vector2(8.5, 2.5)), "벽 뒤는 안 보임")
	check(Grid.line_of_sight(L.walls, L.size, Vector2(2.5, 4.5), Vector2(8.5, 4.5)), "막힘 없으면 보임")
	check(is_equal_approx(Grid.ray_circle(Vector2.ZERO, Vector2.RIGHT, Vector2(5, 0), 0.5), 4.5), "광선-원 충돌 거리")
	check(Grid.ray_circle(Vector2.ZERO, Vector2.RIGHT, Vector2(5, 1), 0.5) < 0.0, "빗나감")


func test_map_gen() -> void:
	var map: Dictionary = db.maps.factory
	for seed in [1, 2, 3, 4, 5, 6, 7, 8]:
		var rng := RandomNumberGenerator.new()
		rng.seed = seed
		var m := MapGen.generate(map, rng)
		check(MapGen.all_reachable(m), "시드 %d: 모든 목표에 걸어서 도달" % seed)
		check(not Grid.is_wall(m.walls, m.size, m.spawn) and m.extracts.size() == 2, "시드 %d: 출발점·탈출 지점" % seed)
		var area: float = map.size[0] * map.size[1] / 1000.0
		var deep := func(o): return o.cell.y >= m.size.y - m.rows  # 지하의 것
		var foes: int = m.enemies.size() - m.enemies.filter(deep).size()
		check(foes >= 1 and foes <= roundi(area * float(map.enemy_per_1000_cells[1])) and m.crates.size() > 0, "시드 %d: 적 %d, 상자 %d" % [seed, foes, m.crates.size()])
		var apart := true
		for i in m.enemies.size():
			for j in range(i + 1, m.enemies.size()):
				apart = apart and (m.enemies[i].squad == m.enemies[j].squad or m.enemies[i].cell.distance_to(m.enemies[j].cell) >= float(map.enemy_spacing))
		check(apart, "시드 %d: 무리끼리 떨어져 있음" % seed)
		check(m.enemies.all(func(e): return Vector2i(e.cell.x, e.cell.y % m.rows).distance_to(m.spawn) >= float(map.spawn_safe_radius)), "시드 %d: 적은 출발점에서 멀리" % seed)
	var a := RandomNumberGenerator.new()
	var b := RandomNumberGenerator.new()
	a.seed = 42
	b.seed = 42
	check(MapGen.generate(map, a).walls == MapGen.generate(map, b).walls, "같은 시드 같은 지도")


func _raid_loadout() -> Dictionary:
	var eq: Dictionary = SaveCodec.new_profile(db).equipment
	eq.primary = Inventory.new_stack(db.items, "pistol_p12", 1)
	eq.bag = Inventory.new_stack(db.items, "bag_small", 1)
	return {"equipment": eq, "backpack": [Inventory.new_stack(db.items, "ammo_9mm", 30), Inventory.new_stack(db.items, "bandage", 2)], "pouch": []}


func _run(sim, seconds: float, input := {}) -> Array:
	var seen := []
	var t := 0.0
	while t < seconds and sim.outcome == "":
		sim.tick(1.0 / 30.0, input)
		seen.append_array(sim.events.map(func(e): return e.type))
		t += 1.0 / 30.0
	return seen


func test_raid_sim() -> void:
	var sim = RaidSim.new(db, "factory", _raid_loadout(), 1, _room_layout(16, 16))
	check(sim.player.mag.primary == 12 and Inventory.count(sim.loadout.backpack, "ammo_9mm") == 18, "출격 시 탄창 장전")

	# 재장전: 예비탄에서 채운다
	sim.player.mag.primary = 0
	_run(sim, 1.7, {"reload": true})
	check(sim.player.mag.primary == 12 and Inventory.count(sim.loadout.backpack, "ammo_9mm") == 6, "재장전")

	# 치료: 붕대 하나 소모
	sim.player.hp = 50.0
	sim.loadout.quick = ["bandage", "", ""]
	sim.tick(1.0 / 30.0, {"quick": 0})
	_run(sim, 2.1)
	check(sim.player.hp == 65.0 and Inventory.count(sim.loadout.backpack, "bandage") == 1, "붕대 치료")

	# 탈출: 구역에서 버티면 탈출, 탄창의 탄은 배낭으로
	sim.player.pos = Vector2(13.5, 13.5)
	_run(sim, 5.2)
	check(sim.outcome == "extracted" and Inventory.count(sim.loadout.backpack, "ammo_9mm") == 18, "탈출 + 탄창 반환")

	# 시간 초과 = 사망
	var late = RaidSim.new(db, "factory", _raid_loadout(), 1, _room_layout(16, 16))
	late.time_left = 0.05
	_run(late, 0.2)
	check(late.outcome == "died", "시간 초과는 사망")

	# 전투: 정면의 적을 쏘아 쓰러뜨리고 시체를 수색
	var L := _room_layout(16, 16)
	L.enemies = [{"cell": Vector2i(8, 2), "id": "scrapper"}]
	var fight = RaidSim.new(db, "factory", _raid_loadout(), 3, L)
	fight.player.facing = Vector2.RIGHT
	var seen := []
	for k in 45:  # 단발 권총: 눌렀다 뗐다
		seen.append_array(_run(fight, 1.0 / 30.0, {"fire": k % 2 == 0}))
	check("enemy_died" in seen and fight.enemies[0].hp <= 0.0, "사격으로 적 처치")
	check(fight.crates.size() == 1 and fight.crates[0].body, "쓰러진 적은 수색 가능한 시체")
	check(fight.player.mag.primary < 12, "사격하면 탄 소모")
	var before: int = fight.loadout.backpack.size()
	fight.player.pos = fight.crates[0].pos + Vector2(-0.8, 0)
	_run(fight, 0.5, {"interact": true, "move": Vector2.UP})
	check(fight.crates[0].items == null, "움직이면 수색 안 됨")
	fight.player.pos = fight.crates[0].pos + Vector2(-0.8, 0)
	var opened_seen := _run(fight, 1.2, {"interact": true})
	check("opened" in opened_seen and fight.opened == 0 and fight.loadout.backpack.size() == before, "수색이 끝나면 전리품 창이 열리고 자동으로 담지 않음")
	_run(fight, 0.2, {"move": Vector2.UP})
	check(fight.opened == -1, "움직이면 창이 닫힘")
	fight.player.pos = fight.crates[0].pos + Vector2(-0.8, 0)
	fight.tick(1.0 / 30.0, {})
	fight.tick(1.0 / 30.0, {"interact": true})
	check(fight.opened == 0, "이미 수색한 시체는 바로 열림")
	fight.crates[0].items.append(Inventory.new_stack(db.items, "bandage", 1))
	var loot_n: int = fight.crates[0].items.size()
	check(Bag.transfer(fight, "loot", loot_n - 1).ok and Inventory.count(fight.loadout.backpack, "bandage") == 3, "전리품 -> 배낭")
	check(fight.crates[0].items.size() == loot_n - 1 and "loot" in fight.events.map(func(e): return e.type), "옮기면 상자에서 빠지고 획득 알림")
	var bp: int = fight.loadout.backpack.size()
	check(Bag.transfer(fight, "backpack", 0).ok and fight.loadout.backpack.size() == bp - 1 and fight.crates[0].items.size() == loot_n, "배낭 -> 열린 상자")
	check(not Bag.transfer(fight, "loot", 99).ok, "없는 칸은 거부")
	while not fight.crates[0].items.is_empty() and Bag.transfer(fight, "loot", 0).ok:
		pass
	check(fight.crates[0].items.is_empty() or "bag_full" in fight.events.map(func(e): return e.type), "모두 가져가기")
	fight.close()
	check(not Bag.transfer(fight, "loot", 0).ok, "상자를 닫으면 전리품 이동 불가")
	check(Bag.transfer(fight, "backpack", 0).ok and fight.loadout.pouch.size() == 1, "상자 없이 배낭 -> 주머니")
	check(Bag.transfer(fight, "pouch", 0).ok and fight.loadout.pouch.is_empty(), "주머니 -> 배낭")
	if fight.crates[0].items.is_empty():
		check(fight.hud().can_interact == false, "다 가져간 시체는 상호작용 없음")

	# 조준점: 적이 보이면 적 위, 아니면 벽에 닿는 곳
	var L4 := _room_layout(16, 16)
	L4.enemies = [{"cell": Vector2i(8, 2), "id": "scrapper"}]
	var aimer = RaidSim.new(db, "factory", _raid_loadout(), 3, L4)
	aimer.player.facing = Vector2.RIGHT
	var a1: Dictionary = Gunplay.aim(aimer)
	check(a1.enemy == 0 and a1.pos.distance_to(aimer.enemies[0].pos) < 0.5, "조준점이 적 위")
	check(a1.fan[0].distance_to(aimer.player.pos) <= a1.pos.distance_to(aimer.player.pos) + 0.01, "사격각은 맞는 적에서 끝남")
	aimer.player.facing = Vector2.DOWN
	var a2: Dictionary = Gunplay.aim(aimer)
	check(a2.enemy == -1 and absf(a2.pos.y - 15.0) < 0.05, "조준점이 벽에 닿는 곳")
	aimer.abandon()
	check(aimer.outcome == "died", "레이드 포기는 사망")

	check(load("res://scenes/raid/raid.gd").can_instantiate(), "레이드 화면 스크립트 컴파일")

	_test_controls()
	_test_vision()
	_test_drag()
	_test_difficulty()
	_test_fx()
	_test_inventory_012()
	_test_base_ui_013()
	_test_ammo_014()
	_test_combat_014b()
	_test_base_015()
	_test_items_016()
	_test_tiles_017()
	_test_raid_017()
	_test_growth_018()
	_test_crafting_018()
	_test_thin_walls_021()
	_test_buildings()
	_test_noise_022()
	_test_doors_023()
	_test_windows_023()
	_test_under_024()
	_test_lift_026()
	_test_modding_027()
	_test_raid_gear_027()
	_test_quick_027()

	# 적에게 당하면 사망
	var L2 := _room_layout(16, 16)
	L2.enemies = [{"cell": Vector2i(7, 2), "id": "rifleman"}]
	var doomed = RaidSim.new(db, "factory", {"equipment": SaveCodec.new_profile(db).equipment, "backpack": [], "pouch": []}, 5, L2)
	doomed.enemies[0].facing = Vector2.LEFT
	doomed.player.hp = 30.0
	var s2 := _run(doomed, 5.0)
	check("player_hit" in s2 and doomed.outcome == "died", "적의 공격으로 사망")
	check(doomed.hud().weapon == "무기 없음" and doomed.hud().mag == 0, "무기 없이 출격 가능")

	# 총소리를 들은 적은 소리 난 곳으로 온다
	var L3 := _room_layout(24, 24)
	L3.enemies = [{"cell": Vector2i(14, 14), "id": "scrapper"}]
	var loud = RaidSim.new(db, "factory", _raid_loadout(), 9, L3)
	loud.enemies[0].facing = Vector2.DOWN
	loud.player.facing = Vector2.UP
	loud.player.pos = Vector2(14.5, 4.5)  # 듣는 거리 안, 시야 밖(등 뒤)
	loud.tick(1.0 / 30.0, {"fire": true})
	check(loud.enemies[0].state == "attack" and loud.enemies[0].act == "alarm" and loud.enemies[0].last_known == loud.player.pos, "총소리를 들으면 바로 교전")


func _shots(seen: Array) -> int:
	return seen.count("shot")


func _test_controls() -> void:
	var ctl: Dictionary = db.rules.controls
	var L := _room_layout(24, 24)
	# 조준 스틱은 아무리 밀어도 쏘지 않는다. 쏘는 것은 사격 버튼뿐
	var sim = RaidSim.new(db, "factory", _raid_loadout(), 1, L)
	var aim_only := Vector2.RIGHT * 0.5
	check(_shots(_run(sim, 0.5, {"aim": Vector2.RIGHT})) == 0 and sim.player.aiming, "조준 스틱 끝까지 밀어도 쏘지 않음")
	check(sim.player.facing == Vector2.RIGHT, "조준 스틱은 방향만 돌림")
	# 권총도 꾹 누르면 연사
	check(_shots(_run(sim, 0.5, {"fire": true})) > 1, "권총: 꾹 누르면 연사")
	# 단발 무기(trigger semi)를 데이터로 만들면: 누르고 있어도 한 발, 다시 누르면 또 한 발
	var db_semi: Dictionary = db.duplicate(true)
	db_semi.items.pistol_p12.weapon.trigger = "semi"
	var one = RaidSim.new(db_semi, "factory", _raid_loadout(), 1, L)
	check(_shots(_run(one, 0.5, {"fire": true})) == 1, "단발형: 누르고 있어도 한 발")
	one.tick(1.0 / 30.0, {})
	check(_shots(_run(one, 0.1, {"fire": true})) == 1, "단발형: 다시 누르면 또 한 발")
	# 연사(기관단총): 누르는 동안 계속
	var auto_lo := _raid_loadout()
	auto_lo.equipment.primary = Inventory.new_stack(db.items, "smg_v9", 1)
	var smg = RaidSim.new(db, "factory", auto_lo, 1, L)
	check(_shots(_run(smg, 0.5, {"fire": true})) > 3, "연사형: 누르는 동안 계속")

	# 총알은 날아간다: 쏜 순간에는 맞지 않고 거리/탄속만큼 뒤에 맞는다. 옆으로 비키면 피한다
	var LT := _room_layout(30, 10)
	LT.enemies = [{"cell": Vector2i(20, 5), "id": "rifleman"}]
	var travel = RaidSim.new(db, "factory", _raid_loadout(), 1, LT)
	travel.player.pos = Vector2(6.5, 5.5)
	travel.player.facing = Vector2.RIGHT
	travel.player.focus = 1.0  # 멈춰서 겨눈 상태: 탄퍼짐이 좁아 빗나가지 않게
	var hp0: float = travel.enemies[0].hp
	travel.tick(1.0 / 30.0, {"fire": true})
	check(travel.bullets.size() == 1 and travel.enemies[0].hp == hp0, "쏜 순간에는 아직 날아가는 중")
	_run(travel, 1.0)
	check(travel.bullets.filter(func(b): return b.by == -1).is_empty() and travel.enemies[0].hp < hp0, "날아가서 맞음")
	var dodge = RaidSim.new(db, "factory", _raid_loadout(), 1, LT)
	dodge.player.pos = Vector2(6.5, 5.5)
	Gunplay.shoot(dodge, Vector2(26.5, 5.5), Vector2.LEFT, db.items.rifle_r5.weapon, 0.0, 0)
	_run(dodge, 1.0, {"move": Vector2.UP})
	check(dodge.player.hp == float(db.rules.player.hp), "총알이 오는 사이 옆으로 비키면 피함")

	# 근접 무기: 탄 없이 앞 부채꼴의 적을 때린다
	var LM := _room_layout(12, 12)
	LM.enemies = [{"cell": Vector2i(6, 5), "id": "scrapper"}]
	var melee_lo := _raid_loadout()
	melee_lo.equipment.primary = Inventory.new_stack(db.items, "melee_pipe", 1)
	var mel = RaidSim.new(db, "factory", melee_lo, 1, LM)
	mel.player.pos = Vector2(5.5, 5.5)
	mel.player.facing = Vector2.RIGHT
	mel.enemies[0].facing = Vector2.LEFT
	var ehp: float = mel.enemies[0].hp
	mel.tick(1.0 / 30.0, {"fire": true})
	check(mel.enemies[0].hp < ehp and mel.hud().melee, "근접 무기로 앞의 적 타격")
	mel.player.facing = Vector2.LEFT
	mel.player.fire_cd = 0.0
	var ehp2: float = mel.enemies[0].hp
	mel.tick(1.0 / 30.0, {"fire": true, "aim": Vector2.LEFT})
	check(mel.enemies[0].hp == ehp2, "뒤쪽 적은 맞지 않음")

	# 상호작용: 수색 중에 조준 방향을 돌려도 끊기지 않는다
	var LS := _room_layout(12, 12)
	LS.crates = [{"cell": Vector2i(6, 5), "table": "crate_common"}]
	var srch = RaidSim.new(db, "factory", _raid_loadout(), 1, LS)
	srch.player.pos = Vector2(5.5, 5.5)
	srch.tick(1.0 / 30.0, {"interact": true})
	_run(srch, 1.0, {"aim": Vector2.UP})
	_run(srch, 1.2, {"aim": Vector2.LEFT})
	check(srch.opened == 0, "수색 중 조준 방향 돌려도 계속")

	# 탄퍼짐: 멈춰서 겨누면 좁아지고, 움직이면 넓어진다
	var sp = RaidSim.new(db, "factory", _raid_loadout(), 1, L)
	var wide: float = Gunplay.aim(sp).spread_deg
	_run(sp, 1.0, {"aim": aim_only})
	var narrow: float = Gunplay.aim(sp).spread_deg
	_run(sp, 0.3, {"move": Vector2.DOWN, "aim": aim_only})
	check(narrow < wide and Gunplay.aim(sp).spread_deg > narrow, "멈춰 겨누면 탄퍼짐 감소, 움직이면 증가")
	var a: Dictionary = Gunplay.aim(sp)
	check(a.fan[0].distance_to(a.fan[-1]) > 0.1 and a.aiming, "탄퍼짐 양쪽 경계선")

	# 걷기는 느리고 조용하다, 달리면 발소리를 듣고 온다
	var LE := _room_layout(24, 24)
	LE.enemies = [{"cell": Vector2i(2, 7), "id": "scrapper"}]
	var walk = RaidSim.new(db, "factory", _raid_loadout(), 1, LE)
	walk.enemies[0].facing = Vector2.DOWN
	var start: Vector2 = walk.player.pos
	_run(walk, 0.5, {"move": Vector2.RIGHT * 0.4})
	var walked: float = walk.player.pos.x - start.x
	check(walk.enemies[0].state == "patrol", "걷기는 발소리 없음")
	walk.player.pos = start
	_run(walk, 0.5, {"move": Vector2.RIGHT})
	check(walk.player.pos.x - start.x > walked * 1.5, "달리기가 걷기보다 빠름")
	check(walk.enemies[0].state != "patrol", "달리면 발소리를 듣고 다가옴")

	# 구르기: 빠르게 이동, 스태미나 소모, 재장전 취소, 스태미나가 모자라면 못 구름
	var roll = RaidSim.new(db, "factory", _raid_loadout(), 1, L)
	roll.player.mag.primary = 0
	roll.tick(1.0 / 30.0, {"reload": true})
	var p0: Vector2 = roll.player.pos
	roll.tick(1.0 / 30.0, {"roll": true, "move": Vector2.RIGHT})
	_run(roll, float(db.rules.player.roll_sec))
	check(roll.player.pos.x - p0.x > 2.0 and roll.player.reload_left <= 0.0 and roll.player.mag.primary == 0, "구르기: 이동 + 재장전 취소")
	roll.player.stamina = 0.0
	var p1: Vector2 = roll.player.pos
	roll.tick(1.0 / 30.0, {"roll": true, "move": Vector2.RIGHT})
	check(roll.player.roll_left <= 0.0 and roll.player.pos.x - p1.x < 0.2, "스태미나가 모자라면 구르지 못함")

	# 벽 뒤의 적에게는 조준 보정이 붙지 않고 탄은 벽에서 멈춘다
	var LB := _room_layout(24, 24)
	for y in range(1, 6):
		LB.walls[y * 24 + 5] = 1
	LB.enemies = [{"cell": Vector2i(9, 2), "id": "scrapper"}]
	var blk = RaidSim.new(db, "factory", _with_gun("pistol_p12", "ammo_9mm", {"tactical": "mod_fcs"}), 1, LB)
	blk.player.facing = Vector2.RIGHT
	var ab: Dictionary = Gunplay.aim(blk)
	check(ab.enemy == -1 and ab.pos.x <= 5.01, "벽 뒤의 적: 보정 없음, 탄은 벽에서 멈춤")

	# 상호작용은 한 번 누르면 수색이 이어진다
	var LC := _room_layout(16, 16)
	LC.crates = [{"cell": Vector2i(3, 2), "table": "crate_common"}]
	var tap = RaidSim.new(db, "factory", _raid_loadout(), 1, LC)
	tap.tick(1.0 / 30.0, {"interact": true})
	var r0: float = tap.hud().search_ratio
	var seen := _run(tap, float(db.maps.factory.crate_search_sec) + 0.1)
	check(r0 >= 0.0 and "opened" in seen, "한 번 눌러 수색 시작 → 끝나면 창")


func _test_vision() -> void:
	var vr: Dictionary = db.rules.vision
	var L := _room_layout(40, 70)
	for y in range(35, 45):
		L.walls[y * 40 + 25] = 1  # 플레이어 오른쪽의 벽
	var sim = RaidSim.new(db, "factory", _raid_loadout(), 1, L)
	sim.player.pos = Vector2(20.5, 40.5)
	sim.player.facing = Vector2.UP
	var near := float(vr.near_radius)
	check(Senses.can_see(sim, sim.player.pos + Vector2(0, -float(vr.range) + 0.5)), "시야각 안, 시야 거리 안은 보임")
	check(not Senses.can_see(sim, sim.player.pos + Vector2(0, -float(vr.range) - 0.5)), "시야 거리 밖은 안 보임")
	check(not Senses.can_see(sim, sim.player.pos + Vector2(0, near + 1.0)), "등 뒤(시야각 밖)는 안 보임")
	check(Senses.can_see(sim, sim.player.pos + Vector2(0, near - 0.5)), "등 뒤라도 가까운 원 안은 보임")
	sim.player.facing = Vector2.RIGHT
	check(not Senses.can_see(sim, sim.player.pos + Vector2(8, 0)), "벽 뒤는 안 보임")
	check(Senses.can_see(sim, sim.player.pos + Vector2(3, 0)), "벽 앞은 보임")

	var poly: PackedVector2Array = Senses.vision_polygon(sim, 36)
	var ahead := 0.0
	var behind := 99.0
	for p in poly:
		var to: Vector2 = p - sim.player.pos
		if absf(to.angle_to(Vector2.RIGHT)) < 0.05:
			ahead = maxf(ahead, to.length())
		if absf(to.angle_to(Vector2.LEFT)) < 0.1:
			behind = minf(behind, to.length())
	check(poly.size() >= 40, "시야 경계 = 고정 광선 + 시야각 모서리 4개 + 벽 끝")
	check(absf(ahead - 4.5) < 0.05, "앞쪽 광선은 벽 면에서 멈춤")
	check(absf(behind - near) < 0.05, "뒤쪽 광선은 가까운 원까지")

	# 조금 돌아도 시야각과 상관없는 뒤쪽 경계점은 그대로 (떨림 방지: 고정 각도 광선)
	var before := Senses.vision_polygon(sim, 36)
	sim.player.facing = Vector2.RIGHT.rotated(0.01)
	var after := Senses.vision_polygon(sim, 36)
	var same := 0
	for p in before:
		if (p - sim.player.pos).x < -0.5 and p in after:
			same += 1
	check(same >= 15, "돌아도 뒤쪽 시야 경계점은 움직이지 않음")

	# 시야 밖의 적은 seen = false
	L.enemies = [{"cell": Vector2i(20, 62), "id": "scrapper"}]
	var hidden = RaidSim.new(db, "factory", _raid_loadout(), 1, L)
	hidden.player.pos = Vector2(20.5, 40.5)
	hidden.enemies[0].facing = Vector2.DOWN
	hidden.enemies[0].wait_t = 99.0
	hidden.tick(1.0 / 30.0, {"aim": Vector2.UP * 0.5})
	check(not hidden.enemies[0].seen, "등 뒤 멀리 있는 적은 안 보임")
	hidden.tick(1.0 / 30.0, {"aim": Vector2.DOWN * 0.5})
	check(hidden.enemies[0].seen, "돌아보면 보임")

	# 쏠 때마다 탄퍼짐이 순간적으로 벌어졌다 돌아온다
	var k = RaidSim.new(db, "factory", _raid_loadout(), 1, _room_layout(24, 24))
	var calm: float = Gunplay.aim(k).spread_deg
	k.tick(1.0 / 30.0, {"aim": Vector2.RIGHT, "fire": true})
	var kicked: float = Gunplay.aim(k).spread_deg
	_run(k, 0.5)
	check(kicked > calm * 1.5 and Gunplay.aim(k).spread_deg < kicked, "사격 반동으로 사격각이 커졌다 작아짐")


func _test_drag() -> void:
	var L := _room_layout(16, 16)
	L.crates = [{"cell": Vector2i(3, 2), "table": "crate_common"}]
	var sim = RaidSim.new(db, "factory", _raid_loadout(), 1, L)
	# 배낭: 9mm(0), 붕대(1). 순서 바꾸기
	check(Bag.move(sim, "backpack", 0, "backpack", 1).ok and sim.loadout.backpack[1].id == "ammo_9mm", "같은 칸 안에서 순서 바꾸기")
	check(Bag.move(sim, "backpack", 0, "pouch", 0).ok and sim.loadout.pouch[0].id == "bandage" and sim.loadout.backpack.size() == 1, "배낭 → 주머니로 끌기")
	check(not Bag.move(sim, "pouch", 0, "loot", 0).ok, "열린 상자 없이 전리품으로는 못 끎")
	Interact.open_crate(sim, 0)
	sim.crates[0].items = [Inventory.new_stack(db.items, "bandage", 1)]
	check(Bag.move(sim, "loot", 0, "backpack", 0).ok and sim.loadout.backpack[0].id == "bandage" and sim.crates[0].items.is_empty(), "전리품 → 배낭 놓은 자리로")
	check(Bag.move(sim, "backpack", 0, "loot", 0).ok and sim.crates[0].items.size() == 1, "배낭 → 상자로 끌기")
	# 버리기: 발밑 더미가 생기고 같은 자리에서 또 버리면 같은 더미에 쌓인다
	sim.close()
	var n: int = sim.crates.size()
	check(Bag.drop(sim, "backpack", 0).ok and sim.crates.size() == n + 1 and sim.crates[n].pile, "버리면 발밑에 더미")
	check(Bag.drop(sim, "pouch", 0).ok and sim.crates.size() == n + 1 and sim.crates[n].items.size() == 2, "같은 자리에 또 버리면 같은 더미")
	check(not Bag.drop(sim, "loot", 0).ok, "전리품 칸은 버리기 대상 아님")
	check(Interact.nearest_crate(sim) == n, "버린 더미는 다시 주울 수 있음")
	sim.tick(1.0 / 30.0, {})
	sim.tick(1.0 / 30.0, {"interact": true})
	check(sim.opened == n, "더미는 수색 없이 바로 열림")


func _test_difficulty() -> void:
	var easy = RaidSim.new(db, "factory", _raid_loadout(), 5, {}, db.difficulty.easy)
	var hard = RaidSim.new(db, "factory", _raid_loadout(), 5, {}, db.difficulty.hard)
	check(easy.enemies.size() < hard.enemies.size(), "어려움일수록 적이 많음")
	check(hard.enemies[0].hp > float(db.enemies[hard.enemies[0].id].hp), "어려움: 적 체력 증가")
	# 같은 적의 같은 총알: 쉬움이 덜 아프다
	var dmg := {}
	for d in ["easy", "hard"]:
		var s = RaidSim.new(db, "factory", _raid_loadout(), 1, _room_layout(12, 12), db.difficulty[d])
		Gunplay.hit_player(s, db.items.pistol_p12.weapon, Vector2.RIGHT)
		dmg[d] = float(db.rules.player.hp) - s.player.hp
	check(dmg.easy < dmg.hard, "쉬움: 받는 피해 감소")
	# 난이도는 세이브 슬롯과 상관없는 전역 설정
	var path := "user://test_settings.json"
	GameState.delete_slot(path)
	var g := GameState.new()
	g.load_settings(db, path)
	check(g.settings.difficulty == "normal" and g.set_difficulty("hard") and not g.set_difficulty("nightmare"), "난이도 설정")
	var g2 := GameState.new()
	g2.load_settings(db, path)
	check(g2.settings.difficulty == "hard", "난이도 설정 저장·불러오기")
	g.free()
	# 시작 화면: 빈 슬롯은 새 게임, 세이브가 있으면 계속하기·삭제
	var slot := GameState.slot_path(3)
	GameState.delete_slot(slot)
	var t := Title.new()
	root.add_child(t)
	t.bind(g2, db, 3)
	check(_find_button(t, "▶  새 게임") != null and _find_button(t, "세이브 삭제") == null, "시작 화면: 빈 슬롯")
	var starts := []
	t.start_requested.connect(func(s, fresh): starts.append([s, fresh]))
	_find_button(t, "▶  새 게임").pressed.emit()
	SaveStore.write_atomic(slot, SaveCodec.encode(SaveCodec.new_profile(db)))
	t._build_menu()
	check(starts == [[3, true]] and _find_button(t, "▶  계속하기") != null and _find_button(t, "세이브 삭제") != null, "시작 화면: 세이브 있는 슬롯")
	GameState.delete_slot(slot)
	t.free()
	g2.free()
	var db3: Dictionary = db.duplicate(true)
	db3.items.melee_pipe.weapon.erase("arc_deg")
	db3.items.smg_v9.weapon.erase("bullet_speed")
	var errs := _errs(db3)
	check("melee_pipe: weapon.arc_deg 없음" in errs and "smg_v9: weapon.bullet_speed 없음" in errs, "근접·총기 필수 필드 검사")


## 연출: 시뮬레이션 사건의 연출용 필드, 연출 설정, 화면 위 표시, 3D 연출 풀
func _test_fx() -> void:
	var tick := func(sim, n: int, input := {}) -> Array:
		var evs := []
		for i in n:
			sim.tick(1.0 / 30.0, input if i == 0 else {})
			evs.append_array(sim.events)
		return evs
	var w: Dictionary = db.items.pistol_p12.weapon
	# 몸에 맞으면 impact(body) + enemy_hit{at, damage}
	var LT := _room_layout(30, 10)
	LT.enemies = [{"cell": Vector2i(10, 5), "id": "rifleman"}]
	var sim = RaidSim.new(db, "factory", _raid_loadout(), 1, LT)
	sim.player.pos = Vector2(6.5, 5.5)
	sim.player.facing = Vector2.RIGHT
	sim.player.focus = 1.0
	var evs: Array = tick.call(sim, 6, {"fire": true})
	var shot := evs.filter(func(e): return e.type == "shot" and e.by == -1)
	var hit := evs.filter(func(e): return e.type == "enemy_hit")
	var body := evs.filter(func(e): return e.type == "impact" and e.surface == "body")
	check(shot.size() == 1 and hit.size() == 1 and hit[0].damage > 0.0 and body.size() == 1 \
		and body[0].at.distance_to(hit[0].at) <= EnemyAI.RADIUS + 0.01 and body[0].dir == shot[0].dir, "연출 사건: 몸 명중")
	# 벽에 맞으면 wall, 사거리 끝에서 떨어지면 ground
	var wall = RaidSim.new(db, "factory", _raid_loadout(), 1, _room_layout(30, 10))
	wall.player.pos = Vector2(6.5, 5.5)
	wall.player.facing = Vector2.LEFT
	evs = tick.call(wall, 10, {"fire": true})
	check(evs.any(func(e): return e.type == "impact" and e.surface == "wall" and absf(e.at.x - 1.0) < 0.05), "연출 사건: 벽 명중")
	var far = RaidSim.new(db, "factory", _raid_loadout(), 1, _room_layout(30, 10))
	far.player.pos = Vector2(6.5, 5.5)
	far.player.facing = Vector2.RIGHT
	evs = tick.call(far, 20, {"fire": true})
	var ground := evs.filter(func(e): return e.type == "impact" and e.surface == "ground")
	check(ground.size() == 1 and absf(ground[0].at.x - (6.5 + float(w.range))) < 0.1, "연출 사건: 사거리 끝은 바닥")
	Gunplay.hit_player(far, w, Vector2.LEFT)
	check(far.events.back().type == "player_hit" and far.events.back().dir == Vector2.LEFT, "연출 사건: 맞은 방향")

	# 연출 설정: 빠진 키·형식이 다른 값은 기본값, 켜고 끄기는 정해진 키만
	var path := "user://test_settings_fx.json"
	GameState.delete_slot(path)
	SaveStore.write_atomic(path, JSON.stringify({"difficulty": "hard", "vibration": "yes", "screen_shake": false}))
	var g := GameState.new()
	g.load_settings(db, path)
	check(g.settings.difficulty == "hard" and g.settings.vibration == true and g.settings.screen_shake == false and g.settings.fx_low == false, "설정: 형식이 다른 값·빠진 키는 기본값")
	check(g.set_option("fx_low", true) and not g.set_option("difficulty", true) and not g.set_option("nothing", true), "설정: 켜고 끄기 검사")
	var g2 := GameState.new()
	g2.load_settings(db, path)
	check(g2.settings.fx_low == true and g2.settings.difficulty == "hard", "설정: 저장·불러오기")
	g.free()
	g2.free()
	GameState.delete_slot(path)

	# 화면 위 표시: 가장자리 화살표 위치, 개수 제한, 시간이 지나면 사라짐, 숫자 끄기
	var view := Rect2(0, 0, 1280, 720)
	var c := Vector2(640, 360)
	check(FxOverlay.edge_point(view, c, Vector2(3000, 360), 36).is_equal_approx(Vector2(1244, 360)) \
		and FxOverlay.edge_point(view, c, Vector2(640, -900), 36).is_equal_approx(Vector2(640, 36)), "화면 밖 화살표: 가장자리 점")
	var ov := FxOverlay.new()
	for i in 20:
		ov.hit(Vector2(100, 100), 22.0, i == 19)
	check(ov._nums.size() == FxOverlay.MAX_NUMS and ov._marks.size() == 20, "데미지 숫자 개수 제한")
	ov._process(0.2)
	check(ov._marks.size() == 1 and ov._marks[0].kill and ov._nums.size() == FxOverlay.MAX_NUMS, "히트마커는 짧게, 처치 표시는 조금 더")
	ov._process(0.5)
	check(ov._nums.is_empty() and ov._marks.is_empty(), "연출은 시간이 지나면 사라짐")
	ov.numbers = false
	ov.hit(Vector2.ZERO, 5.0, false)
	check(ov._nums.is_empty(), "설정: 데미지 숫자 끄기")
	ov.free()

	# 3D 연출: 효과 낮게, 자국 링버퍼, 시야 밖 적 총알 숨김, sim 난수를 건드리지 않음
	var fx := RaidFx.new()
	fx.setup(true)
	check(fx._splats.size() == RaidFx.SPLATS_LOW and fx._light == null and fx._bursts[0].amount == 4, "효과 낮게: 자국 16개, 라이트 없음, 입자 절반")
	var fsim = RaidSim.new(db, "factory", _raid_loadout(), 1, _room_layout(12, 12))
	var rng_state: int = fsim.rng.state
	for i in RaidFx.SPLATS_LOW + 5:
		fx.consume([{"type": "player_hit", "damage": 1.0, "dir": Vector2.RIGHT}, {"type": "shot", "from": Vector2(3, 3), "dir": Vector2.RIGHT, "by": -1}], fsim)
	check(fx._splats.filter(func(s): return s.visible).size() == RaidFx.SPLATS_LOW, "바닥 자국은 링버퍼: 개수가 늘지 않음")
	check(fsim.rng.state == rng_state, "연출은 시뮬레이션 난수를 쓰지 않음")
	var bl := [{"pos": Vector2(3, 3), "dir": Vector2.RIGHT, "speed": 40.0, "left": 10.0, "w": w, "by": -1, "alt": 1.2, "slope": 0.0, "lofty": false},
		{"pos": Vector2(5, 5), "dir": Vector2.LEFT, "speed": 40.0, "left": 10.0, "w": w, "by": 0, "alt": 1.2, "slope": 0.0, "lofty": false}]
	fx.draw_bullets(bl, func(_p): return false)
	check(fx._tracers.multimesh.visible_instance_count == 1, "시야 밖 적 총알은 그리지 않음")
	fx.draw_bullets(bl, func(_p): return true)
	check(fx._tracers.multimesh.visible_instance_count == 2, "보이는 적 총알은 그림")
	fx._flash(Vector2(3, 3), Vector2.RIGHT, true)
	fx._process(0.2)  # 느린 프레임: 시간이 지나도 이번 프레임은 그린다
	var shown: bool = fx._flashes.any(func(f): return f.visible)
	fx._process(0.016)
	check(shown and not fx._flashes.any(func(f): return f.visible), "총구 화염은 느린 프레임에도 한 번은 보이고 다음 프레임에 꺼짐")
	fx.free()


## 아키텍처 규칙(기획서 5.2)을 소스에서 직접 확인: 의존 방향, 순수 core, 데이터에 경로 없음, 오토로드는 조립 지점만
## 0.12: 근접 전용 칸, 세이브 자동 이동, 3칸 교체 순서, 알아서 고르는 치료 버튼
func _test_inventory_012() -> void:
	check(Loadout.fits(db, "melee", "melee_pipe") and not Loadout.fits(db, "primary", "melee_pipe"), "근접 무기는 근접 칸에만")
	check(not Loadout.fits(db, "melee", "pistol_p12") and Loadout.fits(db, "secondary", "pistol_p12"), "총은 근접 칸에 못 넣음")
	var p := _profile_with(["melee_pipe"])
	check(not Loadout.equip(p, db, "stash", 0, "primary").ok and Loadout.equip(p, db, "stash", 0, "melee").ok, "장착도 같은 규칙")
	var acts: Array = HideoutLogic.actions({"src": "stash", "index": 0}, p, db, "gear", "")
	check(acts.filter(func(a): return a.method == "equip").map(func(a): return a.args[2]) == ["melee"], "근접 무기는 '근접 장착'만 제안")
	# 근접 칸이 생기기 전 세이브: 주무기 칸의 쇠파이프 -> 근접 칸, 근접 칸이 이미 차 있으면 창고로
	var old := {"version": 1, "equipment": {"primary": {"id": "melee_pipe", "qty": 1}, "secondary": {"id": "pistol_p12", "qty": 1}}}
	var r := SaveCodec.decode(JSON.stringify(old), db)
	check(r.ok and r.profile.equipment.melee.id == "melee_pipe" and r.profile.equipment.primary == null \
			and r.profile.equipment.secondary.id == "pistol_p12" and r.warnings.is_empty(), "옛 세이브: 근접 무기를 근접 칸으로")
	old.equipment.melee = {"id": "melee_pipe", "qty": 1}
	r = SaveCodec.decode(JSON.stringify(old), db)
	check(r.ok and r.profile.stash.size() == 1 and r.profile.stash[0].id == "melee_pipe", "맞는 빈 칸이 없으면 버리지 않고 창고로")
	# 레이드 교체: 주무기 -> 보조 -> 근접 -> 주무기, 빈 칸은 건너뜀
	var lo := _raid_loadout()
	lo.equipment.melee = Inventory.new_stack(db.items, "melee_pipe", 1)
	var sim = RaidSim.new(db, "factory", lo, 1, _room_layout(16, 16))
	var order := [sim.player.slot]
	for i in 2:
		sim.tick(1.0 / 30.0, {"swap": true})
		order.append(sim.player.slot)
	check(order == ["primary", "melee", "primary"], "교체는 장착한 칸만 순서대로")
	lo.equipment.secondary = Inventory.new_stack(db.items, "smg_v9", 1)
	sim = RaidSim.new(db, "factory", lo, 1, _room_layout(16, 16))
	order = [sim.player.slot]
	for i in 3:
		sim.tick(1.0 / 30.0, {"swap": true})
		order.append(sim.player.slot)
	check(order == ["primary", "secondary", "melee", "primary"], "세 칸 교체 순서")
	# 치료 버튼: 모자란 체력을 채우는 가장 작은 것, 모두 모자라면 가장 큰 것
	lo.backpack.append(Inventory.new_stack(db.items, "medkit", 1))
	sim = RaidSim.new(db, "factory", lo, 1, _room_layout(16, 16))
	check(Supplies.pick_heal(sim) == "" and sim.hud().heal.is_empty(), "체력이 가득하면 치료 버튼 꺼짐")
	sim.player.hp = 190.0
	check(Supplies.pick_heal(sim) == "bandage" and sim.hud().heal.label == "붕대 2", "조금 다치면 붕대, 버튼에 이름·개수")
	sim.player.hp = 155.0
	check(Supplies.pick_heal(sim) == "medkit", "붕대로 모자라면 구급 키트")
	sim.player.hp = 10.0
	check(Supplies.pick_heal(sim) == "medkit", "모두 모자라면 가장 큰 것")


## 0.13: 정리·전체 보관, 상인 재고(레이드 횟수로 갱신), 빠른 이동, 2단 화면의 누르기·두 번·길게
func _test_base_ui_013() -> void:
	var order: Array = HideoutLogic.CATEGORY_NAMES.keys()
	var messy := [Inventory.new_stack(db.items, "copper_wire", 2), Inventory.new_stack(db.items, "vest_light", 1),
		Inventory.new_stack(db.items, "ammo_9mm", 50), Inventory.new_stack(db.items, "copper_wire", 2), Inventory.new_stack(db.items, "ammo_9mm", 100),
		Inventory.new_stack(db.items, "vest_light", 1)]
	var tidy := Inventory.sorted(messy, db.items, order)
	check(tidy.map(func(s): return [s.id, s.qty]) == [["ammo_9mm", 120], ["ammo_9mm", 30], ["vest_light", 1], ["vest_light", 1], ["copper_wire", 4]],
			"정리: 합치기 + 카테고리 순, 내구도 아이템은 합치지 않음")
	var p := _profile_with(["bag_small", "copper_wire", "copper_wire"])
	p = Loadout.equip(p, db, "stash", 0, "bag").profile
	check(Loadout.sort(p, db, "stash", order).profile.stash == [Inventory.new_stack(db.items, "copper_wire", 2)], "창고 정리")
	p.backpack = [Inventory.new_stack(db.items, "gold_watch", 1), Inventory.new_stack(db.items, "copper_wire", 3)]
	var r := Loadout.store_all(p, db)
	check(r.ok and r.profile.backpack.is_empty() and Inventory.count(r.profile.stash, "copper_wire") == 5, "전체 보관: 배낭 -> 창고 (같은 물건은 합침)")
	check(not Loadout.store_all(r.profile, db).ok, "빈 배낭은 전체 보관 불가")
	var full := p.duplicate(true)
	full.stash = []
	for i in int(db.rules.stash_slots) - 1:
		full.stash.append(Inventory.new_stack(db.items, "fuel_can", 1))
	r = Loadout.store_all(full, db)
	check(r.ok and r.profile.backpack.size() == 1 and r.profile.stash.size() == int(db.rules.stash_slots), "창고가 차면 들어가는 것만 옮김")

	# 상인 재고: 출격 restock_raids회마다 다시 찬다
	var t := "quartermaster"
	var shop := SaveCodec.new_profile(db)
	shop.credits = 100000
	check(Shop.stock_left(shop, db, t, "smg_v9") == 1 and Shop.restock_in(shop, db, t) == 2, "처음 재고, 갱신까지 2회")
	shop = Shop.buy(shop, db, t, "smg_v9", 1).profile
	check(Shop.stock_left(shop, db, t, "smg_v9") == 0 and Shop.buy(shop, db, t, "smg_v9", 1).reason == "재고 부족", "품절이면 구매 불가")
	var sold_out := _labels(HideoutLogic.actions({"src": "trader", "id": "smg_v9"}, shop, db, "trader", t))
	check(sold_out == "", "품절이면 구매 버튼 없음")
	shop = Shop.buy(shop, db, t, "ammo_9mm", 300).profile
	check(_labels(HideoutLogic.actions({"src": "trader", "id": "ammo_9mm"}, shop, db, "trader", t)) == "구매 ×1  (-4) | 구매 ×60  (-240)", "묶음은 남은 재고까지만")
	var back := SaveCodec.decode(SaveCodec.encode(shop), db)
	check(back.ok and back.profile == shop, "상인 재고 상태도 저장 왕복")
	shop.stats.raids = 1
	check(Shop.stock_left(shop, db, t, "smg_v9") == 0 and Shop.restock_in(shop, db, t) == 1, "1회 출격: 아직 품절, 갱신까지 1회")
	shop.stats.raids = 2
	check(Shop.stock_left(shop, db, t, "smg_v9") == 1 and Shop.stock_left(shop, db, t, "ammo_9mm") == 360, "2회 출격: 재고 갱신")
	var raw := {"traders": {"ghost": {"period": 0, "bought": {}}, t: {"period": 0, "bought": {"smg_v9": 1, "deleted_item": 3}}}}
	var clean: Dictionary = SaveCodec.decode(JSON.stringify(raw), db).profile
	check(clean.traders.keys() == [t] and clean.traders[t].bought == {"smg_v9": 1}, "없는 상인·아이템의 재고 기록은 버림")

	# 빠른 이동 (두 번 누르기)
	var q := _profile_with(["bag_small", "bandage"])
	check(HideoutLogic.quick_action({"src": "stash", "index": 1}, q, db).is_empty(), "배낭이 없으면 창고 빠른 이동 없음")
	q = Loadout.equip(q, db, "stash", 0, "bag").profile
	check(HideoutLogic.quick_action({"src": "stash", "index": 0}, q, db).args == ["stash", 0, "backpack"], "창고 -> 배낭")
	check(HideoutLogic.quick_action({"src": "slot", "slot": "bag"}, q, db).method == "unequip", "장착 칸 -> 창고")
	check(HideoutLogic.quick_action({"src": "trader", "id": "bandage"}, q, db).is_empty(), "상인 물건은 두 번 눌러도 사지 않음")

	# 실제 화면
	for suffix in ["", ".bak"]:
		DirAccess.remove_absolute(SAVE + suffix)
	var g := GameState.new()
	g.setup(db, SAVE)
	g.profile.equipment.bag = Inventory.new_stack(db.items, "bag_small", 1)
	g.profile.stash = [Inventory.new_stack(db.items, "bandage", 2)]
	g._commit(g.profile)
	var h := Hideout.new()
	root.add_child(h)
	h.bind(g, db, null)
	h.page = "gear"
	h.refresh()
	var cell := _find_cell(h, "붕대")
	cell.double_tapped.emit()
	check(g.profile.backpack.size() == 1 and g.profile.stash.is_empty(), "UI 두 번 누르기 -> 배낭으로")
	_find_button(h, "전체 보관").pressed.emit()
	check(g.profile.backpack.is_empty() and g.profile.stash.size() == 1, "UI 전체 보관")
	cell = _find_cell(h, "붕대")
	cell.long_done = true
	cell.long_pressed.emit()
	check(h._detail != null and h.sel == {"src": "stash", "index": 0} and _find_button(h._detail, "배낭으로") != null, "UI 길게 누르기 -> 상세 창 + 같은 동작 버튼")
	_find_button(h._detail, "닫기").pressed.emit()
	check(h._detail == null, "상세 창 닫기")
	_find_cell(h, "붕대").long_done = true
	_find_cell(h, "붕대").pressed.emit()
	check(h.sel == {"src": "stash", "index": 0}, "길게 누른 뒤 손 떼기는 선택을 바꾸지 않음")
	# 입력 이벤트로: 같은 자리 두 번 = 두 번 누르기, 0.5초 누르고 있기 = 길게, 움직이면 길게 취소
	var probe := ItemCellScript.new()
	h.add_child(probe)
	probe.setup(Inventory.new_stack(db.items, "bandage", 1), db, false)
	var got := []
	probe.double_tapped.connect(func(): got.append("double"))
	probe.long_pressed.connect(func(): got.append("long"))
	var down := InputEventMouseButton.new()
	down.button_index = MOUSE_BUTTON_LEFT
	down.pressed = true
	down.global_position = Vector2(500, 300)
	var up := down.duplicate()
	up.pressed = false
	for i in 2:
		probe._gui_input(down)
		probe._gui_input(up)
	check(got == ["double"], "같은 자리 빠르게 두 번 = 두 번 누르기 한 번")
	got.clear()
	down.global_position = Vector2(900, 300)
	probe._gui_input(down)
	probe._process(0.3)
	probe._process(0.3)
	check(got == ["long"] and probe.long_done, "0.5초 누르고 있으면 길게 누르기")
	got.clear()
	down.global_position = Vector2(100, 600)
	probe._gui_input(down)
	var move := InputEventMouseMotion.new()
	move.position = down.position + Vector2(30, 0)
	probe._gui_input(move)
	probe._process(0.6)
	check(got.is_empty(), "누른 채 움직이면(스크롤) 길게 누르기 취소")
	check(Hideout._cols(1248 - 620 - 24) >= 6 and Hideout._cols(300) == 3, "창고 열 수는 남은 너비에 맞춤")
	h.free()
	g.free()


## 0.14: 탄 종류(구경), 장전할 탄 자동 선택·바꿀 때 남은 탄 돌려놓기, 산탄총
func _test_ammo_014() -> void:
	var pistol: Dictionary = db.items.pistol_p12.weapon
	check(Combat.ammo_fits(db.items, pistol, "ammo_9mm_ap") and not Combat.ammo_fits(db.items, pistol, "ammo_556")
			and not Combat.ammo_fits(db.items, db.items.melee_pipe.weapon, "ammo_9mm"), "구경이 맞는 탄만")
	var ap := Combat.with_ammo(pistol, db.items.ammo_9mm_ap.ammo)
	check(ap.penetration == 3 and is_equal_approx(ap.damage, 22 * 0.85) and is_equal_approx(ap.bullet_speed, 39.6), "철갑탄: 관통 +2, 피해 ×0.85, 탄속 ×1.1")
	var vest: Dictionary = db.items.vest_light.armor
	var plain_wear: float = float(vest.durability) - Combat.hit(pistol, {"dur": float(vest.durability)}, vest, db.rules).armor_dur
	var ap_wear: float = float(vest.durability) - Combat.hit(ap, {"dur": float(vest.durability)}, vest, db.rules).armor_dur
	check(is_equal_approx(ap_wear, plain_wear * 0.85 * 1.5), "철갑탄은 방어구를 더 깎는다")
	var p := _profile_with([])
	p.equipment.primary = Inventory.new_stack(db.items, "pistol_p12", 1)
	p.equipment.bag = Inventory.new_stack(db.items, "bag_small", 1)
	p.backpack = [Inventory.new_stack(db.items, "ammo_9mm_hp", 20)]
	check(not "탄약" in "".join(HideoutLogic.deploy_warnings(p, db)), "같은 구경 다른 탄이 있으면 탄약 경고 없음")
	check("구경 9mm · 피해 ×1.30 · 관통 -1 · 방어구 마모 ×0.6" in "\n".join(HideoutLogic.describe(p.backpack[0], db)), "탄 상세")

	var lo := _raid_loadout()
	lo.backpack = [Inventory.new_stack(db.items, "ammo_9mm_hp", 20), Inventory.new_stack(db.items, "ammo_9mm_ap", 30)]
	var sim = RaidSim.new(db, "factory", lo, 1, _room_layout(16, 16))
	check(sim.player.ammo.primary == "ammo_9mm_hp" and sim.player.mag.primary == 12 and "9mm HP" in sim.hud().weapon and sim.hud().reserve == 38,
			"기본 탄이 없으면 앞쪽의 같은 구경 탄을 넣음, 예비탄은 같은 구경 전부")
	sim.player.mag.primary = 5
	sim.loadout.backpack = [Inventory.new_stack(db.items, "ammo_9mm_ap", 30)]  # 넣던 HP탄이 떨어짐
	_run(sim, 1.7, {"reload": true})
	check(sim.player.ammo.primary == "ammo_9mm_ap" and sim.player.mag.primary == 12 and Inventory.count(sim.loadout.backpack, "ammo_9mm_ap") == 18
			and Inventory.count(sim.loadout.backpack, "ammo_9mm_hp") == 5, "다른 탄으로 바꿀 때 남은 탄은 배낭으로")
	sim.player.pos = Vector2(13.5, 13.5)
	_run(sim, 5.2)
	check(sim.outcome == "extracted" and Inventory.count(sim.loadout.backpack, "ammo_9mm_ap") == 30, "탈출 시 탄창의 탄은 그 종류로 돌려놓음")

	var sg := _raid_loadout()
	sg.equipment.primary = Inventory.new_stack(db.items, "shotgun_s12", 1)
	sg.backpack = [Inventory.new_stack(db.items, "ammo_12g", 10)]
	sim = RaidSim.new(db, "factory", sg, 1, _room_layout(16, 16))
	sim.tick(1.0 / 30.0, {"fire": true, "aim": Vector2.RIGHT})
	var shots: Array = sim.events.filter(func(e): return e.type == "shot")
	check(sim.bullets.size() == 8 and shots.size() == 1 and sim.player.mag.primary == 4, "산탄총: 한 번에 8알, 사격 사건은 하나, 탄은 1발")


## 0.14 2차: 부착물, 무기 내구도·수리, 출혈
func _test_combat_014b() -> void:
	# 부착물: 장착한 총에만, 맞는 종류만, 같은 칸은 교체
	var p := _profile_with(["mod_silencer", "mod_grip", "mod_extmag"])
	p.credits = 10000
	var main := {"src": "slot", "slot": "primary"}
	check(not Loadout.attach(p, db, "stash", 0, main).ok, "무기 없으면 부착 불가")
	p.equipment.primary = Inventory.new_stack(db.items, "pistol_p12", 1)
	check(not Loadout.attach(p, db, "stash", 1, main).ok, "권총에 앞손잡이는 안 맞음")
	var acts := _labels(HideoutLogic.actions({"src": "stash", "index": 0}, p, db, "gear", ""))
	check("주무기에 부착" in acts, "맞는 부착물은 '주무기에 부착' 버튼: " + acts)
	var r := Loadout.attach(p, db, "stash", 0, main)
	check(r.ok and r.profile.equipment.primary.mods == {"muzzle": "mod_silencer"} and r.profile.stash.size() == 2, "소음기 부착")
	p = Loadout.attach(r.profile, db, "stash", 1, main).profile  # 확장 탄창
	check(p.equipment.primary.mods.size() == 2 and is_equal_approx(Loadout.carry_weight(p, db), 0.9 + 0.3 + 0.25), "부착물 무게도 소지 무게에")
	var w := Combat.apply_mods(db.items.pistol_p12.weapon, p.equipment.primary.mods.values().map(func(m): return db.items[m].mod))
	check(w.mag_size == 18 and is_equal_approx(w.reload_sec, 1.9) and w.noise == 5.0, "확장 탄창 ×1.5·재장전 +0.3, 소음기 소리 5m")
	check(Shop.sell_value(db, p.equipment.primary) == int((350 + 1200 + 800) * 0.5), "판매가에 부착물 포함")
	var back := SaveCodec.decode(SaveCodec.encode(p), db)
	check(back.ok and back.profile == p, "부착물 저장 왕복")
	var odd := {"equipment": {"primary": {"id": "pistol_p12", "qty": 1, "mods": {"muzzle": "mod_silencer", "grip": "mod_grip", "x": "gone"}}}}
	var cleaned: Dictionary = SaveCodec.decode(JSON.stringify(odd), db).profile
	check(cleaned.equipment.primary.mods == {"muzzle": "mod_silencer"} and cleaned.stash.size() == 1 and cleaned.stash[0].id == "mod_grip",
			"맞지 않는 부착물은 떼어 창고로, 없는 것은 제거")
	r = Loadout.detach(p, db, main, "muzzle", "stash")
	check(r.ok and r.profile.equipment.primary.mods == {"mag": "mod_extmag"} and Inventory.count(r.profile.stash, "mod_silencer") == 1, "부착물 떼기")
	var lo := _raid_loadout()
	lo.equipment.primary = p.equipment.primary.duplicate(true)
	var sim = RaidSim.new(db, "factory", lo, 1, _room_layout(16, 16))
	check(sim.player.mag.primary == 18, "레이드에서 확장 탄창 반영")
	sim.enemies = [_idle_enemy(Vector2(10.5, 2.5), Vector2.RIGHT)]  # 8m 뒤: 듣는 거리(12m) 안, 소음기 5m 밖
	sim.tick(1.0 / 30.0, {"fire": true, "aim": Vector2.LEFT})
	var plain = RaidSim.new(db, "factory", _raid_loadout(), 1, _room_layout(16, 16))
	plain.enemies = [_idle_enemy(Vector2(10.5, 2.5), Vector2.RIGHT)]
	plain.tick(1.0 / 30.0, {"fire": true, "aim": Vector2.LEFT})
	check(sim.enemies[0].state == "patrol" and plain.enemies[0].state == "attack", "소음기: 5m 밖의 적은 총소리를 못 들음 (소음기 없으면 들음)")

	# 내구도: 쏠수록 닳고 퍼짐이 커짐, 수리비
	check(Inventory.new_stack(db.items, "pistol_p12", 1).dur == 120.0, "총은 최대 내구도로 시작")
	var before: float = sim.loadout.equipment.primary.dur
	check(is_equal_approx(before, 120.0 - 0.25), "한 발마다 내구도 감소")
	check(is_equal_approx(Combat.wear_spread(0.0, 120.0, db.rules), 2.0) and Combat.wear_spread(120.0, 120.0, db.rules) == 1.0, "닳으면 퍼짐 최대 2배")
	var worn := _profile_with(["pistol_p12"])
	worn.stash[0].dur = 60.0
	check(Shop.repair_cost(db, worn.stash[0]) == 70 and "수리  (-70)" in _labels(HideoutLogic.actions({"src": "stash", "index": 0}, worn, db, "gear", "")), "수리비 = 닳은 비율 × 가격 × 0.4")
	worn.credits = 69
	check(Shop.repair(worn, db, "stash", 0).reason == "크레딧 부족", "돈 부족하면 수리 불가")
	worn.credits = 100
	r = Shop.repair(worn, db, "stash", 0)
	check(r.ok and r.profile.stash[0].dur == 120.0 and r.profile.credits == 30 and not Shop.repair(r.profile, db, "stash", 0).ok, "수리")
	var old_save := {"stash": [{"id": "pistol_p12", "qty": 1}]}
	check(SaveCodec.decode(JSON.stringify(old_save), db).profile.stash[0].dur == 120.0, "옛 세이브의 총은 새것으로")

	# 출혈: 피해마다 탄의 확률, 초당 피해, 출혈 멈춤 치료템만 고름
	sim = RaidSim.new(db, "factory", _raid_loadout(), 1, _room_layout(16, 16))
	var bleeder := Combat.with_ammo(db.items.pistol_p12.weapon, {"caliber": "9mm", "bleed": 1.0})
	Gunplay.hit_player(sim, bleeder, Vector2.RIGHT)
	check(sim.player.bleeding and "bleed" in sim.events.map(func(e): return e.type) and sim.hud().bleeding, "출혈 시작 + 사건 + HUD")
	var hp: float = sim.player.hp
	_run(sim, 1.0)
	check(absf(sim.player.hp - (hp - 1.5)) < 0.06, "출혈: 초당 1.5")
	sim.player.hp = 100.0
	sim.loadout.quick = ["bandage", "", ""]
	check(sim.hud().quick[0].enabled, "체력이 가득해도 출혈이면 붕대를 쓸 수 있음")
	sim.tick(1.0 / 30.0, {"quick": 0})
	_run(sim, 2.1)
	check(not sim.player.bleeding and Inventory.count(sim.loadout.backpack, "bandage") == 1, "붕대로 출혈 멈춤")
	check(not Gunplay.rolls_bleed(sim, db.items.melee_pipe.weapon), "근접 무기는 출혈 없음(난수도 안 씀)")
	var dying := _idle_enemy(Vector2(12, 12), Vector2.UP)
	dying.hp = 1.0
	dying.bleeding = true
	sim.enemies = [dying]
	var seen := _run(sim, 1.0)
	check(sim.enemies[0].hp <= 0.0 and seen.count("enemy_died") == 1 and sim.crates.any(func(c): return c.get("enemy") == 0), "출혈로 죽은 적도 시체(수색 가능)")


## 가만히 서 있는 약탈자 (facing 쪽만 봄)
func _idle_enemy(pos: Vector2, facing: Vector2) -> Dictionary:
	return {"id": "scrapper", "squad": -1, "turn": false, "turn_t": 0.0, "pos": pos, "hp": 80.0, "hp_max": 80.0, "bleeding": false, "state": "patrol", "last_known": Vector2.ZERO,
		"path": [], "repath_t": 0.0, "wait_t": 99.0, "aim_t": 0.0, "fire_cd": 0.0, "reload_left": 0.0, "mag": 12, "armor_dur": 0.0, "helmet_dur": 0.0,
		"facing": facing, "moving": false, "seen": false, "say": "", "say_t": 0.0, "stride": 0.0, "noise_t": 0.0, "noise_r": 0.0, "door_t": 0.0, "aerial": false, "mate": false,
		"sus": 0.0, "glimpse": false, "act": "", "act_t": 0.0, "spot": [], "drift": Vector2.ZERO, "warned": false, "off": 0.0, "loose": 1.0,
		"vel": Vector2.ZERO, "jam": 0.0, "hold_t": 0.0, "cut_t": 0.0, "gaze": Vector2.ZERO, "gaze_t": 99.0, "been": [], "fled": false, "flare_t": 0.0, "duck_t": 0.0, "shown": true, "frags": 0, "window": false, "perch": 0}


func _find_cell(node: Node, short: String) -> Button:
	if node.get_script() == ItemCellScript and node.get_child_count() > 0 and node.get_child(0) is Label and node.get_child(0).text == short:
		return node
	for c in node.get_children():
		var b := _find_cell(c, short)
		if b:
			return b
	return null


## 0.53 동료 소프카와 함께 있는 레이드. 나는 at에 서 있고 동료는 그 왼쪽
func _with_ally(L: Dictionary, at: Vector2, seed := 1) -> RefCounted:
	var lo := _raid_loadout()
	lo.ally = "scout"
	var sim = RaidSim.new(db, "factory", lo, seed, L)
	sim.player.pos = at
	sim.player.facing = Vector2.RIGHT
	sim.ally.pos = at + Vector2.LEFT * 1.7
	return sim


## 0.53 고르기, 비용, 쉬기, 저장, 레이드에 서 있던 소프카
func _test_ally_rules_053() -> void:
	var def: Dictionary = db.allies.scout
	var p := SaveCodec.new_profile(db)
	check(p.ally == {"id": "", "rest": 0} and RaidRules.ally_lack(p, db, p.ally.id) == "동료 없음", "처음에는 혼자")
	check(not RaidRules.pick_ally(p, db, "nobody").ok, "없는 동료는 고를 수 없음")
	p = RaidRules.pick_ally(p, db, "scout").profile
	p.credits = int(def.cost) - 1
	var poor := RaidRules.deploy(p, db, "factory")
	check(RaidRules.ally_lack(p, db, p.ally.id) == "크레딧 부족" and poor.ok and not poor.loadout.has("ally") and poor.profile.credits == p.credits, "비용이 없으면 혼자 나가고 크레딧도 그대로")
	p.credits = int(def.cost) + 10
	var out := RaidRules.deploy(p, db, "factory")
	check(out.loadout.ally == "scout" and out.profile.credits == 10, "함께 나가면 비용을 냄")
	var back := func(outcome: String, lo: Dictionary) -> int: return int(RaidRules.settle(out.profile, db, outcome, out.loadout.merged(lo)).profile.ally.rest)
	check([back.call("extracted", {"ally_rest": 0}), back.call("died", {"ally_rest": 1}), back.call("extracted", {"ally_rest": 2}), back.call("abandoned", {})] == [0, 1, 2, 1], "무사하면 0판, 내가 쓰러지면 1판, 두고 오면 2판 쉼. 앱이 꺼지면 내가 쓰러진 것과 같음")
	p.ally.rest = 2
	p.credits = 5000
	for left in [1, 0]:
		var alone := RaidRules.deploy(p, db, "factory")
		check(not alone.loadout.has("ally") and alone.profile.credits == 5000, "쉬는 동안은 혼자, 비용도 없음")
		p = RaidRules.settle(alone.profile, db, "died", alone.loadout).profile
		check(p.ally == {"id": "scout", "rest": left}, "나갔다 올 때마다 한 판씩: %s" % p.ally)
	check(RaidRules.ally_lack(p, db, p.ally.id) == "", "다 쉬면 다시 함께")
	p.ally.rest = 1
	check(SaveCodec.decode(SaveCodec.encode(p), db).profile.ally == p.ally, "저장하고 불러와도 그대로")
	var old: Dictionary = JSON.parse_string(SaveCodec.encode(p))
	for bad in [[null, 0], ["x", 0], [{"id": "gone", "rest": 1}, 1], [{"id": 3}, 0], [{"id": "", "rest": 99}, 2]]:  # 혼자 가기로 해 두어도 쉬는 판은 남는다
		old.ally = bad[0]
		check(SaveCodec.decode(JSON.stringify(old), db).profile.ally == {"id": "", "rest": bad[1]}, "이상한 저장은 혼자로: %s" % str(bad))
	old.erase("ally")
	check(SaveCodec.decode(JSON.stringify(old), db).profile.ally == {"id": "", "rest": 0}, "동료가 없던 세이브")

	var L := _room_layout(16, 16)
	L.npcs = [{"id": "scout", "cell": Vector2i(8, 8)}]
	check(RaidSim.new(db, "factory", _raid_loadout(), 1, L).npcs.size() == 1 and _with_ally(L, Vector2(4.5, 4.5)).npcs.is_empty(), "나를 따라온 소프카는 지도에 또 서 있지 않음")
	check(RaidSim.new(db, "factory", _raid_loadout(), 1, L).hud().ally.is_empty(), "혼자면 동료 판이 없음")


## 0.53 따라오기, 기다리기, 겨눈 자리로 보내기, 문간 비키기, 엘리베이터
func _test_ally_follow_053() -> void:
	var sim = _with_ally(_room_layout(40, 24), Vector2(6.5, 12.5))
	var worst := 0.0
	for i in 30 * 6:
		sim.tick(1.0 / 30.0, {"move": Vector2.RIGHT * 0.9})
		worst = maxf(worst, sim.ally.pos.distance_to(sim.player.pos))
	check(worst < 5.0, "달려도 뒤처지지 않음: 가장 멀 때 %.1fm" % worst)
	_run(sim, 2.0)
	var rest: Vector2 = sim.ally.pos
	var gap: Vector2 = rest - sim.player.pos
	check(gap.length() < 3.0 and absf(sim.player.facing.angle_to(gap)) > deg_to_rad(Ally.AHEAD) - 0.1, "앞을 막지 않고 곁에 섬: %s" % gap)
	_run(sim, 3.0)
	check(sim.ally.pos == rest and not sim.ally.moving, "내가 서 있으면 제자리")
	check(_run(sim, 2.0, {"move": Vector2.LEFT * 0.9}).count("noise") == 0, "동료의 발소리는 적의 소리로 뜨지 않음")

	_run(sim, 1.0)
	sim.tick(1.0 / 30.0, {"ally": true})
	check(sim.ally.order == "collect", "한 번 누르면 수집")
	sim.tick(1.0 / 30.0, {"ally": true})
	var post: Vector2 = sim.ally.post
	_run(sim, 3.0, {"move": Vector2.LEFT * 0.9})
	check(sim.ally.order == "hold" and sim.ally.pos.distance_to(post) < 0.8 and sim.hud().ally.order == "hold", "기다리기: 내가 가도 그 자리")
	sim.tick(1.0 / 30.0, {"ally": true})
	_run(sim, 4.0)
	check(sim.ally.order == "follow" and sim.ally.pos.distance_to(sim.player.pos) < 3.5, "다시 누르면 따라옴")
	sim.tick(1.0 / 30.0, {"aim": Vector2.DOWN, "ally": true})
	_run(sim, 4.0)
	check(sim.ally.order == "hold" and sim.ally.pos.distance_to(sim.player.pos + Vector2.DOWN * Ally.SEND) < 1.2, "겨누면서 누르면 겨눈 자리로: %s" % (sim.ally.pos - sim.player.pos))

	# 문 너머로도 따라오고, 문간에는 서지 않는다
	var door = _with_ally(_split_layout(Grid.DOOR), Vector2(4.5, 5.5))
	var at: Vector2 = door.doors[0].pos
	door.player.pos = at + Vector2(door.doors[0].dir) * 1.2
	door.ally.pos = at - Vector2(door.doors[0].dir) * 1.2
	_run(door, 4.0)
	check(not Interact.in_doorway(door, at, door.doors[0].dir) and (door.ally.pos - at).dot(Vector2(door.doors[0].dir)) > 0.0, "문을 열고 따라와 문간을 비움: %s" % (door.ally.pos - at))

	# 함께 타고, 내린 층에서도 곁에. 혼자 올라가면 계단으로 따라온다
	for ride in [true, false]:
		var up = _with_ally(_lift_layout(), Vector2(6.5, 20.5))
		var l: Dictionary = up.lifts[0]
		up.player.pos = Vector2(l.rect.get_center()) + Vector2(1.0, 0.5)
		up.ally.pos = Lift.door_pos(up, l, 0) + Vector2(0, 1.0)
		if ride:
			Lift.go(up, l, 0)
			_run(up, 2.0)
			check(Lift.inside(up, l, up.ally.pos), "문이 열려 있으면 함께 탐: %s" % (up.ally.pos - Vector2(l.rect.position)))
		Lift.go(up, l, 2)
		check(_run(up, 8.0).count("lift_blocked") == 0 and up.floor_of(up.player.pos) == 2, "동료 때문에 문이 막히지 않음")
		if not ride:
			_run(up, 25.0)
		check(up.floor_of(up.ally.pos) == 2, "3층까지 따라옴 (%s)" % ("함께 타고" if ride else "계단으로"))


## 0.56 동료는 알아본 적만 쏘고, 적은 동료를 알아본다. 내가 교전 중이면 내 눈에 보이는 적을 함께 상대한다
func _test_ally_engage_056() -> void:
	var stand := func(at: Vector2, dir: Vector2, L: Dictionary) -> RefCounted:  # 나는 벽 뒤, 동료만 앞에
		var sim = _with_ally(L, Vector2(2.5, 2.5))
		sim.ally.pos = Vector2(10.5, 12.5)
		sim.ally.order = "hold"
		sim.ally.post = sim.ally.pos
		var e := _idle_enemy(at, dir)
		e.merge({"hp": 500.0, "hp_max": 500.0, "gaze": dir}, true)
		sim.enemies = [e]
		return sim
	var by := func(sim, sec: float, input := {}) -> Dictionary:  # 쏜 쪽 -> 발 수. 나와 동료는 안 죽는다
		var out := {}
		for i in int(sec * 30):
			sim.player.hp = 200.0
			sim.ally.hp = sim.ally.hp_max
			sim.tick(1.0 / 30.0, input)
			for ev in sim.events.filter(func(ev): return ev.type == "shot"):
				out[ev.by] = out.get(ev.by, 0) + 1
		return out
	var room := _room_layout(50, 24)
	for y in range(1, 8):
		_set_cell(room, 6, y, Grid.WALL)
	for x in range(1, 7):
		_set_cell(room, x, 7, Grid.WALL)

	# 서로 알아보기 전과 뒤
	var sim = stand.call(Vector2(15.5, 12.5), Vector2.RIGHT, room)
	check(by.call(sim, 3.0).is_empty() and sim.enemies[0].state == "patrol", "등 돌린 적은 가까워도 먼저 쏘지 않음")
	sim = stand.call(Vector2(24.5, 12.5), Vector2.LEFT, room)
	sim.tick(1.0 / 30.0, {})
	check(sim.enemies[0].glimpse and sim.enemies[0].last_known == sim.ally.pos, "적은 동료를 보면 먼저 의심")
	var shots: Dictionary = by.call(sim, 6.0)
	check(sim.enemies[0].state == "attack" and shots.get(0, 0) > 0 and shots.get(Gunplay.ALLY, 0) > 5, "순찰하던 적이 알아보면 서로 쏨: %s" % shots)

	# 풀숲에 가만히 있는 동료는 가까워야 보인다
	var bush := room.duplicate(true)
	_set_cell(bush, 10, 12, Grid.GRASS)
	sim = stand.call(Vector2(24.5, 12.5), Vector2.LEFT, bush)
	sim.ally.moving = false
	check(not EnemyAI._picks_mate(sim, sim.enemies[0], false), "풀숲의 동료는 안 보임")
	sim.enemies[0].pos.x = 13.5
	check(EnemyAI._picks_mate(sim, sim.enemies[0], false), "가까우면 풀숲에서도 보임")

	# 벽에 가려 나에게만 보이는 적: 내가 싸우면 쏠 자리로 나와 함께 쏘고, 안 싸우면 가만히 있는다
	for busy in [true, false]:
		var L := _room_layout(50, 24)
		for y in range(13, 23):
			_set_cell(L, 13, y, Grid.WALL)
		sim = _with_ally(L, Vector2(12.5, 11.5))
		sim.player.facing = Vector2.RIGHT
		sim.ally.pos = Vector2(11.5, 14.0)
		var e := _idle_enemy(Vector2(26.5, 13.5), Vector2.RIGHT)
		e.merge({"hp": 5000.0, "hp_max": 5000.0, "state": "search", "wait_t": 99.0, "gaze": Vector2.RIGHT, "gaze_t": 99.0}, true)  # 등을 돌리고 찾는 적
		sim.enemies = [e]
		check(not Ally._spots(sim, sim.ally, e), "동료에게는 가려 있음")
		var told := false
		shots = {}
		for i in 30 * 5:
			if busy:
				sim.ally.join_t = 0.0
			sim.enemies[0].merge({"pos": e.pos, "facing": Vector2.RIGHT}, true)
			shots.merge(by.call(sim, 1.0 / 30.0), true)
			told = told or sim.ally.told
		check(told == busy and shots.has(Gunplay.ALLY) == busy, "내가 싸우는 중 %s: 앎 %s, 쏨 %s" % [busy, told, shots])

	# 아직 모르는 적은 내가 겨눈 적만. 조준을 거두면 놓아준다
	sim = _with_ally(_room_layout(50, 24), Vector2(10.5, 12.5))
	sim.ally.pos = Vector2(9.0, 13.5)
	sim.enemies = [_idle_enemy(Vector2(20.5, 12.5), Vector2.RIGHT), _idle_enemy(Vector2(17.5, 16.5), Vector2.RIGHT)]
	for e in sim.enemies:
		e.seen = true
	sim.ally.gun = sim.ally.gun.duplicate()
	sim.ally.reload_left = 99.0  # 누구를 고르는지만 본다
	var pick := func(aim: Vector2, busy: bool) -> int:
		for i in 10:
			sim.ally.join_t = 0.0 if busy else INF
			sim.tick(1.0 / 30.0, {"aim": aim} if aim != Vector2.ZERO else {})
		return sim.ally.foe
	check(pick.call(Vector2.RIGHT, false) == -1, "교전 전에는 겨누기만 해서는 쏘지 않음")
	check(sim.enemies.all(func(e): return e.seen and e.state == "patrol"), "두 적이 다 보이고 아직 모름")
	check(pick.call(Vector2.RIGHT, true) == 0, "교전 중에는 내가 겨눈 적만: %d" % sim.ally.foe)
	check(pick.call(Vector2.ZERO, true) == -1 and not Ally.fighting(sim), "조준을 거두면 놓아줌: %d" % sim.ally.foe)
	sim.enemies[1].state = "search"
	check(pick.call(Vector2.ZERO, true) == 1, "찾으러 다니는 적은 겨누지 않아도")

	# 내가 보고 있는 적에게는 자기 시야가 아니라 총이 닿는 데까지
	sim = _with_ally(_room_layout(50, 24), Vector2(10.5, 12.5))
	sim.ally.pos = Vector2(10.5, 13.5)
	sim.ally.gun = sim.ally.gun.merged({"range": 36.0}, true)
	var far := _idle_enemy(Vector2(37.5, 12.5), Vector2.LEFT)
	far.merge({"state": "attack", "seen": true}, true)
	sim.enemies = [far]
	check(not Ally._spots(sim, sim.ally, far), "혼자서는 27m 밖을 못 봄")
	sim.ally.join_t = 0.0
	check(Ally._spots(sim, sim.ally, far), "내가 싸우며 보고 있으면 총의 사거리까지")

	# 동료의 시야: 둘레 25m
	sim.ally.join_t = INF
	sim.ally.facing = Vector2.RIGHT
	sim.ally.pos = Vector2(24.5, 12.5)
	for c in [[24.0, 0.0, true], [26.0, 0.0, false], [8.0, 80.0, true], [22.0, 180.0, true]]:
		far.pos = sim.ally.pos + Vector2.from_angle(deg_to_rad(c[1])) * c[0]
		check(Ally._spots(sim, sim.ally, far) == c[2], "%dm, 앞에서 %d도: %s" % c)


## 0.56 동료에게만 보이는 적을 한 번 알린다
func _test_ally_report_056() -> void:
	var L := _room_layout(50, 24)
	for y in range(1, 20):
		_set_cell(L, 14, y, Grid.WALL)
	var sim = _with_ally(L, Vector2(4.5, 4.5))
	sim.ally.pos = Vector2(18.5, 8.5)
	sim.ally.order = "hold"
	sim.ally.post = sim.ally.pos
	sim.player.facing = Vector2.RIGHT
	sim.ally.facing = Vector2.RIGHT
	sim.enemies = [_idle_enemy(Vector2(30.5, 8.5), Vector2.RIGHT), _idle_enemy(Vector2(8.5, 4.5), Vector2.RIGHT)]
	sim.enemies[1].hp = 0.0
	var tell := func(sec: float) -> Array:
		var out := []
		for i in int(sec * 30):
			sim.tick(1.0 / 30.0, {})
			sim.enemies[0].facing = Vector2.RIGHT
			out.append_array(sim.events.filter(func(ev): return ev.type == "spotted"))
		return out
	var got: Array = tell.call(3.0)
	check(got.size() == 1 and got[0].index == 0 and got[0].at.distance_to(sim.enemies[0].pos) < 0.5, "동료만 본 적을 한 번 알림: %s" % [got])
	check(sim.ally.say in db.allies.scout.lines.spot and sim.enemies[0].state == "patrol", "말도 하고, 들키지는 않음: %s" % sim.ally.say)
	sim.enemies[0].pos = Vector2(47.5, 8.5)  # 25m 밖
	check(tell.call(5.0).is_empty(), "안 보이면 말이 없음")
	sim.enemies[0].pos = Vector2(30.5, 8.5)
	check(tell.call(2.0).is_empty(), "금방 다시 보인 적은 또 알리지 않음")
	sim.enemies[0].pos = Vector2(47.5, 8.5)
	tell.call(0.5)
	sim.time_left -= Ally.AGAIN
	sim.enemies[0].pos = Vector2(30.5, 8.5)
	check(tell.call(1.0).size() == 1, "오래 못 본 적은 다시 알림")
	sim.ally.known = {}
	sim.enemies[1].hp = 100.0  # 내 앞의 적은 내가 이미 본다
	sim.enemies[0].hp = 0.0
	check(tell.call(1.0).is_empty() and sim.ally.known.has(1), "내가 보고 있는 적은 알리지 않음")
	sim.ally.known = {}
	sim.enemies[0].hp = 100.0
	sim.ally.hp = 0.0
	sim.ally.down = 40.0
	check(tell.call(1.0).is_empty(), "쓰러져 있으면 알리지 못함")


## 0.56.1 폭발은 몸의 한쪽이라도 드러나면 닿는다: 모서리 바로 옆에 멈춘 수류탄이 트인 곳에 선 적을 비껴가지 않는다
func _test_blast_corner_0561() -> void:
	var L := _room_layout(30, 24)
	for y in range(12, 18):
		_set_cell(L, 14, y, Grid.COVER)
	var sim = RaidSim.new(db, "factory", _raid_loadout(), 1, L)
	sim.player.pos = Vector2(3.5, 3.5)
	var frag: Dictionary = db.items.throw_frag["throw"]
	var hurt := func(at: Vector2, pos: Vector2) -> bool:
		sim.enemies = [_idle_enemy(pos, Vector2.UP)]
		sim.enemies[0].hp = 500.0
		Throwables.explode(sim, at, frag)
		return sim.enemies[0].hp < 500.0
	var at := Vector2(15.04, 12.4)  # 상자 옆면에 붙어 멈춤
	check(not Grid.line_of_sight(L.walls, L.size, at, Vector2(14.6, 10.2), 0.0), "가운데끼리는 상자의 모서리에 걸린다")
	check(hurt.call(at, Vector2(14.6, 10.2)), "트인 곳에 반쯤 드러난 적은 다침")
	check(not hurt.call(at, Vector2(13.5, 13.5)), "상자 뒤에 숨은 적은 안전함")
	check(not hurt.call(at, Vector2(14.0 - 0.301, 12.4)), "상자에 바짝 붙어도 안전함")
	sim.player.pos = Vector2(14.6, 10.2)
	var hp: float = sim.player.hp
	hurt.call(at, Vector2(3.5, 3.5))
	check(sim.player.hp < hp, "나에게도 같은 규칙")
	for from in [Vector2(14.6, 10.2), Vector2(16.5, 12.5)]:
		var way := Throwables.way_out(sim, from, at, float(frag.radius), 8)
		check(not way.is_empty() and (way[-1].distance_to(at) > float(frag.radius) or not hurt.call(at, way[-1])), "적이 피해 간 자리는 실제로 안전함: %s" % [way])


## 0.53 엄호: 내가 위험하면 엄호하며, 적도 나와 동료 가운데 하나를 고른다
func _test_ally_fight_053() -> void:
	var sim
	var foe := func(at: Vector2, hp := 500.0) -> Dictionary:
		var e := _idle_enemy(at, Vector2.LEFT)
		e.merge({"id": "rifleman", "state": "attack", "last_known": Vector2(6.5, 10.5), "hp": hp, "hp_max": hp, "mag": 30}, true)
		return e
	sim = _with_ally(_room_layout(30, 20), Vector2(6.5, 10.5))
	sim.enemies = [foe.call(Vector2(17.5, 10.5))]
	var by := {}
	for i in 30 * 6:
		sim.player.hp = 200.0
		sim.ally.hp = sim.ally.hp_max
		sim.tick(1.0 / 30.0, {})
		for e in sim.events.filter(func(e): return e.type == "shot"):
			by[e.by] = by.get(e.by, 0) + 1
	check(by.get(Gunplay.ALLY, 0) > 8 and sim.enemies[0].hp < 500.0, "교전에 들어간 적을 쏨: %s발, 남은 체력 %.0f" % [by, sim.enemies[0].hp])
	check(sim.hud().ally.what == "엄호 중", "상태: %s" % sim.hud().ally.what)
	check(sim.ally.pos.distance_to(sim.player.pos) < Ally.LEASH + 1.0, "나에게서 멀어지지 않음")

	# 총알: 동료의 것은 나를 지나쳐 적만, 적의 것은 나와 동료만, 내 것은 동료를 지나친다
	sim.player.pos = Vector2(8.5, 5.5)
	sim.ally.pos = Vector2(10.5, 5.5)
	sim.enemies[0].pos = Vector2(14.5, 5.5)
	var hit := func(from: float, dir: Vector2, who: int) -> int: return Gunplay.trace(sim, Gunplay.muzzle(sim, Vector2(from, 5.5), 0.0), dir, 20.0, who).hit
	check([hit.call(6.5, Vector2.RIGHT, Gunplay.ALLY), hit.call(6.5, Vector2.RIGHT, -1), hit.call(16.5, Vector2.LEFT, 0), hit.call(9.5, Vector2.LEFT, 0)] == [0, 0, Gunplay.ALLY, -1], "총알이 맞히는 대상")
	var before: float = sim.ally.hp
	Gunplay.hit_ally(sim, db.items.rifle_r5.weapon)
	check(sim.ally.hp < before and sim.ally.own.armor.dur + sim.ally.own.helmet.dur < 80.0, "맞으면 체력과 방어구가 줆")
	var frag: Dictionary = db.items.throw_frag["throw"]
	sim.ally.hp = 120.0
	Throwables.explode(sim, sim.ally.pos, frag)
	check(sim.ally.hp == 120.0, "내 수류탄에는 다치지 않음")
	Throwables.explode(sim, sim.ally.pos, frag, true)
	check(sim.ally.hp < 120.0, "적의 수류탄에는 다침")

	# 스친 적은 처음부터 다시 겨눈다
	var e: Dictionary = sim.enemies[0]
	for far in [[0.8, 0.5], [2.0, 3.0]]:
		e.aim_t = 3.0
		Ally.suppress(sim, e.pos + Vector2(-5, far[0]), e.pos + Vector2(5, far[0]), false)
		check(is_equal_approx(e.aim_t, far[1]), "총알이 %.1fm 옆을 지나가면 겨눈 시간 %.1f초: %.1f" % [far[0], far[1], e.aim_t])

	# 내가 재장전하면 숨은 적의 자리에도 쏜다. 평소에는 안 보이는 적에게 쏘지 않는다
	for guard in [true, false]:
		var L := _room_layout(30, 20)
		for y in range(8, 13):
			_set_cell(L, 17, y, Grid.WALL)
		sim = _with_ally(L, Vector2(6.5, 10.5))
		sim.enemies = [foe.call(Vector2(18.4, 10.5))]
		sim.enemies[0].act = "hide"
		sim.enemies[0].act_t = 99.0
		sim.enemies[0].spot = [sim.enemies[0].pos, sim.enemies[0].pos]
		sim.ally.last_known = sim.enemies[0].pos
		sim.ally.lost_t = 0.0
		sim.player.hp = 60.0 if guard else 200.0
		var seen := _run(sim, 2.5)
		check(("shot" in seen) == guard and (sim.ally.said.has("cover")) == guard, "안 보이는 적에게 견제 사격은 내가 위험할 때만 (%s)" % guard)
		check(not guard or sim.enemies[0].hp == 500.0, "벽 뒤의 적은 다치지 않음")

	# 누구를 노리나: 훨씬 가까운 쪽. 비슷하면 나. 보이는 쪽
	for c in [[Vector2(6.5, 10.5), Vector2(12.5, 10.5), true], [Vector2(6.5, 10.5), Vector2(7.5, 12.5), false], [Vector2(12.5, 10.5), Vector2(6.5, 10.5), false]]:
		sim = _with_ally(_room_layout(30, 20), c[0])
		sim.enemies = [foe.call(Vector2(18.5, 10.5))]
		sim.ally.pos = c[1]
		sim.ally.order = "hold"
		sim.ally.post = c[1]
		sim.tick(1.0 / 30.0, {})
		check(sim.enemies[0].mate == c[2] and sim.enemies[0].last_known == (sim.ally.pos if c[2] else sim.player.pos), "내가 %s, 동료가 %s면 적은 %s" % [c[0], c[1], "동료를" if c[2] else "나를"])
	sim.ally.hp = 0.0
	sim.player.pos = Vector2(2.5, 2.5)
	check(not EnemyAI._picks_mate(sim, sim.enemies[0], false), "쓰러진 동료는 노리지 않음")

	# 적의 수류탄이 떨어질 자리에서 비켜선다
	sim = _with_ally(_room_layout(30, 20), Vector2(6.5, 10.5))
	Throwables.toss(sim, "throw_frag", Vector2(14.5, 10.5), sim.ally.pos, 0.6)
	_run(sim, 3.0)
	check(sim.ally.hp > 100.0 and sim.player.hp < 200.0, "피하지 않은 나는 다치고 동료는 비킴: %.0f" % sim.ally.hp)


## 0.53 탄과 약 건네기: 모자랄 때만, 정해진 횟수만, 가방이 차면 발밑에
func _test_ally_gifts_053() -> void:
	var def: Dictionary = db.allies.scout
	var sim = _with_ally(_room_layout(20, 16), Vector2(8.5, 8.5))
	var stock := func() -> int: return sim.player.mag.primary + Inventory.count(sim.loadout.backpack, "ammo_9mm")
	_run(sim, 3.0)
	check(stock.call() == 30, "탄이 넉넉하면 건네지 않음")
	for k in int(def.ammo_gifts) + 1:
		sim.loadout.backpack = [Inventory.new_stack(db.items, "bandage", 2)]
		sim.player.mag.primary = 3
		var seen := _run(sim, 3.0)
		var more: int = int(def.ammo_mags) * int(db.items.pistol_p12.weapon.mag_size) if k < int(def.ammo_gifts) else 0
		check(stock.call() == 3 + more and ("loot" in seen) == (more > 0), "%d번째 탄: %d발" % [k + 1, stock.call()])
	check(sim.ally.gifts.ammo == 0 and sim.ally.pos.distance_to(sim.player.pos) < 3.0, "가진 것을 다 줌")

	sim.player.hp = 60.0
	_run(sim, 3.0)
	check(Inventory.count(sim.loadout.backpack, def.med) == 0, "내게 쓸 약이 있으면 건네지 않음")
	for k in int(def.med_gifts) + 1:
		sim.loadout.backpack = [Inventory.new_stack(db.items, "ammo_9mm", 60)]
		sim.player.hp = 60.0 if k == 0 else 200.0
		sim.player.bleeding = k > 0
		_run(sim, 3.0)
		check(Inventory.count(sim.loadout.backpack, def.med) == (1 if k < int(def.med_gifts) else 0), "%d번째 약 (%s)" % [k + 1, "체력이 낮을 때" if k == 0 else "피가 날 때"])

	sim = _with_ally(_room_layout(20, 16), Vector2(8.5, 8.5))
	sim.loadout.backpack = range(Loadout.capacity(sim.loadout, db, "backpack")).map(func(_i): return Inventory.new_stack(db.items, "fuel_can", 1))
	sim.loadout.pouch = range(Loadout.capacity(sim.loadout, db, "pouch")).map(func(_i): return Inventory.new_stack(db.items, "fuel_can", 1))
	sim.player.mag.primary = 0
	_run(sim, 3.0)
	check(sim.crates.size() == 1 and sim.crates[0].items[0].id == "ammo_9mm", "가방이 꽉 찼으면 발밑에")


## 0.53 쓰러짐과 일으키기
func _test_ally_down_053() -> void:
	var def: Dictionary = db.allies.scout
	var fell := func() -> RefCounted:
		var s = _with_ally(_room_layout(20, 16), Vector2(8.5, 8.5))
		s.ally.pos = s.player.pos + Vector2.LEFT
		Ally.hurt(s, 999.0)
		return s
	var sim = fell.call()
	check(sim.hud().can_interact and sim.hud().interact_label == "일으키기" and not sim.hud().ally.up, "쓰러지면 일으킬 수 있음")
	sim.tick(1.0 / 30.0, {"interact": true})
	_run(sim, float(def.raise_sec) - 0.5)
	check(sim.ally.hp == 0.0 and sim.hud().progress.label == "일으키는 중", "한 번 누르면 차오름")
	var left: float = sim.ally.down
	_run(sim, 0.2)
	check(sim.ally.down == left, "일으키는 동안은 시간이 멈춤")
	_run(sim, 0.6)
	check(is_equal_approx(sim.ally.hp, sim.ally.hp_max * float(def.raise_hp)) and not sim.hud().can_interact, "일어남: %.0f" % sim.ally.hp)
	_run(sim, Ally.CALM_SEC + 5.0)
	check(sim.ally.hp > sim.ally.hp_max * float(def.raise_hp) + 10.0, "한동안 맞지 않으면 회복")
	sim.tick(1.0 / 30.0, {})
	sim.ally.pos = sim.player.pos + Vector2.LEFT
	Ally.hurt(sim, 999.0)
	sim.tick(1.0 / 30.0, {"interact": true})
	_run(sim, 0.5, {"move": Vector2.RIGHT * 0.5})
	check(sim.player.help_t == 0.0 and sim.ally.hp == 0.0, "움직이면 끊김")
	sim.player.pos = sim.ally.pos + Vector2.RIGHT
	sim.tick(1.0 / 30.0, {"interact": true})
	_run(sim, float(def.raise_sec) + 0.2)
	Ally.hurt(sim, 999.0)
	check(sim.ally.down == 0.0 and not Ally.helpable(sim) and sim.hud().ally.what == "부상", "두 번 일으킨 다음에는 끝")
	sim._end("extracted")
	check(sim.loadout.ally_rest == 2, "두고 오면 두 판")
	sim = fell.call()
	check("ally" in _run(sim, float(def.down_sec) + 0.5) and not Ally.helpable(sim), "제때 일으키지 못하면 끝")
	sim = fell.call()
	Ally.raise_up(sim)
	sim._end("extracted")
	check(sim.loadout.ally_rest == 0, "일으켜 함께 나오면 쉬지 않음")
	sim = _with_ally(_room_layout(20, 16), Vector2(8.5, 8.5))
	sim.abandon()
	check(sim.loadout.ally_rest == 1, "내가 쓰러지면 한 판")


## 0.55 소프카에게 넣어 주기: 창을 연 것과 같은 상태에서 내 배낭의 물건을 그녀에게
func _give(sim, id: String, qty := 1) -> void:
	sim.trade = true
	sim.loadout.backpack.append(Inventory.new_stack(db.items, id, qty))
	var r := Bag.transfer(sim, "backpack", sim.loadout.backpack.size() - 1)
	check(r.ok, "넣어 주기 %s: %s" % [id, r.get("reason", "")])
	sim.trade = false


func _in_kit(sim, id: String) -> int:
	return Inventory.count(sim.ally.kit.backpack, id)


## 0.55 스스로 바꿔 입기, 준 탄으로 쏘기, 귀속 장비로 돌아가기, 무게
func _test_ally_gear_055() -> void:
	var sim = _with_ally(_room_layout(30, 20), Vector2(8.5, 8.5))
	var a: Dictionary = sim.ally
	var gear: Dictionary = a.kit.equipment
	check(AllyBag.weight(sim) == 0.0 and AllyBag.slots(sim) == 12 and AllyBag.haul(sim).is_empty(), "귀속품은 무게도 전리품도 아님")
	check(a.gun.damage == db.items.smg_v9.weapon.damage and a.mag == 30 and a.gun.has("noise"), "처음 총은 귀속 기관단총(소음기)")
	_give(sim, "rifle_r5")
	check(gear.get("primary") == null and a.using == "" and a.news == "dry", "탄이 없는 총은 배낭에 두고 말함")
	_give(sim, "ammo_556", 60)
	check(gear.primary.id == "rifle_r5" and a.using == "primary" and a.mag == 0 and a.reload_left > 0.0, "탄을 주면 스스로 바꿔 들고 장전")
	_run(sim, 4.0)
	check(a.mag == 30 and _in_kit(sim, "ammo_556") == 30 and a.gun.damage == db.items.rifle_r5.weapon.damage, "준 탄으로 채움: %d발" % a.mag)
	check(is_equal_approx(AllyBag.burst_mult(sim), 18.0 / 34.0), "센 총은 그만큼 적게 끊어 쏨: %.2f" % AllyBag.burst_mult(sim))
	_give(sim, "rifle_m7")
	_give(sim, "ammo_762", 40)
	check(gear.primary.id == "rifle_m7" and gear.secondary.id == "rifle_r5" and _in_kit(sim, "ammo_556") == 60, "더 비싼 총이 주무기, 있던 총은 보조무기, 탄창의 탄은 돌아옴")
	_give(sim, "pistol_p12")
	check(sim.ally.kit.backpack.any(func(s): return s.id == "pistol_p12"), "귀속 총보다 싼 총은 배낭에")
	_run(sim, 4.0)
	check(AllyBag.haul(sim).any(func(s): return s.id == "ammo_762" and s.qty == 20), "탄창에 든 준 탄도 짐")

	# 쏘면 준 탄과 총이 닳고, 다 떨어지면 다음 총, 마지막에는 귀속 총
	sim.enemies = [_idle_enemy(Vector2(16.5, 8.5), Vector2.LEFT)]
	sim.enemies[0].state = "attack"
	var used := []
	for i in 30 * 120:
		sim.enemies[0].hp = 9999.0
		sim.player.hp = 200.0
		sim.player.mag.primary = 12
		a.hp = a.hp_max
		sim.tick(1.0 / 30.0, {})
		if used.is_empty() or used[-1] != a.using:
			used.append(a.using)
	check(used == ["primary", "secondary", ""] and _in_kit(sim, "ammo_762") + _in_kit(sim, "ammo_556") == 0, "탄이 떨어지면 다음 총, 끝내 귀속 총: %s" % [used])
	check(gear.primary.dur < db.items.rifle_m7.weapon.durability and gear.primary.id == "rifle_m7", "준 총은 닳고, 탄이 없어도 칸에 남음")
	sim.enemies = []

	# 방어구와 배낭
	_give(sim, "vest_plate")
	_give(sim, "helmet_heavy")
	check(gear.armor.id == "vest_plate" and gear.helmet.id == "helmet_heavy", "더 좋은 방어구로 바꿔 입음")
	for i in 40:
		a.hp = a.hp_max
		Gunplay.hit_ally(sim, db.items.rifle_r5.weapon)
	check(gear.armor.dur == 0.0 and gear.helmet.dur < 60.0 and AllyBag.worn(sim, "armor").id == "vest_light" and a.own.armor.dur < 50.0, "부서지면 귀속 조끼: 남은 %.0f" % a.own.armor.dur)
	a.hp = a.hp_max
	_give(sim, "bag_tactical")
	check(gear.bag.id == "bag_tactical" and AllyBag.slots(sim) == 20, "큰 배낭이면 칸이 늘어남")
	var kg := AllyBag.weight(sim)
	check(kg > 15.0 and AllyBag.pace(sim) == 1.0, "한도 안이면 그대로: %.1fkg" % kg)
	_give(sim, "vest_heavy")
	check(gear.armor.id == "vest_heavy" and is_equal_approx(AllyBag.pace(sim), 0.6 * 0.92), "과적이면 느려지고 무거운 조끼는 더 느림: %.2f" % AllyBag.pace(sim))


## 0.55 창에서 주고받기: 거리, 귀속품, 직접 놓기, 두 번 누르기, 끌기, 물건 수
func _test_ally_trade_055() -> void:
	var sim = _with_ally(_room_layout(30, 20), Vector2(8.5, 8.5))
	var a: Dictionary = sim.ally
	sim.trade = true
	a.pos = Vector2(14.5, 8.5)
	check(not Bag.transfer(sim, "backpack", 0).ok and not Bag.gear(sim, "move", ["backpack", 0, "mate"]).ok and not Bag.move(sim, "backpack", 0, "mate", 0).ok, "멀면 주고받을 수 없음")
	a.pos = Vector2(7.0, 8.5)
	_give(sim, "rifle_r5")
	_give(sim, "ammo_556", 60)
	sim.trade = true
	sim.loadout.backpack = [Inventory.new_stack(db.items, "pistol_r44", 1), Inventory.new_stack(db.items, "ammo_44", 12)]
	check(Bag.move(sim, "backpack", 1, "mate", 0).ok and Bag.gear(sim, "mate_wear", ["backpack", 0, "primary"]).ok, "장비 칸에 직접 놓기")
	check(a.kit.equipment.primary.id == "pistol_r44" and a.using == "primary" and sim.loadout.backpack[0].id == "rifle_r5", "값이 싸도 그것을 쓰고, 있던 것은 내게 돌아옴")
	_give(sim, "rifle_r5")
	check(a.kit.equipment.primary.id == "pistol_r44" and a.kit.equipment.secondary.id == "rifle_r5", "직접 놓은 칸은 스스로 바꾸지 않음")
	check(Bag.gear(sim, "mate_take", ["primary"]).ok and a.kit.equipment.primary == null and a.using == "secondary" and not "primary" in a.pin, "빼면 다시 스스로 고름")
	check(not Bag.gear(sim, "mate_take", ["helmet"]).ok and not Bag.gear(sim, "mate_wear", ["backpack", 0, "armor"]).ok, "귀속품은 못 꺼내고, 안 맞는 칸에는 못 놓음")
	sim.loadout.backpack = []
	for i in a.kit.backpack.size():
		check(Bag.gear(sim, "move", ["mate", 0, "backpack"]).ok, "도로 가져오기")
	_give(sim, "bag_large")
	for i in 13:
		_give(sim, "fuel_can")
	check(a.kit.backpack.size() == 13 and Bag.gear(sim, "mate_take", ["bag"]).reason == "배낭을 먼저 비우세요", "짐이 많으면 배낭은 못 뺌")

	# 무엇을 어떻게 옮겨도 물건은 늘지도 줄지도 않는다
	var rng := RandomNumberGenerator.new()
	rng.seed = 55
	var ids := ["rifle_r5", "rifle_m7", "smg_k45", "pistol_r44", "melee_axe", "helmet_heavy", "vest_plate", "bag_tactical", "bag_large", "mod_silencer"]
	sim = _with_ally(_room_layout(30, 20), Vector2(8.5, 8.5), 5)
	a = sim.ally
	a.gifts = {"ammo": 0, "med": 0}
	for id in ids:
		sim.loadout.backpack.append(Inventory.new_stack(db.items, id, 1))
	sim.crates = [{"pos": Vector2(8.5, 7.5), "table": "crate_common", "items": [Inventory.new_stack(db.items, "ammo_556", 60), Inventory.new_stack(db.items, "ammo_762", 60), Inventory.new_stack(db.items, "ammo_45", 50), Inventory.new_stack(db.items, "vest_heavy", 1)], "search_sec": 0.0, "body": false}]
	var census := func() -> Dictionary:
		var n := {}
		var all: Array = sim.loadout.backpack + sim.loadout.pouch + sim.loadout.equipment.values() + AllyBag.haul(sim)
		for c in sim.crates:
			all += c.items
		for slot in sim.player.mag:
			if sim.player.mag[slot] > 0:
				all.append({"id": sim.player.ammo[slot], "qty": sim.player.mag[slot]})
		for s in all.filter(func(s): return s != null):
			for id in [s.id] + s.get("mods", {}).values():
				n[id] = n.get(id, 0) + (int(s.qty) if id == s.id else 1)
		n.sort()
		return n
	var before: Dictionary = census.call()
	var moved := 0
	var places := ["backpack", "pouch", "loot", "mate"]
	for i in 1500:
		sim.opened = 0 if rng.randf() < 0.5 else -1
		sim.trade = sim.opened < 0
		var from: String = places[rng.randi() % 4]
		var to: String = places[rng.randi() % 4]
		var k := rng.randi() % 6
		var slot: String = AllyBag.SLOTS[rng.randi() % 6]
		var r: Dictionary = [
			func(): return Bag.transfer(sim, from, k),
			func(): return Bag.move(sim, from, k, to, rng.randi() % 6),
			func(): return Bag.gear(sim, "move", [from, k, to]),
			func(): return Bag.gear(sim, "mate_take", [slot]),
			func(): return Bag.gear(sim, "mate_wear", [from, k, slot]),
			func(): return Bag.gear(sim, "equip", [from, k, slot]),
			func(): return Bag.gear(sim, "unequip", [slot, to]),
			func(): return Bag.drop(sim, from, k) if rng.randf() < 0.2 else {"ok": false}][rng.randi() % 8].call()
		moved += int(r.ok)
		if i % 10 == 0:
			sim.tick(1.0 / 30.0, {})
	check(moved > 150 and census.call() == before, "무작위로 %d번 옮겨도 물건 수는 그대로: %s / %s" % [moved, census.call(), before])
	check(a.kit.backpack.size() <= AllyBag.slots(sim) and sim.loadout.backpack.size() <= Loadout.capacity(sim.loadout, db, "backpack"), "칸을 넘지 않음")


## 0.55 수집 명령: 반경, 비싼 것부터, 무게, 버린 더미, 잠긴 방, 맡긴 탄과 약, 열쇠
func _test_ally_collect_055() -> void:
	var L := _room_layout(50, 24)
	L.crates = [{"cell": Vector2i(14, 10), "table": "crate_common"}, {"cell": Vector2i(8, 5), "table": "crate_common"}, {"cell": Vector2i(40, 12), "table": "crate_common"}]
	var sim = _with_ally(L, Vector2(10.5, 12.5))
	var a: Dictionary = sim.ally
	_run(sim, 5.0)
	check(sim.crates.all(func(c): return c.items == null), "따라오기에서는 줍지 않음")
	sim.crates.append({"pos": Vector2(12.5, 14.5), "table": "", "items": [Inventory.new_stack(db.items, "fuel_can", 1)], "search_sec": 0.0, "body": false, "pile": true})
	Ally.command(sim)
	_run(sim, 0.5)
	check(sim.hud().ally.what == "수집 중" and sim.hud().ally.order == "collect", "수집 중")
	var seen := _run(sim, 14.0)
	check(sim.crates[0].items == [] and sim.crates[1].items == [] and "mate_loot" in seen and not "opened" in seen, "가까운 상자 둘을 비움")
	check(sim.crates[2].items == null and sim.crates[3].items.size() == 1, "반경 밖의 상자와 내가 버린 더미는 그대로")
	check(not a.kit.backpack.is_empty() and a.pos.distance_to(sim.player.pos) < 3.5 and sim.hud().ally.what == "", "다 주우면 곁으로: %s" % [a.kit.backpack.map(func(s): return s.id)])

	# 무게 한도: 비싼 것부터, 넘치는 것은 둔다
	a.kit.backpack = []
	sim.crates = [{"pos": Vector2(12.5, 12.5), "table": "", "items": range(6).map(func(_i): return Inventory.new_stack(db.items, "vest_plate", 1)) + [Inventory.new_stack(db.items, "gold_watch", 1)], "search_sec": 0.0, "body": false}]
	a.tried = {}
	_run(sim, 5.0)
	check(_in_kit(sim, "gold_watch") == 1 and AllyBag.weight(sim) <= AllyBag.limit(sim) and sim.crates[0].items.size() == 3 and a.kit.equipment.armor.id == "vest_plate", "25kg까지만 담고, 주운 조끼를 입음: %.1fkg, 남은 %d개" % [AllyBag.weight(sim), sim.crates[0].items.size()])
	var still: Vector2 = a.pos
	_run(sim, 3.0)
	check(a.pos.distance_to(still) < 1.0 and sim.crates[0].items.size() == 3, "다 못 담은 상자로 되풀이해 가지 않음")

	# 적과 싸우는 동안은 줍지 않고, 잠긴 방의 상자는 포기한다
	var locked := _split_layout(Grid.DOOR, "key_office")
	locked.crates = [{"cell": Vector2i(12, 10), "table": "crate_common"}]
	sim = _with_ally(locked, Vector2(7.5, 10.5))
	sim.ally.order = "collect"
	_run(sim, 4.0)
	check(sim.ally.pick == -1 and sim.crates[0].items == null and sim.ally.pos.distance_to(sim.player.pos) < 3.0, "잠긴 방의 상자는 포기하고 곁에 있음")
	_give(sim, "key_office")
	sim.player.pos = Vector2(9.4, 10.5)
	sim.ally.pos = Vector2(7.9, 10.5)
	sim.loadout.backpack = sim.loadout.backpack.filter(func(s): return s.id != "key_office")
	Interact.use_door(sim, 0)
	check(sim.doors[0].open and _in_kit(sim, "key_office") == 0, "곁의 동료가 가진 열쇠로 연다")
	_run(sim, 8.0)
	_run(sim, Ally.RETRY)
	check(sim.crates[0].items == [], "문이 열리면 잠시 뒤 다시 살펴보고 주움")

	# 맡긴 탄과 약도 필요할 때 건넨다. 제가 쏠 한 탄창은 남긴다
	sim = _with_ally(_room_layout(20, 16), Vector2(8.5, 8.5))
	sim.ally.gifts = {"ammo": 0, "med": 0}
	_give(sim, "ammo_9mm", 60)
	_give(sim, "medkit")
	sim.loadout.backpack = []
	sim.player.mag.primary = 0
	sim.player.hp = 40.0
	_run(sim, 5.0)
	check(Inventory.count(sim.loadout.backpack, "medkit") == 1 and sim.player.mag.primary + Inventory.count(sim.loadout.backpack, "ammo_9mm") == 24 and _in_kit(sim, "ammo_9mm") == 36, "맡긴 약과 탄을 건넴: %s" % [sim.loadout.backpack])


## 0.55 정산: 함께 탈출하면 창고로, 두고 오거나 내가 쓰러지면 잃는다
func _test_ally_settle_055() -> void:
	for c in [["extracted", false, 2], ["extracted", true, 0], ["died", false, 0]]:
		var p := SaveCodec.new_profile(db)
		p.credits = 5000
		p.ally.id = "scout"
		p.stash = [Inventory.new_stack(db.items, "ammo_556", 10)]
		var out := RaidRules.deploy(p, db, "factory")
		var sim = RaidSim.new(db, "factory", out.loadout, 1, _room_layout(20, 16))
		sim.loadout.backpack = []
		sim.ally.pos = sim.player.pos + Vector2(1, 0)
		sim.ally.kit.equipment.armor = Inventory.new_stack(db.items, "vest_plate", 1)
		sim.ally.kit.backpack = [Inventory.new_stack(db.items, "ammo_556", 30)]
		if c[1]:
			Ally.hurt(sim, 999.0)
		if c[0] == "died":
			sim.abandon()
		else:
			sim.player.pos = sim.center(sim.layout.extracts[0])
			_run(sim, float(sim.map_def.extract_hold_sec) + 0.5)
		check(sim.outcome == c[0] and sim.loadout.ally_loot.size() == c[2], "%s: 짐 %s" % [c, sim.loadout.ally_loot])
		var done: Dictionary = RaidRules.settle(out.profile, db, sim.outcome, sim.loadout).profile
		check(Inventory.count(done.stash, "ammo_556") == (40 if c[2] else 10) and Inventory.count(done.stash, "vest_plate") == c[2] / 2 and Inventory.count(done.stash, "smg_v9") == 0, "%s: 창고 %s" % [c, done.stash])
		check(done.stash.size() == 1 + c[2] / 2, "같은 탄은 합쳐짐")
		var sum := HideoutLogic.raid_summary(p, done, db, sim.loadout.ally_loot)
		check((["vest_plate", 1] in sum.gained) == (c[2] > 0) and sum.delta_value == (int(db.items.vest_plate.price) + 30 * int(db.items.ammo_556.price) if c[2] else 0), "결과 화면의 획득에 더함: %s" % [sum.gained])
	# 창고가 가득이어도 잃지 않고, 비울 때까지 더 넣지 못한다
	var full := SaveCodec.new_profile(db)
	full.raid = {"map_id": "factory", "ally_rest": 1}
	full.stash = range(Loadout.capacity(full, db, "stash")).map(func(_i): return Inventory.new_stack(db.items, "fuel_can", 1))
	full = RaidRules.settle(full, db, "extracted", {"equipment": full.equipment, "backpack": [Inventory.new_stack(db.items, "bandage", 1)], "pouch": [], "ally_rest": 0, "ally_loot": [Inventory.new_stack(db.items, "vest_plate", 1)]}).profile
	check(full.stash.size() == 61 and SaveCodec.decode(SaveCodec.encode(full), db).profile.stash.size() == 61, "가득 찬 창고에도 들어오고 저장됨")
	check(not Loadout.move(full, db, "backpack", 0, "stash").ok and Shop.sell(full, db, 60).ok and Loadout.sort(full, db, "stash", []).ok, "넘친 동안은 넣지 못하고 팔 수는 있음")


## 0.55 창: 가방은 왼쪽, 소프카는 오른쪽. 끌어 놓기, 두 번 누르기, 귀속품, 멀 때, 20:9와 16:9
func _test_ally_window_055() -> void:
	var L := _room_layout(60, 40)
	L.spawn = Vector2i(30, 20)
	L.extracts = [Vector2i(5, 5)]
	L.map = db.maps.factory
	var lo := _raid_loadout()
	lo.ally = "scout"
	lo.backpack.append_array([Inventory.new_stack(db.items, "rifle_m7", 1), Inventory.new_stack(db.items, "ammo_762", 60)])
	var raid := Raid.new()
	root.add_child(raid)
	raid.start(db, "factory", lo, load("res://skins/player.png"), 1, {}, L)
	raid.set_process(false)
	raid.set_physics_process(false)
	var sim = raid.sim
	var hud = raid.hud
	for i in 20:
		raid._physics_process(1.0 / 60.0)
	_touch(hud, 5, hud._ally.get_global_rect().get_center(), true)
	_touch(hud, 5, hud._ally.get_global_rect().get_center(), false)
	await process_frame
	var w = hud.window
	var cell := func(at: Dictionary) -> Button:
		for c in w.page.find_children("*", "Button", true, false):
			if "at" in c and c.at == at and not c.is_queued_for_deletion():
				return c
		return null
	var has := func(text: String) -> bool: return w.page.find_children("*", "Label", true, false).any(func(l): return l.text == text)
	check(w.is_open and sim.trade and has.call("소프카") and has.call("0.0 / 25kg") and sim.ally.order == "follow", "동료 판을 누르면 창이 열리고 명령은 그대로")
	var mine: Rect2 = cell.call({"src": "backpack", "index": 0}).get_global_rect()
	var hers: Rect2 = cell.call({"src": "mate_slot", "slot": "primary"}).get_global_rect()
	check(mine.end.x < 640.0 and hers.position.x > 640.0, "가방은 왼쪽, 소프카는 오른쪽")
	check(w.page.find_children("*", "Button", true, false).all(func(b): return root.get_visible_rect().encloses(b.get_global_rect())), "모든 칸이 화면 안")
	check(w.page.find_children("*", "Label", true, false).filter(func(l): return l.text == "귀속").size() == 6, "귀속품 여섯: 총, 헬멧, 조끼, 배낭, 탄, 약")
	check(cell.call({"src": "mate_slot", "slot": "armor"}).disabled and cell.call({"src": "mate_slot", "slot": "armor"})._get_drag_data(Vector2.ZERO) == null, "귀속품은 끌 수 없음")
	check(not HideoutLogic.SLOT_NAMES.drone in w.page.find_children("*", "Label", true, false).filter(func(l): return l.global_position.x > 640.0).map(func(l): return l.text), "드론 칸은 없음")

	# 두 번 누르면 소프카에게, 탄까지 주면 바꿔 들고, 끌어서 도로 가져온다
	var at := {"src": "backpack", "index": 2}
	cell.call(at).double_tapped.emit()
	check(_in_kit(sim, "rifle_m7") == 1, "두 번 누르면 소프카에게")
	w.pick({"src": "backpack", "index": 2})
	var give := _find_button(w, "소프카에게")
	check(give != null, "고르면 '소프카에게' 버튼")
	give.pressed.emit()
	check(sim.ally.kit.equipment.primary.id == "rifle_m7" and cell.call({"src": "mate_slot", "slot": "primary"}).stack.id == "rifle_m7", "탄을 주면 스스로 바꿔 들고 화면도 바뀜")
	var gun: Button = cell.call({"src": "mate_slot", "slot": "primary"})
	cell.call({"src": "backpack", "index": sim.loadout.backpack.size()})._drop_data(Vector2.ZERO, {"src": "mate_slot", "slot": "primary"})
	check(sim.ally.kit.equipment.primary == null and Inventory.count(sim.loadout.backpack, "rifle_m7") == 1, "끌어서 도로 가져옴")
	at = {"src": "backpack", "index": sim.loadout.backpack.size() - 1}
	cell.call({"src": "mate_slot", "slot": "secondary"})._drop_data(Vector2.ZERO, at)
	check(sim.ally.kit.equipment.secondary.id == "rifle_m7", "장비 칸에 끌어 놓으면 그 칸에")
	w.pick({"src": "mate_slot", "slot": "secondary"})
	check(_find_button(w, "배낭으로") != null and w.page.find_children("*", "ScrollContainer", true, false).is_empty(), "소프카의 총은 상세와 배낭으로만")
	sim.ally.kit.backpack.append(Inventory.new_stack(db.items, "helmet_heavy", 1))
	w.pick({"src": "mate", "index": sim.ally.kit.backpack.size() - 1})
	_find_button(w, "소프카 헬멧 장착").pressed.emit()
	check(sim.ally.kit.equipment.helmet.id == "helmet_heavy", "버튼으로 입히기")

	sim.ally.kit.equipment.bag = Inventory.new_stack(db.items, "bag_large", 1)
	raid._open_bag()
	await process_frame
	check(AllyBag.slots(sim) == 24 and w.page.find_children("*", "Button", true, false).all(func(b): return root.get_visible_rect().encloses(b.get_global_rect())), "대형 배낭을 줘도 모든 칸이 화면 안")

	# 멀어지면 흐려지고 옮길 수 없다. 가까워지면 다시 그린다
	sim.ally.order = "hold"
	sim.ally.pos = sim.player.pos + Vector2(8, 0)
	sim.ally.post = sim.ally.pos
	raid._physics_process(1.0 / 60.0)
	await process_frame
	check(has.call("소프카 · 멀리 있음"), "멀어지면 창이 알림")
	cell.call({"src": "backpack", "index": 0}).double_tapped.emit()
	check(has.call("⚠ 손이 닿지 않습니다"), "멀면 이유를 보여 줌")
	w.close()
	check(not sim.trade and not w.is_open, "닫으면 끝")
	# 상자를 열면 오른쪽은 전리품이고, 곁에 있으면 '소프카에게'
	sim.ally.pos = sim.player.pos + Vector2(1.5, 0)
	sim.crates.append({"pos": sim.player.pos, "table": "", "items": [Inventory.new_stack(db.items, "gold_watch", 1)], "search_sec": 0.0, "body": false})
	sim.opened = sim.crates.size() - 1
	raid._open_bag()
	check(has.call("전리품 (1)") and not has.call("소프카"), "상자를 열면 오른쪽은 전리품")
	w.pick({"src": "loot", "index": 0})
	_find_button(w, "소프카에게").pressed.emit()
	check(_in_kit(sim, "gold_watch") == 1 and sim.crates[-1].items.is_empty(), "전리품을 바로 소프카에게")
	raid.free()


## 빠르기가 1초에 바뀐 양(m/s)과 걷다가 멈춘 횟수: 버벅이면 커진다
func _rough(speeds: Array, fps: float) -> Array:
	var sum := 0.0
	var stops := 0
	for i in range(1, speeds.size()):
		sum += absf(speeds[i] - speeds[i - 1])
		stops += int(speeds[i] < 0.1 and speeds[i - 1] >= 0.1)
	return [sum / (speeds.size() / fps), stops]


## 0.55.1 내가 천천히 걸을 때 따라오는 동료와 다가오는 적, 줄지어 걷는 적이 멈췄다 가기를 되풀이하지 않는다
func _test_smooth_steps_0551() -> void:
	var dt := 1.0 / 60.0
	var L := _room_layout(70, 40)
	for who in ["동료", "약탈자"]:
		var sim = _with_ally(L, Vector2(8.5, 12.5)) if who == "동료" else RaidSim.new(db, "factory", _raid_loadout(), 1, L)
		sim.player.pos = Vector2(8.5, 12.5)
		if who == "약탈자":
			sim.diff = sim.diff.duplicate()
			sim.diff.enemy_damage = 0.0
			sim.enemies = [_idle_enemy(Vector2(7.0, 12.5), Vector2.RIGHT)]
			sim.enemies[0].state = "attack"
		var e: Dictionary = sim.ally if who == "동료" else sim.enemies[0]
		for way in [0.0, 0.4]:  # 칸을 따라 곧게, 비스듬히
			var v := []
			for i in 60 * 5:
				sim.tick(dt, {"move": Vector2.from_angle(way + 0.1 * sin(i * 0.4)) * 0.4})  # 손끝의 떨림
				v.append(e.vel.length())
			var r := _rough(v.slice(90), 60.0)
			check(r[0] < 1.5 and r[1] == 0 and absf(v[-1] - 2.0) < 0.2, "%s: 걷는 나를 같은 빠르기로 따라옴 (떨림 %.1f, 멈춤 %d, %.2fm/s)" % [who, r[0], r[1], v[-1]])
		_run(sim, 2.0)
		check(not e.moving and e.vel == Vector2.ZERO, "%s: 내가 서면 멈춤" % who)

	# 순찰하는 둘이 바싹 붙어 걸어도 뒤쪽이 섰다 가지 않는다
	var sim = RaidSim.new(db, "factory", _raid_loadout(), 1, L)
	sim.player.pos = Vector2(60, 35)
	sim.enemies = [_idle_enemy(Vector2(8.5, 6.5), Vector2.RIGHT), _idle_enemy(Vector2(7.8, 6.5), Vector2.RIGHT)]
	for e in sim.enemies:
		e.path = [Vector2(40.5, 6.5)]
	var tail := []
	for i in 60 * 6:
		sim.tick(dt, {})
		tail.append(sim.enemies[1].vel.length())
	var r := _rough(tail.slice(60), 60.0)
	check(r[0] < 0.5 and r[1] == 0 and sim.enemies[1].pos.x > 17.0, "뒤따르는 적도 고르게 걸음 (떨림 %.1f, 멈춤 %d, %.1f)" % [r[0], r[1], sim.enemies[1].pos.x])


## 표적이 선 빈 마당 (사격 시험용 고정 지도): T 바닥, 2·3 그 층 높이의 받침
func _range_field() -> Dictionary:
	var rows := ["..................", "..............T...", ".....T............", "..........T.......", "......2...........", "..3............2..",
		".....T......T.....", "..................", "..................", ".E......P.........", ".................."]
	var out := {"size": Vector2i(18, 11), "walls": PackedByteArray(), "spawn": Vector2i(8, 9), "extracts": [Vector2i(1, 9)], "crates": [], "enemies": [], "map": BaseMap.MAP}
	out.walls.resize(18 * 11)
	for i in 18 * 11:
		var ch: String = rows[i / 18][i % 18]
		if ch in ["T", "2", "3"]:
			out.enemies.append({"id": "target_dummy", "cell": Vector2i(i % 18, i / 18), "perch": maxi(int(ch) - 1, 0)})
	return out


## 거점의 at에서 지도의 way 쪽으로 스틱을 밀고 n tick
func _base_go(base: Base, at: Vector2, way: Vector2, n: int) -> void:
	var stick: TouchControls.Stick = base.hud.controls.stick
	base.sim.player.pos = at
	_touch(base.hud, 0, stick.home, true)
	stick.drag(stick.home + way.rotated(Base.CAMERA_YAW) * TouchControls.STICK_RADIUS)
	for i in n:
		base._physics_process(1.0 / 60.0)
	_touch(base.hud, 0, stick.home, false)


## 0.60 거점: 평면도의 방과 크기, 가운데 문과 대칭, 계단, 시설, 걷기·달리기, 사격장, 동료
func _test_base_060() -> void:
	var L := BaseMap.build(db)
	var room := func(id: String) -> Rect2: return Rect2(BaseMap._rect(db.base.rooms.filter(func(r): return r.id == id)[0].areas[0]))
	var hall: Rect2 = room.call("hall")
	check(hall.size.x >= 12 and hall.size.y >= 12 and room.call("storage").size == Vector2(9, 8), "메인 홀 12×12 이상, 창고 9×8")
	check(db.base.rooms.all(func(r): return r.id == "gate" or r.id.begins_with("way_") or r.areas.all(func(a): return a[2] >= 3 and a[3] >= 3)), "다른 방 3×3 이상 (통로는 폭 2)")
	check(["유저 방", "사격장", "팀원 방", "창고", "지하실 계단"] == db.base.rooms.slice(0, 5).map(func(r): return r.name), "1~5번 방")
	for k in [["storage", "way_storage"], ["crew", "way_crew"], ["quarters", "way_quarters"], ["range", "way_range"], ["armory", "way_range"], ["hall", "way_quarters"], ["hall", "gate"]]:
		var a: Vector2 = room.call(k[0]).get_center()
		var b: Vector2 = room.call(k[1]).get_center()
		check(a.x == b.x or a.y == b.y, "%s의 문은 벽 한가운데 (%s, %s)" % [k[0], a, b])
	check(room.call("storage").get_center().y == Rect2(25, 10, 5, 8).get_center().y and room.call("basement").get_center().y == 14.0
			and room.call("crew").get_center().y == room.call("range").get_center().y and room.call("crew").size.y == room.call("range").size.y, "창고와 지하실, 팀원 방과 사격장이 마주 봄")
	for s in db.base.stations:  # 방 벽의 한가운데 (홀은 문 사이 벽의 한가운데)
		var at := Rect2(BaseMap._rect(s.area)).get_center()
		var c: Vector2 = Rect2(BaseMap._rect(BaseMap.room_at(db.base, L, at).areas[0])).get_center()
		check(s.page in ["quests", "trader", "facilities"] or at.x == c.x or at.y == c.y, "%s: 벽 한가운데" % s.name)
	var pages: Array = L.stations.map(func(s): return s.page)
	check(pages.size() == DataValidator.BASE_PAGES.size() + 1 and DataValidator.BASE_PAGES.all(func(p): return p in pages) and BaseMap.unreachable(L).is_empty(), "시설과 계단이 모두 있고 닿을 수 있음")
	var side := func(x: int, y: int, dir: Vector2i) -> int: return Grid.side(L.walls, L.size, Vector2i(x, y), dir)
	check(side.call(24, 25, Vector2i.RIGHT) == Grid.WALL and side.call(24, 27, Vector2i.RIGHT) == Grid.OPEN and side.call(24, 14, Vector2i.RIGHT) == Grid.OPEN and side.call(16, 14, Vector2i.UP) == Grid.OPEN
			and side.call(50, 27, Vector2i.RIGHT) == Grid.WALL and side.call(18, 44, Vector2i.DOWN) == Grid.WALL and side.call(0, 12, Vector2i.LEFT) == Grid.WALL, "방 사이의 벽, 트인 곳, 바깥벽")
	check(Grid.at(L.walls, L.size, Vector2i(9, 20)) == Grid.WALL and [Vector2i(13, 10), Vector2i(14, 10), Vector2i(17, 43), Vector2i(18, 44)].all(func(c): return Grid.at(L.walls, L.size, c) == Grid.COVER), "방 밖은 빈 곳, 시설 칸은 모두 막힘")
	var high := func(x: float, y: float) -> float: return MapGen.height(L, 0, Vector2(x, y))
	check(absf(high.call(18, 0.5) - Grid.STORY) < 0.01 and high.call(18, 5.0) == 0.0 and high.call(18, 3.0) > 0.0 and high.call(18, 3.0) < high.call(18, 2.0), "출격 계단은 북쪽으로 한 층 올라감")
	check(absf(high.call(33.5, 14.0) + Grid.STORY) < 0.01 and high.call(29.5, 14.0) == 0.0 and high.call(31.0, 14.0) < 0.0, "지하실 계단은 동쪽으로 한 층 내려감")

	var profile := _raid_loadout().merged({"facilities": {}, "quick": []})
	var was := profile.duplicate(true)
	var base := Base.new()
	root.add_child(base)
	base.build(db, load("res://skins/player.png"), {}, profile)
	base.set_process(false)
	base.set_physics_process(false)
	var sim = base.sim
	var p: Dictionary = sim.player
	var con = base.hud.controls
	var opened := []
	base.station_opened.connect(func(page: String): opened.append(page))
	for k in [[0.4, 2.0, "걷기"], [0.8, 4.0, "달리기"], [1.0, 6.0, "전력질주"]]:
		_base_go(base, Vector2(13, 23), Vector2(k[0], 0), 60)
		check(absf(p.pos.distance_to(Vector2(13, 23)) - k[1]) < 0.15, "거점에서 %s %.1fm/s" % [k[2], p.pos.distance_to(Vector2(13, 23))])
	check(p.stamina < float(db.rules.player.stamina), "거점의 전력질주도 스태미나를 씀")
	_base_go(base, Vector2(23, 23), Vector2(0.8, 0), 60)
	check(p.pos.x < 25.0 and p.pos.x > 24.4, "벽에 막힘")
	_base_go(base, Vector2(29, 14), Vector2(0.8, 0), 90)
	check(p.pos.x > 33.0 and base.hud.place == "지하실 계단" and not con.pads.interact.enabled, "지하실 계단 끝의 문은 아직 잠김")

	for s in sim.stations.filter(func(s): return s.page != ""):
		opened.clear()
		var at: Vector2 = s.pos if s.page == "deploy" else s.pos.move_toward(Rect2(BaseMap._rect(BaseMap.room_at(db.base, L, s.pos).areas[0])).get_center(), 1.6)
		_base_go(base, at, Vector2.ZERO, 2)
		check(con.pads.interact.enabled and con.pads.interact.text == s.name, "%s 앞: 버튼 '%s'" % [s.name, con.pads.interact.text])
		for down in [true, false]:
			_touch(base.hud, 1, con.pads.interact.get_global_rect().get_center(), down)
			base._physics_process(1.0 / 60.0)
		check(opened == [s.page], "%s: 화면 %s" % [s.name, opened])
	_base_go(base, Vector2(18, 21), Vector2.ZERO, 2)
	check(not con.pads.interact.enabled, "홀 가운데에는 쓸 것이 없음")

	# 사격장 밖에서는 걷기와 상호작용만
	check(con.pads.keys().filter(func(id): return con.pads[id].visible and con.pads[id].position.x > 0.0) == ["interact"] and not con.aim_stick.visible, "거점의 버튼은 상호작용 하나")
	check(con.target_at(con.aim_stick.home) == "" and p.slot == "" and base.hud.place == "메인 홀" and base.hud._time.text == "메인 홀", "조준도 무기도 없고 방 이름이 보임")
	_base_go(base, Vector2(31, 27), Vector2(0.8, 0), 60)
	check(base.hud.place == "사격장" and not base.hud.calm and con.aim_stick.visible and con.pads.fire.visible, "사격장에 들어서면 레이드의 조작키")
	var gun: Dictionary = sim.defs.primary.weapon
	check(p.slot == "primary" and p.mag.primary == int(gun.mag_size) and Inventory.count(sim.loadout.backpack, gun.ammo) >= int(db.items[gun.ammo].max_stack), "지금 장비의 사본과 공짜 탄")
	check(sim.enemies.map(func(e): return e.perch).count(0) == 5 and sim.enemies.map(func(e): return e.perch).max() == 2, "표적: 바닥 5, 높은 곳은 3층까지")
	var t: Dictionary = sim.enemies[0]
	var t0: Vector2 = t.pos
	p.pos = t0 - Vector2(6, 0)
	for i in 90:
		sim.tick(1.0 / 60.0, {"aim": Vector2.RIGHT, "fire": true})
	check(t.hp < t.hp_max and t.pos == t0 and t.state == "patrol" and p.hp == float(db.rules.player.hp), "표적이 맞음. 움직이지도 쏘지도 않음")
	p.hp = 50.0
	_base_go(base, Vector2(34, 27), Vector2(-0.8, 0), 60)
	check(base.hud.calm and p.slot == "" and p.hp == float(db.rules.player.hp) and t.hp == t.hp_max and sim.loadout.backpack.is_empty(), "나가면 무기를 놓고 표적과 체력이 처음으로")
	check(profile == was, "사격장은 프로필을 바꾸지 않음")

	# 소프카: 안 골랐으면 숙소에 서 있고 말을 걸면 동료 화면, 골랐으면 따라다닌다
	base._process(1.0 / 60.0)
	check(sim.enemies.all(func(e): return e.seen) and not base._ground_fog.visible and base._blocks.mat.get_shader_parameter("darkness") in [null, 0.0], "거점은 시야각 없이 모두 보임")
	check(sim.ally.is_empty() and sim.npcs.size() == 1 and BaseMap.room_at(db.base, L, sim.npcs[0].pos).name == "팀원 방", "안 골랐으면 팀원 방에")
	opened.clear()
	_base_go(base, sim.npcs[0].pos + Vector2(1.0, 0), Vector2.ZERO, 2)
	sim.tick(1.0 / 60.0, {"interact": true})
	check(sim.events.any(func(e): return e.type == "talk"), "소프카에게 말을 걸 수 있음")
	base._talk(0)
	check(opened == ["ally"], "말을 걸면 동료 화면")
	base.active = false
	check(not base.hud.visible and not base.is_physics_processing(), "시설 화면이 뜨면 거점이 멈춤")
	base.free()

	base = Base.new()
	root.add_child(base)
	base.build(db, load("res://skins/player.png"), {}, profile, "scout", {"pos": Vector2(18.2, 14.4), "facing": Vector2.LEFT, "stamina": 40.0})
	base.set_process(false)
	base.set_physics_process(false)
	sim = base.sim
	p = sim.player
	con = base.hud.controls
	check(p.pos == Vector2(18.2, 14.4) and p.facing == Vector2.LEFT and p.stamina == 40.0 and sim.npcs.is_empty() and not sim.ally.is_empty(), "다시 지어도 선 자리 그대로, 고른 동료는 곁에")
	_base_go(base, p.pos, Vector2(0, -0.8), 210)
	check(base.hud.place == "출격 통로" and p.pos.y < 4.0 and sim.ally.pos.distance_to(p.pos) < 4.0, "출격 통로로 따라옴: %.1fm" % sim.ally.pos.distance_to(p.pos))
	check(not base.hud._ally.visible, "사격장 밖에는 동료 판이 없음")
	_base_go(base, Vector2(31, 27), Vector2(0.8, 0), 60)
	sim.ally.pos = p.pos + Vector2(-1.5, 0)
	var told := 0
	for i in 240:
		sim.tick(1.0 / 60.0, {"aim": (sim.enemies[0].pos - p.pos).normalized(), "fire": i % 20 < 10})
		told += sim.events.filter(func(e): return e.type == "spotted" or e.type == "shot" and e.by == Gunplay.ALLY).size()
	check(told == 0 and base.hud._ally.visible, "소프카는 표적을 쏘지도 알리지도 않음")
	base.free()


## 0.61: 도면대로 세운 보급 기지. 건물과 나무는 늘 같고, 1층은 어디든 걸어서 닿으며, 위층은 겉만 있다
func _test_site_061() -> void:
	var map: Dictionary = db.maps.depot
	var first := {}
	for seed in [1, 2]:
		var rng := RandomNumberGenerator.new()
		rng.seed = seed
		var L := SiteMap.build(db.sites.depot, map, rng)
		check(MapGen.all_reachable(L) and L.extracts.size() == 3 and not L.spawn in L.extracts, "보급 기지 시드 %d: 상자·적·탈출 지점에 모두 걸어서 닿음" % seed)
		check(L.enemies.size() >= 15 and L.enemies.all(func(e): return e.cell.distance_to(L.spawn) >= float(map.spawn_safe_radius)) and L.crates.size() >= int(map.crate_count[0]) * 0.9, "시드 %d: 적 %d, 상자 %d" % [seed, L.enemies.size(), L.crates.size()])
		if first.is_empty():
			first = L
		else:
			check(L.scenery.trees == first.scenery.trees and L.buildings.map(func(b): return b.rect) == first.buildings.map(func(b): return b.rect), "건물과 나무의 자리는 시드가 달라도 같음")
			check(range(L.walls.size()).all(func(i): return L.walls[i] & 3 != Grid.WALL or first.walls[i] & 3 == Grid.WALL), "벽과 선반의 자리도 같음")
	# 층마다 빈 칸 모두, 옥상과 지하도까지: 목표로 삼아 닿는지 본다 (계단실의 반 층은 위아래층의 것이라 뺀다)
	var cells := []
	for b in first.buildings:
		for f in b.floors:
			cells.append_array(range(b.rect.get_area()).map(func(i): return b.rect.position + Vector2i(i % b.rect.size.x, i / b.rect.size.x + f * first.rows)).filter(func(c): return not MapGen.in_well(b, c - Vector2i(0, f * first.rows))))
	for k in first.under.depth:
		var wells := MapGen.wells(first.under, -1 - k)
		for r in first.under.digs[k]:
			cells.append_array(range(r.get_area()).map(func(i): return r.position + Vector2i(i % r.size.x, i / r.size.x)).filter(func(c): return not wells.any(func(s): return Rect2i(s.at, MapGen.WELL).has_point(c))).map(func(c): return c + MapGen.origin(first.size, first.rows, -1 - k)))
	cells = cells.filter(func(c): return Grid.at(first.walls, first.size, c) == Grid.OPEN)
	check(cells.size() > 10000 and MapGen.all_reachable(first.merged({"crates": cells.map(func(c): return {"cell": c})}, true)), "모든 층의 모든 방, 옥상, 지하도, 벙커에 걸어서 닿음 (%d칸)" % cells.size())
	check(first.buildings.filter(MapGen.has_deck).all(func(b): return not float(b.floors) in b.plan.reduce(func(a, q): return a + q.floors, [])), "옥상에는 계단과 난간뿐")
	check(first.doors.all(func(d): return [d.cell, d.cell + d.dir].all(func(c): return not Grid.is_wall(first.walls, first.size, c))), "문 앞은 막히지 않음")
	var tables: Array = first.crates.map(func(c): return c.table)
	check(["crate_common", "crate_tool", "crate_tech", "crate_gear"].all(func(t): return t in tables), "방의 쓰임대로 다른 상자")
	check(first.buildings.all(func(b): return b.kind == "hatch" or mini(b.rect.size.x, b.rect.size.y) >= (8 if b.name == "관문 초소" else 12)), "지하도 입구와 2×2칸 초소를 뺀 건물은 모두 3×3칸(12m) 이상")
	var windows := 0
	var bad := []
	for b in first.buildings:
		for f in b.floors:
			for dir in MapGen.SIDES:
				var row := MapGen.face(b.rect, dir)
				for k in row.size():
					var c: Vector2i = row[k] + Vector2i(0, f * first.rows)
					var kind := Grid.side(first.walls, first.size, c, dir)
					windows += int(kind == Grid.WINDOW)
					if kind == Grid.WINDOW and (not k % MapGen.BAY in [1, 2] or MapGen.on_deck(b, f) and not first.buildings.any(func(o): return o.rect.has_point(row[k] + dir))) \
							or kind == Grid.OPEN and (k in [0, row.size() - 1] or f > 0 and Grid.is_wall(first.walls, first.size, c + dir)) \
							or kind == Grid.COVER and not MapGen.on_deck(b, f):
						bad.append([b.name, f, dir, k])
	check(windows > 300 and bad.is_empty(), "창은 4m마다 가운데 두 칸(옥상 쪽으로는 더 높은 이웃만), 출입구는 모서리에서 떨어져, 위층은 이웃 건물로만 트이고, 난간은 옥상에만 %s" % [bad.slice(0, 3)])
	var ammo: Dictionary = first.buildings.filter(func(b): return b.get("blind", false))[0]
	check(MapGen.SIDES.all(func(d): return MapGen.face(ammo.rect, d).all(func(c): return Grid.side(first.walls, first.size, c, d) != Grid.WINDOW)), "탄약고에는 창이 없음")
	var gaps := func(b: Dictionary, dir: Vector2i) -> Array:
		return range(b.rect.size.x).filter(func(k): return Grid.side(first.walls, first.size, MapGen.face(b.rect, dir)[k], dir) == Grid.OPEN)
	var food: Dictionary = first.buildings.filter(func(b): return b.name == "식량 창고")[0]
	var open: Array = gaps.call(food, Vector2i.UP)
	check(open == [10, 11, 12, 13] and gaps.call(food, Vector2i.DOWN) == open, "식량 창고 앞뒤의 출입구는 벽 한가운데 %s" % [open])
	var line := SiteMap.smooth([[0, 0], [10, 0], [10, 10]])
	check(line[0] == Vector2.ZERO and line[-1] == Vector2(10, 10) and not Vector2(10, 0) in line and range(1, line.size() - 1).all(func(i): return absf(angle_difference((line[i] - line[i - 1]).angle(), (line[i + 1] - line[i]).angle())) < 0.5), "꺾인 길을 둥글게")


## 작은 도면: 2층 옥상 집(20, 8), ∧자 지붕 집(44, 8), 지하도
func _small_site() -> Dictionary:
	var hall := [{"side": "S", "count": 1.0, "width": 2.0}]
	return SiteMap.build({"size": [64.0, 64.0], "exits": [[4.0, 4.0], [60.0, 4.0], [4.0, 60.0], [60.0, 60.0]], "roads": [], "rails": [], "paths": [[[0.0, 40.0], [64.0, 40.0]]], "lawns": [], "groves": [], "yards": [],
		"helipads": [], "tanks": [], "chimneys": [], "towers": [[58.0, 30.0]], "stands": [],
		"buildings": [{"name": "옥상 집", "at": [20.0, 8.0], "parts": [{"area": [0.0, 0.0, 12.0, 12.0], "floors": 2.0, "roof": "deck", "doors": hall, "stairs": [[0.0, 0.0]], "plan": [{"floors": [1.0, 2.0]}, {"floors": [3.0], "rooms": [{"name": "물탱크실", "area": [8.0, 0.0, 4.0, 4.0], "doors": [{"side": "S", "count": 1.0, "width": 1.0}]}]}]}]},
			{"name": "∧ 집", "at": [44.0, 8.0], "parts": [{"area": [0.0, 0.0, 8.0, 16.0], "floors": 1.0, "roof": "gable", "doors": hall, "plan": [{"floors": [1.0]}]}]}],
		"under": {"hatches": [[42.0, 40.0]], "stairs": [], "levels": [{"halls": [[40.0, 45.0, 20.0, 4.0]], "breaker": [50.0, 45.0], "bunkers": [], "rooms": [{"name": "방공호", "area": [48.0, 49.0, 8.0, 8.0], "doors": [{"side": "N", "count": 1.0, "width": 2.0}], "loot": "crate_common"}]}]}},
		db.maps.depot.merged({"enemy_per_1000_cells": [0.0, 0.0], "cover": [0, 0], "grass": [0, 0]}, true), RandomNumberGenerator.new())


## 0.61: 걸어 다니는 옥상, ∧자 지붕, 지하도
func _test_roofs_061() -> void:
	var L := _small_site()
	var lo := _raid_loadout()
	lo.equipment.drone = Inventory.new_stack(db.items, "drone_scout", 1)
	var sim = RaidSim.new(db, "depot", lo, 1, L)
	sim.enemies = []
	var home: Dictionary = L.buildings[0]
	var cabin: Dictionary = L.buildings[1]
	check(home.floors == 3 and MapGen.covered(home) == 2 and L.size.y == 64 * 4 and sim.under_row == 64 * 3, "옥상은 지붕 덮인 층 위의 한 층, 지하는 맨 끝")
	var deck := Vector2(0, 128)
	var edge := Vector2(26.5, 19.4) + deck
	var way := func(to: Vector2) -> bool: return not sim.astar.get_id_path(sim.point_id(Vector2i(26, 30)), sim.point_id(Vector2i(to))).is_empty()
	check(way.call(edge) and way.call(Vector2(52, 53 + 192)), "계단으로 옥상과 지하도에 감")
	# 옥상에서 내려다보기: 난간에 붙어야 땅이 보이고, 바로 아래층은 안 보이고, 하늘은 트였다
	var foe := Vector2(26.5, 30.5)
	check(Heights.sight(sim, edge, foe) and Heights.sight(sim, foe, edge) and not Heights.sight(sim, Vector2(26.5, 10.5) + deck, foe), "난간에서만 땅이 보임")
	check(not Heights.sight(sim, edge, Vector2(27.5, 14.5) + Vector2(0, 64)), "옥상 바닥이 아래층을 가림")
	check(Heights.ray(sim, Vector2(26, 14), 7.2, Vector2.RIGHT, 0.5, 30.0) == 30.0 and Heights.ray(sim, Vector2(26, 14), 4.2, Vector2.RIGHT, 1.0, 30.0) < 3.0, "옥상 위로는 하늘, 2층 위로는 천장")
	var up: float = (6.0 + Heights.CHEST - 0.5 - Heights.CHEST) / 10.5  # 난간 높이로 드는 총알
	check(Heights.ray(sim, foe, Heights.CHEST, Vector2.UP, up, 13.0) == 13.0 and Heights.ray(sim, foe, Heights.CHEST, Vector2.UP, up, 13.0, 2.0) < 10.6, "낮게 난 총알은 난간에 막힘")
	sim.player.pos = edge
	sim.player.facing = Vector2.DOWN
	sim.enemies = [_idle_enemy(foe, Vector2.DOWN)]
	_run(sim, 2.0, {"aim": Vector2.DOWN, "fire": true})
	check(sim.enemies[0].hp < 80.0, "옥상에서 쏘아 땅의 적을 맞힘")
	sim.enemies = []
	# 던지기: 난간을 넘기면 땅으로, 옥상 안에서는 옥상에
	sim.player.pos = edge
	sim.player.facing = Vector2.DOWN
	var far := Throwables.spot(sim, "throw_frag", 1.0)
	check(sim.floor_of(far.pos) == 0 and far.pos.y > 22.0, "난간 너머 땅으로 던짐 %s" % far.pos)
	sim.player.pos = Vector2(30.5, 18.5) + deck
	sim.player.facing = Vector2.UP
	var near := Throwables.spot(sim, "throw_frag", 0.0)
	check(sim.floor_of(near.pos) == 2 and absf(near.y) < 0.05 and not near.way[-1].roof, "옥상 바닥에 떨어짐 %s %.2f" % [near.pos, near.y])
	# 드론: 옥상에서 띄우고 옥상으로 돌아온다. ∧자 지붕은 용마루까지 넘는다
	check(Drone.outdoors(sim), "옥상은 바깥")
	sim.player.pos = Vector2(28.5, 14.5) + deck
	sim.tick(0.05, {"drone": true})
	_run(sim, 1.0, {"climb": 1.0})
	check(sim.drone.story == -1 and sim.drone.alt > 8.0, "옥상 위로 날아오름 %.1f" % sim.drone.alt)
	_run(sim, 2.2, {"move": Vector2.RIGHT, "climb": -1.0})
	var over: float = Drone.over_roof(1)
	check(cabin.rect.has_point(Vector2i(sim.drone.pos)) and sim.drone.alt >= over + MapGen.pitch(cabin, sim.drone.pos) - 0.01, "∧자 지붕의 기울기를 따라 넘음 %s %.2f" % [sim.drone.pos, sim.drone.alt])
	sim.tick(0.05, {"drone": true})
	_run(sim, 8.0)
	check(sim.drone.is_empty(), "옥상의 나에게 돌아옴 %s" % [sim.drone])
	check(is_equal_approx(MapGen.pitch(cabin, Vector2(48, 12)), 1.4) and is_equal_approx(MapGen.pitch(cabin, Vector2(46, 12)), 0.7) and MapGen.pitch(cabin, Vector2(44, 12)) == 0.0 and MapGen.pitch(home, Vector2(26, 14)) == 0.0, "용마루는 긴 쪽을 따라")
	var post := {"rect": Rect2i(40, 40, 8, 8), "roof": "pyramid", "floors": 1}
	check(is_equal_approx(MapGen.pitch(post, Vector2(44, 44)), 2.8) and is_equal_approx(MapGen.pitch(post, Vector2(46, 43)), 1.4) and is_equal_approx(MapGen.pitch(post, Vector2(43, 46)), 1.4) and MapGen.pitch(post, Vector2(40, 44)) == 0.0, "피라미드 지붕은 가운데가 가장 높음")
	var blocks := RaidBlocks.new()
	root.add_child(blocks)
	blocks.setup(L, sim.doors, sim.lifts)
	var roof: Array = blocks._houses.map(func(h): return h.layers[-1].multimesh)
	check(roof[0].instance_count == 2 and roof[1].mesh is PrismMesh and blocks._houses[0].layers.size() == 4, "옥상에는 계단탑과 옥탑방의 지붕만, ∧자 지붕은 세모 기둥")
	blocks.free()


## 0.61: 큰 맵에서도 시야 그림이 나를 따라오고, 먼 적은 쉰다
func _test_big_raid_061() -> void:
	var raid := Raid.new()
	root.add_child(raid)
	raid.start(db, "depot", _raid_loadout(), load("res://skins/player.png"), 1, {})
	raid.set_physics_process(false)
	raid.set_process(false)
	var sim = raid.sim
	var half: float = Raid.MASK_M / 2.0
	var ok := true
	for at in [Vector2(120, 72), Vector2(127, 77), Vector2(142, 77), Vector2(3.5, 53.5), Vector2(236, 148)]:
		sim.player.pos = at
		raid._process(0.03)
		var c: Vector2 = raid._mask_at
		var edge := Vector2(sim.layout.size.x, sim.rows)
		var rest: Vector2 = (at - c - Vector2(half, half)).abs()  # 지도 끝에서는 밀려도 된다: 그 너머에는 볼 것이 없다
		ok = ok and c == c.round() and raid._blocks.mat.get_shader_parameter("corner") == c and Rect2(Vector2.ZERO, edge).encloses(Rect2(c, Vector2(half, half) * 2.0)) \
				and (rest.x <= Raid.MASK_SLACK or c.x in [0.0, edge.x - half * 2.0]) and (rest.y <= Raid.MASK_SLACK or c.y in [0.0, edge.y - half * 2.0])
	check(ok, "시야 그림이 늘 내 둘레를 덮음")
	var drones: Array = db.items.values().filter(func(it): return it.has("drone")).map(func(it): return it.drone)
	var best: float = maxf(float(db.rules.vision.range), drones.map(func(d): return float(d.vision)).max()) * db.conditions.values().map(func(c): return float(c.vision)).max()
	check(half - Raid.MASK_SLACK >= best, "시야 그림이 시야 거리(%.0fm)보다 넓음" % best)
	check(drones.all(func(d): return EnemyAI.ASLEEP >= d.signal + d.vision) and EnemyAI.ASLEEP > float(db.rules.noise.shot), "적이 쉬는 거리는 드론으로도 못 보는 거리")
	raid.queue_free()
	var L := _room_layout(100, 12)
	var walks := func(far: float) -> bool:
		var s = RaidSim.new(db, "factory", _raid_loadout(), 1, L)
		s.player.pos = Vector2(4.5, 6.5)
		s.enemies = [_idle_enemy(Vector2(4.5 + far, 6.5), Vector2.RIGHT)]
		s.enemies[0].wait_t = 0.0
		_run(s, 3.0)
		return s.enemies[0].pos != Vector2(4.5 + far, 6.5)
	check(walks.call(EnemyAI.ASLEEP - 10.0) and not walks.call(EnemyAI.ASLEEP + 5.0), "70m 안의 적은 순찰하고 더 먼 적은 쉼")


func _test_site_data_061() -> void:
	for case in [
		[func(d): d.maps.depot.site = "nowhere", "maps/depot: site 'nowhere' 없음"],
		[func(d): d.maps.depot.erase("site"), "maps/depot: site가 없으면"],
		[func(d): d.maps.factory.erase("large"), "maps/factory: site가 없으면 [\"large\"]가 있어야 함"],
		[func(d): d.sites.depot.buildings[6].parts[0].area = [0.0, 0.0, 18.0, 44.0], "'차량 정비고'의 가로와 세로는 4의 배수"],
		[func(d): d.sites.depot.buildings[7].at = [262.0, 150.0], "'교육대 생활관'이 지도를 벗어나거나"],
		[func(d): d.sites.depot.buildings[8].at = [147.0, 114.0], "'취사대 생활관'이 지도를 벗어나거나 다른 건물과 겹침"],
		[func(d): d.sites.depot.buildings[7].parts[0].doors[0].side = "동", "'교육관'의 doors.side는"],
		[func(d): d.sites.depot.buildings[0].parts[0].doors[0].count = 11.0, "'식량 창고'의 N쪽 출입구가 벽보다 넓음"],
		[func(d): d.sites.depot.buildings[7].parts[0].doors[0].at = 19.0, "'교육관'의 N쪽 출입구의 at은 count가 1이고 벽 안일 때만"],
		[func(d): d.sites.depot.buildings[2].parts[0].high = 6.0, "'보급 사무실'의 high(벽의 높이)는 floors 이상이고 옥상이 없을 때만"],
		[func(d): d.sites.depot.buildings[7].parts[0].erase("stairs"), "'교육관'은 위층이나 옥상이 있는데 stairs가 없음"],
		[func(d): d.sites.depot.buildings[7].parts[0].plan[0].rooms[-1].area = [14.0, 0.0, 6.0, 6.0], "'교육관'의 방 '%s'이 건물을 벗어나거나 다른 방·계단과 겹침" % db.sites.depot.buildings[7].parts[0].plan[0].rooms[-1].name],
		[func(d): d.sites.depot.buildings[7].parts[0].plan[0].rooms[1].loot = "gold", "'교육관': loot 'gold' 없음"],
		[func(d): d.sites.depot.buildings[7].parts[0].plan[1].floors = [1.0], "'교육관'의 plan은 1~5층을 한 번씩"],
		[func(d): d.sites.depot.buildings[7].parts[0].roof = "dome", "'교육관'의 roof는 deck, gable, pyramid 중 하나"],
		[func(d): d.sites.depot.buildings[7].parts[0].floor = "wood", "'교육관'의 floor는 바닥재("],
		[func(d): d.sites.depot.under.hatches[0] = [22.0, 24.0], "지하 1층의 계단 (22, 24) 아래(y = 29)에서 시작하는 복도가 없음"],
		[func(d): d.sites.depot.under.levels[0].rooms.append({"name": "저장실", "area": [70.0, 50.0, 8.0, 8.0], "doors": [], "loot": "crate_common"}), "지하 1층의 방 '저장실'이 지도를 벗어나거나 다른 방·복도·계단과 겹침"],
		[func(d): d.sites.depot.under.stairs[0].at[0] = 70.0, "계단 (70, 44) 위에 건물 1층의 빈자리(4×5칸)가 없음"],
		[func(d): d.sites.depot.under.stairs[0].top = 1.0, "의 계단 (68, 44)은 top < deep"],
		[func(d): d.sites.depot.under.levels[1].tables[0] = [118.0, 53.0, 3.0, 1.0], "지하 2층의 계단 (118, 48) 앞을 적재물이 막음"],
		[func(d): d.sites.depot.under.stairs[-1].deep = 4.0, "은 top < deep, deep은 지하 층수까지"],
		[func(d): d.sites.depot.under.levels[1].bunkers[0].area[1] = 160.0, "지하 2층의 '식량 비축고'이 지도를 벗어나거나"],
		[func(d): d.sites.depot.under.levels[1].bunkers[1].plan.rooms[2].area = [0.0, 0.0, 6.0, 8.0], "지하 2층의 '지휘소'의 방 '%s'이 건물을 벗어나거나 다른 방·계단과 겹침" % db.sites.depot.under.levels[1].bunkers[1].plan.rooms[2].name],
		[func(d): d.sites.depot.fences[0] = [[4.0, 4.0]], "sites/depot: 담은 지도 안의 점 2개 이상"],
		[func(d): d.sites.depot.fences[0][0] = [300.0, 4.0], "sites/depot: 담은 지도 안의 점 2개 이상"],
		[func(d): d.sites.depot.exits = [[4.0, 101.0]], "sites/depot: exits는 지도 안에 4곳 이상"],
		[func(d): d.sites.depot.roads[0].points = [[1.0, 1.0]], "길과 철길은 점이 2개 이상"],
		[func(d): d.sites.depot.buildings[2].parts[0].floors = 9.0, "drone.alt_max는 depot의 가장 높은 지붕을"],
	]:
		var bad: Dictionary = db.duplicate(true)
		case[0].call(bad)
		check(case[1] in _errs(bad), "도면 검사: %s\n   → %s" % [case[1], _errs(bad).left(200)])


## 0.62: 건물 1층의 계단으로 지하 3층까지 이어지는 벙커
func _test_bunkers_062() -> void:
	var hall := [{"side": "S", "count": 1.0, "width": 2.0}]
	var site: Dictionary = db.sites.depot.duplicate(true)
	site.merge({"size": [64.0, 64.0], "exits": [[4.0, 4.0], [60.0, 4.0], [4.0, 60.0], [60.0, 60.0]], "roads": [], "rails": [], "paths": [], "fences": [], "lawns": [], "groves": [], "yards": [], "helipads": [], "tanks": [], "chimneys": [], "towers": [], "stands": [],
		"buildings": [{"name": "창고", "at": [20.0, 8.0], "parts": [{"area": [0.0, 0.0, 12.0, 12.0], "floors": 1.0, "doors": hall, "plan": [{"floors": [1.0]}]}]}],
		"under": {"hatches": [[40.0, 19.0]], "stairs": [{"at": [20.0, 8.0], "top": 0.0, "deep": 3.0}, {"at": [40.0, 32.0], "top": 1.0, "deep": 2.0}], "levels": [  # 둘째 계단은 지하 1층과 2층만 잇는다
			{"halls": [[20.0, 24.0, 24.0, 4.0], [44.0, 24.0, 4.0, 17.0], [40.0, 37.0, 4.0, 4.0]], "breaker": [30.0, 24.0], "rooms": [], "bunkers": [{"name": "벙커", "area": [20.0, 8.0, 16.0, 16.0], "doors": hall, "plan": {}}]},
			{"halls": [[36.0, 37.0, 8.0, 4.0]], "breaker": [36.0, 37.0], "rooms": [], "bunkers": [{"name": "벙커", "area": [20.0, 8.0, 16.0, 16.0], "doors": [], "plan": {}}]},
			{"halls": [], "breaker": [21.0, 8.0], "rooms": [], "bunkers": [{"name": "벙커", "area": [20.0, 8.0, 16.0, 16.0], "doors": [], "plan": {"loot": "crate_arms", "rooms": [{"name": "금고", "area": [8.0, 8.0, 8.0, 8.0], "doors": [{"side": "W", "count": 1.0, "width": 1.0}], "loot": "crate_arms"}]}}]}]}}, true)
	var L := SiteMap.build(site, db.maps.depot.merged({"enemy_per_1000_cells": [0.0, 0.0], "cover": [0, 0], "grass": [0, 0]}, true), RandomNumberGenerator.new())
	check(L.size.y == 64 * 4 and L.under.depth == 3 and L.crates.any(func(c): return c.table == "crate_arms" and c.cell.y / 64 == 1), "지상 한 층과 지하 세 층, 맨 아래층에도 상자")
	var sim = RaidSim.new(db, "depot", _raid_loadout(), 1, L)
	sim.enemies = []
	var blocks := RaidBlocks.new()
	root.add_child(blocks)
	blocks.setup(L, sim.doors, sim.lifts)
	var p := Vector2(20, 8)
	sim.player.pos = p + Vector2(3, 5.5)
	var jump := 0.0
	var drop := 0.0
	var seen := []
	for goal in [-1, -2, -3, -2, -1, 0]:
		var down: bool = goal < sim.floor_of(sim.player.pos)
		for leg in [[Vector2.RIGHT if down else Vector2.LEFT, 0.6], [Vector2.UP, 2.4], [Vector2.LEFT if down else Vector2.RIGHT, 0.6], [Vector2.DOWN, 1.4]]:
			for i in int(leg[1] * 30.0):
				var was: Vector2 = sim.flat(sim.player.pos)
				var high: float = blocks.height(sim.player.pos)
				var side: float = p.x + (3.0 if leg[0] == Vector2.RIGHT else 1.0)
				sim.tick(1.0 / 30.0, {"move": leg[0] if leg[0].x == 0.0 or (side - sim.player.pos.x) * leg[0].x > 0.0 else Vector2.ZERO})
				jump = maxf(jump, was.distance_to(sim.flat(sim.player.pos)))
				drop = maxf(drop, absf(high - blocks.height(sim.player.pos)))
		for i in 20:
			blocks.update(0.05, sim.flat(sim.player.pos), goal, 28.0, {})
		seen.append(sim.floor_of(sim.player.pos) == goal and is_equal_approx(blocks.height(sim.player.pos), goal * RaidBlocks.STORY) and range(3).all(func(k): return blocks._cellars[k].node.visible == (goal == -1 - k)))
	check(seen == [true, true, true, true, true, true] and jump < 0.21 and drop < 0.38, "지하 3층까지 걸어서 오르내리고, 내가 있는 층만 그림 %s %.2f %.2f" % [seen, jump, drop])
	blocks.free()

	# 층마다 바닥이 소리를 막고, 길 안내는 이 층에서 오르는 계단만 가리킨다
	var deep := func(k: int) -> Vector2: return p + Vector2(6.5, 6.5) + Vector2(MapGen.origin(L.size, L.rows, k))
	check(range(-3, 1).all(func(a): return range(-3, 1).all(func(b): return sim.apart(deep.call(a), deep.call(b)) == (a != b))), "지하는 층마다 소리가 나뉨")
	var foe := _idle_enemy(deep.call(-2) + Vector2(0, 2), Vector2.UP)
	sim.enemies = [foe]
	EnemyAI.hear(sim, deep.call(-3))
	check(foe.state == "patrol", "아래층의 총소리는 안 들림")
	EnemyAI.hear(sim, deep.call(-2))
	check(foe.state == "search", "같은 층은 들림")
	sim.enemies = []
	sim.player.pos = Vector2(40.5, 25.5) + Vector2(MapGen.origin(L.size, L.rows, -1))
	check(sim.hud().extract_vec.is_equal_approx(Vector2(41, 24) - Vector2(40.5, 25.5)), "지하 1층에서는 가까운 지하도 입구 %s" % sim.hud().extract_vec)
	sim.player.pos = Vector2(34.5, 22.5) + Vector2(MapGen.origin(L.size, L.rows, -2))
	check(sim.hud().extract_vec.is_equal_approx(p + Vector2(1, 5) - Vector2(34.5, 22.5)), "지하 2층에서는 벙커의 계단 %s" % sim.hud().extract_vec)
	# 0.64: 두 층만 잇는 계단. 그 위의 땅은 그대로이고, 그 층에서는 바닥이 계단실만 뚫려 아래로만 이어진다
	var q := Vector2i(40, 32)
	check(Grid.at(L.walls, L.size, q) == Grid.OPEN and MapGen.height(L, 0, Vector2(q) + Vector2(3, 1)) == 0.0 and MapGen.wells(L.under, 0).size() == 2 and MapGen.wells(L.under, -1).size() == 3, "지하 1·2층 계단 위의 땅에는 계단이 없음")
	sim.player.pos = Vector2(37.5, 39.5) + Vector2(MapGen.origin(L.size, L.rows, -2))
	check(sim.hud().extract_vec.is_equal_approx(Vector2(q) + Vector2(1, 5) - Vector2(37.5, 39.5)), "이어진 계단으로 안내 %s" % sim.hud().extract_vec)
	check(sim.floor_of(EnemyAI.route(sim, sim.player.pos, Vector2(30.5, 26.5) + Vector2(MapGen.origin(L.size, L.rows, -1)))[-1]) == -1 and EnemyAI.route(sim, sim.player.pos, deep.call(-2)).any(func(c): return sim.floor_of(c) == -1), "지하 2층의 두 구역은 지하 1층으로만 이어짐")
	sim.player.pos = Vector2(q) + Vector2(3, 5.5) + Vector2(MapGen.origin(L.size, L.rows, -1))
	for leg in [[Vector2.UP, 2.4], [Vector2.LEFT, 0.6], [Vector2.DOWN, 1.4]]:
		for i in int(leg[1] * 30.0):
			sim.tick(1.0 / 30.0, {"move": leg[0] if leg[0].x == 0.0 or sim.player.pos.x > q.x + 1.0 else Vector2.ZERO})
	check(sim.floor_of(sim.player.pos) == -2 and MapGen.height(L, -2, sim.flat(sim.player.pos)) == -2.0 * Grid.STORY, "지하 1층에서 2층으로 걸어 내려감 %s" % sim.player.pos)


## 0.63: 한 층이지만 벽이 두 층 높이인 창고, 카메라를 가리는 높은 건물, 많은 문
func _test_halls_063() -> void:
	var site: Dictionary = db.sites.depot.duplicate(true)
	var tower := {"area": [0.0, 0.0, 12.0, 12.0], "floors": 5.0, "roof": "deck", "stairs": [[0.0, 0.0]], "doors": [{"side": "S", "count": 1.0, "width": 2.0, "at": 7.0}], "plan": [{"floors": [1.0, 2.0, 3.0, 4.0, 5.0]}]}
	site.merge({"size": [64.0, 64.0], "exits": [[4.0, 4.0], [60.0, 4.0], [4.0, 60.0], [60.0, 60.0]], "roads": [], "rails": [], "paths": [], "fences": [], "lawns": [], "groves": [], "yards": [], "helipads": [], "tanks": [], "chimneys": [], "towers": [], "stands": [],
		"buildings": [{"name": "높은 창고", "at": [8.0, 24.0], "parts": [{"area": [0.0, 0.0, 16.0, 12.0], "floors": 1.0, "high": 2.0, "roof": "gable", "doors": [{"side": "E", "count": 1.0, "width": 4.0}], "plan": [{"floors": [1.0]}]}]},
			{"name": "5층 건물", "at": [40.0, 24.0], "parts": [tower]}]}, true)
	site.erase("under")
	var L := SiteMap.build(site, db.maps.depot.merged({"enemy_per_1000_cells": [0.0, 0.0], "cover": [0, 0], "grass": [0, 0], "crate_count": [0, 0]}, true), RandomNumberGenerator.new())
	var sim = RaidSim.new(db, "depot", _raid_loadout(), 1, L)
	sim.enemies = []
	var hall: Dictionary = L.buildings[0]
	check(hall.floors == 1 and hall.stairs.is_empty() and MapGen.covered(hall) == 2 and MapGen.tall(hall) == 2, "높은 창고는 한 층, 벽은 두 층")
	check(MapGen.SIDES.all(func(d): return MapGen.face(hall.rect, d).all(func(c): return Grid.side(L.walls, L.size, c + Vector2i(0, 64), d) != Grid.WINDOW)), "위쪽 벽에는 창이 없음")
	var south := range(12).filter(func(k): return Grid.side(L.walls, L.size, Vector2i(40 + k, 35), Vector2i.DOWN) == Grid.OPEN)
	check(south == [7, 8], "at은 출입구의 첫 칸 %s" % [south])
	# 총알과 던진 것: 안에서는 가운데 높이에 바닥이 없고 지붕에서 막힌다. 밖에서는 위쪽 벽이 막는다
	var mid := Vector2(12.5, 30.5)
	check(is_equal_approx(1.0 + Heights.ray(sim, mid, 1.0, Vector2.RIGHT, 1.0, 8.0), 2.0 * Grid.STORY), "안에서 올려 쏘면 두 층 높이의 지붕에서 막힘")
	check(Heights.ray(sim, Vector2(4.5, 30.5), 4.5, Vector2.RIGHT, 0.0, 10.0) < 4.0 and Heights.ray(sim, Vector2(4.5, 30.5), 6.5, Vector2.RIGHT, 0.0, 3.6) == 3.6, "밖에서는 4.5m 높이도 벽")
	# 높은 층의 적은 내가 마주 쏠 수 있는 층에서만 창밖으로 쏜다
	sim.player.pos = Vector2(46.5, 44.5)
	var shoots := range(1, 5).map(func(f):
		sim.enemies = [_idle_enemy(Vector2(46.5, 34.5 + 64 * f), Vector2.DOWN)]
		sim.enemies[0].merge({"id": "rifleman", "state": "attack", "last_known": sim.player.pos}, true)
		Squad.update(sim, 0.03)
		return sim.enemies[0].window)
	check(shoots == [true, true, false, false], "3층까지만 창밖으로 쏨 %s" % [shoots])
	sim.enemies = []

	# 화면: 창고는 안에 들어가면 지붕과 앞쪽 위 벽이 걷힌다. 닫힌 높은 건물은 나와 카메라 사이에 설 때만 위층이 걷히고 판이 덮는다
	var blocks := RaidBlocks.new()
	root.add_child(blocks)
	blocks.setup(L, sim.doors, sim.lifts)
	var shed: Dictionary = blocks._houses[0]
	blocks.update(1.0, mid, 0, RaidBlocks.NEAR, {})
	check(shed.layers.map(func(l): return l.visible) == [true, false, false], "창고 안: 위 벽과 지붕이 걷힘")
	var tall: Dictionary = blocks._houses[1]
	var look := func(at: Vector2) -> Array:  # 게임과 같은 자리의 카메라로 한참 본 뒤
		var focus := Vector3(at.x, 0, at.y)
		for i in 40:
			blocks.update(0.05, at, 0, RaidBlocks.NEAR, {}, -1, [], focus + Raid.CAMERA_OFFSET.rotated(Vector3.UP, Raid.CAMERA_YAW), focus)
		return tall.layers.map(func(l): return l.visible)
	check(look.call(Vector2(46, 48)) == [true, true, true, true, true, true, true] and not tall.lid.visible, "건물 앞(남쪽)에서는 그대로 다 보임")
	var cut: Array = look.call(Vector2(45, 15.5))
	check(cut[0] and not cut[-1] and tall.lid.visible and not tall.open and is_equal_approx(tall.lid.position.y, cut.count(true) * RaidBlocks.STORY), "건물 뒤(북쪽)에서는 위층이 걷히고 판이 덮음 %s" % [cut])
	check(look.call(Vector2(46, 50))[-1] and not tall.lid.visible, "비켜나면 다시 섬")
	blocks.free()

	# 이어 붙인 건물은 한쪽에만 들어가도 함께 열린다
	var big = RaidSim.new(db, "depot", _raid_loadout(), 1)
	var whole := RaidBlocks.new()
	root.add_child(whole)
	whole.setup(big.layout, big.doors, big.lifts)
	var part := func(name: String) -> Dictionary: return whole._houses[big.layout.buildings.find_custom(func(b): return b.name == name)]
	var bay: Rect2 = part.call("정비고").rect
	whole.update(1.0, Vector2(bay.position.x + 6, bay.end.y - 4), 0, RaidBlocks.NEAR, {})
	check(["정비고", "세차장", "수송대 사무실", "차체 수리동"].all(func(n): return part.call(n).open) and whole._houses.filter(func(h): return h.open).size() == 4, "정비고 끝에 있어도 이어진 세차장까지 네 동이 함께 열림")
	whole.free()

	# 문이 수백 개 있어도 둘레의 문만 바로 찾는다
	check(big.doors.size() > 300 and range(0, big.doors.size(), 7).all(func(i): return is_same(Interact.door_at(big, big.doors[i].cell, big.doors[i].dir), big.doors[i]) and is_same(Interact.door_at(big, big.doors[i].cell + big.doors[i].dir, -big.doors[i].dir), big.doors[i])), "문 %d개를 양쪽에서 찾음" % big.doors.size())
	# 갈 수 없는 칸이 길 지도에 남으면, 적이 그리로 가려고 온 지도를 뒤지다 화면이 멈칫한다
	var got := {big.point_id(big.layout.spawn): true}
	var todo: Array = got.keys()
	while not todo.is_empty():
		for n in big.astar.get_point_connections(todo.pop_back()):
			if not got.has(n):
				got[n] = true
				todo.append(n)
	var lost: Array = big.posts.filter(func(p): return not got.has(big.point_id(Grid.cell_of(p))))
	for w in big.stairs:
		for i in w.floors * MapGen.WELL.x * MapGen.WELL.y:
			var c := Vector2i(w.rect.position) + Vector2i(i % MapGen.WELL.x, i / MapGen.WELL.x % MapGen.WELL.y + i / (MapGen.WELL.x * MapGen.WELL.y) * big.rows)
			if big.astar.has_point(big.point_id(c)) and not got.has(big.point_id(c)):
				lost.append(c)
	check(lost.is_empty() and got.size() == big.astar.get_point_count(), "순찰 자리와 계단실은 물론 길 지도의 모든 칸에 걸어서 닿음 %s (%d/%d)" % [lost.slice(0, 5), got.size(), big.astar.get_point_count()])
	big.enemies = []
	big.crates = []
	var hits := range(0, big.doors.size(), 97).map(func(i):
		big.player.pos = big.doors[i].pos + Vector2(big.doors[i].dir) * 0.7
		return Interact.target(big).door == i)
	check(hits.count(true) >= hits.size() * 0.9, "문 앞에 서면 그 문을 고름 (%d/%d)" % [hits.count(true), hits.size()])
	var stories: Dictionary = {}
	for b in db.sites.depot.buildings:
		stories[b.name] = b.parts.map(func(p): return int(p.floors)).max()
	check(stories["차량 정비고"] == 6 and ["보급 사무실", "교육대 생활관", "취사대 생활관", "기지 본부"].all(func(n): return stories[n] == 5) and stories["차고·부대 클럽"] == 3, "표시한 층수대로 %s" % stories)
	check(["식량 창고", "피복 창고", "부속품 창고", "공구 창고", "통신 장비 창고"].all(func(n): return db.sites.depot.buildings.any(func(b): return b.name == n and b.parts.all(func(p): return p.floors == 1 and p.high == 2))), "보급 창고는 모두 한 층에 두 층 높이의 벽")
	var under: Dictionary = db.sites.depot.under
	check(under.levels.size() == 2 and under.stairs.all(func(s): return s.deep == s.top + 1.0) and under.levels.all(func(l): return l.halls.size() > 0 and l.rooms.size() >= 5 and l.bunkers.size() >= 2 and l.bunkers.all(func(b): return b.plan.rooms.size() >= 6)), "지하는 층마다 그 층만의 통로와 방, 계단은 두 층만 이음")
	var spots := []
	for l in under.levels:
		spots.append(l.bunkers.map(func(b): return b.area))
	check(not spots[1].any(func(a): return a in spots[0]), "바로 위층과 같은 자리의 시설은 없음")


## 0.62: 사선으로 그리는 담. 막는 것은 담을 따라가는 칸의 변이다
func _test_fences_062() -> void:
	var size := Vector2i(20, 20)
	var flood := func(lines: Array) -> bool:  # 북쪽 끝에서 남쪽 끝으로 새는지
		var walls := PackedByteArray()
		walls.resize(size.x * size.y)
		for l in lines:
			for s in SiteMap.fence_sides(PackedVector2Array(l)):
				Grid.put_side(walls, size, s[0], s[1], Grid.WALL)
		var got := {Vector2i(5, 0): true}
		var todo := [Vector2i(5, 0)]
		while not todo.is_empty():
			var c: Vector2i = todo.pop_back()
			for dir in MapGen.SIDES:
				var n := Grid.walk(walls, size, size.y, c, dir)
				if not got.has(n):
					got[n] = true
					todo.append(n)
		return got.has(Vector2i(5, 19)) or Grid.line_of_sight(walls, size, Vector2(5, 0.5), Vector2(5, 19.5))
	check(not flood.call([[Vector2(0, 4), Vector2(20, 13)]]) and not flood.call([[Vector2(20, 2), Vector2(9, 11), Vector2(0, 11)]]), "기울거나 꺾인 담은 새는 곳이 없음")
	check(flood.call([[Vector2(0, 4), Vector2(10, 8)], [Vector2(12, 9), Vector2(20, 13)]]), "담이 끊긴 관문으로는 지나감")
	var far := 0.0  # 그린 담과 막히는 변이 얼마나 어긋나는지
	for l in db.sites.depot.fences:
		var line := PackedVector2Array(l.map(func(q): return Vector2(q[0], q[1])))
		for s in SiteMap.fence_sides(line):
			var mid := Vector2(s[0]) + (Vector2(0.5, 0.0) if s[1] == Vector2i.UP else Vector2(0.0, 0.5))
			far = maxf(far, range(line.size() - 1).map(func(i): return mid.distance_to(Geometry2D.get_closest_point_to_segment(mid, line[i], line[i + 1]))).min())
	check(far <= 0.6, "막히는 자리는 그린 담에서 0.6m 안 (%.2f)" % far)
	var gates: Array = db.sites.depot.buildings.filter(func(b): return b.name == "관문 초소")
	check(gates.size() == 4 and gates.all(func(g): return g.parts[0].roof == "pyramid" and db.sites.depot.exits.any(func(e): return Vector2(g.at[0] + 4.0, g.at[1] + 4.0).distance_to(Vector2(e[0], e[1])) < 20.0)), "관문 초소 넷은 밖으로 나가는 길목에 있음")


## 0.60 시각과 날씨: 시간대와 날씨 겹치기, 침대, 출격 뒤 흐르는 시간, 저장, 침대 화면
func _test_sky_060() -> void:
	var names := {}
	for h in Weather.DAY:
		names[Weather.band(db, h).id] = names.get(Weather.band(db, h).id, 0) + 1
	check(names == {"night": 9, "dawn": 2, "day": 11, "dusk": 2} and Weather.band(db, 0).id == "night" and Weather.band(db, 7).id == "day", "시간대: %s" % names)
	var c := Weather.condition(db, {"hour": 23, "weather": "fog"})
	check(c.name == "밤 · 안개" and c.vision == 0.5 and c.light == 0.5 and c.dark and not c.rain, "밤안개: 시야는 나쁜 쪽 하나만")
	c = Weather.condition(db, {"hour": 12, "weather": "clear"})
	check(["vision", "enemy_vision", "enemy_hearing", "light"].all(func(k): return c[k] == 1.0) and not c.dark, "맑은 낮은 그대로")
	c = Weather.condition(db, {"hour": 21, "weather": "rain"})
	check(c.dark and c.rain and is_equal_approx(c.enemy_hearing, 0.66), "비 오는 밤: 어둡고 덜 들림")
	var got := {}
	for i in 600:
		var w: String = Weather.at(db, 3, i / 600.0).weather
		got[w] = got.get(w, 0) + 1
	check(absi(got.clear - 300) < 3 and absi(got.rain - 200) < 3 and absi(got.fog - 100) < 3, "날씨가 뽑히는 비율 %s" % got)

	var p := SaveCodec.new_profile(db)
	check(p.sky == {"hour": 8, "weather": "clear"}, "처음은 맑은 아침 8시")
	var r := Weather.sleep(p, db, 22, 0.6)
	check(r.ok and r.profile.sky == {"hour": 22, "weather": "rain"} and p.sky.hour == 8, "22시까지 잠")
	check(not Weather.sleep(p, db, 24, 0.0).ok and not Weather.sleep(p, db, -1, 0.0).ok, "없는 시각은 거부")
	var back: Dictionary = SaveCodec.decode(SaveCodec.encode(r.profile), db).profile
	check(back.sky == r.profile.sky, "저장 왕복")
	for raw in [null, 5, {"hour": "x", "weather": "snow"}, {}]:
		check(Weather.clean(raw, db) == {"hour": 8, "weather": "clear"}, "옛 세이브나 틀린 값은 처음 값: %s" % [raw])
	var out := RaidRules.deploy(r.profile, db, "factory")
	var home: Dictionary = RaidRules.settle(out.profile, db, "died", out.loadout, 0.99).profile
	check(home.sky == {"hour": 2, "weather": "fog"}, "출격에서 돌아오면 4시간 뒤, 날씨는 새로")

	# 침대 화면: 시계판을 돌려 고르고, 바늘이 돈 뒤에 잔다
	var page := SleepPage.new()
	root.add_child(page)
	page.size = Vector2(1200, 560)
	page.show_sky(p, db)
	var slept := []
	page.sleep_pressed.connect(func(h: int): slept.append(h))
	check(page._dial.pick == 20 and page._wake.text == "20:00" and page._now.text == "08:00" and page._now_name.text == "낮 · 맑음", "처음 고른 시각은 반나절 뒤")
	page._dial.size = Vector2(700, 480)
	for k in [[Vector2(0, -100), 12], [Vector2(0, 100), 0], [Vector2(-100, 0), 6], [Vector2(100, 0), 18], [Vector2(5, 5), 18]]:
		var ev := InputEventMouseButton.new()
		ev.pressed = true
		ev.position = page._dial.size / 2.0 + k[0]
		page._dial._gui_input(ev)
		check(page._dial.pick == k[1], "시계판의 %s = %d시" % k)
	page._sleep()
	page._spin.custom_step(SleepPage.SPIN_SEC / 2.0)
	page._pick(3)
	check(slept.is_empty() and page._dial.pick == 18 and page._dial.hour > 9.0 and page._dial.hour < 18.0 and page._go.disabled, "바늘이 도는 동안은 바꾸지 못함: %.1f시" % page._dial.hour)
	page._spin.custom_step(SleepPage.SPIN_SEC)
	check(slept == [18], "다 돌면 잠")
	page.show_sky(p, db)
	page._pick(8)
	page._sleep()
	page._spin.custom_step(SleepPage.SPIN_SEC / 2.0)
	check(absf(page._dial.hour - 20.0) < 0.1, "같은 시각이면 하루를 잠")
	page.hide()
	page.show()
	page.show_sky(p, db)
	check(not page._spin.is_valid() and slept == [18] and page._now.text == "08:00" and not page._go.disabled, "도는 중에 나가면 자지 않은 것")
	page.free()


func test_architecture() -> void:
	var bad := []
	var inner := RegEx.create_from_string("\\b([A-Z]\\w+|sim|game|hud|window|controls|menu)\\._[a-z]\\w*")  # 밑줄로 시작하는 이름은 그 파일 안에서만 쓴다
	for path in ["res://core/", "res://systems/"] + Array(DirAccess.get_directories_at("res://scenes")).map(func(d): return "res://scenes/%s/" % d):
		for f in DirAccess.get_files_at(path):
			if f.ends_with(".gd"):
				for m in inner.search_all(FileAccess.get_file_as_string(path + f)):
					bad.append("%s%s: 남의 내부 함수 %s" % [path.trim_prefix("res://"), f, m.get_string()])
	for f in DirAccess.get_files_at("res://core"):
		if f.ends_with(".gd"):
			var src := FileAccess.get_file_as_string("res://core/" + f)
			for token in ["res://scenes", "res://systems", "Game.", "get_tree(", "FileAccess", "extends Node"]:
				if token in src:
					bad.append("core/%s: %s" % [f, token])
	for f in DirAccess.get_files_at("res://systems"):
		if f.ends_with(".gd") and "res://scenes" in FileAccess.get_file_as_string("res://systems/" + f):
			bad.append("systems/%s: res://scenes" % f)
	for d in DirAccess.get_directories_at("res://scenes"):
		for f in DirAccess.get_files_at("res://scenes/" + d):
			var src := FileAccess.get_file_as_string("res://scenes/%s/%s" % [d, f]) if f.ends_with(".gd") else ""
			if "Game." in src:
				bad.append("scenes/%s/%s: Game 오토로드 직접 사용" % [d, f])
	for f in DirAccess.get_files_at("res://data"):
		if f.ends_with(".json") and "res://" in FileAccess.get_file_as_string("res://data/" + f):
			bad.append("data/%s: 경로" % f)
	check(bad.is_empty(), "아키텍처 규칙: %s" % ", ".join(bad))


func _test_base_015() -> void:
	# 시설: 재료는 창고에서, 효과는 규칙 값을 덮는다
	var p := SaveCodec.new_profile(db)
	check(Loadout.capacity(p, db, "stash") == 60 and Facilities.level(p, "storage") == 0, "창고 기본 60칸")
	p.credits = 3000
	check(not Facilities.upgrade(p, db, "storage").ok, "재료 없으면 시설 업그레이드 불가")
	check(not HideoutLogic.facility_card(p, db, "storage").can, "시설 카드: 재료 부족 표시")
	p.stash.append(Inventory.new_stack(db.items, "copper_wire", 5))
	var r := Facilities.upgrade(p, db, "storage")
	check(r.ok and r.profile.credits == 500 and Inventory.count(r.profile.stash, "copper_wire") == 2, "업그레이드: 크레딧·재료 소모")
	check(Loadout.capacity(r.profile, db, "stash") == 90 and Loadout.capacity(r.profile, db, "pouch") == 2, "창고 90칸, 다른 시설 효과는 그대로")
	var maxed: Dictionary = r.profile.duplicate(true)
	maxed.facilities.storage = 3
	check(Facilities.upgrade(maxed, db, "storage").reason == "최고 레벨" and Loadout.capacity(maxed, db, "stash") == 160, "최고 레벨 160칸")
	var odd := {"facilities": {"storage": 9, "gone": 1}, "quests": {"q_first_haul": {"state": "active", "progress": 99}, "nope": {"state": "active"}, "q_factory_run": {"state": "x"}}}
	var clean: Dictionary = SaveCodec.decode(JSON.stringify(odd), db).profile
	check(clean.facilities == {"storage": 3} and clean.quests == {"q_first_haul": {"state": "active", "progress": 3}}, "세이브 정리: 시설 레벨·의뢰 범위")

	# 의뢰: 수락 -> 진행 -> 보상, 선행 의뢰
	var q := SaveCodec.new_profile(db)
	check(Quests.status(q, db, "q_first_haul") == "available" and Quests.status(q, db, "q_scrappers") == "locked", "선행 의뢰가 안 끝나면 잠김")
	check(not "q_scrappers" in HideoutLogic.quest_list(q, db), "잠긴 의뢰는 목록에 안 보임")
	check(not Quests.claim(q, db, "q_first_haul").ok, "받지 않은 의뢰는 수령 불가")
	check(HideoutLogic.quest_action(q, db, "q_first_haul").label == "의뢰 수락", "수락 버튼")
	q = Quests.accept(q, db, "q_first_haul").profile
	check(not Quests.accept(q, db, "q_first_haul").ok and Quests.status(q, db, "q_first_haul") == "active", "중복 수락 불가")
	q.stash.append(Inventory.new_stack(db.items, "copper_wire", 4))
	check(Quests.status(q, db, "q_first_haul") == "ready" and Quests.ready_count(q, db) == 1, "수집 목표: 창고에 있으면 완료")
	check(HideoutLogic.quest_goal(q, db, "q_first_haul").contains("3 / 3") and HideoutLogic.quest_action(q, db, "q_first_haul").label == "보상 받기", "목표 표시·보상 버튼")
	var credits := int(q.credits)
	r = Quests.claim(q, db, "q_first_haul")
	check(r.ok and Inventory.count(r.profile.stash, "copper_wire") == 1 and Inventory.count(r.profile.stash, "bandage") == 3 + Inventory.count(q.stash, "bandage")
			and r.profile.credits == credits + 800, "보상: 제출물 빠지고 크레딧·물건 들어옴")
	q = r.profile
	check(Quests.status(q, db, "q_first_haul") == "claimed" and Quests.status(q, db, "q_scrappers") == "available", "끝내면 다음 의뢰가 열림")
	q = Quests.accept(Quests.accept(q, db, "q_scrappers").profile, db, "q_factory_run").profile
	q = Quests.on_raid(q, db, {"outcome": "died", "map": "factory", "kills": {"scrapper": 2, "rifleman": 1}}).profile
	check(Quests.progress(q, db, "q_scrappers") == 2 and Quests.progress(q, db, "q_factory_run") == 0, "처치는 죽어도 쌓이고, 생환은 탈출만")
	q = Quests.on_raid(q, db, {"outcome": "extracted", "map": "factory", "kills": {"scrapper": 9}}).profile
	check(Quests.progress(q, db, "q_scrappers") == 5 and Quests.progress(q, db, "q_factory_run") == 1, "진행도는 목표 수에서 멈춤")
	q = Quests.on_raid(q, db, {"outcome": "extracted", "map": "factory", "kills": {}}).profile
	var full: Dictionary = q.duplicate(true)
	full.stash.clear()
	for i in Loadout.capacity(full, db, "stash"):
		full.stash.append(Inventory.new_stack(db.items, "pistol_p12", 1))
	check(Quests.claim(full, db, "q_scrappers").reason == "창고 공간 부족", "창고가 차면 보상 보류")
	r = Quests.claim_all(q, db)
	check(r.ok and r.claimed == 2 and Quests.ready_count(r.profile, db) == 0, "모두 수령")
	check(SaveCodec.decode(SaveCodec.encode(r.profile), db).profile.quests == r.profile.quests, "의뢰 저장 왕복")
	var g := GameState.new()
	g.setup(db, SAVE)
	g.accept_quest("q_factory_run")
	g.deploy("factory")
	g.finish_raid("extracted", {"equipment": g.profile.equipment, "backpack": [], "pouch": []}, {"map": "factory", "kills": {}})
	check(Quests.progress(g.profile, db, "q_factory_run") == 1, "정산과 함께 의뢰 진행 저장")
	g.free()
	DirAccess.remove_absolute(SAVE)

	# 검증기: 새 데이터의 잘못된 참조
	var bad: Dictionary = db.duplicate(true)
	bad.quests.q_first_haul.goal.id = "nothing"
	var errs := _errs(bad)
	check("q_first_haul: goal.id 'nothing'" in errs, "의뢰 데이터 검사")
	bad.facilities.storage.levels[0].effect = {"speed": 2}
	check("모르는 항목 'levels[0].effect.speed'" in _errs(bad), "없는 시설 효과")


## 장착한 주무기만 바꾼 휴대품
func _with_gun(id: String, ammo: String, mods := {}) -> Dictionary:
	var lo := _raid_loadout()
	lo.equipment.primary = Inventory.new_stack(db.items, id, 1)
	if not mods.is_empty():
		lo.equipment.primary.mods = mods
	lo.backpack = [Inventory.new_stack(db.items, ammo, int(db.items[ammo].max_stack))]
	return lo


## 0.16: 탄속, 점사, 슬러그, 새 부착물, 무거운 방어구, 효과만 있는 약, 여러 번 쓰는 약, 수리 키트
func _test_items_016() -> void:
	var speeds: Array = ["pistol_p12", "smg_v9", "rifle_r5", "shotgun_s12"].map(func(id): return int(db.items[id].weapon.bullet_speed))
	check(speeds == [36, 41, 54, 34], "탄속: 권총 36 기준 %s" % [speeds])
	var L := _room_layout(40, 40)

	# 점사: 한 번 눌러도 세 발, 누르고 있으면 묶음 반복, 탄이 떨어지면 묶음도 끝
	var sim = RaidSim.new(db, "factory", _with_gun("rifle_t3", "ammo_556"), 1, L)
	sim.tick(1.0 / 60.0, {"fire": true})
	check(_shots(sim.events.map(func(e): return e.type)) == 1 and _shots(_run(sim, 1.0)) == 2, "점사: 한 번 누르면 버튼을 떼도 세 발")
	var held := _shots(_run(sim, 1.0, {"fire": true}))
	check(held >= 5 and held <= 7, "점사: 누르고 있으면 묶음 반복 (%d발)" % held)
	sim = RaidSim.new(db, "factory", _with_gun("rifle_t3", "ammo_556"), 1, L)
	sim.player.mag.primary = 2
	sim.loadout.backpack = []
	check(_shots(_run(sim, 1.0, {"fire": true})) == 2 and sim.player.burst_left == 0, "점사: 탄이 떨어지면 묶음이 끝남")

	# 슬러그: 여러 알 대신 큰 한 발, 좁고 멀리
	var slug := Combat.with_ammo(db.items.shotgun_s12.weapon, db.items.ammo_12g_slug.ammo)
	check(slug.pellets == 1 and is_equal_approx(slug.damage, 72 * 0.85) and is_equal_approx(slug.range, 14 * 1.8) and slug.spread_deg < 3.0, "슬러그 수치")
	sim = RaidSim.new(db, "factory", _with_gun("shotgun_s12", "ammo_12g_slug"), 1, L)
	var wide: float = Gunplay.aim(RaidSim.new(db, "factory", _with_gun("shotgun_s12", "ammo_12g"), 1, L)).spread_deg
	check(Gunplay.aim(sim).spread_deg < wide * 0.3, "조준선도 장전한 탄을 따름")
	sim.tick(1.0 / 30.0, {"fire": true})
	check(sim.bullets.size() == 1, "슬러그는 한 발만 나감")

	# 부착물: 리볼버는 전술 칸만, 조작감 값, 레이저를 본 적의 의심
	check(Loadout.mod_fits(db, "pistol_r44", "mod_laser") and not Loadout.mod_fits(db, "pistol_r44", "mod_extmag") \
			and Loadout.mod_fits(db, "pistol_p12", "mod_extmag"), "mod_slots: 리볼버에 확장 탄창은 안 맞음")
	var tuned = RaidSim.new(db, "factory", _with_gun("rifle_r5", "ammo_556", {"scope": "mod_dot", "muzzle": "mod_comp", "stock": "mod_stock"}), 1, L)
	var plain = RaidSim.new(db, "factory", _with_gun("rifle_r5", "ammo_556"), 1, L)
	for s in [tuned, plain]:
		_run(s, 0.3, {"aim": Vector2.RIGHT})
	check(tuned.player.focus > plain.player.focus, "점 조준기: 조준이 더 빨리 모임")
	for s in [tuned, plain]:
		s.player.focus = 0.0
		s.player.kick = 1.0
	check(Gunplay.spread_mult(tuned) < Gunplay.spread_mult(plain), "보정기: 반동으로 벌어지는 폭이 작음")
	for s in [tuned, plain]:
		s.tick(1.0 / 30.0, {})
	check(tuned.player.kick < plain.player.kick, "개머리판: 반동이 더 빨리 돌아옴")
	var scoped = RaidSim.new(db, "factory", _with_gun("dmr_l10", "ammo_762", {"scope": "mod_2x"}), 1, L)
	check(Gunplay.aim(scoped).look == 6.0 and Gunplay.aim(plain).look == 0.0, "2배 조준경: 시야 앞당김")
	for laser in [true, false]:
		var lz = RaidSim.new(db, "factory", _with_gun("pistol_p12", "ammo_9mm", {"tactical": "mod_laser"} if laser else {}), 1, _room_layout(20, 20))
		lz.enemies = [_idle_enemy(Vector2(16.5, 12.5), Vector2.UP)]  # 오른쪽 벽에 맺힌 점은 보이고, 왼쪽 끝의 나는 시야 밖
		lz.tick(1.0 / 30.0, {"aim": Vector2.RIGHT})
		check(lz.enemies[0].state == ("search" if laser else "patrol"), "레이저 점을 본 적만 의심 (레이저 %s)" % laser)

	# 방어구: 헬멧은 시야각, 조끼는 속도. 과적 경고는 무게만 본다
	var heavy := _raid_loadout()
	heavy.equipment.helmet = Inventory.new_stack(db.items, "helmet_heavy", 1)
	heavy.equipment.armor = Inventory.new_stack(db.items, "vest_heavy", 1)
	sim = RaidSim.new(db, "factory", heavy, 1, L)
	plain = RaidSim.new(db, "factory", _raid_loadout(), 1, L)
	for s in [sim, plain]:
		s.player.pos = Vector2(20, 20)
		s.player.facing = Vector2.RIGHT
	var side: Vector2 = Vector2(20, 20) + Vector2.from_angle(deg_to_rad(50)) * 8.0
	check(Senses.can_see(plain, side) and not Senses.can_see(sim, side), "강화 헬멧: 시야각이 좁아짐")
	check(is_equal_approx(Loadout.speed_mult(heavy, db), 0.92) and not Loadout.overweight(heavy, db), "방탄판 조끼: 이동 속도 ×0.92, 과적은 아님")
	var hp := _profile_with([])
	hp.equipment = heavy.equipment
	check(not "과적" in "".join(HideoutLogic.deploy_warnings(hp, db)), "무거운 방어구만으로는 과적 경고 없음")

	# 약: 지혈대는 출혈에 먼저, 진통제는 느려졌을 때, 여러 번 쓰는 구급상자
	heavy.backpack = [Inventory.new_stack(db.items, "painkiller", 1), Inventory.new_stack(db.items, "tourniquet", 1), Inventory.new_stack(db.items, "medkit_large", 1)]
	sim = RaidSim.new(db, "factory", heavy, 1, L)
	sim.loadout.quick = ["painkiller", "tourniquet", "medkit_large"]
	check(sim.hud().quick.map(func(q): return q.enabled) == [true, false, false], "다친 데 없으면 진통제만")
	sim.player.bleeding = true
	check(sim.hud().quick[1].enabled, "피를 흘리면 지혈대")
	sim.tick(1.0 / 30.0, {"quick": 1})
	_run(sim, 1.1)
	check(not sim.player.bleeding and Inventory.count(sim.loadout.backpack, "tourniquet") == 0, "지혈대: 1초 만에 출혈 멈춤")
	sim.player.hp = 20.0
	check(sim.hud().quick[2].enabled and sim.hud().quick[2].label == "대형구급 3", "구급상자: 남은 횟수 표시")
	sim.tick(1.0 / 30.0, {"quick": 2})
	_run(sim, 6.1)
	check(sim.player.hp == float(db.rules.player.hp) and sim.loadout.backpack.any(func(s): return s.id == "medkit_large" and s.dur == 2.0), "구급상자는 한 번에 한 회분만")
	sim.player.hp = 20.0
	for s in sim.loadout.backpack:
		if s.id == "medkit_large":
			s.dur = 1.0
	sim.tick(1.0 / 30.0, {"quick": 2})
	_run(sim, 6.1)
	check(Inventory.count(sim.loadout.backpack, "medkit_large") == 0, "마지막 회분을 쓰면 없어짐")
	sim.tick(1.0 / 30.0, {"quick": 0})
	_run(sim, 2.1)
	check(sim.player.numb_t > 25.0 and "진통제" in sim.hud().status and not sim.hud().quick[0].enabled, "진통제 효과 시작")
	var x0: float = sim.player.pos.x
	_run(sim, 1.0, {"move": Vector2.RIGHT})
	check(is_equal_approx(sim.player.pos.x - x0, float(db.rules.player.move_speed)) or sim.player.pos.x - x0 > 3.9, "진통제: 무거운 조끼에도 원래 속도")
	var used := Inventory.new_stack(db.items, "medkit_large", 1)
	var fresh_value := Shop.sell_value(db, used)
	used.dur = 1.0
	check(Shop.sell_value(db, used) == fresh_value / 3, "쓰다 만 구급상자는 남은 횟수만큼만 값을 침")

	for id in ["medkit", "medkit_large"]:
		var lo := _raid_loadout()
		lo.backpack = [Inventory.new_stack(db.items, id, 1)]
		sim = RaidSim.new(db, "factory", lo, 1, L)
		sim.player.hp = 20.0
		sim.loadout.quick = [id, "", ""]
		sim.tick(1.0 / 30.0, {"quick": 0})
		Bag.drop(sim, "backpack", 0)
		_run(sim, 6.5)
		check(sim.player.hp == 20.0 and sim.player.heal_left == 0.0, "%s: 쓰는 중에 버리면 회복 없이 멈춤" % id)

	# 수리 키트: 닳은 장비에만, 최대치까지
	var kp := _profile_with(["kit_weapon", "kit_armor"])
	kp.equipment.primary = Inventory.new_stack(db.items, "pistol_p12", 1)
	kp.equipment.helmet = Inventory.new_stack(db.items, "helmet_light", 1)
	check(not Loadout.use_kit(kp, db, "stash", 0, "primary").ok, "새 총에는 키트를 못 씀")
	kp.equipment.primary.dur = 100.0
	kp.equipment.helmet.dur = 5.0
	check("주무기 고치기 +30" in _labels(HideoutLogic.actions({"src": "stash", "index": 0}, kp, db, "gear", "")), "키트를 고르면 '고치기' 버튼")
	check(not Loadout.use_kit(kp, db, "stash", 0, "helmet").ok, "총 키트로 헬멧은 못 고침")
	var r := Loadout.use_kit(kp, db, "stash", 0, "primary")
	check(r.ok and r.profile.equipment.primary.dur == 120.0 and r.profile.stash.size() == 1, "총 키트: 최대 내구도까지, 키트 하나 소모")
	r = Loadout.use_kit(r.profile, db, "stash", 0, "helmet")
	check(r.ok and r.profile.equipment.helmet.dur == 25.0 and r.profile.stash.is_empty(), "방탄판 패치: 헬멧 +20")

	# 상인 물건도 창고 필터를 따른다
	for suffix in ["", ".bak"]:
		DirAccess.remove_absolute(SAVE + suffix)
	var g := GameState.new()
	g.setup(db, SAVE)
	var h := Hideout.new()
	root.add_child(h)
	h.bind(g, db, null)
	h.page = "trader"
	h.filter_index = 2  # 탄약
	h.refresh()
	check(_find_cell(h, "9mm") != null and _find_cell(h, "P-12") == null, "상인: 탄약 필터면 탄만 보임")
	h.free()
	g.free()
	DirAccess.remove_absolute(SAVE)

	var bad: Dictionary = db.duplicate(true)
	bad.items.mod_dot.mod.slot = "hat"
	bad.items.kit_weapon.tool.repair = "shoes"
	bad.items.rifle_t3.weapon.erase("burst_count")
	bad.items.medkit_large.max_stack = 3
	var errs := _errs(bad)
	check("mod_dot: mod.slot" in errs and "kit_weapon: tool.repair" in errs \
			and "rifle_t3: 점사" in errs and "medkit_large: 장착" in errs, "새 아이템 데이터 검사")


func _set_cell(L: Dictionary, x: int, y: int, kind: int) -> void:
	L.walls[y * L.size.x + x] = kind


## 0.17 지도 칸: 낮은 엄폐물, 잠긴 문, 풀숲
func _test_tiles_017() -> void:
	var L := _room_layout(24, 24)
	for y in range(8, 13):
		_set_cell(L, 12, y, Grid.COVER)
	check(Grid.line_of_sight(L.walls, L.size, Vector2(6, 10.5), Vector2(18, 10.5)), "엄폐물 너머가 보임")
	check(not Grid.line_of_sight(L.walls, L.size, Vector2(6, 10.5), Vector2(18, 10.5), Grid.OVER_COVER), "먼 엄폐물에는 낮게 나는 총알이 막힘")
	check(Grid.line_of_sight(L.walls, L.size, Vector2(11.5, 10.5), Vector2(18, 10.5), Grid.OVER_COVER), "바로 앞 엄폐물은 넘겨 쏨")
	check(Grid.is_wall(L.walls, L.size, Vector2i(12, 10)), "엄폐물은 걸어서 못 지나감")

	# 총알: 엄폐물 뒤에 붙은 나는 막힘없이 쏘고, 날아오는 총알은 cover_block만큼만 막힌다. 거꾸로도 같다. 적은 돌아오지 않고 쏜다
	var sim = RaidSim.new(db, "factory", _raid_loadout(), 1, L)
	sim.player.pos = Vector2(11.5, 10.5)
	sim.player.facing = Vector2.RIGHT
	sim.enemies = [_idle_enemy(Vector2(18.5, 10.5), Vector2.LEFT)]
	sim.enemies[0].hp = 1000.0
	check(Gunplay.aim(sim).enemy == 0, "엄폐물 너머 적을 겨눔")
	var landed := func(from: Vector2, dir: Vector2, by: int) -> float:  # 300발 가운데 맞은 비율
		sim.rng.seed = 7
		sim.enemies[0].id = "target_dummy"  # 움직이지 않는 표적
		var hits := 0
		for i in 300:
			sim.player.hp = 1000.0
			sim.enemies[0].hp = 1000.0
			Gunplay.shoot(sim, from, dir, db.items.dmr_l10.weapon, 0.0, by)
			for k in 60:
				Gunplay.update(sim, 1.0 / 30.0)
				if sim.bullets.is_empty():
					break
			hits += 1 if sim.player.hp < 1000.0 or sim.enemies[0].hp < 1000.0 else 0
		sim.player.hp = float(db.rules.player.hp)
		return hits / 300.0
	var pass_mult: float = 1.0 - float(db.rules.cover_block)
	var got := [landed.call(sim.enemies[0].pos, Vector2.LEFT, 0), landed.call(sim.player.pos, Vector2.RIGHT, -1)]
	check(absf(got[0] - pass_mult) < 0.08 and got[1] == 1.0, "내 앞 엄폐물은 날아오는 총알의 일부만 막고 내 총알은 다 넘김 %s" % [got])
	sim.player.pos = Vector2(8.5, 10.5)
	sim.enemies[0].pos = Vector2(13.5, 10.5)
	got = [landed.call(sim.enemies[0].pos, Vector2.LEFT, 0), landed.call(sim.player.pos, Vector2.RIGHT, -1)]
	check(got[0] == 1.0 and absf(got[1] - pass_mult) < 0.08, "엄폐물 뒤에 붙은 적도 똑같이 지켜짐 %s" % [got])
	sim.player.pos = Vector2(11.5, 10.5)
	sim.enemies = [_idle_enemy(Vector2(18.5, 10.5), Vector2.LEFT)]
	var over := 0
	for i in 45:
		sim.player.hp = float(db.rules.player.hp)
		sim.tick(1.0 / 30.0, {})
		over += 1 if sim.enemies[0].pos.x > 14.0 and sim.events.any(func(ev): return ev.type == "shot") else 0
	check(over >= 2, "적은 엄폐물 뒤의 나를 돌아 들어올 때까지 기다리지 않고 넘겨 쏨 (1.5초에 %d발)" % over)

	# 풀숲: 가만히 있으면 적의 시야 거리가 절반
	L = _room_layout(30, 30)
	_set_cell(L, 5, 10, Grid.GRASS)
	sim = RaidSim.new(db, "factory", _raid_loadout(), 1, L)
	sim.player.pos = Vector2(5.5, 10.5)
	sim.enemies = [_idle_enemy(Vector2(16.5, 10.5), Vector2.LEFT)]  # 11m (약탈자 시야 16m)
	sim.tick(1.0 / 30.0, {})
	check(sim.enemies[0].state == "patrol" and sim.hud().status.begins_with("풀숲"), "풀숲에 가만히 있으면 11m 앞 적도 못 봄")
	_run(sim, 0.6, {"move": Vector2(0.4, 0.0)})
	check(sim.enemies[0].state == "attack" and sim.enemies[0].say == "spot" and sim.enemies[0].say_t > 0.0, "움직이면 들키고 '발견'을 외침")

	# 잠긴 문: 열쇠가 없으면 알림, 있으면 한 번 쓰고 열린다
	L = _room_layout(20, 20)
	for y in 20:
		Grid.put_side(L.walls, L.size, Vector2i(10, y), Vector2i.LEFT, Grid.DOOR if y == 10 else Grid.WALL)
	L.doors = [{"cell": Vector2i(10, 10), "dir": Vector2i.LEFT, "key": "key_office"}]
	sim = RaidSim.new(db, "factory", _raid_loadout(), 1, L)
	sim.player.pos = Vector2(9.4, 10.5)
	sim.player.facing = Vector2.RIGHT
	check(sim.hud().can_interact and sim.hud().door == 0 and not Senses.can_see(sim, Vector2(14.5, 10.5)), "문 앞: 상호작용 켜짐, 너머는 안 보임")
	sim.tick(1.0 / 30.0, {"interact": true})
	check(sim.events.any(func(e): return e.type == "locked" and e.name == "사무실 열쇠") and not sim.doors[0].open, "열쇠가 없으면 필요한 열쇠를 알림")
	sim.tick(1.0 / 30.0, {"interact": true})
	check(not sim.events.any(func(e): return e.type == "locked"), "누르고 있어도 알림은 한 번")
	sim.tick(1.0 / 30.0, {})
	sim.loadout.pouch = [Inventory.new_stack(db.items, "key_office", 1)]
	sim.tick(1.0 / 30.0, {"interact": true})
	check(sim.doors[0].open and sim.loadout.pouch.is_empty() and Senses.can_see(sim, Vector2(14.5, 10.5)) and sim.astar.are_points_connected(sim.point_id(Vector2i(9, 10)), sim.point_id(Vector2i(10, 10))), "열쇠를 쓰면 열리고 너머가 보이며 길이 됨")
	_run(sim, 1.0, {"move": Vector2.RIGHT})
	check(sim.player.pos.x > 11.0, "열린 문으로 지나감")

	# 생성 지도: 잠긴 방 하나, 열쇠 없이는 못 들어가고, 안에 좋은 상자 둘, 적 없음, 엄폐물·풀숲 있음
	for seed in 12:
		var rng := RandomNumberGenerator.new()
		rng.seed = seed
		var m := MapGen.generate(db.maps.factory, rng)
		var good: Array = m.crates.filter(func(c): return c.table == "crate_vault")
		var locked: Array = m.doors.filter(func(d): return d.key != "")
		check(locked.size() == 1 and good.size() == 2 and Grid.side(m.walls, m.size, locked[0].cell, locked[0].dir) == Grid.DOOR, "시드 %d: 잠긴 방" % seed)
		var closed: Dictionary = m.duplicate(true)
		Grid.put_side(closed.walls, m.size, locked[0].cell, locked[0].dir, Grid.WALL)
		closed.crates = good
		check(not MapGen.all_reachable(closed), "시드 %d: 문을 열어야만 들어감" % seed)
		var kinds := [0, 0, 0, 0]
		for i in m.rows * m.size.x:
			kinds[m.walls[i] & 3] += 1
		check(kinds[Grid.COVER] >= 25 and kinds[Grid.GRASS] >= 80, "시드 %d: 엄폐물 %d칸, 풀숲 %d칸" % [seed, kinds[Grid.COVER], kinds[Grid.GRASS]])


## 0.17 투척물, 시간·날씨, 적 외침, 취소
func _test_raid_017() -> void:
	var L := _room_layout(30, 30)
	var lo := _raid_loadout()
	lo.backpack.append(Inventory.new_stack(db.items, "throw_frag", 2))
	var sim = RaidSim.new(db, "factory", lo, 1, L)
	sim.player.pos = Vector2(5.5, 10.5)
	sim.player.facing = Vector2.RIGHT
	sim.loadout.quick = ["throw_frag", "", ""]
	check(sim.hud().quick[0].label == "수류탄 2" and Throwables.spot(sim, "throw_frag").pos.distance_to(Vector2(19.5, 10.5)) < 0.01 and Throwables.spot(sim, "throw_frag", 0.0).pos.distance_to(Vector2(8.5, 10.5)) < 0.01, "투척물 버튼 이름·개수, 떨어질 자리 3~14m 앞")
	sim.enemies = [_idle_enemy(Vector2(14.5, 10.5), Vector2.RIGHT), _idle_enemy(Vector2(14.5, 13.5), Vector2.RIGHT), _idle_enemy(Vector2(16.5, 8.5), Vector2.RIGHT)]
	for e in sim.enemies:
		e.hp = 500.0
		e.hp_max = 500.0
		e.pos.x += 0.1  # 등 뒤에 떨어져 못 본다 (0.47: 본 적은 피한다)
	_set_cell(sim.layout, 15, 9, Grid.COVER)  # 세 번째 적과 폭발 사이
	sim.tick(1.0 / 60.0, {"quick": 0, "reach": 6.0 / 11.0})
	check(Inventory.count(sim.loadout.backpack, "throw_frag") == 1 and sim.throws.size() == 1, "던지면 하나 줄어듦")
	var seen := _run(sim, 1.5)
	var hurt: Array = sim.enemies.map(func(e): return 500.0 - e.hp)
	check("explosion" in seen and hurt[0] > 180.0 and hurt[1] > 60.0 and hurt[1] < hurt[0] * 0.6 and hurt[2] == 0.0, "폭발: 가까울수록 아프고 엄폐물 뒤는 안전 %s" % [hurt])
	check(sim.player.hp == float(db.rules.player.hp), "9m 밖의 나는 안 다침")
	Throwables.explode(sim, sim.player.pos + Vector2(1, 0), db.items.throw_frag["throw"])
	check(sim.player.hp < float(db.rules.player.hp) - 40.0, "내 수류탄에 나도 다침")
	sim.enemies = []
	var took := []  # 같은 자리에 떨어진 내 것과 적의 것
	for foe in [-1.0, 0.0]:
		sim.player.hp = 1000.0
		sim.player.bleeding = false
		Throwables.toss(sim, "throw_frag", sim.player.pos, sim.player.pos + Vector2(1, 0), foe)
		_run(sim, 1.5)
		took.append(1000.0 - sim.player.hp)
	check(absf(took[1] / took[0] - float(db.rules.enemy_ai.frag_damage_mult)) < 0.06, "적이 던진 수류탄은 덜 아픔 %s" % [took])

	# 벽에 던지면 튕겨 돌아온다
	sim.player.pos = Vector2(25.0, 10.5)
	check(Throwables.spot(sim, "throw_frag").pos.x < 28.0 and Throwables.spot(sim, "throw_frag").pos.x > 24.0, "벽 너머로는 못 던짐: %s" % Throwables.spot(sim, "throw_frag").pos)

	# 연막: 나도 적도 못 본다. 바로 앞은 보인다
	sim = RaidSim.new(db, "factory", _with_gun("pistol_p12", "ammo_9mm", {"tactical": "mod_fcs"}), 1, L)
	sim.player.pos = Vector2(5.5, 10.5)
	sim.player.facing = Vector2.RIGHT
	sim.smokes = [{"pos": Vector2(9.5, 10.5), "r": 2.0, "left": 5.0}]
	sim.enemies = [_idle_enemy(Vector2(14.5, 10.5), Vector2.LEFT)]
	check(not Senses.can_see(sim, Vector2(14.5, 10.5)) and Senses.can_see(sim, Vector2(7.0, 10.5)) and Gunplay.auto_target(sim, 20.0, sim.player.facing) == -1, "연막 뒤는 안 보이고 조준 보정도 안 됨")
	sim.tick(1.0 / 30.0, {})
	check(sim.enemies[0].state == "patrol", "적도 연막 너머의 나를 못 봄")
	var reach := 0.0
	for p in Senses.vision_polygon(sim):
		if absf(p.y - 10.5) < 0.05 and p.x > 6.0:
			reach = maxf(reach, p.x)
	check(absf(reach - 7.5) < 0.05, "보이는 영역도 연막 앞에서 끊김 (%.2f)" % reach)
	_run(sim, 5.6)
	check(sim.smokes.is_empty() and sim.enemies[0].state == "attack", "연막이 걷히면 다시 봄")

	# 소음 유인기: 순찰 중인 적이 떨어진 자리로 온다
	lo = _raid_loadout()
	lo.backpack.append(Inventory.new_stack(db.items, "throw_lure", 1))
	sim = RaidSim.new(db, "factory", lo, 1, L)
	sim.player.pos = Vector2(3.5, 3.5)
	sim.player.facing = Vector2.RIGHT
	sim.enemies = [_idle_enemy(Vector2(16.5, 10.5), Vector2.RIGHT)]
	sim.loadout.quick = ["throw_lure", "", ""]
	sim.tick(1.0 / 60.0, {"quick": 0})
	seen = _run(sim, 1.3)
	check("beep" in seen and sim.enemies[0].state == "search" and sim.enemies[0].last_known.distance_to(Vector2(17.5, 3.5)) < 0.1 and sim.enemies[0].say == "hear", "유인기 소리를 듣고 찾아옴")
	sim.enemies = []
	seen = _run(sim, 9.0)
	check(seen.count("beep") == 7 and sim.throws.is_empty(), "유인기는 8초 동안만 울림")

	# 시간·날씨: 시야와 소리에 곱해진다 (고르고 뽑는 것은 _test_sky_060)
	var night: Dictionary = db.conditions.night
	sim = RaidSim.new(db, "factory", _raid_loadout(), 1, L, {}, night)
	sim.player.pos = Vector2(5.5, 10.5)
	sim.player.facing = Vector2.RIGHT
	sim.enemies = [_idle_enemy(Vector2(16.5, 10.5), Vector2.LEFT)]
	sim.tick(1.0 / 30.0, {})
	check(Senses.can_see(sim, Vector2(18.5, 10.5)) and not Senses.can_see(sim, Vector2(20.5, 10.5)) and sim.enemies[0].state == "patrol", "밤: 내 시야 14m, 11m 앞 적도 나를 못 봄")
	sim = RaidSim.new(db, "factory", _with_gun("pistol_p12", "ammo_9mm", {"tactical": "mod_light"}), 1, L, {}, night)
	sim.player.pos = Vector2(5.5, 10.5)
	sim.player.facing = Vector2.RIGHT
	sim.enemies = [_idle_enemy(Vector2(16.5, 10.5), Vector2.LEFT)]
	_run(sim, 0.6)
	check(Senses.can_see(sim, Vector2(24.5, 10.5)) and sim.enemies[0].state == "attack", "손전등: 멀리 보이지만 들킴")
	for id in ["day", "rain"]:
		sim = RaidSim.new(db, "factory", _raid_loadout(), 1, L, {}, db.conditions[id])
		sim.enemies = [_idle_enemy(Vector2(12.5, 20.5), Vector2.DOWN)]
		sim.player.pos = Vector2(12.5, 10.5)  # 10m (약탈자 청각 12m)
		sim.tick(1.0 / 30.0, {"fire": true})
		check(sim.enemies[0].state == ("attack" if id == "day" else "patrol"), "%s: 10m 밖 총소리" % db.conditions[id].name)

	# 취소 버튼: 치료와 재장전을 멈춘다 (약과 탄은 그대로)
	sim = RaidSim.new(db, "factory", _raid_loadout(), 1, L)
	sim.player.hp = 50.0
	sim.loadout.quick = ["bandage", "", ""]
	sim.tick(1.0 / 30.0, {"quick": 0})
	check(sim.hud().progress.get("cancel", false), "치료 중에는 취소할 수 있음")
	sim.tick(1.0 / 30.0, {"cancel": true})
	_run(sim, 2.5)
	check(sim.player.hp == 50.0 and Inventory.count(sim.loadout.backpack, "bandage") == 2, "취소하면 회복도 소모도 없음")
	sim.player.mag.primary = 3
	sim.tick(1.0 / 30.0, {"reload": true})
	sim.tick(1.0 / 30.0, {"cancel": true})
	_run(sim, 2.0)
	check(sim.player.mag.primary == 3 and sim.player.reload_left == 0.0, "재장전 취소")

	var pad = TouchControls.Pad.new("퀵 1", 40.0)  # 투척물은 뗀 순간 한 번
	pad.set_held(true)
	check(pad.take_edge() and not pad.take_drop(), "누르는 동안은 던지지 않음")
	pad.set_held(false)
	check(pad.take_drop() and not pad.take_drop(), "떼면 한 번만 던짐")
	pad.visible = false
	check(not pad.hit(pad.size / 2.0), "숨은 버튼은 눌리지 않음")
	pad.free()

	var bad: Dictionary = db.duplicate(true)
	bad.items.throw_smoke["throw"].erase("sec")
	bad.items.throw_frag["throw"].kind = "nuke"
	bad.conditions.fog.enemy_vision = 1.5
	bad.conditions.rain["from"] = 3.0
	bad.maps.factory.vault.key = "gold_watch"
	bad.enemies.scrapper.callouts.spot = []
	var errs := _errs(bad)
	for want in ["throw_smoke: throw.sec", "throw_frag: throw.kind", "conditions/fog: enemy_vision", "conditions/rain: from", "vault.key", "callouts.spot"]:
		check(want in errs, "검증기: " + want)


## 0.18: 경험치·레벨 (처치·생환·의뢰로 얻고, 시설 단계의 조건이 된다)
func _test_growth_018() -> void:
	var p := SaveCodec.new_profile(db)
	var need := int(db.rules.xp.levels[1])
	check(Progress.level(p, db) == 1 and Progress.to_next(p, db) == need, "처음은 레벨 1")
	p.xp = need - 1
	check(Progress.level(p, db) == 1 and Progress.to_next(p, db) == 1, "경계 바로 아래")
	p.xp = need
	check(Progress.level(p, db) == 2, "경계에서 레벨 2")
	p.xp = 999999
	check(Progress.level(p, db) == db.rules.xp.levels.size() and Progress.to_next(p, db) == 0, "최고 레벨에서 멈춤")

	p = SaveCodec.new_profile(db)
	var kills := {"scrapper": 2, "rifleman": 1, "target_dummy": 3}
	var by_kills := 2 * int(db.enemies.scrapper.xp) + int(db.enemies.rifleman.xp)
	check(Progress.on_raid(p, db, {"outcome": "died", "map": "factory", "kills": kills}).profile.xp == by_kills and p.xp == 0, "처치 경험치는 죽어도 받음, 표적은 0")
	check(Progress.on_raid(p, db, {"outcome": "extracted", "map": "factory", "kills": kills}).profile.xp == by_kills + int(db.rules.xp.extract), "생환 보너스")
	var g := GameState.new()
	GameState.delete_slot(SAVE)
	g.setup(db, SAVE)
	var before := g.profile.duplicate(true)
	g.deploy("factory")
	g.finish_raid("extracted", {"equipment": g.profile.equipment, "backpack": [], "pouch": []}, {"map": "factory", "kills": {"scrapper": 5}})
	var again := GameState.new()
	again.setup(db, SAVE)
	check(again.profile.xp == 5 * int(db.enemies.scrapper.xp) + int(db.rules.xp.extract), "정산과 함께 경험치 저장")
	var sum := HideoutLogic.raid_summary(before, again.profile, db)
	check(sum.xp == again.profile.xp and sum.levels == [1, 2] and sum.to_next == int(db.rules.xp.levels[2]) - again.profile.xp, "결과 화면: 얻은 경험치와 레벨 변화")
	g.free()
	again.free()
	GameState.delete_slot(SAVE)

	# 의뢰 보상과 옛 세이브
	p = SaveCodec.new_profile(db)
	p.stash.append(Inventory.new_stack(db.items, "copper_wire", 3))
	p = Quests.claim(Quests.accept(p, db, "q_first_haul").profile, db, "q_first_haul").profile
	check(p.xp == int(db.quests.q_first_haul.reward.xp) and "경험치" in HideoutLogic.quest_reward(db, "q_first_haul"), "의뢰 보상 경험치")
	p.stats.extracted = 3
	var old: Dictionary = JSON.parse_string(SaveCodec.encode(p))
	check(SaveCodec.decode(JSON.stringify(old), db).profile == p, "경험치 저장 왕복")
	old.erase("xp")
	check(SaveCodec.decode(JSON.stringify(old), db).profile.xp == p.xp + 3 * int(db.rules.xp.extract), "경험치가 없던 세이브: 생환과 끝낸 의뢰만큼 쳐 줌")

	# 레벨 조건: 시설
	p = SaveCodec.new_profile(db)
	p.credits = 9000
	p.stash = [Inventory.new_stack(db.items, "circuit_board", 2)]
	var card := HideoutLogic.facility_card(p, db, "pouch")
	check(Facilities.upgrade(p, db, "pouch").reason == "레벨 2부터" and not card.can and card.action.label == "레벨 2부터", "레벨이 모자라면 시설 업그레이드 불가, 버튼에 이유")
	p.xp = need
	check(Facilities.upgrade(p, db, "pouch").ok and HideoutLogic.facility_card(p, db, "pouch").action.label == "업그레이드", "레벨이 되면 업그레이드")


## 0.18: 작업대 제작과 작업대 화면
func _test_crafting_018() -> void:
	var p := SaveCodec.new_profile(db)
	p.stash = [Inventory.new_stack(db.items, "screw_pack", 4)]
	check(not Crafting.craft(p, db, "gold_watch").ok and Crafting.craft(p, db, "kit_weapon").reason == "재료 부족", "제작법·재료가 없으면 제작 불가")
	p.stash.append(Inventory.new_stack(db.items, "duct_tape", 1))
	var r := Crafting.craft(p, db, "kit_weapon")
	check(r.ok and Inventory.count(r.profile.stash, "kit_weapon") == 1 and Inventory.count(r.profile.stash, "screw_pack") == 1 and Inventory.count(r.profile.stash, "duct_tape") == 0, "제작: 재료를 쓰고 결과물이 창고에")
	check(Inventory.count(p.stash, "screw_pack") == 4, "제작해도 원본 프로필은 그대로")
	check(Crafting.craft(p, db, "ammo_762").reason == "레벨 5부터", "제작법 레벨 조건")
	# 재료가 스택째 없어지지 않으면 새 칸이 필요하다
	var full := SaveCodec.new_profile(db)
	full.stash = [Inventory.new_stack(db.items, "screw_pack", 5), Inventory.new_stack(db.items, "duct_tape", 5)]
	while full.stash.size() < Loadout.capacity(full, db, "stash"):
		full.stash.append(Inventory.new_stack(db.items, "fuel_can", 1))
	r = Crafting.craft(full, db, "kit_weapon")
	check(r.reason == "창고 공간 부족" and r.profile == full, "창고가 차면 재료를 쓰지 않음")
	# 어떤 제작법도 재료값보다 비싸게 팔리지 않는다 (사서 만들어 파는 무한 돈벌이 방지)
	var rich := Skills.tune(db, Skills.all(db).map(func(n): return n.id))  # 판매가 스킬까지 모두 열었을 때
	var loops: Array = db.recipes.keys().filter(func(id):
		var cost := 0
		for it in db.recipes[id].items:
			cost += int(db.items[it.id].price) * int(it.qty)
		return Shop.sell_value(rich, Inventory.new_stack(db.items, id, int(db.recipes[id].qty))) >= cost)
	check(loops.is_empty(), "제작 되팔기 이득 없음: %s" % [loops])

	# 화면: 고르고 만들기, 못 만들면 버튼에 이유
	GameState.delete_slot(SAVE)
	var g := GameState.new()
	g.setup(db, SAVE)
	g.profile.stash = [Inventory.new_stack(db.items, "powder_can", 1), Inventory.new_stack(db.items, "copper_wire", 1)]
	var h := Hideout.new()
	root.add_child(h)
	h.bind(g, db, null)
	h.open_page("workbench")
	check(_find_button(h, "재료 부족").disabled, "작업대: 재료가 없으면 버튼에 이유")
	_find_button(h, "9mm 탄 ×100").pressed.emit()
	_find_button(h, "제작").pressed.emit()
	check(Inventory.count(g.profile.stash, "ammo_9mm") == 100 and g.profile.stash.size() == 1 and h.recipe_id == "ammo_9mm", "작업대: 제작 버튼")
	h.free()
	g.free()
	GameState.delete_slot(SAVE)
	check(db.base.stations.any(func(s): return s.page == "workbench"), "거점에 작업대 정류장")

	# 검증기: 제작·레벨·안내 글씨
	var bad: Dictionary = db.duplicate(true)
	bad.recipes.kit_weapon.items[0].id = "nothing"
	bad.recipes.ammo_9mm.items[0].id = "ammo_9mm"
	bad.recipes.mod_2x.level = 99
	bad.facilities.storage.levels[1].level = 99
	bad.rules.xp.levels[3] = 1
	bad.difficulty.hard.enemy_vision = 3.0
	var errs := _errs(bad)
	for want in ["recipes/kit_weapon: items: 아이템 'nothing'", "recipes/ammo_9mm: 재료는 자기 자신이", "recipes/mod_2x: level은 1~", "facilities/storage 2단계: level은",
			"xp.levels는 점점 커져야", "시작하자마자 발견됨"]:
		check(want in errs, "검증기: %s" % want)


## 0.18: 직접 설정 난이도, 화면·조작 설정
func _test_settings_018() -> void:
	var path := "user://test_settings_018.json"
	GameState.delete_slot(path)
	check(RaidRules.difficulty(db, {}) == db.difficulty.normal and RaidRules.difficulty(db, {"difficulty": "hard"}) == db.difficulty.hard, "난이도 배율: 기본은 보통")
	var g := GameState.new()
	g.load_settings(db, path)
	var t := Title.new()
	root.add_child(t)
	t.bind(g, db, 3)
	t._settings()
	_find_button(t, "난이도").pressed.emit()
	check(_find_button(t, "+") == null, "보통 난이도에서는 배율 조절이 안 보임")
	_find_button(t, "직접 설정").pressed.emit()
	_find_button(t, "+").pressed.emit()
	check(g.settings.difficulty == "custom" and is_equal_approx(RaidRules.difficulty(db, g.settings).enemy_count, 1.01), "직접 설정: + 한 번에 1%")
	var bar: HSlider = t.find_children("*", "HSlider", true, false)[0]
	_find_button(t, "최대 체력\n").pressed.emit()
	bar.value = 250.0
	check(not g.settings.custom.has("hp") and _find_button(t, "최대 체력\n250%") != null, "직접 설정: 막대를 끄는 동안에는 글자만")
	bar.drag_ended.emit(true)
	check(is_equal_approx(RaidRules.mine(db, g.settings).hp, 2.5), "직접 설정: 막대를 놓으면 저장")
	bar.value = 999.0
	bar.drag_ended.emit(true)
	_find_button(t, "+").pressed.emit()
	check(is_equal_approx(g.settings.custom.hp, 3.0), "직접 설정: 300%에서 멈춤")
	_find_button(t, "−").pressed.emit()
	check(is_equal_approx(g.settings.custom.hp, 2.99), "직접 설정: − 한 번에 1%")
	_find_button(t, "모두 100%").pressed.emit()
	check(g.settings.custom.is_empty() and bar.value == 100.0 and _find_button(t, "최대 체력\n100%") != null and _find_button(t, "수\n100%") != null, "직접 설정: 모두 100%")
	_find_button(t, "수\n").pressed.emit()
	bar.value = 0.0
	bar.drag_ended.emit(true)
	_find_button(t, "−").pressed.emit()
	check(is_equal_approx(RaidRules.difficulty(db, g.settings).enemy_count, 0.1), "직접 설정: 10%에서 멈춤")
	for key in RaidRules.enemy_keys(db.difficulty.custom) + db.difficulty.custom.mine:
		check(g.set_custom(key, 1.0), "직접 설정: %s" % key)
	g.set_custom("enemy_count", 0.1)
	_find_button(t, "‹  뒤로").pressed.emit()
	_find_button(t, "화면 · 조작").pressed.emit()
	_find_button(t, "저사양 모드").toggled.emit(true)
	g.set_option("left_hand", true)
	check(g.settings.fx_low, "화면 설정 바꾸기")
	t.free()
	check(not g.set_custom("speed", 1.0) and not g.set_option("custom", {}) and not g.set_option("button_scale", true), "설정: 없는 키·다른 형식 거부")
	var g2 := GameState.new()
	g2.load_settings(db, path)
	check(g2.settings == g.settings and g2.settings.left_hand, "직접 설정·화면 설정 저장 왕복")
	var few = RaidSim.new(db, "factory", _raid_loadout(), 5, {}, RaidRules.difficulty(db, g2.settings))
	check(few.enemies.size() < RaidSim.new(db, "factory", _raid_loadout(), 5).enemies.size(), "직접 설정이 레이드에 적용됨")
	# 손으로 고친 설정 파일: 숫자가 아닌 배율은 버리고 범위 밖은 끝 값으로
	SaveStore.write_atomic(path, JSON.stringify({"difficulty": "custom", "custom": {"enemy_hp": "x", "enemy_damage": 99}, "button_scale": 9}))
	var g3 := GameState.new()
	g3.load_settings(db, path)
	var d := RaidRules.difficulty(db, g3.settings)
	check(d.enemy_hp == 1.0 and d.enemy_damage == 3.0 and g3.settings.button_scale == 1.2 and g3.settings.fps60 == true, "망가진 설정 값 정리")
	for n in [g, g2, g3]:
		n.free()
	GameState.delete_slot(path)


## 0.21 얇은 벽: 칸 사이 경계에 선다. 부딪히는 자리, 총알이 멈추는 자리, 보이는 자리가 모두 벽 면이다
func _test_thin_walls_021() -> void:
	var L := _room_layout(16, 16)
	for y in range(1, 15):
		if y != 8:  # 1m 폭 문
			Grid.put_side(L.walls, L.size, Vector2i(8, y), Vector2i.LEFT, Grid.WALL)
	var face := 8.0 - Grid.HALF
	check(Grid.side(L.walls, L.size, Vector2i(7, 3), Vector2i.RIGHT) == Grid.WALL and Grid.at(L.walls, L.size, Vector2i(8, 3)) == Grid.OPEN, "벽은 두 칸 사이에 하나, 칸은 비어 있음")
	check(is_equal_approx(Grid.ray(L.walls, L.size, Vector2(3.5, 3.5), Vector2.RIGHT, 50.0), face - 3.5) \
		and is_equal_approx(Grid.ray(L.walls, L.size, Vector2(12.5, 3.5), Vector2.LEFT, 50.0), 12.5 - 8.0 - Grid.HALF), "광선은 양쪽 모두 벽 면에서 멈춤")
	check(is_equal_approx(Grid.move_box(L.walls, L.size, Vector2(7.4, 3.5), Vector2(0.4, 0), 0.3).x, face - 0.3 - 0.001) \
		and is_equal_approx(Grid.move_box(L.walls, L.size, Vector2(8.6, 3.5), Vector2(-0.4, 0), 0.3).x, 8.0 + Grid.HALF + 0.3 + 0.001), "몸도 벽 면에서 멈춤")
	# 문설주에 어깨가 걸려도 밀어 넣어 지나간다. 문이 아닌 벽에서는 옆으로 미끄러지지 않는다
	var through := func(from: Vector2, dir: Vector2) -> Vector2:
		for i in 60:
			from = Grid.move_box(L.walls, L.size, from, dir * 0.1, 0.3)
		return from
	check(through.call(Vector2(6.5, 8.15), Vector2.RIGHT).x > 10.0 and through.call(Vector2(10.5, 8.9), Vector2.LEFT).x < 6.0, "문 폭 안이면 비껴 있어도 지나감")
	check(through.call(Vector2(6.5, 6.5), Vector2.RIGHT).is_equal_approx(Vector2(face - 0.301, 6.5)), "벽 앞에서는 제자리")
	# 옆으로 뻗은 벽의 끝에도 걸린다 (벽을 따라 걷다가 T자로 만나는 벽)
	for x in range(3, 6):
		Grid.put_side(L.walls, L.size, Vector2i(x, 5), Vector2i.UP, Grid.WALL)
	check(through.call(Vector2(7.0, 5.1), Vector2.LEFT).x > 6.0, "벽 끝을 뚫고 지나가지 않음")
	# 벽을 줄마다 하나로 이어 그린다: 문이 있는 세로 벽 둘 + 가로 벽 하나, 꺾이는 곳은 모서리까지
	var runs := Grid.runs(L.walls, L.size, Rect2i(1, 1, 14, 14), Grid.WALL)
	check(runs.size() == 3 and runs.has(Rect2(8.0 - Grid.HALF, 1, Grid.HALF * 2.0, 7)) and runs.has(Rect2(3, 5.0 - Grid.HALF, 3, Grid.HALF * 2.0)), "그리는 벽: 곧은 줄마다 하나")
	Grid.put_side(L.walls, L.size, Vector2i(6, 5), Vector2i.LEFT, Grid.WALL)
	check(Grid.runs(L.walls, L.size, Rect2i(1, 1, 14, 14), Grid.WALL).has(Rect2(3, 5.0 - Grid.HALF, 3.0 + Grid.HALF, Grid.HALF * 2.0)), "꺾이는 모서리는 두께만큼 더 채움")
	# 얇은 벽 너머의 상자에는 손이 닿지 않고, 적의 길은 문으로 돌아간다
	L = _room_layout(16, 16)
	for y in range(1, 15):
		if y != 8:
			Grid.put_side(L.walls, L.size, Vector2i(8, y), Vector2i.LEFT, Grid.WALL)
	L.crates = [{"cell": Vector2i(8, 3), "table": "crate_common"}]
	var sim = RaidSim.new(db, "factory", _raid_loadout(), 1, L)
	sim.player.pos = Vector2(7.5, 3.5)
	check(Interact.nearest_crate(sim) == -1, "벽 너머 상자는 못 엶")
	sim.player.pos = Vector2(9.0, 3.5)
	check(Interact.nearest_crate(sim) == 0, "같은 방 상자는 엶")
	var e := _idle_enemy(Vector2(6.5, 3.5), Vector2.LEFT)
	EnemyAI.path_to(sim, e, Vector2(9.5, 3.5))
	check(e.path.has(Vector2(7.5, 8.5)) and e.path.has(Vector2(8.5, 8.5)), "적의 길은 문을 지남")
	var linked := func(a: Vector2i, b: Vector2i): return sim.astar.are_points_connected(sim.point_id(a), sim.point_id(b))
	check(linked.call(Vector2i(3, 8), Vector2i(4, 9)) and not linked.call(Vector2i(7, 8), Vector2i(8, 9)) and not linked.call(Vector2i(7, 8), Vector2i(8, 7)), "대각선 길은 트인 곳에서만, 문설주를 가로지르지 않음")
	for i in 400:
		EnemyAI.follow(sim, e, 3.0, 1.0 / 30.0)
	check(e.pos.distance_to(Vector2(9.5, 3.5)) < 0.2, "적이 문을 지나 도착")


## 0.22 소리 파형: 보이지 않는 적의 발걸음·외침·총성이 들리는 거리 안에서만 사건으로 온다
func _test_noise_022() -> void:
	var heard := func(sim, sec: float) -> Array:
		var out := []
		for i in int(sec * 30.0):
			sim.tick(1.0 / 30.0, {})
			out.append_array(sim.events.filter(func(e): return e.type == "noise").map(func(e): return e.duplicate()))
		return out
	var walker := func(at: Vector2, state: String) -> Dictionary:  # 나를 등지고 멀어지는 적
		var e := _idle_enemy(at, Vector2.LEFT)
		e.state = state
		e.path = [at + Vector2(-0.5, 0), at + Vector2(-9, 0)]
		return e
	var L := _room_layout(60, 24)
	var sim = RaidSim.new(db, "factory", _raid_loadout(), 1, L)
	sim.player.pos = Vector2(40.5, 10.5)
	sim.player.facing = Vector2.RIGHT  # 적은 등 뒤
	sim.enemies = [walker.call(Vector2(37.5, 10.5), "patrol")]
	var got: Array = heard.call(sim, 3.0)
	check(got.size() == 2 and got.all(func(n): return n.kind == "walk" and n.up == 0), "순찰하는 적의 발소리: 2m마다 한 번 (%d번, 8m 밖부터는 안 들림)" % got.size())
	check(got.size() > 1 and got[0].volume > got[1].volume and got[0].at.x < 37.5, "멀어질수록 작게, 적이 있던 자리에서")
	sim.enemies = [walker.call(Vector2(34.5, 10.5), "search")]
	got = heard.call(sim, 1.6)
	check(got.size() == 3 and got.all(func(n): return n.kind == "step"), "찾아다니는 적은 뛰는 소리")
	sim.enemies = [walker.call(Vector2(20.5, 10.5), "search")]
	check(heard.call(sim, 1.6).is_empty(), "들리는 거리 밖은 조용")
	sim.player.facing = Vector2.LEFT
	sim.enemies = [walker.call(Vector2(34.5, 10.5), "search")]
	check(heard.call(sim, 1.6).is_empty(), "보이는 적은 파형이 없음")
	# 벽 너머에서도 들리고, 외침과 총성도 들린다. 비가 오면 덜 들린다
	for y in 24:
		Grid.put_side(L.walls, L.size, Vector2i(38, y), Vector2i.LEFT, Grid.WALL)
	for rain in [false, true]:
		sim = RaidSim.new(db, "factory", _raid_loadout(), 1, L, {}, db.conditions.rain if rain else {})
		sim.player.pos = Vector2(40.5, 10.5)
		sim.player.facing = Vector2.LEFT
		sim.enemies = [walker.call(Vector2(30.5, 10.5), "search")]
		check((heard.call(sim, 0.6).size() == 1) != rain, "벽 너머 발소리%s" % (": 비가 오면 묻힘" if rain else ""))
	sim = RaidSim.new(db, "factory", _raid_loadout(), 1, L)
	sim.player.pos = Vector2(40.5, 10.5)
	sim.enemies = [_idle_enemy(Vector2(34.5, 10.5), Vector2.LEFT)]
	EnemyAI.hear(sim, Vector2(33.5, 10.5))
	check(sim.events.any(func(e): return e.type == "noise" and e.kind == "talk"), "소리를 들은 적의 혼잣말이 들림")
	sim.events.clear()
	Senses.noise(sim, sim.enemies[0], "shot")
	check(sim.events.size() == 1 and sim.events[0].volume > 0.8, "총성은 멀리서도 크게. 혼잣말 직후라도 바로")
	Senses.noise(sim, sim.enemies[0], "shot")
	Senses.noise(sim, sim.enemies[0], "step")
	check(sim.events.size() == 1, "연사와 그 사이 발소리는 하나로 묶임")
	_run(sim, Senses.NOISE_GAP + 0.1)
	sim.events.clear()
	Senses.noise(sim, sim.enemies[0], "shot")
	check(sim.events.size() == 1, "잠시 뒤의 총성은 다시 들림")
	# 등 뒤에서 쏜 적: 총성 파형이 실제 tick에서 나온다
	L = _room_layout(60, 24)
	sim = RaidSim.new(db, "factory", _raid_loadout(), 1, L)
	sim.player.pos = Vector2(40.5, 10.5)
	sim.player.facing = Vector2.RIGHT
	sim.enemies = [_idle_enemy(Vector2(30.5, 10.5), Vector2.RIGHT)]
	got = heard.call(sim, 1.5)
	check(got.any(func(n): return n.kind == "shot") and got.any(func(n): return n.kind == "talk"), "등 뒤에서 발견하고 쏜 적: 외침과 총성")
	# 다른 층: 위층은 1, 아래층은 -1
	sim = RaidSim.new(db, "factory", _raid_loadout(), 1, _tower_layout())
	sim.player.pos = Vector2(12.5, 10.5 + 24)
	for f in [0, 2]:
		sim.events.clear()
		Senses.noise(sim, _idle_enemy(Vector2(12.5, 9.5 + 24 * f), Vector2.UP), "step")
		check(sim.events.size() == 1 and sim.events[0].up == f - 1 and sim.events[0].volume > 0.9, "바로 %s층 발소리: 층을 뺀 거리로 크게" % ("위" if f > 1 else "아래"))

	# 화면: 내가 선 층의 바닥에 뜨고, 멀수록 자리가 빗나가며, 화면 밖이면 띄우지 않고, 끝나면 사라진다
	var fx := RaidFx.new()
	fx.setup(true)
	fx.in_view = func(at: Vector3) -> bool: return at.x < 20.0
	var worst := 0.0
	for i in 60:
		fx._wave_list.clear()
		fx.consume([{"type": "noise", "at": Vector2(2.5, 9.5), "kind": "step", "volume": 0.5, "up": -1}], sim)
		worst = maxf(worst, Vector2(fx._wave_list[0].at.x, fx._wave_list[0].at.z - 24.0).distance_to(Vector2(2.5, 9.5)))
	check(worst > 0.2 and worst <= Vector2(2.5, 9.5).distance_to(Vector2(12.5, 10.5)) * RaidFx.WAVE_BLUR + 0.001, "파형 자리는 거리의 10%까지만 빗나감")
	fx.consume([{"type": "noise", "at": Vector2(52.5, 10.5), "kind": "shot", "volume": 0.1, "up": 0}], sim)
	check(fx._wave_list.size() == 1, "화면 밖 소리는 파형이 없음 (방향 호만)")
	fx.consume([{"type": "noise", "at": Vector2(14.5, 10.5), "kind": "shot", "volume": 0.9, "up": 0}], sim)
	check(fx._wave_list.size() == 2 and fx._wave_list[1].r > fx._wave_list[0].r, "총성의 파형이 더 큼")
	fx._process(0.1)
	check(fx._waves.multimesh.visible_instance_count == 2, "파형을 그림")
	for i in 40:
		fx.consume([{"type": "noise", "at": Vector2(12.5, 9.5), "kind": "walk", "volume": 0.5, "up": 0}], sim)
	check(fx._wave_list.size() == RaidFx.MAX_WAVES, "파형은 한 번에 32개까지")
	for i in 12:
		fx._process(0.1)
	check(fx._wave_list.is_empty() and fx._waves.multimesh.visible_instance_count == 0, "다 퍼지면 사라짐")
	fx.free()


## x = 10에 세로 벽이 선 방. (10, 10)의 왼쪽 경계만 kind
func _split_layout(kind: int, key := "") -> Dictionary:
	var L := _room_layout(30, 20)
	for y in 20:
		Grid.put_side(L.walls, L.size, Vector2i(10, y), Vector2i.LEFT, kind if y == 10 else Grid.WALL)
	if kind == Grid.DOOR:
		L.doors = [{"cell": Vector2i(10, 10), "dir": Vector2i.LEFT, "key": key, "open": false}]
	return L


## 0.23 여닫는 방문
func _test_doors_023() -> void:
	var dt := 1.0 / 30.0
	var sim = RaidSim.new(db, "factory", _raid_loadout(), 1, _split_layout(Grid.DOOR))
	var d: Dictionary = sim.doors[0]
	sim.player.pos = Vector2(9.4, 10.5)
	sim.player.facing = Vector2.RIGHT
	check(sim.hud().interact_label == "열기" and not Senses.can_see(sim, Vector2(14.5, 10.5)), "닫힌 문 앞: '열기', 너머는 안 보임")
	_run(sim, 0.5, {"move": Vector2.RIGHT})
	check(sim.player.pos.x < 10.0, "닫힌 문은 몸을 막음")
	sim.tick(dt, {"interact": true, "move": Vector2.RIGHT})
	check(d.open and Senses.can_see(sim, Vector2(14.5, 10.5)), "걸어가면서도 열리고 너머가 보임")
	sim.tick(dt, {"interact": true})
	check(d.open, "누르고 있어도 한 번만")
	sim.tick(dt, {})
	check(sim.hud().interact_label == "닫기", "열린 문 앞: '닫기'")
	sim.tick(dt, {"interact": true})
	check(not d.open and Grid.side(sim.layout.walls, sim.layout.size, Vector2i(10, 10), Vector2i.LEFT) == Grid.DOOR, "다시 누르면 닫힘")
	Interact.set_door(sim, d, true)
	sim.player.pos = Vector2(10.2, 10.5)
	check(sim.hud().door == -1, "내가 문간에 서 있으면 못 닫음")
	sim.player.pos = Vector2(9.0, 10.5)
	sim.enemies = [_idle_enemy(Vector2(10.2, 10.6), Vector2.RIGHT)]
	check(sim.hud().door == -1, "적이 문간에 있어도 못 닫음")
	sim.enemies[0].hp = 0.0
	check(sim.hud().door == 0, "시체는 문을 막지 않음")
	Interact.set_door(sim, d, false)
	Grid.put_side(sim.layout.walls, sim.layout.size, Vector2i(9, 11), Vector2i.UP, Grid.WALL)
	sim.player.pos = Vector2(9.5, 11.45)
	check(sim.player.pos.distance_to(d.pos) < float(db.rules.interact_range) and sim.hud().door == -1, "옆방에서는 벽 너머 문에 손이 안 닿음")

	# 상자와 문이 함께 닿으면 가까운 쪽
	var L := _split_layout(Grid.DOOR)
	L.crates = [{"cell": Vector2i(8, 10), "table": "crate_common"}]
	sim = RaidSim.new(db, "factory", _raid_loadout(), 1, L)
	sim.player.pos = Vector2(8.8, 10.5)
	check(sim.hud().interact_index == 0 and sim.hud().door == -1, "상자가 가까우면 상자")
	sim.player.pos = Vector2(9.5, 10.5)
	check(sim.hud().interact_index == -1 and sim.hud().door == 0, "문이 가까우면 문")

	# 적: 문소리(6m)를 듣고 와서, 닫힌 문 앞에서 잠깐 멈췄다 열고 들어온다. 여는 소리는 파형으로 들린다
	sim = RaidSim.new(db, "factory", _raid_loadout(), 1, _split_layout(Grid.DOOR))
	sim.player.pos = Vector2(5.5, 3.5)
	sim.enemies = [_idle_enemy(Vector2(15.5, 10.5), Vector2.RIGHT), _idle_enemy(Vector2(18.5, 10.5), Vector2.RIGHT)]
	Interact.use_door(sim, 0)
	Interact.use_door(sim, 0)
	check(sim.enemies[0].state == "search" and sim.enemies[1].state == "patrol" and not sim.doors[0].open, "문소리는 6m까지 들림")
	EnemyAI._investigate(sim, sim.enemies[0], Vector2(5.5, 10.5))
	var waited := 0.0
	var heard := false
	for i in 150:
		sim.tick(dt, {})
		heard = heard or sim.events.any(func(e): return e.type == "noise" and e.kind == "door")
		if not sim.doors[0].open and sim.enemies[0].door_t > 0.0:
			waited += dt
	check(sim.doors[0].open and heard and waited >= float(db.rules.enemy_ai.door_sec) - dt * 2 and sim.enemies[0].pos.x < 9.5, "적이 문 앞에서 %.1f초 멈췄다 열고 들어옴" % waited)
	sim = RaidSim.new(db, "factory", _raid_loadout(), 1, _split_layout(Grid.DOOR, "key_office"))
	sim.player.pos = Vector2(2.5, 2.5)
	sim.enemies = [_idle_enemy(Vector2(13.5, 10.5), Vector2.RIGHT)]
	EnemyAI._investigate(sim, sim.enemies[0], Vector2(5.5, 10.5))
	_run(sim, 4.0)
	check(not sim.doors[0].open and sim.enemies[0].pos.x > 10.0, "적은 잠긴 문을 못 엶")

	# 생성 지도: 문의 상태와 경계가 맞고, 방마다 문이 있고, 문 앞뒤에는 상자가 없다
	var wrong := 0
	var blocked := 0
	var few := 999
	var ajar := 0
	for seed in 12:
		var rng := RandomNumberGenerator.new()
		rng.seed = seed
		var m := MapGen.generate(db.maps.factory, rng)
		for o in m.doors:
			wrong += 0 if Grid.side(m.walls, m.size, o.cell, o.dir) == (Grid.OPEN if o.open else Grid.DOOR) else 1
			blocked += m.crates.filter(func(c): return c.cell in [o.cell, o.cell + o.dir]).size()
			ajar += 1 if o.open else 0
		few = mini(few, m.doors.size())
	check(wrong == 0 and blocked == 0, "문의 상태와 벽 격자가 일치, 문 앞뒤에 상자 없음")
	check(few >= 25 and ajar > 0, "지도마다 문 %d개 이상, 일부는 열린 채로" % few)

	# 화면: 문짝은 서서히 돌고, 닫히면 문 자리를 막고 열리면 방 안쪽으로 직각. '잠김' 이름표는 열면 사라진다
	var T := _tower_layout()
	Grid.put_side(T.walls, T.size, Vector2i(12, 24 + 10), Vector2i.LEFT, Grid.DOOR)
	T.doors = [{"cell": Vector2i(12, 24 + 10), "dir": Vector2i.LEFT, "key": "key_office", "open": false}]
	sim = RaidSim.new(db, "factory", _raid_loadout(), 1, T)
	var blocks := RaidBlocks.new()
	blocks.setup(sim.layout, sim.doors)
	var leaf: Dictionary = blocks._leaves[0]
	var shape := func() -> AABB: return _bounds(blocks._leaf(leaf.door, leaf.swing)[0])
	var box: AABB = shape.call()
	check(absf(box.get_center().x - 12.0) < 0.01 and box.size.z > 0.8 and box.position.z >= 10.0 and box.end.z <= 11.0 and is_equal_approx(box.position.y, RaidBlocks.STORY), "닫힌 문짝은 2층 문 자리를 막음")
	check(leaf.sign != null and leaf.sign.visible, "잠긴 문에는 이름표")
	sim.loadout.pouch = [Inventory.new_stack(db.items, "key_office", 1)]
	Interact.use_door(sim, 0)
	blocks.update(RaidBlocks.SWING_SEC / 2.0, Vector2(12, 10), 1, 28.0, {})
	check(leaf.swing > 0.3 and leaf.swing < 0.7 and not leaf.sign.visible, "문짝은 서서히 열림")
	blocks.update(1.0, Vector2(12, 10), 1, 28.0, {})
	box = shape.call()
	check(leaf.swing == 1.0 and absf(box.position.x - 12.0 - Grid.HALF) < 0.01 and box.end.x < 12.3 and absf(box.position.z - 11.0) < 0.01, "열린 문짝은 반 바퀴 돌아 문 옆의 벽에 붙음")
	blocks.free()

	# 문은 벽에 난 ㄷ자 구멍: 양옆은 벽이고, 문 위로는 벽 꼭대기까지 이어진다. 창과 출입구 위도 같다. 문짝이 접히는 칸에는 상자가 없다
	var corner := 0
	var gap := 0
	for seed in 12:
		var rng := RandomNumberGenerator.new()
		rng.seed = seed
		var m := MapGen.generate(db.maps.factory, rng)
		blocks = RaidBlocks.new()
		blocks.setup(m, m.doors)
		var solid := {}  # 층 -> 벽 블록들
		for b in m.buildings:
			for f in b.floors:
				solid.get_or_add(f, []).append_array(blocks._story(b, f).filter(func(q): return q[1] == RaidBlocks.WALL).map(func(q): return _bounds(q[0])))
		solid[-1] = blocks._dig(m.under, -1).filter(func(q): return q[1] == RaidBlocks.WALL).map(func(q): return _bounds(q[0]))
		var over := func(cell: Vector2i, dir: Vector2i) -> int:  # 이 경계의 윗선부터 꼭대기까지 벽이 없으면 1
			var story := blocks._level(cell.y)
			var top: float = RaidBlocks.CEILING if story < 0 else (story + 1) * RaidBlocks.STORY
			var at := Vector2(cell.x + 0.5, cell.y % m.rows + 0.5) + Vector2(dir) * 0.5
			return 0 if [story * RaidBlocks.STORY + RaidBlocks.DOOR_HEIGHT + 0.01, top - 0.01].all(func(y): return solid[story].any(func(w): return w.has_point(Vector3(at.x, y, at.y)))) else 1
		for o in m.doors:
			var along := Vector2i(absi(o.dir.y), absi(o.dir.x))
			for side in [along, -along]:
				corner += 0 if Grid.side(m.walls, m.size, o.cell + side, o.dir) == Grid.WALL and Grid.side(m.walls, m.size, o.cell, side) == Grid.OPEN else 1
			corner += m.crates.filter(func(c): return c.cell == o.cell + along).size()
			gap += over.call(o.cell, o.dir)
		for b in m.buildings:
			for f in b.floors:
				for dir in MapGen.SIDES:
					for c in MapGen.face(b.rect, dir):
						gap += over.call(c + Vector2i(0, f * m.rows), dir)
		blocks.free()
	check(corner == 0, "문 양옆은 언제나 벽이고 문짝이 접힐 자리가 빔 (어긋남 %d)" % corner)
	check(gap == 0, "문·창·출입구 위로 벽이 꼭대기까지 이어짐 (끊김 %d)" % gap)


## 0.23 창문: 이동만 막고 시야와 총알은 지나간다. 총알이 지나가면 유리가 깨진다
func _test_windows_023() -> void:
	var dt := 1.0 / 30.0
	var glass := func(s) -> int: return s.events.filter(func(e): return e.type == "glass").size()
	var sim = RaidSim.new(db, "factory", _raid_loadout(), 1, _split_layout(Grid.WINDOW))
	var pane := func(s) -> int: return Grid.side(s.layout.walls, s.layout.size, Vector2i(10, 10), Vector2i.LEFT)
	sim.player.pos = Vector2(8.5, 10.5)
	sim.player.facing = Vector2.RIGHT
	sim.enemies = [_idle_enemy(Vector2(14.5, 10.5), Vector2.RIGHT)]
	sim.enemies[0].id = "target_dummy"
	check(Senses.can_see(sim, Vector2(14.5, 10.5)) and not Senses.can_see(sim, Vector2(14.5, 13.5)), "창 너머만 보임")
	var hurt := false
	var broke := 0
	for i in 40:
		sim.tick(dt, {"aim": Vector2.RIGHT, "fire": true})
		broke += glass.call(sim)
		hurt = hurt or sim.enemies[0].hp < 80.0
	check(hurt and broke == 1 and pane.call(sim) == Grid.SILL, "총알이 유리를 한 번 깨고 너머의 적을 맞힘")
	_run(sim, 1.0, {"move": Vector2.RIGHT})
	check(sim.player.pos.x < 10.0, "깨진 창도 걸어서는 못 넘음")
	check(Grid.walk(sim.layout.walls, sim.layout.size, sim.rows, Vector2i(9, 10), Vector2i.RIGHT, true) == Vector2i(9, 10) \
			and not sim.astar.are_points_connected(sim.point_id(Vector2i(9, 10)), sim.point_id(Vector2i(10, 10))), "창은 길이 아님")

	# 적도 창 너머로 보고 쏜다
	sim = RaidSim.new(db, "factory", _raid_loadout(), 1, _split_layout(Grid.WINDOW))
	sim.player.pos = Vector2(8.5, 10.5)
	sim.player.facing = Vector2.RIGHT
	sim.enemies = [_idle_enemy(Vector2(14.5, 10.5), Vector2.LEFT), _idle_enemy(Vector2(12.5, 4.5), Vector2.UP)]
	broke = 0
	var went := Vector2.ZERO
	for i in 75:
		sim.tick(dt, {})
		broke += glass.call(sim)
		if went == Vector2.ZERO and sim.enemies[1].state != "patrol":
			went = sim.enemies[1].last_known
	check(sim.player.hp < float(db.rules.player.hp) and broke == 1, "적이 창 너머로 쏘면 유리가 깨지고 맞음")
	check(went.y == 10.5 and went.x > 11.0, "다른 적은 깨진 유리가 아니라 총을 쏜 동료 쪽으로 감 %s" % went)
	sim.enemies[1] = _idle_enemy(Vector2(12.5, 4.5), Vector2.UP)
	Interact.shatter(sim, Vector2i(10, 10), Vector2i.LEFT, true)
	check(sim.enemies[1].state == "search", "내가 깬 유리 소리는 듣고 찾으러 옴")

	# 투척·근접·폭발
	sim = RaidSim.new(db, "factory", _raid_loadout(), 1, _split_layout(Grid.WINDOW))
	sim.player.pos = Vector2(6.5, 10.5)
	sim.player.facing = Vector2.RIGHT
	sim.loadout.pouch = [Inventory.new_stack(db.items, "throw_smoke", 1)]
	sim.loadout.quick = ["throw_smoke", "", ""]
	sim.tick(dt, {"quick": 0})
	_run(sim, 0.9)
	check(sim.throws.size() + sim.smokes.size() == 1 and (sim.throws + sim.smokes)[0].pos.x > 12.0 and pane.call(sim) == Grid.SILL, "던진 물건은 유리를 깨고 넘어감")
	var blast := float(db.items.throw_frag["throw"].radius)
	for off in [Vector2(1, 0), Vector2(blast, blast) * 0.9]:  # 반경 안, 반경 바로 바깥
		sim = RaidSim.new(db, "factory", _raid_loadout(), 1, _split_layout(Grid.WINDOW))
		sim.player.pos = Vector2(2.5, 2.5)
		Throwables.explode(sim, Vector2(10.0, 10.5) + off, db.items.throw_frag["throw"])
		var near: bool = off.length() < blast
		check(pane.call(sim) == (Grid.SILL if near else Grid.WINDOW) and glass.call(sim) == (1 if near else 0), "%.1fm 폭발에 유리가 %s" % [off.length(), "깨짐" if near else "멀쩡함"])
	sim = RaidSim.new(db, "factory", _raid_loadout(), 1, _split_layout(Grid.WINDOW))
	sim.player.pos = Vector2(9.4, 10.5)
	sim.player.facing = Vector2.RIGHT
	Gunplay.swing(sim, db.items.melee_pipe.weapon)
	check(pane.call(sim) == Grid.SILL, "근접 공격으로도 깨짐")
	sim = RaidSim.new(db, "factory", _raid_loadout(), 1, _split_layout(Grid.WINDOW))
	sim.player.pos = Vector2(9.4, 8.5)
	Gunplay.shoot(sim, sim.player.pos, Vector2.RIGHT, Gunplay.loaded(sim, "primary"), 0.0, -1)
	sim.tick(dt, {})
	check(pane.call(sim) == Grid.WINDOW and sim.events.any(func(e): return e.type == "impact" and e.surface == "wall"), "옆 벽에 맞은 총알은 창을 안 깸")

	# 위층: 수평으로 쏜 총알은 유리를 깨고 창밖의 땅 위를 지나간다
	var T := _tower_layout()
	Grid.put_side(T.walls, T.size, Vector2i(14, 24 + 11), Vector2i.RIGHT, Grid.WINDOW)
	sim = RaidSim.new(db, "factory", _raid_loadout(), 1, T)
	sim.player.pos = Vector2(12.5, 24 + 11.5)
	sim.enemies = [_idle_enemy(Vector2(20.5, 11.5), Vector2.LEFT)]
	Gunplay.shoot(sim, sim.player.pos, Vector2.RIGHT, Gunplay.loaded(sim, "primary"), 0.0, -1)
	broke = 0
	var sparks := 0
	for i in 20:
		sim.tick(dt, {})
		broke += glass.call(sim)
		sparks += sim.events.filter(func(e): return e.type == "enemy_hit").size()
	check(broke == 1 and sparks == 0 and sim.enemies[0].hp == 80.0, "위층 창밖으로 수평으로 쏜 총알은 땅의 적 위로 지나감")

	# 위층 창으로 바깥 땅이 보인다. 벽 너머, 아래층 안, 맨 땅에서 위층 안은 여전히 안 보인다
	T = _tower_layout()
	Grid.put_side(T.walls, T.size, Vector2i(14, 24 + 11), Vector2i.RIGHT, Grid.WINDOW)
	sim = RaidSim.new(db, "factory", _raid_loadout(), 1, T)
	sim.player.pos = Vector2(14.5, 24 + 11.5)
	sim.player.facing = Vector2.RIGHT
	var sees := func(x: float, y: float) -> bool: return Senses.can_see(sim, Vector2(x, y))
	check(sees.call(20.5, 11.5) and not sees.call(16.5, 8.5) and not sees.call(8.5, 20.5), "2층 창으로 보이는 땅만 보임")
	check(sees.call(12.5, 24 + 11.5) and not sees.call(12.5, 11.5) and not sees.call(12.5, 48 + 11.5), "건물 안은 같은 층만 보임")
	var lit: PackedVector2Array = Senses.vision_polygon(sim)
	check(Geometry2D.is_point_in_polygon(Vector2(20.5, 11.5), lit) and not Geometry2D.is_point_in_polygon(Vector2(16.5, 8.5), lit), "밝아지는 자리도 같음")
	sim.enemies = [_idle_enemy(Vector2(20.5, 11.5), Vector2.LEFT)]
	sim.enemies[0].id = "target_dummy"
	sim.tick(dt, {})
	check(sim.enemies[0].seen and Gunplay.auto_target(sim, 30.0, Vector2.RIGHT) == 0, "창밖 땅의 적이 보이고 겨눠짐")
	Interact.shatter(sim, Vector2i(14, 24 + 11), Vector2i.RIGHT, true)
	check(sees.call(20.5, 11.5), "깨진 창으로도 보임")
	sim.player.pos = Vector2(20.5, 11.5)
	sim.player.facing = Vector2.LEFT
	check(sees.call(16.5, 11.5) and not sees.call(13.5, 11.5) and not sees.call(13.5, 24 + 11.5), "땅에서는 위층 창 안이 안 보임")

	# 생성 지도: 창은 건물 바깥벽에만, 잠긴 방에는 없고, 다른 건물에는 층마다 있다
	var inside := 0
	var vault := 0
	var least := 999
	for seed in 12:
		var rng := RandomNumberGenerator.new()
		rng.seed = seed
		var m := MapGen.generate(db.maps.factory, rng)
		for b in m.buildings:
			for f in b.floors:
				var part := Rect2i(b.rect.position + Vector2i(0, m.rows * f), b.rect.size)
				var n := 0
				for i in part.get_area():
					var c := part.position + Vector2i(i % part.size.x, i / part.size.x)
					for dir in MapGen.SIDES:
						if Grid.side(m.walls, m.size, c, dir) == Grid.WINDOW:
							n += 1
							inside += 1 if part.has_point(c + dir) else 0
				if b.kind == "vault":
					vault += n
				else:
					least = mini(least, n)
	check(inside == 0 and vault == 0 and least >= 2, "창은 바깥벽에만, 층마다 %d칸 이상, 잠긴 방에는 없음" % least)

	# 규칙성: 모든 건물의 크기가 BAY의 배수이고, 창은 BAY마다 가운데 두 칸, 위아래 층의 벽·방문·창이 같은 자리
	# (1층은 출입구와 로비만큼 트인다)
	var uneven := 0
	var askew := 0
	for seed in 12:
		var rng := RandomNumberGenerator.new()
		rng.seed = seed
		var m := MapGen.generate(db.maps.factory, rng)
		var leaves := {}
		for d in m.doors:
			leaves[[d.cell, d.dir]] = true
			leaves[[d.cell + d.dir, -d.dir]] = true
		var kind := func(c: Vector2i, dir: Vector2i) -> int: return Grid.DOOR if leaves.has([c, dir]) else Grid.side(m.walls, m.size, c, dir)
		for b in m.buildings:
			uneven += 0 if b.rect.size.x % MapGen.BAY == 0 and b.rect.size.y % MapGen.BAY == 0 else 1
			for dir in MapGen.SIDES:
				var row := MapGen.face(b.rect, dir)
				for k in row.size():
					var top: int = kind.call(row[k] + Vector2i(0, m.rows * (b.floors - 1)), dir)
					if b.kind != "vault" and b.floors > 1 and not MapGen.in_well(b, row[k]):
						uneven += 0 if (top == Grid.WINDOW) == (k % MapGen.BAY in [1, 2]) else 1
			for i in b.rect.get_area():
				var c: Vector2i = b.rect.position + Vector2i(i % b.rect.size.x, i / b.rect.size.x)
				if MapGen.in_well(b, c):
					continue
				for f in b.floors - 1:
					for dir in MapGen.SIDES:
						var low: int = kind.call(c + Vector2i(0, m.rows * f), dir)
						var high: int = kind.call(c + Vector2i(0, m.rows * (f + 1)), dir)
						askew += 0 if low == high or (f == 0 and low == Grid.OPEN) else 1
	check(uneven == 0, "건물 크기는 4m의 배수, 창은 4m마다 2m")
	check(askew == 0, "위아래 층의 방 벽·방문·창이 같은 자리")

	# 화면: 유리는 칸마다 한 장, 깨지면 그 장만 사라진다
	sim = RaidSim.new(db, "factory", _raid_loadout(), 1, T)
	Grid.put_side(T.walls, T.size, Vector2i(14, 24 + 11), Vector2i.RIGHT, Grid.WINDOW)
	Grid.put_side(T.walls, T.size, Vector2i(14, 24 + 12), Vector2i.RIGHT, Grid.WINDOW)
	var blocks := RaidBlocks.new()
	blocks.setup(sim.layout, sim.doors)
	check(blocks._panes.size() == 2, "창 한 칸에 유리 한 장")
	Interact.shatter(sim, Vector2i(15, 24 + 11), Vector2i.LEFT, false)
	blocks.shatter(sim.events[-1].cell, sim.events[-1].dir)
	check(blocks._panes.keys() == [Vector3i(15, 24 + 12, -1)], "깨진 장만 사라짐")
	blocks.free()


## 건물 하나(3층)만 있는 고정 지도. 위층은 격자에서 rows줄씩 아래. 계단실은 (6, 5)부터 가로 4 × 세로 5칸
func _tower_layout(wide := 24, floors := 3) -> Dictionary:
	var L := _room_layout(wide, 24 * floors)
	for i in range(wide * 24, L.walls.size()):
		L.walls[i] = Grid.WALL
	for x in wide:
		_set_cell(L, x, 23, Grid.WALL)
	L.extracts = [Vector2i(20, 20)]
	L.rows = 24
	var b := {"kind": "house", "rect": Rect2i(5, 5, 10, 9), "floors": floors, "stairs": [Vector2i(6, 5)]}
	L.buildings = [b]
	for f in floors:
		MapGen.shell(L.walls, L.size, Rect2i(b.rect.position + Vector2i(0, 24 * f), b.rect.size))
		MapGen.stairwell(L.walls, L.size, Vector2i(6, 5 + 24 * f), f, floors)
	for x in [10, 11]:  # 남쪽 출입구
		Grid.put_side(L.walls, L.size, Vector2i(x, 13), Vector2i.DOWN, Grid.OPEN)
	return L


## 0.54 위층에서 창 너머 아래층으로 던지기와 튕김
func _test_throw_054() -> void:
	var T := _tower_layout(44)
	Grid.put_side(T.walls, T.size, Vector2i(14, 24 + 11), Vector2i.RIGHT, Grid.WINDOW)
	Grid.put_side(T.walls, T.size, Vector2i(14, 48 + 11), Vector2i.RIGHT, Grid.WINDOW)
	T.buildings.append({"kind": "house", "rect": Rect2i(24, 5, 8, 9), "floors": 2, "stairs": []})  # 옆 건물: 두 층의 창이 마주 본다
	for f in 2:
		MapGen.shell(T.walls, T.size, Rect2i(24, 5 + 24 * f, 8, 9))
		Grid.put_side(T.walls, T.size, Vector2i(24, 24 * f + 11), Vector2i.LEFT, Grid.WINDOW)
	var sim := RaidSim.new(db, "factory", _raid_loadout(), 1, T)
	sim.player.facing = Vector2.RIGHT
	var land := func(at: Vector2, far: float) -> Vector2:  # at에서 far미터를 겨누면 터질 자리
		sim.player.pos = at
		return Throwables.spot(sim, "throw_frag", inverse_lerp(3.0, 14.0, far)).pos
	for f in [1, 2]:
		for back in [0.5, 2.5]:
			var from := Vector2(15.0 - back, 24 * f + 11.5)
			var hits: Array = [4.0, 6.0, 8.0].map(func(d): return land.call(from, d))
			check(range(3).all(func(i): return sim.floor_of(hits[i]) == 0 and absf(hits[i].x - from.x - [4.0, 6.0, 8.0][i]) < (0.1 if back < 1.0 else 2.6 if i == 0 else 0.6)) and hits[0].x < hits[1].x + 0.3, "%d층 창에서 %.1fm: 창 너머 땅에 떨어짐 %s" % [f + 1, back, hits])
	check(sim.floor_of(land.call(Vector2(9.5, 35.5), 4.0)) == 1 and land.call(Vector2(9.5, 35.5), 4.0).x < 15.0, "창에 못 미치면 내 층에 떨어짐")
	check(sim.floor_of(land.call(Vector2(14.0, 24 + 9.5), 10.0)) == 1, "창이 없는 벽 너머로는 못 던짐")
	var over := []
	for story in [1, 0]:
		sim.player.aim_story = story
		over.append(land.call(Vector2(14.5, 48 + 11.5), 14.0))
	check(over.map(func(p): return sim.floor_of(p)) == [1, 0] and over.all(func(p): return p.x > 24.0), "3층에서 옆 건물의 겨눈 층으로: %s" % [over])

	# 단층 지붕에 떨어지면 표시가 그려진 지붕의 윗면에 놓인다 (0.56.1. 지붕 속에 묻혀 안 보이던 것)
	var low := _tower_layout(44)
	Grid.put_side(low.walls, low.size, Vector2i(14, 24 + 11), Vector2i.RIGHT, Grid.WINDOW)
	low.buildings.append({"kind": "house", "rect": Rect2i(18, 5, 12, 12), "floors": 1, "stairs": []})
	MapGen.shell(low.walls, low.size, Rect2i(18, 5, 12, 12))
	var eaves := RaidSim.new(db, "factory", _raid_loadout(), 1, low)
	eaves.player.facing = Vector2.RIGHT
	eaves.player.pos = Vector2(14.5, 24 + 11.5)
	var top: Dictionary = Throwables.spot(eaves, "throw_frag", 0.6)
	check(top.way[-1].roof and is_equal_approx(top.y, Grid.STORY + 0.15), "단층 지붕 위의 표시: %.2f" % top.y)

	# 실제로 던지면 창을 깨고 보여 준 자리에서 터져 그 층의 적만 다친다. 창가의 나는 안전하다
	sim.loadout.backpack.append(Inventory.new_stack(db.items, "throw_frag", 3))
	var up := Vector2(14.5, 24 + 11.5)
	sim.player.aim_story = 0
	var goal: Vector2 = land.call(up, 6.0)
	sim.enemies = [_idle_enemy(goal + Vector2(1.5, 0), Vector2.RIGHT), _idle_enemy(Vector2(13.5, 11.5), Vector2.LEFT)]
	for e in sim.enemies:
		e.merge({"hp": 500.0, "hp_max": 500.0}, true)
	Throwables.launch(sim, "throw_frag", 3.0 / 11.0)
	var g: Dictionary = sim.throws[0]
	var track := []
	var bang := Vector2.INF
	for i in 60:
		sim.tick(1.0 / 30.0, {})
		if not sim.throws.is_empty():
			track.append(sim.floor_of(g.pos) * Grid.STORY + g.y)
		for ev in sim.events:
			if ev.type == "explosion":
				bang = ev.at
	check(bang.distance_to(goal) < 0.05 and sim.enemies[0].hp < 400.0 and sim.enemies[1].hp == 500.0 and sim.player.hp == float(db.rules.player.hp), "보여 준 자리에서 터져 그 층의 가까운 적만 다침: %s %s" % [bang, goal])
	check(Grid.side(T.walls, T.size, Vector2i(14, 24 + 11), Vector2i.RIGHT) == Grid.SILL and Grid.side(T.walls, T.size, Vector2i(14, 48 + 11), Vector2i.RIGHT) == Grid.WINDOW, "지나간 창만 깨짐")
	var peak: int = track.find(track.max())
	var floor_at: int = range(1, track.size() - 1).filter(func(i): return i > peak and track[i + 1] > track[i])[0]  # 처음 튀어 오르기 직전
	check(track[0] > 3.4 and track.max() > track[0] + 0.05 and peak > 1 and floor_at > peak and range(peak + 1, floor_at + 1).all(func(i): return track[i] < track[i - 1]) and track.slice(floor_at).max() > track[floor_at] + 0.15 and track[-1] < 0.25, "올랐다가 떨어져 바닥에서 튕기고 잦아듦 %s" % [track.slice(floor_at - 1)])

	# 튕김: 벽에 비스듬히 던지면 거울처럼 꺾이고, 낮게 구르면 엄폐물에 막히고, 높으면 넘어간다. 창턱 밑과 옆 건물 벽에도 튕긴다
	var L := _room_layout(40, 30)
	sim = RaidSim.new(db, "factory", _raid_loadout(), 1, L)
	sim.player.pos = Vector2(33.0, 10.5)
	sim.player.facing = Vector2(1, 1).normalized()
	var way: Array = Throwables.spot(sim, "throw_frag").way
	var turn: int = range(1, way.size() - 1).filter(func(i): return way[i + 1].flat.x < way[i].flat.x)[0]
	check(way.all(func(q): return q.flat.x < 39.0) and way[turn].flat.x > 38.8 and way[-1].flat.x < 38.0 and way[-1].flat.y > way[turn].flat.y + 1.0, "벽에 튕겨 옆으로 꺾임 %s -> %s" % [way[turn].flat, way[-1].flat])
	sim.player.pos = Vector2(5.5, 20.5)
	sim.player.facing = Vector2.RIGHT
	for x in [11, 17]:
		_set_cell(L, x, 20, Grid.COVER)
	check(Throwables.spot(sim, "throw_frag", 0.7).pos.x > 12.0 and Throwables.spot(sim, "throw_frag", 0.7).pos.x < 17.0, "높이 날면 엄폐물을 넘고, 구르다가는 막힘: %s" % Throwables.spot(sim, "throw_frag", 0.7).pos)
	Grid.put_side(L.walls, L.size, Vector2i(9, 5), Vector2i.LEFT, Grid.SILL)
	var shot := {"v": Vector2(4, 0), "up": 0.0, "sec": 1.0}
	check(Flight.path(sim, Vector2(8.0, 5.5), {"v": Vector2(1.5, 0), "up": 0.0, "sec": 1.0}, INF)[-1].flat.x < 9.0 and Flight.path(sim, Vector2(8.8, 5.5), shot, INF)[-1].flat.x > 9.0, "창턱 밑에서는 되돌아오고 위로는 넘어감")
	for i in 300:  # 어디서 어떻게 던져도 벽을 뚫지 않고 바닥에서 멈춘다
		var a := Vector2(5.5 + i % 7 * 4.0, 3.5 + i % 5 * 4.0)
		way = Flight.path(sim, a, Flight.aim(db.rules.player, Vector2.from_angle(i * 0.7) * 14.0), INF)
		if way.size() > Flight.MAX_STEPS or way[-1].y > 1.2 or way.any(func(q): return q.flat.x < 1.0 or q.flat.y < 1.0 or q.flat.x > 39.0 or q.flat.y > 29.0 or q.y < 0.1):
			check(false, "길이 벽을 뚫거나 멈추지 않음: %s -> %s" % [a, way[-1]])
			break


## 0.49 위층에서 내려다보는 땅: 눈과 창턱을 잇는 선이 땅에 닿는 곳부터 보인다. 창에 붙으면 가까운 땅까지, 물러나면 먼 땅만, 더 물러나면 아무것도
func _test_sill_049() -> void:
	var T := _tower_layout()
	Grid.put_side(T.walls, T.size, Vector2i(14, 24 + 11), Vector2i.RIGHT, Grid.WINDOW)
	var sim := RaidSim.new(db, "factory", _raid_loadout(), 1, T)
	sim.player.facing = Vector2.RIGHT
	var sees := func(x: float, y: float) -> bool: return Senses.can_see(sim, Vector2(x, y))
	var first := func(back: float) -> float:  # 창에서 back만큼 물러나 창밖으로 몇 m부터 보이는지
		sim.player.pos = Vector2(15.0 - back, 24 + 11.5)
		var x := 15.2
		while x < 24.0 and not sees.call(x, 11.5):
			x += 0.1
		return x - 15.0
	var near_sill := [0.4, 1.0, 1.5, 3.0].map(first)
	check(absf(near_sill[0] - 1.9) < 0.15 and absf(near_sill[1] - 4.7) < 0.15 and absf(near_sill[2] - 7.1) < 0.15 and near_sill[3] >= 9.0, "창에서 물러날수록 가까운 땅이 창턱에 가림: %s" % [near_sill])
	sim.player.pos = Vector2(14.0, 24 + 11.5)
	var pts := Senses.vision_polygon(sim)
	var dark := Senses.below_sill(sim, Senses.eye(sim), pts)
	var i: int = range(pts.size()).reduce(func(a, b): return a if absf(pts[a].y - 11.5) < absf(pts[b].y - 11.5) and pts[a].x > 15.0 else b)
	check(absf(dark[0][i].x - 15.0) < 0.05 and absf(dark[1][i].x - 19.7) < 0.1 and pts[i].x > 20.0, "바닥의 그림자도 같은 자리에: %s" % [[dark[0][i], dark[1][i], pts[i]]])
	check(sees.call(12.5, 24 + 11.5), "방 안은 그대로 보임")
	sim.player.pos = Vector2(12.5, 11.5)
	check(Senses.below_sill(sim, Senses.eye(sim), Senses.vision_polygon(sim)).is_empty(), "1층에서는 창턱이 가리지 않음")


## 0.51 층 사이의 시야와 사격: 보이면 맞고 맞힐 수 있으면 보인다. 창턱·담·바닥판·엄폐물, 자동 조준, 창가를 맡는 적, 계단으로 올라오는 적, 화면 표시
func _test_heights_051() -> void:
	var T := _tower_layout(44)
	Grid.put_side(T.walls, T.size, Vector2i(14, 24 + 11), Vector2i.RIGHT, Grid.WINDOW)
	for y in range(8, 15):  # 담: x = 22
		Grid.put_side(T.walls, T.size, Vector2i(22, y), Vector2i.LEFT, Grid.WALL)
	var sim := RaidSim.new(db, "factory", _raid_loadout(), 1, T)
	var up := Vector2(14.5, 24 + 11.5)  # 2층 창가 (창까지 0.5m)
	var foe := _idle_enemy(up, Vector2.RIGHT)
	foe.merge({"id": "target_dummy", "hp": 1e6, "hp_max": 1e6}, true)
	sim.enemies = [foe]
	var row := [16.5, 18.5, 21.0, 23.0, 25.0, 26.5, 30.0].map(func(x): return Vector2(x, 11.5))
	var hits := func(a: Vector2, b: Vector2) -> bool:
		foe.pos = b
		return Gunplay.trace(sim, Gunplay.muzzle(sim, a, Heights.slope(sim, a, b)), sim.toward(a, b).normalized(), 40.0, -1).hit == 0
	var want := [false, true, true, false, false, true, true]  # 창턱 밑, 보임, 담 바로 뒤(담까지 거리의 절반만큼), 다시 보임
	check(row.map(func(g): return Heights.sight(sim, up, g)) == want and row.map(func(g): return Heights.sight(sim, g, up)) == want, "창턱과 담: 위에서 보나 아래에서 보나 같음")
	check(row.slice(1).map(func(g): return hits.call(up, g)) == want.slice(1) and row.slice(1).map(func(g): return hits.call(g, up)) == want.slice(1), "보이는 사람은 양쪽 모두 맞힘, 담 뒤는 안전함")
	check(not Heights.sight(sim, row[6], Vector2(11.5, up.y)) and not hits.call(row[6], Vector2(11.5, 11.5)) and not Heights.sight(sim, up, up + Vector2(0, 24)) and not Heights.sight(sim, up, sim.flat(up) + Vector2(-1, 0)), "방 안쪽, 1층 벽 너머, 바로 위아래층은 막힘")
	check(not hits.call(Vector2(12.0, up.y), Vector2(20.0, 11.5)) and absf(Heights.ray(sim, Vector2(10.5, 20.0), 1.2, Vector2.UP, 0.1, 30.0) - 8.0) < 0.1 and absf(Heights.ray(sim, Vector2(11.5, 11.5), 6.0, Vector2.RIGHT, 0.5, 30.0) - 2.4) < 0.1, "창턱보다 낮으면 벽에, 올라가면 천장과 지붕에 막힘")

	# 바닥의 빛: 담 뒤의 그림자가 안 보이는 자리와 같다
	sim.player.pos = up
	sim.player.facing = Vector2.RIGHT
	var shade: Array = Senses.shadows(sim, Senses.eye(sim))
	check(row.slice(1).map(func(g): return not shade.any(func(p): return Geometry2D.is_point_in_polygon(g, p))) == want.slice(1) and row.map(func(g): return Senses.can_see(sim, g)) == want, "담의 그림자와 보이는 자리가 같음")
	sim.player.pos = Vector2(18.5, 11.5)
	check(Senses.shadows(sim, Senses.eye(sim)).is_empty() and Senses.can_see(sim, up) == false, "땅에서는 그림자가 따로 없고, 등 뒤의 창은 안 보임")

	# 총알: 창을 깨고 올라가 맞는다. 내려 쏘면 덜 막히고, 엄폐물은 그 바로 뒤만 지킨다. 올려 쏜 낮은 총알은 창턱에 걸린다
	var gun: Dictionary = Gunplay.loaded(sim, "primary")
	foe.pos = up
	Gunplay.shoot(sim, row[6], Vector2.LEFT, gun, 0.0, -1, 1.0, Heights.slope(sim, row[6], up))
	sim.bullets[0].cover_from = INF
	var seen := _run(sim, 1.0)
	check("glass" in seen and foe.hp < 1e6 and Grid.side(sim.layout.walls, sim.layout.size, Vector2i(14, 24 + 11), Vector2i.RIGHT) == Grid.SILL, "올려 쏜 총알이 유리를 깨고 맞힘")
	var low := {}
	for slope in [-0.1, 0.0, 0.1]:
		sim.bullets.clear()
		for i in 2000:
			Gunplay.shoot(sim, up if slope <= 0.0 else row[6], Vector2.RIGHT, gun, 0.0, -1, 1.0, slope)
		low[slope] = sim.bullets.filter(func(b): return b.cover_from < INF).size() / float(sim.bullets.size())
	sim.bullets.clear()
	check(absf(low[-0.1] - 0.3) < 0.04 and absf(low[0.0] - 0.6) < 0.04 and absf(low[0.1] - 0.6) < 0.04, "낮게 나는 총알의 비율: 내려 쏘면 절반 %s" % low)
	var down: Dictionary = Gunplay.muzzle(sim, up, Heights.slope(sim, up, row[6]))
	foe.pos = row[6]
	var past := func(x: int) -> int:  # 엄폐물이 x칸에 있을 때 낮은 총알이 무엇에 맞는지
		Grid.put(sim.layout.walls, sim.layout.size, Vector2i(x, 11), Grid.COVER)
		var hit: int = Gunplay.trace(sim, down, Vector2.RIGHT, 40.0, -1, Grid.OVER_COVER).hit
		Grid.put(sim.layout.walls, sim.layout.size, Vector2i(x, 11), Grid.OPEN)
		return hit
	check(past.call(28) == -2 and past.call(18) == 0, "내려오는 총알은 바로 앞의 엄폐물에만 걸림")
	foe.pos = up
	var rise := Gunplay.muzzle(sim, row[6], Heights.slope(sim, row[6], up))
	check(Gunplay.trace(sim, rise, Vector2.LEFT, 40.0, -1, Grid.OVER_COVER).hit == -2 and Gunplay.trace(sim, rise, Vector2.LEFT, 40.0, -1).hit == 0, "올라가는 낮은 총알은 창턱에 걸림")

	# 조준: 보이는 위층의 적은 저절로, 층을 고르면 그 층만. 지하에서는 높이 조준이 없다
	sim.player.pos = row[5]
	sim.player.facing = Vector2.LEFT
	foe.hp = 1e6
	for i in 40:
		sim.tick(0.03, {"aim": Vector2.LEFT})
	check(sim.top_story == 2 and foe.seen and sim.player.aim_story == 1 and absf(sim.player.slope - 0.2) < 0.01 and Gunplay.aim(sim).enemy == 0, "저절로 2층을 겨눔: %d층, 기울기 %.3f" % [sim.player.aim_story + 1, sim.player.slope])
	for i in 40:
		sim.tick(0.03, {"aim": Vector2.LEFT, "raise": -1 if i == 0 else 0})
	check(sim.player.story_pick == 0 and sim.player.slope == 0.0 and Gunplay.aim(sim).enemy == -1, "1층을 고르면 위층은 겨누지 않음")
	sim.tick(0.03, {})
	sim.player.pos = up
	sim.player.facing = Vector2.RIGHT
	for i in 40:
		sim.tick(0.03, {"aim": Vector2.RIGHT, "raise": -1 if i == 0 else 0})
	check(sim.player.aim_story == 0 and sim.player.slope < -0.05, "적이 없어도 아래층을 고르면 땅 쪽으로 기울임: %.3f" % sim.player.slope)

	# 위층의 적: 순찰 중에는 아래의 나를 지나치고, 총소리를 들은 뒤에는 한 명만 창가에서 쏜다(첫 발은 빗나감). 나머지는 내려온다
	var W := RaidSim.new(db, "factory", _raid_loadout(), 1, T)
	W.player.pos = row[5]
	W.player.facing = Vector2.LEFT
	W.enemies = [_idle_enemy(up, Vector2.RIGHT), _idle_enemy(Vector2(13.0, up.y), Vector2.RIGHT)]
	for e in W.enemies:
		e.merge({"id": "rifleman", "hp": 1e6, "hp_max": 1e6, "mag": 30, "gaze": Vector2.RIGHT}, true)
	_run(W, 2.0)
	check(W.enemies[0].seen and W.enemies.all(func(e): return e.state == "patrol"), "순찰하는 위층의 적은 아래의 나를 지나침")
	EnemyAI.hear_shot(W, W.player.pos, INF, W.player.pos)
	var shots := []
	var both := 0
	var came := false
	for i in 30 * 20:
		W.player.hp = 1e6
		W.enemies[0].shown = i > 90  # 처음 3초는 그 창이 화면 밖
		W.enemies[1].shown = W.enemies[0].shown
		var was: float = W.player.hp
		W.tick(1.0 / 30.0, {})
		both = maxi(both, W.enemies.filter(func(e): return e.window).size())
		came = came or W.floor_of(W.enemies[1].pos) == 0 or W.floor_of(W.enemies[0].pos) == 0
		for ev in W.events:
			if ev.type == "shot" and ev.by >= 0 and W.floor_of(W.enemies[ev.by].pos) == 1:
				shots.append([i, ev.by, W.bullets.filter(func(b): return b.by == ev.by)[-1]])
	check(both == 1 and came, "창가는 한 건물에 한 명, 나머지는 계단으로 내려옴")
	check(shots.size() > 3 and shots[0][0] > 90 and shots.all(func(s): return s[1] == shots[0][1]), "창가를 맡은 적만, 내 화면에 있을 때만 쏨: %d발" % shots.size())
	check(Geometry2D.get_closest_point_to_segment(sim.flat(W.player.pos), W.flat(shots[0][2].from), W.flat(shots[0][2].from) + shots[0][2].dir * 40.0).distance_to(W.player.pos) > float(db.rules.player.radius), "위에서 쏜 첫 발은 보고 있어도 빗나감")

	# 땅의 무리: 창가의 나를 쏘고, 오래 버티면 한 명이 계단으로 올라온다
	W = RaidSim.new(db, "factory", _raid_loadout(), 1, T)
	W.player.pos = up
	W.player.facing = Vector2.RIGHT
	W.enemies = [_idle_enemy(Vector2(26.5, 11.0), Vector2.LEFT), _idle_enemy(Vector2(27.5, 12.5), Vector2.LEFT)]
	for e in W.enemies:
		e.merge({"id": "rifleman", "hp": 1e6, "hp_max": 1e6, "mag": 30, "squad": 1}, true)
	var fired := 0
	var stormed := -1.0
	for i in 30 * 30:
		W.player.hp = 1e6
		W.tick(1.0 / 30.0, {})
		fired += W.events.filter(func(ev): return ev.type == "shot" and ev.by >= 0 and W.floor_of(W.enemies[ev.by].pos) == 0).size()
		if stormed < 0.0 and W.enemies.any(func(e): return W.floor_of(e.pos) == 1):
			stormed = i / 30.0
	check(fired > 5 and stormed > 3.0, "땅에서 창을 쏘다가(%d발) 한 명이 올라옴: %.1f초" % [fired, stormed])

	# 위층의 열린 엘리베이터: 안팎이 서로 보인다. 드론은 들어가지 않는다
	var L := RaidSim.new(db, "factory", _raid_loadout(), 1, _lift_layout())
	var l: Dictionary = L.lifts[0]
	l.merge({"at": 1, "goal": 1, "y": 1.0}, true)
	var cabin: Vector2 = Vector2(l.rect.get_center()) + Vector2(0, L.rows)
	var front: Vector2 = Lift.door_pos(L, l, 1) + Vector2(0, 1.5)
	L.player.pos = cabin
	L.player.facing = Vector2.DOWN
	var shut: bool = Senses.can_see(L, front)
	Lift._set_open(L, l, true)
	check(not shut and Senses.can_see(L, front) and Heights.clear(L, front, cabin) and Geometry2D.is_point_in_polygon(L.flat(front), Senses.vision_polygon(L)), "2층에서 열린 엘리베이터 문밖이 보이고 밝음")
	L.drone = {"stack": Inventory.new_stack(db.items, "drone_scout", 1), "pos": L.flat(front), "alt": Grid.STORY + 1.5, "facing": Vector2.UP, "story": 1, "state": "fly", "rise": false, "buzz": 9.0, "think": 0.0, "way": [], "goal": Vector3.ZERO}
	for i in 60:
		Drone.update(L, 1.0 / 30.0, {"move": Vector2.UP})
	check(not L.drone.is_empty() and L.drone.pos.y > l.rect.end.y - 0.01, "드론은 엘리베이터에 들어가지 않음")


## 0.51 화면: 보이는 적이 있는 위층만 비치고, 몇 층인지 적의 옆에 뜬다
func _test_heights_screen_051() -> void:
	var T := _tower_layout(44)
	Grid.put_side(T.walls, T.size, Vector2i(14, 24 + 11), Vector2i.RIGHT, Grid.WINDOW)
	T.enemies = [{"cell": Vector2i(14, 24 + 11), "id": "target_dummy"}]
	var raid := Raid.new()
	root.add_child(raid)
	raid.start(db, "factory", _raid_loadout(), null, 1, {}, T)
	raid.sim.player.pos = Vector2(26.5, 11.5)
	raid.sim.player.facing = Vector2.LEFT
	for i in 40:
		raid._physics_process(1.0 / 60.0)
		raid._process(1.0 / 30.0)
	var fades: Array = raid._blocks._houses[0].fades
	check(fades == [0.0, 0.0, 1.0, 1.0], "멀어도 보이는 적이 있는 층까지 열림: %s" % [fades])
	check(raid.hud._bars.items.any(func(b): return b.get("story", "") == "▲2층"), "적의 옆에 ▲2층")
	raid.sim.enemies[0].pos = Vector2(40.0, 20.0)
	for i in 60:
		raid._physics_process(1.0 / 60.0)
		raid._process(1.0 / 30.0)
	check(raid._blocks._houses[0].fades == [0.0, 0.0, 0.0, 0.0], "안 보이면 지붕과 외벽이 다시 섬")
	# 땅에서 3층을 고르면 그 건물이 3층까지, 놓으면 다시 닫힌다. 드론은 멀리서도 연다
	var hold := func(input: Dictionary, n := 60) -> Array:
		for i in n:
			raid.sim.tick(1.0 / 30.0, input if i > 0 or not input.has("raise") else {"aim": input.aim})
			input.erase("raise")
			raid._process(1.0 / 30.0)
		return raid._blocks._houses[0].fades.duplicate()
	raid.sim.tick(1.0 / 30.0, {"aim": Vector2.LEFT})
	raid.sim.tick(1.0 / 30.0, {"aim": Vector2.LEFT, "raise": 2})
	check(raid.sim.player.aim_story == 2 and hold.call({"aim": Vector2.LEFT}) == [0.0, 0.0, 0.0, 1.0] and raid._on_view(Vector2(12.5, 7.5 + 48)) and not raid._on_view(Vector2(24.5, 7.5 + 48)), "3층을 겨누면 멀어도 그 건물의 3층까지 보임")
	check(hold.call({}) == [0.0, 0.0, 0.0, 0.0], "겨누기를 그만두면 닫힘")
	raid.sim.player.pos = Vector2(22.5, 11.5)
	check(hold.call({}) == [0.0, 1.0, 1.0, 1.0], "8m 안으로 다가가면 1층이 보임")
	raid.free()


## 0.57 위층에서 아래로 겨누기: 창밖에 같은 높이의 것이 없으면 저절로 땅을, 스틱을 민 만큼 멀리. 올려 겨누는 것은 3층까지, 내려 겨누는 것은 몇 층에서든 땅까지
func _test_stairs_058() -> void:
	var sim := RaidSim.new(db, "factory", _raid_loadout(), 1, _tower_layout())  # 계단실은 (6, 5)부터 4 × 5칸, 서쪽 두 줄이 오르는 계단
	sim.enemies = [_idle_enemy(Vector2(1.5, 20.5), Vector2.LEFT)]
	var foe: Dictionary = sim.enemies[0]
	foe.merge({"id": "target_dummy", "hp": 1e6, "hp_max": 1e6}, true)
	var hits := func(a: Vector2, b: Vector2) -> bool:
		foe.pos = b
		return Gunplay.trace(sim, Gunplay.muzzle(sim, a, Heights.slope(sim, a, b)), sim.toward(a, b).normalized(), 40.0, -1).hit == 0
	# 보이면 맞고, 어느 쪽에서 보나 같다
	var odd := []
	for q in [["2층 계단 앞 - 아래 층계참", Vector2(9.5, 34.5), Vector2(7.5, 5.5), true], ["2층 계단 - 아래 계단", Vector2(8.5, 32.5), Vector2(7.0, 8.0), true],
			["2층으로 오르는 계단 - 1층 방", Vector2(8.3, 31.5), Vector2(7.2, 10.8), true], ["층계참 - 층계참", Vector2(8.7, 29.7), Vector2(6.8, 5.7), true],
			["2층 방 - 1층 방", Vector2(8.5, 36.5), Vector2(8.5, 11.5), false], ["2층 방 안쪽 - 아래 계단", Vector2(13.5, 32.5), Vector2(7.0, 8.0), false],
			["3층 계단 앞 - 1층 계단", Vector2(7.0, 58.5), Vector2(7.0, 8.0), false], ["3층 뚫린 곳 앞 - 2층 계단", Vector2(7.0, 58.4), Vector2(7.0, 32.0), true],
			["3층 뚫린 곳 앞 - 2층 방", Vector2(7.0, 58.4), Vector2(7.0, 35.5), false], ["2층 방 - 내려가는 층계참", Vector2(8.5, 35.5), Vector2(8.5, 29.6), true]]:
		var seen: bool = Heights.sight(sim, q[1], q[2])
		if seen != q[3] or Heights.sight(sim, q[2], q[1]) != seen or hits.call(q[1], q[2]) != seen or hits.call(q[2], q[1]) != seen:
			odd.append(q[0])
	check(odd.is_empty(), "계단실로 위아래층이 보이고 맞음. 어긋난 곳: %s" % [odd])
	foe.pos = Vector2(8.5, 53.5)  # 2층에서 3층으로 오르는 계단
	check(absf(Heights.feet(sim, foe.pos) - 1.5 * Grid.STORY) < 0.01 and Heights.on_map(sim, Vector2(8.5, 8.0), Heights.feet(sim, Vector2(8.5, 32.0)) + 0.1) == Vector2(8.5, 32.0)
			and Heights.on_map(sim, Vector2(6.5, 8.0), Heights.feet(sim, Vector2(6.5, 32.0)) + 0.1) == Vector2(6.5, 32.0), "계단에 선 높이와 그 높이의 지도 자리")

	# 난간과 뚫린 곳은 지나다닐 수 없다
	sim.player.pos = Vector2(8.5, 32.5)
	_run(sim, 0.6, {"move": Vector2.LEFT})
	check(sim.floor_of(sim.player.pos) == 1 and sim.player.pos.x > 8.0, "계단 사이의 난간은 못 넘음")
	check(sim.astar.get_id_path(sim.point_id(Vector2i(6, 58)), sim.point_id(Vector2i(6, 34))).size() > 8, "3층에서 2층으로는 계단으로 돌아감")

	# 겨눌 적이 없을 때: 계단에서는 계단을 따라, 바로 막히면 그 너머의 층, 직접 고르면 그 층의 스틱을 민 거리
	var look := func(at: Vector2, dir: Vector2, push := 1.0, raise := 0) -> Array:
		foe.pos = Vector2(1.5, 20.5)
		sim.tick(0.03, {})
		sim.player.pos = at
		sim.player.facing = dir
		for i in 40:
			sim.tick(0.03, {"aim": dir.normalized() * lerpf(float(db.rules.controls.aim_dead), 1.0, push), "raise": raise if i == 5 else 0})
		var far: float = Gunplay.aim(sim).pos.distance_to(at)
		return [sim.player.aim_story, snappedf(sim.player.slope, 0.01), snappedf(far, 0.1)]
	var north := Vector2(8.5, 34.5)
	var flat: Array = look.call(north, Vector2.UP)
	check(flat[0] == 1 and flat[1] < -0.1 and look.call(Vector2(11.5, 34.5), Vector2.UP)[1] == 0.0, "2층에서 내려가는 계단을 겨누면 계단을 따라 기움: %s" % [flat])
	var across: Array = look.call(Vector2(8.8, 29.8), Vector2(-1, 0.3))
	check(across[0] == 0 and sim.player.aim_in, "층계참에서 맞은편을 겨누면 저절로 아래층: %s" % [across])
	check(look.call(Vector2(6.8, 5.8), Vector2(1, 0.3))[0] == 1, "아래 층계참에서 맞은편을 겨누면 저절로 위층")
	var over: Array = look.call(Vector2(7.0, 58.4), Vector2.UP)
	check(over[0] == 1 and over[1] < -0.2, "3층의 뚫린 곳 너머로는 저절로 2층: %s" % [over])
	var slopes := [0.02, 1.0].map(func(push): return look.call(Vector2(8.3, 31.5), Vector2(-0.35, 1), push, -1))
	check(slopes.all(func(q): return q[0] == 0) and slopes[0][1] < slopes[1][1], "직접 고르면 스틱을 민 만큼 멀리: %s" % [slopes])

	# 실제로 쏴서 맞히기: 자동 조준이 계단 아래의 적으로 기운다. 아래에서 위로도 같다
	for pair in [[Vector2(8.5, 32.5), Vector2(7.0, 8.5)], [Vector2(7.0, 8.5), Vector2(8.5, 32.5)]]:
		look.call(pair[0], sim.toward(pair[0], pair[1]))
		foe.pos = pair[1]
		foe.hp = 1e6
		for i in 40:
			sim.tick(0.03, {"aim": sim.toward(pair[0], pair[1]).normalized(), "fire": true})
		check(foe.seen and foe.hp < 1e6 - 50.0 and sim.player.aim_story == sim.floor_of(pair[1]), "계단으로 %s 사격: %.0f" % ["아래층" if pair[0].y > pair[1].y else "위층", 1e6 - foe.hp])

	# 적도 똑같이: 위층에서 순찰하던 적이 계단의 나를 알아보고, 창가를 맡지 않아도 쏜다
	var hall := RaidSim.new(db, "factory", _raid_loadout(), 1, _tower_layout())
	hall.enemies = [_idle_enemy(Vector2(8.5, 33.0), Vector2(-0.3, -1).normalized())]
	hall.enemies[0].id = "guard" if db.enemies.has("guard") else hall.enemies[0].id
	hall.enemies[0].shown = true
	hall.player.pos = Vector2(7.0, 6.5)
	var shot := false
	for i in 200:
		hall.tick(0.03, {})
		shot = shot or hall.events.any(func(e): return e.type == "shot" and e.by == 0 and hall.floor_of(e.from) == 1 and hall.floor_of(hall.player.pos) == 0)
	check(hall.enemies[0].state == "attack" and shot, "위층의 적이 계단으로 나를 쏨: %s" % hall.enemies[0].state)

	# 뚫린 곳으로 던진 수류탄은 아래 계단에 놓인다
	var way := Flight.path(sim, Vector2(7.0, 58.4), Flight.aim(db.rules.player, Vector2(0, -2.0), 1.0), INF)
	check(sim.floor_of(way[-1].pos) == 1 and absf(way[-1].y - Flight.R) < 0.01 and sim.flat(way[-1].pos).y < 10.0, "뚫린 곳으로 던지면 아래층 계단에: %s" % way[-1])


func _test_aim_down_057() -> void:
	var T := _tower_layout(60, 5)
	for f in range(1, 5):
		Grid.put_side(T.walls, T.size, Vector2i(14, 24 * f + 11), Vector2i.RIGHT, Grid.WINDOW)
	var sim := RaidSim.new(db, "factory", _raid_loadout(), 1, T)
	sim.enemies = [_idle_enemy(Vector2(1.5, 20.5), Vector2.LEFT)]
	var foe: Dictionary = sim.enemies[0]
	foe.merge({"id": "target_dummy", "hp": 1e6, "hp_max": 1e6}, true)
	var dead := float(db.rules.controls.aim_dead)
	var look := func(who: RaidSim, at: Vector2, push: float, raise := 0) -> Dictionary:  # at에서 스틱을 push만큼 밀고 0.9초
		who.tick(0.03, {})
		who.player.pos = at
		who.player.facing = Vector2.RIGHT
		for i in 30:
			who.tick(0.03, {"aim": Vector2.RIGHT * lerpf(dead, 1.0, push), "raise": raise if i == 5 else 0})
		return who.player
	var aim := func(at: Vector2, push: float, raise := 0) -> Dictionary: return look.call(sim, at, push, raise)
	for f in range(1, 5):
		var at := Vector2(14.6, 24 * f + 11.5)
		var first := 0.4 * (f * Grid.STORY + Heights.EYE) / (Heights.EYE - Grid.SILL_HEIGHT)  # 땅이 보이기 시작하는 거리
		var goes := []
		for push in [0.01, 0.5, 1.0]:
			var p: Dictionary = aim.call(at, push)
			goes.append(-f * Grid.STORY / p.slope)
			foe.pos = sim.flat(at) + Vector2(goes[-1], 0)
			if goes[-1] < 19.0:
				check(p.aim_story == 0 and Gunplay.aim(sim).enemy == 0, "%d층에서 스틱을 %d%% 밀면 그 거리의 땅을 맞힘: %.1fm" % [f + 1, push * 100, goes[-1]])
			foe.pos = Vector2(1.5, 20.5)
		check(absf(goes[0] - first) < 0.4 and absf(goes[1] - (first + 20.0) / 2.0) < 0.4 and absf(goes[2] - 20.0) < 0.2, "%d층: 땅이 보이기 시작하는 곳부터 사거리까지: %s (%.1f)" % [f + 1, goes, first])
	check(aim.call(Vector2(9.5, 24 + 11.5), 1.0).aim_story == 1 and aim.call(Vector2(14.6, 24 + 9.5), 1.0).aim_story == 1, "창에서 멀거나 벽을 보면 내 층 그대로")
	sim.tick(0.03, {})
	sim.player.facing = Vector2.RIGHT
	sim.player.pos = Vector2(14.6, 24 + 11.5)
	sim.tick(0.03, {"move": Vector2(0.3, 0)})
	check(sim.player.aim_story == 1, "겨누지 않고 걸을 때는 내 층")
	sim.tick(0.03, {})
	check(sim.player.aim_story == 1, "가만히 서 있을 때도 내 층")

	# 고를 수 있는 층: 땅에서는 3층까지, 5층에서는 1~5층 모두
	check(sim.top_story == 4 and aim.call(Vector2(30.5, 11.5), 1.0, 4).story_pick == 2 and sim.hud().top_story == 2, "땅에서 올려 겨누는 것은 3층까지: %d층" % (sim.player.story_pick + 1))
	var five := Vector2(14.6, 96 + 11.5)
	check(aim.call(five, 1.0, -9).story_pick == 0 and sim.hud().top_story == 4 and aim.call(five, 1.0, 1).story_pick == 1, "5층에서는 땅까지 내려 겨눔")
	sim.player.facing = Vector2.LEFT
	sim.player.pos = Vector2(30.5, 11.5)
	var spot := []
	for f in [2, 3]:
		foe.pos = Vector2(14.5, 24 * f + 11.5)
		for i in 10:
			sim.tick(0.03, {"aim": Vector2.LEFT} if i > 0 else {})
		spot.append(foe.seen and Gunplay.auto_target(sim, 28.0, Vector2.LEFT) == 0)
	check(spot == [true, false], "자동 조준도 3층까지: %s" % [spot])

	# 옆 건물: 같은 높이에 있으면 내 층 그대로, 3층에서 2층을 고르면 앞의 담과 상관없이 그 창으로
	T.buildings.append({"kind": "house", "rect": Rect2i(28, 5, 8, 9), "floors": 3, "stairs": []})
	for f in 3:
		MapGen.shell(T.walls, T.size, Rect2i(28, 5 + 24 * f, 8, 9))
		Grid.put_side(T.walls, T.size, Vector2i(28, 24 * f + 11), Vector2i.LEFT, Grid.WINDOW)
	for y in range(8, 15):
		Grid.put_side(T.walls, T.size, Vector2i(18, y), Vector2i.LEFT, Grid.WALL)
	var next := RaidSim.new(db, "factory", _raid_loadout(), 1, T)
	next.enemies = []
	var three := Vector2(14.6, 48 + 11.5)
	check(look.call(next, three, 1.0).aim_story == 2 and absf(Heights.front(next, three, Vector2.RIGHT, 2) - 13.4) < 0.01 and Heights.front(next, three, Vector2.RIGHT, 3) == INF, "옆 건물에 같은 층이 있으면 그대로 겨눔")
	check(look.call(next, three, 1.0, -1).aim_story == 1 and Gunplay.aim(next).pos.x > 28.5, "3층에서 옆 건물 2층의 창으로 들어감: %s" % Gunplay.aim(next).pos)
	check(look.call(next, Vector2(14.6, 96 + 11.5), 1.0).aim_story == 0, "더 높은 층에서는 옆 건물 위로 땅을 겨눔")


## 0.52: 스킬 트리 – 앞 스킬·레벨·크레딧 조건, 저장, 능력치가 실제 규칙과 레이드에 닿는지
func _test_skills_052() -> void:
	var nodes := Skills.all(db)
	check(db.skills.keys() == ["body", "skill", "survive"] and db.skills.values().all(func(s): return s.nodes.size() == 16), "스킬: 3페이지, 16개씩")
	var by := {}
	for n in nodes:
		by[n.id] = n

	# 조건: 앞 스킬 모두, 레벨, 크레딧
	var p := SaveCodec.new_profile(db)
	p.credits = 999999
	check(p.skills == [] and Skills.lack(p, db, by.body_1) == "" and Skills.lack(p, db, by.body_2) == "앞 스킬 먼저", "처음에는 첫 스킬만")
	var r := Skills.unlock(p, db, "body_1")
	check(r.ok and r.profile.skills == ["body_1"] and r.profile.credits == 999999 - int(by.body_1.credits) and p.skills == [], "해금: 크레딧을 쓰고 바로 열림, 원본은 그대로")
	check(Skills.unlock(r.profile, db, "body_1").reason == "해금함" and not Skills.unlock(p, db, "nothing").ok, "두 번 열거나 없는 스킬은 거부")
	p.skills = ["body_1", "body_2", "body_4"]
	p.xp = 9999999
	check(Skills.lack(p, db, by.body_6) == "앞 스킬 먼저", "갈래가 합쳐지는 곳은 한쪽만으로는 안 됨")
	p.skills.append_array(["body_3", "body_5"])
	check(Skills.lack(p, db, by.body_6) == "", "양쪽을 모두 열면 됨")
	p.xp = 0
	check(Skills.lack(p, db, by.body_6) == "레벨 %d부터" % int(by.body_6.level), "레벨 조건: %s" % Skills.lack(p, db, by.body_6))
	p.xp = 9999999
	p.credits = int(by.body_6.credits) - 1
	r = Skills.unlock(p, db, "body_6")
	check(r.reason == "크레딧 부족" and r.profile == p, "크레딧이 모자라면 그대로")

	# 48개를 적힌 순서대로 모두 열 수 있고, 값은 모두 더해진다
	p = SaveCodec.new_profile(db)
	p.xp = 9999999
	p.credits = 9999999
	for n in nodes:
		p = Skills.unlock(p, db, n.id).profile
	check(p.skills.size() == 48, "모두 열 수 있음: %d" % p.skills.size())
	var all := Skills.tune(db, p.skills)
	check(is_equal_approx(all.rules.player.hp, 250.0) and is_equal_approx(all.rules.base_carry_weight, 60.0) and all.rules.me.bag_slots == 5 and is_equal_approx(all.rules.vision.deg, 125.0)
		and is_equal_approx(all.rules.me.gun, 1.12) and is_equal_approx(all.rules.me.heal, 1.3) and is_equal_approx(all.rules.sell_price_mult, float(db.rules.sell_price_mult) * 1.1),
		"모두 열었을 때: 체력 %s, 중량 %s, 총기 %s" % [all.rules.player.hp, all.rules.base_carry_weight, all.rules.me.gun])
	check(db.rules.player.hp == 200 and all.items == db.items, "원본 규칙은 그대로, 규칙 말고는 함께 씀")
	check(_same(Skills.tune(db, []).rules, db.rules), "스킬이 없으면 규칙도 같음")
	check(is_equal_approx(Skills.tune(db, ["body_1"], {"hp": 3.0}).rules.player.hp, 630.0), "난이도 비율은 스킬까지 더한 값에 곱함")

	# 저장: 왕복, 예전 저장, 없어진 스킬
	p.skills = ["body_1", "skill_1"]
	check(SaveCodec.decode(SaveCodec.encode(p), db).profile.skills == ["body_1", "skill_1"], "저장 왕복")
	for odd in [null, {"a": 1}, ["gone", "body_1", "body_1", 3]]:
		var data: Dictionary = JSON.parse_string(SaveCodec.encode(p))
		if odd == null:
			data.erase("skills")
		else:
			data.skills = odd
		var back: Array = SaveCodec.decode(JSON.stringify(data), db).profile.skills
		check(back == (["body_1"] if odd is Array else []), "저장에 없거나 이상한 스킬: %s → %s" % [odd, back])

	# 명령: 열면 게임의 규칙이 바로 바뀌고 다시 켜도 남는다
	GameState.delete_slot(SAVE)
	var g := GameState.new()
	g.setup(db, SAVE)
	g.profile.credits = 5000
	check(g.unlock_skill("body_1").ok and is_equal_approx(g.db.rules.player.hp, 210.0) and not g.unlock_skill("body_6").ok, "unlock_skill: 규칙이 바로 바뀜")
	g.free()
	g = GameState.new()
	g.setup(db, SAVE)
	check(g.profile.skills == ["body_1"] and is_equal_approx(g.db.rules.player.hp, 210.0) and g.base_db.rules.player.hp == 200, "다시 켜도 그대로")
	g.free()
	GameState.delete_slot(SAVE)

	# 검증기
	for case in [
		[func(d): d.skills.body.nodes[5].after = ["body_9"], "skills/body_6: after는"],
		[func(d): d.skills.body.nodes[1].after = [], "skills/body_2: after는"],
		[func(d): d.skills.body.nodes[1].effect = {"luck": 1.0}, "skills/body_2: effect 'luck'"],
		[func(d): d.skills.body.nodes[1].effect = {}, "skills/body_2: effect 비어"],
		[func(d): d.skills.body.nodes[1].id = "body_1", "skills/body_1: 겹치는 id"],
		[func(d): d.skills.body.nodes[2].row = 1.0, "skills/body_3: 자리"],
		[func(d): d.skills.body.nodes[1].level = 99.0, "skills/body_2: level은"],
		[func(d): d.stats.hp.rules = ["player.hpp"], "stats/hp: rules의 'player.hpp'"],
		[func(d): d.stats["throw"].rules = ["player.throw_range.2"], "stats/throw: rules의"],
		[func(d): d.difficulty.custom.mine.append("luck"), "mine 'luck'"],
		[func(d): d.difficulty.custom.erase("range"), "range·mine이 있는 'custom'"],
	]:
		var bad: Dictionary = db.duplicate(true)
		case[0].call(bad)
		check(case[1] in _errs(bad), "검증기: %s\n   → %s" % [case[1], _errs(bad).left(200)])


func _same(a, b) -> bool:
	if a is Dictionary:
		return a.keys() == b.keys() and a.keys().all(func(k): return _same(a[k], b[k]))
	if a is Array:
		return a.size() == b.size() and range(a.size()).all(func(i): return _same(a[i], b[i]))
	return is_equal_approx(a, b) if a is float or a is int else a == b


## 0.52: 능력치마다 레이드에서 실제로 그만큼 달라지는지 (2배로 놓고 잰다). 적의 값은 그대로다
func _test_stats_in_raid_052() -> void:
	var L := _room_layout(40, 30)
	L.enemies = [{"cell": Vector2i(20, 15), "id": "scrapper"}]
	L.crates = [{"cell": Vector2i(5, 5), "table": "crate_common"}]
	var raid := func(scale := {}, skills := []):
		return RaidSim.new(Skills.tune(db, skills, scale), "factory", _raid_loadout(), 1, L)
	var plain = raid.call()
	var w: Dictionary = plain.defs.primary.weapon
	for k in [["gun", "damage"], ["head", "crit_mult"], ["range", "range"], ["bullet_speed", "bullet_speed"], ["spread", "spread_deg"], ["reload", "reload_sec"]]:
		var mine: Dictionary = raid.call({k[0]: 2.0}).defs.primary.weapon
		var others: Array = w.keys().filter(func(f): return f != k[1] and mine[f] != w[f])
		check(is_equal_approx(mine[k[1]], w[k[1]] * 2.0) and others.is_empty(), "내 총 %s 2배: %s → %s %s" % [k[0], w[k[1]], mine[k[1]], others])
	var armed := _raid_loadout()
	armed.equipment.melee = Inventory.new_stack(db.items, db.items.keys().filter(func(i): return db.items[i].get("weapon", {}).get("class") == "melee")[0], 1)
	var fists = RaidSim.new(Skills.tune(db, [], {"gun": 2.0, "melee": 3.0}), "factory", armed, 1, L)
	var knife: Dictionary = db.items[armed.equipment.melee.id].weapon
	check(is_equal_approx(fists.defs.melee.weapon.damage, float(knife.damage) * 3.0) and fists.db.items == db.items, "근접 피해 3배, 아이템 자료는 그대로")

	# 치료: 시간 절반, 양 2배 / 출혈 2배
	var med: Dictionary = db.items.bandage.consumable
	var sim = raid.call({"heal_time": 0.5, "heal": 2.0})
	sim.enemies.clear()
	sim.player.hp = 50.0
	sim.tick(0.01, {"heal": true})
	check(absf(sim.player.heal_left - float(med.use_sec) / 2.0) < 0.02 and sim.hud().progress.ratio < 0.05, "치료 시간 절반: %.2f" % sim.player.heal_left)
	_run(sim, float(med.use_sec) / 2.0 + 0.1)
	check(is_equal_approx(sim.player.hp, 50.0 + float(med.heal) * 2.0), "치료량 2배: %s" % sim.player.hp)
	var lost := func(scale: Dictionary) -> float:
		var s = raid.call(scale)
		s.enemies.clear()
		s.player.bleeding = true
		_run(s, 1.0)
		return float(s.rules.player.hp) - s.player.hp
	check(lost.call({}) > 0.5 and is_equal_approx(lost.call({"bleed": 2.0}), lost.call({}) * 2.0), "출혈 피해 2배")

	# 맞을 때 방어구가 닳는 양 / 수색·탈출 시간 / 배낭 칸 / 투척
	var worn := func(scale: Dictionary) -> float:
		var d := Skills.tune(db, [], scale)
		d.rules.headshot_chance = 0.0
		var lo := _raid_loadout()
		var id: String = db.items.keys().filter(func(i): return db.items[i].category == "armor")[0]
		lo.equipment.armor = Inventory.new_stack(db.items, id, 1)
		var s = RaidSim.new(d, "factory", lo, 1, L)
		var was: float = lo.equipment.armor.dur
		Gunplay.hit_player(s, db.items.rifle_r5.weapon, Vector2.RIGHT)
		return was - s.loadout.equipment.armor.dur
	check(worn.call({}) > 0.0 and is_equal_approx(worn.call({"wear": 0.5}), worn.call({}) / 2.0), "내 방어구 마모 절반: %s" % worn.call({}))
	sim = raid.call({"search": 0.5, "extract": 0.25})
	check(is_equal_approx(sim.crates[0].search_sec, plain.crates[0].search_sec / 2.0) and is_equal_approx(sim.map_def.extract_hold_sec, float(db.maps.factory.extract_hold_sec) / 4.0)
		and is_equal_approx(sim.map_def.body_search_sec, float(db.maps.factory.body_search_sec) / 2.0), "수색 시간 절반, 탈출 시간 1/4")
	var bagged := {"equipment": _raid_loadout().equipment, "backpack": [], "pouch": []}
	var bare := bagged.duplicate(true)
	bare.equipment.bag = null
	var roomy := Skills.tune(db, ["skill_5"])
	check(Loadout.capacity(bagged, roomy, "backpack") == Loadout.capacity(bagged, db, "backpack") + 2 and Loadout.capacity(bare, roomy, "backpack") == 0, "배낭 칸 +2, 배낭이 없으면 0")
	var boom := func(scale: Dictionary, warned: float) -> float:
		var s = raid.call(scale)
		s.player.pos = Vector2(4.5, 4.5)
		s.enemies = [_idle_enemy(Vector2(20.5, 15.5), Vector2.LEFT)]
		s.enemies[0].hp = 9999.0
		Throwables.toss(s, "throw_frag", Vector2(20.0, 15.5), Vector2(20.1, 15.5), warned)
		s.throws[0].t = 0.01  # 피하기 전에
		s.tick(1.0 / 30.0, {})
		return 9999.0 - s.enemies[0].hp
	check(boom.call({}, -1.0) > 1.0 and is_equal_approx(boom.call({"blast": 2.0}, -1.0), boom.call({}, -1.0) * 2.0), "내 수류탄 피해 2배: %s" % boom.call({}, -1.0))
	check(boom.call({}, 0.0) > 1.0 and boom.call({"blast": 2.0}, 0.0) == boom.call({}, 0.0), "적의 수류탄은 그대로")

	var far: Dictionary = Skills.tune(db, [], {"throw": 3.0}).rules.player
	var wide_yard := _room_layout(60, 24)
	var long_ = RaidSim.new(Skills.tune(db, [], {"throw": 3.0}), "factory", _raid_loadout(), 1, wide_yard)
	long_.player.pos = Vector2(5.5, 12.5)
	long_.player.facing = Vector2.RIGHT
	check(far.throw_range[1] == 42.0 and absf(Throwables.spot(long_, "throw_frag").pos.x - 47.5) < 0.1, "투척 거리 300%%: %.0fm도 떨어진 뒤에 터짐" % far.throw_range[1])

	# 드론 배터리
	var drain := func(scale: Dictionary) -> float:
		var s = _drone_raid()
		var d := Skills.tune(db, [], scale)
		s.db = d
		s.rules = d.rules
		s.tick(0.05, {"drone": true})
		var was: float = s.drone.stack.charge
		_run(s, 1.0)
		return was - s.drone.stack.charge
	check(drain.call({}) > 0.5 and is_equal_approx(drain.call({"drone": 2.0}), drain.call({}) / 2.0), "드론 배터리 2배: 1초에 %.2f" % drain.call({}))


## 0.52: 직접 설정의 양 끝(10%, 300%)에서도 레이드가 멀쩡히 돌아간다
func _test_custom_ends_052() -> void:
	var d: Dictionary = db.difficulty.custom
	var full := func(foes: float, me: float) -> Dictionary:
		var c := {}
		for k in RaidRules.enemy_keys(d):
			c[k] = foes
		for k in d.mine:
			c[k] = me
		return {"difficulty": "custom", "custom": c}
	check(RaidRules.enemy_keys(d).size() == 10 and d.mine.size() == 29 and RaidRules.mine(db, {"difficulty": "hard", "custom": {"hp": 3.0}}).is_empty(), "직접 설정이 아니면 내 능력치는 그대로")
	var hard := RaidRules.difficulty(db, full.call(3.0, 1.0))
	check(is_equal_approx(hard.enemy_hp, 3.0) and is_equal_approx(hard.enemy_shooters, 6.0) and is_equal_approx(hard.enemy_speed, 3.0), "300%%: %s" % hard)
	for foes in [0.1, 3.0]:
		for me in [0.1, 3.0]:
			var set: Dictionary = full.call(foes, me)
			var sim = RaidSim.new(Skills.tune(db, [], RaidRules.mine(db, set)), "factory", _raid_loadout(), 7, {}, RaidRules.difficulty(db, set))
			sim.player.hp = 1e9  # 죽어서 일찍 끝나지 않게
			var odd := []
			for i in 900:
				var way := Vector2.from_angle(i / 40.0)
				sim.tick(1.0 / 30.0, {"move": way * (1.0 if i % 200 < 120 else 0.4), "aim": way.rotated(0.4), "fire": i % 3 == 0, "roll": i % 90 == 0, "reload": i % 170 == 0, "interact": i % 50 == 0, "heal": i % 130 == 0})
				if not sim.player.pos.is_finite() or Grid.is_wall(sim.layout.walls, sim.layout.size, Vector2i(sim.player.pos.floor())) or not is_finite(sim.player.stamina) or sim.player.stamina < 0.0:
					odd.append("내 자리 %s" % sim.player.pos)
				for e in sim.enemies:
					if not e.pos.is_finite() or not is_finite(e.hp) or Grid.is_wall(sim.layout.walls, sim.layout.size, Vector2i(e.pos.floor())):
						odd.append("%s %s" % [e.id, e.pos])
				if not odd.is_empty():
					break
			check(odd.is_empty() and sim.enemies.size() > 0, "적 %d%%, 나 %d%%: 30초 동안 이상 없음 %s" % [foes * 100, me * 100, odd.slice(0, 3)])
	# 적의 이동 속도, 함께 쏘는 수가 1 아래로는 내려가지 않는 것
	var walked := func(speed: float) -> float:
		var c := {"difficulty": "custom", "custom": {"enemy_speed": speed}}
		var s = RaidSim.new(db, "factory", _raid_loadout(), 1, _room_layout(60, 20), RaidRules.difficulty(db, c))
		s.player.pos = Vector2(40.5, 10.5)
		s.enemies = [_idle_enemy(Vector2(50.5, 10.5), Vector2.LEFT)]
		while s.enemies[0].state != "attack" or s.enemies[0].pos.x > 50.0:  # 나를 알아보고 달려들기 시작할 때부터
			s.tick(1.0 / 30.0, {})
		var from: float = s.enemies[0].pos.x
		_run(s, 0.5)
		return from - s.enemies[0].pos.x
	check(walked.call(1.0) > 1.0 and absf(walked.call(2.0) / walked.call(1.0) - 2.0) < 0.3, "적 이동 속도 200%%: 0.5초에 %.1fm → %.1fm" % [walked.call(1.0), walked.call(2.0)])
	var lone = RaidSim.new(db, "factory", _raid_loadout(), 1, _room_layout(20, 20), RaidRules.difficulty(db, {"difficulty": "custom", "custom": {"enemy_shooters": 0.1}}))
	lone.player.pos = Vector2(4.5, 10.5)
	lone.enemies = [_idle_enemy(Vector2(12.5, 10.5), Vector2.LEFT)]
	var aimed := false
	for i in 90:
		lone.tick(1.0 / 30.0, {})
		aimed = aimed or lone.enemies[0].turn
	check(aimed, "함께 쏘는 수를 10%로 낮춰도 한 명은 제대로 쏜다")
	# 스태미나가 아주 적어도 구를 수 있다
	var weak = RaidSim.new(Skills.tune(db, [], {"stamina": 0.1}), "factory", _raid_loadout(), 1, _room_layout(20, 20))
	weak.tick(1.0 / 30.0, {"move": Vector2.RIGHT, "roll": true})
	check(weak.player.roll_left > 0.0, "스태미나 10%로도 구름")


## 0.52: 스킬 화면과 직접 설정 화면
func _test_skill_screen_052() -> void:
	GameState.delete_slot(SAVE)
	var g := GameState.new()
	g.setup(db, SAVE)
	g.profile.credits = 1000
	var h := Hideout.new()
	root.add_child(h)
	h.bind(g, db, null)
	h.open_page("skills")
	var node := func(id: String) -> Button: return h.find_child(id, true, false)
	check(_find_button(h, "신체 강화\n0 / 16") != null and _find_button(h, "스킬 강화\n0 / 16") != null and _find_button(h, "생존 스킬\n0 / 16") != null and not _find_button(h, "상인").visible, "스킬 화면: 페이지 버튼 셋, 탭은 숨김")
	check(db.base.stations.any(func(s): return s.page == "skills"), "거점에 스킬 강화대")
	var go := _find_button(h, "해금")
	check(go != null and not go.disabled, "첫 스킬이 골라져 있고 열 수 있음")
	go.pressed.emit()
	check(g.profile.skills == ["body_1"] and _find_button(h, "신체 강화\n1 / 16") != null and _find_button(h, "해금함").disabled, "해금 버튼")
	node.call("body_6").pressed.emit()
	check(_find_button(h, "앞 스킬 먼저").disabled, "잠긴 스킬은 버튼에 이유")
	node.call("body_2").pressed.emit()
	_find_button(h, "해금").pressed.emit()
	check(g.profile.skills == ["body_1", "body_2"] and g.profile.credits == 0, "두 번째 스킬")
	node.call("body_3").pressed.emit()
	check(_find_button(h, "크레딧 부족").disabled, "크레딧 부족")
	g.profile.credits = 700
	h.refresh()
	_find_button(h, "해금").pressed.emit()
	check(h.find_children("*", "Label", true, false).any(func(l): return "/ 43kg" in l.text), "소지 중량을 열면 화면 위 무게 한도도 바뀜")
	_find_button(h, "생존 스킬").pressed.emit()
	check(node.call("survive_1") != null, "페이지 바꾸기")
	h.open_page("gear")
	h.open_page("skills")
	check(node.call("survive_1") != null and _find_button(h, "생존 스킬").button_pressed, "다른 화면에 다녀와도 보던 페이지")
	check(SkillPage.effect_text(["body_1"], db, db.skills.body.nodes[5], "hp") == "최대 체력  210 → 220" and SkillPage.effect_text([], db, db.skills.skill.nodes[1], "recoil") == "반동  0% → -5%"
		and SkillPage.effect_text(["skill_3"], db, db.skills.skill.nodes[2], "fov") == "시야각  115°", "지금 → 다음 글: %s" % SkillPage.effect_text(["skill_3"], db, db.skills.skill.nodes[2], "fov"))
	for page in db.skills:
		for n in db.skills[page].nodes:
			for k in n.effect:
				check(("\"%s\"" % k) in FileAccess.get_file_as_string("res://scenes/ui/stat_icon.gd"), "그림 있음: %s" % k)
	h.free()
	g.free()
	GameState.delete_slot(SAVE)


## 0.25 비스듬한 카메라: 스틱을 민 화면 방향으로 걷고 겨눈다. 피격 표시와 탈출 화살표도 화면 방향이다
func _test_view_025() -> void:
	var L := _room_layout(40, 40)
	L.spawn = Vector2i(20, 20)
	L.extracts = [Vector2i(37, 4)]
	L.enemies = [{"cell": Vector2i(20, 28), "id": "target_dummy"}]
	L.map = db.maps.factory
	var raid := Raid.new()
	root.add_child(raid)
	raid.start(db, "factory", _raid_loadout(), null, 1, {}, L)
	var sim = raid.sim
	var cam: Camera3D = raid._cam
	check(is_equal_approx(rad_to_deg(cam.rotation.y), 25.0) and is_zero_approx(cam.rotation.z), "카메라는 옆으로 25도, 수평은 유지")
	var on_screen := func(v: Vector2) -> Vector2:  # 지도 방향 -> 화면 방향 (카메라의 오른쪽 축과 아래쪽)
		var w := Vector3(v.x, 0, v.y)
		return Vector2(w.dot(cam.basis.x), w.dot(cam.basis.x.cross(Vector3.UP))).normalized()
	var off := 0.0
	for dir in [Vector2.RIGHT, Vector2.DOWN, Vector2(-1, -1).normalized()]:
		var from: Vector2 = sim.player.pos
		for s in [raid.hud.controls.stick, raid.hud.controls.aim_stick]:
			s.press(s.home)
			s.drag(s.home + dir * TouchControls.STICK_RADIUS)
		for i in 10:
			raid._physics_process(1.0 / 30.0)
		off = maxf(off, maxf(on_screen.call(sim.player.pos - from).distance_to(dir), on_screen.call(sim.player.facing).distance_to(dir)))
		for s in [raid.hud.controls.stick, raid.hud.controls.aim_stick]:
			s.release()
	check(off < 0.02, "스틱을 민 화면 방향 그대로 걷고 겨눔 (어긋남 %.3f)" % off)
	raid._process(1.0 / 30.0)
	check(raid.hud.fx.exit_dir != Vector2.ZERO and raid.hud.fx.exit_dir.distance_to(on_screen.call(sim.center(L.extracts[0]) - sim.player.pos)) < 0.01, "탈출 화살표는 화면에서 그쪽을 가리킴")
	var foe: Dictionary = sim.enemies[0]
	foe.id = "rifleman"
	foe.pos = sim.player.pos + Vector2(6, 0)
	foe.facing = Vector2.LEFT
	for i in 150:
		if raid.hud.fx._sounds.is_empty():
			raid._physics_process(1.0 / 30.0)
	check(not raid.hud.fx._sounds.is_empty() and absf(angle_difference(raid.hud.fx._sounds[0].angle, on_screen.call(foe.pos - sim.player.pos).angle())) < 0.2, "소리 표시는 화면에서 쏜 적 쪽")
	raid.queue_free()


## 0.24 지하 시설: 생성 규칙, 계단으로만 드나들기, 소리와 방향 안내, 빈 곳을 두르는 벽
func _test_under_024() -> void:
	var map: Dictionary = db.maps.factory
	var odd := 0        # 규칙에 어긋난 것
	var sealed := 0     # 걸어서 못 가는 칸이 있는 지도
	var leaky := 0      # 계단을 막아도 지하에 가는 지도
	var bare := 0       # 빈 곳과 맞닿은 경계 가운데 바닥부터 천장까지 벽이 서지 않은 것
	var shapes := {}
	for seed in 12:
		var rng := RandomNumberGenerator.new()
		rng.seed = seed
		var m := MapGen.generate(map, rng)
		var u: Dictionary = m.under
		var top: int = m.size.y - m.rows
		shapes[hash(m.walls.slice(top * m.size.x))] = true
		var hatches: Array = m.buildings.filter(func(b): return b.kind == "hatch")
		odd += 0 if u.stairs.size() in [2, 3] and hatches.map(func(b): return b.cellars[0]) == u.stairs and u.rooms.size() >= 4 else 1
		odd += u.rooms.filter(func(r): return r.size.x % MapGen.BAY != 0 or r.size.y % MapGen.BAY != 0).size()
		var loot: Array = m.crates.filter(func(o): return o.cell.y >= top)
		odd += 0 if loot.size() >= 4 and loot.size() <= int(map.under.crates[1]) else 1
		odd += loot.filter(func(o): return not u.rooms.any(func(r): return r.has_point(o.cell - Vector2i(0, top))) or m.doors.any(func(d): return o.cell in [d.cell, d.cell + d.dir])).size()
		var foes: Array = m.enemies.filter(func(o): return o.cell.y >= top)
		odd += 0 if foes.size() >= 1 and foes.size() <= int(map.under.enemies[1]) else 1
		odd += foes.filter(func(o): return u.stairs.any(func(s): return Rect2i(s.at, MapGen.WELL).grow(6).has_point(o.cell - Vector2i(0, top)))).size()

		var steps: Array = u.stairs.map(func(s): return s.at)
		for p in steps:  # 계단에서 나오는 길은 트여 있다
			for i in MapGen.WELL.x * 3:
				odd += 0 if Grid.at(m.walls, m.size, p + Vector2i(i % MapGen.WELL.x, MapGen.WELL.y + i / MapGen.WELL.x + top)) == Grid.OPEN else 1

		var probe: Dictionary = m.duplicate(true)
		probe.enemies = []
		probe.crates = []
		var want := {}  # 바깥벽이 있어야 할 경계의 가운데
		var empty := MapGen.voids(m.walls, m.size, m.rows, u, -1)
		for i in m.rows * m.size.x:
			var c := Vector2i(i % m.size.x, i / m.size.x)
			if empty.has(c):
				continue
			if Grid.at(m.walls, m.size, c + Vector2i(0, top)) == Grid.OPEN and not steps.any(func(p): return Rect2i(p, MapGen.WELL).has_point(c)):
				probe.crates.append({"cell": c + Vector2i(0, top)})
			for dir in MapGen.SIDES:
				if empty.has(c + dir) or not Rect2i(0, 0, m.size.x, m.rows).has_point(c + dir):
					want[Vector2(c) + Vector2(0.5, 0.5) + Vector2(dir) * 0.5] = true
					odd += 0 if Grid.side(m.walls, m.size, c + Vector2i(0, top), dir) == Grid.WALL or steps.any(func(p): return Rect2i(p, MapGen.WELL).has_point(c)) else 1
		sealed += 0 if MapGen.all_reachable(probe) else 1
		probe.crates = [loot[0]]
		for p in steps:
			for y in MapGen.LANDING:
				Grid.put_side(probe.walls, m.size, p + Vector2i(2, y), Vector2i.LEFT, Grid.WALL)
		leaky += 1 if MapGen.all_reachable(probe) else 0

		var blocks := RaidBlocks.new()
		blocks._layout = m
		blocks._rows = m.rows
		blocks._under_row = top
		blocks._over = m.walls.duplicate()
		blocks._solid = m.walls
		var walls: Array = blocks._dig(u, -1).filter(func(q): return q[1] == RaidBlocks.WALL).map(func(q): return _bounds(q[0]))
		for y in [0.1 - RaidBlocks.STORY, RaidBlocks.CEILING - 0.05]:
			bare += want.keys().filter(func(k): return not walls.any(func(w): return w.has_point(Vector3(k.x, y, k.y)))).size()
		blocks.free()
	check(odd == 0 and shapes.size() == 12, "지하: 계단 2~3, 4m 배수 방, 상자는 방 안, 적은 계단에서 멀리, 빈 곳 쪽에는 벽 (어긋남 %d)" % odd)
	check(sealed == 0 and leaky == 0, "지하의 모든 칸에 계단으로만 갈 수 있음")
	check(bare == 0, "빈 곳은 모두 바닥부터 천장까지 이어진 벽으로 막힘")

	# 걸어서 내려갔다 올라온다. 평면 위치와 화면 높이가 끊기지 않는다
	var sim = RaidSim.new(db, "factory", _raid_loadout(), 3)
	var foe: Dictionary = _idle_enemy(Vector2.ZERO, Vector2.UP)
	sim.enemies = []
	var p := Vector2(sim.layout.under.stairs[0].at)
	var blocks := RaidBlocks.new()
	root.add_child(blocks)
	blocks.setup(sim.layout, sim.doors)
	sim.player.pos = p + Vector2(3, 5.5)
	var jump := 0.0
	var drop := 0.0
	for up in [false, true]:
		for leg in [[Vector2.UP, 1.3], [Vector2.RIGHT if up else Vector2.LEFT, 0.6], [Vector2.DOWN, 1.3]]:
			for i in int(leg[1] * 30.0):
				var was: Vector2 = sim.flat(sim.player.pos)
				var high: float = blocks.height(sim.player.pos)
				sim.tick(1.0 / 30.0, {"move": leg[0]})
				jump = maxf(jump, was.distance_to(sim.flat(sim.player.pos)))
				drop = maxf(drop, absf(high - blocks.height(sim.player.pos)))
		check(sim.floor_of(sim.player.pos) == (0 if up else -1) and is_equal_approx(blocks.height(sim.player.pos), 0.0 if up else -RaidBlocks.STORY), "계단으로 %s" % ("지상에 올라옴" if up else "지하에 내려감"))
		if not up:
			check(sim.hud().extract_vec.is_equal_approx(p + Vector2(1, 5) - sim.flat(sim.player.pos)), "지하에서는 가까운 계단을 가리킴")
	check(jump < 0.21 and drop < 0.38, "오르내리는 동안 위치와 높이가 이어짐")

	# 다른 건물의 계단실 바로 밑에 있는 지하 칸도 바닥은 평평하다
	var flat_floor := true
	for r in sim.layout.under.rooms + sim.layout.under.halls:
		for i in r.get_area():
			var at := Vector2(r.position) + Vector2(i % r.size.x + 0.5, i / r.size.x + 0.5)
			flat_floor = flat_floor and blocks.height(at + Vector2(0, sim.under_row)) == -RaidBlocks.STORY
	check(flat_floor, "지하 방과 복도의 바닥 높이는 모두 같음")

	# 지상과 지하는 서로 안 들리고, 지하의 상자가 지상 건물의 지붕에 가려진 것으로 치지 않는다
	foe.pos = sim.player.pos + Vector2(2, 0)
	sim.enemies = [foe]
	sim.player.pos = p + Vector2(1, 6) + Vector2(0, sim.under_row)
	EnemyAI.hear(sim, sim.player.pos)
	sim.events.clear()
	Senses.noise(sim, foe, "shot")
	check(foe.state == "patrol" and sim.events.is_empty(), "땅은 소리를 막음")
	foe.pos = sim.player.pos + Vector2(3, 0)
	EnemyAI.hear(sim, sim.player.pos)
	check(foe.state == "search", "지하끼리는 들림")
	for i in 20:
		blocks.update(0.05, sim.flat(sim.player.pos), -1, 28.0, {})
	check(not blocks._outdoor.visible and blocks._cellars[0].node.visible and blocks._houses.all(func(h): return not h.layers.any(func(l): return l.visible)), "지하에서는 땅 위의 것이 모두 사라짐")
	check(not blocks.roofed(Vector2(sim.layout.buildings[0].rect.get_center())), "지하에서는 지붕을 따지지 않음")
	for i in 20:
		blocks.update(0.05, Vector2(1, 1), 0, 28.0, {})
	check(blocks._outdoor.visible and not blocks._cellars[0].node.visible, "계단에서 멀어지면 지하는 그리지 않음")
	blocks.free()

	# 쫓던 적은 지하까지 따라온다
	sim.player.pos = p + Vector2(3, 5.5)
	foe.pos = p + Vector2(2, 9.5)
	foe.state = "attack"
	foe.path = []
	_run(sim, 1.3, {"move": Vector2.UP})
	_run(sim, 0.6, {"move": Vector2.LEFT})
	foe.hp = 1000.0
	var hp: float = sim.player.hp
	sim.player.hp = 1e6
	_run(sim, 6.0, {"move": Vector2.DOWN})
	check(hp > 0.0 and sim.floor_of(sim.player.pos) == -1 and sim.floor_of(foe.pos) == -1, "쫓던 적이 지하까지 따라옴")


## 대형 건물(3층) 하나만 있는 고정 지도. 엘리베이터 칸은 (21, 6)부터 4 × 3칸, 문은 y = 9, 그 앞 두 줄이 문 앞 자리, 복도는 11~12줄
func _lift_layout() -> Dictionary:
	var L := _room_layout(44, 72)
	for i in range(44 * 24, L.walls.size()):
		L.walls[i] = Grid.WALL
	L.extracts = [Vector2i(40, 20)]
	L.rows = 24
	L.doors = []
	var b := {"kind": "large", "rect": Rect2i(5, 6, 32, 12), "floors": 3}
	MapGen._large(L.walls, L.size, 24, b, L.doors, RandomNumberGenerator.new())
	L.buildings = [b]
	return L


## 0.26 엘리베이터: 자리, 문 열기·닫기, 층 선택과 호출, 이동 중 막힘, 함께 타는 것들
func _test_lift_026() -> void:
	var odd := 0
	for seed in 12:
		var rng := RandomNumberGenerator.new()
		rng.seed = seed
		var m := MapGen.generate(db.maps.factory, rng)
		for b in m.buildings:
			odd += 0 if b.has("lift") == (b.kind == "large") else 1
			if not b.has("lift"):
				continue
			odd += 0 if b.stairs.all(func(p): return not Rect2i(p, MapGen.WELL).intersects(b.lift)) else 1
			for f in b.floors:
				for i in b.lift.get_area():  # 둘레는 벽, 남쪽 가운데 두 칸만 문
					var c: Vector2i = b.lift.position + Vector2i(i % b.lift.size.x, i / b.lift.size.x)
					for dir in MapGen.SIDES:
						var want := Grid.OPEN if b.lift.has_point(c + dir) else (Grid.DOOR if dir == Vector2i.DOWN and c.x - b.lift.position.x in [1, 2] else Grid.WALL)
						odd += 0 if Grid.side(m.walls, m.size, c + Vector2i(0, m.rows * f), dir) == want else 1
				var hall := Vector2i(b.lift.position.x + 1, b.lift.end.y + 1 + m.rows * f)
				odd += 0 if Grid.side(m.walls, m.size, hall, Vector2i.DOWN) == Grid.OPEN else 1
	check(odd == 0, "대형 건물마다 엘리베이터: 모든 층이 같은 자리, 남쪽 문만, 복도로 트임 (어긋남 %d)" % odd)

	var dt := 1.0 / 30.0
	var sim = RaidSim.new(db, "factory", _raid_loadout(), 1, _lift_layout())
	var l: Dictionary = sim.lifts[0]
	var shut := func(f: int) -> bool: return Grid.side(sim.layout.walls, sim.layout.size, Vector2i(22, 9 + 24 * f), Vector2i.UP) == Grid.DOOR
	sim.enemies = []
	sim.player.pos = Vector2(23.0, 9.6)
	check(sim.hud().can_interact and sim.hud().interact_label == "문 열기" and shut.call(0), "1층 문 앞: '문 열기'")
	sim.player.pos = Vector2(20.7, 9.6)
	check(sim.hud().lift == -1, "옆방에서는 벽 너머로 손이 안 닿음")
	sim.player.pos = Vector2(23.0, 9.6)
	sim.tick(dt, {"interact": true})
	check(l.open and not shut.call(0) and shut.call(1) and shut.call(2) and sim.hud().interact_label == "문 닫기", "문이 열리고 다른 층의 문은 닫힌 채")
	sim.tick(dt, {})
	sim.tick(dt, {"interact": true})
	sim.tick(dt, {})
	check(not l.open and shut.call(0), "밖에서 문 닫기")
	sim.tick(dt, {"interact": true})
	_run(sim, 0.4, {"move": Vector2.UP})
	check(Lift.inside(sim, l, sim.player.pos) and sim.hud().interact_label == "층 선택", "걸어 들어가면 '층 선택'")
	sim.tick(dt, {"interact": true})
	check(sim.events.any(func(e): return e.type == "lift" and e.index == 0), "안에서 누르면 층 선택 창")

	# 문간에 서 있으면 닫히지 않고, 비키면 닫혀 움직인다
	sim.player.pos = Vector2(22.6, 8.8)
	sim.events.clear()
	Lift.go(sim, l, 2)
	check(sim.events.any(func(e): return e.type == "lift_blocked"), "문간에 서 있으면 알림")
	_run(sim, 1.0)
	check(l.open and l.y == 0.0, "문간이 막히면 기다림")
	_run(sim, 0.3, {"move": Vector2.UP})
	check(not l.open and shut.call(0), "비키면 문이 닫힘")
	Lift.go(sim, l, 0)
	check(l.open and l.goal == 0, "움직이기 전에는 다시 열 수 있음")

	# 3층까지: 안에 있는 것은 함께 가고 밖은 그대로. 그동안 밖은 안 보이고 문도 안 열린다
	sim.player.pos = Vector2(23.0, 7.5)
	sim.enemies = [_idle_enemy(Vector2(22.0, 7.0), Vector2.RIGHT), _idle_enemy(Vector2(23.0, 11.5), Vector2.UP)]
	for e in sim.enemies:
		e.id = "target_dummy"
	sim.loadout.backpack = [Inventory.new_stack(db.items, "bandage", 1)]
	Bag.drop(sim, "backpack", 0)
	check(Senses.can_see(sim, sim.enemies[1].pos) == false or l.open, "문이 열려 있으면 밖이 보임")
	Lift.go(sim, l, 2)
	var last := 0.0
	var smooth := 0.0
	var seen := false
	var rode := 0
	var took := 0.0
	while l.at == 0 and took < 10.0:
		sim.tick(dt, {})
		took += dt
		smooth = maxf(smooth, absf(l.y - last))
		last = l.y
		if Lift.riding(sim) == 0:
			rode += 1
			seen = seen or sim.enemies[1].seen or Lift.label(sim, l) != Lift.BUSY
			Lift.go(sim, l, 1)  # 움직이는 동안에는 듣지 않는다
	var rule: Dictionary = db.rules.lift
	check(absf(took - rule.door_sec - rule.floor_sec * 2.0) < 0.1 and rode > 60 and smooth < 0.05, "문 닫힘 + 층당 시간만큼 걸려 고르게 움직임 (%.1f초)" % took)
	check(not seen, "움직이는 동안 밖의 적은 안 보이고 층 선택도 꺼짐")
	check(l.at == 2 and l.open and not shut.call(2) and shut.call(0) and shut.call(1), "도착하면 그 층의 문만 열림")
	check(sim.player.pos == Vector2(23.0, 7.5 + 48) and sim.enemies[0].pos == Vector2(22.0, 7.0 + 48) and sim.crates[-1].pos == Vector2(23.0, 7.5 + 48), "나, 안의 적, 버린 물건이 같은 자리로 함께 이동")
	check(sim.enemies[1].pos == Vector2(23.0, 11.5), "밖의 적은 그대로")
	_run(sim, 0.8, {"move": Vector2.DOWN})
	check(sim.floor_of(sim.player.pos) == 2 and sim.player.pos.y - 48 > 9.5, "3층으로 걸어 나감")

	# 아래층에서 부르면 문을 닫고 내려와 연다. 다른 층의 문은 그동안 막혀 있다
	sim.player.pos = Vector2(23.0, 9.6 + 24)
	sim.enemies = []
	check(sim.hud().interact_label == "호출", "칸이 없는 층: '호출'")
	sim.tick(dt, {"interact": true})
	_run(sim, 0.2, {"move": Vector2.UP})
	check(sim.hud().interact_label == Lift.BUSY and not sim.hud().can_interact and sim.player.pos.y - 24 > 9.0, "오는 동안 문은 막혀 있고 버튼은 꺼짐")
	_run(sim, 2.5)
	check(l.at == 1 and l.open, "부른 층에서 문이 열림")

	# 적은 닫힌 엘리베이터 문을 못 연다. 열려 있으면 쫓아 들어온다
	sim.player.pos = Vector2(23.0, 6.5 + 24)
	sim.enemies = [_idle_enemy(Vector2(23.0, 11.5 + 24), Vector2.UP)]
	sim.diff = sim.diff.duplicate()
	sim.diff.enemy_damage = 0.0
	check(EnemyAI.path_to(sim, sim.enemies[0], sim.player.pos) and sim.enemies[0].path[-1] == Vector2(23.5, 6.5 + 24), "열린 문으로 길이 이어짐")
	Lift.shut(sim, l)
	_run(sim, 2.0)
	check(not l.open and sim.enemies[0].pos.y - 24 > 9.3 and not Senses.can_see(sim, sim.enemies[0].pos), "닫힌 문 앞에서 막힘")
	sim.enemies = [_idle_enemy(Vector2(23.5, 9.5 + 24), Vector2.UP)]
	sim.enemies[0].path = [Vector2(23.5, 8.5 + 24)]
	EnemyAI.follow(sim, sim.enemies[0], 1.0, 3.0)
	check(sim.enemies[0].path.is_empty() and not l.open, "적은 가다가 닫힌 엘리베이터 문을 만나면 그 길을 버림")

	# 쫓던 적은 문 앞에서 놓치고, 도착 소리를 듣고 계단으로 따라 올라온다
	sim = RaidSim.new(db, "factory", _raid_loadout(), 1, _lift_layout())
	l = sim.lifts[0]
	sim.diff = sim.diff.duplicate()
	sim.diff.enemy_damage = 0.0
	Lift.go(sim, l, 0)
	sim.player.pos = Vector2(23.0, 8.0)
	sim.enemies = [_idle_enemy(Vector2(23.0, 11.5), Vector2.UP)]
	_run(sim, 1.5)
	Lift.go(sim, l, 2)
	_run(sim, 1.0)
	check(sim.enemies[0].state == "attack" and l.open and l.at == 0, "나를 때리려고 문간에 선 적 때문에 문이 안 닫힘")
	_run(sim, 0.5, {"move": Vector2.UP})
	_run(sim, 5.0)
	check(l.at == 2 and sim.floor_of(sim.enemies[0].pos) == 2, "안쪽으로 물러서면 적이 들어와 함께 올라감")
	Lift.go(sim, l, 0)
	sim.enemies = []
	_run(sim, 5.0)
	sim.enemies = [_idle_enemy(Vector2(23.0, 12.5), Vector2.UP)]
	_run(sim, 0.6)
	check(sim.enemies[0].state == "attack", "열린 문 너머로 적이 나를 봄")
	Lift.go(sim, l, 2)
	_run(sim, 2.0)
	check(sim.enemies[0].state == "search" and sim.enemies[0].pos.distance_to(Vector2(23.0, 9.5)) < 1.0, "문이 닫히면 놓친 적은 문 앞으로 옴")
	var chase := 0.0
	while sim.floor_of(sim.enemies[0].pos) < 2 and chase < 40.0:
		sim.tick(dt, {})
		chase += dt
	check(l.at == 2 and sim.floor_of(sim.enemies[0].pos) == 2, "쫓던 적이 계단으로 3층까지 따라옴 (%.0f초, 상태 %s)" % [chase, sim.enemies[0].state])
	Lift.go(sim, l, 1)
	sim.enemies = []
	_run(sim, 3.0)

	# 화면: 움직이는 동안에는 칸만 남고 건물·땅은 모두 걷힌다. 도착하면 그 층까지 돌아온다
	var blocks := RaidBlocks.new()
	blocks.setup(sim.layout, sim.doors, sim.lifts)
	var at := func() -> Vector2: return sim.flat(sim.player.pos)
	var car: MultiMeshInstance3D = blocks._cars[0][1]
	var leaf: Dictionary = blocks._leaves.filter(func(o): return o.door == l.doors[2])[0]
	sim.enemies = []
	blocks.update(1.0, at.call(), 1, 28.0, {}, -1)
	check(car.visible and car.multimesh.visible_instance_count == 1 and is_equal_approx(car.position.y, RaidBlocks.STORY), "서 있을 때는 그 층에 바닥만")
	check(_bounds(blocks._leaf(leaf.door, 0.0)[0]).get_center().x > 22.4 and _bounds(blocks._leaf(leaf.door, 1.0)[0]).end.x < 22.0, "문짝은 옆의 벽 속으로 미끄러짐")
	blocks.update(1.0, at.call(), 0, 28.0, {}, -1)
	check(not car.visible, "아래층에서는 위에 있는 칸을 그리지 않음")
	Lift.go(sim, l, 0)
	_run(sim, float(rule.door_sec) + 0.75)
	blocks.update(1.0, at.call(), 1, 28.0, {}, Lift.riding(sim))
	check(Lift.riding(sim) == 0 and car.visible and car.multimesh.visible_instance_count == -1 and not blocks._outdoor.visible \
			and blocks._houses.all(func(h): return h.layers.all(func(n): return not n.visible) and h.signs.all(func(row): return row.all(func(n): return not n.visible))), "이동 중에는 엘리베이터 칸만 남음")
	check(absf(blocks.height(sim.player.pos) - l.y * RaidBlocks.STORY) < 0.001 and l.y > 0.3 and l.y < 0.7, "나도 칸과 같은 높이로 움직임")
	_run(sim, 1.0)
	blocks.update(1.0, at.call(), 0, 28.0, {}, Lift.riding(sim))
	check(l.at == 0 and Lift.riding(sim) == -1 and blocks._outdoor.visible and blocks._houses[0].layers[0].visible and not blocks._houses[0].layers[1].visible, "도착하면 새 층이 나타남")
	blocks.free()
	var bad: Dictionary = db.duplicate(true)
	bad.rules.lift.floor_sec = 0
	check(_errs(bad).contains("lift.floor_sec"), "엘리베이터 시간 데이터 검사")


## 0.26 층 선택 창: 층 버튼과 문 열기·닫기가 실제로 엘리베이터를 움직인다
func _test_lift_screen_026() -> void:
	var L := _lift_layout()
	L.map = db.maps.factory
	var raid := Raid.new()
	root.add_child(raid)
	raid.start(db, "factory", _raid_loadout(), null, 1, {}, L)
	var sim = raid.sim
	var l: Dictionary = sim.lifts[0]
	var hud: RaidHud = raid.hud
	var tap := func(text: String) -> void:
		hud.controls.pads.interact.set_held(true)
		raid._physics_process(1.0 / 30.0)
		hud.controls.pads.interact.set_held(false)
		raid._physics_process(1.0 / 30.0)
		_find_button(hud.window.page, text).pressed.emit()
		raid._physics_process(1.0 / 30.0)
	sim.player.pos = Vector2(23.0, 7.5)
	Lift.go(sim, l, 0)
	tap.call("문 닫기")
	check(not l.open and not hud.window.is_open, "창의 '문 닫기'")
	tap.call("문 열기")
	check(l.open, "창의 '문 열기'")
	hud.show_lift(3, 0)
	check(_find_button(hud.window.page, "1층").disabled and not _find_button(hud.window.page, "2층").disabled, "지금 층의 버튼은 꺼짐")
	hud.window.close()
	tap.call("3층")
	for i in 60:
		raid._physics_process(1.0 / 30.0)
	raid._process(1.0 / 30.0)
	check(raid._ride == 0 and not raid._surface.visible and raid._sky.env.background_color == Raid.VOID and hud._progress_label.text == "3층으로 이동 중", "이동 중: 바깥은 빈 곳, 진행 표시")
	for i in 60:
		raid._physics_process(1.0 / 30.0)
	raid._process(1.0 / 30.0)
	check(l.at == 2 and l.open and raid._ride == -1 and raid._surface.visible and sim.floor_of(sim.player.pos) == 2, "3층에 도착해 문이 열림")
	raid.queue_free()


## 총마다 정해진 부착 칸, 어디에 있는 총이든 부착, 수치 표와 부착물 목록
func _test_modding_027() -> void:
	var guns: Array = db.items.values().filter(func(d): return d.has("weapon") and d.weapon.has("mag_size"))
	check(guns.all(func(d): return d.weapon.mod_slots.size() == int(db.rules.mod_slots_by_rarity[int(d.rarity) - 1])), "부착 칸 수는 등급이 정함")
	var by: Array = db.rules.mod_slots_by_rarity
	check(range(1, 5).all(func(i): return by[i] >= by[i - 1]) and by[3] > by[2] and by[2] > by[1] and by[1] > by[0], "등급이 높을수록 부착 칸이 많음: %s" % [by])
	var bad: Dictionary = db.duplicate(true)
	bad.items.pistol_p12.weapon.mod_slots = ["muzzle", "tactical"]
	bad.items.smg_v9.weapon.mod_slots = ["muzzle", "muzzle", "tactical", "mag"]
	bad.items.shotgun_s12.weapon.mod_slots = ["scope", "grip", "stock", "mag"]
	bad.items.mod_dot.mod.fits.append("pistol_x")
	bad.rules.quick_slots = 5
	var errs := _errs(bad)
	check(["pistol_p12: weapon.mod_slots", "smg_v9: weapon.mod_slots", "shotgun_s12: 'mag' 칸에", "'pistol_x'", "quick_slots"].all(func(t): return t in errs), "부착 칸 데이터 검사: " + errs)

	# 창고에 있는 총에도 달 수 있고, 앞 칸이 빠져 밀린 총의 자리를 돌려준다
	var p := _profile_with(["mod_silencer", "copper_wire", "pistol_p12"])
	var r := Loadout.attach(p, db, "stash", 0, {"src": "stash", "index": 2})
	check(r.ok and r.sel == {"src": "stash", "index": 1} and Loadout.at(r.profile, r.sel).mods == {"muzzle": "mod_silencer"}, "창고의 총에 부착: %s" % [r.get("sel")])
	check(not Loadout.attach(p, db, "stash", 0, {"src": "stash", "index": 1}).ok and not Loadout.attach(p, db, "stash", 9, {"src": "stash", "index": 2}).ok, "총이 아닌 것·없는 칸 거부")
	var off := Loadout.detach(r.profile, db, r.sel, "muzzle", "stash")
	check(off.ok and Inventory.count(off.profile.stash, "mod_silencer") == 1 and not Loadout.at(off.profile, r.sel).has("mods"), "창고의 총에서 떼기")

	var stats := HideoutLogic.gun_stats(Loadout.at(r.profile, r.sel), db)
	check(stats.filter(func(s): return s[2]).map(func(s): return s[0]) == ["탄속", "총소리"], "수치 표: 달라진 줄만 표시 %s" % [stats])
	var q := _profile_with(["pistol_p12", "mod_extmag", "mod_fastmag", "mod_extmag", "mod_dot"])
	var gun := {"src": "stash", "index": 0}
	check(HideoutLogic.mod_parts(q, db, gun, "").map(func(a): return a.args[1]) == [1, 2] and HideoutLogic.mod_parts(q, db, gun, "muzzle").is_empty(), "맞는 부착물만, 같은 것은 하나만")
	q = Loadout.attach(q, db, "stash", 1, gun).profile
	check(HideoutLogic.mod_parts(q, db, gun, "mag").map(func(a): return a.method) == ["detach", "attach", "attach"], "단 칸을 고르면 떼기가 먼저")
	check(HideoutLogic.guns(q, db) == [gun], "모딩할 총 목록")
	check(Loadout.mod_fits(db, "smg_k45", "mod_dot") and not Loadout.mod_fits(db, "smg_v9", "mod_dot"), "같은 종류의 총이라도 없는 칸에는 못 단다 (V9은 조준경 칸 없음)")
	for d in guns:
		check(d.weapon.mod_slots.all(func(s): return not HideoutLogic.mods_for(db, d.id, s).is_empty()), "%s: 칸마다 맞는 부착물이 있음" % d.id)


## 들고 있는 탄: 배낭·주머니·탄창·바닥
func _rounds(sim, id: String) -> int:
	var n := Inventory.count(sim.loadout.backpack + sim.loadout.pouch, id)
	for slot in sim.player.mag:
		n += int(sim.player.mag[slot]) if sim.player.ammo[slot] == id else 0
	for c in sim.crates:
		n += Inventory.count(c.items, id) if c.items != null else 0  # 아직 안 연 상자
	return n


## 레이드 중 장비 교체와 부착: 탄은 늘거나 줄지 않고, 수치가 바로 바뀐다
func _test_raid_gear_027() -> void:
	var L := _room_layout(16, 16)
	L.crates = [{"cell": Vector2i(3, 2), "table": "crate_common"}]
	var main := {"src": "slot", "slot": "primary"}
	var sim = RaidSim.new(db, "factory", _raid_loadout(), 1, L)
	sim.loadout.backpack.append(Inventory.new_stack(db.items, "mod_extmag", 1))
	check(Bag.gear(sim, "attach", ["backpack", 2, main]).ok and sim.player.mag.primary == 12, "확장 탄창을 달아도 든 탄은 그대로")
	sim.tick(1.0 / 30.0, {"reload": true})
	_run(sim, 3.0)
	check(sim.player.mag.primary == 18 and _rounds(sim, "ammo_9mm") == 30, "달고 재장전하면 18발")
	check(Bag.gear(sim, "detach", [main, "mag", "backpack"]).ok and sim.player.mag.primary == 12 and _rounds(sim, "ammo_9mm") == 30, "떼면 넘치는 탄은 배낭으로")

	# 총 바꾸기: 넣어 둔 탄은 돌아오고 새 총은 빈 탄창
	sim.loadout.backpack.append(Inventory.new_stack(db.items, "smg_v9", 1))
	var r: Dictionary = Bag.gear(sim, "equip", ["backpack", sim.loadout.backpack.size() - 1, "primary"])
	check(r.ok and r.sel == main and sim.player.mag.primary == 0 and _rounds(sim, "ammo_9mm") == 30 and sim.defs.get("primary").id == "smg_v9", "배낭의 총으로 교체")
	check(sim.loadout.backpack.any(func(s): return s.id == "pistol_p12") and not sim.loadout.has("loot"), "쓰던 총은 배낭으로")
	check(_shots(_run(sim, 0.3, {"fire": true})) == 0, "바꾼 총은 재장전 전에는 못 쏨")
	sim.tick(1.0 / 30.0, {"reload": true})
	_run(sim, 4.0)
	check(_shots(_run(sim, 0.3, {"fire": true})) > 0, "재장전하면 쏠 수 있음")

	# 해제: 다른 무기로 넘어가고, 다 벗으면 빈손. 상자가 닫혀 있으면 발밑에, 열려 있으면 상자로
	sim.loadout.equipment.melee = null
	Bag.gear(sim, "equip", ["backpack", sim.loadout.backpack.find_custom(func(s): return s.id == "pistol_p12"), "secondary"])
	var had := _rounds(sim, "ammo_9mm")
	var piles: int = sim.crates.size()
	check(Bag.gear(sim, "unequip", ["primary", "loot"]).ok and sim.player.slot == "secondary" and sim.crates.size() == piles + 1 \
			and sim.crates[-1].items.any(func(s): return s.id == "smg_v9") and _rounds(sim, "ammo_9mm") == had, "총 버리기: 발밑에, 탄은 배낭으로, 보조무기로 바뀜")
	Interact.open_crate(sim, 0)
	sim.crates[0].items = [Inventory.new_stack(db.items, "rifle_r5", 1)]
	check(Bag.gear(sim, "equip", ["loot", 0, "secondary"]).ok and sim.crates[0].items.size() == 1 and sim.crates[0].items[0].id == "pistol_p12", "상자의 총과 바로 맞바꾸기")
	check(Bag.gear(sim, "unequip", ["secondary", "loot"]).ok and sim.player.slot == "" and sim.hud().weapon == "무기 없음", "마지막 무기까지 상자에: 빈손")
	_run(sim, 0.2, {"fire": true, "reload": true, "swap": true})
	sim.close()

	# 가방: 물건이 든 채로는 벗거나 더 작은 것으로 못 바꾼다. 자리가 없으면 탄은 발밑에
	check(not Bag.gear(sim, "unequip", ["bag", "loot"]).ok and sim.loadout.equipment.bag != null, "물건이 든 배낭은 못 벗음")
	var full = RaidSim.new(db, "factory", _raid_loadout(), 1, _room_layout(16, 16))
	full.loadout.backpack = [Inventory.new_stack(db.items, "smg_v9", 1)]
	for i in 11:
		full.loadout.backpack.append(Inventory.new_stack(db.items, "copper_wire", 1))
	check(Bag.gear(full, "equip", ["backpack", 0, "primary"]).ok and _rounds(full, "ammo_9mm") == 12, "배낭이 가득해도 교체되고 탄은 남음")
	check(Inventory.count(full.loadout.pouch, "ammo_9mm") == 12, "배낭이 가득하면 주머니로")
	Bag.gear(full, "equip", ["backpack", 11, "primary"])
	full.player.mag.primary = 5
	full.player.ammo.primary = "ammo_9mm"
	full.loadout.pouch = [Inventory.new_stack(db.items, "copper_wire", 1), Inventory.new_stack(db.items, "copper_wire", 1)]
	check(Bag.gear(full, "equip", ["backpack", 11, "primary"]).ok and full.crates.size() == 1 and Inventory.count(full.crates[0].items, "ammo_9mm") == 5, "주머니도 가득하면 발밑에")
	full.outcome = "died"
	check(not Bag.gear(full, "unequip", ["primary", "loot"]).ok, "끝난 뒤에는 못 바꿈")

	# 산 시설(주머니 확장)이 레이드에서도 이어진다
	var p := SaveCodec.new_profile(db)
	p.facilities = {"pouch": 2}
	check(Loadout.capacity(RaidRules.deploy(p, db, "factory").loadout, db, "pouch") == Loadout.capacity(p, db, "pouch") and Loadout.capacity(p, db, "pouch") == 4, "넓힌 안전 주머니가 레이드에서도 4칸")


## 퀵슬롯: 등록·맞바꾸기·비우기, 저장, 레이드에서 쓰기
func _test_quick_027() -> void:
	var p := SaveCodec.new_profile(db)
	check(p.quick == ["", "", ""], "새 프로필은 빈 퀵슬롯 3칸")
	p = Loadout.set_quick(p, db, 0, "medkit").profile
	p = Loadout.set_quick(p, db, 1, "throw_smoke").profile
	check(Loadout.set_quick(p, db, 1, "medkit").profile.quick == ["throw_smoke", "medkit", ""], "이미 있는 물건은 두 칸을 맞바꿈")
	check(not Loadout.set_quick(p, db, 2, "ammo_9mm").ok and not Loadout.set_quick(p, db, 3, "medkit").ok and not Loadout.set_quick(p, db, 2, "gone").ok, "탄·없는 칸·없는 물건 거부")
	var back := SaveCodec.decode(SaveCodec.encode(p), db)
	check(back.ok and back.profile == p, "퀵슬롯 저장 왕복")
	for raw in ["x", 3, null, ["gone", "medkit", "medkit", 7, "bandage"]]:
		var d := SaveCodec.decode(JSON.stringify({"version": 1, "quick": raw}), db)
		check(d.ok and d.profile.quick == (["", "medkit", ""] if raw is Array else ["", "", ""]), "망가진 퀵슬롯 정리: %s" % [raw])

	# 정산: 레이드에서 바꾼 등록은 남는다. 앱이 꺼졌으면 출격 전 그대로
	var out := RaidRules.deploy(p, db, "factory")
	out.loadout.quick = ["bandage", "", ""]
	for o in ["extracted", "died", "abandoned"]:
		check(RaidRules.settle(out.profile, db, o, out.loadout).profile.quick == (p.quick if o == "abandoned" else ["bandage", "", ""]), "정산 뒤 퀵슬롯 (%s)" % o)

	# 레이드: 지정한 약은 바로 쓰고, 투척물은 바로 던진다
	var lo := _raid_loadout()
	lo.backpack.append_array(["medkit", "throw_frag", "throw_smoke"].map(func(id): return Inventory.new_stack(db.items, id, 1)))
	lo.quick = ["medkit", "throw_smoke", "painkiller"]
	var sim = RaidSim.new(db, "factory", lo, 1, _room_layout(16, 16))
	var q: Array = sim.hud().quick
	check(not q[0].enabled and q[1].enabled and not q[2].enabled and RaidSim.new(db, "factory", _raid_loadout(), 1, _room_layout(16, 16)).hud().quick == [{}, {}, {}], "퀵슬롯 버튼: 다치지 않으면 약 꺼짐, 없는 물건 꺼짐, 빈 칸 없음")
	sim.tick(1.0 / 30.0, {"quick": 0})
	check(sim.player.heal_left <= 0.0, "다치지 않았으면 약을 낭비하지 않음")
	sim.player.hp = 190.0
	sim.tick(1.0 / 30.0, {"quick": 0})
	check(sim.player.heal_item == "medkit" and sim.player.heal_left > 0.0, "붕대가 있어도 지정한 약을 씀")
	sim.tick(1.0 / 30.0, {"quick": 1})
	check(sim.throws.is_empty() and Inventory.count(sim.loadout.backpack, "throw_smoke") == 1, "치료하는 동안에는 던지지 않음")
	_run(sim, 8.0)
	check(sim.player.hp == float(db.rules.player.hp) and Inventory.count(sim.loadout.backpack, "bandage") == 2, "퀵슬롯 치료 끝")
	sim.tick(1.0 / 30.0, {"quick": 1})
	check(sim.throws.size() == 1 and sim.throws[0].id == "throw_smoke" and Inventory.count(sim.loadout.backpack, "throw_frag") == 1 and not sim.hud().quick[1].enabled, "앞에 수류탄이 있어도 지정한 것을 던짐")
	for i in [1, 2, -1]:
		sim.tick(1.0 / 30.0, {"quick": i})
	check(sim.throws.size() == 1 and sim.player.heal_left <= 0.0, "없는 물건과 빈 칸은 아무 일도 없음")


## 0.29 치료·투척 버튼(퀵슬롯과 함께)과 전투 연출: 피격 반짝임, 깎이는 체력 막대, 총구 빛, 가늘어지는 궤적
func _test_combat_fx_029() -> void:
	var L := _room_layout(40, 40)
	L.spawn = Vector2i(20, 20)
	L.enemies = [{"cell": Vector2i(26, 20), "id": "target_dummy"}]
	L.map = db.maps.factory
	var lo := _raid_loadout()
	lo.backpack.append_array(["throw_smoke", "throw_frag"].map(func(id): return Inventory.new_stack(db.items, id, 1)))
	lo.quick = ["throw_frag", "", ""]
	var raid := Raid.new()
	root.add_child(raid)
	raid.start(db, "factory", lo, load("res://skins/player.png"), 1, {}, L)
	var sim = raid.sim
	var hud: RaidHud = raid.hud
	raid._physics_process(1.0 / 60.0)
	var pad := func(id: String) -> Vector2: return hud.controls.pads[id].get_global_rect().get_center()
	check(not hud.controls.pads.heal.enabled and hud.controls.pads["throw"].text == "연막탄 1" and hud.controls.pads.quick1.text == "수류탄 1", "치료는 다쳐야 켜지고, 투척은 가방 앞쪽 것, 퀵 1은 지정한 것")
	for far in [6.0, 19.0]:  # 0.47: 화면에 보이는 적인지 시뮬레이션에 알린다
		sim.enemies[0].pos = sim.player.pos + Vector2(0, far)
		raid._process(1.0 / 60.0)
		check(sim.enemies[0].shown == (far < 10.0), "%dm 아래의 적이 화면에 보이는지" % far)
	sim.enemies[0].pos = Vector2(26.5, 20.5)
	sim.player.hp = 50.0
	raid._physics_process(1.0 / 60.0)
	_touch(hud, 0, pad.call("heal"), true)
	raid._physics_process(1.0 / 60.0)
	_touch(hud, 0, pad.call("heal"), false)
	check(sim.player.heal_item == "bandage" and sim.player.heal_left > 0.0, "치료 버튼: 지정하지 않아도 가진 약을 씀")
	sim.player.heal_left = 0.0
	for id in ["throw", "quick1"]:
		_touch(hud, 0, pad.call(id), true)
		raid._physics_process(1.0 / 60.0)
		check(hud.controls.throwing() == {"throw": "throw_smoke", "quick1": "throw_frag"}[id] and hud.controls.pads.cancel.visible, "누르는 동안 떨어질 자리: " + id)
		_touch(hud, 0, pad.call("cancel") if id == "throw" else pad.call(id), false)
		raid._physics_process(1.0 / 60.0)
		check(sim.throws.size() == (0 if id == "throw" else 1), "투척 버튼도 취소할 수 있음, 퀵 버튼은 제 것을 던짐")
	_touch(hud, 0, pad.call("throw"), true)
	raid._physics_process(1.0 / 60.0)
	var mark := func() -> float:
		raid._process(1.0 / 60.0)
		return Vector2(raid._throw_mark.position.x, raid._throw_mark.position.z).distance_to(sim.player.pos)
	check(hud.controls.reach() == 1.0 and absf(mark.call() - 14.0) < 0.1, "끌지 않으면 가장 멀리 %.1fm" % mark.call())
	var pull := func(k: float) -> void:
		var drag := InputEventScreenDrag.new()
		drag.position = pad.call("throw") + Vector2(TouchControls.STICK_RADIUS * k, 0)
		hud._input(drag)
		raid._physics_process(1.0 / 60.0)
	pull.call(2.0)
	check(hud.controls.reach() == 1.0, "끝까지 끌면 가장 멀리")
	pull.call(0.7)
	check(absf(hud.controls.reach() - 0.5) < 0.01 and absf(mark.call() - 8.5) < 0.2, "반쯤 끌면 반쯤 %.2f, 표시 %.1fm" % [hud.controls.reach(), mark.call()])
	_touch(hud, 0, pad.call("throw") + Vector2(TouchControls.STICK_RADIUS * 0.7, 0), false)
	raid._physics_process(1.0 / 60.0)
	var went: float = sim.throws[1].way[-1].pos.distance_to(sim.player.pos)
	check(absf(went - 8.5) < 0.2, "끈 만큼 날아감 %.1fm" % went)
	check(sim.throws.size() == 2 and sim.throws[1].id == "throw_smoke" and not hud.controls.pads["throw"].visible, "투척 버튼으로 던지고, 던질 것이 없으면 숨음")
	sim.throws.clear()

	# 궤적: 어느 방향으로 쏴도 총알 뒤로 곧게 늘어나고, 멈춘 뒤에는 꼬리가 따라 들어와 사라진다
	var fx: RaidFx = raid._fx
	fx._warm = 0
	var w: Dictionary = db.items.rifle_m7.weapon
	for deg in [0, 90, 37, 200]:
		var d := Vector2.from_angle(deg_to_rad(deg))
		var t := RaidFx._line(Vector3(20, 1, 20), Vector3(d.x, 0, d.y), fx._trail_len(60.0, 20.0, true))
		var tail: Vector3 = t * Vector3(0, 0, 1) - t.origin
		check(Vector2(tail.x, tail.z).is_equal_approx(-d * RaidFx.TRACER_MAX) and is_equal_approx(t.basis.x.length(), 1.0), "궤적은 총알 뒤로 7m: %d도 %s" % [deg, tail])
	var far := [0.0, 0.0]  # 꼬리의 [너비, 밝기]
	var a: Array = fx._tracers.multimesh.mesh.surface_get_arrays(0)
	for i in a[Mesh.ARRAY_VERTEX].size():
		if a[Mesh.ARRAY_VERTEX][i].z > 0.99:
			far = [maxf(far[0], absf(a[Mesh.ARRAY_VERTEX][i].x) * 2.0), maxf(far[1], a[Mesh.ARRAY_COLOR][i].r)]
	check(far[0] < RaidFx.TRACER_W * 0.2 and far[1] == 0.0, "꼬리 끝은 가늘고 투명함")
	sim.events.clear()
	sim.bullets = [{"pos": sim.player.pos, "dir": Vector2.RIGHT, "speed": 60.0, "left": float(w.range), "w": w, "by": -1, "from": sim.player.pos, "cover_from": INF, "alt": 1.2, "slope": 0.0, "lofty": false}]
	while not sim.bullets.is_empty():
		raid._physics_process(1.0 / 60.0)
	check(fx._trails.size() == 1 and absf(fx._trails[0].len - 5.6) < 0.3, "맞은 뒤에도 궤적이 남음: %s" % [fx._trails])
	fx._process(0.05)
	check(fx._trails[0].len < 3.0, "꼬리가 따라 들어옴")
	fx._process(0.05)
	check(fx._trails.is_empty(), "궤적이 사라짐")

	# 맞은 적: 온몸이 하얗게 0.05초
	var body = raid._enemies[0]
	check(not body._mats.is_empty() and body._mats.all(func(m): return m.emission_energy_multiplier > 0.4 and m.emission_energy_multiplier < 0.8), "맞은 적은 하얗게 번쩍이되 스킨이 비쳐 보임")
	check(raid._player._mats.all(func(m): return m.emission_energy_multiplier == 0.0), "나는 번쩍이지 않음")
	for i in 3:
		body._process(1.0 / 60.0)
		check(body._mats[0].emission_energy_multiplier > 0.0, "0.05초 동안 하양")
	body._process(1.0 / 60.0)
	check(body._mats[0].emission_energy_multiplier == 0.0, "0.05초 뒤 원래 색")
	body.flash()
	body._process(0.2)
	check(body._mats[0].emission_energy_multiplier > 0.0, "느린 프레임에도 한 번은 보임")

	# 총구 빛: 짧고 강하게. 적의 총구에서도 나지만 내 총이 먼저
	fx._light_t = 0.0
	fx._flash(Vector2(5, 5), Vector2.RIGHT, false)
	check(fx._light.visible and fx._light.light_energy == RaidFx.FLASH_LIGHT[0] and absf(fx._light.position.x - 5.75) < 0.01, "적 총구에도 빛")
	fx._flash(Vector2(20, 20), Vector2.RIGHT, true)
	fx._flash(Vector2(5, 5), Vector2.RIGHT, false)
	check(absf(fx._light.position.x - 20.75) < 0.01, "내 총구의 빛을 적이 가져가지 않음")
	fx._process(0.2)
	fx._process(0.016)
	check(not fx._light.visible, "총구 빛은 금방 꺼짐")

	# 체력 막대: 맞은 만큼이 잠깐 멈췄다가 깎인다. 조금씩 새는 출혈은 멈추지 않는다
	var bars: RaidMarks.HealthBars = hud._bars
	bars._cuts.clear()
	bars.items = [{"id": 7, "ratio": 0.6}]
	bars._process(0.05)
	check(is_equal_approx(bars._cuts[7].ghost, 1.0) and bars._cuts[7].t == 0.0, "맞은 순간: 깎인 만큼 남아 있음")
	bars._process(0.13)
	bars._process(0.1)
	check(bars._cuts[7].ghost < 0.9 and bars._cuts[7].ghost > 0.6, "그 뒤 깎여 나감: %s" % bars._cuts[7].ghost)
	for i in 30:
		bars.items[0].ratio -= 0.0005
		bars._process(1.0 / 30.0)
	check(is_equal_approx(bars._cuts[7].ghost, bars.items[0].ratio), "출혈로 줄어도 다 깎임")
	# 쓰러진 적의 막대는 다 깎일 때까지 남는다
	sim.enemies[0].hp = 1.0
	sim.bullets = [{"pos": sim.player.pos, "dir": Vector2.RIGHT, "speed": 60.0, "left": float(w.range), "w": w, "by": -1, "from": sim.player.pos, "cover_from": INF, "alt": 1.2, "slope": 0.0, "lofty": false}]
	while not sim.bullets.is_empty():
		raid._physics_process(1.0 / 60.0)
	check(sim.enemies[0].hp <= 0.0, "적이 쓰러짐")
	raid._process(0.1)
	check(bars.items.any(func(b): return b.id == 0 and b.ratio == 0.0), "쓰러진 뒤에도 막대가 잠깐 남음")
	raid._process(1.0)
	raid._process(0.1)
	check(not bars.items.any(func(b): return b.id == 0), "막대가 사라짐")
	raid.free()


## 0.30 바라보는 쪽으로 앞서 나가는 카메라: 겨누면 더, 배율을 달면 더 멀리. 캐릭터는 늘 조작키에 가리지 않는 화면 안쪽에 있다
func _test_camera_030() -> void:
	var L := _room_layout(90, 90)
	L.spawn = Vector2i(45, 45)
	L.extracts = [Vector2i(80, 80)]
	L.map = db.maps.factory
	var far := {}  # 배율 -> 방향마다 카메라가 앞서 나간 거리
	for setup in [["", false, 1.0], ["mod_2x", false, 1.0], ["mod_2x", true, 1.2]]:  # [조준경, 왼손, 버튼 크기]
		var lo := _raid_loadout()
		lo.equipment.primary = Inventory.new_stack(db.items, "rifle_m7", 1)
		lo.equipment.primary.mods = {"scope": setup[0]} if setup[0] != "" else {}
		var raid := Raid.new()
		root.add_child(raid)
		raid.start(db, "factory", lo, null, 1, {"left_hand": setup[1], "button_scale": setup[2]}, L)
		var sim = raid.sim
		var hud: RaidHud = raid.hud
		var settle := func() -> void:  # 하던 구르기를 끝내고 카메라가 멈출 때까지
			for i in 25:
				raid._physics_process(1.0 / 60.0)
			for i in 20:
				raid._process(0.1)
		var feet := func() -> Vector2: return raid._cam.unproject_position(raid._player.position)
		var view: Rect2 = hud._root.get_viewport_rect()
		check(hud.controls.pads.keys().all(func(id): return id in ["cancel", "reload"] or not hud.stage.intersects(hud.controls.pads[id].get_global_rect())), "캐릭터가 머물 곳에는 버튼이 없음 (왼손 %s, %d%%)" % [setup[1], setup[2] * 100])
		var idle := true
		var leads := []
		var inside := true
		var shown := true
		for k in 8:
			var dir := Vector2.from_angle(k * TAU / 8.0)
			settle.call()
			sim.player.facing = dir.rotated(-Raid.CAMERA_YAW)
			settle.call()
			idle = idle and raid._lead.distance_to(sim.player.facing * Raid.LOOK_IDLE) < 0.05 and (view.get_center() - feet.call()).normalized().dot(dir) > 0.98
			hud.controls.aim_stick.press(hud.controls.aim_stick.home)
			hud.controls.aim_stick.drag(hud.controls.aim_stick.home + dir * TouchControls.STICK_RADIUS)
			settle.call()
			leads.append(raid._lead.length())
			inside = inside and hud.stage.grow(1.0).has_point(feet.call())
			# 겨눈 채 반대로 구르며 물러나도 온몸이 화면 안에 있다
			sim.player.stamina = 1000.0
			hud.controls.stick.press(hud.controls.stick.home)
			hud.controls.stick.drag(hud.controls.stick.home - dir * TouchControls.STICK_RADIUS)
			for i in 30:
				if i % 23 == 0:
					hud.controls.pads.roll.set_held(true)
					hud.controls.pads.roll.set_held(false)
				raid._physics_process(1.0 / 60.0)
				raid._process(1.0 / 60.0)
				shown = shown and hud.stage.grow(1.0).has_point(feet.call()) and view.has_point(raid._cam.unproject_position(raid._player.position + Vector3(0, Raid.HEAD_HEIGHT, 0)))
			hud.controls.stick.release()
			hud.controls.aim_stick.release()
		check(idle, "겨누지 않아도 바라보는 쪽으로 2m 앞을 봄")
		check(inside and shown, "8방향 모두, 구르며 물러나도 캐릭터가 화면 안쪽에 있음 (%s)" % [setup])
		far[setup[0]] = leads if not setup[1] else far[setup[0]]
		if setup[0] == "":
			check(leads.all(func(d): return absf(d - Raid.LOOK_AIM) < 0.05), "겨누면 어느 쪽이든 4.5m: %s" % [leads])
			# 겨누지 않고 쏘기만 해도 앞을 본다
			settle.call()
			hud.controls.pads.fire.set_held(true)
			settle.call()
			check(raid._lead.length() > 4.0, "쏘는 동안에도 앞을 봄")
			hud.controls.pads.fire.set_held(false)
		# 화면 밖 적 화살표와 피격 호는 캐릭터 자리에서 잰다
		check(hud.fx.origin.distance_to(raid._screen(raid._between(sim.player))) < 0.01, "방향 표시의 기준은 캐릭터")
		raid.free()
	check(range(8).all(func(i): return far.mod_2x[i] > far[""][i] + 0.7) and is_equal_approx(snappedf(far.mod_2x[0], 0.1), 10.5), "배율을 달면 더 멀리: %s" % [far])


## 0.31 소리 난 방향: 보이지 않는 적의 소리가 캐릭터 둘레에 그 방향으로, 가깝고 클수록 선명하게. 맞은 방향 호는 없다
func _test_sound_dir_031() -> void:
	var L := _room_layout(90, 90)
	L.spawn = Vector2i(45, 45)
	L.extracts = [Vector2i(80, 80)]
	L.map = db.maps.factory
	L.enemies = [{"cell": Vector2i(35, 45), "id": "scrapper"}]
	var raid := Raid.new()
	root.add_child(raid)
	raid.start(db, "factory", _raid_loadout(), null, 1, {}, L)
	var sim = raid.sim
	var fx: FxOverlay = raid.hud.fx
	var foe: Dictionary = sim.enemies[0]
	var hear := func(at: Vector2, kind: String) -> Dictionary:  # 그 자리에서 난 소리 하나가 만든 표시
		fx._sounds.clear()
		foe.pos = at
		foe.seen = false
		foe.noise_t = 0.0
		sim.events.clear()
		Senses.noise(sim, foe, kind)
		for e in sim.events:
			raid._hear(e)
		return fx._sounds[0] if fx._sounds.size() == 1 else {}
	# 실제 판: 등 뒤에서 쏘는 적
	sim.player.hp = 1000.0
	sim.player.facing = Vector2.RIGHT
	foe.facing = Vector2.RIGHT
	var loud := 0.0
	var shown := true
	for i in 90:
		raid._physics_process(1.0 / 60.0)
		raid._process(1.0 / 60.0)
		for s in fx._sounds:
			loud = maxf(loud, s.clear)
			shown = shown and absf(angle_difference(s.angle, (raid._screen(foe.pos) - raid._screen(sim.player.pos)).angle())) < 0.1
	check(not foe.seen and loud > 0.6 and shown, "등 뒤에서 쏜 적의 방향이 뜸 (선명도 %.2f)" % loud)
	# 8방향: 화면에서 적이 있는 쪽과 같다. 아주 멀어 카메라 뒤로 넘어가는 자리도 그쪽을 가리킨다
	var p: Vector2 = sim.player.pos
	var right := true
	for k in 8:
		var dir := Vector2.from_angle(k * TAU / 8.0)
		var near: Dictionary = hear.call(p + dir * 6.0, "shot")
		right = right and absf(angle_difference(near.angle, (raid._cam.unproject_position(raid._at(foe.pos)) - raid._cam.unproject_position(raid._player.position)).angle())) < 0.01
		right = right and absf(angle_difference(near.angle, hear.call(p + dir * 44.0, "shot").angle)) < 0.01
	check(right, "8방향 모두 화면에서 적이 있는 쪽")
	# 바닥 파형은 화면에 보이는 자리만: 가장자리에 걸친 반원은 없다
	var waves: Array = raid._fx._wave_list
	for k in 8:
		waves.clear()
		raid._fx.consume([{"type": "noise", "at": p + Vector2.from_angle(k * TAU / 8.0) * 44.0, "kind": "shot", "volume": 0.1, "up": 0}], sim)
		waves = raid._fx._wave_list
		right = right and waves.is_empty()
	raid._fx.consume([{"type": "noise", "at": p + Vector2(-5.0, 0), "kind": "shot", "volume": 0.9, "up": 0}], sim)
	check(right and raid._fx._wave_list.size() == 1, "화면 밖 소리는 파형 없이 방향만")
	# 선명도: 가까울수록, 큰 소리일수록
	var clear := func(kind: String, d: float) -> float: return hear.call(p + Vector2(-d, 0), kind).clear
	check(clear.call("step", 3.0) > clear.call("step", 6.0) and clear.call("step", 6.0) > clear.call("step", 12.0) and clear.call("shot", 5.0) > clear.call("shot", 40.0), "가까울수록 선명")
	check(clear.call("shot", 5.0) > clear.call("door", 5.0) and clear.call("door", 5.0) > clear.call("step", 5.0) and clear.call("step", 5.0) > clear.call("walk", 5.0), "같은 거리면 총성 > 문 > 뜀 > 걸음")
	check(clear.call("walk", 1.5) < clear.call("shot", 1.5) * 0.5, "코앞이어도 걸음은 총성만큼 선명하지 않음")
	check(is_equal_approx(hear.call(p + Vector2(-6.0, sim.rows), "step").angle, hear.call(p + Vector2(-6.0, 0), "step").angle), "위층 소리도 평면에서의 방향")
	check(hear.call(p + Vector2(-9.0, 0), "walk").is_empty(), "들리지 않는 거리면 뜨지 않음")
	check(hear.call(p + Vector2(-0.5, 0), "step").is_empty(), "바로 위아래층 소리는 방향이 없음")
	# 같은 쪽 소리는 하나로: 큰 소리가 남고, 옅어진 뒤에는 새 소리로 바뀐다
	fx._sounds.clear()
	fx.sound(0.0, 0.8)
	fx.sound(0.1, 0.3)
	check(fx._sounds.size() == 1 and fx._sounds[0].clear == 0.8, "같은 쪽의 작은 소리는 큰 소리에 묻힘")
	fx.sound(PI, 0.3)
	check(fx._sounds.size() == 2, "다른 쪽 소리는 따로")
	fx._process(FxOverlay.SOUND_SEC * 0.7)
	fx.sound(-0.1, 0.3)
	check(fx._sounds.size() == 2 and fx._sounds.any(func(s): return s.angle == -0.1 and s.clear == 0.3), "큰 소리가 옅어지면 다음 소리가 뜸")
	fx._process(FxOverlay.SOUND_SEC)
	check(fx._sounds.is_empty(), "0.8초 뒤 사라짐")
	# 맞기만 해서는 뜨지 않는다 (보이는 적이 쏜 총알)
	foe.pos = p + Vector2(6, 0)
	sim.player.facing = Vector2.RIGHT
	raid._physics_process(1.0 / 60.0)  # 여기서부터 보인다
	fx._sounds.clear()
	var hurt := false
	for i in 120:
		raid._physics_process(1.0 / 60.0)
		hurt = hurt or sim.events.any(func(e): return e.type == "player_hit")
	check(hurt and foe.seen and fx._sounds.is_empty(), "보이는 적에게 맞을 때는 방향 표시 없음")
	raid.free()


## 0.32 전력질주(스틱 끝까지 = 스태미나 소모)와 자동 조준(0.39부터 기본 ±5도, 자동 사격통제 장치를 달면 ±15도)
func _test_sprint_fcs_032() -> void:
	var L := _room_layout(90, 24)
	var pr: Dictionary = db.rules.player
	var fresh := func(mods := {}) -> Variant:
		var s = RaidSim.new(db, "factory", _with_gun("pistol_p12", "ammo_9mm", mods), 1, L)
		s.player.pos = Vector2(5.5, 12.5)
		return s
	var sim = fresh.call()
	var went := func(sim, sec: float, input: Dictionary) -> float:  # 1초에 간 거리
		var x: float = sim.player.pos.x
		_run(sim, sec - 0.001, input)
		return absf(sim.player.pos.x - x) / sec
	var full := {"move": Vector2.RIGHT}
	var jog := {"move": Vector2.RIGHT * 0.9}
	check(is_equal_approx(snappedf(went.call(sim, 1.0, jog), 0.1), 4.0) and sim.player.stamina == 100.0, "끝까지 밀지 않으면 달리기 4m/s, 스태미나 그대로")
	check(is_equal_approx(snappedf(went.call(sim, 1.0, full), 0.1), 6.0) and absf(sim.player.stamina - 80.0) < 1.0, "끝까지 밀면 전력질주 6m/s, 1초에 스태미나 20")
	for busy in [{"aim": Vector2.RIGHT}, {"fire": true}]:
		sim = fresh.call()
		check(is_equal_approx(snappedf(went.call(sim, 0.5, full.merged(busy)), 0.1), 4.0) and sim.player.stamina == 100.0, "겨누거나 쏘는 동안은 전력질주 안 함 %s" % busy)
	sim = fresh.call()
	sim.loadout.backpack.append(Inventory.new_stack(db.items, "bandage", 1))
	sim.player.hp = 50.0
	sim.tick(1.0 / 30.0, {"heal": true})
	check(sim.player.heal_left > 0.0 and went.call(sim, 0.5, full) < 2.1 and sim.player.stamina == 100.0, "치료 중에는 전력질주 안 함")
	# 바닥나면 절반 찰 때까지 달리기로. 스틱을 계속 밀고 있어도 끊겼다 이어졌다 하지 않는다
	sim = fresh.call()
	_run(sim, 5.2, full)
	check(sim.player.tired and sim.hud().tired and not sim.player.sprinting, "스태미나가 바닥나면 지침 (%.1f)" % sim.player.stamina)
	var limp: bool = is_equal_approx(snappedf(went.call(sim, 1.0, full), 0.1), 4.0)
	var ticks := 0
	while sim.player.tired and ticks < 300:
		sim.tick(1.0 / 30.0, {})
		ticks += 1
	check(limp and absf(sim.player.stamina - float(pr.sprint_recover)) < 1.0, "지친 동안은 달리기 속도, 50까지 차면 풀림")
	sim.tick(1.0 / 30.0, full)
	check(sim.player.sprinting, "풀리면 다시 전력질주")
	sim.tick(1.0 / 30.0, {"move": Vector2.RIGHT, "roll": true})
	check(not sim.player.sprinting and sim.player.roll_left > 0.0, "전력질주하다 구르기")

	# 자동 조준: 겨눈 방향의 폭 안에 있는 보이는 적 쪽으로 부드럽게 돈다. 기본 ±5도, 장치를 달면 ±15도
	var sees := func(deg: float, mods := {}) -> Variant:
		var s = fresh.call(mods)
		s.player.facing = Vector2.RIGHT
		s.enemies = [_idle_enemy(s.player.pos + Vector2.from_angle(deg_to_rad(deg)) * 6.0, Vector2.RIGHT)]
		s.enemies[0].id = "target_dummy"
		s.enemies[0].hp = 1000.0  # 쏘는 동안 쓰러지지 않게
		return s
	for c in [[4.0, {}, true], [-4.0, {}, true], [8.0, {}, false], [8.0, {"tactical": "mod_laser"}, false], [8.0, {"tactical": "mod_fcs"}, true], [18.0, {"tactical": "mod_fcs"}, false]]:
		for input in [{"aim": Vector2.RIGHT}, {"fire": true}]:
			sim = sees.call(c[0], c[1])
			var turns := []
			for i in 30:
				sim.tick(1.0 / 30.0, input)
				turns.append(rad_to_deg(Vector2.RIGHT.angle_to(sim.player.facing)))
			var goal: float = c[0] if c[2] else 0.0
			check(absf(turns[-1] - goal) < 0.1 and (Gunplay.aim(sim).enemy == 0) == c[2], "%s도 옆의 적 %s: %s (%s)" % [c[0], c[1], "그쪽으로 돎" if c[2] else "안 돎", input.keys()])
			var jump := 0.0  # 한 tick에 가장 많이 돈 각도
			for i in turns.size():
				jump = maxf(jump, absf(turns[i] - (turns[i - 1] if i else 0.0)))
			check(jump <= absf(goal) * 0.35 and turns.all(func(t): return absf(t) <= absf(goal) + 0.001), "한 번에 붙지 않고 나눠서 돌고 지나치지 않음 (%.2f도)" % jump)
	# 스틱에서 폭 넘게는 벗어나지 않고, 스틱을 돌리면 풀린다
	sim = sees.call(4.0)
	_run(sim, 1.0, {"aim": Vector2.RIGHT})
	_run(sim, 1.0, {"aim": Vector2.from_angle(deg_to_rad(-3.0))})
	check(absf(rad_to_deg(Vector2.RIGHT.angle_to(sim.player.facing)) + 3.0) < 0.1, "스틱이 적에게서 7도 벗어나면 스틱 방향으로 돌아옴")
	_run(sim, 1.0, {"aim": Vector2.RIGHT})
	var kept: Vector2 = sim.player.facing
	_run(sim, 0.5)
	check(sim.player.facing == kept, "스틱을 놓으면 보던 쪽을 그대로 봄")
	sim.player.slot = "melee"
	check(Gunplay.auto_target(sim, 20.0, Vector2.from_angle(deg_to_rad(12.0))) == -1, "장치를 달지 않은 무기는 기본 폭")
	check("자동 조준 ±15°" in HideoutLogic.mod_effects(db.items.mod_fcs.mod) and db.traders.quartermaster.stock.any(func(s): return s.id == "mod_fcs"), "효과 표시, 상인이 팖")
	check(db.items.keys().filter(func(id): return db.items[id].has("weapon") and "tactical" in db.items[id].weapon.get("mod_slots", [])).all(func(id): return Loadout.mod_fits(db, id, "mod_fcs")), "전술 칸이 있는 총이면 모두 달 수 있음")


## 0.32 화면: 스틱을 화면에서 끝까지 끌면 전력질주하고 바깥 링이 굵어진다. 지치면 스태미나 막대가 흐려진다
## 0.33: 전력질주 발소리는 달리기보다 멀리 들린다
func _test_sprint_noise_033() -> void:
	var pr: Dictionary = db.rules.player
	check(float(pr.sprint_noise_range) > float(pr.step_noise_range), "전력질주 소리가 달리기보다 큼")
	for case in [[0.8, 8.0, false], [1.0, 8.0, true], [1.0, 11.0, false], [0.8, 5.0, true], [0.4, 3.0, false]]:  # 스틱, 적까지 거리, 들리는지
		var L := _room_layout(40, 12)
		L.spawn = Vector2i(5, 5)
		L.enemies = [{"id": "scrapper", "cell": Vector2i(5 + int(case[1]), 5)}]
		var sim = RaidSim.new(db, "factory", _raid_loadout(), 1, L)
		sim.enemies[0].facing = Vector2.RIGHT  # 등지고 있어 보지는 못한다
		sim.enemies[0].wait_t = 99.0
		sim.tick(1.0 / 30.0, {"move": Vector2.UP * float(case[0])})
		check((sim.enemies[0].state == "search") == case[2], "스틱 %.1f, %dm 밖의 적이 %s" % [case[0], int(case[1]), "들음" if case[2] else "못 들음"])


## 0.33: 데이터의 형식 검사. 빠진 항목·틀린 형식·잘못 쓴 이름을 어느 파일의 무엇인지 알려 주고, 검사 도중 멈추지 않는다
func _test_data_shape_033() -> void:
	for case in [
		[func(d): d.enemies.scrapper.erase("hp"), "enemies/scrapper: 'hp' 없음"],
		[func(d): d.items.pistol_p12.erase("desc"), "items/pistol_p12: 'desc' 없음"],
		[func(d): d.rules.erase("stash_slots"), "rules: 'stash_slots' 없음"],
		[func(d): d.rules.erase("player"), "rules: 'player' 없음"],
		[func(d): d.maps.factory.under.erase("stairs"), "maps/factory: 'under.stairs' 없음"],
		[func(d): d.items.smg_v9.weapon.rpm = "빠름", "items/smg_v9: 'weapon.rpm'은 0보다 큰 수여야 함 (지금 \"빠름\")"],
		[func(d): d.items.smg_v9.weapon.mag_size = 7.5, "'weapon.mag_size'은 1 이상인 정수"],
		[func(d): d.enemies.rifleman.hp = -5.0, "'hp'은 0보다 큰 수"],
		[func(d): d.items.smg_v9.weapon = 3.0, "'weapon'은 {항목: 값} 묶음"],
		[func(d): d.items.smg_v9.weapon.triger = "semi", "items/smg_v9: 모르는 항목 'weapon.triger'"],
		[func(d): d.maps.factory.buildings = [9.0, 6.0], "'buildings'은 [최소, 최대]"],
		[func(d): d.maps.factory.size = [84.0], "'size'은 2개짜리 목록"],
		[func(d): d.loot_tables.crate_common.entries[0].qty = [0.0, 2.0], "'entries[0].qty'은 0보다 큰 [최소, 최대]"],
		[func(d): d.difficulty.custom.range = [0.0, 2.0], "difficulty/custom: 'range'은"],
		[func(d): d.traders.clear(), "traders: 하나 이상"],
	]:
		var bad: Dictionary = db.duplicate(true)
		case[0].call(bad)
		check(case[1] in _errs(bad), "형식 검사: %s\n   → %s" % [case[1], _errs(bad).left(200)])


## 0.37: 피해 = 무기 × 탄 ÷ 알 수 × 난이도 × 사거리 × 치명타 × 방어, 최소 1
func _test_damage_037() -> void:
	# 식 자체: 피해 21, 탄 ×1.06 (치명타 +0.06), 치명타 ×1.5, 관통 6
	var gun: Dictionary = db.items.rifle_r5.weapon.duplicate()
	gun.merge({"damage": 21.0, "penetration": 6, "crit_mult": 1.5, "range": 26.0}, true)
	gun = Combat.with_ammo(gun, {"damage_mult": 1.06, "crit_add": 0.06})
	var at := func(cls, flown := 0.0, head := false, scale := 1.0):
		return Combat.hit(gun, {"dur": 50.0}, {"class": cls}, db.rules, flown, head, scale).damage
	check(is_equal_approx(at.call(6), 22.26) and is_equal_approx(at.call(1), 22.26), "관통이 방어 등급 이상이면 제 피해")
	check(is_equal_approx(at.call(7), 22.26 * 2 / 3) and is_equal_approx(at.call(8), 22.26 / 2) and is_equal_approx(at.call(10), 22.26 / 3), "모자란 관통 1·2·4: 2/3, 1/2, 1/3")
	check(is_equal_approx(at.call(6, 13.0), 22.26) and is_equal_approx(at.call(6, 13.1), 11.13), "사거리 절반까지 제 피해, 넘으면 절반")
	check(is_equal_approx(at.call(6, 0.0, true), 22.26 * 1.56) and is_equal_approx(at.call(7, 20.0, true, 1.3), 22.26 * 1.3 * 0.5 * 1.56 * 2 / 3), "치명타 배율에 탄의 보너스를 더하고, 모든 배율을 곱함")
	check(at.call(30, 20.0, false, 0.6) == 1.0, "최소 피해 1")
	var shot := Combat.with_ammo(db.items.shotgun_s12.weapon, db.items.ammo_12g.ammo)
	var pellet := Combat.hit(shot, {"dur": 50.0}, {"class": 1}, db.rules)
	check(is_equal_approx(pellet.damage, 9.0) and is_equal_approx(50.0 - pellet.armor_dur, 9.0 * float(db.rules.armor_wear_per_damage)), "산탄: 총 피해를 알 수로 나눔 (마모도)")

	# 게임 안: 날아온 거리, 머리 판정, 방어구와 헬멧이 따로 닳는다
	var d: Dictionary = db.duplicate(true)
	var fire := func(chance: float, gap: int, id: String):
		d.rules.headshot_chance = chance
		var L := _room_layout(40, 10)
		L.enemies = [{"cell": Vector2i(6 + gap, 5), "id": id}]
		var sim = RaidSim.new(d, "factory", _raid_loadout(), 1, L)
		sim.player.pos = Vector2(6.5, 5.5)
		sim.player.facing = Vector2.RIGHT
		sim.player.focus = 1.0
		for i in 30:
			sim.tick(1.0 / 30.0, {"fire": i == 0})
			for e in sim.events:
				if e.type == "enemy_hit":
					return [e, sim.enemies[0], sim]
		return [{"damage": 0.0, "head": false}, sim.enemies[0], sim]
	var p12: Dictionary = db.items.pistol_p12.weapon
	var edge := int(Combat.full_range(p12, db.rules))
	check(fire.call(0.0, edge, "scrapper")[0].damage == 22.0 and fire.call(0.0, edge + 2, "scrapper")[0].damage == 11.0, "총알: 사거리 절반 너머의 적에게는 절반")
	var body: Array = fire.call(0.0, 5, "rifleman")
	var head: Array = fire.call(1.0, 5, "rifleman")
	var vest := float(db.items.vest_light.armor.durability)
	var cap := float(db.items.helmet_light.armor.durability)
	check(not body[0].head and is_equal_approx(body[0].damage, 22.0 * 2 / 3) and body[1].armor_dur < vest and body[1].helmet_dur == cap, "몸통: 조끼가 닳음")
	check(head[0].head and is_equal_approx(head[0].damage, 33.0 * 2 / 3) and head[1].armor_dur == vest and head[1].helmet_dur < cap, "머리: 치명타, 헬멧이 닳음")
	check(is_equal_approx(fire.call(1.0, 5, "heavy_guard")[0].damage, 33.0 * 2 / 5), "중무장 경비: 헬멧이 머리 명중도 줄임")
	var sim = head[2]
	sim.events.clear()
	Gunplay.hit_enemy(sim, 0, db.items.melee_axe.weapon, sim.player.pos)
	Throwables.explode(sim, sim.enemies[0].pos + Vector2(0.5, 0), db.items.throw_frag["throw"])
	var others: Array = sim.events.filter(func(e): return e.type == "enemy_hit")
	check(others.size() == 2 and others.all(func(e): return not e.head), "근접과 폭발은 머리 판정이 없음")
	sim.diff.enemy_damage = 0.5
	sim.player.hp = 100.0
	sim.loadout.equipment.helmet = null
	Gunplay.hit_player(sim, p12, Vector2.RIGHT)
	check(is_equal_approx(sim.player.hp, 100.0 - 22 * 1.5 * 0.5) and is_equal_approx(sim.events.back().damage, 16.5), "내가 맞을 때도 치명타와 난이도")

	# 6레벨까지, 소지 무게 40kg, 화면 글자
	d = db.duplicate(true)
	d.items.gold_scrap.rarity = 6
	check(_errs(d) == "", "6레벨 아이템 가능: " + _errs(d))
	d.items.gold_scrap.rarity = 7
	d.items.vest_heavy.armor["class"] = 7
	d.enemies.heavy_guard.helmet = "vest_plate"
	d.items.rifle_r5.weapon.erase("crit_mult")
	var errs := _errs(d)
	check(["rarity는 1~6", "armor.class는 1~6", "'vest_plate'는 helmet가 아님", "rifle_r5: weapon.crit_mult"].all(func(t): return t in errs), "레벨·등급·헬멧 데이터 검사: " + errs)
	check(db.rules.base_carry_weight == 40.0 and "heavy_guard" in db.maps.factory.enemies, "소지 무게 40kg, 중무장 경비가 나옴")
	var text := "\n".join(HideoutLogic.describe(Inventory.new_stack(db.items, "dmr_l10", 1), db))
	check("4레벨" in text and "치명타 ×2.0" in text and "사거리 56m (28m부터 피해 ×0.5)" in text, "총 상세: " + text)
	var ov := FxOverlay.new()
	ov.hit(Vector2.ZERO, 22.26, false, true)
	check(ov._nums[0].text == "22.3" and ov._nums[0].head, "피해 숫자는 소수 첫째 자리까지, 머리 명중 표시")
	ov.free()


## 0.33: 데이터만 더하거나 고쳐서 새 물건·적·지역이 동작한다 (코드는 그대로)
func _test_new_data_033() -> void:
	var d: Dictionary = db.duplicate(true)
	d.items.ammo_new = d.items.ammo_9mm.duplicate(true).merged({"id": "ammo_new", "name": "새 탄", "short": "새탄"}, true)
	d.items.ammo_new.ammo.caliber = "new"
	d.items.gun_new = d.items.smg_v9.duplicate(true).merged({"id": "gun_new", "name": "새 총", "short": "새총"}, true)
	d.items.gun_new.weapon.ammo = "ammo_new"
	d.enemies.boss = d.enemies.rifleman.duplicate(true).merged({"id": "boss", "name": "새 적", "weapon": "gun_new", "hp": 400.0}, true)
	d.maps.small = d.maps.factory.duplicate(true).merged({"id": "small", "name": "작은 지역", "size": [60.0, 50.0], "enemies": ["boss"],
		"large": {"count": [0.0, 0.0], "floors": 2.0, "length": [28.0, 28.0]}}, true)
	d.maps.small.erase("under")
	d.maps.small.erase("vault")
	d.maps.small.danger = 5.0
	d.traders.second = {"id": "second", "name": "둘째 상인", "restock_raids": 1.0, "stock": [{"id": "gun_new", "qty": 1.0}]}
	d.rules.player.move_speed = 6.0
	check(_errs(d) == "", "새 데이터가 검사를 통과: %s" % _errs(d))
	DataRegistry._freeze(d)
	var p := SaveCodec.new_profile(d)
	p.equipment.primary = Inventory.new_stack(d.items, "gun_new", 1)
	p.backpack = [Inventory.new_stack(d.items, "ammo_new", 30)]
	var sim = RaidSim.new(d, "small", RaidRules.deploy(p, d, "small").loadout, 3, {}, {}, d.conditions.fog)
	check(sim.layout.size == Vector2i(60, 100) and sim.doors.all(func(x): return x.key == "") and sim.under_row == INF, "지하와 잠긴 방이 없는 작은 지역")
	check(not sim.enemies.is_empty() and sim.enemies.all(func(e): return e.id == "boss" and e.hp == 400.0), "새 적만 나옴")
	sim.tick(1.0 / 30.0, {"reload": true})
	_run(sim, float(d.items.gun_new.weapon.reload_sec) + 0.1)
	check(sim.player.mag.primary == 30 and sim.player.ammo.primary == "ammo_new", "새 총에 새 탄을 장전: %s" % [sim.player.mag])
	var at: Vector2 = sim.player.pos
	sim.tick(0.1, {"move": Vector2(0.8, 0) if at.x < 30.0 else Vector2(-0.8, 0)})
	check(absf(sim.player.pos.distance_to(at) - 0.6) < 0.01, "바꾼 이동 속도가 바로 적용")
	# 화면에도 나온다: 상인이 둘이면 고르는 버튼, 출격할 지역
	var g := GameState.new()
	g.setup(d, SAVE)
	var h := Hideout.new()
	root.add_child(h)
	h.bind(g, d, null)
	h.open_page("trader")
	_find_button(h, "둘째 상인").pressed.emit()
	check(h.trader_id == "second", "더한 상인을 고를 수 있음")
	h.open_page("deploy")
	check(d.maps.size() == db.maps.size() + 1 and h.find_children("*", "Button", true, false).any(func(b): return "작은 지역" in b.text and "★★★★★" in b.text), "더한 지역이 출격 화면에 나옴 (위험도 5)")
	h.free()
	g.free()
	GameState.delete_slot(SAVE)
	# 물건을 지운 뒤에도 예전 세이브를 읽는다
	var old := SaveCodec.encode(p)
	var r := SaveCodec.decode(old, db)
	check(r.ok and r.profile.equipment.primary == null and r.profile.backpack.is_empty() and r.warnings.size() == 2, "없어진 총과 탄은 빼고 불러옴: %s" % [r.warnings])


func _test_sprint_hud_032() -> void:
	var L := _room_layout(90, 90)
	L.spawn = Vector2i(45, 45)
	L.extracts = [Vector2i(80, 80)]
	L.map = db.maps.factory
	var raid := Raid.new()
	root.add_child(raid)
	raid.start(db, "factory", _raid_loadout(), null, 1, {}, L)
	var hud: RaidHud = raid.hud
	var sim = raid.sim
	var home: Vector2 = hud.controls.stick.home
	hud.controls.stick.press(home)
	for px in [[TouchControls.STICK_RADIUS * 0.8, false], [TouchControls.STICK_RADIUS, true], [TouchControls.STICK_RADIUS * 2.0, true]]:
		hud.controls.stick.drag(home + Vector2(px[0], 0))
		raid._physics_process(1.0 / 60.0)
		check(sim.player.sprinting == px[1] and hud.controls.stick.hot == px[1], "스틱 %dpx: 전력질주 %s" % px)
	sim.player.stamina = 0.1
	raid._physics_process(1.0 / 60.0)
	raid._physics_process(1.0 / 60.0)
	check(sim.player.tired and hud._stamina.modulate.a < 0.5 and not hud.controls.stick.hot, "지치면 막대가 흐려지고 링이 돌아옴")
	sim.player.stamina = 60.0
	raid._physics_process(1.0 / 60.0)
	check(hud._stamina.modulate.a == 1.0 and hud.controls.stick.hot, "차면 다시")
	raid.free()


## 0.49 높이 조준: 사격장의 받침 표적. 세 손가락 배치(조준 스틱을 계속 잡은 채 다른 손가락으로 사격 버튼을 끌어 층을 바꾼다)
func _test_height_aim_049() -> void:
	var raid := Raid.new()
	root.add_child(raid)
	raid.start(db, "factory", _raid_loadout(), null, 1, {}, _range_field())
	var sim = raid.sim
	var p: Dictionary = sim.player
	var hud: RaidHud = raid.hud
	var con = hud.controls
	var step := func(n: int) -> void:
		for i in n:
			raid._physics_process(1.0 / 60.0)
			if i % 4 == 0:
				raid._process(1.0 / 15.0)
	var foe := func(cell: Vector2i) -> int: return sim.enemies.find_custom(func(e): return e.pos == sim.center(cell))
	# 화면에 보이는 표적 쪽으로 스틱을 민다
	var push := func(i: int) -> void:
		var there: Vector2 = raid._cam.unproject_position(raid._enemies[i].position + Vector3(0, 1.2, 0))
		con.aim_stick.drag(con.aim_stick.home + (there - raid._screen(p.pos)).normalized() * 60.0)
	step.call(30)

	# 화면에서 보이는 쪽으로 밀면 높은 표적도 잡힌다 (실제 방향과는 어긋나 있다)
	_touch(hud, 1, con.aim_stick.home, true)
	var got := []
	var off := []
	for cell in [Vector2i(6, 4), Vector2i(15, 5), Vector2i(2, 5)]:
		var i: int = foe.call(cell)
		for e in sim.enemies:
			e.hp = 0.0 if e.pos != sim.enemies[i].pos else e.hp_max
		for k in 6:  # 카메라가 앞으로 나가며 보이는 자리도 조금씩 바뀐다
			push.call(i)
			step.call(10)
		got.append(p.aim_story == sim.enemies[i].perch and absf(p.facing.angle_to(sim.enemies[i].pos - p.pos)) < 0.01)
		off.append(rad_to_deg(absf(p.assist)))
	check(got == [true, true, true] and off.max() > 5.0, "보이는 쪽으로 밀면 높은 표적이 잡힘: %s, 실제 방향과 어긋난 정도 %s" % [got, off])
	for e in sim.enemies:
		e.hp = e.hp_max

	# 같은 쪽에 2층(가까움)과 1층(멂)이 겹친다: 자동은 가까운 2층, 사격 버튼을 아래로 끌면 1층
	var near: int = foe.call(Vector2i(6, 4))
	var behind: int = foe.call(Vector2i(5, 2))
	var hurt := func(i: int) -> bool: return sim.enemies[i].hp < sim.enemies[i].hp_max
	push.call(near)
	step.call(40)
	push.call(near)
	step.call(20)
	check(p.aim_story == 1 and p.story_pick == -1 and Gunplay.aim(sim).enemy == near and hud._aim_view.story == "2층" and hud._aim_view.end.y < hud._aim_view.foot.y - 20.0, "자동: 가까운 2층 표적, 높이 선과 이름표")
	check(con.pads.fire.notes.values() == ["▲", "2층", "▼"], "사격 버튼에 지금 층: %s" % [con.pads.fire.notes])
	var fire: Vector2 = con.pads.fire.get_global_rect().get_center()
	_touch(hud, 2, fire, true)
	step.call(30)
	check(hurt.call(near) and not hurt.call(behind), "2층을 겨눈 총알은 뒤의 1층 표적 위로 지나감")
	var pull := func(dy: float) -> void:
		var ev := InputEventScreenDrag.new()
		ev.index = 2
		ev.position = fire + Vector2(0, dy)
		hud._input(ev)
	pull.call(40.0)
	step.call(5)
	check(p.story_pick == -1, "조금 끌린 것은 층을 바꾸지 않음")
	pull.call(60.0)
	step.call(40)
	sim.bullets.clear()
	sim.enemies[near].hp = sim.enemies[near].hp_max
	p.mag[p.slot] = 20
	step.call(40)
	check(p.story_pick == 0 and p.aim_story == 0 and hurt.call(behind) and not hurt.call(near), "아래로 끌면 1층: 받침 밑을 지나 뒤의 표적이 맞음")
	check(con.aim_stick.active and con.pads.fire.held, "끄는 동안에도 조준과 사격은 그대로")

	# 사격 버튼을 떼도, 스틱을 다른 쪽으로 돌려도 고른 층은 그대로. 스틱까지 놓으면 자동
	_touch(hud, 2, fire, false)
	con.aim_stick.drag(con.aim_stick.home + Vector2(60, 0))
	step.call(20)
	check(p.story_pick == 0, "조준하는 동안 고른 층이 유지됨")
	_touch(hud, 1, con.aim_stick.home, false)
	step.call(2)
	check(p.story_pick == -1 and p.slope == 0.0, "조준을 놓으면 자동으로")

	# 한 번에 두 층, 그리고 끝에서 멈춘다
	_touch(hud, 1, con.aim_stick.home, true)
	push.call(foe.call(Vector2i(5, 6)))
	step.call(20)
	_touch(hud, 2, fire, true)
	pull.call(-2.0 * con.RAISE_PX)
	step.call(2)
	check(p.story_pick == 2 and con.pads.fire.notes.values() == ["", "3층", "▼"], "두 칸 끌면 3층")
	pull.call(-4.0 * con.RAISE_PX)
	step.call(2)
	check(p.story_pick == 2, "가장 높은 층에서 멈춤")
	pull.call(-1.0 * con.RAISE_PX)
	step.call(2)
	check(p.story_pick == 0, "끝을 넘겨 끌었어도 되돌리면 바로 내려옴")
	raid.free()

	# 총알은 몸의 높이를 지날 때만 맞고, 칼은 높은 표적에 닿지 않는다
	var L := _room_layout(30, 12)
	L.spawn = Vector2i(5, 5)
	L.enemies = [{"cell": Vector2i(13, 5), "id": "target_dummy", "perch": 1}]
	var bare := RaidSim.new(db, "factory", _raid_loadout(), 1, L)
	var at: Vector2 = bare.player.pos
	var hits := [0.0, 2.0, 4.4, 4.7, 7.0].map(func(up): return Gunplay.trace(bare, Gunplay.muzzle(bare, at, (up - 1.2) / 7.7), Vector2.RIGHT, 20.0, -1).hit)
	check(hits == [-2, -2, -2, -2, -2] and Gunplay.trace(bare, Gunplay.muzzle(bare, at, 2.4 / 8.0), Vector2.RIGHT, 20.0, -1).hit == 0 and Gunplay.trace(bare, Gunplay.muzzle(bare, at, 0.0), Vector2.RIGHT, 20.0, -1).hit == -2, "맞는 높이: %s" % [hits])
	bare.enemies[0].pos = at + Vector2(1.0, 0)
	bare.player.facing = Vector2.RIGHT
	Gunplay.swing(bare, db.items.melee_pipe.weapon)
	check(bare.enemies[0].hp == bare.enemies[0].hp_max and Gunplay.auto_target(bare, 1.5, Vector2.RIGHT) == -1, "칼은 높은 표적에 닿지 않음")

	# 높은 적이 없는 출격에서는 끌어도 달라지는 것이 없다
	var flat := RaidSim.new(db, "factory", _raid_loadout(), 1, _room_layout(20, 20))
	flat.tick(0.02, {"aim": Vector2.RIGHT, "fire": true, "raise": 2})
	check(flat.top_story == 0 and flat.player.aim_story == 0 and flat.player.slope == 0.0 and flat.bullets[0].slope == 0.0, "출격에서는 그대로")

	# 배치: 화면 비율과 크기마다 조작키가 서로도, 스틱과도 겹치지 않는다. 20:9에서는 정한 자리 그대로
	var clash := []
	var m := {"left": 16, "top": 12, "right": 16, "bottom": 12}
	for w in [1280, 1440, 1560, 1680]:
		for scale in GameState.BUTTON_SCALES:
			var keys: Dictionary = TouchControls.layout(Vector2(w, 720), m, {"button_scale": scale})
			for a in keys:
				for b in keys:
					if a < b and keys[a].at.distance_to(keys[b].at) < keys[a].r + keys[b].r:
						clash.append("%d %s %s-%s" % [w, scale, a, b])
	check(clash.is_empty(), "겹치는 조작키: %s" % [clash])
	var wide: Dictionary = TouchControls.layout(Vector2(1560, 720), m, {})
	var asked := {"fire": Vector2(1220, 204), "interact": Vector2(1101, 180), "reload": Vector2(1105, 273), "roll": Vector2(1336, 176), "heal": Vector2(1346, 264), "aim": Vector2(1190, 524)}
	check(asked.keys().all(func(id): return wide[id].at.distance_to(asked[id]) < 16.0), "정한 자리: %s" % [wide])


## 사격각: 지도 끝에 닿은 점이 반대편으로 옮겨지지 않고, 벽 모서리를 따라 꺾이고, 어느 방향이든 바닥 높이에 휘지 않는다
func _test_aim_fan_035() -> void:
	var raid := Raid.new()
	root.add_child(raid)
	raid.start(db, "factory", _raid_loadout(), null, 1, {}, _range_field())
	var sim = raid.sim
	sim.player.pos = Vector2(10.1, 6.6)
	for e in sim.enemies:
		e.hp = 0.0
	var inside := true
	var follows := true
	var straight := true
	for i in 720:
		sim.player.facing = Vector2.from_angle(-PI + i * TAU / 720.0)
		var a := Gunplay.aim(sim)
		for p in a.fan:
			inside = inside and p.x > 0.0 and p.y > 0.0 and p.x < sim.layout.size.x and p.y < sim.layout.size.y
			var w: Vector3 = raid._at(p)
			inside = inside and Vector2(w.x, w.z).distance_to(p) < 0.01 and absf(w.y) < 0.01
		if i % 8 == 0:  # 실제로 그려지는 선
			sim.player.aiming = true
			raid._process(0.02)
			var drawn = raid.hud._aim_view
			var at: Vector3 = raid._at(sim.player.pos)
			var ahead: Vector2 = raid._cam.unproject_position(at + Vector3(sim.player.facing.x, 0, sim.player.facing.y)) - raid._cam.unproject_position(at)
			follows = follows and absf((drawn.end - drawn.origin).angle_to(ahead)) < 0.05
	check(follows, "가만히 서서 한 바퀴 돌려도 화면의 사격선이 조준 방향을 따라감")
	check(inside, "한 바퀴 돌려도 끝점이 모두 지도 안, 제자리에 그려짐")
	raid._process(0.1)
	var fog: ShaderMaterial = raid._ground_fog.material_override
	check(["mask", "size", "darkness"].all(func(k): return raid._blocks.mat.get_shader_parameter(k) == fog.get_shader_parameter(k)) and fog.get_shader_parameter("mask") != null, "벽에 드리우는 시야 그림자는 바닥의 것과 같음")
	raid.free()

	var L := _room_layout(40, 40)
	for y in range(10, 20):
		L.walls[y * 40 + 22] = Grid.WALL  # 오른쪽 앞의 벽: 왼쪽은 트여 있다
	L.spawn = Vector2i(20, 25)
	var aimer := RaidSim.new(db, "factory", _raid_loadout(), 1, L)
	aimer.player.facing = Vector2(0.22, -1.0).normalized()
	aimer.player.moving = true
	var fan: PackedVector2Array = Gunplay.aim(aimer).fan
	check(fan.size() % 3 == 1, "눈금 4개가 테두리의 점에 놓임")
	for i in fan.size():
		var d: Vector2 = fan[i] - aimer.player.pos
		var far := Grid.ray(L.walls, L.size, aimer.player.pos, d.normalized(), 60.0, Grid.OVER_COVER)
		straight = straight and d.length() <= far + 0.01
	check(straight and absf(fan[0].distance_to(aimer.player.pos) - fan[-1].distance_to(aimer.player.pos)) > 1.0, "테두리가 벽을 넘지 않고 모서리에서 꺾임: %s" % [fan])


## 0.38: 조금씩 움직여도 벽·연막의 그림자 끝이 제자리(정확한 직선)에 있다. 광선 간격만큼 튀면 화면에서 자글거린다
func _test_fog_038() -> void:
	var L := _room_layout(40, 40)
	for y in range(10, 20):
		Grid.put_side(L.walls, L.size, Vector2i(20, y), Vector2i.LEFT, Grid.WALL)
	var sim = RaidSim.new(db, "factory", _raid_loadout(), 1, L)
	sim.player.facing = Vector2.RIGHT
	sim.smokes = [{"pos": Vector2(16, 26), "r": 2.0, "left": 9.0}]
	var wall_ok := true
	var smoke_ok := true
	for i in 60:
		sim.player.pos = Vector2(8.0, 22.0 + i * 0.03)
		var poly: PackedVector2Array = Senses.vision_polygon(sim)
		var off: Vector2 = Vector2(20.0 + Grid.HALF, 20.0) - sim.player.pos  # 벽 아래 끝을 스치는 선. 벽 두께의 절반까지는 봐준다
		for side in [-1.0, 1.0]:
			var p: Vector2 = sim.player.pos + off * 1.8 + off.orthogonal().normalized() * -side * 0.35
			wall_ok = wall_ok and Geometry2D.is_point_in_polygon(p, poly) == (side > 0.0)
			var to: Vector2 = sim.smokes[0].pos - sim.player.pos
			p = sim.player.pos + to.rotated(asin(2.0 / to.length()) * side) * 1.6
			smoke_ok = smoke_ok and Geometry2D.is_point_in_polygon(p + to.orthogonal().normalized() * -side * 0.1, poly) \
					and not Geometry2D.is_point_in_polygon(p - to.orthogonal().normalized() * -side * 0.1, poly)
	check(wall_ok, "움직여도 벽 그림자의 끝이 벽 끝을 스치는 선 위에 있음")
	check(smoke_ok, "움직여도 연막 그림자의 끝이 연막을 스치는 선 위에 있음")
	var at: PackedVector2Array = Senses.corners(L.walls, L.size, 40)[0]
	check(Vector2(20, 10) in at and Vector2(20, 20) in at and not Vector2(20, 15) in at and Vector2(1, 1) in at and at.size() == 6, "그림자가 시작되는 곳: 벽 끝과 꺾인 곳만 %s" % [at])
	Grid.put_side(L.walls, L.size, Vector2i(20, 14), Vector2i.LEFT, Grid.DOOR)
	at = Senses.corners(L.walls, L.size, 40)[0]
	check(Vector2(20, 14) in at and Vector2(20, 15) in at, "문의 양 끝도 (열면 그림자가 생긴다)")


## 0.38: 출격 중 가방에서 약·탄·투척물·수리 도구를 쓴다
func _test_use_038() -> void:
	var L := _room_layout(20, 10)
	var gear := _raid_loadout()
	gear.equipment.primary = Inventory.new_stack(db.items, "pistol_p12", 1)
	gear.equipment.primary.dur = 40.0
	gear.equipment.bag = Inventory.new_stack(db.items, "bag_large", 1)
	gear.backpack = ["bandage", "ammo_9mm", "ammo_9mm_ap", "throw_smoke", "kit_weapon", "gold_watch"].map(func(id): return Inventory.new_stack(db.items, id, 30 if id.begins_with("ammo") else 1))
	var sim = RaidSim.new(db, "factory", gear, 1, L)
	var at := func(id: String) -> Dictionary:
		for i in sim.loadout.backpack.size():
			if sim.loadout.backpack[i].id == id:
				return {"src": "backpack", "index": i}
		return {}
	var act := func(id: String, page := "raid") -> Array:
		return HideoutLogic.actions(at.call(id), sim.loadout.merged({"stash": []}), db, page, "").map(func(a): return a.label)
	check("사용" in act.call("bandage") and "장전" in act.call("ammo_9mm_ap") and "던지기" in act.call("throw_smoke") and act.call("kit_weapon").any(func(s): return s.begins_with("주무기 고치기")), "레이드 가방: 쓸 수 있는 물건마다 동작이 뜸")
	check(not act.call("gold_watch").any(func(s): return s in ["사용", "장전", "던지기"]) and not "사용" in act.call("bandage", "gear"), "전리품과 거점에는 쓰기가 없음")
	check(HideoutLogic.actions({"src": "loot", "index": 0}, sim.loadout.merged({"loot": [Inventory.new_stack(db.items, "bandage", 1)]}), db, "raid", "").all(func(a): return a.method != "use"), "상자 안의 약은 챙긴 다음에")

	check(not RaidPlayer.use(sim, at.call("bandage")).ok and sim.player.heal_left == 0.0, "다치지 않았으면 약을 쓰지 않음")
	sim.player.hp = 50.0
	check(RaidPlayer.use(sim, at.call("bandage")).ok and sim.player.heal_left > 0.0, "가방에서 약을 쓰면 치료 시작")
	for i in 70:
		sim.tick(1.0 / 30.0, {})
	check(sim.player.hp > 60.0 and at.call("bandage").is_empty(), "시간이 지나면 낫고 하나 줄어듦")

	check(sim.player.ammo.primary == "ammo_9mm" and not RaidPlayer.use(sim, at.call("ammo_9mm")).ok, "가득 찬 탄창에 같은 탄은 장전하지 않음")
	check(RaidPlayer.use(sim, at.call("ammo_9mm_ap")).ok and sim.player.mag.primary == 0 and sim.player.reload_left > 0.0, "다른 탄을 고르면 그 탄으로 재장전")
	for i in 90:
		sim.tick(1.0 / 30.0, {})
	check(sim.player.ammo.primary == "ammo_9mm_ap" and sim.player.mag.primary == 12 and Inventory.count(sim.loadout.backpack, "ammo_9mm") == 30 and Inventory.count(sim.loadout.backpack, "ammo_9mm_ap") == 18, "빼낸 탄은 배낭으로, 넣은 탄만 줄어듦")

	var watch: Dictionary = at.call("gold_watch")
	check(not RaidPlayer.use(sim, watch).ok and not RaidPlayer.use(sim, {"src": "backpack", "index": 99}).ok and not RaidPlayer.use(sim, {}).ok, "못 쓰는 물건과 빈 칸")
	check(RaidPlayer.use(sim, at.call("throw_smoke")).ok and sim.throws.size() == 1 and at.call("throw_smoke").is_empty(), "투척물은 바로 던져짐")
	var before: float = sim.loadout.equipment.primary.dur
	check(Bag.gear(sim, "use_kit", ["backpack", at.call("kit_weapon").index, "primary"]).ok and sim.loadout.equipment.primary.dur == before + float(db.items.kit_weapon.tool.amount)
			and at.call("kit_weapon").is_empty() and sim.player.mag.primary == 12, "수리 도구: 장착한 총이 고쳐지고 탄창은 그대로")


## 0.38: 지도에 선 사람과 말 걸기
func _test_npc_038() -> void:
	var rng := RandomNumberGenerator.new()
	var fine := true
	for s in 6:
		rng.seed = s
		var m := MapGen.generate(db.maps.factory, rng)
		fine = fine and m.npcs.size() == db.maps.factory.npcs.size()
		for n in m.npcs:
			fine = fine and n.cell.distance_to(m.spawn) <= MapGen.NPC_NEAR and not m.buildings.any(func(b): return b.rect.has_point(n.cell))
			for i in 25:
				var c: Vector2i = n.cell + Vector2i(i % 5 - 2, i / 5 - 2)
				fine = fine and m.walls[c.y * m.size.x + c.x] == 0
	check(fine, "사람은 출발점 근처의 트인 땅에 서 있음")

	var L := _room_layout(20, 10)
	L.npcs = [{"cell": Vector2i(10, 5), "id": "scout"}]
	var sim = RaidSim.new(db, "factory", _raid_loadout(), 1, L)
	sim.player.pos = Vector2(8.5, 5.5)
	check(sim.hud().npc == -1, "멀면 말을 걸 수 없음")
	sim.player.pos = Vector2(9.5, 5.5)
	sim.player.facing = Vector2.UP
	var h: Dictionary = sim.hud()
	check(h.npc == 0 and h.can_interact and h.interact_label == "대화", "가까이 가면 대화 버튼")
	var talks := 0
	for i in 5:
		sim.tick(1.0 / 30.0, {"interact": true})
		talks += sim.events.filter(func(e): return e.type == "talk").size()
	check(talks == 1 and sim.player.facing.is_equal_approx(Vector2.RIGHT) and sim.npcs[0].facing.is_equal_approx(Vector2.LEFT), "한 번 누르면 한 번만 말을 걸고 서로 마주 봄")

	var bad: Dictionary = db.duplicate(true)
	bad.maps.factory.npcs = ["nobody"]
	bad.npcs.scout.lines = []
	bad.npcs.scout.skin = "none"
	var errors := "\n".join(DataValidator.validate(bad, func(skin): return skin != "none"))
	check("npcs 'nobody' 없음" in errors and "npcs/scout: lines 비어 있음" in errors and "npcs/scout: skin 파일 없음 'none'" in errors, "사람 데이터 검사: %s" % errors)


## 0.38: 스토리 연출: 레이드가 멈추고, 카메라가 얼굴 앞까지 갔다가 제자리로 돌아온다
func _test_story_038() -> void:
	var L := _room_layout(40, 40)
	L.npcs = [{"cell": Vector2i(20, 20), "id": "scout"}]
	var raid := Raid.new()
	root.add_child(raid)
	raid.start(db, "factory", _raid_loadout(), load("res://skins/player.png"), 1, {}, L)
	raid.set_process(false)
	raid.set_physics_process(false)
	raid.sim.player.pos = Vector2(20.9, 21.3)
	for i in 60:
		raid._process(0.05)
	var home: Transform3D = raid._cam.transform
	var left: float = raid.sim.time_left
	raid._talk(0)
	var story = raid.hud.story
	check(story.is_open and not raid.hud.controls.visible, "연출이 열리면 HUD가 숨음")
	var face: Vector3 = raid._npcs[0].position + Vector3(0, 1.5, 0)
	var kept := true
	for i in 30:
		raid._process(1.0 / 30.0)
		kept = kept and not raid._cam.is_position_behind(face) and Rect2(200, 60, 880, 600).has_point(raid._cam.unproject_position(face))
	check(kept, "다가가는 내내 말하는 사람이 화면 안")
	check(raid._cam.position.distance_to(face) < 2.5 and raid._cam.fov < 40.0, "얼굴 앞까지 다가감")
	raid._physics_process(1.0 / 30.0)
	check(raid.sim.time_left == left, "연출 동안 레이드가 멈춤")
	var lines: Array = db.npcs.scout.lines
	story.advance()
	check(story._shown >= lines[0].length() and story._at == 0, "나오는 중에 누르면 마저 보여 줌")
	for i in (lines.size() - 1) * 2:
		story.advance()
	check(story.is_open and story._at == lines.size() - 1, "다 나온 뒤에 누르면 다음 대사")
	story.advance()
	check(not story.is_open and not raid.hud.controls.visible, "마지막 대사에서 누르면 끝나고, 카메라가 돌아올 때까지 HUD는 숨어 있음")
	for i in 30:
		raid._process(1.0 / 30.0)
	check(raid._shot.is_empty() and raid.hud.controls.visible and not story.visible and raid._cam.fov == Raid.CAMERA_FOV and raid._cam.position.distance_to(home.origin) < 0.5 and raid._cam.basis.is_equal_approx(home.basis), "제자리로 돌아오고 HUD가 다시 뜸")
	raid._talk(0)
	raid._process(0.1)
	raid.hud._back()
	check(not story.is_open and not raid.hud.menu.is_open, "뒤로 가기는 연출을 끝냄")
	for i in 30:
		raid._process(1.0 / 30.0)

	# 가방에서 쓰기: 되면 창이 닫히고, 안 되면 이유가 뜬다
	raid.sim.loadout.pouch = [Inventory.new_stack(db.items, "bandage", 1)]
	raid._open_bag()
	raid.hud.window.gear_requested.emit({"method": "use", "args": [{"src": "pouch", "index": 0}]})
	check(raid.hud.window.is_open and raid.sim.player.heal_left == 0.0, "필요 없는 약: 창이 그대로")
	raid.sim.player.hp = 40.0
	raid.hud.window.gear_requested.emit({"method": "use", "args": [{"src": "pouch", "index": 0}]})
	check(not raid.hud.window.is_open and raid.sim.player.heal_left > 0.0, "약을 쓰면 창이 닫히고 치료가 시작됨")
	raid.free()


## 드론을 장착하고 3층 건물(x 5~15, y 5~14, 지붕 7.35m) 남쪽 바깥에 선 레이드. x = 18에 세로 담
func _drone_raid(at := Vector2(10.5, 17.5)):
	var L := _tower_layout()
	for y in range(3, 20):
		Grid.put_side(L.walls, L.size, Vector2i(18, y), Vector2i.LEFT, Grid.WALL)
	var lo := _raid_loadout()
	lo.equipment.drone = Inventory.new_stack(db.items, "drone_scout", 1)
	var sim = RaidSim.new(db, "factory", lo, 1, L)
	sim.player.pos = at
	return sim


## _run과 같지만 드론 알림의 what만 모은다
func _notes(sim, seconds: float, input := {}) -> Array:
	var out := []
	for i in roundi(seconds / 0.05):
		sim.tick(0.05, input)
		out.append_array(sim.events.filter(func(e): return e.type == "drone").map(func(e): return e.what))
	return out


## 0.40 드론 1단계: 띄우기, 비행, 배터리, 돌아오기, 내려앉기, 드론의 시야
func _test_drone_040() -> void:
	var def: Dictionary = db.items.drone_scout.drone
	var none = RaidSim.new(db, "factory", _raid_loadout(), 1, _room_layout(16, 16))
	none.tick(0.05, {"drone": true})
	check(none.drone.is_empty() and none.hud().drone.is_empty(), "드론이 없으면 아무 일도 없음")

	# 띄우면 장비 칸에서 빠져 저절로 떠오르고, 조종하는 동안 몸은 서 있다
	var sim = _drone_raid()
	var body: Vector2 = sim.player.pos
	sim.tick(0.05, {"drone": true})
	check(Drone.piloting(sim) and sim.loadout.equipment.drone == null and sim.hud().drone.state == "fly", "띄우기")
	_run(sim, 2.0)
	check(absf(sim.drone.alt - Drone.TAKEOFF) < 0.2, "저절로 떠오름: %.2f" % sim.drone.alt)
	var from: Vector2 = sim.drone.pos
	var left: float = sim.time_left
	_run(sim, 0.5, {"move": Vector2.LEFT, "fire": true})
	check(absf(from.x - sim.drone.pos.x - 0.5 * float(def.speed)) < 0.4 and sim.drone.facing == Vector2.LEFT, "수평 이동: %.2f" % (from.x - sim.drone.pos.x))
	check(sim.player.pos == body and sim.bullets.is_empty() and sim.time_left < left, "몸은 그 자리, 쏘지 않음, 시간은 흐름")

	# 건물은 지붕보다 높아야 넘고, 지붕 위로는 그 아래로 내려가지 못한다
	sim.drone.pos = body
	_run(sim, 1.5, {"move": Vector2.UP})
	check(absf(sim.drone.pos.y - 14.42) < 0.05, "벽 앞에서 멈춤: %.2f" % sim.drone.pos.y)
	_run(sim, float(def.alt_max) / float(def.climb_speed) + 0.5, {"climb": 1.0})
	check(is_equal_approx(sim.drone.alt, float(def.alt_max)), "최고 고도에서 멈춤")
	_run(sim, 0.6, {"move": Vector2.UP})
	_run(sim, float(def.alt_max) / float(def.climb_speed) + 0.5, {"climb": -1.0})
	check(sim.drone.pos.y < 13.0 and is_equal_approx(sim.drone.alt, Drone.over_roof(3)), "지붕 위까지만 내려감: %.2f" % sim.drone.alt)

	# 담은 1층 높이에서만 막고, 바로 위로는 내려앉지 못한다
	sim = _drone_raid(Vector2(16.5, 17.5))
	sim.tick(0.05, {"drone": true})
	_run(sim, 0.6, {"climb": -1.0, "move": Vector2.RIGHT})
	check(sim.drone.alt == Drone.MIN_ALT and absf(sim.drone.pos.x - 17.58) < 0.05, "낮으면 담에 막힘: %.2f" % sim.drone.pos.x)
	_run(sim, 1.0, {"climb": 1.0})
	sim.drone.pos.x = 18.0
	_run(sim, 1.5, {"climb": -1.0})
	check(is_equal_approx(sim.drone.alt, Grid.STORY), "담 위로는 내려가지 못함: %.2f, %.2f" % [sim.drone.pos.x, sim.drone.alt])
	_run(sim, 0.4, {"move": Vector2.RIGHT})
	_run(sim, 1.5, {"climb": -1.0})
	check(sim.drone.pos.x > 18.4 and sim.drone.alt == Drone.MIN_ALT, "넘어가서는 내려감")

	# 신호 거리
	var L := _room_layout(120, 20)
	L.spawn = Vector2i(5, 10)
	var lo := _raid_loadout()
	lo.equipment.drone = Inventory.new_stack(db.items, "drone_scout", 1)
	var far = RaidSim.new(db, "factory", lo, 1, L)
	far.tick(0.05, {"drone": true})
	_run(far, 10.0, {"move": Vector2.RIGHT})
	check(absf(far.drone.pos.distance_to(far.player.pos) - float(def.signal)) < 0.01, "신호 거리에서 멈춤: %.1f" % far.drone.pos.distance_to(far.player.pos))

	# 배터리: 오르는 동안 더 닳고, 다 닳으면 내려앉아 주울 수 있는 더미가 된다
	var charge: float = far.drone.stack.charge
	_run(far, 1.0)
	check(absf(charge - far.drone.stack.charge - 1.0) < 0.06, "떠 있으면 1초에 1초씩")
	charge = far.drone.stack.charge
	_run(far, 1.0, {"climb": 1.0})
	check(absf(charge - far.drone.stack.charge - float(def.climb_drain)) < 0.1, "오르는 동안은 더")
	far.drone.stack.charge = 0.3
	var seen := _notes(far, 4.0, {"move": Vector2.RIGHT})
	check("dead" in seen and far.drone.is_empty() and far.loadout.equipment.drone == null, "배터리가 떨어지면 내려앉음")
	var pile: Dictionary = far.crates[-1]
	check(pile.pile and pile.pos.distance_to(Vector2(55, 10.5)) < 3.0 and pile.items == [{"id": "drone_scout", "qty": 1, "dur": 100.0, "charge": 0.0}], "그 자리에 남음: %s" % pile)
	far.player.pos = pile.pos
	Interact.open_crate(far, far.crates.size() - 1)
	check(Bag.gear(far, "equip", ["loot", 0, "drone"]).ok and far.hud().drone.charge == 0.0, "걸어가 주워 다시 장착")
	seen = _notes(far, 0.05, {"drone": true})
	check(far.drone.is_empty() and seen == ["empty"], "빈 배터리로는 못 띄움")
	sim = _drone_raid()
	sim.tick(0.05, {"drone": true})
	sim.drone.pos = Vector2(10.5, 9.5)
	sim.drone.alt = 9.0
	sim.drone.stack.charge = 0.01
	_run(sim, 2.0)
	check(sim.drone.is_empty() and not sim.layout.buildings[0].rect.has_point(Grid.cell_of(sim.crates[-1].pos)) and sim.floor_of(sim.crates[-1].pos) == 0, "지붕 위에서 떨어지면 건물 밖 땅에: %s" % sim.crates[-1].pos)

	# 회수: 건물을 넘어 돌아와 남은 배터리 그대로 장비 칸으로. 그동안 몸은 움직인다. 오는 중에 다시 조종할 수 있다
	sim = _drone_raid()
	sim.tick(0.05, {"drone": true})
	sim.drone.pos = Vector2(10.5, 3.5)
	sim.tick(0.05, {"drone": true})
	check(sim.drone.state == "home" and not Drone.piloting(sim), "회수")
	_run(sim, 0.5, {"move": Vector2.DOWN})
	check(sim.player.pos.y > 18.5, "돌아오는 동안 걸을 수 있음")
	sim.tick(0.05, {"drone": true})
	check(Drone.piloting(sim), "오는 중에 다시 조종")
	sim.tick(0.05, {"drone": true})
	seen = _notes(sim, 10.0)
	check(sim.drone.is_empty() and "docked" in seen and sim.loadout.equipment.drone.charge < 90.0 and sim.loadout.equipment.drone.charge > 75.0, "건물을 넘어 돌아옴: %s" % [sim.loadout.equipment.drone])
	for x in [17.58, 18.42]:  # 담에 붙어 서 있어도
		sim.player.pos = Vector2(x, 10.5)
		sim.tick(0.05, {"drone": true})
		sim.tick(0.05, {"drone": true})
		_run(sim, 3.0)
		check(sim.drone.is_empty(), "담에 붙어 서도 돌아옴: %.2f" % x)

	# 맞으면 화면이 내 몸으로 돌아온다. 탈출하면 떠 있던 드론도 함께 나간다
	sim.tick(0.05, {"drone": true})
	_run(sim, 1.5)
	Gunplay.hit_player(sim, db.items.pistol_p12.weapon, Vector2.UP)
	Drone.update(sim, 0.05, {})
	check(sim.drone.state == "home", "맞으면 자동 회수")
	sim.player.pos = Vector2(20.5, 20.5)
	sim.drone.pos = Vector2(2.5, 2.5)
	sim.player.extract_t = 99.0
	sim.tick(0.05, {})
	check(sim.outcome == "extracted" and sim.loadout.equipment.drone != null and sim.drone.is_empty(), "탈출하면 드론도 함께")

	# 떠 있는 동안 다른 드론을 장착했으면 배낭으로 돌아온다
	sim = _drone_raid()
	sim.tick(0.05, {"drone": true})
	sim.loadout.equipment.drone = Inventory.new_stack(db.items, "drone_scout", 1)
	sim.tick(0.05, {"drone": true})
	_run(sim, 3.0)
	check(sim.drone.is_empty() and Inventory.count(sim.loadout.backpack, "drone_scout") == 1, "칸이 찼으면 배낭으로")

	# 시야: 사방 18m. 담은 1층 높이에서만 가리고, 건물 안은 같은 높이의 층만 보이고, 지붕 아래는 안 보인다
	sim = _drone_raid(Vector2(16.5, 16.5))
	sim.tick(0.05, {"drone": true})
	check(Senses.can_see(sim, Vector2(16.5, 21.5)) and Senses.can_see(sim, Vector2(16.5, 1.5)), "사방이 보임")
	check(not Senses.can_see(sim, Vector2(20.5, 16.5)), "낮으면 담 너머는 안 보임")
	sim.drone.alt = 3.0
	check(Senses.can_see(sim, Vector2(20.5, 16.5)) and not Senses.can_see(sim, Vector2(3.5, 4.5)), "담 위에서는 너머가 보이고, 더 높은 건물 뒤는 안 보임")
	sim.drone.alt = 11.0
	check(Senses.can_see(sim, Vector2(3.5, 4.5)) and range(3).all(func(f): return not Senses.can_see(sim, Vector2(10.5, 10.5 + 24 * f))), "지붕보다 높으면 건물 뒤도 보이고 안은 안 보임")
	sim.drone.pos = Vector2(10.9, 17.5)
	sim.drone.alt = 1.5
	check(Senses.can_see(sim, Vector2(10.9, 11.5)) and not Senses.can_see(sim, Vector2(10.9, 11.5 + 24)), "낮으면 출입구 안이 보임")
	Grid.put_side(sim.layout.walls, sim.layout.size, Vector2i(10, 24 + 13), Vector2i.DOWN, Grid.DOOR)
	sim.doors.append({"cell": Vector2i(10, 24 + 13), "dir": Vector2i.DOWN, "pos": Vector2(10.5, 38), "key": "", "open": false})
	sim.drone.alt = 3.0
	check(not Senses.can_see(sim, Vector2(10.9, 11.5 + 24)), "2층 높이: 닫힌 문 안은 안 보임")
	Interact.set_door(sim, sim.doors[-1], true)
	check(Senses.can_see(sim, Vector2(10.9, 11.5 + 24)) and not Senses.can_see(sim, Vector2(10.9, 11.5)), "문이 열리면 그 층이 보임")
	var poly: PackedVector2Array = Senses.vision_polygon(sim)
	check(range(8).all(func(i): return Geometry2D.is_point_in_polygon(sim.drone.pos + Vector2.from_angle(i * PI / 4.0) * 1.5, poly)), "보이는 영역이 드론 둘레")
	sim.tick(0.05, {"drone": true})
	check(not Senses.can_see(sim, Vector2(3.5, 4.5)) and Senses.eye(sim).pos == sim.player.pos, "회수하면 다시 내 눈")


## 0.40 드론 아이템: 저장, 충전, 화면 동작
func _test_drone_items_040() -> void:
	var g := GameState.new()
	GameState.delete_slot(SAVE)
	g.setup(db, SAVE)
	g.profile.credits = 9000
	check(g.buy("quartermaster", "drone_scout", 1).ok and g.buy("quartermaster", "battery_cell", 2).ok, "상인이 드론과 배터리를 팖")
	var at: int = g.profile.stash.find_custom(func(s): return s.id == "drone_scout")
	check(g.profile.stash[at].charge == 90.0 and g.equip("stash", at, "drone").ok, "가득 찬 채로 사서 장착")
	at = g.profile.stash.find_custom(func(s): return s.id == "battery_cell")
	var sel := {"src": "stash", "index": at}
	var label := func(): return HideoutLogic.actions(sel, g.profile, db, "gear", "").map(func(a): return a.label).filter(func(t): return "드론" in t)
	check(label.call() == [] and not g.use_kit("stash", at, "drone").ok, "가득 차 있으면 충전할 것이 없음")
	g.profile.equipment.drone.charge = 10.0
	check(label.call() == ["드론 충전 +45초"], "충전 동작: %s" % [label.call()])
	# 드론을 골라도 바로 충전하고 고친다 (0.42). 가진 것이 없거나 가득 찼으면 나오지 않는다
	var care := func(profile: Dictionary, page: String): return HideoutLogic.actions({"src": "slot", "slot": "drone"}, profile, db, page, "").filter(func(a): return a.method == "use_kit").map(func(a): return [a.label, a.args])
	check(care.call(g.profile, "gear") == [["드론 충전 +45초", ["stash", at, "drone"]]], "드론을 골라 충전: %s" % [care.call(g.profile, "gear")])
	var both: Dictionary = g.profile.duplicate(true)
	both.equipment.drone.dur = 40.0
	both.backpack = [Inventory.new_stack(db.items, "kit_drone", 1), Inventory.new_stack(db.items, "battery_cell", 1)]
	check(care.call(both, "gear")[0] == ["드론 충전 +45초", ["stash", at, "drone"]], "거점에서는 창고의 배터리부터: %s" % [care.call(both, "gear")])
	both.erase("stash")
	check(care.call(both, "raid") == [["드론 고치기 +50", ["backpack", 0, "drone"]], ["드론 충전 +45초", ["backpack", 1, "drone"]]], "레이드에서도, 배낭의 것부터: %s" % [care.call(both, "raid")])
	both.backpack = []
	check(care.call(both, "raid") == [], "배터리가 없으면 충전 동작이 없음")
	check(g.use_kit("stash", at, "drone").ok and g.profile.equipment.drone.charge == 55.0 and g.use_kit("stash", at, "drone").ok and g.profile.equipment.drone.charge == 90.0 and Inventory.count(g.profile.stash, "battery_cell") == 0, "셀 하나에 45초, 가득까지만")
	g.profile.equipment.drone.charge = 33.5
	g._commit(g.profile)
	var again := GameState.new()
	again.setup(db, SAVE)
	check(again.profile.equipment.drone.charge == 33.5, "저장하고 불러와도 배터리가 그대로")
	check(HideoutLogic.describe(again.profile.equipment.drone, db).has("배터리 33 / 90초"), "상세에 배터리")
	for id in db.items:
		check(not HideoutLogic.describe(Inventory.new_stack(db.items, id, 1), db).is_empty(), "%s: 상세 설명" % id)
	check("거리 3~14m" in HideoutLogic.describe(Inventory.new_stack(db.items, "throw_frag", 1), db), "던지는 거리")
	# 드론 칸이 없던 저장, 배터리 값이 없거나 틀린 저장
	var old: Dictionary = JSON.parse_string(SaveCodec.encode(g.profile))
	old.equipment.erase("drone")
	old.stash = [{"id": "drone_scout", "qty": 1}, {"id": "drone_scout", "qty": 1, "charge": 999}, {"id": "drone_scout", "qty": 1, "charge": -5}]
	var p: Dictionary = SaveCodec.decode(JSON.stringify(old), db).profile
	check(p.equipment.drone == null and p.stash.map(func(s): return s.charge) == [90.0, 90.0, 0.0], "예전 저장도 열림: %s" % [p.stash])
	# 레이드의 가방에서도 충전한다
	var sim = _drone_raid()
	sim.loadout.equipment.drone.charge = 0.0
	sim.loadout.pouch = [Inventory.new_stack(db.items, "battery_cell", 1)]
	check(Bag.gear(sim, "use_kit", ["pouch", 0, "drone"]).ok and sim.loadout.equipment.drone.charge == 45.0 and sim.loadout.pouch.is_empty(), "레이드에서 충전")
	var bad := db.duplicate(true)
	bad.items.drone_scout.drone.alt_max = 5.0
	bad.items.battery_cell.tool.repair = "toaster"
	var why := "\n".join(DataValidator.validate(bad, func(_s): return true))
	check("drone.alt_max" in why and "battery_cell: tool.repair" in why, "지붕을 못 넘는 고도와 잘못된 도구를 알려 줌: %s" % why)
	g.free()
	again.free()


## 0.41 건물 안 비행: 출입구·문·깨진 창·계단으로 드나들기, 안에서 띄우기, 안팎을 잇는 귀환. 건물은 _tower_layout (3층, 남쪽 출입구, 서북쪽 계단실)
func _test_drone_inside_041() -> void:
	var sim = _drone_raid()
	var fly := func(sec: float, input: Dictionary) -> float:  # 나는 동안 한 틱에 고도가 가장 크게 바뀐 값
		var jump := 0.0
		for i in roundi(sec * 30.0):
			var was: float = sim.drone.alt
			sim.tick(1.0 / 30.0, input)
			jump = maxf(jump, absf(sim.drone.alt - was))
		return jump
	sim.tick(0.05, {"drone": true})
	fly.call(1.8, {"move": Vector2.UP, "climb": -1.0})
	var d: Dictionary = sim.drone
	check(d.story == 0 and absf(d.pos.y - 5.42) < 0.05 and d.alt == Drone.MIN_ALT, "낮게 날아 출입구로 들어감: %s %.2f" % [d.pos, d.alt])
	fly.call(1.0, {"climb": 1.0})
	check(d.alt == Drone.MAX_IN, "안에서는 문 높이까지만")
	check(Senses.can_see(sim, Vector2(13.5, 12.5)) and not Senses.can_see(sim, Vector2(13.5, 12.5 + 24)), "들어간 층의 안이 보임")

	# 계단: 서쪽으로 올라 층계참에서 동쪽으로 돌면 위층이다. 고도는 끊기지 않는다
	d.pos = Vector2(7, 11)
	var jump: float = fly.call(0.9, {"move": Vector2.UP})
	jump = maxf(jump, fly.call(0.4, {"move": Vector2.RIGHT}))
	jump = maxf(jump, fly.call(0.9, {"move": Vector2.DOWN}))
	check(d.story == 1 and d.pos.y > 10.5 and d.alt >= Grid.STORY + Drone.MIN_ALT and d.alt <= Grid.STORY + Drone.MAX_IN and jump < 0.28, "계단으로 2층에: %s층 %.2f, 한 틱에 %.2f" % [d.story, d.alt, jump])
	check(Senses.can_see(sim, Vector2(13.5, 12.5 + 24)) and not Senses.can_see(sim, Vector2(13.5, 12.5)) and Drone.on_map(sim) == d.pos + Vector2(0, 24), "이제 2층이 보임")

	# 유리창은 막고, 깨지면 지나간다
	var cell := Vector2i(12, 24 + 13)
	for m in [[sim.layout.walls, sim.layout.size, cell], [sim.sky[1].walls, Vector2i(24, 24), Vector2i(12, 13)]]:
		Grid.put_side(m[0], m[1], m[2], Vector2i.DOWN, Grid.WINDOW)
	d.pos = Vector2(12.5, 11.5)
	fly.call(0.6, {"move": Vector2.DOWN})
	check(d.story == 1 and absf(d.pos.y - 13.58) < 0.05, "닫힌 창은 못 지나감: %s" % d.pos)
	Interact.shatter(sim, cell, Vector2i.DOWN, false)
	fly.call(0.4, {"move": Vector2.DOWN})
	check(d.story == -1 and d.pos.y > 14.5 and d.alt > Grid.STORY, "깨진 창으로 나감: %s %.2f" % [d.pos, d.alt])
	fly.call(0.6, {"move": Vector2.UP})
	check(d.story == 1 and d.pos.y < 13.0, "깨진 창으로 들어감")

	d.merge({"pos": Vector2(7, 6), "story": 2, "alt": Grid.STORY * 2.0 + Drone.MIN_ALT}, true)
	fly.call(0.6, {"move": Vector2.RIGHT})
	check(d.story == 2 and d.pos.x < 8.0, "맨 위층 난간 너머에서는 더 오를 층이 없음: %s층 %s" % [d.story, d.pos])
	d.merge({"pos": Vector2(12.5, 11.5), "story": 1, "alt": Grid.STORY + Drone.MIN_ALT}, true)

	# 귀환: 건물 안에서 밖의 나에게, 밖에서 3층의 나에게. 문이 닫혀 있으면 기다린다
	d.stack.charge = 90.0
	d.pos = Vector2(13.5, 6.5)
	sim.tick(0.05, {"drone": true})
	check("docked" in _notes(sim, 8.0) and sim.drone.is_empty(), "2층에서 밖의 나에게 돌아옴")
	var up = _drone_raid(Vector2(13.5, 6.5 + 48))
	up.tick(0.05, {"drone": true})
	check(Drone.piloting(up) and up.drone.story == 2 and up.drone.alt >= Grid.STORY * 2.0 + Drone.MIN_ALT, "건물 안 위층에서 띄움")
	up.drone.pos = Vector2(20.5, 20.5)
	up.drone.story = -1
	up.tick(0.05, {"drone": true})
	check("docked" in _notes(up, 14.0) and up.loadout.equipment.drone != null, "밖에서 계단으로 3층의 나에게 돌아옴: %s" % up.drone)
	for x in [10, 11]:
		Grid.put_side(up.layout.walls, up.layout.size, Vector2i(x, 13), Vector2i.DOWN, Grid.WALL if x == 10 else Grid.DOOR)
	var door := {"cell": Vector2i(11, 13), "dir": Vector2i.DOWN, "pos": Vector2(11.5, 14), "key": "", "open": false}
	up.doors.append(door)
	up.sky.clear()
	up.player.pos = Vector2(13.5, 8.5)
	up.tick(0.05, {"drone": true})
	up.drone.pos = Vector2(20.5, 20.5)
	up.drone.story = -1
	up.tick(0.05, {"drone": true})
	_run(up, 8.0)
	check(not up.drone.is_empty() and up.drone.state == "home" and up.drone.story == -1 and up.drone.goal.y == 0.0 and up.drone.way.is_empty(), "문이 닫혀 있으면 밖에서 기다림")
	Interact.set_door(up, door, true)
	var inside := false
	for i in 30 * 10:
		up.tick(1.0 / 30.0, {})
		if not up.drone.is_empty() and up.drone.pos.distance_to(door.pos) < 0.3:
			inside = inside or Interact.in_doorway(up, door.pos, door.dir)
	check(inside and up.drone.is_empty(), "문이 열리면 들어와 돌아옴. 지나는 동안 문간이 막힘")

	# 안에서 배터리가 떨어지면 그 층에 내려앉는다. 지하와 엘리베이터 안에서는 신호가 없다
	var low = _drone_raid(Vector2(12.5, 11.5 + 24))
	low.tick(0.05, {"drone": true})
	low.drone.stack.charge = 0.01
	_run(low, 1.0)
	check(low.drone.is_empty() and low.floor_of(low.crates[-1].pos) == 1 and low.crates[-1].pos.distance_to(low.player.pos) < 1.0, "2층에서 떨어지면 2층에: %s" % low.crates[-1].pos)
	var deep = RaidSim.new(db, "factory", _drone_raid().loadout, 3)
	deep.enemies.clear()
	var lift: Dictionary = deep.lifts[0]
	for at in [Vector2(lift.rect.get_center()), Vector2(deep.layout.under.rooms[0].get_center()) + Vector2(0, deep.under_row)]:
		deep.player.pos = at
		check(_notes(deep, 0.05, {"drone": true}) == ["signal"] and deep.drone.is_empty(), "엘리베이터와 지하에서는 신호가 없음")
	# 지하로 내려가는 계단 앞까지만
	var hatch: Rect2i = deep.layout.buildings.filter(func(b): return b.kind == "hatch")[0].rect
	deep.player.pos = Vector2(hatch.position) + Vector2(3, 6.5)
	deep.tick(0.05, {"drone": true})
	_run(deep, 0.9, {"move": Vector2.UP})
	_run(deep, 0.6, {"move": Vector2.LEFT})
	check(deep.drone.story == 0 and deep.drone.pos.x >= hatch.position.x + 2.0, "지하로는 내려가지 못함: %s" % deep.drone.pos)


## 0.41 적의 반응: 드론을 알아보고 쏘고, 소리를 듣고 찾아온다. 내가 어디 있는지는 모른다
func _test_drone_enemies_041() -> void:
	var def: Dictionary = db.items.drone_scout.drone
	var set_up := func(enemy_at: Vector2, facing: Vector2, drone_at: Vector2, alt: float, kind := "scrapper"):
		var sim = _drone_raid(Vector2(2.5, 2.5))  # 나는 건물 뒤에 있다
		sim.tick(0.05, {"drone": true})
		sim.drone.merge({"pos": drone_at, "alt": alt, "rise": false, "buzz": 0.0}, true)
		sim.enemies = [_idle_enemy(enemy_at, facing)]
		sim.enemies[0].id = kind
		return sim
	var sim = set_up.call(Vector2(15.5, 20.5), Vector2.LEFT, Vector2(9.5, 20.5), 3.0)
	var e: Dictionary = sim.enemies[0]
	var seen := _run(sim, 4.0)
	check(e.state == "attack" and e.aerial and "shot" in seen and "drone_hit" in seen and sim.drone.stack.dur < 100.0, "가까운 드론을 알아보고 쏨: %.0f" % sim.drone.stack.dur)
	check(e.last_known.distance_to(Vector2(9.5, 20.5)) < 0.1 and sim.player.hp == float(db.rules.player.hp) and sim.bullets.is_empty(), "겨눈 것은 드론이고 나는 모름")
	var hp: float = sim.drone.stack.dur
	Grid.put_side(sim.sky[1].walls, Vector2i(24, 24), Vector2i(12, 20), Vector2i.LEFT, Grid.WALL)
	sim.flak.clear()
	Gunplay.shoot_drone(sim, 0, db.items[db.enemies.scrapper.weapon].weapon, 0.0, 1.0)
	_run(sim, 0.3)
	check(sim.drone.stack.dur == hp and e.state == "search" and e.last_known.distance_to(Vector2(9.5, 20.5)) < 0.1, "가려지면 총알이 벽에 막히고 마지막으로 본 자리를 찾음")

	# 알아보는 거리는 시야의 spot_mult배 (높이까지 잰 거리). 그보다 멀면 소리만 듣고 찾아온다
	var far := float(db.enemies.scrapper.vision_range) * float(def.spot_mult)
	sim = set_up.call(Vector2(4.5 + far + 0.5, 20.5), Vector2.LEFT, Vector2(4.5, 20.5), 1.5)
	sim.tick(0.05, {})
	check(sim.enemies[0].state == "search" and sim.enemies[0].last_known.distance_to(Vector2(4.5, 20.5)) < 0.1, "멀면 소리 난 곳을 찾아옴")
	sim = set_up.call(Vector2(9.5, 20.5), Vector2.LEFT, Vector2(4.5, 20.5), 9.0)
	sim.tick(0.05, {})
	check(not sim.enemies[0].aerial, "높이 날면 바로 옆이어도 알아보지 못함")
	sim = set_up.call(Vector2(14.5, 20.5), Vector2.RIGHT, Vector2(4.5, 20.5), 12.0)
	_run(sim, 1.5)
	check(sim.enemies[0].state == "patrol", "높이 날면 소리도 덜 들림")
	sim = set_up.call(Vector2(17.5, 20.5), Vector2.RIGHT, Vector2(4.5, 20.5), 2.0, "rifleman")
	sim.tick(0.05, {})
	check(sim.enemies[0].state == "search", "낮으면 13m 밖에서도 들림")

	# 나와 드론이 함께 보이면 나를 먼저. 목표가 바뀌면 다시 겨눈다
	sim = set_up.call(Vector2(15.5, 20.5), Vector2.LEFT, Vector2(12.5, 20.5), 2.0)
	e = sim.enemies[0]
	_run(sim, 0.4)
	check(e.aerial and e.aim_t > 0.2, "드론을 겨눔")
	sim.player.pos = Vector2(9.5, 20.5)
	sim.tick(0.05, {})
	check(not e.aerial and e.aim_t < 0.1 and e.last_known == sim.player.pos, "내가 보이면 나를 다시 겨눔")

	# 층이 다르면 보이지 않는다. 위층 창 안의 드론은 땅에서도 보이고, 쏘면 유리가 깨진다
	sim = set_up.call(Vector2(12.5, 11.5), Vector2.LEFT, Vector2(11.5, 11.5), 3.6)
	sim.drone.story = 1
	sim.tick(0.05, {})
	check(not sim.enemies[0].aerial, "바로 위층의 드론은 안 보임")
	sim = set_up.call(Vector2(12.5, 18.5), Vector2.UP, Vector2(12.5, 12.5), 3.6)
	for m in [[sim.layout.walls, sim.layout.size, Vector2i(12, 24 + 13)], [sim.sky[1].walls, Vector2i(24, 24), Vector2i(12, 13)]]:
		Grid.put_side(m[0], m[1], m[2], Vector2i.DOWN, Grid.WINDOW)
	sim.drone.story = 1
	seen = _run(sim, 2.0)
	check("glass" in seen and "drone_hit" in seen and Grid.side(sim.sky[1].walls, Vector2i(24, 24), Vector2i(12, 13), Vector2i.DOWN) == Grid.OPEN, "창 안의 드론을 쏘면 유리가 깨지고 길이 트임")

	# 바로 머리 위의 드론을 쏴도 오류가 없다. 계단으로 달아나도 드론을 겨눈 적은 내 자리를 모른다
	sim = set_up.call(Vector2(16.5, 18.5), Vector2.LEFT, Vector2(16.5, 18.5), 4.0)
	seen = _run(sim, 1.5)
	check("drone_hit" in seen, "바로 위의 드론도 쏨")


## 0.41 부서지기와 수리: 떨어진 자리에 남고, 수리 키트로 고쳐야 다시 띄운다
func _test_drone_repair_041() -> void:
	var sim = _drone_raid()
	sim.tick(0.05, {"drone": true})
	_run(sim, 1.0)
	Drone.hurt(sim, 60.0)
	check(is_equal_approx(sim.hud().drone.hp, 0.4) and Drone.piloting(sim), "맞은 만큼 체력이 줄어듦")
	sim.events.clear()
	Drone.hurt(sim, 60.0)
	check(sim.events.any(func(e): return e.get("what") == "crash") and not Drone.piloting(sim), "체력이 다하면 화면이 돌아옴")
	_run(sim, 2.0)
	var pile: Dictionary = sim.crates[-1]
	check(sim.drone.is_empty() and pile.pile and pile.items[0].dur == 0.0 and pile.items[0].charge > 80.0, "부서진 채 바닥에 남음: %s" % [pile.items])
	sim.player.pos = pile.pos
	Interact.open_crate(sim, sim.crates.size() - 1)
	check(Bag.gear(sim, "equip", ["loot", 0, "drone"]).ok and Inventory.gauge(sim.loadout.equipment.drone, db.items.drone_scout) == 0.0, "주워서 장착. 칸의 막대는 비어 보임")
	check(_notes(sim, 0.05, {"drone": true}) == ["broken"] and sim.drone.is_empty(), "고장 나면 못 띄움")
	sim.loadout.backpack = [Inventory.new_stack(db.items, "kit_drone", 1)]
	var sel := {"src": "backpack", "index": 0}
	check(HideoutLogic.actions(sel, sim.loadout, db, "raid", "").any(func(a): return a.label == "드론 고치기 +50"), "수리 동작")
	check(Bag.gear(sim, "use_kit", ["backpack", 0, "drone"]).ok and sim.loadout.equipment.drone.dur == 50.0 and sim.loadout.backpack.is_empty(), "수리 키트 하나에 50")
	sim.tick(0.05, {"drone": true})
	check(Drone.piloting(sim), "고치면 다시 뜸")
	check(HideoutLogic.describe(sim.drone.stack, db).has("체력 50 / 100"), "상세에 체력")
	# 체력이 없던 0.40의 저장은 멀쩡한 드론으로 열린다
	var old: Dictionary = JSON.parse_string(SaveCodec.encode(SaveCodec.new_profile(db)))
	old.stash = [{"id": "drone_scout", "qty": 1, "charge": 30}, {"id": "drone_scout", "qty": 1, "charge": 30, "dur": 12}]
	var p: Dictionary = SaveCodec.decode(JSON.stringify(old), db).profile
	check(p.stash.map(func(s): return [s.dur, s.charge]) == [[100.0, 30.0], [12.0, 30.0]], "저장된 체력: %s" % [p.stash])


## 0.40 드론 화면: 버튼, 카메라, 스틱, 배터리 막대
## 0.43 공정한 적: 보거나 듣거나 맞은 것만 안다. 번호는 docs/ai-plan.md 6장의 규칙
func _test_ai_fair_043() -> void:
	var dt := 1.0 / 30.0
	var L := _room_layout(40, 24)
	var set_up := func(me: Vector2, my_facing: Vector2, at: Vector2, facing: Vector2, kind := "scrapper", seed := 1):
		var sim = RaidSim.new(db, "factory", _raid_loadout(), seed, L)
		sim.player.pos = me
		sim.player.facing = my_facing
		sim.enemies = [_idle_enemy(at, facing)]
		sim.enemies[0].id = kind
		return sim

	# 1. 등 뒤에서 맞은 적은 쏜 자리로 돌아선다
	var gun: Dictionary = db.items.pistol_p12.weapon
	for seed in 8:
		var sim = set_up.call(Vector2(4.5, 12.5), Vector2.RIGHT, Vector2(20.5, 12.5), Vector2.RIGHT, "scrapper", seed)
		Gunplay.hit_enemy(sim, 0, gun, sim.player.pos)
		var e: Dictionary = sim.enemies[0]
		check(e.state == "attack" and e.act == "alarm" and e.last_known == sim.player.pos, "맞으면 바로 쏜 자리를 알아챔")
		var guess: Vector2 = e.last_known
		sim.player.pos = Vector2(4.5, 3.5 + seed)
		sim.tick(dt, {})
		check(e.last_known == guess, "규칙 1: 안 보이는 내가 자리를 옮겨도 기억은 그대로")
	var sim = set_up.call(Vector2(4.5, 4.5), Vector2.DOWN, Vector2(20.5, 12.5), Vector2.RIGHT)
	sim.enemies[0].hp = 500.0
	Throwables.explode(sim, Vector2(22.5, 12.5), db.items.throw_frag["throw"])
	check(sim.enemies[0].last_known.distance_to(Vector2(22.5, 12.5)) < 1.5, "폭발에 맞으면 내가 아니라 터진 곳을 본다")
	sim = set_up.call(Vector2(4.5, 12.5), Vector2.RIGHT, Vector2(20.5, 16.5), Vector2.UP)
	EnemyAI.notice(sim, Vector2(20.5, 12.5))
	check(sim.enemies[0].state == "search" and sim.enemies[0].last_known.distance_to(sim.player.pos) > 7.0 and sim.enemies[0].last_known.x < 14.0, "레이저를 본 적도 빛이 온 쪽만 안다")

	# 2. 의심 게이지: 가까울수록 빨리 차고, 차기 전에는 쏘지 않는다
	var times := []
	for gap in [3.0, 9.0, 15.0]:
		sim = set_up.call(Vector2(20.5 - gap, 12.5), Vector2.RIGHT, Vector2(20.5, 12.5), Vector2.LEFT)
		var n := 0
		while sim.enemies[0].state != "attack" and n < 60:
			check(sim.bullets.is_empty(), "규칙 2: 알아보기 전에는 쏘지 않음")
			sim.tick(dt, {})
			n += 1
		times.append(n * dt)
	check(times[0] < times[1] and times[1] < times[2] and times[0] >= 0.15 and times[2] <= 0.65, "의심 게이지는 가까울수록 빨리 참 %s" % [times])
	sim = set_up.call(Vector2(8.5, 12.5), Vector2.RIGHT, Vector2(20.5, 12.5), Vector2.LEFT)
	_run(sim, 0.3)
	check(sim.enemies[0].glimpse and sim.enemies[0].state == "patrol" and sim.enemies[0].sus > 0.5, "의심하는 중")
	sim.smokes = [{"pos": Vector2(14.5, 12.5), "r": 2.0, "left": 9.0}]
	sim.tick(dt, {})
	check(sim.enemies[0].state == "search" and sim.enemies[0].last_known == Vector2(8.5, 12.5), "다 차기 직전에 숨으면 본 자리로 확인하러 옴")
	sim = set_up.call(Vector2(8.5, 12.5), Vector2.RIGHT, Vector2(20.5, 12.5), Vector2.LEFT)
	_run(sim, 0.12)
	sim.smokes = [{"pos": Vector2(14.5, 12.5), "r": 2.0, "left": 9.0}]
	_run(sim, 1.0)
	check(sim.enemies[0].state == "patrol" and sim.enemies[0].sus == 0.0, "잠깐 스친 것은 잊는다")
	var hard = RaidSim.new(db, "factory", _raid_loadout(), 1, L, db.difficulty.hard)
	hard.player.pos = Vector2(8.5, 12.5)
	hard.enemies = [_idle_enemy(Vector2(20.5, 12.5), Vector2.LEFT)]
	_run(hard, 0.35)
	check(hard.enemies[0].state == "attack", "어려움은 더 빨리 알아봄")

	# 몸을 돌리는 데 시간이 걸린다. 중무장 경비는 더 느리다
	var turned := {}
	for kind in ["rifleman", "heavy_guard"]:
		sim = set_up.call(Vector2(19.0, 12.5), Vector2.RIGHT, Vector2(20.5, 12.5), Vector2.RIGHT, kind)
		_run(sim, 0.2)
		turned[kind] = absf(sim.enemies[0].facing.angle_to(Vector2.RIGHT))
	check(turned.rifleman > turned.heavy_guard and turned.heavy_guard > 0.3 and turned.rifleman < 1.3, "돌아보는 데 걸리는 시간 %s" % turned)

	# 가까이는 넓게, 멀리는 좁게 본다 (약탈자의 시야각은 100도)
	sim = set_up.call(Vector2(2.5, 2.5), Vector2.RIGHT, Vector2(20.5, 12.5), Vector2.LEFT)
	var at_deg := func(deg: float, gap: float): return EnemyAI.sees(sim, sim.enemies[0], Vector2(20.5, 12.5) + Vector2.LEFT.rotated(deg_to_rad(deg)) * gap, 2.0)
	check(at_deg.call(60, 3.0) and not at_deg.call(60, 10.0) and at_deg.call(38, 10.0) and not at_deg.call(47, 14.0), "가까이는 넓게, 멀리는 좁게 봄")

	# 3. 내가 못 본 적의 첫 발은 가만히 있어도 맞지 않고, 그 뒤로는 맞는다
	for seed in 8:
		sim = set_up.call(Vector2(8.5, 12.5), Vector2.LEFT, Vector2(18.5, 12.5), Vector2.LEFT, "rifleman", seed)
		var shots := 0
		var clean := true
		var hurt := false
		for i in 150:
			sim.tick(dt, {})
			for ev in sim.events:
				shots += 1 if ev.type == "shot" else 0
				if ev.type == "player_hit":
					clean = clean and shots > 1
					hurt = true
		check(clean and hurt, "규칙 3: 못 본 적의 첫 발은 빗나감 (씨앗 %d)" % seed)
		for way in [Vector2.UP, Vector2.DOWN]:  # 옆으로 걷고 있어도 총알 쪽으로 걸어 들어가지 않게
			sim = set_up.call(Vector2(8.5, 12.5), Vector2.LEFT, Vector2(18.5, 12.5), Vector2.LEFT, "scrapper", seed)
			while sim.enemies[0].mag == 12 and sim.time_left > 0.0:
				sim.tick(dt, {"move": way * 0.9})
			sim.enemies[0].fire_cd = 9.0
			check(not "player_hit" in _run(sim, 0.6, {"move": way * 0.9}), "규칙 3: 걷고 있어도 첫 발은 빗나감 (씨앗 %d)" % seed)
	sim = set_up.call(Vector2(8.5, 12.5), Vector2.RIGHT, Vector2(14.5, 12.5), Vector2.LEFT, "scrapper")
	var spreads := []
	for i in 90:
		sim.player.hp = 200.0
		sim.tick(dt, {})
		if sim.events.any(func(ev): return ev.type == "shot"):
			spreads.append(sim.enemies[0].loose)
			check(sim.enemies[0].off == 0.0, "보이는 적은 첫 발부터 나를 겨눔")
	check(spreads[0] > 1.5 and spreads[-1] == 1.0, "처음에는 탄이 넓게 퍼지고 오래 볼수록 정확해짐 (%.1f)" % spreads[0])


## 0.43 엄폐 전투: 달려가 숨고, 숨어서 재장전하고, 한 걸음 나와 쏜다
func _test_ai_cover_043() -> void:
	var dt := 1.0 / 30.0
	# 벽 기둥 하나가 있는 방
	var L := _room_layout(40, 24)
	for y in range(9, 12):
		_set_cell(L, 22, y, Grid.WALL)
	var make := func(kind: String, at: Vector2, layout: Dictionary):
		var sim = RaidSim.new(db, "factory", _raid_loadout(), 3, layout)
		sim.player.pos = Vector2(10.5, 12.5)
		sim.player.facing = Vector2.RIGHT
		sim.rules = sim.rules.duplicate(true)
		sim.enemies = [_idle_enemy(at, Vector2.LEFT)]
		sim.enemies[0].id = kind
		sim.enemies[0].mag = 30
		return sim
	var sim = make.call("rifleman", Vector2(21.5, 14.5), L)
	var e: Dictionary = sim.enemies[0]
	var acts := []
	var fair := true
	var loads := []
	var peeked := 0
	for i in 30 * 14:
		sim.player.hp = 200.0
		var was: float = e.reload_left
		sim.tick(dt, {})
		if acts.is_empty() or acts[-1] != e.act:
			acts.append(e.act)
		if e.act == "hide":
			fair = fair and not Cover.hits(sim, sim.player.pos, e.pos)
		if sim.events.any(func(ev): return ev.type == "shot"):
			fair = fair and Cover.duel(sim, e.pos, sim.player.pos)
			peeked += 1 if e.act in ["peek", "go"] else 0
		if e.reload_left > 0.0 and was <= 0.0:
			loads.append(e.act)
	var order := "/".join(acts)
	check("go/hide/peek/go/hide/peek" in order and peeked > 5, "숨었다가 나와 쏘기를 되풀이 (%s, %d발)" % [order.left(60), peeked])
	check(fair, "규칙 5: 숨은 자리는 안 맞고, 쏘는 자리는 나도 맞힐 수 있음")
	check(not loads.is_empty(), "탄이 떨어지면 재장전 %s" % [loads])

	# 자리 고르기: 나에게 달려들어야 닿는 자리는 빼고, 동료가 맡은 자리는 피한다
	sim = make.call("rifleman", Vector2(26.5, 10.5), L)
	e = sim.enemies[0]
	e.last_known = sim.player.pos
	var gun: Dictionary = db.items.rifle_r5.weapon
	var spot := Cover.find(sim, e, gun)
	check(spot.size() == 2 and not Cover.hits(sim, sim.player.pos, spot[0]) and Cover.duel(sim, spot[1], sim.player.pos) and is_equal_approx(spot[0].distance_to(spot[1]), 1.0), "숨는 자리와 한 걸음 옆의 쏘는 자리 %s" % [spot])
	var mate := _idle_enemy(Vector2(30.5, 20.5), Vector2.LEFT)
	mate.act = "hide"
	mate.spot = spot
	sim.enemies.append(mate)
	var other := Cover.find(sim, e, gun)
	check(other.is_empty() or other[0] != spot[0], "동료가 맡은 자리는 피함")
	# 숨을 데가 나에게 4m 다가간 기둥 뒤뿐인 구석
	var nook := _room_layout(40, 24)
	_set_cell(nook, 33, 16, Grid.WALL)
	for i in 24:
		_set_cell(nook, 36 + i % 3, 15 + i / 3, Grid.WALL)
	sim = make.call("rifleman", Vector2(38.5, 14.5), nook)
	sim.enemies[0].last_known = sim.player.pos
	check(Cover.find(sim, sim.enemies[0], gun).is_empty(), "나에게 달려들어야 닿는 자리는 뺌")
	sim.enemies[0].pos = Vector2(35.5, 14.5)
	check(Cover.find(sim, sim.enemies[0], gun).size() == 2, "같은 자리도 가까이 있으면 씀")

	# 낮은 엄폐물에 붙은 적: 나와 똑같이 총알의 일부만 막히므로 비키지 않고 그 자리에서 쏜다
	var low := _room_layout(40, 24)
	for y in range(8, 17):
		_set_cell(low, 20, y, Grid.COVER)
	sim = make.call("scrapper", Vector2(21.5, 12.5), low)
	var first := INF
	for i in 30 * 8:
		sim.player.hp = 200.0
		sim.tick(dt, {})
		if first == INF and sim.events.any(func(ev): return ev.type == "shot"):
			first = sim.enemies[0].pos.distance_to(Vector2(21.5, 12.5))
	check(first < 2.0, "낮은 엄폐물 너머로 바로 쏨 (첫 발까지 %.1fm 움직임)" % first)

	# 숨을 데가 없는 방: 외치고 트인 곳에서 싸운다. 옆으로 돌아 들어가면 숨은 자리를 버린다
	sim = make.call("rifleman", Vector2(20.5, 12.5), _room_layout(40, 24))
	var said := {}
	for i in 90:
		sim.player.hp = 200.0
		sim.tick(dt, {})
		said[sim.enemies[0].say] = true
	sim.enemies[0].pos = Vector2(38.6, 12.5)  # 등이 벽에 닿아 있다
	sim.player.pos = Vector2(31.5, 12.5)
	var stepping := false
	for i in 40:
		sim.player.hp = 200.0
		sim.tick(dt, {})
		stepping = stepping or (i > 5 and sim.enemies[0].moving)
	check(not stepping and sim.enemies[0].act == "", "벽에 등이 닿으면 제자리걸음을 하지 않음")
	check(said.has("nowhere") and sim.enemies[0].act == "" and sim.enemies[0].mag < 30, "숨을 데가 없으면 외치고 그 자리에서 쏨 %s" % [said.keys()])
	sim = make.call("rifleman", Vector2(21.5, 14.5), L)
	for i in 300:
		sim.player.hp = 200.0
		sim.tick(dt, {})
		if sim.enemies[0].act == "hide":
			break
	sim.player.pos = sim.enemies[0].pos + Vector2(2.5, 0)
	sim.tick(dt, {})
	sim.player.pos = sim.enemies[0].pos + Vector2(1.5, 0)
	_run(sim, 0.4)
	check(sim.enemies[0].act != "hide", "옆으로 돌아 들어가면 숨은 자리를 버림")
	for id in db.enemies:
		check(db.enemies[id].behavior != "ranged" or db.enemies[id].callouts.has_all(["cover", "nowhere"]), "%s: 엄폐 외침" % id)


## 0.44 무리: 외침으로 전달, 정확히 쏘는 순번, 옆으로 돌기, 밀어내기 (docs/ai-plan.md 6장의 규칙 1, 4, 6, 7)
func _test_squad_044() -> void:
	var dt := 1.0 / 30.0
	var make := func(layout: Dictionary, foes: Array, level := "normal"):  # foes: [종류, 자리, 무리]
		var sim = RaidSim.new(db, "factory", _raid_loadout(), 3, layout, db.difficulty[level])
		sim.player.pos = Vector2(10.5, 12.5)
		sim.player.facing = Vector2.RIGHT
		sim.enemies = foes.map(func(f):
			var e := _idle_enemy(f[1], f[1].direction_to(sim.player.pos))
			e.merge({"id": f[0], "squad": f[2], "mag": 30, "hp": 500.0}, true)
			return e)
		return sim
	var go := func(sim, sec: float, each := Callable()):
		for i in roundi(sec / dt):
			sim.player.hp = 200.0
			sim.tick(dt, {})
			if each.is_valid():
				each.call(i * dt)

	# 전달: 벽 너머의 동료는 0.6초 뒤에 내 자리를 듣는다. 다른 무리는 듣지 못한다. 그 전에 쓰러뜨리면 전해지지 않는다
	var wall := _room_layout(40, 24)
	for x in range(1, 30):
		_set_cell(wall, x, 15, Grid.WALL)
	var foes := [["scrapper", Vector2(17.5, 12.5), 1], ["rifleman", Vector2(17.5, 18.5), 1], ["rifleman", Vector2(14.5, 18.5), 2]]
	var real: Dictionary = db
	db = real.duplicate(true)
	db.rules.enemy_reaction_sec = 9.0  # 외침만 본다: 총소리는 다른 무리도 듣는다 (0.46)
	var sim = make.call(wall, foes)
	var saw := [-1.0, -1.0]
	go.call(sim, 3.0, func(t: float):
		if saw[0] < 0.0 and sim.enemies[0].aim_t > 0.0:
			saw[0] = t
		if saw[1] < 0.0 and sim.enemies[1].state != "patrol":
			saw[1] = t
			check(sim.enemies[1].say == "told" and sim.enemies[1].last_known.distance_to(sim.player.pos) < 0.1, "규칙 7: 전해 들으면 대답하고 그 자리로 감"))
	check(saw[0] >= 0.0 and absf(saw[1] - saw[0] - float(db.rules.enemy_ai.relay_sec)) < 0.1, "본 지 0.6초 뒤에 전해짐 %s" % [saw])
	check(sim.enemies[2].state == "patrol", "다른 무리에는 전해지지 않음")
	sim = make.call(wall, foes)
	go.call(sim, 3.0, func(_t: float):
		if sim.enemies[0].aim_t > 0.4:
			sim.enemies[0].hp = 0.0)
	check(sim.enemies[0].hp <= 0.0 and sim.enemies[1].state == "patrol", "전하기 전에 쓰러뜨리면 동료는 모름")
	db = real

	# 규칙 1: 아무도 나를 못 보는 동안 내가 옮겨도 무리의 기억은 그대로다
	sim = make.call(wall, foes)
	go.call(sim, 1.5)
	sim.player.pos = Vector2(5.5, 20.5)  # 벽 너머, 모두의 시야각 밖
	for e in sim.enemies:
		e.facing = Vector2.RIGHT
		e.pos = Vector2(35.5, 3.5 + 1.5 * sim.enemies.find(e))
	sim.tick(dt, {})
	var known: Vector2 = sim.squads[1].known
	var kept := [true]
	go.call(sim, 0.8, func(_t: float):
		sim.player.pos += Vector2(0, 0.02)
		kept[0] = kept[0] and (not sim.squads.has(1) or sim.squads[1].known == known) and sim.enemies.all(func(e): return e.last_known.distance_to(sim.player.pos) > 2.0))
	check(kept[0], "규칙 1: 안 보이는 동안 옮겨도 모름")

	# 규칙 4: 정확히 쏘는 적은 난이도의 인원까지. 나머지의 총알은 가만히 있는 나를 맞히지 않는다
	for level in ["easy", "normal", "hard"]:
		sim = make.call(_room_layout(40, 24), range(5).map(func(i): return ["rifleman", Vector2(21.5, 6.5 + 3 * i), i / 3]), level)
		var most := [0]
		var held := {}
		var wide := [0, 0.0, 99.0]  # 견제한 총알 수, -, 나를 비켜 간 가장 가까운 거리
		var begun := {}
		var swift := [0]
		go.call(sim, 14.0, func(t: float):
			most[0] = maxi(most[0], sim.enemies.filter(func(e): return e.turn).size())
			for i in 5:
				var e: Dictionary = sim.enemies[i]
				if e.turn and not begun.has(i):
					begun[i] = t
					held[i] = true
				elif not e.turn and begun.has(i):
					if e.act in ["", "peek"] and e.reload_left <= 0.0 and e.aim_t > 0.0 and t - begun[i] < 1.0:
						swift[0] += 1
					begun.erase(i)
			for ev in sim.events:
				if ev.type == "shot" and ev.by >= 0 and not sim.enemies[ev.by].turn and sim.enemies[ev.by].reload_left <= 0.0:
					wide[0] += 1
					wide[2] = minf(wide[2], Geometry2D.get_closest_point_to_segment(sim.player.pos, ev.from, ev.from + ev.dir * 40.0).distance_to(sim.player.pos)))
		check(most[0] == int(db.difficulty[level].enemy_shooters), "규칙 4: %s은 %d명까지만 정확히 쏨 (최대 %d명)" % [level, db.difficulty[level].enemy_shooters, most[0]])
		check(held.size() >= 4, "%s: 순번이 돌아감 (%d명)" % [level, held.size()])
		check(swift[0] == 0, "규칙 6: %s에서 순번을 1초 안에 뺏지 않음" % level)
		check(wide[0] > 5 and wide[2] > float(db.rules.player.radius) + 0.3, "%s: 견제 사격 %d발은 %.1fm 비켜 감" % [level, wide[0], wide[2]])

	# 옆으로 돌기: 내가 한곳에 있으면 한 명만, 동료와 나 사이를 가로지르지 않고 옆 60도 이상으로
	var yard := _room_layout(40, 30)
	for x in range(14, 19):
		_set_cell(yard, x, 8, Grid.WALL)
	foes = [["heavy_guard", Vector2(20.5, 12.5), 1], ["rifleman", Vector2(21.5, 10.5), 1], ["rifleman", Vector2(21.5, 14.5), 1]]
	sim = make.call(yard, foes)
	var ring := {"at": -1.0, "who": -1, "near": 99.0, "cross": false, "angle": 0.0, "pair": 0, "say": ""}
	go.call(sim, 14.0, func(t: float):
		var ways: Array = range(3).filter(func(i): return sim.enemies[i].act == "flank")
		ring.pair = maxi(ring.pair, ways.size())
		if ring.at < 0.0 and not ways.is_empty():
			ring.merge({"at": t, "who": ways[0], "say": sim.enemies[ways[0]].say}, true)
		if ring.who >= 0 and ring.angle == 0.0:
			var e: Dictionary = sim.enemies[ring.who]
			var to_pin: Vector2 = sim.enemies[0].pos - sim.player.pos
			var off: Vector2 = e.pos - sim.player.pos
			ring.near = minf(ring.near, off.length())
			ring.cross = ring.cross or (absf(off.angle_to(to_pin)) < 0.05 and off.length() < to_pin.length() - 1.0)
			if e.act != "flank":
				ring.angle = rad_to_deg(absf(off.angle_to(to_pin))))
	check(ring.at >= float(db.rules.enemy_ai.flank_sec) and ring.at < 9.0 and ring.say == "flank" and ring.pair == 1, "한곳에 4초 넘게 있으면 한 명이 외치고 돎 %s" % ring)
	check(ring.angle >= 60.0 and not ring.cross and ring.near >= float(db.rules.enemy_ai.flank_near) - 0.5, "정면을 지나지 않고 옆 60도 이상으로 %s" % ring)
	var moved := [0, 0]
	for step in [0.0, 8.0]:  # 늘 보이는 트인 방에서 가만히 있을 때와 2초마다 8m씩 옮길 때
		sim = make.call(_room_layout(40, 30), foes)
		go.call(sim, 12.0, func(t: float):
			sim.player.pos = Vector2(10.5, 9.5 + step * (int(t / 2.0) % 2))
			moved[int(step > 0.0)] += int(sim.enemies.any(func(e): return e.act == "flank")))
	check(moved[0] > 0 and moved[1] == 0, "계속 자리를 옮기면 돌지 않음 %s" % [moved])
	moved = [0, 0]
	sim = make.call(yard, [foes[1]])
	go.call(sim, 9.0, func(_t: float): moved[1] += sim.enemies.filter(func(e): return e.act == "flank").size())
	check(moved[1] == 0, "혼자서는 돌지 않음")
	# 남쪽이 막힌 마당: 북쪽에 선 적은 북쪽으로 돌지만, 남쪽에 선 적은 나와 동료 사이를 가로질러야 하므로 돌지 않는다
	var half := _room_layout(40, 32)
	for x in range(1, 39):
		_set_cell(half, x, 19, Grid.WALL)
	var pin := Vector2(23.5, 15.5)
	sim = make.call(half, [["rifleman", Vector2(18.5, 13.5), 1], ["rifleman", Vector2(18.5, 17.5), 1]])
	sim.player.pos = Vector2(10.5, 15.5)
	var way := Squad.way_round(sim, sim.enemies[0], sim.player.pos, pin)
	check(not way.is_empty() and way.all(func(p): return p.y < 15.5 and p.distance_to(sim.player.pos) >= float(db.rules.enemy_ai.flank_near)), "나에게 붙지 않고 제 쪽으로 돎 %s" % [way.slice(-2)])
	check(Squad.way_round(sim, sim.enemies[1], sim.player.pos, pin).is_empty(), "나와 동료 사이를 가로질러야 하면 돌지 않음")

	# 놓치면 마지막 자리, 가던 쪽 순서로 찾는다
	sim = make.call(_room_layout(40, 24), [["scrapper", Vector2(20.5, 12.5), -1]])
	sim.enemies[0].merge({"state": "search", "last_known": Vector2(20.5, 12.5), "drift": Vector2(0, 0.1), "wait_t": 0.1, "facing": Vector2.RIGHT}, true)
	sim.player.pos = Vector2(2.5, 2.5)
	go.call(sim, 0.5)
	var next: Vector2 = sim.enemies[0].last_known
	check(sim.enemies[0].state == "search" and next.y > 16.0 and absf(next.x - 20.5) < 2.5, "마지막 자리에 없으면 가던 쪽을 찾음 %s" % next)
	go.call(sim, 9.0)
	check(sim.enemies[0].state == "patrol", "거기에도 없으면 순찰로 돌아감")

	# 겹쳐 서지 않고, 순찰은 함께 다닌다
	var closet := _room_layout(40, 24)  # 나는 막힌 구석에 있다
	for c in [Vector2i(3, 1), Vector2i(3, 2), Vector2i(3, 3), Vector2i(1, 3), Vector2i(2, 3)]:
		_set_cell(closet, c.x, c.y, Grid.WALL)
	sim = make.call(closet, [["scrapper", Vector2(38.5, 12.5), 1], ["scrapper", Vector2(38.5, 12.5), 1], ["rifleman", Vector2(38.5, 12.5), 1]])
	sim.player.pos = Vector2(2.5, 2.5)
	for e in sim.enemies:
		e.facing = Vector2.RIGHT
	go.call(sim, 1.5)
	var gap: float = minf(sim.enemies[0].pos.distance_to(sim.enemies[1].pos), minf(sim.enemies[1].pos.distance_to(sim.enemies[2].pos), sim.enemies[0].pos.distance_to(sim.enemies[2].pos)))
	check(gap > 0.6 and sim.enemies.all(func(e): return e.pos.x < 38.7), "겹치면 벽을 넘지 않고 벌어짐 (%.2fm)" % gap)
	# 폭 1m 통로의 모퉁이에 선 동료가 걷는 적의 길을 막지 않는다
	var bend := closet.duplicate(true)
	for x in range(28, 36):
		_set_cell(bend, x, 2, Grid.WALL)
	for y in range(1, 6):
		_set_cell(bend, 26, y, Grid.WALL)
	var strait = make.call(bend, [["rifleman", Vector2(27.4, 1.5), 1], ["rifleman", Vector2(31.5, 1.5), 1]])
	strait.player.pos = Vector2(2.5, 2.5)
	for e in strait.enemies:
		e.facing = Vector2.RIGHT
	strait.enemies[1].path = [Vector2(29.5, 1.5), Vector2(27.5, 1.5), Vector2(27.5, 3.5), Vector2(27.5, 5.5)]
	go.call(strait, 7.0)
	check(strait.enemies[1].pos.y > 5.0, "서 있는 동료를 지나감 %s" % strait.enemies[1].pos)
	for e in sim.enemies:
		e.wait_t = 0.0
	var far := []
	go.call(sim, 60.0, func(t: float):
		if t > 5.0:
			far.append(maxf(sim.enemies[1].pos.distance_to(sim.enemies[0].pos), sim.enemies[2].pos.distance_to(sim.enemies[0].pos))))
	far.sort()
	check(far[far.size() / 2] < 7.0 and far[-1] < 16.0, "순찰은 함께 다님 (중앙 %.1fm, 최대 %.1fm)" % [far[far.size() / 2], far[-1]])

	for id in db.enemies:
		var d: Dictionary = db.enemies[id]
		check(d.behavior == "dummy" or d.callouts.has("told"), "%s: 전해 들은 외침" % id)
		check(not d.get("flanks", false) or d.callouts.has("flank"), "%s: 옆으로 도는 외침" % id)

	# 배치: 전체 수는 그대로, 절반 이상이 2~3명씩 같은 방이나 마당에 모인다
	var grouped := 0
	var total := 0
	for seed in range(1, 13):
		var rng := RandomNumberGenerator.new()
		rng.seed = seed
		var teams := {}
		for e in MapGen.generate(db.maps.factory, rng).enemies:
			teams.get_or_add(e.squad, []).append(e.cell)
			total += 1
		for id in teams:
			grouped += teams[id].size() if teams[id].size() > 1 else 0
			check(teams[id].size() <= int(db.maps.factory.squad.size[1]) and teams[id].all(func(c): return c.distance_to(teams[id][0]) <= float(db.maps.factory.squad.radius)), "시드 %d: 무리 %d는 3명까지, 4걸음 안" % [seed, id])
	check(grouped >= total / 2, "절반 이상이 무리 (%d/%d)" % [grouped, total])


## 0.46 적의 성격과 수류탄: 혼자 남은 약탈자는 달아나고, 중무장 경비는 밀고 들어오며 견제하고, 경비는 오래 버티는 나에게 미리 알리고 수류탄을 던진다
func _test_traits_046() -> void:
	var dt := 1.0 / 30.0
	var ai: Dictionary = db.rules.enemy_ai
	var make := func(layout: Dictionary, foes: Array, level := "normal"):  # foes: [종류, 자리, 무리]. 나는 (10.5, 12.5)
		var sim = RaidSim.new(db, "factory", _raid_loadout(), 3, layout, db.difficulty[level])
		sim.player.pos = Vector2(10.5, 12.5)
		sim.player.facing = Vector2.RIGHT
		sim.enemies = foes.map(func(f):
			var e := _idle_enemy(f[1], f[1].direction_to(sim.player.pos))
			e.merge({"id": f[0], "squad": f[2], "mag": 30, "hp": 500.0}, true)
			return e)
		return sim
	var go := func(sim, sec: float, each := Callable()):
		for i in roundi(sec / dt):
			sim.player.hp = 200.0
			sim.player.bleeding = false
			sim.tick(dt, {})
			if each.is_valid():
				each.call(i * dt)

	# 달아나기: 동료가 쓰러지면 외치고 내가 못 보는 데로 간다. 달아나는 동안 쏘지 않는다
	var hall := _room_layout(40, 24)
	for y in range(3, 11):
		_set_cell(hall, 24, y, Grid.WALL)
	for y in range(15, 22):
		_set_cell(hall, 24, y, Grid.WALL)
	var sim = make.call(hall, [["scrapper", Vector2(19.5, 12.5), 1], ["scrapper", Vector2(19.5, 14.5), 1], ["scrapper", Vector2(19.5, 10.5), 2]])
	var run: Dictionary = sim.enemies[0]
	go.call(sim, 0.8)
	check(sim.enemies.all(func(e): return e.state == "attack" and e.act == ""), "셋 다 덤빔")
	sim.enemies[1].hp = 0.0
	go.call(sim, 0.1)
	check(run.act == "flee" and run.say == "flee" and sim.enemies[2].act == "", "동료를 잃은 쪽만 외치고 달아남. 처음부터 혼자인 적은 덤빔")
	sim.enemies[2].hp = 0.0
	var fled := [0, 0.0, false]
	go.call(sim, 9.0, func(_t: float):
		if run.act == "flee":
			fled[0] += sim.events.filter(func(ev): return ev.type == "shot").size()
			fled[1] = run.pos.distance_to(sim.player.pos)
			fled[2] = not Cover.hits(sim, sim.player.pos, run.pos))
	check(fled[0] == 0 and fled[1] > 9.0 and fled[2], "쏘지 않고 안 보이는 데까지 감 %.1fm" % fled[1])
	check(run.state == "patrol" and run.fled, "숨을 돌리면 순찰로 돌아감 %s" % run.state)
	run.merge({"pos": Vector2(19.5, 12.5), "facing": Vector2.LEFT, "path": []}, true)
	go.call(sim, 1.5)
	check(run.state == "attack" and run.act == "", "다시 마주치면 덤빔")
	sim = make.call(_room_layout(40, 24), [["scrapper", Vector2(19.5, 12.5), 1], ["scrapper", Vector2(19.5, 14.5), 1]])
	go.call(sim, 0.8)
	sim.enemies[1].hp = 0.0
	go.call(sim, 0.5)
	check(sim.enemies[0].fled and sim.enemies[0].act == "", "숨을 데가 없으면 그대로 싸움")

	# 밀고 들어오기: 숨지 않고 걷는 빠르기로 다가와 push_keep 앞에서 선다. 재장전은 숨어서 하고 다시 나온다
	sim = make.call(hall, [["heavy_guard", Vector2(22.5, 12.5), 1]])
	var tank: Dictionary = sim.enemies[0]
	var top := [0.0, false]
	go.call(sim, 9.0, func(_t: float):
		if tank.reload_left <= 0.0 and tank.act == "":
			top[0] = maxf(top[0], tank.vel.length())
		top[1] = top[1] or tank.act == "peek")
	check(top[0] < float(db.enemies.heavy_guard.move_speed) * float(ai.push_mult) + 0.05 and not top[1], "천천히 걸어옴 %.2f m/s" % top[0])
	sim = make.call(hall, [["heavy_guard", Vector2(17.5, 12.5), 1]])
	tank = sim.enemies[0]
	go.call(sim, 3.0)
	check(absf(tank.pos.distance_to(sim.player.pos) - float(ai.push_keep)) < 0.4, "%.1fm 앞에서 섬" % tank.pos.distance_to(sim.player.pos))
	sim = make.call(hall, [["heavy_guard", Vector2(21.5, 12.5), 1]])
	tank = sim.enemies[0]
	tank.mag = 1
	var acts := []
	go.call(sim, 9.0, func(_t: float):
		if acts.is_empty() or acts[-1] != tank.act:
			acts.append(tank.act))
	check(acts.slice(0, 4) == ["", "go", "hide", ""] and not "peek" in acts, "재장전할 때만 숨음 %s" % [acts])

	# 견제: 내가 숨으면 마지막으로 본 자리에 pin_sec 동안 계속 쏜다. 숨은 뒤 옮긴 자리는 모른다. 무장 경비는 하지 않는다
	var nook := _room_layout(40, 24)
	for x in range(6, 11):
		_set_cell(nook, x, 11, Grid.WALL)
		_set_cell(nook, x, 14, Grid.WALL)
	_set_cell(nook, 10, 13, Grid.WALL)
	for who in ["heavy_guard", "rifleman"]:
		sim = make.call(nook, [[who, Vector2(20.5, 12.5), 1]])
		var foe: Dictionary = sim.enemies[0]
		go.call(sim, 1.2)
		sim.player.pos = Vector2(8.5, 13.5)
		sim.tick(dt, {})
		var known: Vector2 = foe.last_known
		var shots := []
		var say := [foe.say]
		go.call(sim, 5.0, func(t: float):
			sim.player.pos = Vector2(7.5, 13.5)
			say.append(foe.say)
			for ev in sim.events:
				if ev.type == "shot" and foe.aim_t <= 0.0:
					shots.append([t, absf(foe.facing.angle_to(known - foe.pos))]))
		if who == "rifleman":
			check(shots.is_empty() and not "pin" in say, "무장 경비는 안 보이면 쏘지 않음 (%d발)" % shots.size())
		else:
			check(shots.size() >= 6 and shots.all(func(s): return s[1] < 0.13 and s[0] < float(ai.pin_sec) + 0.1) and "pin" in say, "마지막으로 본 자리에만 견제 사격 %s" % [shots])
			check(foe.act != "pin" and foe.state != "patrol", "견제를 마치면 찾으러 옴 %s" % foe.state)

	var yard := _room_layout(40, 24)
	for y in range(3, 11):
		_set_cell(yard, 19, y, Grid.WALL)
	for y in range(15, 22):
		_set_cell(yard, 19, y, Grid.WALL)
	# 수류탄: 우회할 동료가 없고 내가 한곳에 있으면 외치고, 자리를 먼저 보여 주고, 그 자리에서 터진다
	for level in ["easy", "normal", "hard"]:
		for stay in [true, false]:
			sim = make.call(yard, [["rifleman", Vector2(21.5, 12.5), 1]], level)
			sim.enemies[0].frags = 1
			var log_ := {"warn": -1.0, "bang": -1.0, "k": [], "hurt": 0.0, "say": "", "at": Vector2.ZERO, "spot": Vector2.ZERO}
			for i in 30 * 16:
				var t := i * dt
				sim.player.hp = 200.0
				sim.player.bleeding = false
				var out: bool = not stay and log_.warn >= 0.0 and t - log_.warn > 0.5
				sim.tick(dt, {"move": Vector2(-0.5, -0.75) if out else Vector2.ZERO})
				var foe: Array = sim.blasts.filter(func(b): return b.foe)
				if not foe.is_empty():
					if log_.warn < 0.0:
						log_.merge({"warn": t, "say": sim.enemies[0].say, "spot": foe[0].pos}, true)
					log_.k.append(foe[0].k)
				for ev in sim.events:
					if ev.type == "explosion":
						log_.merge({"bang": t, "at": ev.at}, true)
				if log_.bang == t:
					log_.hurt = sim.events.filter(func(ev): return ev.type == "player_hit" and ev.damage > 20.0).size()
					break
			var lead := float(ai.frag_warn_sec) * float(db.difficulty[level].enemy_reaction) + float(db.items.throw_frag["throw"].fuse_sec)
			check(log_.say == "frag" and log_.spot.distance_to(Vector2(10.5, 12.5)) < 0.01 and log_.at.distance_to(log_.spot) < 0.01 and absf(log_.bang - log_.warn - lead) < 0.1, "%s: 외치고 보여 준 자리에서 %.1f초 뒤에 터짐 (%.2f)" % [level, lead, log_.bang - log_.warn])
			check(log_.k[0] < 0.05 and log_.k[-1] > 0.95 and range(1, log_.k.size()).all(func(i): return log_.k[i] > log_.k[i - 1]), "%s: 표시가 고르게 차오름" % level)
			check((log_.hurt > 0) == stay, "%s: 가만히 있으면 맞고 0.5초 뒤에 걸어 나가면 안 맞음 %s" % [level, stay])
			check(sim.enemies[0].frags == 0, "한 개를 다 씀")
	# 던지기 전에 쓰러뜨리면 던지지 못한다
	sim = make.call(yard, [["rifleman", Vector2(21.5, 12.5), 1]])
	sim.enemies[0].frags = 1
	var bangs := [0, 0]
	go.call(sim, 14.0, func(_t: float):
		if sim.enemies[0].act == "lob" and sim.enemies[0].act_t < 0.3 and sim.enemies[0].hp > 0.0:
			sim.enemies[0].hp = 0.0
			bangs[1] += 1
		bangs[0] += sim.events.filter(func(ev): return ev.type == "explosion").size())
	check(bangs == [0, 1] and sim.blasts.is_empty(), "외치는 동안 쓰러뜨리면 던지지 못하고 표시도 사라짐 %s" % [bangs])
	# 동료가 가까이 있거나 내가 걸어서 피할 수 없는 막다른 곳이면 던지지 않는다
	var lobbed := func(layout: Dictionary, foes: Array) -> bool:
		var s = make.call(layout, foes)
		s.enemies[0].frags = 1
		var hit := [false]
		go.call(s, 9.0, func(_t: float):
			if foes.size() > 1:
				s.enemies[1].pos = foes[1][1]
			hit[0] = hit[0] or s.enemies[0].act == "lob")
		return hit[0]
	check(not lobbed.call(yard, [["rifleman", Vector2(21.5, 12.5), 1], ["scrapper", Vector2(10.5, 17.5), 2]]) and lobbed.call(yard, [["rifleman", Vector2(21.5, 12.5), 1], ["scrapper", Vector2(10.5, 19.5), 2]]), "범위 가까이에 적이 있으면 던지지 않음")
	for shut in [true, false]:  # 창 하나뿐인 방과, 그 창이 문간인 방
		var cell := yard.duplicate(true)
		for x in range(8, 13):
			_set_cell(cell, x, 10, Grid.WALL)
			_set_cell(cell, x, 14, Grid.WALL)
		for y in range(10, 15):
			_set_cell(cell, 8, y, Grid.WALL)
			if y != 12:
				_set_cell(cell, 12, y, Grid.WALL)
		if shut:
			Grid.put_side(cell.walls, cell.size, Vector2i(12, 12), Vector2i.LEFT, Grid.WINDOW)
		check(lobbed.call(cell, [["rifleman", Vector2(21.5, 12.5), 1]]) != shut, "걸어 나갈 길이 없으면 던지지 않음 %s" % shut)
	# 던진 뒤에는 동료가 범위로 걸어 들어오지 않는다
	sim = make.call(yard, [["rifleman", Vector2(21.5, 12.5), 1], ["scrapper", Vector2(20.5, 14.5), 1]])
	sim.enemies[0].frags = 1
	sim.enemies[1].state = "search"
	var close := [99.0]
	EnemyAI.lob(sim, sim.enemies[0], Vector2(10.5, 12.5))
	go.call(sim, 2.3, func(_t: float):
		close[0] = minf(close[0], sim.enemies[1].pos.distance_to(Vector2(10.5, 12.5))))
	check(close[0] > 4.3 and close[0] < 6.0, "돌격하던 약탈자가 범위 앞에서 멈춤 %.1fm" % close[0])

	# 쓰지 않은 수류탄은 소지품으로 남는다. 데이터 검사
	for n in [0, 1]:
		var e := _idle_enemy(Vector2.ZERO, Vector2.RIGHT)
		e.merge({"id": "rifleman", "frags": n}, true)
		var rng := RandomNumberGenerator.new()
		rng.seed = 7
		var kept := range(1000).filter(func(_i): return Loot.carried(db, e, rng).any(func(s): return s.id == "throw_frag")).size()
		check(absf(kept / 1000.0 - n * float(db.enemies.rifleman.drops.grenade)) < 0.05, "쓰지 않은 수류탄 %d개는 가끔 남음 (%d/1000)" % [n, kept])
	for id in db.enemies:
		var d: Dictionary = db.enemies[id]
		check((not d.has("grenade") or d.callouts.has("frag")) and (not d.has("flees") or d.callouts.has("flee")) and (d.behavior != "push" or d.callouts.has_all(["pin", "nowhere"])), "%s: 규칙 7의 외침" % id)
	var bad: Dictionary = db.duplicate(true)
	bad.enemies.rifleman.grenade = "throw_smoke"
	bad.enemies.scrapper.grenade = "throw_none"
	var errs := "\n".join(DataValidator.validate(bad, func(_p): return true))
	check("rifleman: grenade는 파편" in errs and "scrapper: grenade: 아이템 'throw_none' 없음" in errs, "수류탄이 아닌 것은 데이터 검사에 걸림")
	bad = db.duplicate(true)
	bad.rules.enemy_ai.frag_range = [3.0, 30.0]
	check("frag_range는" in "\n".join(DataValidator.validate(bad, func(_p): return true)), "던지는 거리가 범위보다 가까우면 걸림")


## 0.46 즉시 교전: 맞거나, 총소리를 듣거나, 눈앞에서 동료가 당하거나, 총알이 곁에 박힌 적은 의심 없이 바로 덤빈다. 아는 것은 쏜 자리뿐이다
func _test_alarm_046() -> void:
	var dt := 1.0 / 30.0
	var ai: Dictionary = db.rules.enemy_ai
	var gun: Dictionary = db.items.pistol_p12.weapon
	var make := func(layout: Dictionary, me: Vector2, foes: Array):  # foes: [종류, 자리, 보는 쪽]
		var sim = RaidSim.new(db, "factory", _raid_loadout(), 3, layout)
		sim.player.pos = me
		sim.player.facing = Vector2.RIGHT
		sim.enemies = foes.map(func(f):
			var e := _idle_enemy(f[1], f[2])
			e.merge({"id": f[0], "mag": 30, "hp": 500.0, "wait_t": 99.0}, true)
			return e)
		return sim
	var go := func(sim, sec: float, each := Callable()):
		for i in roundi(sec / dt):
			sim.player.hp = 200.0
			sim.player.bleeding = false
			sim.tick(dt, {})
			if each.is_valid():
				each.call(i * dt)
	var room := _room_layout(40, 24)
	var me := Vector2(8.5, 12.5)

	# 등 뒤에서 맞으면: 그 자리에서 교전 상태가 되어 외치고, 돌아서서 겨누고 쏜다. 느리게 도는 중무장 경비는 늦다
	var first := {}
	for kind in ["scrapper", "rifleman", "heavy_guard"]:
		var sim = make.call(room, me, [[kind, Vector2(18.5, 12.5), Vector2.RIGHT]])
		Gunplay.hit_enemy(sim, 0, gun, me)
		var e: Dictionary = sim.enemies[0]
		check(e.state == "attack" and e.say == "hit" and e.say_t > 0.0, "%s: 맞자마자 교전, 외침" % kind)
		first[kind] = -1.0
		go.call(sim, 4.0, func(t: float):
			if first[kind] < 0.0 and sim.events.any(func(ev): return ev.type == "shot"):
				first[kind] = t)
	check(first.scrapper > float(db.rules.enemy_reaction_sec) and first.scrapper < 1.3 and first.rifleman > 0.5 and first.heavy_guard > first.scrapper + 0.3, "의심은 없어도 돌아서고 겨누는 시간은 남음 %s" % first)

	# 총소리: 듣는 거리 안이면 벽 너머에서도 바로 달려온다. 아는 것은 쏜 자리뿐이고, 가 보고 없으면 찾다가 순찰로 돌아간다
	var wall := _room_layout(40, 24)
	for y in range(1, 18):
		_set_cell(wall, 14, y, Grid.WALL)
	for k in 5:
		_set_cell(wall, 35, k, Grid.WALL)
		_set_cell(wall, 35 + k, 4, Grid.WALL)
	var sim = make.call(wall, me, [["scrapper", Vector2(18.5, 12.5), Vector2.RIGHT], ["scrapper", Vector2(24.5, 12.5), Vector2.RIGHT]])
	sim.tick(dt, {"fire": true})
	var e: Dictionary = sim.enemies[0]
	check(e.state == "attack" and e.say == "shot" and e.last_known == me and sim.enemies[1].state == "patrol", "12m 안에서 들은 적만 바로 교전")
	sim.player.pos = Vector2(38.5, 2.5)  # 벽으로 막힌 구석으로 비켜난다
	var gap := [99.0]
	var states := []
	go.call(sim, 14.0, func(_t: float):
		gap[0] = minf(gap[0], e.pos.distance_to(me))
		if states.is_empty() or states[-1] != e.state:
			states.append(e.state))
	check(gap[0] < 1.0 and states == ["attack", "search", "patrol"], "쏜 자리로 달려왔다가 없으면 찾다가 돌아감 %.1fm %s" % [gap[0], states])

	# 달려오던 적은 유인기 소리에 속지만, 다른 적이 쏘는 소리에는 방향을 틀지 않는다
	sim = make.call(wall, me, [["scrapper", Vector2(18.5, 12.5), Vector2.RIGHT]])
	EnemyAI.hear_shot(sim, me, INF, me)
	EnemyAI.hear_shot(sim, Vector2(20.5, 20.5), INF, Vector2(20.5, 20.5), false)
	check(sim.enemies[0].last_known == me, "동료의 총소리에는 그대로 달려옴")
	EnemyAI.hear(sim, Vector2(20.5, 20.5))
	check(sim.enemies[0].state == "attack" and sim.enemies[0].last_known == Vector2(20.5, 20.5), "유인기 소리에는 그쪽으로 틈")

	# 다른 적의 총소리: 쏜 적이 있는 곳으로 온다. 내 자리는 모른다
	sim = make.call(wall, me, [["scrapper", Vector2(12.5, 12.5), Vector2.LEFT], ["scrapper", Vector2(18.5, 12.5), Vector2.RIGHT]])
	var heard := [Vector2.ZERO]
	go.call(sim, 1.5, func(_t: float):
		if heard[0] == Vector2.ZERO and sim.enemies[1].state != "patrol":
			heard[0] = sim.enemies[1].last_known)
	check(heard[0].distance_to(Vector2(12.5, 12.5)) < 2.0 and sim.enemies[1].state == "attack", "동료의 총소리를 들으면 동료에게 달려감 %s" % heard[0])

	# 눈앞에서 동료가 당하면: 소음기를 달았어도 본 적은 알아챈다. 등지고 있거나 벽에 가린 적은 모른다
	for case in [["보고 있음", Vector2(24.5, 12.5), Vector2.LEFT, true], ["등지고 있음", Vector2(24.5, 12.5), Vector2.RIGHT, false], ["벽 뒤", Vector2(12.5, 5.5), Vector2.DOWN, false]]:
		for dies in [false, true]:
			var L: Dictionary = room.duplicate(true)
			for x in range(10, 16):
				_set_cell(L, x, 8, Grid.WALL)
			sim = make.call(L, me, [["rifleman", Vector2(18.5, 12.5), Vector2.RIGHT], ["rifleman", case[1], case[2]]])
			sim.enemies[0].hp = 1.0 if dies else 500.0
			Gunplay.hit_enemy(sim, 0, gun, me)
			var o: Dictionary = sim.enemies[1]
			check((sim.enemies[0].hp <= 0.0) == dies and (o.state == "attack" and o.say == "down" and o.last_known == me if case[3] else o.state == "patrol"), "동료가 %s: %s" % ["쓰러짐" if dies else "맞음", case[0]])
	sim = make.call(wall, Vector2(4.5, 3.5), [["rifleman", Vector2(18.5, 12.5), Vector2.RIGHT], ["rifleman", Vector2(24.5, 12.5), Vector2.LEFT]])
	sim.enemies[0].merge({"hp": 0.01, "bleeding": true}, true)
	sim.tick(dt, {})
	check(sim.enemies[1].state == "attack" and sim.enemies[1].last_known == Vector2(18.5, 12.5), "피 흘려 쓰러지는 것을 보면 그 자리로 감")

	# 곁에 박힌 총알: near_miss 안이면 소음기를 달아도 알아챈다
	for side in [1.0, 3.5]:
		sim = make.call(wall, Vector2(2.5, 12.5), [["rifleman", Vector2(12.5, 12.5 + side), Vector2.RIGHT]])
		var quiet: Dictionary = gun.duplicate(true)
		quiet.spread_deg = 0.0
		Gunplay.shoot(sim, sim.player.pos, Vector2.RIGHT, quiet, 1.0, -1)
		go.call(sim, 0.8)
		check((sim.enemies[0].state == "attack" and sim.enemies[0].last_known.distance_to(Vector2(2.5, 12.5)) < 0.1) == (side < float(ai.near_miss)) and (side < 2.0 or sim.enemies[0].state == "patrol"), "%.1fm 옆에 박힌 총알" % side)

	# 규칙 3: 내가 못 본 적(등 뒤나 화면 밖)은 총소리를 듣고 와도 첫 발은 빗나간다. 사격장 표적은 놀라지 않는다
	for seed in 6:
		sim = make.call(room, me, [["rifleman", Vector2(18.5, 9.5 + seed), Vector2.RIGHT]])
		sim.player.facing = Vector2.LEFT if seed % 2 else Vector2.RIGHT
		sim.enemies[0].shown = seed % 2 == 1
		sim.enemies[0].warned = true  # 지난번 교전에서 이미 쏴 본 적도 다시 경고부터
		EnemyAI.hear_shot(sim, me, INF, me)
		var shots := [0, false]
		for i in 90:
			sim.tick(dt, {})
			if shots[0] == 0 and sim.events.any(func(ev): return ev.type == "shot"):
				check(absf(sim.enemies[0].off) > 0.05, "겨눈 선이 비켜남 %.2f" % sim.enemies[0].off)
			shots[0] += sim.events.filter(func(ev): return ev.type == "shot").size()
			shots[1] = shots[1] or (shots[0] == 1 and sim.events.any(func(ev): return ev.type == "player_hit"))
			if shots[0] > 1:
				break
		check(shots[0] > 0 and not shots[1], "못 본 적의 첫 발은 빗나감")
	sim = make.call(room, me, [["target_dummy", Vector2(18.5, 12.5), Vector2.RIGHT]])
	Gunplay.hit_enemy(sim, 0, gun, me)
	EnemyAI.hear_shot(sim, me, INF, me)
	check(sim.enemies[0].state == "patrol" and sim.enemies[0].act == "", "표적은 그대로")
	for id in db.enemies:
		check(db.enemies[id].behavior == "dummy" or db.enemies[id].callouts.has_all(["hit", "shot", "down"]), "%s: 규칙 7의 외침" % id)


## 0.47 교전 거리: 교전 중인 적은 멀리 보고 반격한다. 모르는 적은 예전 시야 그대로이고, 내 시야보다 멀리 보지는 못한다
func _test_reach_047() -> void:
	var dt := 1.0 / 30.0
	var ai: Dictionary = db.rules.enemy_ai
	var gun: Dictionary = db.items.pistol_p12.weapon
	var room := _room_layout(60, 24)
	var me := Vector2(8.5, 12.5)
	var make := func(kind: String, far: float, change := {}, cond := "day", level := "normal", layout := room):
		var sim = RaidSim.new(db, "factory", _raid_loadout(), 3, layout, db.difficulty[level], db.conditions[cond])
		sim.player.pos = me
		sim.player.facing = Vector2.RIGHT
		var e := _idle_enemy(me + Vector2(far, 0), Vector2.LEFT)
		e.merge({"id": kind, "mag": 30, "hp": 5000.0, "wait_t": 99.0, "gaze": Vector2.LEFT, "gaze_t": 99.0}, true)
		e.merge(change, true)
		sim.enemies = [e]
		return sim
	var first_shot := func(sim, sec: float) -> Array:  # [시각, 거리] 또는 []
		for i in roundi(sec / dt):
			sim.player.hp = 200.0
			sim.player.bleeding = false
			sim.tick(dt, {})
			if sim.events.any(func(ev): return ev.type == "shot"):
				return [i * dt, sim.enemies[0].pos.distance_to(me)]
		return []
	for kind in ["scrapper", "rifleman", "heavy_guard"]:
		for far in [20.0, 25.0]:
			var sim = make.call(kind, far)
			check(first_shot.call(sim, 3.0).is_empty() and sim.enemies[0].state == "patrol", "%s: 모르는 채로는 %dm 밖의 나를 못 봄" % [kind, far])
			Gunplay.hit_enemy(sim, 0, gun, me)
			var got: Array = first_shot.call(sim, 4.0)
			check(not got.is_empty() and got[0] < (3.5 if kind == "scrapper" else 1.0) and got[1] > minf(far, float(db.items[db.enemies[kind].weapon].weapon.range)) - 2.0, "%s: %dm에서 맞으면 그 거리에서 반격 %s" % [kind, far, got])
	# 찾는 중에는 멀리 보지 않는다. 내 시야보다 멀리 보지도, 풀숲에 숨은 나를 더 잘 보지도 않는다
	var sim = make.call("rifleman", 22.0, {"state": "search", "wait_t": 99.0})
	check(first_shot.call(sim, 3.0).is_empty() and sim.enemies[0].state == "search", "찾는 적은 22m 밖의 나를 못 봄")
	for case in [["normal", "day", 27.0, true], ["hard", "day", 29.0, false], ["normal", "fog", 14.5, true], ["normal", "fog", 16.0, false]]:
		sim = make.call("rifleman", case[2], {"state": "attack", "last_known": me}, case[1], case[0])
		sim.tick(dt, {})
		check((sim.enemies[0].aim_t > 0.0) == case[3] and (not case[3] or Senses.vision_range(sim) >= case[2]), "%s %s: 교전 중 %.1fm (내 시야 %.1fm)" % [case[0], case[1], case[2], Senses.vision_range(sim)])
	sim = make.call("rifleman", 22.0, {"state": "attack", "last_known": me, "shown": false})
	sim.tick(dt, {})
	check(sim.enemies[0].aim_t == 0.0, "내 화면 밖의 적은 멀리 보지 못함")
	var bush := room.duplicate(true)
	_set_cell(bush, 8, 12, Grid.GRASS)
	sim = make.call("rifleman", 11.0, {"state": "attack", "last_known": me}, "day", "normal", bush)
	sim.tick(dt, {})
	check(sim.enemies[0].aim_t == 0.0, "풀숲에 가만히 있으면 교전 중에도 11m에서 못 봄")
	# 돌아가는 길이라도 쏜 쪽이 보이면 그쪽을 보며 달린다
	var fence := room.duplicate(true)
	for y in range(1, 20):
		_set_cell(fence, 20, y, Grid.COVER)
	sim = make.call("scrapper", 20.0, {}, "day", "normal", fence)
	EnemyAI.hear_shot(sim, sim.enemies[0].pos, INF, me)
	sim.player.pos = Vector2(58.5, 22.5)
	var watch := [0, 0]
	for i in 60:
		sim.tick(dt, {})
		var e: Dictionary = sim.enemies[0]
		if e.act == "charge" and e.moving and e.pos.y > 13.0:
			watch[0] += 1
			watch[1] += int(absf(e.facing.angle_to(me - e.pos)) < 0.15)
	check(watch[0] > 20 and watch[1] == watch[0], "쏜 쪽을 보며 달림 %s" % [watch])


## 0.47 적이 내 수류탄을 피한다: 눈에 보일 때만. 등 뒤에 떨어지거나 피할 데가 없으면 그대로 맞는다
func _test_dodge_047() -> void:
	var dt := 1.0 / 30.0
	var room := _room_layout(40, 24)
	var me := Vector2(8.5, 12.5)
	var run := func(kind: String, facing: Vector2, layout := room, level := "normal", item := "throw_frag", foe := -1.0, state := "patrol", drop := Vector2(17.5, 12.5)) -> Dictionary:
		var sim = RaidSim.new(db, "factory", _raid_loadout(), 3, layout, db.difficulty[level])
		sim.player.pos = Vector2(8.5, 2.5) if state == "patrol" else me
		var e := _idle_enemy(Vector2(17.8, 12.5), facing)
		e.merge({"id": kind, "mag": 0, "reload_left": 9.0, "hp": 500.0, "wait_t": 99.0, "gaze": facing, "gaze_t": 99.0, "state": state, "last_known": me}, true)
		sim.enemies = [e]
		Throwables.toss(sim, item, me, drop, foe)
		var out := {"at": -1.0, "say": "", "hurt": 0.0, "after": "", "gap": 0.0}
		for i in 66:
			sim.player.hp = 200.0
			sim.tick(dt, {})
			if (e.act == "dodge" or e.say == "dodge") and out.at < 0.0:
				out.at = i * dt
				out.say = e.say
			if sim.events.any(func(ev): return ev.type == "explosion"):
				out.hurt = 500.0 - e.hp
				out.gap = e.pos.distance_to(drop)
		out.after = e.act
		out.state = e.state
		return out
	var worst: float = run.call("scrapper", Vector2.RIGHT).hurt
	check(worst > 90.0, "등 뒤에 떨어지면 못 보고 맞음 %.0f" % worst)
	for kind in ["scrapper", "rifleman", "heavy_guard"]:
		for state in ["patrol", "attack"]:
			var got: Dictionary = run.call(kind, Vector2.LEFT, room, "normal", "throw_frag", -1.0, state)
			if kind == "scrapper" and state == "attack":  # 나에게 달려드느라 터지기 전에 이미 벗어난다
				check(got.hurt == 0.0 and got.gap > 4.0, "달려들던 약탈자는 벗어남 %s" % [got])
				continue
			check(got.at >= float(db.rules.enemy_ai.frag_react_sec) - dt and got.at < 0.6 and got.say == "dodge" and got.hurt < worst * 0.65 and got.gap > 2.0, "%s(%s): 보면 외치고 뛰어 덜 맞음 %s" % [kind, state, got])
			check(got.after != "dodge" and got.state != "patrol", "%s(%s): 터진 뒤에는 다시 싸우거나 찾음 %s" % [kind, state, got])
			var blind: Dictionary = run.call(kind, Vector2.RIGHT, room, "normal", "throw_frag", -1.0)
			check(blind.at < 0.0, "%s: 못 보면 그대로" % kind)
	var shot = RaidSim.new(db, "factory", _raid_loadout(), 3, room)
	shot.player.pos = Vector2(8.5, 2.5)
	shot.enemies = [_idle_enemy(Vector2(17.8, 12.5), Vector2.LEFT)]
	shot.enemies[0].merge({"id": "scrapper", "hp": 500.0, "act": "dodge", "state": "attack"}, true)
	Gunplay.hit_enemy(shot, 0, db.items.pistol_p12.weapon, shot.player.pos)
	check(shot.enemies[0].act == "dodge", "뛰는 중에 맞아도 마저 뜀")
	check(run.call("scrapper", Vector2.LEFT, room, "hard").at < run.call("scrapper", Vector2.LEFT, room, "easy").at - 0.2, "어려움일수록 빨리 알아챔")
	check(run.call("scrapper", Vector2.LEFT, room, "normal", "throw_smoke").at < 0.0 and run.call("scrapper", Vector2.LEFT, room, "normal", "throw_frag", 0.0).at < 0.0, "연막탄과 동료의 수류탄에는 뛰지 않음")
	# 폭발이 닿지 않는 벽 뒤에서는 뛰지 않고, 막다른 방에서는 뛸 데가 없다
	for case in ["벽 뒤", "막다른 방"]:
		var L := room.duplicate(true)
		if case == "벽 뒤":
			for y in range(8, 17):
				_set_cell(L, 16, y, Grid.COVER)
		else:
			for k in range(-2, 3):
				for c in [[15, 12 + k], [20, 12 + k], [16 + k, 10], [18 + k, 10], [16 + k, 14], [18 + k, 14]]:
					_set_cell(L, c[0], c[1], Grid.COVER)
		var got: Dictionary = run.call("scrapper", Vector2.LEFT, L, "normal", "throw_frag", -1.0, "patrol", Vector2(15.5 if case == "벽 뒤" else 17.5, 12.5))
		check(got.at < 0.0 and (got.hurt == 0.0) == (case == "벽 뒤"), "%s: 뛰지 않음 %s" % [case, got])


## 0.45 자연스러운 움직임: 속도를 서서히 바꾸고, 모서리를 질러가고, 문 앞에서 양보하고, 걸리면 길을 다시 찾고, 서서 두리번거린다
func _test_walk_045() -> void:
	var dt := 1.0 / 30.0
	var L := _room_layout(40, 24)
	for c in [Vector2i(3, 1), Vector2i(3, 2), Vector2i(3, 3), Vector2i(1, 3), Vector2i(2, 3)]:  # 나는 막힌 구석에 있다
		_set_cell(L, c.x, c.y, Grid.WALL)
	var make := func(layout: Dictionary, at: Array):
		var sim = RaidSim.new(db, "factory", _raid_loadout(), 3, layout)
		sim.player.pos = Vector2(1.5, 1.5)
		sim.enemies = at.map(func(p): return _idle_enemy(p, Vector2.RIGHT))
		return sim

	# 곧게 갈 수 있는지: 벽 끝에서 몸 반폭만큼 떨어져야 하고, 문·창·계단·낮은 엄폐물은 지나지 않는다
	var g := _room_layout(12, 12)
	var fits := func(a: Vector2, b: Vector2) -> bool: return Grid.fits(g.walls, g.size, a, b, 0.4) and Grid.fits(g.walls, g.size, b, a, 0.4)
	check(fits.call(Vector2(2.5, 2.5), Vector2(9.5, 7.5)), "빈 방은 비스듬히 질러감")
	Grid.put_side(g.walls, g.size, Vector2i(6, 5), Vector2i.LEFT, Grid.WALL)
	check(not fits.call(Vector2(2.5, 5.5), Vector2(9.5, 5.5)) and not fits.call(Vector2(2.5, 6.3), Vector2(9.5, 6.3)) and fits.call(Vector2(2.5, 6.5), Vector2(9.5, 6.5)), "얇은 벽과 그 끝에 몸이 걸리면 안 됨")
	for kind in [Grid.DOOR, Grid.STEP, Grid.WINDOW, Grid.SILL]:
		Grid.put_side(g.walls, g.size, Vector2i(6, 5), Vector2i.LEFT, kind)
		check(not fits.call(Vector2(2.5, 5.5), Vector2(9.5, 5.5)), "경계 %d는 질러가지 않음" % kind)
	Grid.put_side(g.walls, g.size, Vector2i(6, 5), Vector2i.LEFT, Grid.OPEN)
	Grid.put_side(g.walls, g.size, Vector2i(6, 6), Vector2i.UP, Grid.WALL)  # 가는 쪽과 나란한 벽이 몸 한가운데로
	check(not fits.call(Vector2(2.5, 6.0), Vector2(9.5, 6.0)) and fits.call(Vector2(2.5, 6.0), Vector2(5.4, 6.0)), "나란한 벽의 끝도 막음")
	Grid.put(g.walls, g.size, Vector2i(4, 8), Grid.COVER)
	check(not fits.call(Vector2(2.5, 8.5), Vector2(9.5, 8.5)) and not Grid.fits(g.walls, g.size, Vector2(0.2, 5.5), Vector2(5.5, 5.5), 0.4), "낮은 엄폐물과 지도 끝도 막음")

	# 멈칫거리지 않고 곧게 간다: 한 tick에 바뀌는 속도에 한계가 있고, 칸마다 꺾지 않는다
	var sim = make.call(L, [Vector2(6.5, 6.5)])
	var e: Dictionary = sim.enemies[0]
	EnemyAI.path_to(sim, e, Vector2(33.5, 17.5))
	var top := float(db.enemies.scrapper.move_speed)
	var was: Vector2 = e.pos
	var last := Vector2.ZERO
	var most := 0.0
	var way := 0.0
	var peak := 0.0
	for i in 30 * 30:
		sim.tick(dt, {})
		var v: Vector2 = (e.pos - was) / dt
		way += was.distance_to(e.pos)
		most = maxf(most, v.distance_to(last))
		peak = maxf(peak, v.length())
		was = e.pos
		last = v
	check(e.pos.distance_to(Vector2(33.5, 17.5)) < 0.3 and e.vel == Vector2.ZERO and not e.moving, "도착해 멈춤 %s" % e.pos)
	check(most <= top / float(db.rules.enemy_ai.accel_sec) * dt + 0.01 and absf(peak - top * 0.5) < 0.05, "속도는 서서히 바뀜 (한 tick에 %.2f, 최고 %.2f m/s)" % [most, peak])
	check(way < Vector2(6.5, 6.5).distance_to(Vector2(33.5, 17.5)) + 0.5, "곧게 질러감 (%.1fm)" % way)

	# 문 앞 양보: 마주 오면 문에 가까운 쪽이 먼저 지나가고, 둘 다 건너간다
	var hall := L.duplicate(true)
	for y in range(1, 23):
		if y != 12:
			_set_cell(hall, 20, y, Grid.WALL)
	hall.doors = [{"cell": Vector2i(20, 12), "dir": Vector2i.RIGHT, "key": "", "open": true}]
	sim = make.call(hall, [Vector2(17.5, 12.5), Vector2(24.5, 12.5)])
	EnemyAI.path_to(sim, sim.enemies[0], Vector2(27.5, 12.5))
	EnemyAI.path_to(sim, sim.enemies[1], Vector2(13.5, 12.5))
	var held := [0, 0]
	var crossed := []
	for i in 30 * 14:
		sim.tick(dt, {})
		for k in 2:
			held[k] += int(sim.enemies[k].hold_t > 0.0)
			if not k in crossed and (sim.enemies[k].pos.x > 21.5 if k == 0 else sim.enemies[k].pos.x < 19.5):
				crossed.append(k)
	check(crossed == [0, 1] and held[1] > 3 and held[0] == 0, "문 앞에서 먼 쪽이 기다렸다가 건넘 %s, 기다린 tick %s" % [crossed, held])

	# 빠른 쪽이 느린 동료를 따라잡으면 바싹 붙기 전에 늦춘다
	sim = make.call(L, [Vector2(8.5, 12.5), Vector2(6.5, 12.5)])
	sim.enemies[0].id = "heavy_guard"
	for o in sim.enemies:
		o.path = [Vector2(30.5, 12.5)]
	var near := INF
	for i in 30 * 9:
		sim.tick(dt, {})
		near = minf(near, sim.enemies[0].pos.distance_to(sim.enemies[1].pos))
	check(near > 0.8 and near < 1.0 and sim.enemies[1].pos.x > 15.0, "뒤따르는 쪽이 늦춰 사이를 둠 (가장 가까울 때 %.2fm)" % near)

	# 걸리면 길을 다시 찾고, 그래도 못 가면 그만둔다
	sim = make.call(L, [Vector2(6.5, 6.5)])
	e = sim.enemies[0]
	e.path = [Vector2(1.5, 1.5)]  # 막힌 구석: 갈 수 없는 자리
	_run(sim, 8.0)
	check(e.path.is_empty() and not e.moving, "갈 수 없으면 가까운 데서 그만둠 %s" % e.pos)
	var post := L.duplicate(true)
	_set_cell(post, 10, 6, Grid.WALL)
	sim = make.call(post, [Vector2(8.5, 6.5)])
	e = sim.enemies[0]
	e.path = [Vector2(13.5, 6.5)]  # 기둥을 뚫고 가려는 길 (문이 닫히는 등 지도가 바뀐 경우)
	_run(sim, 6.0)
	check(e.pos.distance_to(Vector2(13.5, 6.5)) < 0.5, "걸리면 돌아가는 길을 다시 찾음 %s" % e.pos)

	# 둘이 같은 자리로 가면 하나는 그 옆에서 멈춘다
	sim = make.call(L, [Vector2(10.5, 6.5), Vector2(10.5, 12.5)])
	for o in sim.enemies:
		EnemyAI.path_to(sim, o, Vector2(16.5, 9.5))
	_run(sim, 6.0)
	check(sim.enemies.all(func(o): return o.path.is_empty() and not o.moving and o.pos.distance_to(Vector2(16.5, 9.5)) < 1.2), "같은 자리로 가도 밀치지 않고 나란히 섬")

	# 두리번거리기: 순찰하다 서면 여러 쪽을 천천히 본다. 싸울 때보다 느리다
	sim = make.call(L, [Vector2(38.4, 12.5)])
	e = sim.enemies[0]
	e.gaze_t = 0.0
	var seen := {}
	var fast := 0.0
	var shut := 0
	for i in 30 * 40:
		var to: Vector2 = e.facing
		sim.tick(dt, {})
		fast = maxf(fast, absf(to.angle_to(e.facing)) / dt)
		seen[roundi(e.facing.angle() / (PI / 4.0))] = true
		shut += int(e.gaze != Vector2.ZERO and Grid.ray(sim.layout.walls, sim.layout.size, e.pos, e.gaze, 2.0) < 1.0)
	check(seen.size() >= 3 and rad_to_deg(fast) < float(db.rules.enemy_ai.turn_deg) * 0.5, "여러 쪽을 천천히 봄 (%d쪽, 초당 최대 %.0f도)" % [seen.size(), rad_to_deg(fast)])
	check(shut == 0, "벽 쪽은 고르지 않음 (%d)" % shut)

	var house := _room_layout(12, 12)
	Grid.put_side(house.walls, house.size, Vector2i(6, 5), Vector2i.LEFT, Grid.WINDOW)
	Grid.put_side(house.walls, house.size, Vector2i(9, 3), Vector2i.UP, Grid.WINDOW)
	house.doors = [{"cell": Vector2i(4, 8), "dir": Vector2i.DOWN, "key": ""}, {"cell": Vector2i(8, 8), "dir": Vector2i.DOWN, "key": "key_office"}]
	var spots: Array = make.call(house, [Vector2(3.5, 3.5)]).posts
	check(spots.size() == 5 and [Vector2(4.5, 8.5), Vector2(6.5, 5.5), Vector2(5.5, 5.5), Vector2(9.5, 3.5), Vector2(9.5, 2.5)].all(func(p): return p in spots), "창의 안팎과 열 수 있는 문 앞이 순찰 자리 %s" % [spots])

	# 순찰 자리: 상자나 문 앞을 돌아가며 들르고, 앞장이 나서면 동료도 따라나선다
	var yard := L.duplicate(true)
	yard.crates = range(18).map(func(i): return {"cell": Vector2i(6 + i % 6 * 6, 5 + i / 6 * 6), "table": "crate_common"})
	sim = make.call(yard, [Vector2(12.5, 9.5), Vector2(13.5, 9.5)])
	for o in sim.enemies:
		o.merge({"squad": 1, "wait_t": 0.0}, true)
	var visits := []
	var together := 0
	for i in 30 * 90:
		sim.tick(dt, {})
		for p in sim.posts:
			if sim.enemies[0].path.is_empty() and sim.enemies[0].pos.distance_to(p) < 0.5 and (visits.is_empty() or visits[-1] != p):
				visits.append(p)
		together += int(sim.enemies[0].pos.distance_to(sim.enemies[1].pos) < 6.0)
	var again := range(visits.size() - 1).filter(func(i): return visits[i + 1] == visits[i] or (i > 0 and visits[i + 1] == visits[i - 1])).size()
	check(visits.size() >= 4 and again == 0, "상자를 돌아가며 들르고 방금 간 곳은 피함 (%d번)" % visits.size())
	check(together > 30 * 90 * 0.8, "동료도 함께 다님 (%d%%)" % (together / 27))


## 0.43 쓰러진 적의 소지품: 들고 싸우던 총, 남은 탄, 입고 있던 방어구
func _test_body_loot_043() -> void:
	var L := _room_layout(24, 24)
	var real: Dictionary = db
	var sure: Dictionary = real.duplicate(true)
	for kind in sure.enemies:
		for k in sure.enemies[kind].get("drops", {}):
			sure.enemies[kind].drops[k] = 1.0
	db = sure
	var open := func(kind: String, change: Dictionary, seed := 1):
		var sim = RaidSim.new(db, "factory", _raid_loadout(), seed, L)
		var e := _idle_enemy(Vector2(5.5, 5.5), Vector2.LEFT)
		e.id = kind
		var def: Dictionary = db.enemies[kind]
		for slot in ["armor", "helmet"]:
			e[slot + "_dur"] = float(db.items[def[slot]].armor.durability) if def.has(slot) else 0.0
		e.merge(change, true)
		sim.enemies = [e]
		Gunplay.kill_enemy(sim, 0)
		Interact.open_crate(sim, sim.crates.size() - 1)
		return sim.crates[-1].items
	for kind in ["scrapper", "rifleman", "heavy_guard"]:
		var def: Dictionary = db.enemies[kind]
		var gun: Dictionary = db.items[def.weapon].weapon
		for seed in 6:
			var items: Array = open.call(kind, {"mag": 7}, seed)
			var by := func(id): return items.filter(func(s): return s.id == id)
			check(items.size() >= 3 + int(def.has("armor")) * 2, "%s: 확률이 1이면 다 남음" % kind)
			var g: Dictionary = by.call(def.weapon)[0]
			var ratio: float = g.dur / Inventory.max_durability(db.items[def.weapon])
			check(ratio > def.gear_dur[0] - 0.02 and ratio < def.gear_dur[1] + 0.02, "%s: 들고 있던 총이 닳은 채로 나옴 (%.2f)" % [kind, ratio])
			var rounds: int = by.call(gun.ammo)[0].qty
			check(rounds >= 7 + def.spare_ammo[0] and rounds <= 7 + def.spare_ammo[1], "%s: 탄창에 남은 탄과 예비 탄 (%d발)" % [kind, rounds])
			for slot in ["armor", "helmet"]:
				check(not def.has(slot) or by.call(def[slot]).size() == 1, "%s: 입고 있던 %s" % [kind, slot])
			check(items.all(func(s): return int(s.qty) <= int(db.items[s.id].max_stack)), "한 칸에 들어가는 수만")
	# 저마다의 확률로만 남고, 누구를 잡아도 판매가가 쓴 탄(5.56 30발)보다 크다. 위험할수록 값지다: 일반 상자 < 약탈자 < 무장 경비 < 중무장 경비
	var cost := 30.0 * float(db.items.ammo_556.price)
	db = real
	var rng := RandomNumberGenerator.new()
	rng.seed = 4
	var worth := {}
	for t in ["crate_common", "crate_rare"]:
		worth[t] = 0.0
		for i in 3000:
			for r in Loot.roll(db.loot_tables[t], rng):
				worth[t] += Shop.sell_value(db, Inventory.new_stack(db.items, r.id, int(r.qty))) / 3000.0
	for kind in ["scrapper", "rifleman", "heavy_guard"]:
		var def: Dictionary = db.enemies[kind]
		worth[kind] = 0.0
		var count := 0
		var guns := 0
		var least := INF
		for i in 3000:
			var e := {"id": kind, "mag": 10, "frags": int(def.has("grenade")), "armor_dur": 40.0, "helmet_dur": 20.0}
			var got: Array = Loot.carried(db, e, rng)
			guns += int(got.any(func(s): return s.id == def.weapon))
			for r in Loot.roll(db.loot_tables[def.drop_table], rng):
				got.append(Inventory.new_stack(db.items, r.id, int(r.qty)))
			var one := 0.0
			for s in got:
				one += Shop.sell_value(db, s)
			worth[kind] += one / 3000.0
			count += got.size()
			least = minf(least, one)
		check(absf(guns / 3000.0 - float(def.drops.gun)) < 0.03 and least > cost and count < 3000 * 3, "%s: 총은 %d%%, 가장 적어도 %d (탄값 %d), 평균 %.1f묶음" % [kind, guns / 30, least, cost, count / 3000.0])
	check(worth.crate_common < worth.scrapper and worth.scrapper < worth.crate_rare and worth.scrapper < worth.rifleman and worth.rifleman < worth.heavy_guard and worth.heavy_guard < worth.crate_rare * 1.5, "예상 판매가 %s" % worth)
	var bad: Dictionary = db.duplicate(true)
	bad.enemies.scrapper.drops.gun = 20
	bad.enemies.rifleman.erase("drops")
	var why := "\n".join(DataValidator.validate(bad, func(_p): return true))
	check("scrapper: drops는 0~1" in why and "rifleman: gear_dur, spare_ammo, drops" in why, "확률이 1을 넘거나 빠지면 걸림")
	db = sure
	var worn: Array = open.call("rifleman", {"armor_dur": 10.0, "helmet_dur": 0.0})
	check(worn.any(func(s): return s.id == "vest_light" and s.dur <= 6.0 and s.dur >= 1.0) and not worn.any(func(s): return s.id == "helmet_light"), "맞아서 닳은 만큼 더 낡고, 부서진 것은 남지 않음")
	check(open.call("rifleman", {}) == open.call("rifleman", {}), "같은 씨앗이면 같은 소지품")
	check(open.call("target_dummy", {}).size() <= 3, "사격장 표적은 소지품이 없음")
	db = real
	# 상자에서는 그대로 상자 물건만
	var box = RaidSim.new(db, "factory", _raid_loadout(), 1, L)
	box.crates = [{"pos": Vector2(5, 5), "table": "crate_common", "items": null, "search_sec": 1.0, "body": false}]
	Interact.open_crate(box, 0)
	check(box.crates[0].items.size() <= 3, "상자에는 적의 소지품이 섞이지 않음")
	# 닳은 장비는 닳은 만큼 싸게 팔린다
	var gun := Inventory.new_stack(db.items, "rifle_r5", 1)
	check(Shop.sell_value(db, gun) == 1600, "새 총은 정가의 절반")
	gun.dur *= 0.5
	check(Shop.sell_value(db, gun) == 800, "반쯤 닳은 총은 그 절반")


func _test_drone_view_040() -> void:
	var L := _room_layout(90, 90)
	L.spawn = Vector2i(45, 45)
	L.extracts = [Vector2i(80, 80)]
	var lo := _raid_loadout()
	var raid := Raid.new()
	root.add_child(raid)
	raid.start(db, "factory", lo, load("res://skins/player.png"), 1, {}, L)
	raid.set_process(false)
	raid.set_physics_process(false)
	var step := func(n: int):
		for i in n:
			raid._physics_process(1.0 / 60.0)
			raid._process(1.0 / 60.0)
	var pads: Dictionary = raid.hud.controls.pads
	step.call(30)
	check(not pads.drone.visible and not raid.hud._battery.visible, "드론이 없으면 버튼도 막대도 없음")
	raid.sim.loadout.equipment.drone = Inventory.new_stack(db.items, "drone_scout", 1)
	step.call(1)
	check(pads.drone.visible and pads.drone.text == "드론", "장착하면 버튼이 보임")
	var home: Vector3 = raid._cam.position
	var tap := func(id: String):
		var at: Vector2 = pads[id].get_global_rect().get_center()
		_touch(raid.hud, 5, at, true)
		_touch(raid.hud, 5, at, false)
	tap.call("drone")
	step.call(90)
	check(Drone.piloting(raid.sim) and pads.keys().filter(func(id): return pads[id].visible) == ["drone"] and pads.drone.text == "회수", "조종 중에는 회수 버튼만: %s" % [pads.keys().filter(func(id): return pads[id].visible)])
	check(raid.hud._battery.visible and raid._drone.visible and raid._cam.position.y > home.y + 2.0, "카메라가 함께 떠오름")
	# 두 스틱: 왼쪽은 이동, 오른쪽 위아래는 고도
	var sticks = raid.hud.controls
	var alt: float = raid.sim.drone.alt
	sticks.stick.press(sticks.stick.home)
	sticks.stick.drag(sticks.stick.home + Vector2(70, 0))
	sticks.aim_stick.press(sticks.aim_stick.home)
	sticks.aim_stick.drag(sticks.aim_stick.home + Vector2(0, -70))
	step.call(240)
	var d: Dictionary = raid.sim.drone
	var way: Vector2 = d.pos - raid.sim.player.pos
	check(way.length() > 25.0 and absf(way.angle() + Raid.CAMERA_YAW) < 0.05 and d.alt > alt + 5.0, "오른쪽으로 밀면 화면 오른쪽으로, 위로 밀면 상승: %s, %.1f" % [way, d.alt])
	check(Rect2(440, 160, 400, 400).has_point(raid._cam.unproject_position(Vector3(d.pos.x, d.alt, d.pos.y))), "드론이 화면 가운데: %s" % raid._cam.unproject_position(Vector3(d.pos.x, d.alt, d.pos.y)))
	check(raid.hud.fx.exit_text.begins_with("나 "), "내 몸의 방향과 거리")
	# 회수하면 0.5초 안에 내 캐릭터로 돌아오고, 밀고 있던 스틱은 놓인다
	tap.call("drone")
	step.call(2)
	check(raid._cam.position.distance_to(home) > 10.0 and not sticks.stick.active, "카메라가 옮겨 가는 중이고 스틱은 놓임")
	step.call(40)
	check(raid._cam.position.distance_to(home) < 2.0 and pads.fire.visible and pads.drone.text == "조종" and raid.sim.player.pos.distance_to(Vector2(45.5, 45.5)) < 0.1, "내 캐릭터로 돌아옴: %.2f" % raid._cam.position.distance_to(home))
	step.call(60 * 12)
	check(raid.sim.drone.is_empty() and not raid._drone.visible and not raid.hud._battery.visible and pads.drone.text == "드론", "드론이 돌아와 들어감")
	raid.free()


## 0.53 레이드 화면의 동료: 모습, 판(누르면 명령), 말풍선, 쓰러져 화면 밖에 있을 때의 표시, 일으키는 고리
func _test_ally_raid_screen_053() -> void:
	var L := _room_layout(90, 90)
	L.spawn = Vector2i(45, 45)
	L.extracts = [Vector2i(5, 5)]
	L.map = db.maps.factory
	L.enemies = [{"cell": Vector2i(51, 45), "id": "scrapper"}]
	for with_mate in [false, true]:
		var lo := _raid_loadout()
		if with_mate:
			lo.ally = "scout"
		var raid := Raid.new()
		root.add_child(raid)
		raid.start(db, "factory", lo, load("res://skins/player.png"), 1, {"controls": {"ally": [0.5, 0.7, 1.0]}}, L)
		raid.set_process(false)
		raid.set_physics_process(false)
		var sim = raid.sim
		var hud = raid.hud
		var step := func(n: int):
			for i in n:
				raid._physics_process(1.0 / 60.0)
				raid._process(1.0 / 60.0)
		sim.enemies[0].hp = 0.0
		step.call(20)
		var panel: Vector2 = hud._order.get_global_rect().get_center()  # 명령 버튼
		var key: Vector2 = hud.controls.pads.ally.get_global_rect().get_center()
		if not with_mate:
			check(not hud._ally.visible and not hud.controls.pads.ally.visible and raid._mate == null and hud.controls.target_at(panel) != "order", "혼자면 동료 판도 키도 없음")
			raid.free()
			continue
		var tap := func(at: Vector2):
			_touch(hud, 5, at, true)
			_touch(hud, 5, at, false)
			step.call(2)
		var bar := func(): return hud._bars.items.filter(func(b): return b.id == Gunplay.ALLY)
		check(hud._ally.visible and hud._ally_name.text == "소프카" and hud._ally_what.text == "" and hud._order_name.text == "따라오기" and hud._ally_hp.value == 100.0 and raid._mate.visible, "동료 판과 모습")
		check(raid._mate.position.distance_to(raid._at(raid._between(sim.ally))) < 0.01 and bar.call().size() == 1, "모습과 체력 막대가 제자리")
		check(not hud._ally.get_global_rect().intersects(hud._hp.get_parent().get_parent().get_global_rect()) and not hud._ally.get_global_rect().intersects(hud.fx.exit_area), "판은 체력 판과 탈출 표시에 겹치지 않음")
		# 동료가 알린 적: 화면 안이면 그 자리, 화면 밖이면 가장자리. 내가 보거나 시간이 지나면 사라진다
		var foe: Dictionary = sim.enemies[0]
		var was: Dictionary = foe.duplicate()
		var side: Vector2 = sim.player.facing.rotated(1.13)
		foe.merge({"hp": 100.0, "facing": side, "gaze": side, "gaze_t": 99.0, "wait_t": 99.0}, true)
		for far in [7.0, 24.0]:
			sim.ally.known = {}
			foe.pos = sim.player.pos + side * far
			step.call(20)
			var at: Vector2 = raid._cam.unproject_position(raid._at(foe.pos, 1.2))
			check(hud.fx.spots.size() == 1 and hud.fx.spots[0][1] == "%dm" % int(far) and hud.fx.spots[0][3] == (far > 20.0), "%dm 앞의 적을 알림: %s" % [far, hud.fx.spots])
			check(hud.fx.exit_area.grow(1.0).has_point(hud.fx.spots[0][0]) if far > 20.0 else hud.fx.spots[0][0].distance_to(at) < 2.0, "%dm 표시의 자리: %s, 적 %s, 영역 %s" % [far, hud.fx.spots[0][0], at, hud.fx.exit_area])
			foe.pos = Vector2(1.5, 1.5)
		step.call(60 * 4)
		check(hud.fx.spots.is_empty(), "시간이 지나면 사라짐")
		sim.ally.known = {}
		foe.pos = sim.player.pos + side * 7.0
		step.call(20)
		foe.pos = sim.player.pos + sim.player.facing * 7.0
		step.call(2)
		check(foe.seen and hud.fx.spots.is_empty(), "내 눈에 보이면 표시를 거둠")
		foe.merge(was, true)
		sim.ally.say_t = 0.0
		step.call(2)
		var button: Rect2 = hud._order.get_global_rect()
		check(not button.intersects(hud._ally.get_global_rect()) and button.position.x - hud._ally.get_global_rect().end.x < 12.0 and absf(button.get_center().y - hud._ally.get_global_rect().get_center().y) < 2.0 \
				and button.size.y >= 48.0 and not button.intersects(hud.fx.exit_area), "명령 버튼은 체력 막대 바로 옆: %s" % button)
		tap.call(panel)
		check(hud._order_name.text == "수집" and sim.ally.order == "collect" and bar.call()[0].say in db.allies.scout.lines.collect, "명령 버튼을 누르면 수집하고 말풍선이 뜸: %s" % [bar.call()])
		tap.call(key)
		check(hud._order_name.text == "기다리기" and hud.controls.pads.ally.text == "기다리기", "동료 키도 같은 일을 하고 지금 명령을 보여 줌")
		tap.call(panel)
		check(hud._order_name.text == "따라오기", "세 번 누르면 처음으로")
		hud.controls.aim_stick.press(hud.controls.aim_stick.home)
		hud.controls.aim_stick.drag(hud.controls.aim_stick.home + Vector2(60, 0))
		step.call(30)
		tap.call(panel)
		step.call(150)
		hud.controls.aim_stick.release()
		check(hud._order_name.text == "기다리기" and sim.ally.pos.distance_to(sim.player.pos) > 5.0, "겨누면서 누르면 그 자리로: %.1fm" % sim.ally.pos.distance_to(sim.player.pos))
		step.call(5)
		tap.call(panel)
		check(hud._order_name.text == "따라오기", "조준을 뗀 뒤 누르면 다시 따라옴")
		# 내가 맞힌 것만 숫자가 뜬다. 그녀가 맞힌 것은 번쩍이기만
		for by in [Gunplay.ALLY, -1]:
			hud.fx._nums.clear()
			sim.enemies[0].hp = 500.0
			Gunplay.shoot(sim, sim.enemies[0].pos + Vector2(0, 2.5), Vector2.UP, db.items.smg_v9.weapon, 0.0, by, 1.0, 0.0)
			step.call(10)
			check(sim.enemies[0].hp < 500.0 and hud.fx._nums.is_empty() == (by == Gunplay.ALLY), "피해 숫자는 내가 맞힌 것만 (%d): 체력 %.0f, 숫자 %d개" % [by, sim.enemies[0].hp, hud.fx._nums.size()])
		sim.enemies[0].hp = 0.0
		step.call(60)
		# 쓰러짐: 눕고, 화면 밖이면 그쪽 가장자리에 남은 시간
		sim.ally.pos = sim.player.pos + Vector2(30, 0)
		Ally.hurt(sim, 999.0)
		sim.ally.say_t = 0.0
		step.call(2)
		var far: Array = bar.call()
		check(hud._ally_what.text.begins_with("쓰러짐 45초") and far.size() == 1 and far[0].say == "소프카 45초" and hud.fx.exit_area.grow(1.0).has_point(far[0].pos), "화면 밖에 쓰러지면 가장자리에 표시: %s" % [far])
		check(far[0].pos.x > 640.0 and is_equal_approx(raid._mate.rotation.x, -PI / 2.0), "동료가 있는 쪽이고, 누워 있음")
		sim.ally.pos = sim.player.pos + Vector2(0.9, 0)
		step.call(2)
		check(hud._ring.visible and hud._ring.ratio < 0.0 and hud.controls.pads.interact.text == "일으키기", "곁에 가면 고리와 일으키기 버튼")
		tap.call(hud.controls.pads.interact.get_global_rect().get_center())
		step.call(60)
		check(hud._ring.ratio > 0.2 and hud._ring.ratio < 0.5 and hud._progress_label.text == "일으키는 중", "일으키는 동안 고리가 차오름: %.2f" % hud._ring.ratio)
		step.call(130)
		check(sim.ally.hp > 0.0 and is_zero_approx(raid._mate.rotation.x) and not hud._ring.visible, "일어남")
		raid.free()


## 0.53 거점의 동료: 숙소 앞의 소프카, 고르면 따라다님, 동료 화면, 출격 점검의 한 줄, 결과 화면
func _test_ally_base_screen_053() -> void:
	GameState.delete_slot(SAVE)
	var g := GameState.new()
	g.setup(db, SAVE)
	g.profile.credits = 1000
	var h := Hideout.new()
	root.add_child(h)
	h.bind(g, db, null)
	var line := func(text: String) -> bool: return h.find_children("*", "Label", true, false).any(func(l): return l.text == text and l.is_visible_in_tree())
	h.open_page("deploy")
	check(line.call("동료   —"), "출격 점검: 혼자")
	h.open_page("ally")
	check(line.call("출격 가능") and line.call("V9 기관단총 + 소음기") and line.call("구급 키트 2번") and not _find_button(h, "상인").visible, "동료 화면")
	_find_button(h, "함께 출격").pressed.emit()
	check(g.profile.ally.id == "scout" and _find_button(h, "혼자 출격") != null, "함께 출격으로 고름")
	h.open_page("deploy")
	check(line.call("동료   소프카 · 출격 비용 800"), "출격 점검에 이름과 비용")
	g.profile.credits = 799
	h.refresh()
	check(line.call("동료   소프카 · 크레딧 부족"), "크레딧이 모자라면 이유")
	g.profile.ally.rest = 2
	h.open_page("ally")
	check(line.call("2판 쉬는 중"), "쉬는 동안의 이유")
	_find_button(h, "혼자 출격").pressed.emit()
	check(g.profile.ally == {"id": "", "rest": 2} and line.call("2판 쉬는 중") and _find_button(h, "함께 출격") != null, "혼자로 바꿔도 쉬는 판은 그대로")
	h.free()
	g.free()
	GameState.delete_slot(SAVE)

	var res := ResultScreen.new()
	root.add_child(res)
	var none := {"gained": [], "lost": [], "delta_value": 0, "xp": 0, "levels": [1, 1], "to_next": 100}
	res.setup(db, "extracted", none, {"map": "폐공장 지구", "time_sec": 10.0, "kills": 1, "ally": "소프카 · 2판 쉼"})
	check(res.find_children("*", "Label", true, false).any(func(l): return l.text == "소프카 · 2판 쉼"), "결과 화면의 동료 줄")
	res.free()


## HUD의 부품(조작부·창·일시정지 메뉴)이 서로 이어져 있는지. 거점이면 메뉴가 다르다
func _test_hud_parts_034() -> void:
	for home in [false, true]:
		var L := _room_layout(90, 90)
		L.spawn = Vector2i(45, 45)
		L.extracts = [Vector2i(80, 80)]
		L.inside = home
		var raid := Raid.new()
		root.add_child(raid)
		raid.start(db, "factory", _raid_loadout(), null, 1, {}, L)
		var hud: RaidHud = raid.hud
		var sim = raid.sim
		var stick: TouchControls.Stick = hud.controls.stick
		check(hud.window.mouse_filter == Control.MOUSE_FILTER_IGNORE and hud.menu.mouse_filter == Control.MOUSE_FILTER_IGNORE, "닫힌 창과 메뉴는 화면을 막지 않음")

		_touch(hud, 0, stick.home, true)
		check(stick.active, "스틱을 누름")
		raid._open_bag()
		check(not stick.active and not hud.controls.visible, "창을 열면 스틱이 풀리고 조작부가 숨음")
		_touch(hud, 0, stick.home, true)
		check(not stick.active, "창이 떠 있으면 조작부가 눌리지 않음")
		sim.time_left = 50.0
		raid._physics_process(1.0 / 60.0)
		check((_find_label(hud.window.page, "⚠ 00:50") != null) != home, "가방 창의 남은 시간 (거점에는 없음)")
		hud.window.page._drop_data(Vector2.ZERO, {"src": "slot", "slot": "primary"})
		check(sim.loadout.equipment.primary == null and sim.crates[-1].get("pile", false), "장비를 창 밖에 놓으면 발밑에 버림")
		sim.opened = sim.crates.size() - 1
		hud.window.close()
		check(sim.opened == -1 and hud.controls.visible, "창을 닫으면 상자도 닫히고 조작부가 돌아옴")

		_touch(hud, 0, stick.home, true)
		hud._open_menu()
		check(stick.active == false and hud.menu.is_open, "일시정지하면 스틱이 풀림")
		check((_find_button(hud.menu, "메인 메뉴") != null) == home and (_find_button(hud.menu, "레이드 포기") != null) != home, "거점은 '메인 메뉴', 레이드는 '포기'")
		var t: float = sim.time_left
		raid._physics_process(1.0 / 60.0)
		check(sim.time_left == t, "일시정지 중에는 시간이 멈춤")
		_find_button(hud.menu, "계속하기").pressed.emit()
		raid._physics_process(1.0 / 60.0)
		check(not hud.menu.is_open and sim.time_left < t, "계속하기")
		raid.free()


## 거점의 모딩 화면: 장비 탭의 버튼 → 전체 화면 → 칸 고르기 → 달기·떼기 → 뒤로
func _test_mod_screen_027() -> void:
	GameState.delete_slot(SAVE)
	var g := GameState.new()
	g.setup(db, SAVE)
	g.profile.equipment.primary = Inventory.new_stack(db.items, "rifle_m7", 1)
	g.profile.stash = ["copper_wire", "mod_grip", "mod_silencer", "dmr_l10", "bandage"].map(func(id): return Inventory.new_stack(db.items, id, 1))
	var h := Hideout.new()
	root.add_child(h)
	h.bind(g, db, null)
	g.profile.facilities = {"pouch": 2}
	h.open_page("gear")
	check(_find_button(h, "총기 모딩") == null, "총을 고르기 전에는 모딩 버튼이 없음")
	_find_cell(h, "붕대").pressed.emit()
	check(_find_button(h, "총기 모딩") == null, "총이 아닌 물건에도 없음")
	h.sel = {"src": "stash", "index": 3}
	h.refresh()
	check(h._bar.is_ancestor_of(_find_button(h, "총기 모딩")), "총을 고르면 아래 동작 줄에 모딩 버튼")
	_find_button(h, "총기 모딩").pressed.emit()
	await process_frame
	check(h.page == "mod" and h.sel == {"src": "stash", "index": 3} and h._title.visible and not h._tabs.gear.visible and not h._bar_panel.visible, "총기 모딩: 고른 총을 들고 전체 화면으로")
	check(h._body.get_global_rect().end.y <= 720 and h._body.get_child_count() == 3 and h._body.get_children().all(func(c): return Rect2(0, 0, 1280, 720).encloses(c.get_global_rect())), "모딩 화면이 화면 안에 들어감")
	check(_find_button(h._body, "소음기") == null and _find_button(h._body, "앞손잡이") == null, "지정사수 소총에는 맞지 않는 부착물이 안 보임")
	_find_cell(h._body, "M7").pressed.emit()
	check(h.sel == {"src": "slot", "slot": "primary"}, "총 바꿔 고르기: %s" % h.sel)
	_find_button(h._body, "총구").pressed.emit()
	check(h.mod_slot == "muzzle" and _find_button(h._body, "앞손잡이") == null, "칸을 고르면 그 칸의 부착물만")
	_find_button(h._body, "소음기").pressed.emit()
	check(g.profile.equipment.primary.get("mods") == {"muzzle": "mod_silencer"} and h.sel.get("slot") == "primary" and h.mod_slot == "muzzle", "누르면 바로 달리고 총과 칸은 그대로")
	_find_button(h._body, "소음기 떼기").pressed.emit()
	check(not g.profile.equipment.primary.has("mods") and Inventory.count(g.profile.stash, "mod_silencer") == 1, "떼면 창고로")
	_find_button(h, "← 뒤로").pressed.emit()
	check(h.page == "gear" and h.visible and h._tabs.gear.visible and not h._title.visible, "뒤로: 장비 탭으로")

	# 퀵슬롯: 칸은 없고, 물건을 고르면 아래 줄의 퀵 1~3으로 지정한다
	check(_find_label(h, "퀵슬롯") == null and _find_button(h, "퀵 1") == null, "고르기 전에는 퀵슬롯이 안 보임")
	g.profile.quick = ["medkit", "", ""]
	_find_cell(h, "붕대").pressed.emit()
	check(["퀵 1 · 구급", "퀵 2", "퀵 3", "상세"].all(func(t): return h._bar.is_ancestor_of(_find_button(h, t))), "약을 고르면 퀵 1~3, 찬 칸은 들어 있는 것의 이름")
	_find_button(h, "퀵 2").pressed.emit()
	check(g.profile.quick == ["medkit", "bandage", ""] and _find_button(h, "퀵 2 해제") != null and _find_label(_find_cell(h, "붕대"), "퀵2") != null, "지정하면 고른 채로 남고 칸에 번호")
	_find_button(h, "퀵 1").pressed.emit()
	check(g.profile.quick == ["bandage", "medkit", ""], "찬 칸에 지정하면 맞바꿈")
	_find_button(h, "퀵 1 해제").pressed.emit()
	check(g.profile.quick == ["", "medkit", ""], "지정 해제")
	_find_cell(h, "구리선").pressed.emit()
	check(_find_button(h, "퀵 1") == null, "약과 투척물이 아니면 지정 버튼 없음")
	await process_frame
	check(h._bar_panel.get_global_rect().end.y <= 720 and h._body.get_children().all(func(c): return c.get_global_rect().end.y <= h._bar_panel.position.y + 12), "장비 탭이 화면 안에 들어감 (주머니 4칸)")

	# 거점의 모딩대에서 바로 열면 뒤로는 거점으로. 총이 없어도 열린다
	check(db.base.stations.any(func(s): return s.page == "mod"), "거점에 총기 모딩대")
	g.profile.equipment.primary = null
	g.profile.stash = []
	h.open_page("mod")
	check(h.sel == {} and h.page == "mod", "총이 없는 모딩 화면")
	var closed := [0]
	h.closed.connect(func(): closed[0] += 1)
	_find_button(h, "← 뒤로").pressed.emit()
	check(closed[0] == 1 and not h.visible, "모딩대에서 열었으면 뒤로는 거점으로")
	h.free()
	g.free()
	GameState.delete_slot(SAVE)


## 레이드 창: 왼쪽 가방(장비·주머니·배낭), 가운데 누른 물건의 상세나 모딩 판, 오른쪽 전리품
func _test_raid_window_027() -> void:
	var L := _room_layout(16, 16)
	L.map = db.maps.factory
	L.crates = [{"cell": Vector2i(3, 2), "table": "crate_common"}]
	var lo := _raid_loadout()
	lo.equipment.bag = Inventory.new_stack(db.items, "bag_large", 1)
	lo.equipment.secondary = Inventory.new_stack(db.items, "rifle_m7", 1)
	lo.backpack.append_array(["mod_silencer", "smg_v9", "medkit"].map(func(id): return Inventory.new_stack(db.items, id, 1)))
	lo.facilities = {"pouch": 2}
	var raid := Raid.new()
	root.add_child(raid)
	raid.start(db, "factory", lo, null, 1, {}, L)
	var sim = raid.sim
	var hud: RaidHud = raid.hud
	Interact.open_crate(sim, 0)
	sim.crates[0].items = ["bandage", "rifle_r5", "mod_grip"].map(func(id): return Inventory.new_stack(db.items, id, 1))
	raid._open_bag()
	check(hud.window.page.get_child_count() == 2 and _find_button(hud.window.page, "퀵") == null and _find_label(hud.window.page, "퀵슬롯") == null, "열면 가운데는 비어 있고 퀵슬롯 칸도 없음")
	for src in ["backpack", "loot"]:
		var cells := hud.window.page.find_children("*", "Button", true, false).filter(func(c): return c is RaidWindow.DragCell and c.at.src == src)
		check(cells[0].get_parent().columns == 5, "한 줄에 5칸: " + src)
	hud.window.pick({"src": "slot", "slot": "primary"})
	await process_frame
	await process_frame
	var panels: Array = hud.window.page.get_children().map(func(c): return c.get_global_rect())
	var view := Rect2(0, 0, 1280, 720)
	var apart := true
	for i in panels.size():
		for j in i:
			apart = apart and not panels[i].intersects(panels[j])
	check(panels.size() == 3 and apart and panels.all(func(r): return view.encloses(r)), "세 판이 화면 안에서 겹치지 않음: %s" % [panels])
	check(_find_button(hud.window.page, "총구") != null and _find_button(hud.window.page, "조준경") == null, "총을 누르면 모딩 판 (P12: 조준경 칸 없음)")
	check(_find_label(hud.window.page, "부착물") == null and _find_button(hud.window.page, "소음기") == null, "부착 칸을 누르기 전에는 부착물 목록이 없음")
	var slot_at: Vector2 = _find_button(hud.window.page, "총구").global_position
	_find_button(hud.window.page, "총구").pressed.emit()
	await process_frame
	await process_frame
	check(_find_button(hud.window.page, "총구").global_position == slot_at and _find_label(hud.window.page, "부착물 · 총구") != null and _find_button(hud.window.page, "앞손잡이") == null, "총구 칸을 누르면 총구 부착물만, 판은 움직이지 않음")
	_find_button(hud.window.page, "소음기").pressed.emit()
	check(sim.loadout.equipment.primary.get("mods") == {"muzzle": "mod_silencer"} and _find_button(hud.window.page, "총구").text.ends_with("소음기"), "레이드에서 부착")

	# 칸 찾기: 자리로
	var cell := func(at: Dictionary):
		for c in hud.window.page.find_children("*", "Button", true, false):
			if c is RaidWindow.DragCell and c.at == at:
				return c
		return null
	cell.call({"src": "slot", "slot": "secondary"}).pressed.emit()
	check(hud.window.sel == {"src": "slot", "slot": "secondary"} and _find_button(hud.window.page, "조준경") != null, "다른 총을 누르면 그 총의 판")
	cell.call({"src": "slot", "slot": "secondary"}).pressed.emit()
	check(hud.window.sel.is_empty() and hud.window.page.get_child_count() == 2, "다시 누르면 가운데가 비어 게임 화면이 보임")
	var smg: int = sim.loadout.backpack.find_custom(func(s): return s.id == "smg_v9")
	cell.call({"src": "backpack", "index": smg}).pressed.emit()
	_find_button(hud.window.page, "주무기 장착").pressed.emit()
	check(sim.loadout.equipment.primary.id == "smg_v9" and hud.window.sel == {"src": "slot", "slot": "primary"}, "골라서 장착: 판이 새 총으로 이어짐")

	# 끌어 놓기: 총 → 장비 칸, 부착물 → 총, 장비 → 배낭
	cell.call({"src": "slot", "slot": "secondary"})._drop_data(Vector2.ZERO, {"src": "loot", "index": 1})
	check(sim.loadout.equipment.secondary.id == "rifle_r5", "전리품의 총을 장비 칸으로")
	cell.call({"src": "slot", "slot": "primary"})._drop_data(Vector2.ZERO, {"src": "loot", "index": sim.crates[0].items.find_custom(func(s): return s.id == "mod_grip")})
	check(sim.loadout.equipment.primary.get("mods") == {"grip": "mod_grip"}, "부착물을 총 위에 놓기")
	cell.call({"src": "slot", "slot": "helmet"})._drop_data(Vector2.ZERO, {"src": "loot", "index": 0})
	check(sim.loadout.equipment.helmet == null and _find_label(hud.window.page, "⚠") != null, "맞지 않으면 이유를 보여 줌")
	cell.call({"src": "backpack", "index": sim.loadout.backpack.size()})._drop_data(Vector2.ZERO, {"src": "slot", "slot": "secondary"})
	check(sim.loadout.equipment.secondary == null and sim.loadout.backpack.any(func(s): return s.id == "rifle_r5"), "장비를 배낭으로")
	var med: int = sim.loadout.backpack.find_custom(func(s): return s.id == "medkit")
	cell.call({"src": "backpack", "index": med}).pressed.emit()
	_find_button(hud.window.page, "퀵 1").pressed.emit()
	check(sim.loadout.quick == ["medkit", "", ""] and hud.window.sel == {"src": "backpack", "index": med} and _find_button(hud.window.page, "퀵 1 해제") != null, "골라서 퀵 1에 지정")
	sim.loadout.backpack.append(Inventory.new_stack(db.items, "throw_smoke", 1))
	Bag.gear(sim, "set_quick", [1, "throw_smoke"])
	cell.call({"src": "loot", "index": 0}).pressed.emit()
	check(hud.window.sel == {"src": "loot", "index": 0} and _find_button(hud.window.page, "배낭으로") != null and Inventory.count(sim.loadout.backpack, "bandage") == 2, "전리품을 누르면 가져오지 않고 상세")
	cell.call({"src": "loot", "index": 0}).double_tapped.emit()
	check(Inventory.count(sim.loadout.backpack, "bandage") == 3, "전리품을 두 번 누르면 배낭으로")
	# 이름이 가장 긴 총도 가운데 판이 옆 판을 밀지 않는다
	sim.loadout.equipment.primary = Inventory.new_stack(db.items, "dmr_l10", 1)
	hud.window._mod_slot = "scope"
	hud.window.pick({"src": "slot", "slot": "primary"})
	await process_frame
	await process_frame
	panels = hud.window.page.get_children().map(func(c): return c.get_global_rect())
	check(panels.size() == 3 and panels.all(func(r): return view.encloses(r)) and panels[0].end.x <= panels[2].position.x and panels[2].end.x <= panels[1].position.x, "L10: 세 판이 겹치지 않음: %s" % [panels])

	# 화면의 퀵슬롯 버튼
	hud.window.close()
	sim.player.hp = 50.0
	raid._physics_process(1.0 / 30.0)
	check(hud.controls.pads.quick1.visible and hud.controls.pads.quick1.enabled and hud.controls.pads.quick2.visible and not hud.controls.pads.quick3.visible, "지정한 것만 버튼이 보임")
	var at: Vector2 = hud.controls.pads.quick1.get_global_rect().get_center()
	_touch(hud, 0, at, true)
	raid._physics_process(1.0 / 30.0)
	_touch(hud, 0, at, false)
	check(sim.player.heal_item == "medkit" and sim.player.heal_left > 0.0, "퀵슬롯 버튼으로 치료")
	# 투척물: 누르면 떨어질 자리만, 끌어서 방향, 취소 위에서 떼면 그만, 그냥 떼면 던진다
	sim.player.heal_left = 0.0
	at = hud.controls.pads.quick2.get_global_rect().get_center()
	for cancel in [true, false]:
		_touch(hud, 0, at, true)
		raid._physics_process(1.0 / 30.0)
		check(hud.controls.throwing() == "throw_smoke" and hud.controls.pads.cancel.visible and sim.throws.is_empty(), "누르는 동안은 겨누기만")
		var drag := InputEventScreenDrag.new()
		drag.index = 0
		drag.position = at + Vector2(0, -90)
		hud._input(drag)
		raid._physics_process(1.0 / 30.0)
		_touch(hud, 0, hud.controls.pads.cancel.get_global_rect().get_center() if cancel else drag.position, false)
		raid._physics_process(1.0 / 30.0)
		check(sim.throws.size() == (0 if cancel else 1) and hud.controls.throwing() == "", "투척 " + ("취소" if cancel else "던지기"))
	var went: Vector2 = sim.throws[0].way[0].pos.direction_to(sim.throws[0].way[1].pos)
	check(went.distance_to(Vector2.UP.rotated(-Raid.CAMERA_YAW)) < 0.001, "끈 쪽으로 던짐: %s" % went)
	raid.queue_free()


func _find_label(node: Node, prefix: String) -> Label:
	for l in node.find_children("*", "Label", true, false):
		if l.text.begins_with(prefix):
			return l
	return null


## 블록이 차지하는 공간
func _bounds(t: Transform3D) -> AABB:
	return t * AABB(Vector3.ONE * -0.5, Vector3.ONE)


## 계단실 앞에서 한 층 오르거나 내려온다: 서쪽 줄로 올라 층계참에서 동쪽으로 돌아 나온다 (내려올 때는 반대)
func _take_stairs(sim, up: bool) -> float:
	var jump := 0.0
	var first := Vector2.UP
	for leg in [[first, 1.3], [Vector2.RIGHT if up else Vector2.LEFT, 0.6], [Vector2.DOWN, 1.3]]:
		for i in int(leg[1] * 30.0):
			var was: Vector2 = sim.flat(sim.player.pos)
			sim.tick(1.0 / 30.0, {"move": leg[0]})
			jump = maxf(jump, was.distance_to(sim.flat(sim.player.pos)))
	return jump


func _test_buildings() -> void:
	# 생성 지도: 건물 수와 층수, 막힌 방 없음, 계단을 막으면 위층에 못 감, 계단에는 상자·적 없음
	var map: Dictionary = db.maps.factory
	var range_ok := true
	var sealed := 0
	var only_stairs := true
	var on_steps := 0
	var upper_loot := true
	for seed in 12:
		var rng := RandomNumberGenerator.new()
		rng.seed = seed
		var m := MapGen.generate(map, rng)
		var large: Array = m.buildings.filter(func(b): return b.kind == "large")
		range_ok = range_ok and large.size() >= 1 and large.size() <= int(map.large.count[1]) and m.size.y == m.rows * (int(map.large.floors) + 1) \
				and large.all(func(b): return b.floors == int(map.large.floors) and b.stairs.size() == 2 and b.rect.size.x >= int(map.large.length[0])) \
				and m.buildings.any(func(b): return b.kind == "house" and b.floors == 2)
		on_steps += (m.crates + m.enemies).filter(func(o): return o.cell.y < m.size.y - m.rows and m.buildings.any(func(b): return MapGen.in_well(b, Vector2i(o.cell.x, o.cell.y % m.rows)))).size()
		var probe: Dictionary = m.duplicate(true)  # 건물 안의 모든 칸에 걸어서 닿는지 (1층 계단실 안쪽 층계참은 위층으로 이어진 자리라 뺀다)
		probe.enemies = []
		probe.crates = []
		var shut: Dictionary = m.duplicate(true)  # 계단을 모두 막은 지도
		shut.enemies = []
		var above := []
		for b in m.buildings:
			for f in b.floors:
				var part := Rect2i(b.rect.position + Vector2i(0, m.rows * f), b.rect.size)
				if f > 0:
					upper_loot = upper_loot and m.crates.any(func(o): return part.has_point(o.cell))
					above.append({"cell": part.end - Vector2i.ONE})
				for p in b.stairs:
					for y in MapGen.LANDING:
						Grid.put_side(shut.walls, m.size, p + Vector2i(MapGen.WELL.x / 2, y + m.rows * f), Vector2i.LEFT, Grid.WALL)
				for i in part.get_area():
					var c := part.position + Vector2i(i % part.size.x, i / part.size.x)
					if Grid.at(m.walls, m.size, c) == Grid.OPEN and not MapGen.in_well(b, Vector2i(c.x, c.y % m.rows)):
						probe.crates.append({"cell": c})
		sealed += 0 if MapGen.all_reachable(probe) else 1
		for c in above:
			shut.crates = [c]
			only_stairs = only_stairs and not MapGen.all_reachable(shut)
	check(range_ok, "대형 3층 건물 1~2동, 2층 건물, 격자 크기")
	check(sealed == 0, "건물 안에 막힌 방이 없음 (방·칸막이·계단)")
	check(only_stairs and on_steps == 0 and upper_loot, "위층은 계단으로만, 계단실은 비움, 위층마다 상자")

	# 계단: 1층에서 3층까지 올라갔다 내려온다. 평면 위치가 끊기지 않고, 화면 높이도 이어진다
	var sim = RaidSim.new(db, "factory", _raid_loadout(), 1, _tower_layout())
	var jump := 0.0
	for up in [true, true, false, false]:
		var f: int = sim.floor_of(sim.player.pos)
		sim.player.pos = Vector2(7.0 if up else 9.0, 10.5 + 24 * f)
		jump = maxf(jump, _take_stairs(sim, up))
		check(sim.floor_of(sim.player.pos) == f + (1 if up else -1) and sim.flat(sim.player.pos).y > 9.0, "%d층에서 계단으로 %s" % [f + 1, "올라감" if up else "내려감"])
		if up:
			check(sim.hud().extract_vec.is_equal_approx(Vector2(20.5, 20.5) - sim.flat(sim.player.pos)), "위층에서도 탈출 방향은 평면 기준")
	check(jump < 0.21, "층이 바뀌어도 평면 위치는 그대로 이어짐")
	sim.player.pos = Vector2(7.0, 10.5 + 48)
	_run(sim, 1.5, {"move": Vector2.UP})
	check(sim.floor_of(sim.player.pos) == 2 and sim.player.pos.y - 48 > 7.0, "맨 위층의 뚫린 층계참 위는 난간이 막음")

	# 층이 다르면 바로 위아래라도 안 보이고, 폭발도 안 닿는다
	sim.player.pos = Vector2(11.5, 9.5)
	sim.enemies = [_idle_enemy(Vector2(11.5, 10.5 + 24), Vector2.UP)]
	sim.enemies[0].id = "target_dummy"
	sim.player.facing = Vector2.DOWN
	sim.loadout.equipment.primary.mods = {"tactical": "mod_fcs"}
	check(not Senses.can_see(sim, sim.enemies[0].pos) and Gunplay.auto_target(sim, 20.0, sim.player.facing) == -1, "바로 위층의 적은 안 보임")
	Throwables.explode(sim, sim.player.pos + Vector2(0.5, 0), db.items.throw_frag["throw"])
	check(sim.enemies[0].hp == 80.0 and sim.player.hp < float(db.rules.player.hp), "폭발은 층을 넘지 않음")

	# 소리는 층을 넘는다: 3층 적이 계단으로 두 층을 내려와 찾는다. 보고 쫓던 적은 계단으로 따라 올라온다
	sim = RaidSim.new(db, "factory", _raid_loadout(), 1, _tower_layout())
	sim.player.pos = Vector2(12.5, 11.5)
	sim.enemies = [_idle_enemy(Vector2(12.5, 7.5 + 48), Vector2.UP)]
	EnemyAI.hear(sim, sim.player.pos)
	check(sim.enemies[0].state == "search" and not sim.enemies[0].path.is_empty(), "위층 적이 아래층 소리를 들음")
	_run(sim, 12.0)
	check(sim.floor_of(sim.enemies[0].pos) == 0, "3층 적이 계단으로 1층까지 내려옴")
	sim = RaidSim.new(db, "factory", _raid_loadout(), 1, _tower_layout())
	sim.diff = sim.diff.duplicate()
	sim.diff.enemy_damage = 0.0
	sim.player.pos = Vector2(7.0, 7.5)
	sim.enemies = [_idle_enemy(Vector2(7.0, 12.5), Vector2.UP)]
	_run(sim, 0.8, {"move": Vector2(0, -0.5)})  # 발소리 없이 걷는다
	_run(sim, 1.0, {"move": Vector2(0.5, 0)})
	check(sim.floor_of(sim.player.pos) == 1 and sim.enemies[0].state != "patrol", "적이 보는 앞에서 2층으로")
	_run(sim, 1.0, {"move": Vector2(0, 0.5)})
	_run(sim, 4.0)
	check(sim.floor_of(sim.enemies[0].pos) == 1 and sim.enemies[0].state == "attack", "쫓던 적이 계단으로 따라옴")

	# 화면: 멀면 지붕이 덮고, 가까우면 위층과 지붕이 통째로 걷히고, 오를 때마다 그 층이 켜진다
	var blocks := RaidBlocks.new()
	blocks.setup(sim.layout)
	var h: Dictionary = blocks._houses[0]
	var shown := func(): return h.layers.map(func(l): return l.visible)
	blocks.update(1.0, Vector2(20, 20), 0, 5.0, {})
	check(shown.call() == [true, true, true, true] and blocks.roofed(Vector2(10, 10)), "먼 건물은 지붕이 안을 가림")
	blocks.update(0.1, Vector2(20, 20), 0, 8.0, {})
	check(h.fades[3] > 0.0 and h.fades[3] < 1.0, "지붕은 서서히 걷힘")
	blocks.update(1.0, Vector2(20, 20), 0, 8.0, {})
	check(shown.call() == [true, false, false, false] and not blocks.roofed(Vector2(10, 10)) and not h.signs[0][0].visible, "가까운 건물은 떨어져 있어도 1층 천장이 모두 걷힘 (이름표는 가까이에서만)")
	blocks.update(1.0, Vector2(10, 15.5), 0, 8.0, {})
	check(h.signs[0][0].visible, "다가가면 이름표가 보임")
	blocks.update(1.0, Vector2(10, 10), 1, 8.0, {})
	check(shown.call() == [true, true, false, false] and h.signs[1].size() == 2 and h.signs[1][0].visible and not h.signs[0][0].visible, "2층에 오르면 2층이 켜짐 (이름표도 2층 것만)")
	blocks.update(1.0, Vector2(10, 10), 2, 8.0, {})
	check(shown.call() == [true, true, true, false], "3층에 오르면 3층이 켜짐")
	blocks.update(1.0, Vector2(10, 15.5), 1, 8.0, {})
	check(shown.call() == [true, true, false, false], "다른 건물 2층에서 창밖으로 보는 옆 건물은 그 층까지 걷힘")
	blocks.update(1.0, Vector2(20, 20), 1, 5.0, {})
	check(shown.call() == [true, true, true, true], "2층에서도 먼 건물은 덮인 그대로")
	var step := func(x: float, tops := [], sec := 1.0) -> Array:  # 건물에서 x미터 떨어져 sec초
		for i in roundi(sec * 20.0):
			blocks.update(0.05, Vector2(15.0 + x, 10), 0, RaidBlocks.NEAR, {}, -1, tops)
		return shown.call()
	check(step.call(8.5) == [true, true, true, true] and step.call(7.5) == [true, false, false, false] and step.call(8.5, [], 3.0) == [true, false, false, false], "8m 안에서 열리고, 9m까지는 열린 채")
	check(step.call(9.5, [], 0.9) == [true, false, false, false] and step.call(9.5, [], 0.5) == [true, true, true, true], "9m 밖으로 나가면 1초 뒤에 닫힘")
	var third := [Vector3(14.9, 10, 2), Vector3(14.9, 10, 1)]
	check(step.call(15.0, third) == [true, true, true, false] and blocks.roofed(Vector2(10, 10)) and not blocks.roofed(Vector2(10, 58)) and blocks.top(Vector2(10, 10), 0) == 2 and blocks.top(Vector2(30, 10), 0) == 0, "겨눈 건물은 멀어도 그 층까지, 아래층은 덮인 그대로")
	check(step.call(-3.0, third) == [true, false, false, false], "내가 들어가 있는 건물은 늘 내 층")
	var half := RaidBlocks.STORY / 2.0
	var smooth := true
	for f in 2:  # 서쪽 줄로 올라 층계참에서 돌아 동쪽 줄로: 높이가 끊기지 않고 한 층 오른다
		var at := [Vector2(7, 10.0), Vector2(7, 7.0), Vector2(7.99, 6.0), Vector2(8.01, 6.0 + 24), Vector2(9, 7.0 + 24), Vector2(9, 9.99 + 24)]
		var want := [0.0, half, half, half, half, half * 2.0]
		for k in at.size():
			smooth = smooth and absf(blocks.height(at[k] + Vector2(0, 24 * f)) - (f * RaidBlocks.STORY + want[k])) < 0.02
	check(smooth and blocks.height(Vector2(7, 8 + 48)) == RaidBlocks.STORY * 2.0, "계단 높이가 층마다 이어짐")
	var show := {}
	for i in 30:
		show["o%d" % i] = Vector4(i, 1, 1, 1.5)
	blocks.update(1.0, Vector2(10, 10), 0, 28.0, show)
	check(blocks.mat.get_shader_parameter("hole_count") == RaidBlocks.MAX_HOLES and blocks._holes.o0.w == 1.5, "컷어웨이 구멍은 16개까지")
	blocks.update(1.0, Vector2(10, 10), 0, 28.0, {})
	check(blocks._holes.is_empty() and blocks.mat.get_shader_parameter("hole_count") == 0, "대상이 없어지면 구멍도 닫힘")
	blocks.free()


## 재질이 있는 엄폐물과 벽 (0.65.0): 관통 등급, 줄어든 피해, 부서짐, 폭발, 길과 시야, 두 맵의 배치
func _test_props_065() -> void:
	var L := _room_layout(24, 24)
	for y in range(9, 12):
		_set_cell(L, 12, y, Grid.COVER)
	_set_cell(L, 12, 14, Grid.COVER)
	_set_cell(L, 12, 17, Grid.COVER)
	L.props = [{"kind": "wood", "rect": Rect2i(12, 9, 1, 3)}, {"kind": "sandbag", "rect": Rect2i(12, 14, 1, 1)}]  # (12, 17)은 콘크리트
	MapGen.line(L.walls, L.size, Vector2i(12, 2), Vector2i.DOWN, 5, Grid.THIN)
	var sim = RaidSim.new(db, "factory", _raid_loadout(), 1, L)
	check(sim.props.size() == 2 and sim.prop_on.size() == 4 and sim.props[0].hp == 450.0, "칸마다 주인, 내구도는 칸 수만큼 %s" % [sim.props])
	sim.enemies = [_idle_enemy(Vector2(16.5, 10.5), Vector2.LEFT)]
	sim.player.pos = Vector2(3.5, 20.5)
	var far := {"damage": 40.0, "range": 60.0, "pellets": 1, "spread_deg": 0.0, "bullet_speed": 60.0, "crit_mult": 1.0}
	var fire := func(y: float, pen: float, dir := Vector2.RIGHT) -> Dictionary:  # 낮게 나는 한 발. 표적이 받은 피해와 생긴 일
		sim.enemies[0].pos = Vector2(16.5 if dir.x > 0.0 else 8.5, y)
		sim.enemies[0].hp = 1000.0
		sim.events.clear()
		sim.bullets = [{"pos": Vector2(8.5 if dir.x > 0.0 else 16.5, y), "alt": 1.2, "slope": 0.0, "lofty": false, "dir": dir, "speed": 60.0, "left": 60.0, "w": far.merged({"penetration": pen}), "by": -1, "from": Vector2(8.5, y), "cover_from": Grid.OVER_COVER}]
		for k in 60:
			Gunplay.update(sim, 1.0 / 30.0)
		var stop: Array = sim.events.filter(func(e): return e.type == "impact")
		return {"hurt": 1000.0 - sim.enemies[0].hp, "pierced": sim.events.filter(func(e): return e.type == "pierce").size(), "on": stop[0].surface if stop else "", "at": stop[0].at if stop else Vector2.ZERO}
	var open: float = fire.call(20.5, 5.0).hurt  # 사이에 아무것도 없을 때
	for dir in [Vector2.RIGHT, Vector2.LEFT]:
		for c in [[10.5, 1.0, 0.0, 0, "wood"], [10.5, 2.0, 0.5, 1, "body"], [10.5, 5.0, 0.5, 1, "body"], [14.5, 9.0, 0.0, 0, "sandbag"], [17.5, 9.0, 0.0, 0, "wall"], [4.5, 1.0, 0.7, 1, "body"], [4.5, 0.0, 0.0, 0, "plaster"]]:
			var got: Dictionary = fire.call(c[0], c[1], dir)
			check(is_equal_approx(got.hurt, open * c[2]) and got.pierced == c[3] and got.on == c[4], "재질 %s, 관통 %s: 피해 %s배, %s %s" % [c[4], c[1], c[2], dir, got])
	check(is_equal_approx(sim.props[0].hp, 450.0 - 40.0 * 6) and is_equal_approx(sim.props[1].hp, 1200.0 - 80.0), "맞은 만큼 내구도가 줄고, 멈춘 총알과 뚫은 총알이 똑같이 상하게 함 %s" % [sim.props])
	check(fire.call(17.5, 9.0).at.x < 12.0 and fire.call(4.5, 0.0).at.x > 11.8, "맞은 자리는 물건의 앞면")

	# 부서짐: 통째로 사라지고 길과 시야가 트인다
	var id: Callable = func(x: int, y: int) -> int: return sim.point_id(Vector2i(x, y))
	check(not sim.astar.has_point(id.call(12, 10)) and Grid.is_wall(L.walls, L.size, Vector2i(12, 10)), "부서지기 전에는 못 지나감")
	sim.events.clear()
	sim.props[0].hp = 30.0
	var last: Dictionary = fire.call(10.5, 5.0)
	check(sim.events.filter(func(e): return e.type == "broken").size() == 1 and last.hurt > 0.0 and sim.props[0].cells.is_empty() and sim.prop_on.size() == 1, "마지막 총알에 통째로 부서지고 그 총알은 지나감")
	check(range(9, 12).all(func(y): return Grid.at(sim.layout.walls, L.size, Vector2i(12, y)) == Grid.OPEN and sim.astar.are_points_connected(id.call(11, y), id.call(12, y)) and sim.astar.are_points_connected(id.call(12, y), id.call(13, y))), "칸이 모두 트이고 좌우로 이어짐")
	check(sim.astar.are_points_connected(id.call(11, 9), id.call(12, 10)) and sim.astar.are_points_connected(id.call(12, 10), id.call(13, 9)) and sim.astar.are_points_connected(id.call(12, 8), id.call(12, 9)), "대각선과 위아래도 이어짐")
	check(not sim.astar.are_points_connected(id.call(12, 13), id.call(11, 14)) or not Grid.is_wall(sim.layout.walls, L.size, Vector2i(12, 14)), "남은 물건의 모서리는 가로지르지 않음")
	check(fire.call(10.5, 1.0).hurt == open and EnemyAI.route(sim, Vector2(10.5, 10.5), Vector2(14.5, 10.5)).size() <= 5, "부서진 자리로 총알과 길이 곧장 지나감")
	# 길은 처음부터 없었던 것과 같다
	var fresh := _room_layout(24, 24)
	_set_cell(fresh, 12, 14, Grid.COVER)
	_set_cell(fresh, 12, 17, Grid.COVER)
	MapGen.line(fresh.walls, fresh.size, Vector2i(12, 2), Vector2i.DOWN, 5, Grid.THIN)
	var other = RaidSim.new(db, "factory", _raid_loadout(), 1, fresh)
	var same := func(a: Object, b: Object) -> bool:
		return a.get_point_count() == b.get_point_count() and Array(a.get_point_ids()).all(func(p):
			var x := Array(a.get_point_connections(p))
			var y := Array(b.get_point_connections(p))
			x.sort()
			y.sort()
			return x == y)
	check(same.call(sim.astar, other.astar), "부서진 뒤의 길은 처음부터 없었던 지도와 같음")

	# 석고 벽: 걷기와 시야에는 벽, 폭발에도 안 무너짐. 폭발은 드러난 물건을 부순다
	check(not Grid.line_of_sight(L.walls, L.size, Vector2(10.5, 4.5), Vector2(14.5, 4.5)) and Grid.walk(L.walls, L.size, 24, Vector2i(11, 4), Vector2i.RIGHT) == Vector2i(11, 4), "석고 벽은 시야와 몸을 막음")
	var frag: Dictionary = db.items.throw_frag["throw"]
	sim.props[1].hp = 100.0
	sim.enemies[0].pos = Vector2(20.5, 20.5)
	Throwables.explode(sim, Vector2(10.5, 14.5), frag, false)
	check(sim.props[1].cells.is_empty() and Grid.side(L.walls, L.size, Vector2i(12, 6), Vector2i.LEFT) == Grid.THIN, "가까운 폭발은 물건을 부수고 석고 벽은 남김")
	var W := _room_layout(24, 24)
	_set_cell(W, 12, 10, Grid.COVER)
	W.props = [{"kind": "wood", "rect": Rect2i(12, 10, 1, 1)}]
	MapGen.line(W.walls, W.size, Vector2i(11, 1), Vector2i.DOWN, 22)
	var shut = RaidSim.new(db, "factory", _raid_loadout(), 1, W)
	Throwables.explode(shut, Vector2(10.5, 10.5), frag, false)
	check(shut.props[0].hp == 150.0, "벽 뒤의 물건은 폭발에 안전함")

	# 두 맵: 같은 모양은 어디서나 같은 재질. 부서져도 못 가는 데가 생기지 않는다
	for map in ["factory", "depot"]:
		var big = RaidSim.new(db, map, _raid_loadout(), 3)
		var kinds := {}
		for p in big.props:
			kinds[p.kind] = kinds.get(p.kind, 0) + 1
			if p.cells.size() != p.rect.get_area():
				check(false, "%s: 물건이 제자리에 다 놓이지 않음 %s" % [map, p])
		check(kinds.get("wood", 0) > 20 and kinds.get("sandbag", 0) >= 5, "%s: 나무와 모래주머니 %s" % [map, kinds])
		if map == "depot":
			var thin := 0
			var size: Vector2i = big.layout.size
			for i in big.layout.walls.size():
				thin += int((big.layout.walls[i] >> 2 & 7) == Grid.THIN) + int((big.layout.walls[i] >> 5 & 7) == Grid.THIN)
			check(thin > 1000 and big.layout.buildings.filter(func(b): return b.get("thin", false)).size() == 9, "보급 기지: 석고 칸막이 %d칸" % thin)
			check(big.layout.buildings.all(func(b): return MapGen.SIDES.all(func(d): return MapGen.face(b.rect, d).all(func(c): return Grid.side(big.layout.walls, size, c, d) != Grid.THIN))), "바깥벽은 석고가 아님")
		var t := Time.get_ticks_usec()
		for i in big.props.size():
			Props.hurt(big, i, 1e9)
		t = Time.get_ticks_usec() - t
		var clean: Dictionary = big.layout.duplicate()
		clean.props = []
		check(same.call(big.astar, RaidSim.new(db, map, _raid_loadout(), 3, clean).astar), "%s: 모두 부순 뒤의 길은 처음부터 없었던 지도와 같음 (%d개, 하나에 %dus)" % [map, big.props.size(), t / big.props.size()])
	var bad: Dictionary = db.duplicate(true)
	bad.props.wood.erase("keep")
	bad.sites.depot.props[0].area = [94.0, 48.0, 40.0, 2.0]
	bad.sites.depot.props[1].kind = "없는 재질"
	var found := DataValidator.validate(bad, func(_s): return true)
	check(found.size() == 3, "잘못된 재질, 자리, 이름을 잡음 %s" % [found])


## 물건에 걸리는 총알 (0.69.0): 모서리나 벽과 나란한 총알도 제자리에 멈춰 있지 않고, 못 뚫는 총알도 부수고 나면 남은 힘으로 지나간다
func _test_stuck_069() -> void:
	var L := _room_layout(24, 860)  # 자리 값이 큰 아래쪽 줄에서만 걸리던 것도 있다 (소수의 한계)
	for c in [Vector2i(10, 840), Vector2i(11, 840), Vector2i(10, 841), Vector2i(11, 841), Vector2i(10, 846)]:
		_set_cell(L, c.x, c.y, Grid.COVER)
	L.props = [{"kind": "wood", "rect": Rect2i(10, 840, 2, 2)}, {"kind": "sandbag", "rect": Rect2i(10, 846, 1, 1)}]
	MapGen.line(L.walls, L.size, Vector2i(10, 842), Vector2i.RIGHT, 8, Grid.THIN)  # 나무에 붙은 석고 벽
	var sim = RaidSim.new(db, "factory", _raid_loadout(), 1, L)
	sim.enemies = [_idle_enemy(Vector2(20.5, 850.5), Vector2.LEFT)]
	sim.player.pos = Vector2(3.5, 850.5)
	var fly := func(from: Vector2, dir: Vector2, pen: float) -> bool:  # 낮게 난 총알이 2초 안에 사라지는지
		sim.events.clear()
		sim.bullets = [{"pos": from, "alt": 1.2, "slope": 0.0, "lofty": false, "dir": dir, "speed": 60.0, "left": 60.0, "by": -1, "from": from, "cover_from": 0.0,
			"w": {"damage": 40.0, "range": 60.0, "penetration": pen, "crit_mult": 1.0}}]
		for k in 60:
			Gunplay.update(sim, 1.0 / 30.0)
		return sim.bullets.is_empty()
	for p in sim.props:
		p.hp = 1e9
	var stuck := 0
	for k in 360:
		var dir := Vector2.from_angle(deg_to_rad(k + 0.5))
		for corner in [Vector2(10, 840), Vector2(12, 840), Vector2(10, 842), Vector2(12, 842)]:
			for off in [-0.003, 0.0, 0.003]:
				stuck += int(not fly.call(corner + dir.orthogonal() * off - dir * 1.5, dir, 5.0))
	check(stuck == 0, "물건의 모서리를 스친 총알이 제자리에 걸림 %d" % stuck)
	stuck = 0
	for k in 200:
		var dir := Vector2(1.0, (k - 100) * 0.0003).normalized()
		stuck += int(not fly.call(Vector2(15.0, 842.0) - dir * 2.5, dir, 5.0)) + int(not fly.call(Vector2(15.0, 842.0) + dir * 4.5, -dir, 5.0))
	check(stuck == 0, "석고 벽과 나란한 총알이 제자리에 걸림 %d" % stuck)
	# 관통이 모자란 총알: 부수는 데 쓰고 남은 힘만큼
	var hurt := func(y: float) -> float:
		sim.enemies[0].pos = Vector2(14.5, y)
		sim.enemies[0].hp = 1000.0
		check(fly.call(Vector2(5.5, y), Vector2.RIGHT, 1.0), "총알이 사라짐")
		return 1000.0 - sim.enemies[0].hp
	var open: float = hurt.call(850.5)
	for c in [[0, 840.5, 50.0, 0.0], [0, 840.5, 10.0, 0.75], [1, 846.5, 50.0, 0.0], [1, 846.5, 30.0, 0.25]]:  # 물건, 줄, 남은 내구도, 지나간 피해
		sim.props[c[0]].hp = c[2]
		var got: float = hurt.call(c[1])
		check(is_equal_approx(got, open * c[3]) and sim.props[c[0]].cells.is_empty() == (c[3] > 0.0), "내구도 %s에 40을 쏘면 %s배가 지나감: %s" % [c[2], c[3], got / open])


## 재질의 화면 (0.65.0): 물건은 하나씩 상하고 사라지고, 석고 벽은 무늬와 총알구멍이 있다
func _test_lighting_066() -> void:
	# 지도: x=12의 벽에 (12, 10)의 문. 등은 왼쪽 방의 (9, 10)과 오른쪽 방의 (20, 4)
	var rules: Dictionary = db.rules.light.merged({"working": 1.0, "r": {"street": 9.0}}, true)
	var make := func(cond: Dictionary, kit := _raid_loadout()):
		var L := _room_layout(28, 21)
		MapGen.line(L.walls, L.size, Vector2i(12, 1), Vector2i.DOWN, 19, Grid.WALL)
		Grid.put_side(L.walls, L.size, Vector2i(12, 10), Vector2i.LEFT, Grid.DOOR)
		L.doors = [{"cell": Vector2i(12, 10), "dir": Vector2i.LEFT, "key": "", "open": false}]
		L.buildings = []
		L.rows = 21
		L.lamps = []
		var rng := RandomNumberGenerator.new()
		for c in [Vector2i(9, 10), Vector2i(20, 4)]:
			LampPlan._add(L.lamps, L, {"cell": c, "twin": c, "dir": Vector2i.ZERO, "kind": "street", "face": Vector2.ZERO, "foot": Vector2(c) + Vector2(0.5, 0.5), "row": 0, "layers": [0]}, rules, rng)
		var s = RaidSim.new(db, "factory", kit, 1, L, {}, cond)
		s.enemies = []
		return s
	var sim = make.call(db.conditions.night)
	var at := func(x: int, y: int) -> float: return Lighting.at(sim, Vector2(x + 0.5, y + 0.5))
	check(at.call(9, 10) == 1.0 and at.call(9, 12) == 1.0 and at.call(9, 15) > at.call(9, 17) and at.call(9, 17) > 0.0 and at.call(2, 3) == 0.0, "등 가까이는 다 밝고 멀수록 어두움")
	check(at.call(12, 10) == 0.0 and at.call(13, 10) == 0.0, "벽과 닫힌 문은 빛을 막음")
	Interact.set_door(sim, sim.doors[0], true)
	check(at.call(13, 10) > 0.5 and at.call(13, 10) > at.call(13, 13) and sim.events.any(func(e): return e.type == "light" and e.layer == 0), "문을 열면 새어 나오고 문 옆으로는 덜 퍼짐 %s %s" % [at.call(13, 10), at.call(13, 13)])
	Interact.set_door(sim, sim.doors[0], false)
	check(at.call(13, 10) == 0.0 and at.call(9, 10) == 1.0 and at.call(20, 4) == 1.0, "닫으면 다시 어두움")
	check(make.call(db.conditions.day).glow[0].count(0) == 28 * 21, "낮에는 땅 위의 등이 꺼져 있음")

	# 보이는 거리는 보이는 쪽이 선 자리의 밝기로 정해진다 (오른쪽 방은 (20, 4) 둘레만 밝다)
	sim.player.pos = Vector2(20.5, 19.5)
	sim.player.facing = Vector2.UP
	var full: float = sim.rules.vision.range
	check(Senses.can_see(sim, Vector2(20.5, 4.5)) and 15.0 > full * float(db.conditions.night.vision), "어둠 속에서도 등 아래의 적은 멀리 보임")
	check(is_equal_approx(Senses.reach(sim, Vector2(20.5, 4.5)), full) and is_equal_approx(Senses.reach(sim, Vector2(20.5, 18.5)), full * float(db.conditions.night.vision)), "밝은 자리와 어두운 자리가 보이는 거리")
	check(is_equal_approx(Senses.hide_mult(sim), float(db.conditions.night.enemy_vision)), "어두운 자리에 서면 적이 나를 늦게 알아봄")
	sim.player.pos = Vector2(20.5, 4.5)
	check(Senses.hide_mult(sim) == 1.0, "등 아래에 서면 낮처럼 들킴")
	var fog: Dictionary = Weather.condition(db, {"hour": 23, "weather": "fog"})
	check(Lighting.seen(make.call(fog), Vector2(20.5, 4.5), "vision") == float(fog.clear_vision) and fog.clear_vision < 1.0 and fog.vision < fog.clear_vision, "안개 낀 밤: 등 아래도 안개만큼만 %s" % [fog])

	# 어둠 속의 적이 쏘면 총구 불빛에 드러난다
	sim = make.call(db.conditions.night)
	sim.player.pos = Vector2(20.5, 3.5)
	sim.player.facing = Vector2.DOWN
	sim.enemies = [_idle_enemy(Vector2(20.5, 19.5), Vector2.UP)]
	sim.tick(1.0 / 30.0, {})
	check(not sim.enemies[0].seen, "어둠 속의 적은 안 보임")
	for i in 150:
		sim.player.hp = 200.0
		sim.tick(1.0 / 30.0, {})
		if sim.events.any(func(e): return e.type == "shot" and e.by == 0):
			break
	check(sim.enemies[0].flare_t > 0.9 * float(rules.flare_sec), "쏘면 총구 불빛이 남음")
	sim.enemies = [_idle_enemy(Vector2(20.5, 19.5), Vector2.DOWN)]
	sim.enemies[0].flare_t = 0.5
	sim.tick(1.0 / 30.0, {})
	check(sim.enemies[0].seen, "방금 쏜 적은 어둠 속에서도 보임")
	_run(sim, 0.6)
	check(not sim.enemies[0].seen, "잠시 뒤 다시 안 보임")

	# 등은 쏘아 깨거나 폭발로 깨진다
	for from in [Vector2(14.5, 4.3), Vector2(15.1, 4.6), Vector2(15.9, 4.5)]:
		sim = make.call(db.conditions.night)
		sim.player.pos = Vector2(14.5, 10.5)
		sim.enemies = [_idle_enemy(Vector2(20.5, 10.5), Vector2.RIGHT)]
		sim.bullets = [{"pos": from, "alt": 1.2, "slope": 0.0, "lofty": false, "dir": Vector2.RIGHT, "speed": 60.0, "left": 30.0, "w": db.items.rifle_t3.weapon.merged({"pellets": 1}), "by": -1, "from": from, "cover_from": Grid.OVER_COVER - 1.0}]
		for i in 20:
			Gunplay.update(sim, 1.0 / 30.0)
		check(sim.lamps[1].broken and not sim.lamps[0].broken and Lighting.at(sim, Vector2(20.5, 4.5)) == 0.0 and sim.events.any(func(e): return e.type == "lamp" and e.index == 1) and sim.enemies[0].state != "patrol", "스친 등이 깨지고 그 소리를 적이 들음 %s" % from)
	sim = make.call(db.conditions.night)
	Lighting.blast(sim, Vector2(14.5, 10.5), 9.0)
	check(sim.lamps[1].broken and not sim.lamps[0].broken, "폭발은 벽 너머의 등을 깨지 않음")

	# 손전등: 어두운 자리도 멀리 보이지만 낮처럼 들킨다
	sim = make.call(db.conditions.night, _with_gun("pistol_p12", "ammo_9mm", {"tactical": "mod_light"}))
	sim.player.pos = Vector2(26.5, 19.5)
	check(is_equal_approx(Senses.reach(sim, Vector2(13.5, 19.5)), full * float(db.items.mod_light.mod.light)) and Senses.hide_mult(sim) == 1.0, "손전등 %s" % Senses.reach(sim, Vector2(13.5, 19.5)))


## 실제 지도의 등과 차단기
func _test_lamps_066() -> void:
	for id in ["factory", "depot"]:
		var sim = RaidSim.new(db, id, _raid_loadout(), 7, {}, {}, db.conditions.day)
		var same = RaidSim.new(db, id, _raid_loadout(), 7, {}, {}, db.conditions.day)
		check(sim.lamps.map(func(l): return [l.cell, l.broken]) == same.lamps.map(func(l): return [l.cell, l.broken]), "%s: 같은 시드면 같은 등" % id)
		var size: Vector2i = sim.layout.size
		var loose: Array = sim.lamps.filter(func(l): return Grid.at(sim.layout.walls, size, l.cell) != Grid.OPEN if l.dir == Vector2i.ZERO else [l.cell, l.twin].any(func(c): return Grid.at(sim.layout.walls, size, c) == Grid.WALL or not Grid.side(sim.layout.walls, size, c, l.dir) in [Grid.WALL, Grid.THIN]))
		check(loose.is_empty(), "%s: 기둥은 빈 칸에, 벽등은 벽에 %s" % [id, loose.slice(0, 3)])
		var broken: float = float(sim.lamps.filter(func(l): return l.broken).size()) / sim.lamps.size()
		check(absf(1.0 - broken - float(db.rules.light.working)) < 0.1, "%s: 켜지는 등의 비율 %s" % [id, 1.0 - broken])
		var tall: int = sim.under_row / sim.rows
		check(range(tall).all(func(f): return sim.glow[f].count(0) == sim.glow[f].size()) and range(tall, sim.glow.size()).all(func(f): return sim.glow[f].count(0) < sim.glow[f].size()), "%s: 낮에는 지하의 등만 켜져 있음" % id)
		check(sim.breakers.size() == sim.glow.size() - tall and range(sim.breakers.size()).all(func(i): return sim.floor_of(sim.breakers[i].pos) == -1 - i and Grid.at(sim.layout.walls, size, sim.breakers[i].cell) == Grid.OPEN), "%s: 지하 층마다 차단기 하나" % id)

		# 차단기: 그 층만 꺼지고, 가까운 적이 확인하러 와서 다시 올린다
		var b: Dictionary = sim.breakers[0]
		var layer: int = b.cell.y / sim.rows
		var was: Array = sim.glow.duplicate(true)
		sim.player.pos = b.pos
		sim.enemies = [_idle_enemy(b.pos + Vector2(0, 2.0), Vector2.DOWN)]
		sim.enemies[0].state = "attack"  # 싸우는 적은 올리러 오지 않는다
		check(is_equal_approx(Senses._unlit(sim), float(db.rules.vision.range) * float(db.rules.light.under.vision)), "지하의 어두운 자리는 시간과 상관없이 어두움")
		check(Interact.target(sim).breaker == 0 and sim.hud().interact_label == "전원 내리기", "%s: 상호작용 %s" % [id, Interact.target(sim)])
		sim.enemies = []
		sim.tick(1.0 / 30.0, {"interact": true})
		sim.tick(1.0 / 30.0, {"interact": true})
		check(not b.on and sim.hud().interact_label == "전원 올리기", "버튼을 누르고 있어도 한 번만 내려감")
		check(range(sim.glow.size()).all(func(f): return sim.glow[f] == was[f] if f != layer else sim.glow[f].count(0) == sim.glow[f].size()), "%s: 그 층만 꺼짐" % id)
		sim.tick(1.0 / 30.0, {})
		sim.tick(1.0 / 30.0, {"interact": true})
		check(b.on and sim.glow == was, "%s: 올리면 그대로 돌아옴" % id)
		sim.player.pos = sim.center(sim.layout.spawn)
		var spot: Array = [Vector2(0, 3), Vector2(2, 2), Vector2(-2, 2), Vector2(0, 2), Vector2(1, 1)].map(func(o): return b.pos + o).filter(func(q): return Grid.line_of_sight(sim.layout.walls, size, q, b.pos) and Grid.at(sim.layout.walls, size, Grid.cell_of(q)) == Grid.OPEN)
		sim.enemies = [_idle_enemy(spot[0], Vector2.DOWN)]
		Lighting.flip(sim, 0)
		check(sim.enemies[0].state != "patrol", "%s: 꺼지면 가까운 적이 확인하러 감 %s" % [id, sim.enemies[0].state])
		_run(sim, 6.0)
		check(b.on and sim.glow == was, "%s: 적이 다시 올림" % id)


## 등의 배치 규칙: 벽마다 좌우 대칭, 같은 평면의 층은 같은 배열, 담은 같은 간격, 관문은 양쪽
func _test_lamp_plan_067() -> void:
	for id in ["factory", "depot"]:
		var sim = RaidSim.new(db, id, _raid_loadout(), 11, {}, {}, db.conditions.night)
		var L: Dictionary = sim.layout
		var on := {}  # [칸, 벽 쪽] -> 등
		for l in sim.lamps:
			for c in [l.cell, l.twin]:
				on[[c, l.dir]] = l
		check(sim.lamps.all(func(l): return db.rules.light.r.has(l.kind) and RaidFx.GLOW.has(l.kind) and l.r == float(db.rules.light.r[l.kind])), "%s: 종류마다 밝히는 거리와 색" % id)
		var skew := []
		var empty := 0
		var zones: Array = MapGen.zones(L)
		for z in zones:
			var cells := {}
			for r in z.parts:
				for i in r.get_area():
					cells[r.position + Vector2i(i % r.size.x, i / r.size.x)] = true
			for r in z.cut:
				for i in r.get_area():
					cells.erase(r.position + Vector2i(i % r.size.x, i / r.size.x))
			var n := 0
			for dir in MapGen.SIDES:
				for w in LampPlan.runs(cells, dir):
					var at := {}
					for k in w.size:
						var l = on.get([w.at + w.along * k + Vector2i(0, z.row * L.rows), dir])
						if l != null:
							at[snappedf(absf((l.pos - Vector2(w.at) - Vector2(0, z.row * L.rows)).dot(Vector2(w.along))), 0.5)] = true
					n += at.size()
					if at.keys().any(func(q): return not at.has(w.size - q)):
						skew.append([z.kind, z.row, w, at.keys()])
			empty += int(n == 0 and cells.size() >= 12)
		check(skew.is_empty(), "%s: 등은 벽의 가운데를 두고 대칭 %s" % [id, skew.slice(0, 2)])
		check(empty <= zones.size() / 20, "%s: 등이 없는 구역 %d/%d" % [id, empty, zones.size()])
		check(sim.lamps.all(func(l): return l.dir == Vector2i.ZERO or not L.buildings.any(func(b): return l.row < sim.under_row / sim.rows and MapGen.in_well(b, Vector2i(l.cell.x, l.cell.y % sim.rows)))), "%s: 계단실에는 없음" % id)
		if id == "depot":
			var hq: Dictionary = L.buildings.filter(func(b): return b.name == "기지 본부")[0]
			var floors: Array = range(1, 5).map(func(f): return sim.lamps.filter(func(l): return l.row == f and l.dir != Vector2i.ZERO and hq.rect.has_point(Vector2i(l.cell.x, l.cell.y % sim.rows))).map(func(l): return [l.kind, Vector2i(l.cell.x, l.cell.y % sim.rows), l.dir]))
			check(floors[0].size() > 10 and floors.all(func(o): return o == floors[0]), "평면이 같은 층은 등도 같은 자리 %s" % [floors.map(func(o): return o.size())])
			var kinds := {}
			for l in sim.lamps:
				kinds[l.kind] = kinds.get(l.kind, 0) + 1
			check(kinds.size() == RaidFx.GLOW.size() and kinds.gate == 8, "광원 일곱 가지, 관문 넷의 양쪽 %s" % kinds)
			check(sim.lamps.all(func(l): return l.kind != "gate" or not l.broken), "관문의 등은 처음부터 깨져 있지 않음")
			var long: Array = L.scenery.ways.filter(func(w): return w.kind == "fence").map(func(w): return w.line)[0]
			var row: Array = sim.lamps.filter(func(l): return l.kind == "fence" and Geometry2D.get_closest_point_to_segment(l.pos, long[0], long[1]).distance_to(l.pos) < 3.0)
			row.sort_custom(func(a, b): return a.pos.x < b.pos.x)
			var gaps: Array = range(row.size() - 1).map(func(i): return row[i].pos.distance_to(row[i + 1].pos))
			check(row.size() >= 14 and gaps.max() - gaps.min() < 2.5 and absf(gaps[0] - float(db.rules.light.gap.fence)) < 2.0, "담의 경계등은 같은 간격 %s" % [gaps])
			check(row.all(func(l):
				return Geometry2D.get_closest_point_to_segment(l.foot, long[0], long[1]).y < l.foot.y and l.pos.y < Geometry2D.get_closest_point_to_segment(l.pos, long[0], long[1]).y and l.face.y < -0.9 and not Grid.line_of_sight(L.walls, L.size, l.foot, l.pos)), "경계등의 기둥은 담 안쪽, 등은 담 바깥")
			check(row.all(func(l): return not l.cells.has(Grid.cell_of(l.foot).y * L.size.x + Grid.cell_of(l.foot).x)), "경계등은 담 안쪽을 비추지 않음")
			var i: int = sim.lamps.find(row.filter(func(l): return not l.broken)[0])
			Lighting.graze(sim, sim.lamps[i].foot + Vector2(-0.5, 0), sim.lamps[i].foot + Vector2(0.5, 0), true)
			check(sim.lamps[i].broken, "경계등은 담 안쪽에서 기둥을 쏴도 깨짐")
		else:
			check(sim.lamps.all(func(l): return l.kind != "fence" or l.face.dot(Vector2(L.size.x, sim.rows) / 2.0 - l.pos) > 0.0), "담 밖이 없는 지도의 경계등은 안을 비춤")
	var w := {"at": Vector2i(5, 5), "along": Vector2i.RIGHT, "size": 12, "deep": 6}
	var M := _room_layout(28, 21)
	M.merge({"rows": 21, "under": {}})
	MapGen.line(M.walls, M.size, Vector2i(5, 5), Vector2i.RIGHT, 12, Grid.WALL)
	var at := func() -> Array: return LampPlan.spots(M, 0, w, Vector2i.UP, 8.0).map(func(p): return p.map(func(s): return (s[0].x + s[1].x) / 2.0 - 4.5))
	check(at.call() == [[3.0, 9.0]], "12m 벽에는 둘 %s" % [at.call()])
	Grid.put_side(M.walls, M.size, Vector2i(7, 5), Vector2i.UP, Grid.WINDOW)
	check(at.call() == [[3.5, 8.5]], "한쪽이 창에 걸리면 짝이 함께 비킴 %s" % [at.call()])


## 시간대와 날씨마다의 하늘. 새벽·낮·저녁의 맑은 날에만 그림자, 흐리면 안개, 밤과 지하는 군청
func _test_sky_068() -> void:
	var sky := RaidSky.new()
	sky.setup(false)
	var seen := {}
	for hour in [6, 12, 19, 23]:
		for w in ["clear", "rain", "fog"]:
			var c := Weather.condition(db, {"hour": hour, "weather": w})
			sky.level = -1.0
			check(sky.change(c, c.light, false) and not sky.change(c, c.light, false), "%s: 바뀔 때만 다시 맞춤" % c.name)
			check(sky.sun.shadow_enabled == (hour != 23 and w == "clear"), "%s: 그림자 %s" % [c.name, sky.sun.shadow_enabled])
			check(sky.env.fog_enabled == (w != "clear" or hour in [6, 19]) and sky.env.fog_density <= 1.0, "%s: 안개 %.2f" % [c.name, sky.env.fog_density])
			check((sky.night > 0.0) == (hour != 12) and sky.gloom == (1.0 if hour == 23 else 0.0), "%s: 등불 %.1f, 군청 %.1f" % [c.name, sky.night, sky.gloom])
			seen[[sky.sun.light_color, sky.sun.light_energy, sky.env.ambient_light_color, sky.env.fog_density]] = true
			check(sky.change(c, float(db.rules.light.under.light), true) and not sky.sun.shadow_enabled and not sky.env.fog_enabled and sky.gloom == 1.0, "%s: 지하에는 해도 안개도 없음" % c.name)
	check(seen.size() == 12, "시간대와 날씨 열둘이 저마다 다름 %d" % seen.size())
	sky.free()
	sky = RaidSky.new()
	sky.setup(true)
	var day := Weather.condition(db, {"hour": 12, "weather": "clear"})
	sky.change(day, day.light, false)
	check(not sky.sun.shadow_enabled and sky.sun.light_energy > RaidSky.BANDS.day.sun, "저사양 모드: 그림자 없이 해만 세게")
	sky.free()
	check(db.conditions.values().all(func(k): return not k.has("from") or k.id == "night" or RaidSky.BANDS.has(k.id)) and RaidSky.BANDS.keys().all(func(k): return RaidFx.SUN.has(k) and RaidFx.SHADE.has(k) and RaidFx.AWAY.has(k)), "밤이 아닌 시간대마다 해와 색이 있음")
	var view := Raid.new()
	root.add_child(view)
	view.start(db, "factory", _raid_loadout(), load("res://skins/player.png"), 5, {}, {}, day)
	var b: Dictionary = view.sim.layout.buildings[0]
	view.sim.player.pos = Vector2(b.rect.get_center()) + Vector2(0.5, 0.5)
	for i in 40:
		view._process(1.0 / 30.0)
	var h: Dictionary = view._blocks._houses[0]
	var box := func(c): return AABB(c.position - c.scale / 2.0, c.scale)
	var cap: AABB = box.call(h.caps[1])
	check(h.fades[-1] == 1.0 and not h.layers[-1].visible and h.caps[1].visible and not h.caps[0].visible and h.caps[1].cast_shadow == GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY, "지붕을 걷으면 상자가 대신 해를 가림")
	check(h.layers.map(func(l): return l.cast_shadow == GeometryInstance3D.SHADOW_CASTING_SETTING_ON) == range(h.layers.size()).map(func(f): return f == 0), "내가 있는 층만 제 그림자를 드리움")
	check(is_equal_approx(cap.position.y, Grid.STORY) and is_equal_approx(cap.end.y, (h.layers.size() - 1) * Grid.STORY + 0.2) and is_equal_approx(cap.position.x, b.rect.position.x) and is_equal_approx(cap.end.z, b.rect.end.y), "상자는 걷힌 층들의 자리 %s" % cap)
	var shut: Dictionary = view._blocks._houses.filter(func(o): return not o.open)[0]
	check(shut.cut == shut.layers.size() and shut.layers[-1].cast_shadow == GeometryInstance3D.SHADOW_CASTING_SETTING_ON and not shut.caps[1].visible and is_equal_approx(box.call(shut.caps[0]).end.y, (shut.layers.size() - 1) * Grid.STORY - 0.1), "닫힌 건물은 지붕과 그 아래 상자가 가림")
	view.queue_free()


## 등불 지도: 층 전체를 조각으로 나눠 한 번만 그리고, 달라진 둘레만 다시 그린다
func _test_light_map_068() -> void:
	var code: String = load("res://scenes/raid/lamp_map.gdshader").code
	check(code.contains("const int MAX = %d;" % RaidLight.MOST) and code.contains("vec4 spots[%d]" % RaidLight.MOST), "셰이더가 받는 등의 수가 같음")
	var shut := range(8).filter(func(k): return not Lighting.PASS[k])
	check(code.contains("return " + " || ".join(shut.map(func(k): return "kind == %d" % k)) + ";"), "빛을 막는 경계가 규칙과 같음 %s" % [shut])
	var view := Raid.new()
	root.add_child(view)
	view.start(db, "depot", _raid_loadout(), load("res://skins/player.png"), 5, {}, {}, db.conditions.night)
	view.set_physics_process(false)
	var sim = view.sim
	sim.enemies.map(func(e): e.hp = 0.0)
	var drawn: PackedByteArray = RaidLight.plan(sim).get_data()
	for g in RaidBlocks.racks(sim.layout):
		var r: Rect2i = g.rect
		for i in r.get_area():
			var k: int = (r.position.y + i / r.size.x) * sim.layout.size.x + r.position.x + i % r.size.x
			drawn[k] = sim.layout.walls[k]
	check(drawn == sim.layout.walls, "벽 칸 그림은 선반의 표시를 빼면 격자 그대로")
	var step := func(n: int):
		for i in n:
			view._process(1.0 / 30.0)
	var of := func(r: int): return view._lights.filter(func(l): return l.row == r)
	step.call(1)
	var land = of.call(0)[0]
	var first: int = land._done.size()
	step.call(40)
	var whole: Dictionary = land._done.duplicate()
	check(first == RaidLight.QUICK and whole.size() > first and whole.keys().all(func(t): return not Rect2(Vector2(t) * RaidLight.TILE, Vector2.ONE * RaidLight.TILE).grow(RaidLight.AHEAD * 1.5).has_point(sim.player.pos) == false), "가까운 조각부터 %d개, 다 그리면 %d개" % [first, whole.size()])
	step.call(3)
	check(land._done == whole and land._view.render_target_update_mode != SubViewport.UPDATE_ALWAYS, "다 그리면 더 그리지 않음")
	for f in sim.layout.size.y / sim.rows:
		land._turn(f)
		var most: int = land._near.values().reduce(func(m, l): return maxi(m, l.size()), 0)
		check(most <= RaidLight.MOST, "%d층: 한 조각에 닿는 등 %d" % [f, most])
	land._turn(0)
	step.call(41)
	var home: Dictionary = sim.layout.buildings.filter(func(o): return o.rect.has_point(Vector2i(150, 110)))[0]
	sim.player.pos = Vector2(150.5, 110.5 + sim.rows)
	step.call(41)
	check(of.call(0) == [land] and land._halo.visible and of.call(1).size() == 1 and of.call(1)[0]._halo.visible, "2층에 오르면 2층과 땅을 함께 보임")
	var lamp: int = range(sim.lamps.size()).filter(func(i): return sim.lamps[i].row == 1 and not sim.lamps[i].broken and sim.lamps[i].head.distance_to(sim.player.pos) < 30.0)[0]
	var l: Dictionary = sim.lamps[lamp]
	var up = of.call(1)[0]
	var was: Array = up._done.keys()
	var bulbs: int = up._bulbs.size()
	sim.events.clear()
	var at: Vector2 = l.get("foot", l.pos)
	Lighting.graze(sim, at + Vector2(-0.3, -0.3), at + Vector2(0.3, 0.3), true)
	var told: Array = sim.events.filter(func(e): return e.type == "light")
	check(l.broken and told.size() == 1 and told[0].layer == 1, "등이 깨지면 그 층을 알림 %s" % [told])
	up.change(1, told[0].area)
	var gone: Array = was.filter(func(t): return not up._done.has(t))
	check(not gone.is_empty() and gone.size() < was.size() and gone.all(func(t): return told[0].area.intersects(Rect2(t * RaidLight.TILE, Vector2.ONE * RaidLight.TILE))), "그 둘레만 다시 그림 %d/%d" % [gone.size(), was.size()])
	step.call(1)
	var mat: ShaderMaterial = view._blocks.mat
	var spots: Array = Array(mat.get_shader_parameter("bulbs")).slice(0, mat.get_shader_parameter("bulb_count"))
	var eye := Vector2(view._focus.x + view._lead.x, view._focus.z + view._lead.y)
	var away := spots.map(func(s): return Vector2(s.x, s.z).distance_to(eye))
	var all: Array = (up._bulbs + land._bulbs).map(func(b): return Vector2(b[0].x, b[0].z).distance_to(eye))
	all.sort()
	check(up._bulbs.size() == bulbs - 1, "깨진 등은 바닥에 비치지 않음 %d -> %d" % [bulbs, up._bulbs.size()])
	check(not spots.is_empty() and spots.size() == mini(all.filter(func(d): return d < RaidLight.REACH).size(), RaidLight.GLINTS) and range(away.size()).all(func(i): return is_equal_approx(away[i], all[i])) and spots[0].w == 1.0, "가까운 등부터 바닥에 비침 %s" % [away])
	check(load("res://scenes/raid/cutaway.gdshader").code.count("[%d];" % RaidLight.GLINTS) == 2, "셰이더가 받는 비치는 등의 수가 같음")
	var tops := view._roofs()
	var c: Vector2i = home.rect.get_center()
	check(tops.get_pixel(c.x, c.y).r8 == MapGen.covered(home) + home.floors * 16 and tops.get_pixel(118, 152).r8 == 0, "칸마다 그 위의 건물")
	view.free()


## 화면은 앞 tick과 지금 tick의 사이를 그린다: 프레임이 tick과 어긋나도 걸음이 고르다
func _test_between_068() -> void:
	var view := Raid.new()
	root.add_child(view)
	view.start(db, "factory", _raid_loadout(), load("res://skins/player.png"), 5, {}, {}, {})
	view.set_physics_process(false)
	var sim = view.sim
	sim.enemies.map(func(e): e.hp = 0.0)
	var me: Dictionary = sim.player
	var from: Vector2 = me.pos
	sim.tick(1.0 / 60.0, {"move": Vector2.RIGHT})
	check(me.was == from and me.pos != from, "앞 tick의 자리를 남김")
	view._part = 0.25
	check(view._between(me).is_equal_approx(from.lerp(me.pos, 0.25)), "그 사이의 자리")
	view._process(1.0 / 60.0)
	check(view._part == 1.0 and view._player.position.is_equal_approx(view._at(me.pos)), "tick이 멈춰 있으면 마지막 자리")
	view._part = 0.5
	me.pos += Vector2(0, 30)
	check(view._between(me) == me.pos, "층을 옮기거나 멀리 가면 바로")
	view.free()


func _test_lighting_screen_066() -> void:
	var view := Raid.new()
	root.add_child(view)
	view.start(db, "depot", _with_gun("pistol_p12", "ammo_9mm"), load("res://skins/player.png"), 5, {}, {}, db.conditions.day)
	view.set_physics_process(false)
	var sim = view.sim
	sim.enemies.map(func(e): e.hp = 0.0)
	var blocks = view._blocks
	check(blocks._lamps.size() == sim.lamps.size() + sim.breakers.size(), "등과 차단기마다 블록 %d" % blocks._lamps.size())
	var off: Array = sim.lamps.filter(func(l):
		var box: Transform3D = blocks._lamp(l)[0][0]
		return Vector2(box.origin.x, box.origin.z).distance_to(sim.flat(l.head)) > 0.6 or floori(box.origin.y / Grid.STORY) != sim.floor_of(l.pos) + int(l.dir == Vector2i.ZERO))
	check(off.is_empty(), "등은 제 층 제자리에 그려짐 %s" % [off.slice(0, 2)])
	check(sim.lamps.all(func(l): return blocks._lamps[sim.lamps.find(l)][2] == blocks._lamp(l).filter(func(q): return q.size() > 2).size()) and sim.lamps.filter(func(l): return l.kind == "gate").all(func(l): return blocks._lamp(l).slice(0, 4).all(func(q): return q.size() > 2)), "관문의 투광등은 등이 넷, 나머지는 하나")
	check(view._glow.get_layers() == sim.glow.size() and view._glow.get_width() == sim.layout.size.x and view._glow.get_height() == sim.rows, "밝기는 층마다 한 장")
	view._physics_process(1.0 / 30.0)
	view._process(1.0 / 30.0)
	check(view._sky.level == 1.0 and view._sky.night == 0.0 and view._paint(sim.player.pos) == Color.WHITE, "낮의 땅 위는 밝음")
	var b: Dictionary = sim.breakers[0]
	sim.player.pos = b.pos
	view._physics_process(1.0 / 30.0)
	view._process(1.0 / 30.0)
	check(is_equal_approx(view._sky.level, float(db.rules.light.under.light)) and is_equal_approx(view._sky.sun.light_energy, view._sky.level), "지하로 내려가면 어두워짐")
	var mine = view._lights.filter(func(l): return l.row == b.cell.y / sim.rows)[0]
	var near: Array = mine._near.values().reduce(func(all, l): return all + l, [])
	check(not near.is_empty() and near.all(func(a): return int(a[1].y) / sim.rows == mine.row), "내 층의 등만 그림 %d" % near.size())
	check(view._lights.all(func(l): return l._halo.visible == is_same(l, mine)), "지하에서는 땅의 등을 그리지 않음")
	var lit: Color = view._paint(b.pos)
	check(lit.r > Raid.BRIGHTER.r and lit.g > Raid.BRIGHTER.g, "등불 아래의 캐릭터는 밝음 %s" % lit)
	check(view._soft.get_shader_parameter("layer") == float(b.cell.y / sim.rows) and view._soft.get_shader_parameter("dark") < 10.0, "시야 그림자도 밝기를 따름")
	Lighting.flip(sim, 0)
	view._physics_process(1.0 / 30.0)
	view._process(1.0 / 30.0)
	check(view._paint(b.pos).is_equal_approx(Raid.BRIGHTER) and not near.any(func(a): return a[3] >= 0 and mine._on(a)), "차단기를 내리면 캐릭터도 어두움 %s" % view._paint(b.pos))
	view.free()


## 0.69: 상자를 조합한 모양이 규격에 맞는지, 낮에 지하에서 올라오면 지하의 등이 꺼지는지
func _test_shapes_069() -> void:
	var tall := {"frame": [Vector3(2.2, 1.2, 0.6), 60], "crate": [Vector3(1.0, 1.0, 1.0), 150], "bench": [Vector3(1.0, 1.0, 1.0), 150], "rack": [Vector3(1.0, 1.9, 1.0), 300]}  # 들어갈 크기 (m), 삼각형
	for id in db.furniture.keys().filter(func(k): return not tall.has(k)):
		tall[id] = [Vector3(int(db.furniture[id].long), 1.9 if db.furniture[id].has("tall") else 1.2, 1.0), 200]
	tall.curtain = [Vector3(2.2, 1.4, 0.3), 60]
	for id in ["desk", "sink", "stove"]:  # 벽에 걸린 것이 딸렸다
		tall[id][0].y = 1.9
	check(Shapes.SHAPES.size() == tall.size() and Shapes.SHAPES.has_all(tall.keys()), "모양마다 규격이 있음 %s" % [Shapes.SHAPES.keys().filter(func(k): return not tall.has(k))])
	for shape in tall:
		var mesh: ArrayMesh = Shapes.bake(shape)
		var box := mesh.get_aabb()
		var on: Array = mesh.surface_get_arrays(0)
		var faces: int = on[Mesh.ARRAY_INDEX].size() / 3
		check(mesh.get_surface_count() == 1 and faces <= tall[shape][1], "%s: 면 묶음 하나, 삼각형 %d개" % [shape, faces])
		check(box.size.x <= tall[shape][0].x + 0.001 and box.size.y <= tall[shape][0].y + 0.001 and box.size.z <= tall[shape][0].z + 0.001 and absf(box.get_center().x) < 0.01 and (box.end.z <= 0.5 and box.position.z >= -0.5 if db.furniture.has(shape) or shape == "curtain" else absf(box.get_center().z) < 0.01), "%s: 칸 안에 들고 가운데가 중심 %s" % [shape, box])
		var wrong := 0
		for i in faces:
			var v := range(3).map(func(k): return on[Mesh.ARRAY_VERTEX][on[Mesh.ARRAY_INDEX][i * 3 + k]])
			var n: Vector3 = on[Mesh.ARRAY_NORMAL][on[Mesh.ARRAY_INDEX][i * 3]]
			wrong += int((v[2] - v[0]).cross(v[1] - v[0]).dot(n) <= 0.0 or n.y < -0.5)
		check(wrong == 0, "%s: 모든 면이 바깥을 보고 밑면은 없음 (%d)" % [shape, wrong])
	check(RaidFx.PAINT.values().all(func(row): return row.size() == 4 and row.all(func(c): return c.s <= 0.65) and range(3).all(func(i): return row[i].v < row[i + 1].v)), "색상표는 네 칸씩, 탁하고 어두운 것부터")
	check(range(4).all(func(k): return Shapes.turn(k).determinant() == 1.0 and Shapes.turn(k).y == Vector3.UP), "돌려도 크기는 그대로")

	var view := Raid.new()
	root.add_child(view)
	view.start(db, "depot", _raid_loadout(), load("res://skins/player.png"), 5, {}, {}, {})
	view.set_physics_process(false)
	var sim = view.sim
	var seen := []
	for story in [-1, 0]:
		sim.player.pos = Vector2(172, 140) + Vector2(MapGen.origin(sim.layout.size, sim.rows, story))
		view._state = sim.hud()
		view._process(1.0 / 30.0)
		seen.append(view._lights.any(func(l): return l._halo.visible))
	check(view._sky.night == 0.0 and seen == [true, false], "낮에 지하에서 올라오면 지하의 등은 보이지 않음 %s" % [seen])
	view.free()


func _test_props_screen_065() -> void:
	var view := Raid.new()
	root.add_child(view)
	view.start(db, "depot", _raid_loadout(), load("res://skins/player.png"), 5, {}, {}, {})
	view.set_physics_process(false)
	var sim = view.sim
	var blocks = view._blocks
	check(blocks._things.size() == sim.props.size(), "물건마다 블록 %d/%d" % [blocks._things.size(), sim.props.size()])
	var off: Array = sim.props.filter(func(p):  # 헤드리스에서는 블록 묶음의 값을 읽을 수 없어, 묶음에 넣기 전의 블록을 본다
		var made: Array = blocks._thing(p)
		var mid: Vector3 = made.reduce(func(sum, b): return sum + b[0].origin, Vector3.ZERO) / made.size()
		var foot: float = made[0][0].origin.y - (0.0 if blocks._shape(p) else made[0][0].basis.y.length() / 2.0)
		var out: float = blocks.SKIN if p.has("dir") and sim.floor_of(Vector2(p.rect.position)) == 0 and not blocks._built.has(p.rect.position) else 0.0  # 건물 밖의 것은 두꺼운 바깥벽만큼 나온다
		return Vector2(mid.x, mid.z).distance_to(sim.flat(Vector2(p.rect.position)) + Vector2(p.rect.size) / 2.0 - Vector2(p.get("dir", Vector2i.ZERO)) * out) > 0.01 \
				or absf(foot - sim.floor_of(Vector2(p.rect.position)) * Grid.STORY) > 0.01)
	check(off.is_empty(), "물건은 제 층 제자리에 그려짐 %s" % [off.slice(0, 3)])
	var bag: Array = blocks._thing(sim.props[15])
	check(blocks._thing(sim.props[0]).size() == 4 and blocks._thing(sim.props[0])[0][2] == Color(RaidBlocks.LOOK.shape, 0, 0) and bag.size() == RaidBlocks.TIERS and bag[3][2] == Color(RaidBlocks.LOOK.sandbag, 0, 3), "나무는 1m 조각들, 모래주머니는 네 층")
	var home: Dictionary = sim.layout.buildings.filter(func(o): return o.rect.has_point(Vector2i(150, 110)))[0]
	var board: Array = blocks._story(home, 1).filter(func(o): return o.size() > 2 and o[2].r == RaidBlocks.LOOK.plaster)
	check(board.size() > 20 and board.any(func(o): return o[0].origin.y > Grid.STORY + RaidBlocks.DOOR_HEIGHT), "생활관의 칸막이는 문 위까지 석고 무늬 %d" % board.size())

	# 쏘면 상하고, 다하면 사라진다
	sim.enemies.map(func(e): e.hp = 0.0)
	sim.player.pos = Vector2(92.5, 48.5)
	Props.hurt(sim, 0, 300.0)
	check(is_equal_approx(Props.left(sim, sim.props[0]), 0.5) and Props.left(sim, {"kind": "plaster", "cells": [1], "hp": INF, "whole": 1}) == 1.0, "남은 내구도의 비율")
	sim.bullets = [{"pos": sim.player.pos, "dir": Vector2.RIGHT, "speed": 60.0, "left": 40.0, "w": db.items.rifle_t3.weapon.merged({"damage": 2000.0}, true), "by": -1, "from": sim.player.pos, "cover_from": Grid.OVER_COVER - 1.0, "alt": 1.2, "slope": 0.0, "lofty": false}]
	var bursts: int = view._fx._next_burst
	for i in 6:
		view._physics_process(1.0 / 30.0)
	check(sim.props[0].cells.is_empty() and view._fx._next_burst != bursts, "부서진 물건은 파편을 남김")

	# 0.69: 모양이 있는 물건. 1m 조각을 늘리지 않고 칸마다 하나씩 잇는다
	var even: Array = sim.props.filter(func(p): return blocks._shape(p) and (blocks._thing(p).size() != (1 if p.has("dir") else p.rect.get_area()) or blocks._thing(p).any(func(b): return b[0].basis.determinant() != 1.0)))
	check(even.is_empty(), "나무 물건은 칸마다 조각 하나, 크기는 그대로 %s" % [even.slice(0, 3)])
	var kinds := {}
	for p in sim.props:
		kinds[blocks._shape(p)] = true
	check(kinds.has_all(["", "bench", "crate"]), "실내의 좁고 긴 나무는 작업대, 나머지는 상자 %s" % [kinds.keys()])
	var wide: Array = Grid.runs(sim.layout.walls, sim.layout.size, Rect2i(Vector2i.ZERO, sim.layout.size), Grid.WINDOW).filter(func(q): return maxf(q.size.x, q.size.y) != 2.0)
	check(wide.is_empty(), "창은 모두 2m: 창틀 모양 하나로 됨 %s" % [wide.slice(0, 3)])
	var shut: Array = blocks._inner.keys().filter(func(l): return blocks._houses.any(func(h): return h.layers.has(l) and h.fades[h.layers.find(l) + 1] == 0.0))
	check(shut.size() > 20 and shut.all(func(l): return blocks._inner[l].all(func(n): return not n.visible)), "천장이 덮은 층의 물건은 그리지 않음 %d" % shut.size())
	var rack: Rect2i = RaidBlocks.racks(sim.layout)[0].rect
	var mark: int = int(RaidLight.plan(sim).get_pixelv(rack.position).r8)
	check(mark & 3 == Grid.WALL and (mark >> 2 & 7 == Grid.SILL or mark >> 5 == Grid.SILL) and Grid.side(sim.layout.walls, sim.layout.size, rack.position, Vector2i.UP) != Grid.SILL, "선반의 칸은 빛 지도에서만 표시됨 %d" % mark)

	# 석고 벽의 총알구멍: 그 층의 노드에 붙어 층이 걷히면 함께 사라진다
	var c := Vector2i(154, 110)  # 생활관 무기고의 서쪽 벽
	check(Grid.side(sim.layout.walls, sim.layout.size, c, Vector2i.LEFT) == Grid.THIN, "무기고의 벽은 석고")
	for story in [0, 1]:
		for i in RaidBlocks.BORES + 2:
			blocks.bore(Vector2(154, 110.5 + story * sim.rows), 1.2, Vector2i.LEFT)
	check(blocks._bores.size() == 2 and blocks._bores.keys()[1].is_ancestor_of(blocks._bores.keys()[1].get_child(-1)), "층마다 구멍 묶음 하나")
	var hole: MultiMesh = blocks._bores.values()[1][0]
	check(hole.instance_count == RaidBlocks.BORES and blocks._bores.values()[1][1] == 2, "구멍은 층마다 %d개까지, 오래된 것부터 옮겨 씀" % RaidBlocks.BORES)
	view.queue_free()


## 0.70: 방의 쓰임에 맞는 가구를 규칙으로 놓는다
func _test_furnish_070() -> void:
	var L := _room_layout(1, 1)
	L.size = Vector2i(12, 10)
	L.walls = PackedByteArray()
	L.walls.resize(120)
	var room := Rect2i(2, 2, 7, 6)
	MapGen.shell(L.walls, L.size, room)
	Grid.put_side(L.walls, L.size, Vector2i(5, 7), Vector2i.DOWN, Grid.DOOR)
	for x in [4, 5]:
		Grid.put_side(L.walls, L.size, Vector2i(x, 2), Vector2i.UP, Grid.WINDOW)
	var decor := {"sets": db.room_sets, "pieces": db.furniture, "gap": float(db.rules.light.gap.wall)}
	Grid.put(L.walls, L.size, Vector2i(5, 4), Grid.COVER)
	var desk := {"rect": Rect2i(5, 4, 1, 1), "story": 0, "tall": false, "zone": ""}
	var got: Dictionary = Furnish.fill(L.walls, L.size, 10, [{"name": "지휘관실", "rect": room, "story": 0}], [desk], {}, decor)
	var made: Array = got.goods
	check(not made.has(desk) and Grid.at(L.walls, L.size, Vector2i(5, 4)) == Grid.OPEN, "사무실 가운데의 탁자는 벽의 책상으로 바뀜")
	check(made.any(func(g): return g.piece == "desk") and made.any(func(g): return g.piece == "bookcase") and made.filter(func(g): return g.piece == "curtain").size() == 1, "사무실에는 책상과 책장, 창에는 커튼 %s" % [made.map(func(g): return g.piece)])
	check(got.paving == [{"rect": room, "story": 0, "floor": "vinyl"}] and Furnish.fill(L.walls, L.size, 10, [{"name": "세면장", "rect": room, "story": 0}], [], {}, decor).paving == [{"rect": room, "story": 0, "floor": "metlakh"}], "바닥재는 방의 쓰임대로: 사무실은 비닐 타일, 세면장은 메틀라흐 타일")
	var tiled := []
	var blocks := RaidBlocks.new()
	blocks._pave(tiled, [{"rect": room, "story": 0, "floor": "metlakh"}], 0, 0.0, 0.01)
	check(tiled.size() == 1 and tiled[0][1].a == 1.0, "바닥재는 비치지 않음: %s" % [tiled])
	blocks.free()
	check(Furnish.role(db.room_sets, "작전 회의실").id == "meet" and Furnish.role(db.room_sets, "모형 창고").id == "meet" and Furnish.role(db.room_sets, "창고").id == "store" and Furnish.role(db.room_sets, "마당").is_empty(), "이름에서 쓰임을 읽음: 앞의 항목이 먼저")
	var long: Array = Furnish._split({"rect": Rect2i(0, 0, 5, 2), "story": 0, "tall": false}, "bed", db.furniture)
	check(long.size() == 6 and long.filter(func(g): return g.piece == "drawers").size() == 2 and long.reduce(func(n, g): return n + g.rect.get_area(), 0) == 10, "5×2칸은 침대 넷과 서랍장 둘 %s" % [long.map(func(g): return g.rect)])

	# 보급 기지 전체
	var sim := RaidSim.new(db, "depot", _raid_loadout(), 5)
	var bare := SiteMap.build(db.sites.depot, db.maps.depot, RandomNumberGenerator.new())
	var all: Array = SiteMap.goods(sim.layout.buildings, sim.layout.under).filter(func(g): return g.has("dir") and not g.has("flat"))
	var W: PackedByteArray = sim.layout.walls
	var Z: Vector2i = sim.layout.size
	var rooms: Array = (sim.layout.buildings + sim.layout.under.bunkers + sim.layout.under.tunnels).reduce(func(out, b): return out + b.get("named", []), [])
	var bad := {"벽에 등": [], "창 앞의 키 큰 것": [], "겹침": [], "드나드는 자리": []}
	var used := {}
	for g in all:
		var o := MapGen.origin(Z, sim.rows, g.story)
		var home: Array = rooms.filter(func(r): return r.story == g.story and r.rect.encloses(g.rect))
		for i in g.rect.get_area():
			var c: Vector2i = g.rect.position + Vector2i(i % g.rect.size.x, i / g.rect.size.x) + o
			if used.has(c) or Grid.at(W, Z, c) != (Grid.WALL if g.tall else Grid.COVER):
				bad["겹침"].append(g)
			used[c] = true
			if g.tall and not Grid.side(W, Z, c, g.dir) in [Grid.WALL, Grid.THIN]:
				bad["벽에 등"].append(g)
			if MapGen.SIDES.any(func(d): return Grid.side(W, Z, c, d) == Grid.WINDOW) and g.tall:
				bad["창 앞의 키 큰 것"].append(g)
			if home and g.tall and MapGen.SIDES.any(func(d): return not home[0].rect.has_point(c - o + d) and Grid.side(W, Z, c, d) in [Grid.OPEN, Grid.DOOR]):
				bad["드나드는 자리"].append(g)
	for why in bad:
		check(bad[why].is_empty(), "가구 %d개: %s 어긋남 %d %s" % [all.size(), why, bad[why].size(), bad[why].slice(0, 2)])
	check(all.size() > 1200 and MapGen.all_reachable(sim.layout), "가구를 놓아도 모두 닿음 (%d개)" % all.size())
	var cut: Array = rooms.filter(func(r): return not Furnish._whole(W, Z, Rect2i(r.rect.position + MapGen.origin(Z, sim.rows, r.story), r.rect.size)))
	var was: Array = rooms.filter(func(r): return not Furnish._whole(bare.walls, Z, Rect2i(r.rect.position + MapGen.origin(Z, sim.rows, r.story), r.rect.size)))
	check(cut.size() <= was.size(), "가구가 방을 끊지 않음 %d (도면 %d) %s" % [cut.size(), was.size(), cut.slice(0, 3)])
	var lit := [bare, sim.layout].map(func(m): return LampPlan.make(m, db.rules.light, 5).map(func(l): return l.cell))
	var moved: int = lit[1].filter(func(c): return not lit[0].has(c)).size()
	check(lit[0].size() == lit[1].size() and moved <= 2, "키 큰 가구는 등의 자리를 비킴 %d/%d" % [moved, lit[1].size()])
	var holes: Array = sim.layout.buildings.filter(func(b): return b.get("paving", []).any(func(p): return b.stairs.any(func(s): return Rect2i(s, MapGen.WELL).intersects(p.rect)) or b.get("cellars", []).any(func(s): return p.story == 0 and Rect2i(s.at, MapGen.WELL).intersects(p.rect))))
	check(holes.is_empty(), "바닥재가 계단을 덮지 않음 %s" % [holes.map(func(b): return b.name)])
	var again := RaidSim.new(db, "depot", _raid_loadout(), 77)
	check(SiteMap.goods(again.layout.buildings, again.layout.under).filter(func(g): return not g.tall) == SiteMap.goods(sim.layout.buildings, sim.layout.under).filter(func(g): return not g.tall), "가구는 레이드마다 같은 자리")
	var yard: Array = sim.props.filter(func(p): return p.has("piece") and p.rect.position.y < sim.rows and not sim.layout.buildings.any(func(b): return b.rect.has_point(p.rect.position)))
	check(yard.size() > 100 and yard.all(func(p): return sim.doors.all(func(d): return not p.rect.intersects(Rect2i(d.cell + d.dir, Vector2i.ONE).grow(1)))), "마당의 무리는 문 앞을 비켜 섬 %d" % yard.size())


## 0.71: 건물의 바깥벽만 밖으로 1.5배 두껍게 그린다. 안의 벽과 판정은 그대로
func _test_outer_walls_071() -> void:
	var H := Grid.HALF
	var K := RaidBlocks.SKIN
	check(is_equal_approx(H * 2.0 + K, H * 3.0), "바깥벽은 안의 벽의 1.5배")
	var blocks := RaidBlocks.new()
	var home := Rect2i(2, 2, 6, 5)
	for r in [home, Rect2i(8, 4, 3, 3)]:  # 동쪽 벽의 아래쪽에 맞댄 건물
		for i in r.get_area():
			blocks._built[r.position + Vector2i(i % r.size.x, i / r.size.x)] = true
	var made: Array = blocks._skin(Rect2(2 - H, 2 - H, 6 + H * 2, H * 2), home)
	check(made.size() == 1 and made[0].is_equal_approx(Rect2(2 - H - K, 2 - H - K, 6 + (H + K) * 2, K)), "북쪽 벽의 겉은 모퉁이까지 %s" % [made])
	made = blocks._skin(Rect2(8 - H, 2 - H, H * 2, 5 + H * 2), home)
	check(made.size() == 1 and made[0].is_equal_approx(Rect2(8 + H, 2 - H - K, K, 2 + H + K)), "맞댄 자리에는 겉이 없음 %s" % [made])
	check(blocks._skin(Rect2(4 - H, 2 - H, H * 2, 5 + H * 2), home).is_empty(), "안의 벽에는 겉이 없음")
	blocks.free()

	# 보급 기지의 건물마다, 층마다: 둘레를 빠짐없이 두르고 지붕이 그 끝과 맞는다
	var view := Raid.new()
	root.add_child(view)
	view.start(db, "depot", _raid_loadout(), load("res://skins/player.png"), 5, {}, {}, {})
	view.set_physics_process(false)
	blocks = view._blocks
	var sim = view.sim
	var gaps := []
	var alone := 0
	for b in sim.layout.buildings:
		if sim.layout.buildings.any(func(o): return o != b and o.rect.grow(1).intersects(b.rect)):
			continue
		alone += 1
		var full := Rect2(b.rect).grow(H + K)
		for f in MapGen.covered(b):
			var area := 0.0
			for q in Grid.runs(blocks._over, sim.layout.size, Rect2i(b.rect.position + Vector2i(0, f * sim.rows), b.rect.size), Grid.WALL):
				q.position.y -= f * sim.rows
				area += blocks._skin(q, b.rect).reduce(func(n, s): return n + s.get_area(), 0.0)
			if absf(area - (full.get_area() - Rect2(b.rect).grow(H).get_area() + 4 * K * K)) > 0.01 or not blocks._outline(b).is_equal_approx(full):
				gaps.append([b.name, f, area])
	check(alone > 15 and gaps.is_empty(), "건물 %d채의 바깥벽이 빠짐없이 두꺼움 %s" % [alone, gaps.slice(0, 3)])
	view.free()


## 바닥재: 텍스처의 장과 번호가 맞고, 방마다 깔리고, 얹는 것은 안개 판보다 낮고 가구와 겹치지 않는다
func _test_floors_072() -> void:
	var art: TextureLayered = load("res://textures/floors.png")
	var tool := FileAccess.get_file_as_string("res://tools/floor_textures.py")
	var shader := FileAccess.get_file_as_string("res://scenes/raid/cutaway.gdshader")
	var names: Array = str_to_var(tool.get_slice("NAMES = ", 1).get_slice("\n", 0))
	var spans: String = tool.get_slice("SPAN = [", 1).get_slice("]", 0)
	check(art.get_layers() == names.size() and names.all(func(n): return RaidBlocks.LOOK[n] == 6.0 + names.find(n)), "바닥재 %d장의 순서가 번호와 같음" % names.size())
	check(shader.contains("SPAN[12] = {%s}" % spans), "텍스처 한 장의 크기가 만드는 도구와 같음: %s" % spans)
	check(Furnish.FLOORS.all(func(k): return names.has(k)) and db.room_sets.values().all(func(r): return r.get("floor", "") in Furnish.FLOORS), "방의 쓰임마다 바닥재가 있음")
	var relief: TextureLayered = load("res://textures/floors_n.png")
	var art_n := Image.load_from_file(ProjectSettings.globalize_path("res://textures/floors_n.png"))
	var steep := range(names.size()).map(func(k):
		var im := art_n.get_region(Rect2i(k % 4 * 256, k / 4 * 256, 256, 256))
		im.resize(1, 1, Image.INTERPOLATE_LANCZOS)
		return im.get_pixel(0, 0))
	check(relief.get_layers() == names.size() and relief.has_mipmaps() and steep.all(func(c): return absf(c.r - 0.5) < 0.03 and absf(c.g - 0.5) < 0.03), "요철은 어느 쪽으로도 치우치지 않음 %s" % [steep.map(func(c): return "%.2f %.2f" % [c.r, c.g])])
	check(steep[names.find("epoxy")].b < 0.35 and steep[names.find("asphalt")].b > 0.9, "에폭시는 번들거리고 아스콘은 거침")
	check(shader.contains("depth = 0.3;"), "요철의 세기")
	var plain := Raid.new()
	root.add_child(plain)
	plain.start(db, "factory", _raid_loadout(), load("res://skins/player.png"), 5, {"fx_low": true}, {}, {})
	check(plain._blocks.mat.get_shader_parameter("depth") == 0.0, "저사양 모드는 바닥의 요철과 광택을 뺌")
	plain.free()
	var oil: Image = load("res://textures/stains.png").get_image()
	var n := oil.get_width()
	var edge := range(n).all(func(i): return [0, n / 2 - 1, n / 2, n - 1].all(func(k): return oil.get_pixel(i, k).r == 0.0 and oil.get_pixel(k, i).r == 0.0))
	check(oil.has_mipmaps() and edge, "기름 얼룩은 제 칸 안에서 끝남: 칸의 경계에서 잘리거나 번지지 않음")
	var sim := RaidSim.new(db, "depot", _raid_loadout(), 5)
	var blocks := RaidBlocks.new()
	blocks._layout = sim.layout
	blocks._rows = sim.rows
	var count := {}
	var bad := []
	for b in sim.layout.buildings:
		for f in b.floors:
			var made := []
			blocks._trims(made, b, f)
			for q in made:
				var at: Vector3 = q[0].origin
				var half: Vector3 = q[0].basis.get_scale() / 2.0
				var id: String = names[int(q[2].r) - 6]
				count[id] = count.get(id, 0) + 1
				if at.y + half.y > f * Grid.STORY + 0.029 or not Rect2(b.rect).encloses(Rect2(at.x - half.x, at.z - half.z, half.x * 2.0, half.z * 2.0)):
					bad.append([b.name, f, id, at])
	var halls := {}
	for b in sim.layout.buildings:
		halls[b.name] = blocks._hall(b, 0)
	check(halls["정비고"] == "epoxy" and halls["탄약고 북쪽"] == "asphalt" and halls["식량 창고"] == "concrete" and halls["기지 본부"] == "terrazzo", "건물의 홀도 쓰임대로 %s" % [halls])
	check(bad.is_empty() and count.get("mat", 0) > 50 and count.get("grating", 0) > 10, "매트와 그레이팅 %s, 벗어난 것 %s" % [count, bad.slice(0, 3)])
	blocks.free()
