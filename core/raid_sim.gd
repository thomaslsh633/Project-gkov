## 레이드 1판 시뮬레이션. 씬·입력 장치·렌더링을 모르고 tick(dt, input)으로만 진행한다.
## 좌표: 지도 칸 단위 Vector2 (1칸 = 1m). 화면은 공개 상태를 읽어 그리고 events로 연출한다.
##
## input: { move: Vector2(길이 0~1. 걷기 구간이면 조용히 걷는다), aim: Vector2(길이 0~1. 조준 방향만 돌린다),
##          fire: bool(사격 버튼을 누르고 있음), interact, reload, heal, swap, roll, throw, cancel: bool (이번 프레임에 눌림) }
## 연사(weapon.trigger = "auto")는 누르는 동안 계속, 단발("semi")은 누를 때마다 한 발, 점사("burst")는 누르는 동안 몇 발씩 끊어서.
## 근접 무기는 누르는 동안 휘두른다.
## 총알은 즉시 맞지 않고 bullet_speed로 날아간다 (bullets). 옆으로 움직이거나 구르면 피할 수 있다.
## events(매 tick 새로 채움): {type: shot|swing|impact|player_hit|enemy_hit|enemy_died|opened|loot|bag_full|reload|heal|swap,
##   throw|explosion|beep|locked|unlocked|glass|lift, ...}
##   연출용 필드: shot{from, dir, by} / impact{at, dir, surface: "wall"|"ground"(사거리 끝)|"body"} / swing{from, dir, arc, reach}
##   explosion{at, radius} / beep{at} / locked·unlocked{name: 열쇠 이름} / glass{cell, dir(LEFT나 UP), at}: 창유리가 깨짐
##   enemy_hit{index, at, damage} / player_hit{damage, dir(총알이 날아온 방향)}
##   lift{index}: 엘리베이터 안에서 상호작용을 누름 (화면이 층 선택 창을 연다) / lift_blocked: 문간에 누가 서 있어 문이 못 닫힘
##   noise{at, kind: walk|step|talk|door|shot, volume: 0~1(가까울수록 1), up: 1 위층 | 0 | -1 아래층}: 보이지 않는 적이 낸 소리가 들림
## 수색이 끝나면 opened에 상자 번호가 들어가고, 화면은 transfer()로 칸을 옮긴 뒤 close()한다.
extends RefCounted

const Grid = preload("res://core/grid.gd")
const MapGen = preload("res://core/map_gen.gd")
const Inventory = preload("res://core/inventory.gd")
const Loadout = preload("res://core/loadout.gd")
const Combat = preload("res://core/combat.gd")
const Loot = preload("res://core/loot.gd")
const EnemyAI = preload("res://core/enemy_ai.gd")
const Throwables = preload("res://core/throwables.gd")
const Lift = preload("res://core/lift.gd")

const ENEMY_RADIUS := EnemyAI.RADIUS
const STEP_SEC := 0.5    # 달리는 발소리 간격
const WEAPON_SLOTS := ["primary", "secondary", "melee"]  # 교체 순서
const NOISE_GAP := 0.4   # 한 적의 소리는 이만큼(초)에 하나만 알린다. 더 큰 소리는 바로 (연사가 파형으로 뒤덮이지 않게)

var db: Dictionary
var map_def: Dictionary
var rules: Dictionary
var ctl: Dictionary      # rules.controls
var rng := RandomNumberGenerator.new()
var layout: Dictionary
var rows: int            # 한 층의 줄 수. 2층은 격자에서 rows줄 아래에 있다 (MapGen 참고)
var under_row := INF     # 지하의 첫 줄 (지하가 없으면 INF)
var astar := AStar3D.new()  # 길찾기 그물. 점 번호 = 칸 번호(point_id), 벽이 칸 사이에 있어 칸 단위 격자 길찾기로는 안 된다

var loadout: Dictionary  # 출격 사본. 소모·획득·내구도 변화가 여기에 쌓이고 탈출 시 그대로 정산된다
var time_left: float
var outcome := ""        # "" | "extracted" | "died"
var events: Array = []

var player := {}
var enemies: Array = []
var crates: Array = []   # {pos, table, items(null = 미개봉, 열면 스택 배열), search_sec, body, pile(버린 물건 더미)}
var opened := -1         # 전리품 창에 열린 상자 번호
var doors: Array = []    # 여닫는 문 {cell, dir(문이 선 경계), pos(문 한가운데), key(열쇠 아이템 id. 안 잠겼으면 빈 글자), open}
var lifts: Array = []    # 엘리베이터 (Lift.make)
var throws: Array = []   # 던진 물건 {id, pos, dir, left(더 날아갈 거리), dist(던진 거리), t(터지기까지), beeps}
var smokes: Array = []   # 연막 {pos, r, left(남은 시간)}
var cond: Dictionary     # 시간·날씨 (data/conditions.json). 빈 사전이면 맑은 낮과 같다
var bullets: Array = []  # 날아가는 총알 {pos, dir, speed, left(남은 사거리), w(무기), by(-1 플레이어, 0+ 적)}
var diff: Dictionary     # 난이도 배율 (RaidRules.difficulty 결과. 비우면 보통)
var _defs := {}          # 무기 칸 -> 부착물을 반영한 아이템 정의 (_fit_gun)


## layout을 주면 지도 생성을 건너뛴다 (테스트용 고정 지도)
func _init(p_db: Dictionary, map_id: String, p_loadout: Dictionary, seed: int, p_layout := {}, p_diff := {}, condition := {}) -> void:
	db = p_db
	cond = condition
	diff = p_diff if not p_diff.is_empty() else db.difficulty.normal
	map_def = p_layout.get("map", {}) if p_layout.has("map") else db.maps[map_id]  # 사격장은 배치에 지도 정의가 딸려 온다
	rules = db.rules
	ctl = rules.controls
	rng.seed = seed
	loadout = p_loadout.duplicate(true)
	time_left = float(map_def.time_limit_sec)
	layout = p_layout if not p_layout.is_empty() else MapGen.generate(map_def, rng, float(diff.enemy_count))

	rows = layout.get("rows", layout.size.y)
	if not layout.get("under", {}).is_empty():
		under_row = layout.size.y - rows
	_build_paths()
	lifts = layout.get("buildings", []).filter(func(b): return b.has("lift")).map(func(b): return Lift.make(b, rows))

	var pr: Dictionary = rules.player
	player = {
		"pos": _center(layout.spawn), "facing": Vector2.DOWN, "moving": false,
		"hp": float(pr.hp), "stamina": float(pr.stamina), "walking": false, "sprinting": false, "tired": false, "step_t": 0.0,
		"roll_left": 0.0, "roll_dir": Vector2.DOWN, "aiming": false, "trigger": false, "semi_done": false, "burst_left": 0, "focus": 0.0, "kick": 0.0,
		"slot": "", "mag": {}, "ammo": {}, "fire_cd": 0.0, "reload_left": 0.0,
		"heal_left": 0.0, "heal_item": "", "bleeding": false, "numb_t": 0.0, "search": -1, "search_t": 0.0, "extract_t": 0.0,
	}
	for slot in WEAPON_SLOTS:
		_fit_gun(slot)
		if _defs.has(slot):
			var ws: Dictionary = _weapon_def(slot).weapon
			player.ammo[slot] = "" if _melee(ws) else _pick_ammo(ws, "")
			player.mag[slot] = 0 if _melee(ws) else _take_ammo(player.ammo[slot], int(ws.mag_size))
			if player.slot == "":
				player.slot = slot

	for e in layout.enemies:
		var def: Dictionary = db.enemies[e.id]
		enemies.append({
			"id": e.id, "pos": _center(e.cell), "facing": Vector2.RIGHT.rotated(rng.randf() * TAU), "moving": false,
			"hp": float(def.hp) * float(diff.enemy_hp), "hp_max": float(def.hp) * float(diff.enemy_hp), "seen": false, "state": "patrol", "last_known": Vector2.ZERO, "path": [], "repath_t": 0.0,
			"wait_t": rng.randf_range(0.0, 2.0), "aim_t": 0.0, "fire_cd": 0.0, "reload_left": 0.0,
			"mag": int(db.items[def.weapon].weapon.mag_size), "bleeding": false, "say": "", "say_t": 0.0, "stride": 0.0, "noise_t": 0.0, "noise_r": 0.0, "door_t": 0.0,
			"armor_dur": float(db.items[def.armor].armor.durability) if def.has("armor") else 0.0,
		})
	for c in layout.crates:
		crates.append({"pos": _center(c.cell), "table": c.table, "items": null, "search_sec": float(map_def.crate_search_sec), "body": false})
	for d in layout.get("doors", []):
		doors.append({"cell": d.cell, "dir": d.dir, "pos": door_pos(d), "key": d.key, "open": d.get("open", false)})
		if d.key == "":  # 적은 닫힌 문도 열고 다닌다
			astar.connect_points(point_id(d.cell), point_id(d.cell + d.dir))


