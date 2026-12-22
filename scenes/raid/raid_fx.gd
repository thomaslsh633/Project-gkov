## 레이드 3D 연출: 예광, 총구 화염, 맞은 자리 파편, 바닥 자국.
## RaidSim의 bullets와 events를 읽어 그리기만 한다. 규칙을 모르고 sim을 바꾸지 않는다.
## 연출 난수는 자기 것(_rng)을 쓴다: sim.rng를 쓰면 같은 시드의 판이 달라진다.
## 색은 월드 연출에만 쓴다 (UI는 무채색 원칙 그대로). 노드는 모두 풀에서 재사용하고 매 프레임 만들지 않는다.
extends Node3D

const TRACER := Color(1.0, 0.9, 0.55)          # 내 총알: 연노랑
const TRACER_ENEMY := Color(1.0, 0.55, 0.3)    # 적 총알: 주황, 더 짧게
const FLASH := Color(1.0, 0.85, 0.5)
const BLOOD := Color(0.45, 0.03, 0.03)
const CHIP := Color(0.78, 0.78, 0.74)          # 벽 파편
const DUST := Color(0.52, 0.48, 0.42)          # 바닥 흙먼지

const HEIGHT := 1.2        # 총구·궤적 높이 (raid.gd AIM_HEIGHT와 같다)
const MUZZLE := 0.75       # 몸 중심에서 총구 끝까지 (보이는 위치만. 총알은 몸 중심에서 나간다). 더 짧으면 팔·총에 가린다
const TRACER_K := 0.035    # 예광 길이 = 탄속 × 이 값 (초)
const TRACER_MAX := 2.4
const MAX_BULLETS := 64
const FLASH_SEC := 0.05
const BURSTS := 12
const SPLATS := 48
const SPLATS_LOW := 16
const SPLAT_Y := 0.015     # 시야 안개 판(0.03) 아래: 시야 밖에서는 같이 어두워진다
const WARM_FRAMES := 3     # 로딩창이 덮고 있는 동안 한 번씩 그려 셰이더를 미리 컴파일한다

var low := false           # 효과 낮게: 입자 절반, 라이트 끔, 자국 16개
var _rng := RandomNumberGenerator.new()
var _tracers: MultiMeshInstance3D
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


func setup(p_low: bool) -> void:
	low = p_low
	_rng.randomize()
	var glow := StandardMaterial3D.new()  # 예광·화염: 빛나는 덧그리기
	glow.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	glow.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	glow.vertex_color_use_as_albedo = true
	glow.albedo_color = Color.WHITE

	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_colors = true
	var stick := BoxMesh.new()
	stick.size = Vector3(0.08, 0.08, 1.0)  # 길이 1: 총알마다 z로 늘린다. 폰 화면에서 보이는 굵기
	mm.mesh = stick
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
	var plane := PlaneMesh.new()
	plane.size = Vector2(0.5, 0.9)  # 총 방향으로 긴 섬광
	for i in 4:
		var f := MeshInstance3D.new()
		f.mesh = plane
		f.material_override = flash_mat
		f.visible = false
		add_child(f)
		_flashes.append(f)
		_flash_t.append(0.0)
	if not low:
		_light = OmniLight3D.new()
		_light.light_color = FLASH
		_light.light_energy = 2.0
		_light.omni_range = 3.0
		_light.shadow_enabled = false
		_light.visible = false
		add_child(_light)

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


## 이번 tick의 사건을 연출로. can_see: 지도 좌표 -> bool (시야 밖의 적 연출은 그리지 않는다)
func consume(events: Array, sim) -> void:
	for e in events:
		match e.type:
			"shot":
				if e.by == -1 or sim.can_see(e.from):
					_flash(e.from, e.dir, e.by == -1)
			"impact":
				if sim.can_see(e.at):
					_burst(e.at, e.dir, e.surface)
			"enemy_hit":
				_splat(e.at, Vector2.ZERO, 0.45)
			"enemy_died":
				_splat(sim.enemies[e.index].pos, Vector2.ZERO, 0.9)
			"player_hit":
				_splat(sim.player.pos, e.dir, 0.4)


## 날아가는 총알: 머리는 총알 위치, 꼬리는 지나온 쪽으로 (쏜 자리보다 뒤로는 늘지 않는다)
func draw_bullets(bullets: Array, can_see: Callable) -> void:
	if _warm > 0:
		_warm -= 1
		return
	var mm := _tracers.multimesh
	var n := 0
	for b in bullets:
		if n == MAX_BULLETS:
			break
		var mine: bool = b.by == -1
		if not mine and not can_see.call(b.pos):
			continue
		var traveled := float(b.w.range) - float(b.left)
		var length := clampf(minf(float(b.speed) * TRACER_K * (1.0 if mine else 0.6), traveled), 0.05, TRACER_MAX)
		var d := Vector3(b.dir.x, 0, b.dir.y)
		var head := Vector3(b.pos.x, HEIGHT, b.pos.y)
		var basis := Basis.looking_at(d).scaled(Vector3(1, 1, length))
		mm.set_instance_transform(n, Transform3D(basis, head - d * length / 2.0))
		mm.set_instance_color(n, TRACER if mine else TRACER_ENEMY)
		n += 1
	mm.visible_instance_count = n


## 시간이 다 된 다음 프레임에 끈다: 프레임이 느려(30fps 이하) dt가 FLASH_SEC보다 커도 적어도 한 번은 그려진다
func _process(dt: float) -> void:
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
	f.position = Vector3(at.x, HEIGHT, at.y)
	f.basis = Basis(Vector3.UP, atan2(dir.x, dir.y)).scaled(Vector3.ONE * _rng.randf_range(0.8, 1.2))  # 긴 쪽(z)을 총 방향으로
	f.visible = true
	if _light and mine:
		_light.position = f.position + Vector3(0, 0.3, 0)
		_light.visible = true
		_light_t = FLASH_SEC


func _burst(at: Vector2, dir: Vector2, surface: String) -> void:
	var p := _bursts[_next_burst]
	_next_burst = (_next_burst + 1) % _bursts.size()
	match surface:
		"body":
			p.color = BLOOD
			p.position = Vector3(at.x, 1.0, at.y)
			p.direction = Vector3(dir.x, 0.4, dir.y)  # 뚫고 나간 쪽으로
		"wall":
			p.color = CHIP
			p.position = Vector3(at.x, HEIGHT, at.y)
			p.direction = Vector3(-dir.x, 0.5, -dir.y)  # 튀어 돌아온다
		_:
			p.color = DUST
			p.position = Vector3(at.x, 0.1, at.y)
			p.direction = Vector3.UP
	p.restart()


func _splat(at: Vector2, dir: Vector2, size: float) -> void:
	var s := _splats[_next_splat]
	_next_splat = (_next_splat + 1) % _splats.size()
	var p := at + dir * 0.3
	s.position = Vector3(p.x, SPLAT_Y, p.y)
	s.basis = Basis(Vector3.UP, _rng.randf() * TAU)
	s.scale = Vector3.ONE * size * _rng.randf_range(0.8, 1.2)
	s.visible = true
