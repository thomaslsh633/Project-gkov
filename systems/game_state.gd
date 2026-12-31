## 오토로드 'Game'. 프로필의 유일한 소유자.
## 화면은 프로필을 직접 고치지 않고 여기 명령만 호출한다.
## 명령 흐름은 항상 같다: core 순수 함수 -> 성공 시 저장 -> profile_changed 발행.
## db와 저장 경로는 setup()으로 주입받는다 (다른 오토로드를 모른다).
extends Node

signal profile_changed(profile: Dictionary)

const Loadout = preload("res://core/loadout.gd")
const Shop = preload("res://core/shop.gd")
const RaidRules = preload("res://core/raid_rules.gd")
const SaveCodec = preload("res://core/save_codec.gd")
const SaveStore = preload("res://systems/save_store.gd")
const Quests = preload("res://core/quests.gd")
const Facilities = preload("res://core/facilities.gd")
const Crafting = preload("res://core/crafting.gd")
const Progress = preload("res://core/progress.gd")
const Skills = preload("res://core/skills.gd")
const Weather = preload("res://core/weather.gd")

var base_db: Dictionary = {}  # 데이터 그대로
var db: Dictionary = {}       # 연 스킬과 난이도 직접 설정까지 반영한 데이터 (Skills.tune). 거점과 레이드는 이것을 쓴다
var profile: Dictionary = {}
var save_path := ""
## 세이브 슬롯과 상관없는 전역 설정 (시작 화면의 설정). load_settings()로 읽는다.
## 키·기본값·형식은 여기 한 곳. 저장 파일에 없거나 형식이 다른 키는 기본값을 쓴다.
## custom = 난이도 '직접 설정'의 배율 {키: 값}, button_scale = 터치 버튼 크기 배율,
## controls = 옮기거나 지우거나 추가한 조작키 {id: [x, y, 크기] | []} (scenes/ui/touch_controls.gd의 layout)
const SETTINGS_DEFAULT := {"difficulty": "normal", "custom": {}, "vibration": true, "screen_shake": true, "damage_numbers": true,
	"fps60": true, "fx_low": false, "left_hand": false, "button_scale": 1.0, "controls": {}}
const BUTTON_SCALES := [0.85, 1.0, 1.2]
var settings := SETTINGS_DEFAULT.duplicate(true)
var settings_path := ""
## 부팅 중 생긴 안내 문구 (세이브 정리, 비정상 종료 정산, 기본 키트 지급)
var notices := PackedStringArray()


func setup(p_db: Dictionary, p_save_path: String) -> void:
	base_db = p_db
	db = p_db
	save_path = p_save_path
	notices.clear()
	profile = _load_profile()
	if profile.raid != null:
		profile = RaidRules.settle(profile, db, "abandoned", {}, randf()).profile
		notices.append("지난 레이드가 비정상 종료되어 사망으로 처리했습니다.")
	var starter := Loadout.ensure_starter(profile, db)
	if starter.granted:
		notices.append("기본 보급품을 창고에 지급했습니다.")
	profile = starter.profile
	_retune()
	if not _commit(profile):
		notices.append("저장 공간에 쓸 수 없습니다. 진행 상황이 저장되지 않습니다.")


# --- 명령 (결과: { ok, reason? }) ---

func move(from: String, index: int, to: String) -> Dictionary:
	return _apply(Loadout.move(profile, db, from, index, to))


func equip(from: String, index: int, slot: String) -> Dictionary:
	return _apply(Loadout.equip(profile, db, from, index, slot))


func unequip(slot: String, to: String) -> Dictionary:
	return _apply(Loadout.unequip(profile, db, slot, to))


func buy(trader_id: String, item_id: String, qty: int) -> Dictionary:
	return _apply(Shop.buy(profile, db, trader_id, item_id, qty))


func attach(from: String, index: int, gun: Dictionary) -> Dictionary:
	return _apply(Loadout.attach(profile, db, from, index, gun))


func detach(gun: Dictionary, mod_slot: String, to: String) -> Dictionary:
	return _apply(Loadout.detach(profile, db, gun, mod_slot, to))


func set_quick(i: int, id: String) -> Dictionary:
	return _apply(Loadout.set_quick(profile, db, i, id))


func use_kit(from: String, index: int, slot: String) -> Dictionary:
	return _apply(Loadout.use_kit(profile, db, from, index, slot))


func repair(src: String, key) -> Dictionary:
	return _apply(Shop.repair(profile, db, src, key))


func accept_quest(id: String) -> Dictionary:
	return _apply(Quests.accept(profile, db, id))


func claim_quest(id: String) -> Dictionary:
	return _apply(Quests.claim(profile, db, id))


func claim_all_quests() -> Dictionary:
	return _apply(Quests.claim_all(profile, db))


func upgrade_facility(id: String) -> Dictionary:
	return _apply(Facilities.upgrade(profile, db, id))


func unlock_skill(id: String) -> Dictionary:
	return _apply(Skills.unlock(profile, db, id))


func pick_ally(id: String) -> Dictionary:
	return _apply(RaidRules.pick_ally(profile, db, id))


func sleep(hour: int) -> Dictionary:
	return _apply(Weather.sleep(profile, db, hour, randf()))


func craft(id: String) -> Dictionary:
	return _apply(Crafting.craft(profile, db, id))


func sort(container: String, order: Array) -> Dictionary:
	return _apply(Loadout.sort(profile, db, container, order))