func tick(dt: float, input: Dictionary) -> void:
	events.clear()
	if outcome != "":
		return
	time_left -= dt
	if time_left <= 0.0:
		_end("died")
		return
	Lift.update(self, dt)
	_update_player(dt, input)
	for i in enemies.size():
		var e: Dictionary = enemies[i]
		if e.hp > 0.0 and e.bleeding:
			e.hp -= float(rules.bleed_dps) * dt
			if e.hp <= 0.0:
				_kill_enemy(i)
				continue
		if e.hp > 0.0 and EnemyAI.update(self, e, dt):  # AI는 쏠지만 정하고, 총알은 여기서 만든다
			var ew: Dictionary = db.items[db.enemies[e.id].weapon].weapon
			_shoot(e.pos, e.facing, Combat.with_ammo(ew, db.items[ew.ammo].ammo) if ew.has("ammo") else ew,
					float(rules.enemy_spread_mult) * float(diff.enemy_spread), i, float(diff.enemy_bullet_speed))
			noise(e, "shot")
	_update_bullets(dt)
	Throwables.update(self, dt)
	for e in enemies:
		e.seen = e.hp > 0.0 and can_see(e.pos)
	_update_extract(dt)
	if player.hp <= 0.0:
		_end("died")


## HUD가 그릴 값 묶음
func hud() -> Dictionary:
	var w = _weapon_def(player.slot)
	var melee: bool = w != null and _melee(w.weapon)
	var loaded: String = player.ammo.get(player.slot, "")
	var near_extract := _nearest_extract()
	var target := _interact_target()
	var ride := Lift.riding(self)
	var progress := {}  # cancel: 취소 버튼으로 멈출 수 있음 (탈출은 구역에서 나가면 멈춘다)
	if player.reload_left > 0.0:
		progress = {"label": "재장전", "ratio": 1.0 - player.reload_left / float(w.weapon.reload_sec), "cancel": true}
	elif player.heal_left > 0.0:
		progress = {"label": "치료 중", "ratio": 1.0 - player.heal_left / float(db.items[player.heal_item].consumable.use_sec), "cancel": true}
	elif ride >= 0:
		var l: Dictionary = lifts[ride]
		progress = {"label": "%d층으로 이동 중" % (l.goal + 1), "ratio": (l.y - l.at) / (l.goal - l.at)}
	elif player.extract_t > 0.0:
		progress = {"label": map_def.get("exit_progress", "탈출 중"), "ratio": player.extract_t / float(map_def.extract_hold_sec)}
	return {
		"hp": player.hp, "hp_max": float(rules.player.hp),
		"stamina": player.stamina, "stamina_max": float(rules.player.stamina), "sprinting": player.sprinting, "tired": player.tired,
		"time_left": time_left,
		"weapon": ("무기 없음" if not w else db.items[loadout.equipment[player.slot].id].name
				+ ("" if loaded == "" else " · " + db.items[loaded].short)),
		"melee": melee,
		"mag": int(player.mag.get(player.slot, 0)),
		"reserve": _reserve(w.weapon) if w and not melee else 0,
		"can_swap": player.mag.size() > 1,
		"can_roll": player.stamina >= float(rules.player.roll_stamina),
		"can_interact": target.crate >= 0 or target.door >= 0 or (target.lift >= 0 and Lift.label(self, lifts[target.lift]) != Lift.BUSY),
		"interact_index": target.crate,
		"door": target.door,
		"lift": target.lift,
		"interact_label": Lift.label(self, lifts[target.lift]) if target.lift >= 0 else "" if target.door < 0 else ("닫기" if doors[target.door].open else "열기"),
		"search_ratio": player.search_t / crates[player.search].search_sec if player.search >= 0 else -1.0,
		"armed": player.trigger,
		"bleeding": player.bleeding,
		"status": _status(),
		"heal": _quick_state(_pick_heal()),
		"throw": _quick_state(Throwables.next(self)),
		"quick": Loadout.quick(loadout, db).map(_quick_state),
		"extract_vec": (_center(near_extract) if floor_of(player.pos) >= 0 else _way_up()) - flat(player.pos),
		"bag": "%d/%d" % [loadout.backpack.size(), Loadout.capacity(loadout, db, "backpack")],
		"progress": progress,
	}


# ---------- 플레이어 ----------

