## 로딩창: 무거운 화면(거점·레이드)을 짓는 동안 덮는다. run()이 끝나면 스스로 사라진다.
extends CanvasLayer

const Style = preload("res://scenes/ui/ui_style.gd")
const MIN_SEC := 0.6  # 너무 빨리 깜빡이지 않게 최소 표시 시간
const TIPS := [
	"걷기(스틱을 살짝)는 발소리가 나지 않습니다.",
	"이동 스틱을 끝까지 밀면 스태미나를 쓰며 전력질주합니다. 겨누거나 쏘는 동안은 아낍니다.",
	"총알은 날아갑니다. 옆으로 비키거나 구르면 피할 수 있습니다.",
	"안전 주머니에 넣은 물건은 죽어도 남습니다.",
	"총소리를 들은 적은 소리 난 곳으로 찾아옵니다.",
	"머리 위 ?는 의심, !는 발견, 돌아가는 화살표는 재장전 중입니다.",
	"근접 무기는 소리가 작아 조용히 처리할 때 좋습니다.",
	"풀숲 안에 가만히 있으면 적이 잘 알아보지 못합니다.",
	"낮은 엄폐물에 붙으면 나는 넘겨 쏘고, 날아오는 총알은 얼마쯤 막아 줍니다.",
	"위층에서는 창에 바짝 붙어야 바로 아래 땅까지 보입니다.",
	"적이 재장전을 외치면 밀고 들어갈 때입니다.",
	"유저 방의 침대에서 자면 다음 출격의 시간을 고르고 날씨를 바꿀 수 있습니다.",
	"가방 칸은 누르면 살펴보고, 두 번 누르면 옮기고, 창 밖으로 끌면 버립니다.",
	"약과 투척물은 가방에서 고른 뒤 퀵 1~3에 지정하면 화면 버튼으로 씁니다.",
	"겨누던 투척을 그만두려면 취소 버튼 위에서 손을 떼세요.",
	"작업대에서 화약과 구리선으로 탄을, 렌즈로 조준기를 만들 수 있습니다.",
	"처치와 생환, 의뢰로 레벨이 오르면 시설과 제작법이 열립니다.",
]

var _bar: ProgressBar


func _init() -> void:
	layer = 20


## title을 띄우고 work를 실행한 뒤 닫는다. 호출 측은 await로 기다린다.
func run(title: String, work: Callable) -> void:
	var root := Control.new()
	root.theme = Style.make_theme()
	add_child(root)
	root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var bg := ColorRect.new()
	bg.color = Style.BG
	root.add_child(bg)
	bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var center := CenterContainer.new()
	root.add_child(center)
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 14)
	center.add_child(v)
	v.add_child(Style.label(title, 30))
	_bar = ProgressBar.new()
	_bar.custom_minimum_size = Vector2(520, 8)
	_bar.show_percentage = false
	v.add_child(_bar)
	v.add_child(Style.label(TIPS[randi() % TIPS.size()], 16, Style.DIM))
	var started := Time.get_ticks_msec()
	_bar.value = 20.0
	await get_tree().process_frame  # 로딩창이 먼저 그려지게
	await get_tree().process_frame
	work.call()
	_bar.value = 80.0
	while Time.get_ticks_msec() - started < MIN_SEC * 1000.0:
		await get_tree().process_frame
		_bar.value = minf(100.0, _bar.value + 4.0)
	queue_free()
