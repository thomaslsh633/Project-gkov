## 레이드 3D 연출: 예광, 총구 화염, 맞은 자리 파편, 바닥 자국, 근접 궤적, 투척물, 폭발, 연막, 비와 폭풍.
## RaidSim의 bullets·throws·smokes와 events를 읽어 그리기만 한다. 규칙을 모르고 sim을 바꾸지 않는다.
## 연출 난수는 자기 것(_rng)을 쓴다: sim.rng를 쓰면 같은 시드의 판이 달라진다.
## 색은 월드 연출에만 쓴다 (UI는 무채색 원칙 그대로). 노드는 모두 풀에서 재사용하고 매 프레임 만들지 않는다.
extends Node3D

const Senses = preload("res://core/senses.gd")

const TRACER := Color(1.0, 0.9, 0.55)          # 내 총알: 연노랑
const TRACER_ENEMY := Color(1.0, 0.55, 0.3)    # 적 총알: 주황, 더 짧게
const FLASH := Color(1.0, 0.85, 0.5)
const BLOOD := Color(0.45, 0.03, 0.03)
const CHIP := Color(0.78, 0.78, 0.74)          # 벽 파편
const SURFACE := {"wood": Color(0.66, 0.52, 0.34), "plaster": Color(0.92, 0.91, 0.88), "sandbag": Color(0.66, 0.6, 0.46)}  # 재질마다의 파편
const PAINT := {  # 물건의 모양(shapes.gd)을 칠하는 색: 계열마다 어두운 것부터 네 칸. 등불의 색이 잘 보이게 모두 탁하다
	"wood": [Color(0.17, 0.125, 0.09), Color(0.36, 0.275, 0.2), Color(0.54, 0.43, 0.315), Color(0.68, 0.57, 0.435)],
	"army": [Color(0.11, 0.13, 0.09), Color(0.24, 0.275, 0.19), Color(0.37, 0.42, 0.29), Color(0.52, 0.56, 0.41)],
	"rust": [Color(0.17, 0.1, 0.07), Color(0.36, 0.21, 0.145), Color(0.52, 0.32, 0.22), Color(0.64, 0.45, 0.33)],
	"stone": [Color(0.09, 0.09, 0.09), Color(0.34, 0.34, 0.33), Color(0.54, 0.54, 0.52), Color(0.72, 0.71, 0.68)]}
const GLASS := Color(0.8, 0.88, 0.92)          # 창유리 조각
const LAMP := Color(1.0, 0.95, 0.88)          # 내가 없는 층의 등불, 등의 유리 조각
const GLOW := {  # 등의 종류(core/lamp_plan.gd)마다의 빛
	"fence": Color(0.94, 0.97, 1.0), "gate": Color(1.0, 1.0, 1.0),  # 담의 경계등과 관문의 투광등: 백색
	"street": Color(1.0, 0.64, 0.28),                                # 길의 나트륨등: 주황
	"room": Color(1.0, 0.8, 0.56), "hall": Color(0.78, 0.92, 1.0),  # 방의 백열전구: 누런빛, 복도의 형광등: 푸르스름한 흰빛
	"bay": Color(0.74, 0.98, 0.88), "bunker": Color(0.98, 0.9, 0.62)}  # 창고의 수은등: 청록, 벙커의 방폭등: 옅은 노랑
const NIGHT_HAZE := Color(0.11, 0.14, 0.24)   # 밤의 비와 안개
const SUN := {"dawn": Color(1.0, 0.74, 0.66), "day": Color(1.0, 0.9, 0.74), "dusk": Color(1.0, 0.56, 0.28), "rain": Color(0.8, 0.88, 1.0), "fog": Color(0.95, 0.97, 1.0)}        # 햇빛: 시간대와 흐린 날씨
const SHADE := {"dawn": Color(0.45, 0.5, 0.74), "day": Color(0.56, 0.61, 0.72), "dusk": Color(0.45, 0.45, 0.68), "rain": Color(0.55, 0.64, 0.72), "fog": Color(0.64, 0.7, 0.74)}  # 그늘에 드는 하늘빛
const AWAY := {"dawn": Color(0.08, 0.1, 0.22), "day": Color(0.1, 0.13, 0.2), "dusk": Color(0.1, 0.08, 0.2), "rain": Color(0.06, 0.09, 0.14), "fog": Color(0.12, 0.15, 0.17)}   # 보이지 않는 자리에 섞는 색
const LOCKED := Color(1.0, 0.16, 0.1)         # 잠긴 문의 표시등
const GLOOM := Color(0.52, 0.62, 1.0)         # 어두운 곳을 물들이는 빛: 밤과 지하
const ABYSS := Color(0.016, 0.02, 0.16)       # 어두운 곳에서 보이지 않는 자리와 빈 곳
const DUST := Color(0.52, 0.48, 0.42)          # 바닥 흙먼지, 폭풍 모래
const GRASS := Color(0.34, 0.4, 0.3)           # 풀 (채도를 낮춰 회색 지형에 섞는다)
const SMOKE := Color(0.75, 0.75, 0.73)
const RAIN := Color(0.7, 0.76, 0.82)
const NOISE := Color(0.85, 0.93, 1.0)          # 들리는 소리 (총성은 적 총알과 같은 주황)

