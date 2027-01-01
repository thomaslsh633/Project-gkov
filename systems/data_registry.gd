## data/*.json을 읽어 하나의 읽기 전용 db 딕셔너리로 만든다.
## 코드는 db의 문자열 id로만 데이터를 참조하고, 데이터 파일은 코드를 참조하지 않는다.
extends RefCounted

const DataValidator = preload("res://core/data_validator.gd")

## db 키 -> 파일. 배열 파일은 id로 색인된다.
const TABLES := {
	"items": "items.json",
	"traders": "traders.json",
	"loot_tables": "loot_tables.json",
	"enemies": "enemies.json",
	"npcs": "npcs.json",
	"allies": "allies.json",
	"maps": "maps.json",
	"sites": "sites.json",
	"props": "props.json",
	"furniture": "furniture.json",
	"room_sets": "room_sets.json",
	"conditions": "conditions.json",
	"difficulty": "difficulty.json",
	"stats": "stats.json",
	"skills": "skills.json",
	"quests": "quests.json",
	"facilities": "facilities.json",
	"recipes": "recipes.json",
}
## 스킨 id -> 파일. 데이터에는 id만 두고 경로는 여기 한 곳에서 만든다.
const SKIN_PATH := "res://skins/%s.png"
const OBJECTS := {
	"rules": "rules.json",
	"rig": "character_rig.json",
	"base": "base.json",
}


## 결과: { db: Dictionary, errors: PackedStringArray }
static func load_db(dir: String) -> Dictionary:
	var errors := PackedStringArray()
	var db := {}
	for key in TABLES:
		db[key] = {}
		var rows = _read(dir.path_join(TABLES[key]), TYPE_ARRAY, errors)
		for row in (rows if rows != null else []):
			var id := str(row.get("id", "")) if typeof(row) == TYPE_DICTIONARY else ""
			if id == "":
				errors.append("%s: id 없는 항목" % TABLES[key])
			elif db[key].has(id):
				errors.append("%s: 중복 id '%s'" % [TABLES[key], id])
			else:
				db[key][id] = row
	for key in OBJECTS:
		var obj = _read(dir.path_join(OBJECTS[key]), TYPE_DICTIONARY, errors)
		db[key] = obj if obj != null else {}
	if errors.is_empty():
		errors = DataValidator.validate(db, func(skin: String) -> bool: return ResourceLoader.exists(SKIN_PATH % skin))
	if errors.is_empty():
		_freeze(db)
	return {"db": db, "errors": errors}


static func _read(path: String, want: int, errors: PackedStringArray):
	if not FileAccess.file_exists(path):
		errors.append("%s: 파일 없음" % path)
		return null
	var json := JSON.new()
	if json.parse(FileAccess.get_file_as_string(path)) != OK:
		errors.append("%s:%d: %s" % [path, json.get_error_line(), json.get_error_message()])
		return null
	if typeof(json.data) != want:
		errors.append("%s: 최상위 형식 오류" % path)
		return null
	return json.data


## 정의 데이터는 실행 중 바뀌지 않는다. 실수로 고치면 그 자리에서 오류가 난다.
static func _freeze(value) -> void:
	if value is Dictionary or value is Array:
		for child in (value.values() if value is Dictionary else value):
			_freeze(child)
		value.make_read_only()
