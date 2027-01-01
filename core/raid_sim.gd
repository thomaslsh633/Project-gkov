## 레이드 1판 시뮬레이션. 씬·입력 장치·렌더링을 모르고 tick(dt, input)으로만 진행한다.
## 좌표: 지도 칸 단위 Vector2 (1칸 = 1m). 화면은 공개 상태를 읽어 그리고 events로 연출한다.
##
## input: { move: Vector2(길이 0~1. 걷기 구간이면 조용히 걷는다), aim: Vector2(길이 0~1. 조준 방향만 돌린다),
##          fire: bool(사격 버튼을 누르고 있음), interact, reload, heal, swap, roll, throw, cancel: bool (이번 프레임에 눌림),
##          weapon: 바로 들 무기의 칸 (primary|secondary|melee, 없으면 ""),
##          raise: int(이번 프레임에 겨누는 층을 올린 수. 음수는 내린 수),
##          ally: bool(동료 버튼: 따라오기 ↔ 기다리기, 겨누면서 누르면 그 자리로), drone: bool(드론 버튼), climb: -1 하강 ~ 1 상승 (드론을 조종하는 동안 move와 climb은 드론의 것) }
## 연사(weapon.trigger = "auto")는 누르는 동안 계속, 단발("semi")은 누를 때마다 한 발, 점사("burst")는 누르는 동안 몇 발씩 끊어서.
## 근접 무기는 누르는 동안 휘두른다.
## 총알은 즉시 맞지 않고 bullet_speed로 날아간다 (bullets). 옆으로 움직이거나 구르면 피할 수 있다.
## events(매 tick 새로 채움): {type: shot|swing|impact|player_hit|enemy_hit|enemy_died|opened|loot|bag_full|reload|heal|swap,
##   throw|explosion|beep|locked|unlocked|glass|lift|pierce|chipped|broken|light|lamp|power, ...}
##   연출용 필드: shot{from, dir, by} / impact{at, dir, alt(바닥에서 잰 높이), slope, surface: "wall"|"ground"(사거리 끝)|"body"|재질(data/props.json의 id)} / swing{from, dir, arc, reach}
##   pierce{at, dir, alt, surface: 재질, line: 석고 벽의 경계(LEFT나 UP, 물건이면 ZERO)}: 총알이 뚫고 지나감 / chipped{index}·broken{index, surface, rect}: props의 물건이 상함·부서짐
##   light{layer}: 격자의 그 층의 밝기(glow)가 바뀜 / lamp{index, at}: 등이 깨짐 / power{index, on, here(내가 있는 층인지)}: 차단기가 올라가거나 내려감
##   explosion{at, radius} / beep{at} / locked·unlocked{name: 열쇠 이름} / glass{cell, dir(LEFT나 UP), at}: 창유리가 깨짐
##   enemy_hit{index, at, damage, head(머리에 맞음), by(-1 나, Gunplay.ALLY 동료)} / player_hit{damage, dir(총알이 날아온 방향)}
##   station{index}: 거점의 시설을 씀 (stations의 번호) / talk{index}: npcs의 사람에게 말을 검 (화면이 스토리 연출을 연다. 그동안 tick을 부르지 않으면 시간이 멈춘다)
##   lift{index}: 엘리베이터 안에서 상호작용을 누름 (화면이 층 선택 창을 연다) / lift_blocked: 문간에 누가 서 있어 문이 못 닫힘
##   drone{what: signal 지하나 엘리베이터라 못 띄움 | empty 배터리가 없음 | broken 고장 | docked 돌아옴 | dead 배터리가 떨어져 내려앉음 | crash 부서져 떨어짐}
##   ally{what: down 쓰러짐 | out 더는 못 싸움} / ally_hit: 동료가 맞음
##   drone_hit{damage, at: Vector3}: 드론이 총에 맞음
##   noise{at, kind: walk|step|talk|door|shot, volume: 0~1(가까울수록 1), up: 1 위층 | 0 | -1 아래층}: 보이지 않는 적이 낸 소리가 들림
## 수색이 끝나면 opened에 상자 번호가 들어가고, 화면은 Bag.transfer()로 칸을 옮긴 뒤 close()한다.
## 이 파일은 상태와 진행 순서, 지도 위의 자리 계산만 맡는다. 하는 일은 역할별 파일에 있고, 모두 sim을 첫 인자로 받는 정적 함수다:
##   raid_player(내 행동) enemy_ai(적) squad(적의 무리) cover(적이 숨을 자리) gunplay(사격·피해) props(엄폐물의 재질) lighting(등과 밝기) senses(시야·소리) interact(문·상자·창·대화) lift(엘리베이터) throwables(투척) drone(정찰 드론) ally(함께 온 동료)
##   bag(가방 창) supplies(탄·약·퀵슬롯)
extends RefCounted

