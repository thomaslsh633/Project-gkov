## 내 캐릭터의 한 tick: 입력(RaidSim의 input)을 구르기 → 이동 → 조준 → 무기 교체 → 치료 → 재장전·사격 → 투척 → 상호작용 순서로 처리한다. sim = RaidSim.
## 여기서는 언제 하는지만 정하고, 쏘고 맞히는 것은 gunplay.gd, 탄과 약은 supplies.gd, 문과 상자는 interact.gd가 한다.
extends RefCounted

const Combat = preload("res://core/combat.gd")
const Lighting = preload("res://core/lighting.gd")
const Loadout = preload("res://core/loadout.gd")
const EnemyAI = preload("res://core/enemy_ai.gd")
const Throwables = preload("res://core/throwables.gd")
const Lift = preload("res://core/lift.gd")
const Gunplay = preload("res://core/gunplay.gd")
const Interact = preload("res://core/interact.gd")
const Bag = preload("res://core/bag.gd")
const Supplies = preload("res://core/supplies.gd")
const Ally = preload("res://core/ally.gd")

const STEP_SEC := 0.5    # 달리는 발소리 간격


static func update(sim, dt: float, input: Dictionary) -> void:
	var p: Dictionary = sim.player
	var pr: Dictionary = sim.rules.player
	p.fire_cd = maxf(0.0, p.fire_cd - dt)
	if p.bleeding:
		p.hp -= float(sim.rules.bleed_dps) * float(sim.rules.me.bleed) * dt
	p.numb_t = maxf(0.0, p.numb_t - dt)
	p.kick = maxf(0.0, p.kick - float(sim.ctl.kick_decay) * Gunplay.handling(sim, "kick_decay_mult", 1.0) * dt)
	p.stamina = minf(float(pr.stamina), p.stamina + float(pr.stamina_regen) * dt)
	p.tired = p.tired and p.stamina < float(pr.sprint_recover)
	p.sprinting = false
	var move: Vector2 = input.get("move", Vector2.ZERO).limit_length(1.0)

	if _roll(sim, dt, input, move):
		return
	_walk(sim, dt, input, move)

	# 조준 스틱은 방향만 돌리고, 쏘는 것은 사격 버튼뿐이다 (방향을 돌리다 잘못 쏘지 않게)
	var w = sim.defs.get(p.slot)
	var aim_in: Vector2 = input.get("aim", Vector2.ZERO).limit_length(1.0)
	var r := aim_in.length()
	p.aiming = r >= float(sim.ctl.aim_dead)
	p.push = inverse_lerp(float(sim.ctl.aim_dead), 1.0, r) if p.aiming else 1.0
	if p.aiming:
		p.facing = aim_in / r
	p.trigger = input.get("fire", false)
	if input.get("raise", 0) != 0 and (p.aiming or p.trigger) and sim.floor_of(p.pos) >= 0:
		p.story_pick = clampi(p.aim_story + input.raise, 0, Gunplay.aim_top(sim))
	if not p.trigger:
		p.semi_done = false
	var semi: bool = w != null and w.weapon.get("trigger", "auto") == "semi"
	var firing: bool = (p.trigger and not (semi and p.semi_done)) or p.burst_left > 0  # 점사는 버튼을 떼도 한 묶음을 끝까지 쏜다
	if p.aiming and not p.moving:
		p.focus = minf(1.0, p.focus + dt / (float(sim.ctl.focus_sec) * Gunplay.handling(sim, "focus_mult", 1.0)))
	elif p.moving:
		p.focus = maxf(0.0, p.focus - 2.0 * dt / float(sim.ctl.focus_sec))

	var pick: String = input.get("weapon", "")
	if input.get("swap", false) and p.mag.size() > 1:
		var held := Bag.WEAPON_SLOTS.filter(func(s): return p.mag.has(s))  # 장착한 무기 칸만
		pick = held[(held.find(p.slot) + 1) % held.size()]
	if pick != p.slot and p.mag.has(pick):
		p.slot = pick
		p.reload_left = 0.0
		p.burst_left = 0
		sim.events.append({"type": "swap"})
		w = sim.defs.get(p.slot)

	var quick := Supplies.quick_id(sim, input.get("quick", -1))
	if input.get("cancel", false):
		p.heal_left = 0.0
		p.reload_left = 0.0
	_heal(sim, dt, input, quick)
	if w:
		_use_weapon(sim, dt, input, w.weapon, firing, semi)
	var lob: String = quick if quick != "" and sim.db.items[quick].has("throw") else Throwables.next(sim) if input.get("throw", false) else ""
	if lob != "" and p.heal_left <= 0.0:
		Throwables.launch(sim, lob, input.get("reach", 1.0))
	if input.get("ally", false):
		Ally.command(sim)
	_interact(sim, dt, input, firing)