const HEIGHT := 1.2        # 총구·궤적 높이 (raid.gd AIM_HEIGHT와 같다)
const MUZZLE := 0.75       # 몸 중심에서 총구 끝까지 (보이는 위치만. 총알은 몸 중심에서 나간다). 더 짧으면 팔·총에 가린다
const TRACER_K := 0.12     # 예광 길이 = 탄속 × 이 값 (초)
const TRACER_MAX := 7.0
const TRACER_W := 0.2      # 가장 굵은 곳의 너비. 가장자리는 투명해 이보다 가늘어 보인다
const MAX_BULLETS := 64
const FLASH_SEC := 0.05
const FLASH_LIGHT := [6.0, 7.0]  # 총구 빛의 [세기, 범위 m]
const FLARE := [[0, 1.7], [28, 0.75], [75, 0.6], [140, 0.3]]  # 총구 화염 가시의 [총 방향에서 벌어진 각도, 길이 m]
const BURSTS := 12
const SPLATS := 48
const SPLATS_LOW := 16
const SPLAT_Y := 0.015     # 시야 안개 판(0.03) 아래: 시야 밖에서는 같이 어두워진다
const SWING_SEC := 0.12    # 근접 궤적이 보이는 시간
const PULSE_SEC := 0.22    # 폭발·유인기 빛이 퍼지는 시간
const MAX_THROWS := 8
const MAX_DOTS := 80       # 던지려는 길에 찍는 점
const MAX_BLASTS := 6
const MAX_SMOKES := 4
const PUFFS := 16          # 연막 하나를 이루는 블록 수
const WAVE_SEC := 0.9      # 소리 파형이 퍼지는 시간
const WAVE_R := {"walk": 1.2, "step": 1.7, "talk": 2.2, "door": 2.2, "shot": 4.0}  # 소리마다 파형의 크기(m)
const WAVE_BLUR := 0.1     # 소리로는 거리의 이만큼까지 자리가 빗나가 보인다: 어디쯤인지 짐작만 되게
const MAX_WAVES := 32
const WARM_FRAMES := 3     # 로딩창이 덮고 있는 동안 한 번씩 그려 셰이더를 미리 컴파일한다

## 지도 좌표와 바닥에서의 높이 -> 월드 (층과 계단은 화면이 안다)
var place := func(p: Vector2, y: float) -> Vector3: return Vector3(p.x, y, p.y)
var block := func(_p: Vector2) -> int: return 0  # 격자의 몇째 층인지. 바닥 자국은 층마다 다른 렌더 층에 둔다: 카메라가 다른 층 것을 그리지 않게
var in_view := func(_at: Vector3) -> bool: return true  # 화면에 보이는 자리인지 (카메라는 화면이 안다)
var low := false           # 효과 낮게: 입자 절반, 라이트 끔, 자국 16개
var _rng := RandomNumberGenerator.new()
var _tracers: MultiMeshInstance3D
var _trails: Array = []    # 총알이 멈춘 뒤 마저 빨려 들어가는 궤적 {at, dir, alt, slope, len, speed, mine}
var _flashes: Array[MeshInstance3D] = []
var _flash_t: Array[float] = []
var _light: OmniLight3D
var _light_t := 0.0
var _bursts: Array[CPUParticles3D] = []
var _splats: Array[MeshInstance3D] = []
var _next_burst := 0
var _next_flash := 0
var _next_splat := 0
var _warm := 0
var _swing: MeshInstance3D
var _swing_t := 0.0
var _swing_key := Vector2.ZERO  # 만들어 둔 궤적 메시의 (각도, 거리)
var _pulses: Array[MeshInstance3D] = []
var _pulse_t: Array[float] = []
var _pulse_r: Array[float] = []
var _next_pulse := 0
var _waves: MultiMeshInstance3D
var turn := 0.0  # 카메라가 돌아간 각도. 비와 파형의 세모를 화면에 맞춘다
var _wave_list: Array = []  # {at: Vector3, r, t, color, up}
var _throws: MultiMeshInstance3D
var _dots: MultiMeshInstance3D
var _blasts: MultiMeshInstance3D  # 곧 터질 수류탄마다 테두리, 옅은 바닥, 터질 때까지 차오르는 원
var _rims: MultiMeshInstance3D
var _smokes: MultiMeshInstance3D
var _weather: CPUParticles3D
var _storm := false
var _clock := 0.0


