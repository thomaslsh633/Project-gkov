## 6파츠 블록 캐릭터. 리그(data/character_rig.json)와 스킨 텍스처를 받아 스스로 조립한다.
## 게임 상태나 다른 씬을 모른다: 누가 build()/pose()를 호출하는지와 무관하게 동작한다.
extends Node3D

const PixelBox = preload("res://core/box_mesh.gd")

const FLASH_SEC := 0.05
const FLASH_WHITE := 0.65  # 번쩍일 때 스킨 위에 더하는 흰색 (1 = 새하얘서 스킨이 안 보임)

var parts := {}    # 파츠 id -> 회전 피벗 Node3D
var sockets := {}  # 소켓 id -> Node3D (무기·가방·헬멧을 붙이는 곳)
var _mats: Array[StandardMaterial3D] = []
var _flash_t := 0.0
var _bright := Color.WHITE


## 리그의 pivot은 모두 캐릭터 발밑 기준 텍셀 좌표다. 부모 파츠 기준으로 바꿔서 배치한다.
func build(rig: Dictionary, skin: Texture2D) -> void:
	for c in get_children():
		c.queue_free()
	parts.clear()
	sockets.clear()
	_mats.clear()
	var m := float(rig.meters_per_texel)
	var tex := float(rig.texture_size)
	var inner := _material(skin, false)
	var outer := _material(skin, true)
	var pivots := {}
	for p in rig.parts:
		var node := Node3D.new()
		node.name = p.id
		parts[p.id] = node
		pivots[p.id] = Vector3(p.pivot[0], p.pivot[1], p.pivot[2])
		for layer in [[p.uv, 0.0, inner], [p.outer_uv, float(rig.outer_inflate), outer]]:
			var mi := MeshInstance3D.new()
			mi.mesh = PixelBox.build(p.size, layer[0], p.origin, layer[1], tex, m)
			mi.material_override = layer[2]
			node.add_child(mi)
	for p in rig.parts:
		var parent: Node3D = parts.get(p.parent, self)
		var parent_pivot: Vector3 = pivots.get(p.parent, Vector3.ZERO)
		parts[p.id].position = (pivots[p.id] - parent_pivot) * m
		parent.add_child(parts[p.id])
	for s in rig.sockets:
		var node := Node3D.new()
		node.name = "socket_" + s.id
		node.position = Vector3(s.offset[0], s.offset[1], s.offset[2]) * m
		parts[s.part].add_child(node)
		sockets[s.id] = node


## walk_phase: 걸음 위상(라디안) / walk_amount: 0~1 보폭 / aim: 0~1 오른팔 조준 자세
func pose(walk_phase: float, walk_amount: float, aim: float) -> void:
	if parts.is_empty():
		return
	var swing := sin(walk_phase) * 0.8 * walk_amount
	parts.leg_r.rotation.x = swing
	parts.leg_l.rotation.x = -swing
	parts.arm_l.rotation.x = swing
	parts.arm_r.rotation.x = lerpf(-swing, -PI / 2.0, aim)  # -X 회전 = 팔이 앞(+Z)으로


## 맞은 순간 온몸이 반투명한 흰색으로 덮여 번쩍인다 (스킨은 비쳐 보인다)
func flash() -> void:
	_flash_t = FLASH_SEC
	_glow(FLASH_WHITE)


## 시간이 다 된 다음 프레임에 끈다: 프레임이 느려도 한 번은 하얗게 그려진다
func _process(dt: float) -> void:
	if _flash_t > 0.001:
		_flash_t -= dt
	elif _flash_t != 0.0:
		_flash_t = 0.0
		_glow(0.0)


## 둘레의 조명보다 몇 배 밝게 보일지와 그 색 (등불 아래)
func shine(k: Color) -> void:
	if not k.is_equal_approx(_bright):
		_bright = k
		for m in _mats:
			m.albedo_color = k


func _glow(white: float) -> void:
	for m in _mats:
		m.emission_energy_multiplier = white


func _material(skin: Texture2D, cutout: bool) -> StandardMaterial3D:
	var mat := StandardMaterial3D.new()
	mat.albedo_texture = skin
	mat.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	mat.emission_enabled = true  # 늘 켜 두고 세기만 바꾼다: 첫 피격에 셰이더를 새로 만들며 끊기지 않게
	mat.emission = Color.WHITE
	mat.emission_energy_multiplier = 0.0
	_mats.append(mat)
	if cutout:  # 바깥 레이어: 투명 픽셀은 잘라내서 정렬 문제 없이 그린다
		mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR
		mat.alpha_scissor_threshold = 0.5
	return mat