const Grid = preload("res://core/grid.gd")
const Lighting = preload("res://core/lighting.gd")
const LampPlan = preload("res://core/lamp_plan.gd")
const Combat = preload("res://core/combat.gd")
const Loadout = preload("res://core/loadout.gd")
const MapGen = preload("res://core/map_gen.gd")
const SiteMap = preload("res://core/site_map.gd")
const EnemyAI = preload("res://core/enemy_ai.gd")
const Squad = preload("res://core/squad.gd")
const Throwables = preload("res://core/throwables.gd")
const Lift = preload("res://core/lift.gd")
const Senses = preload("res://core/senses.gd")
const Gunplay = preload("res://core/gunplay.gd")
const Heights = preload("res://core/heights.gd")
const Interact = preload("res://core/interact.gd")
const Bag = preload("res://core/bag.gd")
const Supplies = preload("res://core/supplies.gd")
const RaidPlayer = preload("res://core/raid_player.gd")
const Drone = preload("res://core/drone.gd")
const Ally = preload("res://core/ally.gd")
const AllyBag = preload("res://core/ally_bag.gd")
const Props = preload("res://core/props.gd")

var db: Dictionary
var map_def: Dictionary
var rules: Dictionary
var ctl: Dictionary      # rules.controls
var rng := RandomNumberGenerator.new()
var layout: Dictionary
var rows: int            # 한 층의 줄 수. 2층은 격자에서 rows줄 아래에 있다 (MapGen 참고)
var under_row := INF     # 지하의 첫 줄 = 맨 아래층의 첫 줄 (지하가 없으면 INF)
var _exits := {}         # _map_exits()의 결과. 지하에 처음 내려갈 때 만든다
var astar := AStar3D.new()  # 길찾기 그물. 점 번호 = 칸 번호(point_id), 벽이 칸 사이에 있어 칸 단위 격자 길찾기로는 안 된다

var loadout: Dictionary  # 출격 사본. 소모·획득·내구도 변화가 여기에 쌓이고 탈출 시 그대로 정산된다
var time_left: float
var outcome := ""        # "" | "extracted" | "died"
var events: Array = []

var player := {}
var enemies: Array = []
var squads := {}         # 나를 찾거나 싸우는 무리의 기억: 무리 번호 -> {known(전해 들은 내 자리), base, still(한곳에 있은 시간)} (Squad)
var crates: Array = []   # {pos, table, items(null = 미개봉, 열면 스택 배열), search_sec, body, pile(버린 물건 더미)}
var opened := -1         # 전리품 창에 열린 상자 번호
var trade := false       # 동료의 인벤토리를 열어 두었는지
var posts: Array = []    # 적이 순찰하며 들르는 자리: 상자, 문과 창의 앞
var door_on := {}        # 문의 한가운데 × 2 (정수) -> doors의 번호: 문이 많아도 둘레의 것만 바로 찾는다
var gates := {}          # 문 앞뒤 칸 -> 그 문의 한가운데. 적끼리 길을 양보한다
var doors: Array = []    # 여닫는 문 {cell, dir(문이 선 경계), pos(문 한가운데), key(열쇠 아이템 id. 안 잠겼으면 빈 글자), open}
var thinks := 0          # 이번 tick에 더 해도 되는 무거운 생각(숨을 자리, 돌아갈 길 찾기)의 수. 여럿이 한꺼번에 하면 화면이 끊긴다
var props: Array = []    # 재질이 있는 낮은 엄폐물 {kind(data/props.json), rect, cells(차지한 칸. 부서지면 빈 배열), hp, whole(처음 칸 수)} (Props)
var prop_on := {}        # 칸 -> props의 번호
var lamps: Array = []    # 등 (LampPlan.make의 항목)
var lamp_on := {}        # 등이 있는 칸 -> lamps의 번호
var glow: Array = []     # 격자의 층마다 칸마다 등불의 밝기 0~255 (PackedByteArray). 등이 없는 지도면 비어 있다
var over := PackedByteArray()  # 평면의 칸마다 그 위의 건물: layout.buildings의 번호 + 1, 야외는 0
var breakers: Array = [] # 지하 층의 차단기 {pos, cell, on, t(꺼진 앞에 적이 있은 시간)}
var stations: Array = [] # 거점의 시설 {name, page, rect, pos} (core/base_map.gd). 레이드에는 없다
var npcs: Array = []     # 말을 걸 수 있는 사람 {id, pos, facing, moving}. 싸움에는 끼지 않는다: 적도 총알도 지나친다
var lifts: Array = []    # 엘리베이터 (Lift.make)
var stairs: Array = []   # 위아래층이 보이는 계단실 {rect: 층을 뺀 자리, floors: 건물의 층수}
var wells := {}          # 그 계단실의 칸 (층을 뺀 자리) -> stairs의 항목
var corners: Array = []  # 층마다 벽 그림자가 시작될 수 있는 격자점 (Senses.corners)
var throws: Array = []   # 던진 물건 {id, pos, dir, left(더 날아갈 거리), dist(던진 거리), t(터지기까지), beeps, warned(적의 것: 미리 보여 준 시간, 내 것: -1)}
var blasts: Array = []   # 곧 터질 파편 수류탄 {pos, radius, k(0~1), foe} (Throwables가 tick마다 채운다)
var smokes: Array = []   # 연막 {pos, r, left(남은 시간)}
var drone := {}          # 떠 있는 드론 (Drone). 비어 있으면 장비 칸에 있거나 없다
var ally := {}           # 함께 온 동료 (Ally). 비어 있으면 혼자다
var sky: Array = []      # 층 높이마다의 하늘 지도: 드론이 날고 보고, 위층의 내가 창밖을 본다 (Drone.open_sky)
var flak: Array = []     # 적이 드론에게 쏜 총알 {pos·dir: Vector3(가운데 값이 높이), speed, left, w, map} (Gunplay.shoot_drone)
var cond: Dictionary     # 시간·날씨 (data/conditions.json). 빈 사전이면 맑은 낮과 같다
var bullets: Array = []  # 날아가는 총알 {pos, dir, speed, left(남은 사거리), w(무기), by(-1 플레이어, 0+ 적, Gunplay.ALLY 동료), from(쏜 자리), alt(바닥에서 잰 높이), slope(1m마다 오르는 높이),
                         #  cover_from, lofty(높이로 나는 총알: pos는 평면 위치, alt는 땅에서 잰 높이)} (Gunplay.shoot)