func setup(p_low: bool) -> void:
	low = p_low
	_rng.randomize()
	var glow := StandardMaterial3D.new()  # 예광·화염: 빛나는 덧그리기
	glow.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	glow.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	glow.vertex_color_use_as_albedo = true
	glow.cull_mode = BaseMaterial3D.CULL_DISABLED  # 납작한 판이라 뒤집힌 쪽도 그린다
	glow.albedo_color = Color.WHITE

	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_colors = true
	mm.mesh = _streak()
	mm.instance_count = MAX_BULLETS
	mm.visible_instance_count = 0
	_tracers = MultiMeshInstance3D.new()
	_tracers.multimesh = mm
	_tracers.material_override = glow
	add_child(_tracers)

	var flash_mat: StandardMaterial3D = glow.duplicate()
	flash_mat.vertex_color_use_as_albedo = false
	flash_mat.albedo_color = FLASH
	var glow_tex := GradientTexture2D.new()  # 가운데가 밝고 가장자리는 검정(덧그리기에서 투명)
	glow_tex.fill = GradientTexture2D.FILL_RADIAL
	glow_tex.fill_from = Vector2(0.5, 0.5)
	glow_tex.fill_to = Vector2(0.5, 0.0)
	glow_tex.gradient = Gradient.new()
	glow_tex.gradient.colors = PackedColorArray([Color.WHITE, Color.BLACK])
	glow_tex.width = 32
	glow_tex.height = 32
	flash_mat.albedo_texture = glow_tex
	var flare := _flare()
	for i in 4:
		var f := MeshInstance3D.new()
		f.mesh = flare
		f.material_override = glow
		f.visible = false
		add_child(f)
		_flashes.append(f)
		_flash_t.append(0.0)
	if not low:
		_light = OmniLight3D.new()
		_light.light_color = FLASH
		_light.shadow_enabled = false
		_light.visible = false
		add_child(_light)

	_swing = MeshInstance3D.new()
	var swing_mat: StandardMaterial3D = glow.duplicate()
	swing_mat.vertex_color_use_as_albedo = false
	swing_mat.albedo_color = Color(0.22, 0.22, 0.22)
	_swing.material_override = swing_mat
	_swing.visible = false
	add_child(_swing)
	var disc := PlaneMesh.new()
	disc.size = Vector2(2, 2)  # 반지름 1: 퍼지는 크기만큼 늘린다
	for i in 4:
		var p := MeshInstance3D.new()
		p.mesh = disc
		p.material_override = flash_mat
		p.visible = false
		add_child(p)
		_pulses.append(p)
		_pulse_t.append(0.0)
		_pulse_r.append(1.0)
	var solid := StandardMaterial3D.new()
	solid.albedo_color = Color(0.9, 0.9, 0.9)
	_throws = _cubes(0.2, MAX_THROWS, solid)
	var zone := StandardMaterial3D.new()
	zone.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	zone.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	zone.vertex_color_use_as_albedo = true
	zone.render_priority = 10  # 안개 판보다 나중에: 시야 밖에 떨어져도 보인다
	var plate := CylinderMesh.new()
	plate.top_radius = 1.0
	plate.bottom_radius = 1.0
	plate.height = 0.01
	_blasts = _many(plate, MAX_BLASTS * 2, zone, true)
	var rim := TorusMesh.new()
	rim.inner_radius = 0.97
	rim.outer_radius = 1.0
	rim.ring_segments = 4
	_rims = _many(rim, MAX_BLASTS, zone, true)
	var dot: StandardMaterial3D = zone.duplicate()
	dot.vertex_color_use_as_albedo = false
	dot.albedo_color = Color(1, 1, 1, 0.55)
	_dots = _cubes(0.08, MAX_DOTS, dot)
	var puff := StandardMaterial3D.new()
	puff.albedo_color = Color(SMOKE, 0.42)
	puff.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_smokes = _cubes(1.0, MAX_SMOKES * PUFFS, puff)
	var wave_mat := ShaderMaterial.new()
	wave_mat.shader = preload("res://scenes/raid/noise_wave.gdshader")
	wave_mat.render_priority = 10  # 안개 판보다 나중에
	_waves = _many(disc, MAX_WAVES, wave_mat, true)

	var chip_mat := StandardMaterial3D.new()  # 입자 색은 이미터의 color로 바꾼다
	chip_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	chip_mat.vertex_color_use_as_albedo = true
	var cube := BoxMesh.new()
	cube.size = Vector3(0.07, 0.07, 0.07)  # 블록 조각
	for i in BURSTS:
		var p := CPUParticles3D.new()
		p.emitting = false
		p.one_shot = true
		p.explosiveness = 1.0
		p.amount = 4 if low else 8
		p.lifetime = 0.35
		p.local_coords = false
		p.mesh = cube
		p.material_override = chip_mat
		p.spread = 50.0
		p.initial_velocity_min = 2.0
		p.initial_velocity_max = 4.5
		p.gravity = Vector3(0, -12, 0)
		p.scale_amount_min = 0.6
		p.scale_amount_max = 1.2
		add_child(p)
		_bursts.append(p)

	var splat_mat := StandardMaterial3D.new()
	splat_mat.albedo_color = Color(BLOOD, 0.85)
	splat_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	var quad := PlaneMesh.new()
	quad.size = Vector2.ONE
	for i in (SPLATS_LOW if low else SPLATS):
		var s := MeshInstance3D.new()
		s.mesh = quad
		s.material_override = splat_mat
		s.visible = false
		add_child(s)
		_splats.append(s)