func _update_player(dt: float, input: Dictionary) -> void:
	var p := player
	var pr: Dictionary = rules.player
	p.fire_cd = maxf(0.0, p.fire_cd - dt)
	if p.bleeding:
		p.hp -= float(rules.bleed_dps) * dt
	p.numb_t = maxf(0.0, p.numb_t - dt)
	p.kick = maxf(0.0, p.kick - float(ctl.kick_decay) * _handling("kick_decay_mult", 1.0) * dt)
	p.stamina = minf(float(pr.stamina), p.stamina + float(pr.stamina_regen) * dt)
	p.tired = p.tired and p.stamina < float(pr.sprint_recover)
	p.sprinting = false
	var move: Vector2 = input.get("move", Vector2.ZERO).limit_length(1.0)

	# 구르기: 재장전·치료·수색을 끊고, 구르는 동안은 다른 행동을 하지 않으며 총알이 스쳐 지나간다
	if input.get("roll", false) and p.roll_left <= 0.0 and p.stamina >= float(pr.roll_stamina):
		p.stamina -= float(pr.roll_stamina)
		p.roll_left = float(pr.roll_sec)
		p.roll_dir = move.normalized() if move.length() > float(ctl.move_dead) else p.facing
		p.reload_left = 0.0
		p.heal_left = 0.0
		p.search = -1
		p.trigger = false
		p.burst_left = 0
		opened = -1
		events.append({"type": "roll"})
	if p.roll_left > 0.0:
		p.roll_left -= dt
		_step_player(p.roll_dir * float(pr.roll_speed) * dt)
		p.facing = p.roll_dir
		p.moving = true
		p.focus = 0.0
		return

	# 이동: 걷기 구간은 느리고 조용하다, 달리면 발소리가 난다. 스틱을 끝까지 밀면 스태미나를 쓰며 전력질주하고, 바닥나면 어느 정도 찰 때까지 못 한다
	p.moving = move.length() > float(ctl.move_dead)
	p.walking = p.moving and move.length() < float(ctl.walk_zone)
	var hands_busy: bool = input.get("aim", Vector2.ZERO).length() >= float(ctl.aim_dead) or input.get("fire", false) or p.heal_left > 0.0
	p.sprinting = move.length() >= float(ctl.sprint_zone) and not p.tired and not hands_busy
	if p.sprinting:
		p.stamina = maxf(0.0, p.stamina - float(pr.sprint_stamina) * dt)  # 회복(stamina_regen)은 달리는 동안에도 더해진다
		p.tired = p.stamina == 0.0
	if p.moving:
		var speed := float(pr.move_speed) * (1.0 if p.numb_t > 0.0 else Loadout.speed_mult(loadout, db))  # 진통제: 무게를 잊는다
		speed *= float(pr.walk_mult) if p.walking else float(pr.sprint_mult) if p.sprinting else 1.0
		speed *= float(pr.heal_move_mult) if p.heal_left > 0.0 else 1.0
		_step_player(move.normalized() * speed * dt)
		p.facing = move.normalized()
		opened = -1
		p.step_t -= dt
		if not p.walking and p.step_t <= 0.0:
			p.step_t = STEP_SEC
			EnemyAI.hear(self, p.pos, float(pr.sprint_noise_range if p.sprinting else pr.step_noise_range))

	# 조준 스틱은 방향만 돌리고, 쏘는 것은 사격 버튼뿐이다 (방향을 돌리다 잘못 쏘지 않게)
	var w = _weapon_def(p.slot)
	var aim_in: Vector2 = input.get("aim", Vector2.ZERO).limit_length(1.0)
	var r := aim_in.length()
	p.aiming = r >= float(ctl.aim_dead)
	if p.aiming:
		p.facing = aim_in / r
	p.trigger = input.get("fire", false)
	if not p.trigger:
		p.semi_done = false
	var semi: bool = w != null and w.weapon.get("trigger", "auto") == "semi"
	var firing: bool = (p.trigger and not (semi and p.semi_done)) or p.burst_left > 0  # 점사는 버튼을 떼도 한 묶음을 끝까지 쏜다
	if p.aiming and not p.moving:
		p.focus = minf(1.0, p.focus + dt / (float(ctl.focus_sec) * _handling("focus_mult", 1.0)))
	elif p.moving:
		p.focus = maxf(0.0, p.focus - 2.0 * dt / float(ctl.focus_sec))

	if input.get("swap", false) and p.mag.size() > 1:
		var held := WEAPON_SLOTS.filter(func(s): return p.mag.has(s))  # 장착한 무기 칸만
		p.slot = held[(held.find(p.slot) + 1) % held.size()]
		p.reload_left = 0.0
		p.burst_left = 0
		events.append({"type": "swap"})
		w = _weapon_def(p.slot)

	var quick := _quick_id(input.get("quick", -1))
	if input.get("cancel", false):
		p.heal_left = 0.0
		p.reload_left = 0.0
	if p.heal_left > 0.0 and not (loadout.backpack + loadout.pouch).any(func(s): return s.id == p.heal_item):
		p.heal_left = 0.0  # 쓰던 약을 버렸으면 치료도 멈춘다
	if p.heal_left > 0.0:
		p.heal_left -= dt
		if p.heal_left <= 0.0:
			var med: Dictionary = db.items[p.heal_item].consumable
			_use_med(p.heal_item)
			p.hp = minf(float(pr.hp), p.hp + float(med.heal))
			if med.get("stop_bleed", false):
				p.bleeding = false
			p.numb_t = maxf(p.numb_t, float(med.get("numb_sec", 0.0)))
			events.append({"type": "heal"})
	elif _med_useful(quick) or (input.get("heal", false) and _pick_heal() != ""):
		p.heal_item = quick if _med_useful(quick) else _pick_heal()
		p.heal_left = float(db.items[p.heal_item].consumable.use_sec)
		p.burst_left = 0

	if w:
		var ws: Dictionary = w.weapon
		var melee := _melee(ws)
		if melee:
			pass
		elif p.reload_left > 0.0:
			p.reload_left -= dt
			if p.reload_left <= 0.0:
				var id := _pick_ammo(ws, p.ammo[p.slot])
				if id != p.ammo[p.slot]:  # 넣던 탄이 떨어져 다른 종류로 바꾼다: 탄창에 남은 탄은 꺼내 돌려놓는다
					_return_rounds(p.ammo[p.slot], p.mag[p.slot])
					p.mag[p.slot] = 0
					p.ammo[p.slot] = id
				p.mag[p.slot] += _take_ammo(id, int(ws.mag_size) - p.mag[p.slot])
		elif (input.get("reload", false) or (firing and p.mag[p.slot] == 0)) \
				and p.mag[p.slot] < int(ws.mag_size) and _pick_ammo(ws, p.ammo[p.slot]) != "":
			p.reload_left = float(ws.reload_sec)
			p.burst_left = 0
			events.append({"type": "reload"})
		if p.aiming or firing:
			var target := _auto_target(_reach(_gun(p.slot)))
			if target >= 0:
				p.facing = (enemies[target].pos - p.pos).normalized()
		if firing and p.reload_left <= 0.0 and p.heal_left <= 0.0 and p.fire_cd <= 0.0 and (melee or p.mag[p.slot] > 0):
			p.fire_cd = Combat.fire_interval(ws)
			p.semi_done = semi
			if melee:
				_swing(ws)
			else:
				p.mag[p.slot] -= 1
				if ws.get("trigger") == "burst":
					p.burst_left = (p.burst_left if p.burst_left > 0 else int(ws.burst_count)) - 1
					if p.mag[p.slot] == 0:
						p.burst_left = 0
					elif p.burst_left > 0:
						p.fire_cd = float(ws.burst_gap)
				var gun: Dictionary = loadout.equipment[p.slot]
				gun.dur = maxf(0.0, float(gun.dur) - float(rules.weapon_wear_per_shot))  # 쏠수록 닳아 퍼짐이 커진다
				_shoot(p.pos, p.facing, _gun(p.slot), _spread_mult(), -1)
				p.focus = maxf(0.0, p.focus - float(ctl.recoil_focus))  # 반동: 탄퍼짐이 다시 벌어진다
				p.kick = 1.0  # 쏠 때마다 순간적으로 확 벌어졌다 빠르게 돌아온다
				EnemyAI.hear(self, p.pos, float(ws.get("noise", INF)))  # 소음기면 들리는 거리가 짧다
		if p.aiming and ws.get("laser", false):  # 레이저가 닿은 자리를 본 적은 의심하고 찾아온다
			EnemyAI.notice(self, p.pos + p.facing * _trace(p.pos, p.facing, _reach(_gun(p.slot)), -1).dist)

	var lob: String = quick if quick != "" and db.items[quick].has("throw") else Throwables.next(self) if input.get("throw", false) else ""
	if lob != "" and p.heal_left <= 0.0:
		Throwables.launch(self, lob)

	# 상호작용: 한 번 누르면 수색을 시작하고, 움직이거나 쏘면 끊긴다 (조준 방향 돌리기는 괜찮다). 이미 수색한 곳은 바로 연다. 문은 걸어가면서도 여닫는다
	var interact: bool = input.get("interact", false)
	if p.search >= 0:
		if p.moving or firing or p.heal_left > 0.0 or _nearest_crate() != p.search:
			p.search = -1
		else:
			p.search_t += dt
			if p.search_t >= crates[p.search].search_sec:
				_open_crate(p.search)
	elif p.search == -2:
		if not interact:
			p.search = -1  # 버튼을 뗐으니 다시 열 수 있다
	elif interact and p.heal_left <= 0.0:
		var target := _interact_target()
		if target.door >= 0:
			_use_door(target.door)
		elif target.lift >= 0:
			Lift.use(self, target.lift)
		elif target.crate >= 0 and not p.moving:
			if crates[target.crate].items != null:
				_open_crate(target.crate)
			else:
				p.search = target.crate
				p.search_t = 0.0