var top_story := 0       # 이 지도의 가장 높은 층 (건물의 맨 위층, 사격장 표적의 perch). 실제로 겨눌 수 있는 층은 Gunplay.aim_top. 0이면 높이 조준이 없다
var lens := Vector3.ZERO # 카메라의 자리 (화면이 채운다. 비어 있으면 높은 곳의 적도 제자리로 보고 방향을 잰다)
var diff: Dictionary     # 난이도 배율 (RaidRules.difficulty 결과. 비우면 보통)
var defs := {}           # 무기 칸 -> 부착물을 반영한 아이템 정의 (Bag.fit_gun)


## layout을 주면 지도 생성을 건너뛴다 (테스트용 고정 지도)
func _init(p_db: Dictionary, map_id: String, p_loadout: Dictionary, seed: int, p_layout := {}, p_diff := {}, condition := {}) -> void:
	db = p_db
	cond = condition
	diff = p_diff if not p_diff.is_empty() else db.difficulty.normal
	map_def = p_layout.get("map", {}) if p_layout.has("map") else db.maps[map_id]  # 거점은 배치에 지도 정의가 딸려 온다
	rules = db.rules
	map_def = map_def.duplicate()
	for k in [["crate_search_sec", "search"], ["body_search_sec", "search"], ["extract_hold_sec", "extract"]]:  # 내 능력치
		map_def[k[0]] = float(map_def[k[0]]) * float(rules.me[k[1]])
	ctl = rules.controls
	rng.seed = seed
	time_left = float(map_def.time_limit_sec)
	layout = p_layout if not p_layout.is_empty() else SiteMap.build(db.sites[map_def.site], map_def, rng, float(diff.enemy_count), {"sets": db.room_sets, "pieces": db.furniture, "gap": float(db.rules.light.gap.wall)}) if map_def.has("site") else MapGen.generate(map_def, rng, float(diff.enemy_count))

	rows = layout.get("rows", layout.size.y)
	if not layout.get("under", {}).is_empty():
		under_row = layout.size.y - rows * layout.under.depth
	over.resize(layout.size.x * rows)
	for k in layout.get("buildings", []).size():
		var r: Rect2i = layout.buildings[k].rect
		for i in r.get_area():
			over[(r.position.y + i / r.size.x) * layout.size.x + r.position.x + i % r.size.x] = k + 1
	Props.setup(self)
	if p_layout.is_empty():
		layout.lamps = LampPlan.make(layout, rules.light, seed)
	Lighting.setup(self)
	_build_paths()
	corners = Senses.corners(layout.walls, layout.size, rows)
	for b in layout.get("buildings", []):
		if b.floors > 1:  # 지하 입구는 뺀다
			for p in b.stairs:
				stairs.append({"rect": Rect2(p, MapGen.WELL), "floors": b.floors})
				for i in MapGen.WELL.x * MapGen.WELL.y:
					wells[p + Vector2i(i % MapGen.WELL.x, i / MapGen.WELL.x)] = stairs[-1]
	lifts = layout.get("buildings", []).filter(func(b): return b.has("lift")).map(func(b): return Lift.make(b, rows))

	var pr: Dictionary = rules.player
	player = {
		"pos": center(layout.spawn), "facing": Vector2.DOWN, "moving": false,
		"hp": float(pr.hp), "stamina": float(pr.stamina), "walking": false, "sprinting": false, "tired": false, "step_t": 0.0,
		"roll_left": 0.0, "roll_dir": Vector2.DOWN, "aiming": false, "trigger": false, "semi_done": false, "burst_left": 0, "focus": 0.0, "kick": 0.0, "assist": 0.0,
		"slope": 0.0, "aim_story": 0, "story_pick": -1, "push": 1.0, "aim_in": false,  # 총의 기울기, 지금 겨누는 층, 직접 고른 층(-1 자동), 조준 스틱을 민 정도(0~1), 내가 있는 건물 안을 겨누는지
		"slot": "", "mag": {}, "ammo": {}, "fire_cd": 0.0, "reload_left": 0.0,
		"heal_left": 0.0, "heal_item": "", "bleeding": false, "numb_t": 0.0, "search": -1, "search_t": 0.0, "help_t": 0.0, "extract_t": 0.0,  # help_t: 쓰러진 동료를 일으킨 시간
	}
	arm(p_loadout)

	for e in layout.enemies:
		var def: Dictionary = db.enemies[e.id]
		enemies.append({
			"id": e.id, "squad": e.get("squad", -1), "turn": false, "turn_t": 0.0, "pos": center(e.cell), "facing": Vector2.RIGHT.rotated(rng.randf() * TAU), "moving": false,
			"hp": float(def.hp) * float(diff.enemy_hp), "hp_max": float(def.hp) * float(diff.enemy_hp), "seen": false, "state": "patrol", "last_known": Vector2.ZERO, "path": [], "repath_t": 0.0,
			"wait_t": rng.randf_range(0.0, 2.0), "aim_t": 0.0, "fire_cd": 0.0, "reload_left": 0.0,
			"mag": int(db.items[def.weapon].weapon.mag_size), "bleeding": false, "say": "", "say_t": 0.0, "stride": 0.0, "noise_t": 0.0, "noise_r": 0.0, "door_t": 0.0,
			"aerial": false, "mate": false, "sus": 0.0, "glimpse": false, "act": "", "act_t": 0.0, "spot": [], "drift": Vector2.ZERO, "warned": false, "off": 0.0, "loose": 1.0,
			"vel": Vector2.ZERO, "jam": 0.0, "hold_t": 0.0, "cut_t": 0.0, "gaze": Vector2.ZERO, "gaze_t": 0.0, "been": [], "fled": false, "flare_t": 0.0, "duck_t": 0.0, "shown": true, "frags": int(def.has("grenade")), "window": false, "perch": e.get("perch", 0),  # window: 창가를 맡아 층이 다른 나를 쏜다 (Squad), perch: 딛고 선 받침의 층 (0 = 바닥)
			"armor_dur": float(db.items[def.armor].armor.durability) if def.has("armor") else 0.0,
			"helmet_dur": float(db.items[def.helmet].armor.durability) if def.has("helmet") else 0.0,
		})
		top_story = maxi(top_story, enemies[-1].perch)
	for c in layout.crates:
		crates.append({"pos": center(c.cell), "table": c.table, "items": null, "search_sec": float(map_def.crate_search_sec), "body": false})
	stations = layout.get("stations", [])
	for n in layout.get("npcs", []).filter(func(n): return n.id != loadout.get("ally", "")):  # 나를 따라온 사람은 거기 서 있지 않다
		npcs.append({"id": n.id, "pos": center(n.cell), "facing": Vector2.DOWN, "moving": false})
	for d in layout.get("doors", []):
		doors.append({"cell": d.cell, "dir": d.dir, "pos": Interact.door_pos(self, d), "key": d.key, "open": d.get("open", false)})
		if d.key == "":  # 적은 닫힌 문도 열고 다닌다
			astar.connect_points(point_id(d.cell), point_id(d.cell + d.dir))
			posts.append(center(d.cell))
		door_on[Vector2i(doors[-1].pos * 2.0)] = doors.size() - 1
		gates[d.cell] = doors[-1].pos
		gates[d.cell + d.dir] = doors[-1].pos
	posts.append_array(crates.map(func(c): return c.pos))
	for i in layout.walls.size():
		if layout.walls[i] < 4:  # 경계에 아무것도 없는 칸 (대부분)
			continue
		for look in [[5, Vector2i.LEFT], [2, Vector2i.UP]]:  # 칸의 왼쪽과 위쪽 경계
			if layout.walls[i] >> look[0] & 7 == Grid.WINDOW:
				var c := Vector2i(i % layout.size.x, i / layout.size.x)
				posts.append_array([c, c + look[1]].filter(func(p): return astar.has_point(point_id(p))).map(center))
	for b in layout.get("buildings", []):
		top_story = maxi(top_story, b.floors - 1)
		if MapGen.has_deck(b):  # 옥상의 적은 난간을 따라 돈다
			for dir in MapGen.SIDES:
				var row := MapGen.face(b.rect, dir)
				posts.append_array(range(1, row.size(), MapGen.BAY).map(func(k): return center(row[k] + Vector2i(0, MapGen.covered(b) * rows))))
	posts = posts.filter(func(p): return astar.has_point(point_id(Grid.cell_of(p))))
	if loadout.equipment.get(Drone.SLOT) != null or top_story > 0:
		Drone.open_sky(self)  # 드론을 띄우거나 층 사이로 쏘는 순간 끊기지 않게 로딩 중에
	if loadout.get("ally", "") != "":
		ally = Ally.join(self, loadout.ally)