## 예광 한 줄(길이 1, 머리가 원점, 꼬리가 +z): 앞은 뾰족하고 밝으며 꼬리로 갈수록 가늘고 흐려진다.
## 가운데 줄만 밝고 양옆은 검정(덧그리기에서 투명)이라 가장자리가 부드럽다
static func _streak() -> ArrayMesh:
	var rows := [[0.0, 0.0, 1.0], [0.06, 1.0, 1.0], [0.4, 0.6, 0.45], [1.0, 0.1, 0.0]]  # [꼬리 쪽으로, 너비, 밝기]
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in rows.size() - 1:
		for side in [-0.5, 0.5]:
			for k in [[i, 0], [i, 1], [i + 1, 1], [i, 0], [i + 1, 1], [i + 1, 0]]:  # [줄, 가운데 0 / 바깥 1]
				var r: Array = rows[k[0]]
				st.set_color(Color.WHITE * (r[2] if k[1] == 0 else 0.0))
				st.add_vertex(Vector3(side * k[1] * r[1] * TRACER_W, 0, r[0]))
	return st.commit()


## 총구 화염(총 방향 +z): 가운데가 하얗게 밝고 가시 끝은 투명한 별 모양
static func _flare() -> ArrayMesh:
	var rim := []
	for side in [1, -1]:
		var half := []
		for i in FLARE.size():
			half.append([Vector3(0, 0, FLARE[i][1]).rotated(Vector3.UP, side * deg_to_rad(FLARE[i][0])), Color.BLACK])
			var next: float = FLARE[i + 1][0] if i + 1 < FLARE.size() else 180.0
			half.append([Vector3(0, 0, 0.22).rotated(Vector3.UP, side * deg_to_rad((FLARE[i][0] + next) / 2.0)), FLASH])
		if side < 0:
			half.reverse()
		rim.append_array(half)
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in rim.size():
		for v in [[Vector3.ZERO, Color.WHITE], rim[i], rim[(i + 1) % rim.size()]]:
			st.set_color(v[1])
			st.add_vertex(v[0])
	return st.commit()


func _cubes(size: float, count: int, mat: Material) -> MultiMeshInstance3D:
	var box := BoxMesh.new()
	box.size = Vector3.ONE * size
	return _many(box, count, mat)


## data: 하나마다 색과 셰이더 값을 따로 준다
func _many(mesh: Mesh, count: int, mat: Material, data := false) -> MultiMeshInstance3D:
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_colors = data
	mm.use_custom_data = data
	mm.mesh = mesh
	mm.instance_count = count
	mm.visible_instance_count = 0
	var mi := MultiMeshInstance3D.new()
	mi.multimesh = mm
	mi.material_override = mat
	mi.custom_aabb = AABB(Vector3(-500, -5, -500), Vector3(1000, 20, 1000))  # 매 프레임 움직이므로 화면 밖으로 잘못 잘리지 않게
	add_child(mi)
	return mi