## 탄퍼짐 배율: 움직이면 넓고, 멈춰서 겨누고 있으면 점점 좁아지며, 쏜 직후에는 잠깐 더 벌어진다
func _spread_mult() -> float:
	var move_mult := float(ctl.move_spread_mult) * _handling("move_spread_mult", 1.0)
	var base := lerpf(move_mult if player.moving else 1.0, float(ctl.still_spread_mult), player.focus)
	return base * (1.0 + player.kick * float(ctl.kick_spread) * _handling("kick_mult", 1.0)) * _wear_mult()


## 지금 든 총에 달린 부착물의 조작감 값 (Combat.HANDLING_*)
func _handling(key: String, default: float) -> float:
	var w = _weapon_def(player.slot)
	return float(w.weapon.get(key, default)) if w else default


## 지금 든 총이 닳은 만큼 퍼짐 배율
func _wear_mult() -> float:
	var st = loadout.equipment.get(player.slot) if player.slot != "" else null
	if st == null or not st.has("dur"):
		return 1.0
	return Combat.wear_spread(float(st.dur), Inventory.max_durability(db.items[st.id]), rules)


# ---------- 시야 ----------

## 가까운 원(near_radius) 안은 방향과 상관없이, 그 밖은 시야각·시야 거리 안만 보인다. 벽과 연막 뒤는 보이지 않는다.
func can_see(pos: Vector2) -> bool:
	var to: Vector2 = pos - player.pos
	var d: float = to.length()
	if d > _vision_range():
		return false
	if d > float(rules.vision.near_radius) and absf(player.facing.angle_to(to)) > _vision_half():
		return false
	return Grid.line_of_sight(layout.walls, layout.size, player.pos, pos) and not smoke_between(player.pos, pos)


## 시야 거리. 밤·안개에는 짧고, 어두울 때 손전등이 달린 총을 들면 다시 길어진다
func _vision_range() -> float:
	return float(rules.vision.range) * maxf(float(cond.get("vision", 1.0)), _handling("light", 0.0) if lit() else 0.0)


## 어두운 곳에서 손전등을 켜고 있는지 (든 총에 달려 있으면 늘 켜진다)
func lit() -> bool:
	return cond.get("dark", false) and _handling("light", 0.0) > 0.0


## 풀숲 안에 가만히 있는지
func hidden() -> bool:
	return not player.moving and Grid.at(layout.walls, layout.size, Grid.cell_of(player.pos)) == Grid.GRASS


## 적이 나를 알아보는 거리 배율: 밤·안개에는 짧고(손전등 불빛은 그대로 들킨다), 풀숲에 숨으면 더 짧다
func hide_mult() -> float:
	return (1.0 if lit() else float(cond.get("enemy_vision", 1.0))) * (float(rules.vision.grass_mult) if hidden() else 1.0)


## a와 b 사이를 연막이 가리는지
func smoke_between(a: Vector2, b: Vector2) -> bool:
	return not smokes.is_empty() and a.distance_to(b) > float(rules.vision.smoke_near) \
			and smokes.any(func(s): return Geometry2D.get_closest_point_to_segment(s.pos, a, b).distance_to(s.pos) < s.r)


## 적이 낸 소리가 나에게 들렸으면 사건으로 알린다. 보이는 적은 뺀다. 벽과 층은 소리를 막지 않고(땅은 막는다), 비가 오면 서로 덜 들린다. 움직이는 엘리베이터 안에서는 밖의 소리가 안 들린다
func noise(e: Dictionary, kind: String) -> void:
	var reach := float(rules.noise[kind]) * float(cond.get("enemy_hearing", 1.0))
	var d := flat(e.pos).distance_to(flat(player.pos))
	if d <= reach and not e.seen and not apart(e.pos, player.pos) and Lift.riding(self) < 0 and (e.noise_t <= 0.0 or reach > e.noise_r):
		e.noise_t = NOISE_GAP
		e.noise_r = reach
		events.append({"type": "noise", "at": e.pos, "kind": kind, "volume": 1.0 - d / reach, "up": signi(floor_of(e.pos) - floor_of(player.pos))})


## 시야각의 절반(라디안). 얼굴을 덮는 헬멧은 시야각을 좁힌다
func _vision_half() -> float:
	var helmet = loadout.equipment.get("helmet")
	var mult := 1.0 if helmet == null else float(db.items[helmet.id].armor.get("vision_mult", 1.0))
	return deg_to_rad(float(rules.vision.deg) * mult) / 2.0


## 보이는 영역의 경계: 플레이어에서 한 바퀴 광선을 쏴 벽이나 시야 끝에 닿는 점들(각도 순).
## 광선은 월드 기준 고정 각도로 쏜다. 바라보는 방향 기준으로 쏘면 돌 때마다 표본 위치가 바뀌어 벽 그림자가 떨린다.
## 시야각 경계 양쪽에 광선을 하나씩 더 쏴서 부채꼴 모서리를 또렷하게 한다.
func vision_polygon(rays := 360) -> PackedVector2Array:
	var near := float(rules.vision.near_radius)
	var far := _vision_range()
	var half := _vision_half()
	var base: float = player.facing.angle()
	var angles := []
	for i in rays:
		angles.append(-PI + TAU * i / rays)
	for edge in [-half, half]:
		angles.append_array([wrapf(base + edge - 0.001, -PI, PI), wrapf(base + edge + 0.001, -PI, PI)])
	angles.sort()
	var pts := PackedVector2Array()
	for a in angles:
		var d := Vector2.from_angle(a)
		var reach := far if absf(angle_difference(base, a)) <= half else near
		for s in smokes:
			var t := 0.0 if player.pos.distance_to(s.pos) < s.r else Grid.ray_circle(player.pos, d, s.pos, s.r)
			if t >= 0.0:
				reach = minf(reach, maxf(t, float(rules.vision.smoke_near)))
		pts.append(player.pos + d * Grid.ray(layout.walls, layout.size, player.pos, d, reach))
	return pts


## 자동 사격통제 장치(부착물)를 단 총만: 바라보는 방향 assist_deg 안에서 보이는 가장 가까운 적
func _auto_target(max_range: float) -> int:
	var best := -1
	var half := deg_to_rad(_handling("assist_deg", 0.0))
	if half <= 0.0:
		return best
	var best_d := max_range
	for i in enemies.size():
		var e: Dictionary = enemies[i]
		if e.hp <= 0.0:
			continue
		var to: Vector2 = e.pos - player.pos
		var d := to.length()
		if d < best_d and absf(player.facing.angle_to(to)) <= half \
				and Grid.line_of_sight(layout.walls, layout.size, player.pos, e.pos, Grid.OVER_COVER) and not smoke_between(player.pos, e.pos):
			best = i
			best_d = d
	return best


func _open_crate(i: int) -> void:
	var c: Dictionary = crates[i]
	if c.items == null:
		c.items = Loot.roll(db.loot_tables[c.table], rng).map(func(r): return Inventory.new_stack(db.items, r.id, int(r.qty)))
	opened = i
	player.search = -2  # 버튼을 뗄 때까지 다시 열지 않는다
	events.append({"type": "opened", "index": i})


## 상호작용 버튼이 쓸 것 하나 {crate, door, lift} (번호, -1 없음): 상자, 문, 엘리베이터 가운데 가장 가까운 것. 움직이는 동안에는 수색을 못 하니 상자는 맨 나중
func _interact_target() -> Dictionary:
	var found := {"crate": _nearest_crate(), "door": _near_door(), "lift": Lift.near(self)}
	var best := ""
	var best_d := INF
	for k in found:
		if found[k] >= 0:
			var d: float = Lift.gap(self, lifts[found[k]]) if k == "lift" else (INF if k == "crate" and player.moving else self[k + "s"][found[k]].pos.distance_to(player.pos))
			if best == "" or d < best_d:
				best = k
				best_d = d
	for k in found:
		if k != best:
			found[k] = -1
	return found


