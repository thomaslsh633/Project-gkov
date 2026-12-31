## 침대 화면: 왼쪽 24시간 시계판(돌려서 일어날 시각을 고른다), 오른쪽 지금과 일어날 시각, 아래 "잠자기".
## 잠자기를 누르면 바늘이 고른 시각까지 빠르게 돈 뒤 sleep_pressed로 알린다. 날씨는 그때 새로 뽑힌다 (core/weather.gd).
## 은신처 화면(hideout.gd)이 한 번만 만들어 두고 show_sky로 다시 그린다.
extends VBoxContainer

signal sleep_pressed(hour: int)

const Style = preload("res://scenes/ui/ui_style.gd")
const Weather = preload("res://core/weather.gd")
const SPIN_SEC := 1.8

var _db: Dictionary
var _sky := {}
var _dial: Dial
var _now: Label
var _now_name: Label
var _wake: Label
var _wake_name: Label
var _go: Button
var _spin: Tween


## 24시간 시계판: 정오가 위, 자정이 아래. 고리의 밝기가 그 시각의 밝기다
class Dial extends Control:
	signal turned(hour: int)
	const WIDTH := 46.0
	var lights := []  # 시각마다의 밝기 0~1
	var hour := 0.0   # 바늘
	var pick := 0     # 고른 시각

	func _draw() -> void:
		var c := size / 2.0
		var r := _radius()
		for h in lights.size():
			draw_arc(c, r, angle(h - 0.5), angle(h + 0.5), 8, Color(1, 1, 1, 0.08 + 0.5 * (lights[h] - 0.5)), WIDTH)
		var font := get_theme_default_font()
		for h in range(0, lights.size(), 3):
			draw_string(font, c + Vector2.from_angle(angle(h)) * (r - 48.0) + Vector2(-20, 6), str(h), HORIZONTAL_ALIGNMENT_CENTER, 40, 17, Style.DIM)
		draw_arc(c + Vector2.from_angle(angle(pick)) * r, 24.0, 0, TAU, 32, Style.ACCENT, 3.0, true)
		draw_line(c, c + Vector2.from_angle(angle(hour)) * (r + WIDTH / 2.0), Style.ACCENT, 4.0, true)
		draw_circle(c, 8.0, Style.ACCENT)

	func _gui_input(event: InputEvent) -> void:
		if event is InputEventMouseButton and event.pressed or event is InputEventMouseMotion and event.button_mask:
			var to: Vector2 = event.position - size / 2.0
			if to.length() > 30.0:  # 가운데에서는 방향이 튄다
				turned.emit(posmod(roundi((to.angle() - PI / 2.0) / TAU * lights.size()), lights.size()))

	static func angle(h: float) -> float:
		return h / Weather.DAY * TAU + PI / 2.0

	func _radius() -> float:
		return (minf(size.x, size.y) - WIDTH) / 2.0 - 4.0


func _init() -> void:
	size_flags_horizontal = SIZE_EXPAND_FILL
	size_flags_vertical = SIZE_EXPAND_FILL
	add_theme_constant_override("separation", 8)
	var top := HBoxContainer.new()
	top.size_flags_vertical = SIZE_EXPAND_FILL
	add_child(top)
	_dial = Dial.new()
	_dial.size_flags_horizontal = SIZE_EXPAND_FILL
	_dial.turned.connect(_pick)
	top.add_child(_dial)
	var side := VBoxContainer.new()
	side.custom_minimum_size.x = 420
	side.alignment = BoxContainer.ALIGNMENT_CENTER
	side.add_theme_constant_override("separation", 4)
	top.add_child(side)
	side.add_child(Style.label("지금", 17, Style.DIM))
	_now = Style.label("", 52)
	side.add_child(_now)
	_now_name = Style.label("", 22)
	side.add_child(_now_name)
	var gap := Control.new()
	gap.custom_minimum_size.y = 28
	side.add_child(gap)
	side.add_child(Style.label("일어날 시각", 17, Style.DIM))
	_wake = Style.label("", 52)
	side.add_child(_wake)
	_wake_name = Style.label("", 22)
	side.add_child(_wake_name)

	var bar := HBoxContainer.new()
	bar.add_theme_constant_override("separation", 8)
	bar.alignment = BoxContainer.ALIGNMENT_CENTER
	add_child(bar)
	for step in [-1, 1]:
		var b := Button.new()
		b.text = "−" if step < 0 else "+"
		b.custom_minimum_size = Vector2(96, 72)
		b.pressed.connect(func(): _pick(posmod(_dial.pick + step, Weather.DAY)))
		bar.add_child(b)
	_go = Button.new()
	_go.text = "잠자기"
	_go.custom_minimum_size = Vector2(280, 72)
	_go.add_theme_font_size_override("font_size", 22)
	_go.pressed.connect(_sleep)
	bar.add_child(_go)
	hidden.connect(func():  # 도는 중에 나가면 자지 않은 것으로 한다
		if _spin:
			_spin.kill())


func show_sky(profile: Dictionary, db: Dictionary) -> void:
	_db = db
	if _sky.is_empty():
		_dial.pick = posmod(int(profile.sky.hour) + Weather.DAY / 2, Weather.DAY)
	_sky = profile.sky
	_dial.lights = range(Weather.DAY).map(func(h): return Weather.band(db, h).light)
	_go.disabled = false
	_turn(int(_sky.hour))
	_now_name.text = Weather.condition(db, _sky).name
	_pick(_dial.pick)


func _pick(hour: int) -> void:
	if _go.disabled:
		return
	_dial.pick = hour
	_dial.queue_redraw()
	_wake.text = "%02d:00" % hour
	_wake_name.text = Weather.band(_db, hour).name


func _sleep() -> void:
	_go.disabled = true
	var from := int(_sky.hour)
	var to := from + posmod(_dial.pick - from - 1, Weather.DAY) + 1  # 같은 시각이면 하루를 잔다
	_spin = create_tween()
	_spin.tween_method(_turn, float(from), float(to), SPIN_SEC).set_trans(Tween.TRANS_SINE)
	_spin.tween_callback(func(): sleep_pressed.emit(_dial.pick))


func _turn(hour: float) -> void:
	_dial.hour = hour
	_dial.queue_redraw()
	_now.text = "%02d:%02d" % [posmod(int(hour), Weather.DAY), int(fmod(hour, 1.0) * 60.0)]
	_now_name.text = Weather.band(_db, posmod(int(hour), Weather.DAY)).name
