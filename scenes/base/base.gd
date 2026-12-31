## 거점: 출격 맵과 같은 화면(raid.gd)으로 걸어 다니고, 시설 앞이나 계단에서 상호작용하면 신호로 알린다. 배치는 data/base.json, 해석은 core/base_map.gd.
## 사격장 방에서는 지금 장비의 사본을 들고 레이드와 똑같이 조작하고, 다른 방에서는 걷기와 상호작용만 한다.
extends "res://scenes/raid/raid.gd"

signal station_opened(page: String)  # data_validator.BASE_PAGES 중 하나 (title = 시작 화면으로)

const BaseMap = preload("res://core/base_map.gd")

## 시설의 모양: page -> [[크기, 바닥 가운데에서의 자리, 밝기], ...]. 한 칸짜리로 적고 차지한 칸만큼 늘린다. 표에 없는 시설은 "" (기울어진 화면이 달린 단말)
const PROPS := {
	"gear": [[Vector3(0.9, 1.7, 0.7), Vector3(0, 0.85, 0), 0.45], [Vector3(0.03, 1.5, 0.72), Vector3(0, 0.85, 0), 0.2]],  # 사물함
	"trader": [[Vector3(0.95, 0.9, 0.95), Vector3(0, 0.45, 0), 0.5], [Vector3(0.5, 0.1, 0.35), Vector3(0, 0.95, 0), 0.8]],  # 계산대
	"mod": [[Vector3(0.95, 0.85, 0.75), Vector3(0, 0.43, 0), 0.4], [Vector3(0.7, 0.08, 0.12), Vector3(0, 0.9, 0), 0.15], [Vector3(0.12, 0.08, 0.3), Vector3(0.2, 0.9, 0.1), 0.15]],
	"workbench": [[Vector3(0.12, 0.75, 0.6), Vector3(-0.4, 0.38, 0), 0.3], [Vector3(0.12, 0.75, 0.6), Vector3(0.4, 0.38, 0), 0.3], [Vector3(1.0, 0.14, 0.75), Vector3(0, 0.82, 0), 0.52],
		[Vector3(0.22, 0.22, 0.3), Vector3(-0.28, 1.0, 0.1), 0.25], [Vector3(0.36, 0.2, 0.24), Vector3(0.24, 0.99, -0.08), 0.7]],
	"quests": [[Vector3(1.0, 1.2, 0.08), Vector3(0, 1.1, 0), 0.4], [Vector3(0.3, 0.4, 0.02), Vector3(-0.2, 1.15, 0.05), 0.9], [Vector3(0.3, 0.35, 0.02), Vector3(0.22, 1.05, 0.05), 0.8],
		[Vector3(0.06, 0.6, 0.06), Vector3(0, 0.3, 0), 0.3]],  # 게시판과 종이
	"ally": [[Vector3(0.08, 1.5, 0.88), Vector3(-0.46, 0.75, 0), 0.3], [Vector3(0.08, 1.5, 0.88), Vector3(0.46, 0.75, 0), 0.3], [Vector3(0.9, 0.12, 0.88), Vector3(0, 0.35, 0), 0.55],
		[Vector3(0.9, 0.12, 0.88), Vector3(0, 1.15, 0), 0.55], [Vector3(0.24, 0.1, 0.6), Vector3(-0.3, 1.25, 0), 0.8]],  # 이층 침대
	"sleep": [[Vector3(0.9, 0.3, 0.95), Vector3(0, 0.2, 0), 0.3], [Vector3(0.84, 0.2, 0.9), Vector3(0, 0.42, 0), 0.8], [Vector3(0.88, 0.06, 0.6), Vector3(0, 0.54, -0.16), 0.45],
		[Vector3(0.3, 0.12, 0.16), Vector3(-0.2, 0.58, 0.34), 0.95], [Vector3(0.3, 0.12, 0.16), Vector3(0.2, 0.58, 0.34), 0.95]],  # 머리가 남쪽인 침대
	"": [[Vector3(0.7, 1.0, 0.5), Vector3(0, 0.5, 0), 0.35], [Vector3(0.6, 0.4, 0.06), Vector3(0, 1.15, 0.1), 0.9]],
}
const SIGN_HEIGHT := 2.2

var profile := {}        # 지금의 프로필 (main.gd가 넣는다): 사격장에서 이 장비의 사본을 든다
var active := true:      # 시설 화면이 떠 있으면 false: 거점이 멈추고 HUD가 숨는다
	set(v):
		active = v
		set_process(v)
		set_physics_process(v)
		hud.visible = v
		hud.controls.release_all()
var _room := {}
var _signs := {}         # page -> [이름표, 이름]


## db: 스킬까지 반영한 데이터. mate: 데리고 다닐 동료 (없으면 ""). was: 다시 지을 때 이어받을 sim.player
func build(db: Dictionary, skin: Texture2D, settings: Dictionary, p_profile: Dictionary, mate := "", was := {}) -> void:
	profile = p_profile
	var layout := BaseMap.build(db)
	if not was.is_empty():
		layout.spawn = Grid.cell_of(was.pos)
	start(db, "", BaseMap.EMPTY.merged({"ally": mate}), skin, randi(), settings, layout)
	for k in ["pos", "facing", "stamina"]:
		if was.has(k):
			sim.player[k] = was[k]
	_cam.make_current()  # 다시 지으면 앞의 거점이 사라지기 전이다
	_furnish()
	_enter(BaseMap.room_at(db.base, layout, sim.player.pos))


func _physics_process(dt: float) -> void:
	super(dt)
	_enter(BaseMap.room_at(sim.db.base, sim.layout, sim.player.pos))


func _enter(room: Dictionary) -> void:
	if room.is_empty() or room == _room:
		return
	_room = room
	hud.place = room.name
	var on: bool = room.id == sim.db.base.range.room
	if on == hud.calm or not hud.calm:
		hud.calm = not on
		BaseMap.practice(sim, on, profile)


func _read() -> Dictionary:
	var input := super()
	return {"move": input.move, "interact": input.interact} if hud.calm else input


func _use_station(i: int) -> void:
	station_opened.emit(sim.stations[i].page)


## 숙소에 서 있는 대원에게 말을 걸면 동료 화면
func _talk(_i: int) -> void:
	station_opened.emit("ally")


func _leave() -> void:
	station_opened.emit("title")


## 시설 이름표 옆 배지 (예: 받을 보상 수). text가 비면 이름만
func set_badge(page: String, text: String) -> void:
	_signs[page][0].text = _signs[page][1] + ("  · " + text if text != "" else "")


func _furnish() -> void:
	var boxes := []
	for s in sim.stations:
		var at := _at(s.pos)
		if sim.layout.ramps.all(func(r): return not Rect2(r.rect).has_point(s.pos)):  # 계단은 raid_blocks.gd가 그린다
			for p in PROPS.get(s.page, PROPS[""]):
				var wide := Vector3(s.rect.size.x, 1.0, s.rect.size.y)
				boxes.append([Transform3D(Basis.from_scale(p[0] * wide), at + p[1] * wide), Color(p[2], p[2], p[2])])
		var sign := Style.world_sign(s.name, at + Vector3(0, SIGN_HEIGHT, 0))
		sign.no_depth_test = true  # 벽 뒤에 있어도 읽힌다
		add_child(sign)
		_signs[s.page] = [sign, s.name]
	_blocks.props(boxes)