## 휴대품을 통째로 바꾸고 총마다 탄창을 채운다
func arm(p_loadout: Dictionary) -> void:
	loadout = p_loadout.duplicate(true)
	player.merge({"slot": "", "mag": {}, "ammo": {}, "fire_cd": 0.0, "reload_left": 0.0, "heal_left": 0.0, "burst_left": 0}, true)
	defs.clear()
	for slot in Bag.WEAPON_SLOTS:
		Bag.fit_gun(self, slot)
		if defs.has(slot):
			var ws: Dictionary = defs[slot].weapon
			player.ammo[slot] = "" if Gunplay.melee(ws) else Supplies.pick_ammo(self, ws, "")
			player.mag[slot] = 0 if Gunplay.melee(ws) else Supplies.take_ammo(self, player.ammo[slot], int(ws.mag_size))
			if player.slot == "":
				player.slot = slot


func tick(dt: float, input: Dictionary) -> void:
	events.clear()
	if outcome != "":
		return
	time_left -= dt
	if time_left <= 0.0:
		_end("died")
		return
	for a in [player] + enemies + npcs + [ally, drone]:
		if not a.is_empty():
			a.was = a.pos  # 화면은 앞 tick과 지금 tick의 사이를 그린다
	if not drone.is_empty():
		drone.was_alt = drone.alt
	Lift.update(self, dt)
	RaidPlayer.update(self, dt, {} if Drone.piloting(self) else input)  # 드론을 조종하는 동안 몸은 그 자리에 서 있다
	thinks = 1
	Squad.update(self, dt)
	for i in enemies.size():
		var e: Dictionary = enemies[i]
		if e.hp > 0.0 and e.bleeding:
			e.hp -= float(rules.bleed_dps) * dt
			if e.hp <= 0.0:
				EnemyAI.hurt(self, e, e.pos)  # 본 동료는 쓰러진 자리로 온다
				Gunplay.kill_enemy(self, i)
				continue
		if e.hp > 0.0 and EnemyAI.update(self, e, dt):  # AI는 쏠지만 정하고, 총알은 여기서 만든다
			var ew: Dictionary = db.items[db.enemies[e.id].weapon].weapon
			if ew.has("ammo"):
				ew = Combat.with_ammo(ew, db.items[ew.ammo].ammo)
			var spread := float(rules.enemy_spread_mult) * float(diff.enemy_spread)
			if e.aerial:
				Gunplay.shoot_drone(self, i, ew, spread * float(db.items[drone.stack.id].drone.spread_mult), float(diff.enemy_bullet_speed))
			else:
				Gunplay.shoot(self, e.pos, e.facing.rotated(e.off), ew, spread * e.loose, i, float(diff.enemy_bullet_speed), Heights.slope(self, e.pos, e.last_known))
			e.flare_t = float(rules.light.flare_sec)  # 총구 불빛에 쏜 적이 드러난다: 어둠 속의 안 보이는 적에게 맞고만 있지 않게
			Senses.noise(self, e, "shot")
			EnemyAI.hear_shot(self, e.pos, INF, e.pos, false)  # 다른 적은 쏜 적이 있는 곳으로 온다. 내 자리는 모른다
	Ally.update(self, dt)
	Gunplay.update(self, dt)
	Throwables.update(self, dt)
	Gunplay.update_flak(self, dt)
	Lighting.update(self, dt)
	Drone.update(self, dt, input)  # 이번 tick에 내가 맞았는지 본 다음
	var inside: bool = layout.get("inside", false)  # 거점에는 시야각이 없다
	var eye := Senses.eye(self)
	for e in enemies:
		e.flare_t -= dt
		e.seen = e.hp > 0.0 and (inside or Senses.can_see(self, e.pos, e.flare_t > 0.0, eye))
	_update_extract(dt)
	if player.hp <= 0.0:
		_end("died")


