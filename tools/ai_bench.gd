extends SceneTree
## 적 AI 측정: 봇이 폐공장을 돌아다니며 싸운다. 적의 수치나 AI를 바꾼 뒤 전과 후를 비교할 때 쓴다 (docs/ai-plan.md 7장의 표).
## 봇은 죽지도 물러서지도 않으므로 절대값이 아니라 차이로 본다.
##   GUN=rifle_r5 SEC=40 REACH=28 godot --headless --path . --script res://tools/ai_bench.gd     (SEC: 걸리는 시간, ALLY=scout: 동료와 함께)

const DataRegistry = preload("res://systems/data_registry.gd")
const RaidSim = preload("res://core/raid_sim.gd")
const SaveCodec = preload("res://core/save_codec.gd")
const Inventory = preload("res://core/inventory.gd")
const EnemyAI = preload("res://core/enemy_ai.gd")
const Cover = preload("res://core/cover.gd")
const Ally = preload("res://core/ally.gd")
const Gunplay = preload("res://core/gunplay.gd")

const DT := 1.0 / 30.0
const SCREEN := [20, 15, 13, 14, 20, 20, 26, 19, 16, 18, 26, 21]  # 지도의 0°, 30°, …에서 조준할 때 화면에 보이는 거리(m). shortcut: 16:9 화면에서 잰 값, 카메라를 바꾸면 다시 잰다
const QUIET := 6.0  # 이만큼(초) 아무도 나를 못 보면 교전이 끝난 것으로 센다

var db: Dictionary
var reach := float(OS.get_environment("REACH")) if OS.has_environment("REACH") else 18.0  # 봇이 쏘기 시작하는 거리. 28이면 내 시야 끝