## 손이 닿는 가장 가까운 문의 번호 (-1 없음). 누가 문간에 서 있는 열린 문은 닫을 수 없으니 뺀다
func _near_door() -> int:
	var best := -1
	var best_d := float(rules.interact_range)
	for i in doors.size():
		var d: Dictionary = doors[i]
		var gap: float = d.pos.distance_to(player.pos)
		if gap > best_d or (d.open and in_doorway(d.pos, d.dir)):
			continue
		var side := signf((player.pos - d.pos).dot(Vector2(d.dir)))
		if Grid.line_of_sight(layout.walls, layout.size, player.pos, d.pos + Vector2(d.dir) * side * 0.3):  # 문 바로 앞까지 트여 있어야 한다
			best = i
			best_d = gap
	return best


## 문 한가운데 at, 문이 선 쪽 dir
func in_doorway(at: Vector2, dir: Vector2i) -> bool:
	for a in [player] + enemies:
		var body: float = float(rules.player.radius) if is_same(a, player) else ENEMY_RADIUS
		var off: Vector2 = (a.pos - at).abs()
		if dir.x == 0:
			off = Vector2(off.y, off.x)
		if a.hp > 0.0 and off.x < body + Grid.HALF and off.y < 0.5 + body:
			return true
	return false


## 문을 여닫는다. 잠겨 있으면 맞는 열쇠를 하나 쓰고 열고, 열쇠가 없으면 무엇이 필요한지 알린다
func _use_door(i: int) -> void:
	var d: Dictionary = doors[i]
	player.search = -2  # 버튼을 뗄 때까지 다시 여닫지 않는다
	if d.key != "":
		var name: String = db.items[d.key].name
		if Inventory.count(loadout.backpack + loadout.pouch, d.key) == 0:
			events.append({"type": "locked", "name": name})
			return
		_remove_carried(d.key, 1)
		d.key = ""
		astar.connect_points(point_id(d.cell), point_id(d.cell + d.dir))
		events.append({"type": "unlocked", "name": name})
	set_door(d, not d.open)
	EnemyAI.hear(self, d.pos, float(rules.player.step_noise_range))


func set_door(d: Dictionary, open: bool) -> void:
	d.open = open
	Grid.put_side(layout.walls, layout.size, d.cell, d.dir, Grid.OPEN if open else Grid.DOOR)


## 찾으러 갈 자리: at이 문 닫힌 엘리베이터 안이면 그 층의 문 앞 (안쪽은 갈 수 없어 건물을 빙 돌아 외벽 뒤로 간다)
func before_lift(at: Vector2) -> Vector2:
	var f := floor_of(at)
	for l in lifts:
		if f >= 0 and f < l.floors and Rect2(l.rect).has_point(flat(at)) and not (l.open and l.at == f):
			return Lift.door_pos(self, l, f) + Vector2(0, 0.5)
	return at


func door_pos(d: Dictionary) -> Vector2:
	return _center(d.cell) + Vector2(d.dir) * 0.5


## 칸 c의 way 쪽 경계에 선 문 (엘리베이터 문은 빼고. 없으면 빈 사전)
func door_at(c: Vector2i, way: Vector2i) -> Dictionary:
	for d in doors:
		if d.pos.is_equal_approx(_center(c) + Vector2(way) * 0.5):
			return d
	return {}


## a에서 b로 지나간 것(총알, 던진 물건, 근접 공격)이 창유리를 깬다. 지나간 창이 있으면 true
func break_glass(a: Vector2, b: Vector2, mine: bool) -> bool:
	var through := Grid.windows(layout.walls, layout.size, a, b)
	for w in through:
		if Grid.side(layout.walls, layout.size, w[0], w[1]) == Grid.WINDOW:
			shatter(w[0], w[1], mine)
	return not through.is_empty()


## 창유리 하나를 깬다. 내가 깬 소리는 총소리만큼 크다 (소음기를 달아도 들킨다)
func shatter(cell: Vector2i, dir: Vector2i, mine: bool) -> void:
	Grid.put_side(layout.walls, layout.size, cell, dir, Grid.SILL)
	var at := _center(cell) + Vector2(dir) * 0.5
	events.append({"type": "glass", "cell": cell, "dir": dir, "at": at})
	if mine:
		EnemyAI.hear(self, at)


## 창에서 칸 하나를 누름: 전리품 -> 배낭(가득이면 주머니), 배낭 -> 열린 상자(없으면 주머니), 주머니 -> 배낭
func transfer(from: String, index: int) -> Dictionary:
	if outcome != "" or (from == "loot" and opened < 0):
		return {"ok": false, "reason": "열린 상자 없음"}
	var src: Array = crates[opened].items if from == "loot" else loadout[from]
	if index < 0 or index >= src.size():
		return {"ok": false, "reason": "잘못된 칸"}
	var stack: Dictionary = src[index]
	var dests: Array = {"loot": ["backpack", "pouch"], "pouch": ["backpack"],
			"backpack": ["loot"] if opened >= 0 else ["pouch"]}[from]
	for to in dests:
		if to == "loot":
			crates[opened].items.append(stack)
		else:
			var added := Inventory.add(loadout[to], Loadout.capacity(loadout, db, to), db.items, stack)
			if not added.ok:
				continue
			loadout[to] = added.stacks
		src.remove_at(index)
		if from == "loot":
			events.append({"type": "loot", "id": stack.id, "name": db.items[stack.id].name, "qty": int(stack.qty)})
		return {"ok": true}
	events.append({"type": "bag_full"})
	return {"ok": false, "reason": "공간 부족"}


## 끌어 놓기: from의 index 칸을 to의 to_index 자리로 옮긴다. 같은 곳이면 순서만 바꾼다.
## 다른 칸으로 가면 같은 물건끼리 합쳐지고, 새 칸이 생기면 놓은 자리에 둔다.
func move(from: String, index: int, to: String, to_index: int) -> Dictionary:
	var src = _container(from)
	var dst = _container(to)
	if outcome != "" or src == null or dst == null:
		return {"ok": false, "reason": "열린 상자 없음"}
	if index < 0 or index >= src.size():
		return {"ok": false, "reason": "잘못된 칸"}
	var stack: Dictionary = src[index]
	if from == to:
		src.remove_at(index)
		src.insert(clampi(to_index, 0, src.size()), stack)
		return {"ok": true}
	if to == "loot":
		dst.insert(clampi(to_index, 0, dst.size()), stack)
	else:
		var added := Inventory.add(dst, Loadout.capacity(loadout, db, to), db.items, stack)
		if not added.ok:
			events.append({"type": "bag_full"})
			return {"ok": false, "reason": "공간 부족"}
		loadout[to] = added.stacks
		if added.stacks.size() > dst.size():
			loadout[to].insert(clampi(to_index, 0, loadout[to].size() - 1), loadout[to].pop_back())
	src.remove_at(index)
	if from == "loot":
		events.append({"type": "loot", "id": stack.id, "name": db.items[stack.id].name, "qty": int(stack.qty)})
	return {"ok": true}


## 버리기: 가방 칸의 물건을 발밑 더미(없으면 새로 만든 더미)에 내려놓는다. 다시 주울 수 있다.
func drop(from: String, index: int) -> Dictionary:
	if outcome != "" or not from in ["backpack", "pouch"] or index < 0 or index >= loadout[from].size():
		return {"ok": false, "reason": "버릴 수 없음"}
	var stack: Dictionary = loadout[from][index]
	loadout[from].remove_at(index)
	_put_down(stack)
	return {"ok": true}


func _put_down(stack: Dictionary) -> void:
	var pile := -1
	for i in crates.size():
		if crates[i].get("pile", false) and crates[i].pos.distance_to(player.pos) < 0.6:
			pile = i
	if pile < 0:
		crates.append({"pos": player.pos, "table": "", "items": [], "search_sec": 0.0, "body": false, "pile": true})
		pile = crates.size() - 1
	crates[pile].items.append(stack)
	events.append({"type": "dropped", "index": pile})