## HUD가 그릴 값 묶음
func hud() -> Dictionary:
	var w = defs.get(player.slot)
	var melee: bool = w != null and Gunplay.melee(w.weapon)
	var loaded: String = player.ammo.get(player.slot, "")
	var target := Interact.target(self)
	var ride := Lift.riding(self)
	var progress := {}  # cancel: 취소 버튼으로 멈출 수 있음 (탈출은 구역에서 나가면 멈춘다)
	if player.reload_left > 0.0:
		progress = {"label": "재장전", "ratio": 1.0 - player.reload_left / float(w.weapon.reload_sec), "cancel": true}
	elif player.heal_left > 0.0:
		progress = {"label": "치료 중", "ratio": 1.0 - player.heal_left / Supplies.heal_sec(self, player.heal_item), "cancel": true}
	elif ride >= 0:
		var l: Dictionary = lifts[ride]
		progress = {"label": "%d층으로 이동 중" % (l.goal + 1), "ratio": (l.y - l.at) / (l.goal - l.at)}
	elif player.help_t > 0.0:
		progress = {"label": "일으키는 중", "ratio": player.help_t / Ally.raise_sec(self)}
	elif player.extract_t > 0.0:
		progress = {"label": "탈출 중", "ratio": player.extract_t / float(map_def.extract_hold_sec)}
	return {
		"hp": player.hp, "hp_max": float(rules.player.hp),
		"stamina": player.stamina, "stamina_max": float(rules.player.stamina), "sprinting": player.sprinting, "tired": player.tired,
		"time_left": time_left,
		"weapon": ("무기 없음" if not w else db.items[loadout.equipment[player.slot].id].name
				+ ("" if loaded == "" else " · " + db.items[loaded].short)),
		"melee": melee,
		"mag": int(player.mag.get(player.slot, 0)),
		"reserve": Supplies.reserve(self, w.weapon) if w and not melee else 0,
		"slot": player.slot, "weapons": player.mag.keys(),  # 들고 있는 무기의 칸, 장착한 무기의 칸들
		"can_roll": player.stamina >= float(rules.player.roll_stamina),
		"can_interact": target.ally or target.crate >= 0 or target.door >= 0 or target.npc >= 0 or target.station >= 0 or target.breaker >= 0 or (target.lift >= 0 and Lift.label(self, lifts[target.lift]) != Lift.BUSY),
		"interact_index": target.crate,
		"door": target.door,
		"lift": target.lift,
		"npc": target.npc,
		"station": target.station,
		"breaker": target.breaker,
		"interact_label": "일으키기" if target.ally else Lift.label(self, lifts[target.lift]) if target.lift >= 0 else stations[target.station].name if target.station >= 0 else "대화" if target.npc >= 0 else ("전원 내리기" if breakers[target.breaker].on else "전원 올리기") if target.breaker >= 0 else "" if target.door < 0 else ("닫기" if doors[target.door].open else "열기"),
		"search_ratio": player.search_t / crates[player.search].search_sec if player.search >= 0 else -1.0,
		"armed": player.trigger,
		"aim_story": player.aim_story, "story_pick": player.story_pick, "top_story": Gunplay.aim_top(self) if floor_of(player.pos) >= 0 else 0,
		"bleeding": player.bleeding,
		"status": _status(),
		"heal": Supplies.quick_state(self, Supplies.pick_heal(self)),
		"throw": Supplies.quick_state(self, Throwables.next(self)),
		"quick": Loadout.quick(loadout, db).map(func(id): return Supplies.quick_state(self, id)),
		"extract_vec": Vector2.ZERO if layout.extracts.is_empty() else (center(_nearest_extract()) if floor_of(player.pos) >= 0 else _way_up()) - flat(player.pos),
		"bag": "%d/%d" % [loadout.backpack.size(), Loadout.capacity(loadout, db, "backpack")],
		"progress": progress,
		"drone": Drone.hud(self),
		"ally": Ally.hud(self),
	}