func _initialize() -> void:
	db = DataRegistry.load_db("res://data").db
	var gun := OS.get_environment("GUN") if OS.has_environment("GUN") else "rifle_r5"
	var limit := float(OS.get_environment("SEC")) if OS.has_environment("SEC") else 40.0
	var lived := {}      # 적 종류 -> 나를 본 뒤 버틴 시간들
	var hurt := []       # 교전마다 받은 피해
	var crowd := []      # 교전마다 나를 본 적의 수
	var died := {}       # 쓰러진 거리 [가까움, 중간, 멂] -> [모두, 나를 한 번도 못 쏘고 쓰러짐]
	var fired_at := []   # 나를 쏜 거리
	var at_once := {}    # 동시에 나를 보는 적의 수 -> tick 수
	var first := {"모두": 0, "못 본 적": 0, "못 본 적이 맞힘": 0}
	var shielded := 0
	var unaware := 0
	var overlap := 0
	var alert := 0
	var silent := []     # 둘 이상과 싸우는 동안 내가 자리를 뜨지 않았는데 아무도 쏘지 않은 시간들
	var round_ := {"시작": 0, "도착": 0}  # 옆으로 돌기
	var acts := {"견제": 0, "달아남": 0, "수류탄": 0, "동료가 맞음": 0}
	var floors := {"내가 쓰러뜨림": 0, "위에서 쏨": 0, "아래에서 쏨": 0, "맞음": 0.0}  # 층이 다른 싸움
	var blast := 0.0     # 수류탄에 맞은 피해 (봇은 피하지 않으므로 교전당 피해에서 뺀다)
	var mate := {"준 피해": 0.0, "쓰러뜨림": 0, "쓰러짐": 0, "쓴 탄": 0}  # 동료의 몫
	var ticks := []
	var raids := 0
	var t0 := Time.get_ticks_msec()
	while Time.get_ticks_msec() - t0 < limit * 1000.0:
		var sim = _raid(raids, gun)
		var rng := RandomNumberGenerator.new()
		rng.seed = raids
		raids += 1
		var me := {"path": [], "pos": sim.player.pos, "repath_t": 0.0}
		var began := {}
		var fired := {}   # 이미 쏜 적
		var blind := []   # 못 본 적의 첫 발
		var react := 0.0
		var quiet := QUIET
		var damage := 0.0
		var foes := {}    # 이번 교전에서 나를 본 적
		var hush := 0.0
		var hush_at: Vector2 = sim.player.pos
		for i in 30 * 150:
			sim.player.hp = float(db.rules.player.hp)
			sim.player.bleeding = false
			sim.player.extract_t = 0.0
			sim.time_left = 500.0
			var foe = _target(sim)
			react = react + DT if foe != null else 0.0
			for e in sim.enemies:
				e.shown = _shown(sim, e)
			var was: Array = sim.enemies.map(func(e): return [e.hp, e.seen, e.get("act", "")])
			var before: Array = sim.bullets.duplicate()
			var t := Time.get_ticks_usec()
			sim.tick(DT, _input(sim, me, foe if react > 0.35 else null, rng, i))
			if not sim.ally.is_empty():
				mate["쓰러짐"] += int(sim.events.any(func(ev): return ev.type == "ally" and ev.what == "down"))
				sim.ally.down = minf(sim.ally.down, 9.0)
				if sim.ally.hp <= 0.0 and sim.enemies.all(func(e): return e.hp <= 0.0 or e.state != "attack"):  # 봇 대신: 싸움이 끝나면 일으킨다
					sim.ally.raises = 9
					Ally.raise_up(sim)
				mate["쓴 탄"] += sim.events.filter(func(ev): return ev.type == "shot" and ev.by == Gunplay.ALLY).size()
				for ev in sim.events:
					if ev.type == "enemy_hit" and ev.by == Gunplay.ALLY:
						mate["준 피해"] += ev.damage
						mate["쓰러뜨림"] += int(sim.enemies[ev.index].hp <= 0.0)
			ticks.append((Time.get_ticks_usec() - t) / 1000.0)
			var seeing := 0
			for k in sim.enemies.size():
				var e: Dictionary = sim.enemies[k]
				if e.hp <= 0.0 and was[k][0] > 0.0:
					var gap: float = sim.toward(sim.player.pos, e.pos).length()
					var band: String = ["10m 안", "10~18m", "18m 밖"][int(gap > 10.0) + int(gap > 18.0)]
					floors["내가 쓰러뜨림"] += int(sim.floor_of(e.pos) != sim.floor_of(sim.player.pos))
					died.get_or_add(band, [0, 0])[0] += 1
					died[band][1] += int(not fired.has(k))
				if e.hp <= 0.0:
					if was[k][0] > 0.0 and not began.has(k):
						unaware += 1
					elif was[k][0] > 0.0:
						lived.get_or_add(e.id, []).append(i * DT - began[k])
					began.erase(k)
					continue
				if e.get("act") != was[k][2]:
					round_["시작"] += 1 if e.act == "flank" else 0
					round_["도착"] += 1 if was[k][2] == "flank" and e.act == "peek" else 0
					var what: String = {"pin": "견제", "flee": "달아남", "lob": "수류탄"}.get(e.act, "")
					if what != "":
						acts[what] += 1
				if e.aim_t > 0.0 and not began.has(k):
					began[k] = i * DT
				if e.aim_t > 0.0:
					foes[k] = true
				elif e.state == "patrol":
					began.erase(k)
					fired.erase(k)
				if e.aim_t > 0.0:
					seeing += 1
				if e.state != "patrol":
					alert += 1
					overlap += sim.enemies.filter(func(o): return not is_same(o, e) and o.hp > 0.0 and o.state != "patrol" and o.pos.distance_to(e.pos) < 0.6).size()
			var booms: Array = sim.events.filter(func(ev): return ev.type == "explosion")
			var near := func(at: Vector2) -> bool: return booms.any(func(b): return b.at.distance_to(at) <= b.radius)
			for ev in sim.events:
				if ev.type == "shot" and ev.by >= 0:
					if sim.enemies[ev.by].get("act") != "pin":
						fired_at.append(sim.toward(sim.enemies[ev.by].pos, sim.player.pos).length())
						var over: int = sim.floor_of(sim.enemies[ev.by].pos) - sim.floor_of(sim.player.pos)
						floors["위에서 쏨"] += int(over > 0)
						floors["아래에서 쏨"] += int(over < 0)
					if sim.enemies[ev.by].get("act") != "pin" and not Cover.hits(sim, sim.player.pos, sim.enemies[ev.by].pos):
						shielded += 1
					if not fired.has(ev.by):
						fired[ev.by] = true
						first["모두"] += 1
						if not was[ev.by][1]:
							first["못 본 적"] += 1
							blind.append_array(sim.bullets.filter(func(b): return b.by == ev.by and not before.any(func(o): return is_same(o, b))))
				elif ev.type == "player_hit" and near.call(sim.player.pos):
					blast += ev.damage
				elif ev.type == "player_hit":
					damage += ev.damage
					if before.any(func(b): return b.lofty and b.slope != 0.0 and b.by >= 0 and b.dir.is_equal_approx(ev.dir)):
						floors["맞음"] += ev.damage
				elif ev.type == "enemy_hit" and near.call(ev.at):
					acts["동료가 맞음"] += 1
			if sim.events.any(func(ev): return ev.type == "player_hit"):  # 맞혀서 사라진 총알 가운데 못 본 적의 첫 발이 있는지
				first["못 본 적이 맞힘"] += blind.filter(func(b): return not sim.bullets.any(func(o): return is_same(o, b)) \
						and Geometry2D.get_closest_point_to_segment(sim.player.pos, b.pos, b.pos + b.dir * b.speed * DT).distance_to(sim.player.pos) <= float(db.rules.player.radius)).size()
			blind = blind.filter(func(b): return sim.bullets.any(func(o): return is_same(o, b)))
			at_once[seeing] = at_once.get(seeing, 0) + 1
			hush += DT
			if sim.player.pos.distance_to(hush_at) > 4.0 or sim.enemies.filter(func(e): return e.hp > 0.0 and e.state == "attack").size() < 2:
				hush = 0.0
				hush_at = sim.player.pos
			elif sim.events.any(func(ev): return ev.type == "shot" and ev.by >= 0):
				silent.append(hush)
				hush = 0.0
			quiet = 0.0 if seeing > 0 else quiet + DT
			if quiet > QUIET and damage > 0.0:
				hurt.append(damage)
				crowd.append(foes.size())
				damage = 0.0
			if quiet > QUIET:
				foes = {}
			if sim.outcome != "":
				break
	var all := []
	for id in lived:
		all.append_array(lived[id])
	var busy := 0
	var pair := 0
	for n in at_once:
		busy += at_once[n] if n > 0 else 0
		pair += at_once[n] if n > 1 else 0
	print("%s, 레이드 %d번" % [gun, raids])
	print("  나를 본 뒤 버틴 시간: 모두 %s초 (%d명) %s | 나를 알아보기 전에 죽음 %d%%" % [_mid(all), all.size(), lived.keys().map(func(id): return "%s %s" % [id, _mid(lived[id])]), 100 * unaware / maxi(1, unaware + all.size())])
	print("  교전당 피해: 중앙 %s, 큰 10%%의 경계 %s (%d번) | 교전당 적 %s명, 큰 10%%의 경계 %s명 | 둘 이상이 동시에 봄 %d%%" % [_mid(hurt), _mid(hurt, 0.9), hurt.size(), _mid(crowd), _mid(crowd, 0.9), 100 * pair / maxi(1, busy)])
	print("  반격도 못 하고 쓰러짐: %s | 나를 쏜 거리 중앙 %sm, 먼 10%%의 경계 %sm" % [", ".join(["10m 안", "10~18m", "18m 밖"].filter(func(b): return died.has(b)).map(func(b): return "%s %d%% (%d명)" % [b, 100 * died[b][1] / died[b][0], died[b][0]])), _mid(fired_at), _mid(fired_at, 0.9)])
	print("  적마다 첫 발 %s | 내 총알은 반블록에 걸리는 자리에서 쏨 %d | 겹침 %.1f%%" % [first, shielded, 100.0 * overlap / maxi(1, alert)])
	print("  둘 이상과 싸울 때 총소리가 끊긴 시간: 큰 1%%의 경계 %s초, 최대 %s초 | 옆으로 돌기 %s" % [_mid(silent, 0.99), _mid(silent, 1.0), round_])
	print("  %s, 수류탄 피해 %d" % [acts, blast])
	print("  층이 다른 싸움 %s (모두 쓰러뜨림 %d, 모두 맞음 %d)" % [floors, died.values().reduce(func(n, v): return n + v[0], 0), hurt.reduce(func(n, v): return n + v, 0.0)])
	if OS.has_environment("ALLY"):
		print("  동료: %s" % mate)
	print("  한 tick: 보통 %s, 99%% %s, 최대 %s ms" % [_mid(ticks), _mid(ticks, 0.99), _mid(ticks, 1.0)])
	quit()