## 구르기: 재장전·치료·수색을 끊고, 구르는 동안은 다른 행동을 하지 않으며 총알이 스쳐 지나간다. 구르는 중이면 true
static func _roll(sim, dt: float, input: Dictionary, move: Vector2) -> bool:
	var p: Dictionary = sim.player
	var pr: Dictionary = sim.rules.player
	if input.get("roll", false) and p.roll_left <= 0.0 and p.stamina >= float(pr.roll_stamina):
		p.stamina -= float(pr.roll_stamina)
		p.roll_left = float(pr.roll_sec)
		p.roll_dir = move.normalized() if move.length() > float(sim.ctl.move_dead) else p.facing
		p.reload_left = 0.0
		p.heal_left = 0.0
		p.search = -1
		p.help_t = 0.0
		p.trigger = false
		p.burst_left = 0
		sim.opened = -1
		sim.events.append({"type": "roll"})
	if p.roll_left <= 0.0:
		return false
	p.roll_left -= dt
	_step(sim, p.roll_dir * float(pr.roll_speed) * dt)
	p.facing = p.roll_dir
	p.moving = true
	p.focus = 0.0
	return true


## 이동: 걷기 구간은 느리고 조용하다, 달리면 발소리가 난다. 스틱을 끝까지 밀면 스태미나를 쓰며 전력질주하고, 바닥나면 어느 정도 찰 때까지 못 한다
static func _walk(sim, dt: float, input: Dictionary, move: Vector2) -> void:
	var p: Dictionary = sim.player
	var pr: Dictionary = sim.rules.player
	p.moving = move.length() > float(sim.ctl.move_dead)
	p.walking = p.moving and move.length() < float(sim.ctl.walk_zone)
	var hands_busy: bool = input.get("aim", Vector2.ZERO).length() >= float(sim.ctl.aim_dead) or input.get("fire", false) or p.heal_left > 0.0
	p.sprinting = move.length() >= float(sim.ctl.sprint_zone) and not p.tired and not hands_busy
	if p.sprinting:
		p.stamina = maxf(0.0, p.stamina - float(pr.sprint_stamina) * dt)  # 회복(stamina_regen)은 달리는 동안에도 더해진다
		p.tired = p.stamina == 0.0
	if p.moving:
		var speed := float(pr.move_speed) * (1.0 if p.numb_t > 0.0 else Loadout.speed_mult(sim.loadout, sim.db))  # 진통제: 무게를 잊는다
		speed *= float(pr.walk_mult) if p.walking else float(pr.sprint_mult) if p.sprinting else 1.0
		speed *= float(pr.heal_move_mult) if p.heal_left > 0.0 else 1.0
		_step(sim, move.normalized() * speed * dt)
		p.facing = move.normalized()
		sim.opened = -1
		p.step_t -= dt
		if not p.walking and p.step_t <= 0.0:
			p.step_t = STEP_SEC
			EnemyAI.hear(sim, p.pos, float(pr.sprint_noise_range if p.sprinting else pr.step_noise_range))


## 치료: 누른 약(quick)이 먼저, 아니면 치료 버튼이 알아서 고른 약
static func _heal(sim, dt: float, input: Dictionary, quick: String) -> void:
	var p: Dictionary = sim.player
	if p.heal_left > 0.0 and not (sim.loadout.backpack + sim.loadout.pouch).any(func(s): return s.id == p.heal_item):
		p.heal_left = 0.0  # 쓰던 약을 버렸으면 치료도 멈춘다
	if p.heal_left > 0.0:
		p.heal_left -= dt
		if p.heal_left <= 0.0:
			var med: Dictionary = sim.db.items[p.heal_item].consumable
			Supplies.use_med(sim, p.heal_item)
			p.hp = minf(float(sim.rules.player.hp), p.hp + Supplies.heal_amount(sim, p.heal_item))
			if med.get("stop_bleed", false):
				p.bleeding = false
			p.numb_t = maxf(p.numb_t, float(med.get("numb_sec", 0.0)))
			sim.events.append({"type": "heal"})
	elif Supplies.med_useful(sim, quick) or (input.get("heal", false) and Supplies.pick_heal(sim) != ""):
		_start_heal(sim, quick if Supplies.med_useful(sim, quick) else Supplies.pick_heal(sim))


