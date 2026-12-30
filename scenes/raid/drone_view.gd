## 떠 있는 드론의 모습(임시 블록)과 바닥의 그림자. 그림자가 바로 아래의 땅이나 지붕에 깔려 고도를 알려 준다.
extends Node3D

const TILT := 0.22      # 나아가는 쪽으로 숙이는 각도(라디안)
const SPIN := 40.0      # 날개가 도는 빠르기 (라디안/초)

var _body := Node3D.new()
var _shade := MeshInstance3D.new()
var _wings: Array = []
var _was := Vector2.ZERO


func _init() -> void:
	visible = false
	add_child(_body)
	_block(_body, Vector3(0.34, 0.14, 0.44), Vector3.ZERO, 0.9)
	_block(_body, Vector3(0.12, 0.1, 0.06), Vector3(0, -0.04, 0.24), 0.15)  # 카메라: 앞(+Z)
	for x in [-0.3, 0.3]:
		for z in [-0.3, 0.3]:
			_block(_body, Vector3(0.06, 0.1, 0.06), Vector3(x, 0.02, z), 0.5)
			_wings.append(_block(_body, Vector3(0.42, 0.02, 0.05), Vector3(x, 0.09, z), 0.75))
	var disc := CylinderMesh.new()
	disc.top_radius = 0.4
	disc.bottom_radius = 0.4
	disc.height = 0.01
	_shade.mesh = disc
	_shade.material_override = StandardMaterial3D.new()
	_shade.material_override.albedo_color = Color(0, 0, 0, 0.55)
	_shade.material_override.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_shade.material_override.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	add_child(_shade)


## d: RaidSim.drone, ground: 바로 아래 땅이나 지붕의 높이
func follow(d: Dictionary, ground: float, dt: float) -> void:
	_body.position = Vector3(d.pos.x, d.alt, d.pos.y)
	_body.rotation.y = lerp_angle(_body.rotation.y, atan2(d.facing.x, d.facing.y), minf(1.0, dt * 10.0))
	_body.rotation.x = lerpf(_body.rotation.x, TILT if d.pos.distance_to(_was) > 0.01 else 0.0, minf(1.0, dt * 8.0))
	_was = d.pos
	for w in _wings:
		w.rotation.y += SPIN * dt
	_shade.position = Vector3(d.pos.x, ground + 0.06, d.pos.y)


static func _block(parent: Node3D, size: Vector3, at: Vector3, light: float) -> MeshInstance3D:
	var m := MeshInstance3D.new()
	m.mesh = BoxMesh.new()
	m.mesh.size = size
	m.material_override = StandardMaterial3D.new()
	m.material_override.albedo_color = Color(light, light, light)
	m.position = at
	parent.add_child(m)
	return m