## 비: 레이드 내내 / 폭풍: 남은 시간이 거의 없을 때 옆으로 몰아치는 모래. 플레이어 위에서 떨어진다
func setup_weather(rain: bool) -> void:
	_weather = CPUParticles3D.new()
	_weather.amount = 45 if low else 90
	_weather.lifetime = 0.55
	_weather.local_coords = false
	_weather.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	_weather.emission_box_extents = Vector3(17, 1, 12)
	_weather.gravity = Vector3.ZERO
	_weather.spread = 2.0
	_weather.particle_flag_align_y = true
	var streak := BoxMesh.new()
	streak.size = Vector3(0.025, 0.8, 0.025)
	_weather.mesh = streak
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.vertex_color_use_as_albedo = true
	_weather.material_override = mat
	_blow(Vector3(0.18, -1.0, 0.1), 21.0, Color(RAIN, 0.4))
	_weather.emitting = rain
	_weather.rotation.y = turn
	add_child(_weather)


func _blow(dir: Vector3, speed: float, color: Color) -> void:
	_weather.direction = dir
	_weather.initial_velocity_min = speed
	_weather.initial_velocity_max = speed * 1.15
	_weather.color = color


func follow_weather(at: Vector2, storm: bool, outside: bool) -> void:
	_weather.visible = outside
	_weather.position = Vector3(at.x, 0, at.y) + Vector3(-6.0 if storm else -1.5, 4.0 if storm else 9.0, -1.0).rotated(Vector3.UP, turn)
	if storm and not _storm:
		_storm = true
		_blow(Vector3(1.0, -0.35, 0.15), 30.0, Color(DUST, 0.55))
		_weather.emitting = true


## 로딩창 뒤에서 모든 연출을 바닥 아래(보이지 않는 곳)에 한 번 그린다. 첫 발에서 끊기지 않게 한다.
func prewarm(at: Vector2) -> void:
	var under := Vector3(at.x, -1.0, at.y)
	_warm = WARM_FRAMES
	_tracers.multimesh.set_instance_transform(0, Transform3D(Basis(), under))
	_tracers.multimesh.visible_instance_count = 1
	_flashes[0].position = under
	_flashes[0].visible = true
	_flash_t[0] = FLASH_SEC * WARM_FRAMES
	if _light:
		_light.position = under
		_light.visible = true
		_light_t = FLASH_SEC
	_bursts[0].position = under
	_bursts[0].restart()
	_splats[0].position = under
	_splats[0].visible = true
	_pulse(at, 0.1)
	_pulses[0].position = under
	_wave_list.append({"at": under, "r": 0.1, "t": 0.0, "color": Color.BLACK, "up": 0})
	for m in [_throws, _smokes, _blasts, _rims, _dots]:
		m.multimesh.set_instance_transform(0, Transform3D(Basis(), under))
		m.multimesh.visible_instance_count = 1


## 이번 tick의 사건을 연출로. can_see: 지도 좌표 -> bool (시야 밖의 적 연출은 그리지 않는다)
func consume(events: Array, sim) -> void:
	for e in events:
		match e.type:
			"shot":
				if e.by < 0 or Senses.can_see(sim, e.from):  # 나와 동료의 것은 늘
					_flash(e.from, e.dir, e.by < 0)
			"impact":
				if e.by < 0 or Senses.can_see(sim, e.at):
					_trails.append({"at": e.at, "dir": e.dir, "alt": e.alt, "slope": e.slope, "len": _trail_len(e.speed, e.flown, e.by < 0), "speed": e.speed, "mine": e.by < 0})
				if Senses.can_see(sim, e.at) and (e.surface != "ground" or e.alt < HEIGHT * 2.0):  # 위로 쏜 총알은 바닥에 떨어지지 않는다
					_burst(e.at, e.dir, e.surface).position.y += e.alt - HEIGHT
			"pierce":  # 들어간 쪽으로 튀고 나간 쪽으로 뿜는다
				if Senses.can_see(sim, e.at - e.dir * 0.3) or e.by < 0:
					for dir in [e.dir, -e.dir]:
						_burst(e.at, dir, e.surface).position.y += e.alt - HEIGHT
			"broken":
				var r := Rect2(e.rect)
				if Senses.can_see(sim, sim.player.pos.clamp(r.position - Vector2(0.1, 0.1), r.end + Vector2(0.1, 0.1))):
					for k in 4:
						_burst(r.position + r.size * Vector2(_rng.randf(), _rng.randf()), Vector2.ZERO, e.surface).position.y -= 0.6
			"lamp":
				if Senses.can_see(sim, e.at, true):
					_burst(e.at, Vector2.ZERO, "glass")
			"glass":
				if Senses.can_see(sim, e.at):
					_burst(e.at, Vector2(e.dir), "glass")
			"enemy_hit":
				if sim.enemies[e.index].perch == 0:
					_splat(e.at, Vector2.ZERO, 0.45)
			"enemy_died":
				_splat(sim.enemies[e.index].pos, Vector2.ZERO, 0.9)
			"player_hit":
				_splat(sim.player.pos, e.dir, 0.4)
			"drone_hit":
				_burst(Vector2(e.at.x, e.at.z), Vector2.ZERO, "wall").position = e.at
			"swing":
				_show_swing(e.from, e.dir, e.arc, e.reach)
			"explosion":
				_pulse(e.at, e.radius, e.get("y", 0.0))
				for k in 4:
					_burst(e.at + Vector2.from_angle(_rng.randf() * TAU) * _rng.randf_range(0.2, 1.0), Vector2.ZERO, "ground")
				if _light:
					_light.position = place.call(e.at, 1.5)
					_light.light_energy = 2.0
					_light.omni_range = float(e.radius) * 2.0
					_light.visible = true
					_light_t = PULSE_SEC
			"beep":
				_pulse(e.at, 1.0)
			"noise":
				_noise(e, sim)