static func _start_heal(sim, id: String) -> void:
	sim.player.heal_item = id
	sim.player.heal_left = Supplies.heal_sec(sim, id)
	sim.player.burst_left = 0


static func _start_reload(sim, ws: Dictionary) -> void:
	sim.player.reload_left = float(ws.reload_sec)
	sim.player.burst_left = 0
	sim.events.append({"type": "reload"})


## 가방 창에서 고른 칸(at: Loadout.at의 자리)의 물건을 쓴다: 약은 치료를 시작하고, 탄은 그 탄으로 장전하고, 투척물은 바라보는 쪽으로 던진다. 결과는 {ok, reason}
static func use(sim, at: Dictionary) -> Dictionary:
	var p: Dictionary = sim.player
	var stack = Loadout.at(sim.loadout, at)
	if sim.outcome != "" or stack == null:
		return {"ok": false, "reason": "쓸 수 없음"}
	var def: Dictionary = sim.db.items[stack.id]
	if def.has("consumable"):
		if not Supplies.med_useful(sim, stack.id):
			return {"ok": false, "reason": "지금은 필요 없습니다"}
		_start_heal(sim, stack.id)
	elif def.has("throw"):
		Throwables.launch(sim, stack.id)
	elif def.has("ammo"):
		var guns := [p.slot, "primary", "secondary"].filter(func(s): return sim.defs.has(s) and Combat.ammo_fits(sim.db.items, sim.defs[s].weapon, stack.id))  # 든 총 먼저
		if guns.is_empty():
			return {"ok": false, "reason": "맞는 총이 없습니다"}
		var slot: String = guns[0]
		if p.ammo[slot] == stack.id and p.mag[slot] >= int(sim.defs[slot].weapon.mag_size):
			return {"ok": false, "reason": "탄창이 가득 찼습니다"}
		if p.ammo[slot] != stack.id:
			Bag.return_rounds(sim, p.ammo[slot], p.mag[slot])
			p.mag[slot] = 0
			p.ammo[slot] = stack.id
		p.slot = slot
		_start_reload(sim, sim.defs[slot].weapon)
	else:
		return {"ok": false, "reason": "쓸 수 없음"}
	return {"ok": true}