func store_all() -> Dictionary:
	return _apply(Loadout.store_all(profile, db))


func sell(index: int) -> Dictionary:
	return _apply(Shop.sell(profile, db, index))


# --- 세이브 슬롯·설정 (시작 화면) ---

static func slot_path(slot: int) -> String:
	return "user://save_%d.json" % slot


## 슬롯을 읽기만 한다 (불러오지 않음). 없거나 읽을 수 없으면 빈 사전
static func peek(path: String, p_db: Dictionary) -> Dictionary:
	for text in SaveStore.candidates(path):
		var r := SaveCodec.decode(text, p_db)
		if r.ok:
			return r.profile
	return {}


static func delete_slot(path: String) -> void:
	for p in [path, path + ".bak", path + ".tmp"]:
		DirAccess.remove_absolute(p)


func load_settings(p_db: Dictionary, path: String) -> void:
	db = p_db
	settings_path = path
	var found := SaveStore.candidates(path)
	var data = JSON.parse_string(found[0]) if not found.is_empty() else null
	if typeof(data) != TYPE_DICTIONARY:
		return
	for key in SETTINGS_DEFAULT:
		if typeof(data.get(key)) == typeof(SETTINGS_DEFAULT[key]):
			settings[key] = data[key]
	if not db.difficulty.has(settings.difficulty):
		settings.difficulty = SETTINGS_DEFAULT.difficulty
	for k in settings.custom.keys():  # 범위는 RaidRules.custom이 맞춘다. 여기서는 숫자가 아닌 값만 거른다
		if typeof(settings.custom[k]) != TYPE_FLOAT:
			settings.custom.erase(k)
	for k in settings.controls.keys():  # 화면 안으로 맞추는 일은 layout이 한다. 여기서는 형식이 다른 항목만 거른다
		var c = settings.controls[k]
		if not (c is Array and (c.is_empty() or c.size() == 3 and c.all(func(n): return typeof(n) == TYPE_FLOAT))):
			settings.controls.erase(k)
	settings.button_scale = clampf(settings.button_scale, BUTTON_SCALES[0], BUTTON_SCALES[-1])


func set_difficulty(id: String) -> bool:
	if not db.difficulty.has(id):
		return false
	settings.difficulty = id
	return _save_settings()


## 난이도 '직접 설정'의 비율 하나 (범위를 벗어나면 끝 값으로)
func set_custom(key: String, value: float) -> bool:
	var d: Dictionary = db.difficulty.custom
	if not key in RaidRules.enemy_keys(d) + d.mine:
		return false
	settings.custom[key] = value
	settings.custom[key] = RaidRules.custom(db, settings, key)
	return _save_settings()


## 직접 설정을 모두 100%로
func reset_custom() -> bool:
	settings.custom = {}
	return _save_settings()


## 난이도 밖의 설정. 없는 키나 형식이 다르면 거부
func set_option(key: String, value) -> bool:
	if key in ["difficulty", "custom"] or typeof(value) != typeof(SETTINGS_DEFAULT.get(key)):
		return false
	settings[key] = value
	return _save_settings()


func _save_settings() -> bool:
	return SaveStore.write_atomic(settings_path, JSON.stringify(settings))


## 성공하면 결과에 loadout(레이드용 사본)이 담긴다. 이 시점에 이미 저장되어 장비가 위험 상태가 된다.
func deploy(map_id: String) -> Dictionary:
	var r := RaidRules.deploy(profile, db, map_id)
	if r.ok and not _commit(r.profile):
		return {"ok": false, "reason": "저장 실패로 출격 취소"}
	return r


## report: {map, kills: {적 id: 수}} -> 의뢰 진행도와 경험치 (정산과 같은 저장 한 번에 반영)
func finish_raid(outcome: String, loadout: Dictionary, report := {}) -> Dictionary:
	var settled := RaidRules.settle(profile, db, outcome, loadout, randf())
	if settled.ok:
		report = report.merged({"outcome": outcome})
		settled = Quests.on_raid(settled.profile, db, report)
		settled = Progress.on_raid(settled.profile, db, report)
	var r := _apply(settled)
	var starter := Loadout.ensure_starter(profile, db)
	if r.ok and starter.granted:
		_apply(starter)
	return r


# --- 내부 ---

func _apply(result: Dictionary) -> Dictionary:
	if result.ok and not _commit(result.profile):
		return {"ok": false, "reason": "저장 실패"}
	return result


func _commit(p: Dictionary) -> bool:
	if not SaveStore.write_atomic(save_path, SaveCodec.encode(p)):
		return false  # 저장 못 한 변경은 메모리에도 반영하지 않는다
	profile = p
	_retune()
	profile_changed.emit(profile)
	return true


func _retune() -> void:
	db = Skills.tune(base_db, profile.skills, RaidRules.mine(base_db, settings))


func _load_profile() -> Dictionary:
	var found := SaveStore.candidates(save_path)
	if found.is_empty():
		return SaveCodec.new_profile(db)
	for text in found:
		var r := SaveCodec.decode(text, db)
		if r.ok:
			notices.append_array(r.warnings)
			return r.profile
	SaveStore.quarantine(save_path)
	notices.append("세이브를 읽을 수 없어 새로 시작합니다. 기존 파일은 .corrupt로 보관했습니다.")
	return SaveCodec.new_profile(db)