func _raid(seed: int, gun: String):
	var eq: Dictionary = SaveCodec.new_profile(db).equipment
	eq.primary = Inventory.new_stack(db.items, gun, 1)
	eq.bag = Inventory.new_stack(db.items, "bag_large", 1)
	var pack := []
	for k in 6:
		pack.append(Inventory.new_stack(db.items, db.items[gun].weapon.ammo, 60))
	return RaidSim.new(db, "factory", {"equipment": eq, "backpack": pack, "pouch": [], "ally": OS.get_environment("ALLY")}, seed)


func _shown(sim, e: Dictionary) -> bool:
	var to: Vector2 = sim.toward(sim.player.pos, e.pos)
	return to.length() < SCREEN[posmod(roundi(rad_to_deg(to.angle()) / 30.0), 12)]


func _target(sim):
	var best = null
	var best_d := reach
	for e in sim.enemies:
		var d: float = sim.toward(sim.player.pos, e.pos).length()
		if e.hp > 0.0 and e.seen and d < best_d and _shown(sim, e) and Cover.hits(sim, sim.player.pos, e.pos):
			best = e
			best_d = d
	return best


## 보이는 적이 있으면 옆걸음 치며 쏘고, 없으면 상자를 찾아 걷는다
func _input(sim, me: Dictionary, foe, rng: RandomNumberGenerator, i: int) -> Dictionary:
	if foe != null:
		var aim: Vector2 = sim.toward(sim.player.pos, foe.pos).normalized().rotated(rng.randfn(0.0, 0.045))
		return {"aim": aim, "fire": i % 3 != 0, "move": aim.orthogonal() * (0.6 if (i / 40) % 2 else -0.6)}
	me.pos = sim.player.pos
	while not me.path.is_empty() and sim.flat(me.path[0]).distance_to(sim.flat(me.pos)) < 0.12:
		me.path.pop_front()
	if me.path.is_empty():
		EnemyAI.path_to(sim, me, sim.crates[rng.randi() % sim.crates.size()].pos)
	var input := {"move": Vector2.ZERO if me.path.is_empty() else (sim.flat(me.path[0]) - sim.flat(me.pos)).normalized() * 0.9}
	var door: int = sim.hud().door
	input.interact = i % 4 == 0 and door >= 0 and not sim.doors[door].open and not me.path.is_empty()
	return input


func _mid(a: Array, q := 0.5) -> String:
	if a.is_empty():
		return "-"
	a.sort()
	return "%.2f" % a[mini(a.size() - 1, int(a.size() * q))]