func close() -> void:
	opened = -1
	trade = false


## 레이드 포기 = 사망 처리
func abandon() -> void:
	if outcome == "":
		_end("died")


# ---------- 탈출·종료 ----------

func _update_extract(dt: float) -> void:
	if not layout.extracts.is_empty() and player.pos.distance_to(center(_nearest_extract())) <= float(rules.extract_radius):
		player.extract_t += dt
		if player.extract_t >= float(map_def.extract_hold_sec):
			_end("extracted")
	else:
		player.extract_t = 0.0


func _end(result: String) -> void:
	outcome = result
	if result == "extracted":
		Drone.stow(self)  # 돌아오던 드론도 함께
	if not ally.is_empty():
		loadout.ally_rest = Ally.rest_raids(self)
		loadout.ally_loot = AllyBag.haul(self) if result == "extracted" and ally.hp > 0.0 else []
	# 탄창에 남은 탄은 배낭(없으면 주머니)으로 돌려놓는다. 자리가 없으면 버려진다.
	for slot in player.mag:
		Bag.return_rounds(self, player.ammo[slot], player.mag[slot])
		player.mag[slot] = 0


## 나, 적, 동료: 문간을 막거나 엘리베이터에 타는 사람 모두
func everyone() -> Array:
	return [player] + enemies + ([] if ally.is_empty() else [ally])


