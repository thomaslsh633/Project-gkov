## 경험치와 레벨. 프로필에는 쌓인 경험치(xp)만 두고, 레벨은 rules.xp.levels(레벨마다 필요한 누적 경험치)로 계산한다. 순수 함수만.
extends RefCounted


static func level(profile: Dictionary, db: Dictionary) -> int:
	return db.rules.xp.levels.filter(func(need): return int(profile.xp) >= int(need)).size()


## 다음 레벨까지 남은 경험치 (최고 레벨이면 0)
static func to_next(profile: Dictionary, db: Dictionary) -> int:
	var levels: Array = db.rules.xp.levels
	var lv := level(profile, db)
	return int(levels[lv]) - int(profile.xp) if lv < levels.size() else 0


## 레이드로 얻는 경험치. 처치는 죽어도 쌓이고 생환 보너스는 탈출만 (의뢰 진행도와 같은 규칙). report는 Quests.on_raid와 같다
static func on_raid(profile: Dictionary, db: Dictionary, report: Dictionary) -> Dictionary:
	var p := profile.duplicate(true)
	var kills: Dictionary = report.get("kills", {})
	for id in kills:
		p.xp += int(db.enemies[id].get("xp", 0)) * int(kills[id])
	if report.get("outcome") == "extracted":
		p.xp += int(db.rules.xp.extract)
	return {"ok": true, "profile": p}