## 든 무기 ws: 재장전, 쏘기, 휘두르기. firing: 이번에 쏘려는지, semi: 한 발씩 쏘는 무기인지
static func _use_weapon(sim, dt: float, input: Dictionary, ws: Dictionary, firing: bool, semi: bool) -> void:
	var p: Dictionary = sim.player
	var melee := Gunplay.melee(ws)
	if melee:
		pass
	elif p.reload_left > 0.0:
		p.reload_left -= dt
		if p.reload_left <= 0.0:
			var id := Supplies.pick_ammo(sim, ws, p.ammo[p.slot])
			if id != p.ammo[p.slot]:  # 넣던 탄이 떨어져 다른 종류로 바꾼다: 탄창에 남은 탄은 꺼내 돌려놓는다
				Bag.return_rounds(sim, p.ammo[p.slot], p.mag[p.slot])
				p.mag[p.slot] = 0
				p.ammo[p.slot] = id
			p.mag[p.slot] += Supplies.take_ammo(sim, id, int(ws.mag_size) - p.mag[p.slot])
	elif (input.get("reload", false) or (firing and p.mag[p.slot] == 0)) \
			and p.mag[p.slot] < int(ws.mag_size) and Supplies.pick_ammo(sim, ws, p.ammo[p.slot]) != "":
		_start_reload(sim, ws)
	Gunplay.assist(sim, dt, p.aiming or p.trigger or firing)  # 단발총은 쏜 뒤에도 누르고 있는 동안 계속 돈다
	if firing and p.reload_left <= 0.0 and p.heal_left <= 0.0 and p.fire_cd <= 0.0 and (melee or p.mag[p.slot] > 0):
		p.fire_cd = Combat.fire_interval(ws)
		p.semi_done = semi
		if melee:
			Gunplay.swing(sim, ws)
		else:
			p.mag[p.slot] -= 1
			if ws.get("trigger") == "burst":
				p.burst_left = (p.burst_left if p.burst_left > 0 else int(ws.burst_count)) - 1
				if p.mag[p.slot] == 0:
					p.burst_left = 0
				elif p.burst_left > 0:
					p.fire_cd = float(ws.burst_gap)
			var gun: Dictionary = sim.loadout.equipment[p.slot]
			gun.dur = maxf(0.0, float(gun.dur) - float(sim.rules.weapon_wear_per_shot))  # 쏠수록 닳아 퍼짐이 커진다
			Gunplay.shoot(sim, p.pos, p.facing, Gunplay.loaded(sim, p.slot), Gunplay.spread_mult(sim), -1, 1.0, p.slope)
			p.focus = maxf(0.0, p.focus - float(sim.ctl.recoil_focus))  # 반동: 탄퍼짐이 다시 벌어진다
			p.kick = 1.0  # 쏠 때마다 순간적으로 확 벌어졌다 빠르게 돌아온다
			EnemyAI.hear_shot(sim, p.pos, float(ws.get("noise", INF)), p.pos)  # 소음기면 들리는 거리가 짧다
	if p.aiming and ws.get("laser", false):  # 레이저가 닿은 자리를 본 적은 의심하고 찾아온다
		EnemyAI.notice(sim, Gunplay.laser_spot(sim))


## 상호작용: 한 번 누르면 수색(쓰러진 동료 앞이면 일으키기)을 시작하고, 움직이거나 쏘면 끊긴다 (조준 방향 돌리기는 괜찮다). 이미 수색한 곳은 바로 연다. 문은 걸어가면서도 여닫는다
static func _interact(sim, dt: float, input: Dictionary, firing: bool) -> void:
	var p: Dictionary = sim.player
	var interact: bool = input.get("interact", false)
	if p.help_t > 0.0:
		if p.moving or firing or p.heal_left > 0.0 or not Ally.helpable(sim):
			p.help_t = 0.0
		else:
			p.help_t += dt
			if p.help_t >= Ally.raise_sec(sim):
				p.help_t = 0.0
				Ally.raise_up(sim)
	elif p.search >= 0:
		if p.moving or firing or p.heal_left > 0.0 or Interact.nearest_crate(sim) != p.search:
			p.search = -1
		else:
			p.search_t += dt
			if p.search_t >= sim.crates[p.search].search_sec:
				Interact.open_crate(sim, p.search)
	elif p.search == -2:
		if not interact:
			p.search = -1  # 버튼을 뗐으니 다시 열 수 있다
	elif interact and p.heal_left <= 0.0:
		var target := Interact.target(sim)
		if target.ally:
			p.help_t = 0.0 if p.moving else dt
		elif target.door >= 0:
			Interact.use_door(sim, target.door)
		elif target.lift >= 0:
			Lift.use(sim, target.lift)
		elif target.breaker >= 0:
			p.search = -2  # 버튼을 뗄 때까지 다시 올리고 내리지 않는다
			Lighting.flip(sim, target.breaker)
		elif target.npc >= 0:
			Interact.talk(sim, target.npc)
		elif target.station >= 0:
			p.search = -2  # 버튼을 뗄 때까지 다시 쓰지 않는다
			sim.events.append({"type": "station", "index": target.station})
		elif target.crate >= 0 and not p.moving:
			if sim.crates[target.crate].items != null:
				Interact.open_crate(sim, target.crate)
			else:
				p.search = target.crate
				p.search_t = 0.0


## 나를 쫓던 적은 내가 오르내린 계단으로 따라온다
static func _step(sim, delta: Vector2) -> void:
	if sim.step(sim.player, delta, float(sim.rules.player.radius)):
		for e in sim.enemies:
			if e.aim_t > 0.0 and not e.aerial and not e.mate:
				e.last_known = sim.player.pos