## 날아가는 총알: 머리는 총알 위치, 꼬리는 지나온 쪽으로 (쏜 자리보다 뒤로는 늘지 않는다). flak: 적이 드론에게 쏜 총알 (높이가 있다). late: 화면이 마지막 tick보다 뒤처진 시간(초)
func draw_bullets(bullets: Array, can_see: Callable, flak := [], late := 0.0) -> void:
	if _warm > 0:
		_warm -= 1
		return
	var lines := _trails.duplicate()
	for b in flak:
		lines.append({"from": b.pos, "dir": b.dir, "len": _trail_len(b.speed, float(b.w.range) - b.left, false), "speed": b.speed, "mine": false})
	for b in bullets:
		var mine: bool = b.by < 0
		if not (mine or can_see.call(b)):
			continue
		if b.lofty:  # 자리는 평면, 높이는 땅에서 잰 것
			lines.append({"from": Vector3(b.pos.x, b.alt, b.pos.y), "dir": Vector3(b.dir.x, b.slope, b.dir.y).normalized(), "len": _trail_len(b.speed, float(b.w.range) - float(b.left), mine), "speed": b.speed, "mine": mine})
		else:
			lines.append({"at": b.pos, "dir": b.dir, "alt": b.alt, "slope": b.slope, "len": _trail_len(b.speed, float(b.w.range) - float(b.left), mine), "speed": b.speed, "mine": mine})
	var mm := _tracers.multimesh
	mm.visible_instance_count = mini(lines.size(), MAX_BULLETS)
	for i in mm.visible_instance_count:
		var t: Dictionary = lines[i]
		var way: Vector3 = t.dir if t.has("from") else Vector3(t.dir.x, t.slope, t.dir.y)
		var back: Vector3 = way * minf(t.speed * late, t.len) if i >= _trails.size() else Vector3.ZERO  # 이미 멈춘 것은 그 자리에
		mm.set_instance_transform(i, _line((t.from if t.has("from") else place.call(t.at, t.alt)) - back, way, t.len))
		mm.set_instance_color(i, TRACER if t.mine else TRACER_ENEMY)


## 머리가 at에 있고 dir의 뒤쪽으로 length만큼 뻗은 줄. 늘린 다음 돌려야 어느 방향이든 곧게 늘어난다
static func _line(at: Vector3, dir: Vector3, length: float) -> Transform3D:
	return Transform3D(Basis.looking_at(dir, Vector3.UP if absf(dir.y) < 0.99 else Vector3.RIGHT) * Basis.from_scale(Vector3(1, 1, length)), at)


## 궤적의 길이. 쏜 자리보다 뒤로는 늘지 않는다
func _trail_len(speed: float, flown: float, mine: bool) -> float:
	return clampf(minf(speed * TRACER_K * (1.0 if mine else 0.6), flown), 0.05, TRACER_MAX)


## 던진 물건: 포물선으로 날아가 바닥에 놓인다
func draw_throws(throws: Array) -> void:
	if _warm > 0:
		return
	var n := mini(throws.size(), MAX_THROWS)
	for i in n:
		var g: Dictionary = throws[i]
		_throws.multimesh.set_instance_transform(i, Transform3D(Basis(Vector3(1, 0, 0), minf(g.age, g.way[-1].t) * 13.0), place.call(g.pos, g.y)))
	_throws.multimesh.visible_instance_count = n