## 창에서 장비·부착물·퀵슬롯 바꾸기. method: Loadout의 함수 이름, args: 그 함수의 profile·db 뒤 인자. "loot" = 열린 상자, 없으면 발밑에 버리기.
## 총을 바꾼 칸은 넣어 둔 탄을 돌려놓고 빈 탄창으로 시작한다 (재장전해야 쏜다)
func gear(method: String, args: Array) -> Dictionary:
	if outcome != "":
		return {"ok": false, "reason": "레이드가 끝났습니다"}
	var p := loadout.duplicate()
	p.loot = crates[opened].items if opened >= 0 else []
	var r: Dictionary = Callable(Loadout, method).callv([p, db] + args)
	if not r.ok:
		return r
	loadout = r.profile
	if opened >= 0:
		crates[opened].items = loadout.loot
	else:
		loadout.loot.map(_put_down)
	loadout.erase("loot")
	if not method in ["equip", "unequip", "attach", "detach"]:
		return r
	var swapped: String = args[2] if method == "equip" else args[0] if method == "unequip" else ""
	if player.mag.has(swapped):
		_return_rounds(player.ammo[swapped], player.mag[swapped])
		player.mag.erase(swapped)
	WEAPON_SLOTS.map(_fit_gun)
	if not player.mag.has(player.slot):
		player.slot = WEAPON_SLOTS.filter(func(s): return player.mag.has(s)).reduce(func(a, b): return a if a != "" else b, "")
	player.reload_left = 0.0
	player.burst_left = 0
	return r


## 무기 칸의 수치를 부착물까지 넣어 다시 계산한다. 탄창이 작아졌으면 넘치는 탄을 돌려놓고, 빈 칸이면 지운다
func _fit_gun(slot: String) -> void:
	var st = loadout.equipment.get(slot)
	if st == null:
		_defs.erase(slot)
		player.mag.erase(slot)
		player.ammo.erase(slot)
		return
	var d: Dictionary = db.items[st.id].duplicate()
	if d.weapon.has("mag_size"):
		d.weapon = Combat.apply_mods(d.weapon, st.get("mods", {}).values().map(func(m): return db.items[m].mod))
	_defs[slot] = d
	if not player.mag.has(slot):
		player.mag[slot] = 0
		player.ammo[slot] = ""
	var extra: int = player.mag[slot] - int(d.weapon.get("mag_size", 0))
	if extra > 0:
		player.mag[slot] -= extra
		_return_rounds(player.ammo[slot], extra)


func _container(name: String):
	if name == "loot":
		return crates[opened].items if opened >= 0 else null
	return loadout[name] if name in ["backpack", "pouch"] else null


func close() -> void:
	opened = -1


## 레이드 포기 = 사망 처리
func abandon() -> void:
	if outcome == "":
		_end("died")


## 지금 쏘면 맞는 곳. 무기가 없으면 빈 사전.
## {pos: 탄이 닿는 곳, enemy: 맞는 적(-1 없음), aiming,
##  spread_deg: 지금 탄퍼짐, left/right: 탄퍼짐 양쪽 경계선이 닿는 곳, look: 카메라를 더 내미는 거리, laser}
func aim() -> Dictionary:
	if _weapon_def(player.slot) == null:
		return {}
	var gun := _gun(player.slot)
	var rng_m := _reach(gun)
	var dir: Vector2 = player.facing
	var target := _auto_target(rng_m)
	if target >= 0:
		dir = (enemies[target].pos - player.pos).normalized()
	if _melee(gun):  # 근접: 휘두르는 부채꼴 그대로
		var arc := float(gun.arc_deg)
		return {"pos": player.pos + dir * rng_m, "enemy": target, "aiming": player.aiming, "spread_deg": arc,
			"left": player.pos + dir.rotated(deg_to_rad(-arc / 2.0)) * rng_m, "right": player.pos + dir.rotated(deg_to_rad(arc / 2.0)) * rng_m}
	var t := _trace(player.pos, dir, rng_m, -1)
	var spread := float(gun.spread_deg) * _spread_mult()
	var edges := []
	for side in [-0.5, 0.5]:
		var d := dir.rotated(deg_to_rad(spread * side))
		var reach := Grid.ray(layout.walls, layout.size, player.pos, d, rng_m, Grid.OVER_COVER)
		edges.append(player.pos + d * (minf(reach, t.dist) if t.hit >= 0 else reach))  # 적에게 닿으면 거기서 끝난다
	return {"pos": player.pos + dir * t.dist, "enemy": maxi(t.hit, -1),
		"aiming": player.aiming, "look": _handling("look_ahead", 0.0), "laser": gun.get("laser", false),
		"spread_deg": spread, "left": edges[0], "right": edges[1]}


# ---------- 사격 ----------

## 총알을 하나 날린다. shooter: -1 = 플레이어, 그 외 = 적 인덱스
func _shoot(from: Vector2, facing: Vector2, w: Dictionary, spread_mult: float, shooter: int, speed_mult := 1.0) -> void:
	var dir := facing
	for i in int(w.get("pellets", 1)):  # 산탄총은 한 번에 여러 알
		dir = facing.rotated(deg_to_rad(float(w.spread_deg) * spread_mult) * rng.randf_range(-0.5, 0.5))
		bullets.append({"pos": from, "dir": dir, "speed": float(w.bullet_speed) * speed_mult, "left": float(w.range), "w": w, "by": shooter})
	events.append({"type": "shot", "from": from, "dir": dir if int(w.get("pellets", 1)) == 1 else facing, "by": shooter})


## 총알을 이번 tick만큼 움직인다. 지나는 구간에서 처음 닿는 대상(또는 벽)에 맞고 사라진다.
func _update_bullets(dt: float) -> void:
	var flying := []
	for b in bullets:
		var step := minf(float(b.speed) * dt, float(b.left))
		var t := _trace(b.pos, b.dir, step, b.by, Grid.OVER_COVER - (float(b.w.range) - float(b.left)))
		if t.hit == -1:
			_hit_player(b.w, b.dir)
		elif t.hit >= 0:
			_hit_enemy(t.hit, b.w)
		var stop: Vector2 = b.pos + b.dir * t.dist
		var through := break_glass(b.pos, stop + b.dir * 0.02, b.by == -1)
		if t.hit != -2 or t.dist < step - 0.001:
			# 위층 창밖은 보여 주지 않는다(결정): 허공이라 총알은 창에서 사라진다
			if t.hit != -2 or not through or floor_of(b.pos) == 0:
				_impact(b, stop, "wall" if t.hit == -2 else "body")
			continue
		b.pos += b.dir * step
		b.left -= step
		if b.left > 0.01:
			flying.append(b)
		else:  # 사거리 끝: 바닥에 떨어진다
			_impact(b, b.pos, "ground")
	bullets = flying


## 총알이 멈춘 자리. by·speed·flown(날아온 거리)은 화면이 남은 궤적을 마저 그리는 데 쓴다
func _impact(b: Dictionary, at: Vector2, surface: String) -> void:
	events.append({"type": "impact", "at": at, "dir": b.dir, "surface": surface, "by": b.by, "speed": b.speed,
		"flown": float(b.w.range) - float(b.left) + b.pos.distance_to(at)})


## 근접 공격: 바라보는 쪽 부채꼴(arc_deg) 안, 사거리 안의 보이는 적 모두에게 맞는다. 소리는 작다.
func _swing(ws: Dictionary) -> void:
	events.append({"type": "swing", "from": player.pos, "dir": player.facing, "arc": float(ws.arc_deg), "reach": _reach(ws)})
	for i in enemies.size():
		var to: Vector2 = enemies[i].pos - player.pos
		if enemies[i].hp > 0.0 and to.length() <= _reach(ws) \
				and absf(player.facing.angle_to(to)) <= deg_to_rad(float(ws.arc_deg)) / 2.0 \
				and Grid.line_of_sight(layout.walls, layout.size, player.pos, enemies[i].pos):
			_hit_enemy(i, ws)
	break_glass(player.pos, player.pos + player.facing * (Grid.ray(layout.walls, layout.size, player.pos, player.facing, _reach(ws)) + 0.02), true)
	EnemyAI.hear(self, player.pos, float(rules.player.step_noise_range))


