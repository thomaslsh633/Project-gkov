## UI 안의 3D 캐릭터 미리보기. 자기만의 3D 월드를 가지므로 다른 3D 씬과 섞이지 않는다.
## 드래그하면 회전한다.
extends SubViewportContainer

const BlockCharacter = preload("res://scenes/actors/block_character.gd")

var character: Node3D


func setup(rig: Dictionary, skin: Texture2D) -> void:
	stretch = true
	var vp := SubViewport.new()
	vp.own_world_3d = true
	vp.transparent_bg = true
	vp.msaa_3d = Viewport.MSAA_2X
	add_child(vp)

	var env := WorldEnvironment.new()
	env.environment = Environment.new()
	env.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.environment.ambient_light_color = Color(0.55, 0.6, 0.7)
	vp.add_child(env)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-45, 30, 0)
	vp.add_child(sun)
	var cam := Camera3D.new()
	cam.fov = 30
	vp.add_child(cam)
	cam.look_at_from_position(Vector3(0, 1.1, 4.2), Vector3(0, 0.95, 0))

	character = BlockCharacter.new()
	vp.add_child(character)
	character.build(rig, skin)
	character.rotation_degrees.y = 20


func _gui_input(event: InputEvent) -> void:
	if character and (event is InputEventScreenDrag or (event is InputEventMouseMotion and event.button_mask & MOUSE_BUTTON_MASK_LEFT)):
		character.rotation.y += event.relative.x * 0.01
		accept_event()