## 던지려는 물건이 날아가고 튕길 길(Flight.path)을 점으로
func draw_way(way: Array) -> void:
	if _warm > 0:
		return
	var n := mini(way.size(), MAX_DOTS)
	for i in n:
		_dots.multimesh.set_instance_transform(i, Transform3D(Basis(), place.call(way[i].pos, way[i].y)))
	_dots.multimesh.visible_instance_count = n


## 곧 터질 수류탄의 범위(sim.blasts). 안쪽 원이 테두리까지 차오르면 터진다. 적의 것은 적 총알과 같은 주황
func draw_blasts(blasts: Array) -> void:
	if _warm > 0:
		return
	var n := mini(blasts.size(), MAX_BLASTS)
	for i in n:
		var b: Dictionary = blasts[i]
		var color := TRACER_ENEMY if b.foe else Color.WHITE
		var r: float = b.radius
		_rims.multimesh.set_instance_transform(i, Transform3D(Basis().scaled(Vector3(r, 1.0, r)), place.call(b.pos, b.y + 0.05)))
		_rims.multimesh.set_instance_color(i, Color(color, 0.9))
		for k in 2:
			var s: float = maxf(0.01, r * (1.0 if k == 0 else b.k))
			_blasts.multimesh.set_instance_transform(i * 2 + k, Transform3D(Basis().scaled(Vector3(s, 1.0, s)), place.call(b.pos, b.y + 0.04 + 0.01 * k)))
			_blasts.multimesh.set_instance_color(i * 2 + k, Color(color, 0.16 if k == 0 else 0.22))
	_rims.multimesh.visible_instance_count = n
	_blasts.multimesh.visible_instance_count = n * 2


## 연막: 천천히 부풀었다 가라앉는 반투명 블록 뭉치. 끝나기 전에 줄어든다
func draw_smokes(smokes: Array) -> void:
	if _warm > 0:
		return
	var n := 0
	for s in smokes.slice(0, MAX_SMOKES):
		var k := clampf(s.left / 1.5, 0.0, 1.0)
		for j in PUFFS:
			var p: Vector2 = s.pos + Vector2.from_angle(j * 2.4) * s.r * 0.85 * sqrt((j + 0.5) / PUFFS)
			var size: float = s.r * 0.6 * k * (0.85 + 0.15 * sin(_clock * 1.3 + j * 1.7))
			_smokes.multimesh.set_instance_transform(n, Transform3D(Basis(Vector3.UP, j * 0.7 + _clock * 0.15).scaled(Vector3.ONE * size),
					place.call(p, 0.6 + 0.35 * sin(_clock * 0.8 + j))))
			n += 1
	_smokes.multimesh.visible_instance_count = n


## 시간이 다 된 다음 프레임에 끈다: 프레임이 느려(30fps 이하) dt가 FLASH_SEC보다 커도 적어도 한 번은 그려진다
func _process(dt: float) -> void:
	_clock += dt
	if _swing_t > 0.0:
		_swing_t -= dt
	elif _swing.visible:
		_swing.visible = false
	for i in _pulses.size():
		if _pulse_t[i] > 0.0:
			_pulse_t[i] -= dt
			_pulses[i].scale = Vector3.ONE * _pulse_r[i] * lerpf(1.0, 0.35, maxf(0.0, _pulse_t[i]) / PULSE_SEC)
		elif _pulses[i].visible:
			_pulses[i].visible = false
	_wave_list = _wave_list.filter(func(w): return w.t < 1.0)
	for i in _wave_list.size():
		var w: Dictionary = _wave_list[i]
		_waves.multimesh.set_instance_transform(i, Transform3D(Basis(Vector3.UP, turn).scaled(Vector3.ONE * w.r), w.at))
		_waves.multimesh.set_instance_color(i, w.color)
		_waves.multimesh.set_instance_custom_data(i, Color(w.t, w.r, w.up, 0.0))
		w.t += dt / WAVE_SEC
	_waves.multimesh.visible_instance_count = _wave_list.size()
	for t in _trails:  # 꼬리가 총알의 빠르기로 따라 들어온다
		t.len -= t.speed * dt
	_trails = _trails.filter(func(t): return t.len > 0.0)
	for i in _flashes.size():
		if _flash_t[i] > 0.0:
			_flash_t[i] -= dt
		elif _flashes[i].visible:
			_flashes[i].visible = false
	if _light:
		if _light_t > 0.0:
			_light_t -= dt
		elif _light.visible:
			_light.visible = false