## 광선이 처음 닿는 곳까지의 거리와 맞은 대상. hit: -2 없음(벽·사거리 끝), -1 플레이어, 0+ 적
## cover_from: 여기서부터 낮은 엄폐물에 막힌다 (날아온 총알은 이미 날아온 거리를 뺀다)
func _trace(from: Vector2, dir: Vector2, max_range: float, shooter: int, cover_from := Grid.OVER_COVER) -> Dictionary:
	var end := Grid.ray(layout.walls, layout.size, from, dir, max_range, cover_from)
	var hit := -2
	if shooter == -1:
		for i in enemies.size():
			if enemies[i].hp <= 0.0:
				continue
			var t := Grid.ray_circle(from, dir, enemies[i].pos, ENEMY_RADIUS)
			if t >= 0.0 and t < end:
				end = t
				hit = i
	elif player.roll_left <= 0.0:  # 구르는 중에는 맞지 않는다
		var t := Grid.ray_circle(from, dir, player.pos, float(rules.player.radius))
		if t >= 0.0 and t < end:
			end = t
			hit = -1
	return {"dist": end, "hit": hit}


func _hit_player(w: Dictionary, dir: Vector2) -> void:
	var slot := "helmet" if rng.randf() < float(rules.headshot_chance) else "armor"
	var armor_stack = loadout.equipment.get(slot)
	var armor = db.items[armor_stack.id].armor if armor_stack != null else null
	var r := Combat.hit(w, armor_stack, armor, rules)
	if armor_stack != null:
		armor_stack.dur = r.armor_dur
	player.hp -= r.damage * float(diff.enemy_damage)
	player.extract_t = 0.0
	player.heal_left = 0.0  # 피격되면 치료가 끊긴다
	events.append({"type": "player_hit", "damage": r.damage, "dir": dir})
	if not player.bleeding and _rolls_bleed(w):
		player.bleeding = true
		events.append({"type": "bleed"})


func _hit_enemy(index: int, w: Dictionary) -> void:
	var e: Dictionary = enemies[index]
	var def: Dictionary = db.enemies[e.id]
	var armor = db.items[def.armor].armor if def.has("armor") else null
	var r := Combat.hit(w, {"dur": e.armor_dur} if armor else null, armor, rules)
	e.armor_dur = maxf(0.0, r.armor_dur)
	e.hp -= r.damage
	if e.state != "attack":
		e.state = "search"
		e.last_known = player.pos
		EnemyAI.path_to(self, e, player.pos)
	events.append({"type": "enemy_hit", "index": index, "at": e.pos, "damage": r.damage})
	if e.hp <= 0.0:
		_kill_enemy(index)
	elif not e.bleeding and _rolls_bleed(w):
		e.bleeding = true


func _kill_enemy(index: int) -> void:
	var e: Dictionary = enemies[index]
	crates.append({"pos": e.pos, "table": db.enemies[e.id].drop_table, "items": null, "search_sec": float(map_def.body_search_sec), "body": true, "enemy": index})
	events.append({"type": "enemy_died", "index": index})


## 출혈 확률은 탄의 bleed. 0이면 난수를 쓰지 않는다 (근접 무기 등)
func _rolls_bleed(w: Dictionary) -> bool:
	return float(w.get("bleed", 0.0)) > 0.0 and rng.randf() < float(w.bleed)


# ---------- 탈출·종료 ----------

func _update_extract(dt: float) -> void:
	if player.pos.distance_to(_center(_nearest_extract())) <= float(rules.extract_radius):
		player.extract_t += dt
		if player.extract_t >= float(map_def.extract_hold_sec):
			_end("extracted")
	else:
		player.extract_t = 0.0


func _end(result: String) -> void:
	outcome = result
	# 탄창에 남은 탄은 배낭(없으면 주머니)으로 돌려놓는다. 자리가 없으면 버려진다.
	for slot in player.mag:
		_return_rounds(player.ammo[slot], player.mag[slot])
		player.mag[slot] = 0


# ---------- 도우미 ----------

func _center(c: Vector2i) -> Vector2:
	return Vector2(c) + Vector2(0.5, 0.5)


## 몇 층인지 (0 = 1층, -1 = 지하)
func floor_of(p: Vector2) -> int:
	return -1 if p.y >= under_row else floori(p.y / rows)


## 하나는 지하, 하나는 지상인지
func apart(a: Vector2, b: Vector2) -> bool:
	return (a.y >= under_row) != (b.y >= under_row)


## 층을 뺀 평면 위치. 층을 넘는 거리(소리, 탈출 지점)는 이것으로 잰다
func flat(p: Vector2) -> Vector2:
	return Vector2(p.x, fposmod(p.y, rows))


## 몸을 delta만큼 움직인다. 층계참 한가운데(Grid.STEP)를 넘었으면 위아래층의 같은 자리로 옮기고 true
func step(actor: Dictionary, delta: Vector2, radius: float) -> bool:
	var from := Grid.cell_of(actor.pos)
	actor.pos = Grid.move_box(layout.walls, layout.size, actor.pos, delta, radius)
	var over := Vector2i(Grid.cell_of(actor.pos).x - from.x, 0)
	if over.x == 0 or Grid.side(layout.walls, layout.size, from, over) != Grid.STEP:
		return false
	actor.pos.y = fposmod(actor.pos.y + rows * over.x, layout.size.y)
	return true


## 나를 쫓던 적은 내가 오르내린 계단으로 따라온다
func _step_player(delta: Vector2) -> void:
	if step(player, delta, float(rules.player.radius)):
		for e in enemies:
			if e.state == "attack":
				e.last_known = player.pos


func point_id(c: Vector2i) -> int:
	return c.y * layout.size.x + c.x


## 걸을 수 있는 칸을 이웃과 잇는다. 대각선은 네 칸 사이에 벽이 하나도 없을 때만. 층은 계단(Grid.walk)이 잇는다
func _build_paths() -> void:
	var w: PackedByteArray = layout.walls
	var size: Vector2i = layout.size
	var cells: Array[Vector2i] = []
	for y in size.y:
		for x in size.x:
			var c := Vector2i(x, y)
			if not Grid.is_wall(w, size, c):
				cells.append(c)
				astar.add_point(point_id(c), Vector3(x, floor_of(c) * 4.0, y % rows))
	for c in cells:
		var down := Grid.walk(w, size, rows, c, Vector2i.DOWN)
		if down != c:
			astar.connect_points(point_id(c), point_id(down))
		for dir in [Vector2i.RIGHT, Vector2i.LEFT]:
			var side := Grid.walk(w, size, rows, c, dir)
			if side != c and dir.x > 0:
				astar.connect_points(point_id(c), point_id(side))
			var corner: Vector2i = c + dir + Vector2i.DOWN
			if side == c + dir and down != c and Grid.walk(w, size, rows, side, Vector2i.DOWN) == corner and Grid.walk(w, size, rows, down, dir) == corner:
				astar.connect_points(point_id(c), point_id(corner))


func _melee(ws: Dictionary) -> bool:
	return ws.get("class") == "melee"


## 무기가 닿는 거리. 근접은 적의 몸 반지름만큼 더 닿는다
func _reach(ws: Dictionary) -> float:
	return float(ws.range) + (ENEMY_RADIUS if _melee(ws) else 0.0)


func _weapon_def(slot: String):
	return _defs.get(slot)