# ---------- 지도 위의 자리 ----------

func center(c: Vector2i) -> Vector2:
	return Vector2(c) + Vector2(0.5, 0.5)


## 몇 층인지 (0 = 1층, -1 = 지하 1층)
func floor_of(p: Vector2) -> int:
	return floori((p.y - (layout.size.y if p.y >= under_row else 0)) / rows)


## 땅이나 지하층의 바닥이 사이를 막아 소리도 안 들리는지: 지하는 층마다, 지상은 통째로 나뉜다
func apart(a: Vector2, b: Vector2) -> bool:
	return mini(floor_of(a), 0) != mini(floor_of(b), 0)


## 층을 뺀 평면 위치. 층을 넘는 거리(소리, 탈출 지점)는 이것으로 잰다
func flat(p: Vector2) -> Vector2:
	return Vector2(p.x, fposmod(p.y, rows))


## a에서 b로 가는 평면 방향과 거리. 층이 달라도 된다
func toward(a: Vector2, b: Vector2) -> Vector2:
	return flat(b) - flat(a)


## 몸을 delta만큼 움직인다. 층계참 한가운데(Grid.STEP)를 넘었으면 위아래층의 같은 자리로 옮기고 true
func step(actor: Dictionary, delta: Vector2, radius: float) -> bool:
	var from := Grid.cell_of(actor.pos)
	actor.pos = Grid.move_box(layout.walls, layout.size, actor.pos, delta, radius)
	var over := Vector2i(Grid.cell_of(actor.pos).x - from.x, 0)
	if over.x == 0 or Grid.side(layout.walls, layout.size, from, over) != Grid.STEP:
		return false
	actor.pos.y = fposmod(actor.pos.y + rows * over.x, layout.size.y)
	return true


func point_id(c: Vector2i) -> int:
	return c.y * layout.size.x + c.x


## 걸을 수 있는 칸을 이웃과 잇는다. 대각선은 네 칸 사이에 벽이 하나도 없을 때만. 층은 계단(Grid.walk)이 잇는다
func _build_paths() -> void:
	var w: PackedByteArray = layout.walls
	var size: Vector2i = layout.size
	var cells: Array[Vector2i] = []
	for i in w.size():
		if w[i] & 3 in [Grid.OPEN, Grid.GRASS]:
			var c := Vector2i(i % size.x, i / size.x)
			cells.append(c)
			_add_point(c)
	for c in cells:
		var i := point_id(c)
		if c.x < size.x - 1 and c.y % rows < rows - 1 and w[i] + w[i + 1] + w[i + size.x] + w[i + size.x + 1] == 0:  # 네 칸이 모두 빈 땅 (대부분)
			for n in [1, size.x, size.x + 1]:
				astar.connect_points(i, i + n)
			astar.connect_points(i + 1, i + size.x)
			continue
		_link(c)
	# 계단실의 맨 위아래층에는 아무도 못 서는 자리가 있다. 남겨 두면 거기로 가는 길을 찾느라 온 지도를 뒤진다
	for b in layout.get("buildings", []):
		for p in b.stairs:
			_clear_well(p, 0, b.floors)
		for k in b.rect.get_area() * maxi(0, MapGen.covered(b) - b.floors):  # 높은 창고의 위쪽은 바닥이 없다
			var id := point_id(b.rect.position + Vector2i(k % b.rect.size.x, k / b.rect.size.x % b.rect.size.y + (b.floors + k / b.rect.get_area()) * rows))
			if astar.has_point(id):
				astar.remove_point(id)
	for s in layout.get("under", {}).get("stairs", []):
		_clear_well(s.at, -s.deep, 1 - s.top)


func _add_point(c: Vector2i) -> void:
	astar.add_point(point_id(c), Vector3(c.x, floor_of(c) * 4.0, c.y % rows))


## 칸 c를 오른쪽, 아래 칸과 잇고, c가 왼쪽 위인 네 칸 사이에 아무것도 없으면 대각선 둘도 잇는다
func _link(c: Vector2i) -> void:
	var walk := func(from: Vector2i, dir: Vector2i) -> Vector2i: return Grid.walk(layout.walls, layout.size, rows, from, dir)
	var right: Vector2i = walk.call(c, Vector2i.RIGHT)
	var down: Vector2i = walk.call(c, Vector2i.DOWN)
	if down != c:
		_join(c, down)
	if right != c and walk.call(right, Vector2i.LEFT) == c:  # 지하 계단참에서 위층 바닥으로는 되돌아올 수 없다: 실제로 걷지 못하는 자리
		_join(c, right)
	var corner := c + Vector2i.ONE
	if right == c + Vector2i.RIGHT and down != c and walk.call(right, Vector2i.DOWN) == corner and walk.call(down, Vector2i.RIGHT) == corner:
		_join(c, corner)
		_join(right, down)


