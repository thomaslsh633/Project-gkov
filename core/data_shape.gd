## 데이터의 형식 표: 어느 파일에 어떤 항목이 있어야 하고 어떤 값이 들어가는지. 데이터를 고칠 때 여기를 보면 된다.
## 빠진 항목, 잘못된 형식, 이름을 잘못 쓴 항목을 시작할 때 모두 알려 준다. 항목끼리의 관계는 data_validator.gd가 본다.
##   이름 뒤 "?"      = 없어도 된다
##   {"*": 형식}      = 이름이 자유로운 묶음 (표의 id 등)
##   [형식]           = 같은 형식의 목록      [형식, n] = 정확히 n개
##   "range"          = [최소, 최대]          "range>0" = 최소가 0보다 큰 [최소, 최대]
extends RefCounted

const VALUES := {
	"text": "글자", "flag": "true 또는 false",
	"num": "수", "num>=0": "0 이상인 수", "num>0": "0보다 큰 수", "int": "정수", "int>=0": "0 이상인 정수", "int>0": "1 이상인 정수",
	"range": "[최소, 최대]", "range>0": "0보다 큰 [최소, 최대]",
}
const STACK := {"id": "text", "qty": "int>0"}

const SHAPE := {
	"items": {"*": {
		"id": "text", "name": "text", "short": "text", "desc": "text", "category": "text",
		"rarity": "int>0", "weight": "num>=0", "price": "int>=0", "max_stack": "int>0",
		"weapon?": {
			"class": "text", "damage": "num>0", "penetration": "num>=0", "rpm": "num>0", "range": "num>0",
			"mag_size?": "int>0", "reload_sec?": "num>0", "spread_deg?": "num>=0", "ammo?": "text", "bullet_speed?": "num>0", "durability?": "num>0", "mod_slots?": ["text"],  # 총
			"trigger?": "text", "burst_count?": "int>0", "burst_gap?": "num>0", "pellets?": "int>0", "armor_mult?": "num>=0", "crit_mult?": "num>0",
			"arc_deg?": "num>0",  # 근접
		},
		"mod?": {
			"slot": "text", "fits": ["text"],
			"spread_mult?": "num>=0", "mag_mult?": "num>0", "reload_add?": "num", "speed_mult?": "num>0", "noise?": "num>=0", "laser?": "flag",
			"focus_mult?": "num>0", "move_spread_mult?": "num>=0", "kick_mult?": "num>=0", "kick_decay_mult?": "num>0",
			"assist_deg?": "num>=0", "look_ahead?": "num>=0", "light?": "num>=0",
		},
		"ammo?": {
			"caliber": "text", "damage_mult?": "num>=0", "penetration?": "num", "armor_mult?": "num>=0", "speed_mult?": "num>0", "bleed?": "num>=0",
			"crit_add?": "num", "pellets?": "int>0", "spread_mult?": "num>=0", "range_mult?": "num>0",
		},
		"armor?": {"class": "int>0", "durability": "num>0", "speed_mult?": "num>0", "vision_mult?": "num>0"},  # 헬멧과 방어구
		"bag?": {"slots": "int>0"},
		"consumable?": {"heal": "num>=0", "use_sec": "num>0", "stop_bleed?": "flag", "numb_sec?": "num>0", "uses?": "int>0"},
		"tool?": {"repair": "text", "amount": "num>0"},  # 수리 도구, 배터리 (loadout.gd의 use_kit)
		"drone?": {"speed": "num>0", "climb_speed": "num>0", "climb_drain": "num>0", "alt_max": "num>0", "signal": "num>0", "battery_sec": "num>0", "vision": "num>0", "hp": "num>0", "noise": "num>0", "spot_mult": "num>0", "spread_mult": "num>0"},
		"throw?": {"kind": "text", "fuse_sec": "num>0", "radius": "num>0", "damage?": "num>0", "penetration?": "num>=0", "bleed?": "num>=0", "sec?": "num>0"},
	}},
	"traders": {"*": {"id": "text", "name": "text", "restock_raids": "int>0", "stock": [STACK]}},
	"loot_tables": {"*": {"id": "text", "rolls": "range", "entries": [{"id": "text", "weight": "num>0", "qty": "range>0"}]}},
	"enemies": {"*": {
		"id": "text", "name": "text", "hp": "num>0", "xp?": "num>=0", "move_speed": "num>=0", "behavior": "text",
		"weapon": "text", "armor?": "text", "helmet?": "text", "vision_range": "num>=0", "vision_deg": "num>=0", "hearing_range": "num>=0",
		"callouts?": {"spot?": ["text"], "reload?": ["text"], "lost?": ["text"], "hear?": ["text"], "hit?": ["text"], "shot?": ["text"], "down?": ["text"], "cover?": ["text"], "nowhere?": ["text"], "told?": ["text"], "flank?": ["text"], "flee?": ["text"], "pin?": ["text"], "frag?": ["text"], "dodge?": ["text"]},
		"turn_deg?": "num>0",  # 몸을 돌리는 빠르기(초당 도). 없으면 rules.enemy_ai의 값
		"flanks?": "flag",  # 무리에서 옆으로 도는 역할을 맡는지
		"flees?": "flag",  # 무리가 모두 쓰러지고 혼자 남으면 달아나는지
		"grenade?": "text",  # 한 개 가지고 다니는 파편 수류탄
		"skin": "text", "drop_table": "text", "gear_dur?": "range", "spare_ammo?": "range",  # 쓰러지면 남기는 총·방어구의 내구도 비율과 예비 탄
		"drops?": {"gun?": "num>=0", "ammo?": "num>=0", "armor?": "num>=0", "helmet?": "num>=0", "grenade?": "num>=0"},  # 저마다 남을 확률 (없으면 0)
	}},
	"npcs": {"*": {"id": "text", "name": "text", "skin": "text", "lines": ["text"]}},  # 레이드에서 말을 거는 사람
	"allies": {"*": {  # 함께 출격하는 동료 (core/ally.gd)
		"id": "text", "name": "text", "role": "text", "skin": "text", "level": "int>0", "cost": "int>=0",
		"hp": "num>0", "regen": "num>=0", "move_speed": "num>0", "turn_deg": "num>0", "vision_range": "num>0", "join_sec": "num>=0",  # regen: 한동안 맞지 않으면 초마다 회복, join_sec: 내가 쏘거나 적이 나를 겨눈 뒤 이만큼은 내 눈에 보이는 적을 함께 상대한다
		"weapon": "text", "mods": ["text"], "helmet": "text", "armor": "text", "bag": "text", "carry": "num>0", "collect_range": "num>0",  # 귀속 장비, 무게 한도(kg), 수집 명령으로 줍는 반경(나를 기준으로)
		"react_sec": "num>=0", "spread_mult": "num>0", "burst": "range", "rest_sec": "range", "cover_rest_mult": "num>=0",  # 끊어 쏘기. 내가 위험하면 덜 쉰다
		"ammo_gifts": "int>=0", "ammo_mags": "int>0", "med_gifts": "int>=0", "med": "text", "med_below": "num>0",  # 한 판에 건네는 횟수. 탄은 내 총의 탄창 수만큼
		"down_sec": "num>0", "raise_sec": "num>0", "raise_hp": "num>0", "raises": "int>=0", "rest_raids": "range",  # rest_raids: [내가 쓰러짐, 동료를 두고 옴]
		"lines": {"spot": ["text"], "cover": ["text"], "ammo": ["text"], "med": ["text"], "follow": ["text"], "collect": ["text"], "hold": ["text"], "go": ["text"], "reload": ["text"], "swap": ["text"], "dry": ["text"], "full": ["text"], "dodge": ["text"], "down": ["text"], "up": ["text"]},
	}},
	"maps": {"*": {
		"id": "text", "name": "text", "danger": "int>0", "time_limit_sec": "num>0", "extract_hold_sec": "num>0",
		"crate_search_sec": "num>0", "body_search_sec": "num>0", "spawn_safe_radius": "num>0", "enemy_spacing": "num>0",
		"enemies": ["text"], "enemy_per_1000_cells": "range", "squad": {"share": "num>=0", "size": "range", "radius": "int>0"}, "crate_count": "range",
		"cover": "range", "grass": "range",
		"site?": "text",  # 도면대로 세우는 맵이면 sites.json의 id. 없으면 아래의 값으로 무작위로 만든다
		"size?": ["int>0", 2], "buildings?": "range", "two_story?": "range", "large?": {"count": "range", "floors": "int>0", "length": "range"}, "fences?": "range", "crate_tables?": ["text"],
		"under?": {"stairs": "range", "crates": "range", "enemies": "range", "crate_tables": ["text"]},  # 지하 시설
		"vault?": {"key": "text", "table": "text"},  # 잠긴 방
		"npcs?": ["text"],  # 출발점 근처에 서 있다
	}},
	"sites": {"*": {  # 대형 맵의 도면 (core/site_map.gd, tools/site_plan.py)
		"id": "text", "legend?": "text", "size": ["int>0", 2], "exits": [["int>=0", 2]],
		"roads": [{"name": "text", "at": ["num", 2], "width": "num>0", "points": [["num", 2]]}], "rails": [[["num", 2]]], "paths": [[["num", 2]]], "fences?": [[["int>=0", 2]]],  # at: 그림에서 이름을 적을 자리
		"lawns": [[["num", 2]]], "groves": [[["num", 2]]], "yards": [{"name": "text", "area": [["num", 2]], "grass?": "flag", "marks?": "flag"}],  # marks: 줄 맞춤 선
		"helipads": [["num>0", 3]], "tanks": [["num", 2]], "chimneys": [["num", 2]], "towers": [["num", 2]],
		"stands": [["int>=0", 4]], "heaps?": [[{"piece": "text", "at": ["int>=0", 2]}]], "props?": [{"kind": "text", "area": ["int>=0", 4]}],  # props: 야외에 놓은 낮은 엄폐물. kind는 props.json의 id
		"under?": {"hatches": [["int>=0", 2]], "stairs": [{"at": ["int>=0", 2], "top": "int>=0", "deep": "int>0"}],  # 계단은 지하 top층(0 = 건물 1층)과 deep층을 잇는다
			"levels": [{"halls": [["int>=0", 4]], "breaker": ["int>=0", 2], "tables?": [["int>=0", 4]],  # 앞이 지하 1층. 층마다 통로도 방도 다르다
				"rooms": [{"name": "text", "area": ["int>=0", 4], "doors": [{"side": "text", "count": "int>0", "width": "int>0", "at?": "int>=0"}], "loot": "text"}],
				"bunkers": [{"name": "text", "area": ["int>=0", 4], "doors": [{"side": "text", "count": "int>0", "width": "int>0", "at?": "int>=0"}],
					"plan": {"name?": "text", "loot?": "text", "racks?": [["int>=0", 4]], "tables?": [["int>=0", 4]],
						"rooms?": [{"name": "text", "area": ["int>=0", 4], "doors": [{"side": "text", "count": "int>0", "width": "int>0", "at?": "int>=0"}], "loot?": "text"}]}}]}]},
		"buildings": [{"name": "text", "at": ["int>=0", 2], "label?": ["num", 2], "blind?": "flag", "thin?": "flag",  # blind: 창이 없다, thin: 방의 칸막이가 총알이 뚫는 석고 벽
			"parts": [{"name?": "text", "area": ["int>=0", 4], "floors": "int>0", "floor?": "text", "high?": "int>0", "roof?": "text", "doors": [{"side": "text", "count": "int>0", "width": "int>0", "at?": "int>=0", "floors?": ["int>0"]}], "stairs?": [["int>=0", 2]],
				"plan": [{"floors": ["int>0"], "name?": "text", "loot?": "text", "racks?": [["int>=0", 4]], "tables?": [["int>=0", 4]],
					"rooms?": [{"name": "text", "area": ["int>=0", 4], "doors": [{"side": "text", "count": "int>0", "width": "int>0", "at?": "int>=0"}], "loot?": "text"}]}]}]}],
	}},
	"furniture": {"*": {"id": "text", "name": "text", "long": "int>0", "tall?": "flag", "kind?": "text", "tail?": "text"}},  # 가구: 벽을 따라 차지하는 칸(1이나 2), 키가 커 시야를 막는지, 낮은 것의 재질(props.json), 줄지어 놓고 남는 한 칸의 가구 (core/furnish.gd)
	"room_sets": {"*": {"id": "text", "name": "text", "names": ["text"], "floor?": "text", "curtain?": "flag", "table?": "text", "wall": [{"piece": "text", "count": "int>0"}]}},  # 방의 쓰임: 방 이름에 든 낱말(앞의 항목이 먼저), 바닥재, 도면의 탁자가 될 가구, 벽에 놓을 [가구, 개수]
	"props": {"*": {"id": "text", "name": "text", "pen?": "num>0", "keep?": "num>0", "hp?": "num>0"}},  # 엄폐물과 벽의 재질: 뚫는 데 필요한 관통, 뚫은 뒤 남는 피해의 비율, 한 칸의 내구도 (core/props.gd)
	"conditions": {"*": {"id": "text", "name": "text", "from?": "int>=0", "weight?": "num>0", "vision": "num>0", "enemy_vision": "num>0", "enemy_hearing": "num>0", "light": "num>0", "rain?": "flag", "dark?": "flag", "lamps?": "flag"}},
	"difficulty": {"*": {
		"id": "text", "name": "text",
		"enemy_count": "num>0", "enemy_hp": "num>0", "enemy_damage": "num>0", "enemy_vision": "num>0", "enemy_hearing": "num>0",
		"enemy_reaction": "num>0", "enemy_spread": "num>0", "enemy_bullet_speed": "num>0", "enemy_speed": "num>0", "enemy_shooters": "int>0",  # 걸음 빠르기, 한꺼번에 정확히 쏘는 적의 수
		"range?": "range>0", "mine?": ["text"],  # 직접 설정: 위의 값과 내 능력치(mine: stats의 id)에 곱할 수 있는 비율
	}},
	"stats": {"*": {"id": "text", "name": "text", "unit": "text", "rules": ["text"]}},  # 내 능력치: 이름과 바꾸는 규칙 값. unit "%"면 처음 값의 비율로, 아니면 그대로 더한다
	"skills": {"*": {"id": "text", "name": "text", "nodes": [{
		"id": "text", "name": "text", "col": "int>0", "row": "int>0", "after": ["text"], "level": "int>0", "credits": "int>=0", "effect": {"*": "num"}}]}},  # after: 앞 스킬(모두 열어야 함), effect: {능력치: 더하는 값}
	"quests": {"*": {
		"id": "text", "name": "text", "giver": "text", "text": "text", "requires?": "text",
		"goal": {"type": "text", "id": "text", "qty": "int>0"},
		"reward": {"credits?": "int>=0", "xp?": "num>=0", "items?": [STACK]},
	}},
	"facilities": {"*": {"id": "text", "name": "text", "levels": [{
		"level?": "int>0", "credits": "int>=0", "items": [STACK], "effect": {"stash_slots?": "int>0", "safe_pouch_slots?": "int>0"}}]}},
	"recipes": {"*": {"id": "text", "qty": "int>0", "level?": "int>0", "credits?": "int>=0", "items": [STACK]}},
	"base": {  # 거점의 평면도 (core/base_map.gd)
		"legend?": "text", "spawn": ["int>=0", 2],
		"rooms": [{"id": "text", "name": "text", "areas": [["int>=0", 4]]}],
		"openings": [["int>=0", 4]],
		"stations": [{"name": "text", "page": "text", "area": ["int>=0", 4]}],
		"stairs": [{"name": "text", "page?": "text", "area": ["int>=0", 4], "dir": ["num", 2], "rise": "num"}],
		"npcs": [{"id": "text", "cell": ["int>=0", 2]}],
		"range": {"room": "text", "target": "text", "free_ammo_stacks": "int>=0", "targets": [["int>=0", 3]]},
	},
	"rig": {
		"texture_size": "int>0", "meters_per_texel": "num>0", "outer_inflate": "num>=0", "facing?": "text",
		"parts": [{"id": "text", "parent": "text", "size": ["num>0", 3], "uv": ["num>=0", 2], "outer_uv": ["num>=0", 2], "pivot": ["num", 3], "origin": ["num", 3]}],
		"sockets": [{"id": "text", "part": "text", "offset": ["num", 3]}],
	},
	"rules": {
		"save_version": "int>0",
		"start_credits": "int>=0", "starter_kit_credit_threshold": "int>=0", "starter_kit": [STACK],
		"stash_slots": "int>0", "safe_pouch_slots": "int>=0", "quick_slots": "int>0", "base_carry_weight": "num>0", "overweight_speed_mult": "num>0",
		"equipment_slots": {"primary": "text", "secondary": "text", "melee": "text", "helmet": "text", "armor": "text", "bag": "text", "drone": "text"},
		"mod_slots_by_rarity": ["int>=0", 6],
		"sell_price_mult": "num>=0", "repair_price_mult": "num>=0",
		"xp": {"extract": "num>=0", "levels": ["num>=0"]},
		"player": {
			"hp": "num>0", "stamina": "num>0", "stamina_regen": "num>=0", "radius": "num>0",
			"move_speed": "num>0", "walk_mult": "num>0", "heal_move_mult": "num>=0", "step_noise_range": "num>=0",
			"sprint_mult": "num>0", "sprint_stamina": "num>=0", "sprint_recover": "num>=0", "sprint_noise_range": "num>=0",
			"roll_sec": "num>0", "roll_speed": "num>0", "roll_stamina": "num>=0", "throw_range": "range>0",
			"throw_gravity": "num>0", "throw_bounce": "num>=0", "throw_rebound": "num>=0", "throw_slide": "num>=0"},  # 던진 물건: 떨어지는 빠르기, 바닥에서 튀는 비율, 벽에서 되튀는 비율, 바닥에 닿을 때마다 남는 빠르기
		"controls": {
			"move_dead": "num>=0", "walk_zone": "num>0", "sprint_zone": "num>0", "aim_dead": "num>0",
			"focus_sec": "num>0", "move_spread_mult": "num>=0", "still_spread_mult": "num>=0", "recoil_focus": "num>=0", "kick_spread": "num>=0", "kick_decay": "num>0",
			"assist_deg": "num>=0", "assist_rate": "num>0",  # 자동 조준: 당기는 폭(±도)과 빠르기(1초에 e의 몇 제곱으로 다가가는지)
			"aim_up": "int>0"},  # 올려 겨눌 수 있는 가장 높은 층 (내려 겨누는 것은 땅까지)
		"vision": {"range": "num>0", "deg": "num>0", "near_radius": "num>0", "grass_mult": "num>=0", "smoke_near": "num>=0"},
		"light": {"working": "num>=0", "r": {"room": "num>0", "hall": "num>0", "bay": "num>0", "bunker": "num>0", "street": "num>0", "fence": "num>0", "gate": "num>0"},  # 켜지는 등의 비율, 등의 종류마다 밝히는 반지름
			"gap": {"wall": "num>0", "street": "num>0", "fence": "num>0"}, "hit": "num>0", "noise": "num>=0",  # 등의 간격, 총알이 이 안을 지나면 깨지고, 깨지는 소리가 들리는 거리
			"flare_sec": "num>=0", "callers": "int>=0", "reset_sec": "num>=0",  # 쏜 적이 총구 불빛에 드러나 있는 시간, 차단기를 보러 오는 적의 수, 적이 다시 올리는 시간
			"under": {"vision": "num>0", "enemy_vision": "num>0", "light": "num>0"}},  # 불 꺼진 지하의 내 시야·적 시야·화면 밝기
		"me": {"gun": "num>0", "head": "num>0", "melee": "num>0", "blast": "num>0", "range": "num>0", "bullet_speed": "num>0", "spread": "num>0", "reload": "num>0",
			"heal_time": "num>0", "heal": "num>0", "bleed": "num>0", "wear": "num>0", "drone": "num>0", "search": "num>0", "extract": "num>0", "bag_slots": "int>=0"},  # 내 능력치의 처음 값: 배율과 더하는 배낭 칸
		"sky": {"start_hour": "int>=0", "raid_hours": "int>=0"},  # 처음 시각과 출격 한 번에 흐르는 시간
		"interact_range": "num>0", "extract_radius": "num>0",
		"headshot_chance": "num>=0", "bleed_dps": "num>=0", "falloff_from": "num>0", "falloff_mult": "num>=0", "armor_curve": "num>0", "armor_wear_per_damage": "num>=0",
		"weapon_wear_per_shot": "num>=0", "worn_spread_max": "num>=0", "blast_edge_mult": "num>=0", "cover_block": "num>=0", "cover_block_above": "num>=0",  # 낮은 엄폐물에 막히는 총알의 비율. 위층에서 내려 쏘면 뒤의 값
		"enemy_reaction_sec": "num>=0", "enemy_spread_mult": "num>=0",
		"enemy_ai": {"near_sense": "num>=0", "search_sec": "num>=0", "patrol_speed_mult": "num>=0", "patrol_wait": "range",
			"rush_keep": "num>=0", "ranged_keep_mult": "num>0", "door_sec": "num>=0",
			"notice_sec": "range", "forget_sec": "num>0", "view_mult": ["num>0", 2], "turn_deg": "num>0", "guess_range": "num>0", "guess_deg": "num>=0",  # 알아보는 시간·시야각 배율은 [코앞, 시야 끝]
			"loose_mult": "num>0", "loose_sec": "num>0", "warn_gap": "num>0", "warn_sec": "num>=0",  # 첫 탄퍼짐, 못 본 적의 첫 발이 비켜 가는 거리와 그 뒤 쉬는 시간
			"cover_steps": "int>0", "cover_near": "num>=0", "hide_sec": "range", "peek_sec": "num>0",
			"turn_sec": "num>0", "relay_sec": "num>=0", "flank_sec": "num>0", "flank_near": "num>=0", "flank_steps": "int>0",  # 쏘는 순번, 동료에게 전해지기까지, 옆으로 돌기까지
			"accel_sec": "num>0", "gaze_sec": "range",
			"push_keep": "num>0", "push_mult": "num>0", "pin_sec": "num>=0", "pin_gap": "num>=0", "frag_range": "range>0", "frag_warn_sec": "num>=0",
			"near_miss": "num>=0",  # 내 총알이 이 안에 박히면 바로 알아챈다
			"alert_sight": "num>0", "window_shooters": "int>=0", "frag_react_sec": "num>=0", "frag_damage_mult": "num>0"},  # 교전 중 시야 거리의 배율, 한 건물의 위층 창에서 나를 쏘는 적의 수, 내 수류탄을 보고 뛰기까지, 적이 던진 수류탄의 피해 배율
		"noise": {"walk": "num>0", "step": "num>0", "talk": "num>0", "door": "num>0", "shot": "num>0"},  # 적이 내는 소리가 들리는 거리
		"lift": {"floor_sec": "num>0", "door_sec": "num>0"},
	},
}