## 지금 쏘면 나갈 무기 수치: 부착물 + 장전한 탄
func _gun(slot: String) -> Dictionary:
	var ws: Dictionary = _defs[slot].weapon
	return ws if player.ammo[slot] == "" else Combat.with_ammo(ws, db.items[player.ammo[slot]].ammo)


## 왼쪽 위에 보일 상태 한 줄 (가장 급한 것 하나)
func _status() -> String:
	if player.bleeding:
		return "⚠ 출혈"
	if player.numb_t > 0.0:
		return "진통제 %d초" % ceili(player.numb_t)
	if Loadout.overweight(loadout, db):
		return "⚠ 과적"
	return "풀숲에 숨음" if hidden() else ""


func _nearest_crate() -> int:
	var best := -1
	var best_d := float(rules.interact_range)
	for i in crates.size():
		var c: Dictionary = crates[i]
		var d: float = c.pos.distance_to(player.pos)
		if d <= best_d and (c.items == null or not c.items.is_empty()) and Grid.line_of_sight(layout.walls, layout.size, player.pos, c.pos):  # 얇은 벽 너머로는 손이 안 닿는다
			best = i
			best_d = d
	return best


## 지하에서 가장 가까운 올라가는 계단 앞 (평면 자리)
func _way_up() -> Vector2:
	var at: Array = layout.under.stairs.map(func(p): return Vector2(p) + Vector2(1, MapGen.WELL.y))
	return at.reduce(func(a, b): return a if a.distance_to(flat(player.pos)) <= b.distance_to(flat(player.pos)) else b)


func _nearest_extract() -> Vector2i:
	var best: Vector2i = layout.extracts[0]
	for c in layout.extracts:
		if _center(c).distance_to(flat(player.pos)) < _center(best).distance_to(flat(player.pos)):
			best = c
	return best


func _ammo_count(id: String) -> int:
	return Inventory.count(loadout.backpack, id) + Inventory.count(loadout.pouch, id)


## 예비탄: 배낭·주머니의 구경이 맞는 탄 전부
func _reserve(ws: Dictionary) -> int:
	var n := 0
	for s in loadout.backpack + loadout.pouch:
		if Combat.ammo_fits(db.items, ws, s.id):
			n += int(s.qty)
	return n


## 넣을 탄: 지금 넣은 종류가 남아 있으면 그것, 아니면 기본 탄, 아니면 배낭·주머니 앞쪽부터 구경이 맞는 탄. 없으면 ""
## (탄 고르는 버튼을 따로 두지 않는다: 모바일 조작 한계. 원하는 탄만 챙겨 가면 그 탄을 쓴다)
func _pick_ammo(ws: Dictionary, loaded: String) -> String:
	if loaded != "" and _ammo_count(loaded) > 0:
		return loaded
	if _ammo_count(ws.ammo) > 0:
		return ws.ammo
	for s in loadout.backpack + loadout.pouch:
		if Combat.ammo_fits(db.items, ws, s.id):
			return s.id
	return ""


## 탄창의 탄을 배낭(없으면 주머니)으로 돌려놓는다. 자리가 없으면 발밑에 내려놓는다 (레이드가 끝났으면 버려진다)
func _return_rounds(id: String, n: int) -> void:
	if n <= 0 or id == "":
		return
	var stack := Inventory.new_stack(db.items, id, n)
	for c in ["backpack", "pouch"]:
		var added := Inventory.add(loadout[c], Loadout.capacity(loadout, db, c), db.items, stack)
		if added.ok:
			loadout[c] = added.stacks
			return
	if outcome == "":
		_put_down(stack)


## 배낭 -> 주머니 순서로 최대 n발을 꺼내고 꺼낸 수를 돌려준다
func _take_ammo(id: String, n: int) -> int:
	var take := mini(n, _ammo_count(id))
	_remove_carried(id, take)
	return take


func _remove_carried(id: String, n: int) -> void:
	var left := n
	for c in ["backpack", "pouch"]:
		var k := mini(left, Inventory.count(loadout[c], id))
		if k > 0:
			loadout[c] = Inventory.remove(loadout[c], id, k).stacks
			left -= k


## 약을 한 번 쓴다. 여러 번 쓰는 약(uses)은 남은 횟수(dur)만 줄이고, 쓰다 만 것부터 쓴다
func _use_med(id: String) -> void:
	if not db.items[id].consumable.has("uses"):
		_remove_carried(id, 1)
		return
	var used = null
	for s in loadout.backpack + loadout.pouch:
		if s.id == id and (used == null or s.dur < used.dur):
			used = s
	used.dur -= 1.0
	if used.dur <= 0.0:
		for c in ["backpack", "pouch"]:
			loadout[c].erase(used)


## 치료 버튼이 쓸 물건: 모자란 체력을 채우는 것 중 가장 작은 것, 모두 모자라면 가장 큰 것. 쓸 데가 없으면 ""
## 피를 흘리면 출혈을 멈추는 물건만 고른다 (체력이 가득해도 버튼이 켜진다). 효과만 있는 약은 그 효과가 필요할 때:
## 지혈대는 피를 흘리면 가장 먼저, 진통제는 다친 데 없이 무게로 느려졌을 때
func _pick_heal() -> String:
	var need: float = float(rules.player.hp) - player.hp
	var slowed: bool = need <= 0.0 and not player.bleeding and player.numb_t <= 0.0 and Loadout.speed_mult(loadout, db) < 1.0
	for s in loadout.backpack + loadout.pouch:
		var med: Dictionary = db.items[s.id].get("consumable", {})
		if med.get("heal", 1) <= 0 and ((player.bleeding and med.get("stop_bleed", false)) or (slowed and med.has("numb_sec"))):
			return s.id
	if need <= 0.0 and not player.bleeding:
		return ""
	var best := ""
	var best_heal := 0.0
	for s in loadout.backpack + loadout.pouch:
		if db.items[s.id].get("consumable", {}).get("heal", 0) <= 0:
			continue
		if player.bleeding and not db.items[s.id].consumable.get("stop_bleed", false):
			continue
		var h := float(db.items[s.id].consumable.heal)
		var covers: bool = h >= need
		var best_covers: bool = best_heal >= need
		if best == "" or (covers and (not best_covers or h < best_heal)) or (not covers and not best_covers and h > best_heal):
			best = s.id
			best_heal = h
	return best


## 치료·투척·퀵슬롯 버튼 글자: 짧은 이름과 들고 있는 개수 (여러 번 쓰는 약은 남은 횟수)
func _count_label(id: String) -> String:
	var n := 0
	for s in loadout.backpack + loadout.pouch:
		if s.id == id:
			n += int(s.get("dur", s.qty))
	return "%s %d" % [db.items[id].short, n]


# ---------- 퀵슬롯 ----------

## 누른 퀵슬롯의 물건. 비었거나 들고 있지 않으면 ""
func _quick_id(i: int) -> String:
	var id: String = Loadout.quick(loadout, db)[i] if i >= 0 else ""
	return id if _ammo_count(id) > 0 else ""


## 지금 써서 얻는 것이 있는 약인지
func _med_useful(id: String) -> bool:
	var med: Dictionary = db.items.get(id, {}).get("consumable", {})
	return (float(med.get("heal", 0)) > 0.0 and player.hp < float(rules.player.hp)) or (med.get("stop_bleed", false) and player.bleeding) \
			or (med.has("numb_sec") and player.numb_t <= 0.0)


## 치료·투척·퀵슬롯 버튼에 보일 것 {id, label, enabled, throw}. 빈 칸은 {}
func _quick_state(id: String) -> Dictionary:
	if id == "":
		return {}
	var held := _ammo_count(id) > 0
	return {"id": id, "label": _count_label(id), "throw": db.items[id].has("throw"), "enabled": held and (db.items[id].has("throw") or _med_useful(id))}