func _flash(from: Vector2, dir: Vector2, mine: bool) -> void:
	var f := _flashes[_next_flash]
	_flash_t[_next_flash] = FLASH_SEC
	_next_flash = (_next_flash + 1) % _flashes.size()
	var at := from + dir * MUZZLE
	f.position = place.call(at, HEIGHT)
	f.basis = Basis(Vector3.UP, atan2(dir.x, dir.y)).scaled(Vector3.ONE * _rng.randf_range(0.8, 1.2))  # 긴 쪽(z)을 총 방향으로
	f.visible = true
	if _light and (mine or _light_t <= 0.0):  # 빛은 하나뿐이라 내 총이 먼저
		_light.light_energy = FLASH_LIGHT[0]
		_light.omni_range = FLASH_LIGHT[1]
		_light.position = f.position + Vector3(0, 0.3, 0)
		_light.visible = true
		_light_t = FLASH_SEC


## 바닥에 퍼지는 빛 (폭발, 유인기)
func _pulse(at: Vector2, radius: float, y := 0.0) -> void:
	_pulses[_next_pulse].position = place.call(at, y + 0.25)
	_pulses[_next_pulse].visible = true
	_pulse_t[_next_pulse] = PULSE_SEC
	_pulse_r[_next_pulse] = radius
	_next_pulse = (_next_pulse + 1) % _pulses.size()


## 보이지 않는 적의 소리: 내가 선 층의 바닥에 파형을 띄운다. 멀수록 흐리고 자리가 더 빗나간다. 화면 밖은 방향 호(FxOverlay.sound)만 알린다
func _noise(e: Dictionary, sim) -> void:
	var off: Vector2 = sim.flat(e.at) - sim.flat(sim.player.pos)
	off += Vector2.from_angle(_rng.randf() * TAU) * _rng.randf() * off.length() * WAVE_BLUR
	var at: Vector3 = place.call(sim.player.pos, 0.05) + Vector3(off.x, 0, off.y)
	if not in_view.call(at):
		return
	if _wave_list.size() == MAX_WAVES:
		_wave_list.pop_front()
	_wave_list.append({"at": at, "r": WAVE_R[e.kind], "t": 0.0, "up": e.up,
		"color": Color(TRACER_ENEMY if e.kind == "shot" else NOISE, lerpf(0.45, 1.0, e.volume))})


## 근접 궤적: 실제로 때리는 부채꼴 그대로
func _show_swing(from: Vector2, dir: Vector2, arc: float, reach: float) -> void:
	if _swing_key != Vector2(arc, reach):
		_swing_key = Vector2(arc, reach)
		var st := SurfaceTool.new()
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		for i in 12:
			for a in [null, i, i + 1]:
				var v := Vector3.ZERO if a == null else Vector3(0, 0, reach).rotated(Vector3.UP, deg_to_rad(arc) * (a / 12.0 - 0.5))
				st.add_vertex(v)
		_swing.mesh = st.commit()
	_swing.position = place.call(from, 0.9)
	_swing.rotation.y = atan2(dir.x, dir.y)
	_swing.visible = true
	_swing_t = SWING_SEC


func _burst(at: Vector2, dir: Vector2, surface: String) -> CPUParticles3D:
	var p := _bursts[_next_burst]
	_next_burst = (_next_burst + 1) % _bursts.size()
	match surface:
		"body":
			p.color = BLOOD
			p.position = place.call(at, 1.0)
			p.direction = Vector3(dir.x, 0.4, dir.y)  # 뚫고 나간 쪽으로
		"wall", "steel":
			p.color = CHIP
			p.position = place.call(at - dir * 0.15, HEIGHT)  # 바깥벽은 판정보다 두껍게 그려진다: 그 앞에서
			p.direction = Vector3(-dir.x, 0.5, -dir.y)  # 튀어 돌아온다
		"wood", "plaster", "sandbag":
			p.color = SURFACE[surface]
			p.position = place.call(at, HEIGHT)
			p.direction = Vector3(-dir.x, 0.5, -dir.y)
		"glass":
			p.color = GLASS
			p.position = place.call(at, 1.5)
			p.direction = Vector3(dir.x, 0.2, dir.y)
		_:
			p.color = DUST
			p.position = place.call(at, 0.1)
			p.direction = Vector3.UP
	p.restart()
	return p


func _splat(at: Vector2, dir: Vector2, size: float) -> void:
	var s := _splats[_next_splat]
	_next_splat = (_next_splat + 1) % _splats.size()
	var p := at + dir * 0.3
	s.position = place.call(p, SPLAT_Y)
	s.layers = 2 << block.call(p)
	s.basis = Basis(Vector3.UP, _rng.randf() * TAU)
	s.scale = Vector3.ONE * size * _rng.randf_range(0.8, 1.2)
	s.visible = true