static func check(db: Dictionary) -> PackedStringArray:
	var e := PackedStringArray()
	for table in SHAPE:
		var file: String = "character_rig" if table == "rig" else table
		var rows = db.get(table, {})
		if SHAPE[table].has("*"):
			for id in rows:
				_check(e, "%s/%s" % [file, id], "", rows[id], SHAPE[table]["*"])
		else:
			_check(e, file, "", rows, SHAPE[table])
	return e


static func _check(e: PackedStringArray, where: String, path: String, v, spec) -> void:
	if spec is Dictionary:
		if not v is Dictionary:
			e.append("%s: '%s'은 {항목: 값} 묶음이어야 함" % [where, path])
			return
		for k in v:
			if not (spec.has("*") or spec.has(k) or spec.has(k + "?")):
				e.append("%s: 모르는 항목 '%s'" % [where, _join(path, k)])
		for k: String in (v if spec.has("*") else spec):
			var key := k.trim_suffix("?")
			if v.has(key):
				_check(e, where, _join(path, key), v[key], spec.get("*", spec.get(k)))
			elif not k.ends_with("?"):
				e.append("%s: '%s' 없음" % [where, _join(path, key)])
	elif spec is Array:
		if not v is Array or spec.size() == 2 and v.size() != spec[1]:
			e.append("%s: '%s'은 %s목록이어야 함" % [where, path, "%d개짜리 " % spec[1] if spec.size() == 2 else ""])
			return
		for i in v.size():
			_check(e, where, "%s[%d]" % [path, i], v[i], spec[0])
	elif not _ok(v, spec):
		e.append("%s: '%s'은 %s여야 함 (지금 %s)" % [where, path, VALUES[spec], JSON.stringify(v)])


static func _join(path: String, key: String) -> String:
	return key if path == "" else path + "." + key


static func _ok(v, spec: String) -> bool:
	match spec:
		"text":
			return v is String
		"flag":
			return v is bool
		"range", "range>0":
			return v is Array and v.size() == 2 and _ok(v[0], "num>=0" if spec == "range" else "num>0") and _ok(v[1], "num>=0") and v[0] <= v[1]
	if not (v is float or v is int) or spec.begins_with("int") and v != floorf(v):
		return false
	return v > 0 if spec.ends_with(">0") else v >= 0 if spec.ends_with(">=0") else true