func _join(a: Vector2i, b: Vector2i) -> void:
	if astar.has_point(point_id(a)) and astar.has_point(point_id(b)):
		astar.connect_points(point_id(a), point_id(b))


## 낮은 엄폐물이 부서진 칸 c를 트고 길에 잇는다
func open_cell(c: Vector2i) -> void:
	Grid.put(layout.walls, layout.size, c, Grid.OPEN)
	var f := floor_of(c)
	if f > 0 and not sky.is_empty():  # 1층은 지금 지도를 그대로 쓴다 (Heights)
		Grid.put(sky[f].low, Vector2i(layout.size.x, rows), c - Vector2i(0, f * rows), Grid.OPEN)
	_add_point(c)
	for o in [Vector2i.ZERO, Vector2i.LEFT, Vector2i.UP, -Vector2i.ONE]:
		if astar.has_point(point_id(c + o)):
			_link(c + o)
	for dir in MapGen.SIDES:  # 적은 안 잠긴 닫힌 문도 열고 다닌다
		if Interact.door_at(self, c, dir).get("key", "-") == "":
			_join(c, c + dir)


## 계단실 p의 low층부터 high층 앞까지에서 밖으로 이어지지 않는 칸을 길에서 뺀다
func _clear_well(p: Vector2i, low: int, high: int) -> void:
	var shut := {}
	for f in range(low, high):
		for k in MapGen.WELL.x * MapGen.WELL.y:
			var id := point_id(p + Vector2i(k % MapGen.WELL.x, k / MapGen.WELL.x) + MapGen.origin(layout.size, rows, f))
			if astar.has_point(id):
				shut[id] = true
	var todo: Array = shut.keys().filter(func(id): return Array(astar.get_point_connections(id)).any(func(n): return not shut.has(n)))
	while not todo.is_empty():
		var id: int = todo.pop_back()
		if shut.erase(id):
			todo.append_array(Array(astar.get_point_connections(id)).filter(func(n): return shut.has(n)))
	for id in shut:
		astar.remove_point(id)


## 지하의 칸마다 땅까지 가장 짧은 길이 그 층을 떠나는 계단의 앞 {칸 번호: 평면 자리}. 계단마다 잇는 층이 달라 가까운 계단이 나가는 길이라는 법이 없다
func _map_exits() -> Dictionary:
	var out := {}
	var todo := []
	for s in layout.get("under", {}).get("stairs", []):
		if s.top == 0:
			todo.append(point_id(s.at + MapGen.WELL - Vector2i.ONE))  # 내려가는 줄의 첫 칸
			out[todo[-1]] = Vector2(s.at) + Vector2(1, MapGen.WELL.y)
	var i := 0
	while i < todo.size():
		var from := floor_of(Vector2(0, todo[i] / layout.size.x))
		for n in astar.get_point_connections(todo[i]):
			var c := Vector2(n % layout.size.x, n / layout.size.x)
			var here := floor_of(c)
			if out.has(n) or here >= 0 and not MapGen.wells(layout.under, 0).any(func(s): return Rect2(s.at, MapGen.WELL).has_point(c)):
				continue
			out[n] = out[todo[i]]
			if here != from:
				var s: Dictionary = MapGen.wells(layout.under, here).filter(func(o): return Rect2(o.at, MapGen.WELL).has_point(flat(c)))[0]
				out[n] = Vector2(s.at) + Vector2(1 if here < from else 3, MapGen.WELL.y)  # 서쪽 줄로 오르고 동쪽 줄로 내려간다
			todo.append(n)
		i += 1
	return out


# ---------- 화면에 보일 값 ----------

## 왼쪽 위에 보일 상태 한 줄 (가장 급한 것 하나)
func _status() -> String:
	if player.bleeding:
		return "⚠ 출혈"
	if player.numb_t > 0.0:
		return "진통제 %d초" % ceili(player.numb_t)
	if Loadout.overweight(loadout, db):
		return "⚠ 과적"
	return "풀숲에 숨음" if Senses.hidden(self) else ""


## 지하에서 땅으로 나가려면 먼저 갈 계단 앞 (평면 자리)
func _way_up() -> Vector2:
	if _exits.is_empty():
		_exits = _map_exits()
	return _exits.get(point_id(Grid.cell_of(player.pos)), flat(player.pos))


func _nearest_extract() -> Vector2i:
	var best: Vector2i = layout.extracts[0]
	for c in layout.extracts:
		if center(c).distance_to(flat(player.pos)) < center(best).distance_to(flat(player.pos)):
			best = c
	return best
