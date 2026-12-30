## 화면 터치 조작 부품: 원형 버튼(Pad)과 떠 있는 조이스틱(Stick). 레이드·거점 HUD가 함께 쓴다.
## 손가락 추적은 쓰는 쪽이 하고, 여기서는 상태와 그리기, 조작키 목록과 배치 계산(layout)을 맡는다.
extends RefCounted

const STICK_RADIUS := 70.0
const SIZES := [0.7, 1.5]  # 조작키별 크기의 범위
const TOP := 124.0         # 위쪽에서 조작키를 둘 수 없는 높이: 체력·시간·무기 정보와 일시정지·가방 버튼 자리

## 레이드 조작키. 순서 = 겹쳤을 때 먼저 눌리는 순서
## from + at = 기본 자리: 기준점(home 참고)에서 떨어진 거리, 오른손 기준
## size = 처음 크기 (없으면 1), locked = 없으면 게임을 할 수 없어 지울 수 없음, extra = 처음에는 꺼져 있고 설정에서 추가
## 세 손가락 배치: 왼손 엄지는 이동, 오른손 엄지는 조준 스틱을 계속 잡고, 오른손 검지가 오른쪽 위의 사격과 그 둘레를 누른다
const KEYS := {
	"reload": {"name": "재장전", "r": 40.0, "from": "top", "at": Vector2(-115, 149)},
	"roll": {"name": "구르기", "r": 40.0, "from": "top", "at": Vector2(116, 52)},
	"heal": {"name": "치료", "r": 40.0, "from": "top", "at": Vector2(126, 140)},
	"throw": {"name": "투척", "r": 40.0, "from": "top", "at": Vector2(4, 198)},  # 던질 것이 있을 때만 보인다
	# 퀵슬롯(약·투척물): 치료 아래로 쌓는다. 물건을 지정한 것만 보인다
	"quick1": {"name": "퀵 1", "r": 40.0, "from": "top", "at": Vector2(134, 227)},
	"quick2": {"name": "퀵 2", "r": 40.0, "from": "top", "at": Vector2(134, 313)},
	"quick3": {"name": "퀵 3", "r": 40.0, "from": "top", "at": Vector2(134, 399)},
	"interact": {"name": "상호작용", "r": 44.0, "from": "top", "at": Vector2(-119, 56), "locked": true},
	"fire": {"name": "사격", "r": 52.0, "size": 1.3, "from": "top", "at": Vector2(0, 80), "locked": true},  # 누르는 동안 사격, 위아래로 끌면 겨누는 층
	"drone": {"name": "드론", "r": 40.0, "from": "top", "at": Vector2(-86, 232)},  # 드론이 있을 때만 보인다. 조종하는 동안은 이것과 스틱만 남는다
	"cancel": {"name": "취소", "r": 40.0, "from": "bar", "at": Vector2(0, -124)},  # 크게 하면 재장전과 닿지 않게 위로. 취소할 것이 있을 때만 보인다
	"fire2": {"name": "사격 2", "r": 52.0, "from": "move", "at": Vector2(-40, -180), "extra": true},
	"swap": {"name": "무기 교체", "r": 40.0, "from": "move", "at": Vector2(75, -165), "extra": true},
	"primary": {"name": "주무기", "r": 40.0, "from": "move", "at": Vector2(-70, -300), "extra": true},  # 그 무기를 바로 든다. 이름은 장비 칸(core/bag.gd의 WEAPON_SLOTS)
	"secondary": {"name": "보조무기", "r": 40.0, "from": "move", "at": Vector2(20, -300), "extra": true},
	"melee": {"name": "근접무기", "r": 40.0, "from": "move", "at": Vector2(110, -300), "extra": true},
	"run": {"name": "전력질주", "r": 40.0, "from": "move", "at": Vector2(150, 0), "extra": true},  # 누를 때마다 켜고 끈다
	"walk": {"name": "걷기", "r": 40.0, "from": "move", "at": Vector2(240, 0), "extra": true},  # 위와 같다. 둘 중 하나만 켜진다
	"raise": {"name": "위층 조준", "r": 40.0, "from": "top", "at": Vector2(-210, 70), "extra": true},  # 사격 버튼을 끄는 것과 같다
	"lower": {"name": "아래층 조준", "r": 40.0, "from": "top", "at": Vector2(-210, 160), "extra": true},
	"ally": {"name": "동료", "r": 40.0, "from": "move", "at": Vector2(165, -182), "extra": true},  # 왼쪽 위의 동료 판을 누르는 것과 같다. 동료가 있을 때만 보인다
	"bag": {"name": "가방", "r": 40.0, "from": "move", "at": Vector2(155, -90), "extra": true},
	"pause": {"name": "일시정지", "r": 40.0, "from": "move", "at": Vector2(245, -90), "extra": true},
	"move": {"name": "이동 스틱", "r": STICK_RADIUS, "from": "move", "at": Vector2.ZERO, "locked": true, "stick": true},
	"aim": {"name": "조준 스틱", "r": STICK_RADIUS, "from": "aim", "at": Vector2.ZERO, "locked": true, "stick": true},
}


## 조작키의 기본 자리 (오른손 기준). m = Style.safe_margins
static func home(id: String, view: Vector2, m: Dictionary, settings: Dictionary) -> Vector2:
	var left: bool = settings.get("left_hand", false)  # 뒤집힌 뒤에 닿는 쪽의 노치 여백을 쓴다
	var y: float = view.y - m.bottom
	var s: float = settings.get("button_scale", 1.0)
	var fire := maxf(view.x * 0.782, view.x / 2.0 + 220.0 + 163.0 * s)  # 사격 버튼의 가로 자리: 좁은 화면에서도 가운데(캐릭터 자리)를 비워 둔다
	var from := {
		"move": Vector2((m.right if left else m.left) + 130.0, y - 130.0),
		"top": Vector2(fire, m.top + TOP),
		"aim": Vector2(fire - 30.0, y - 184.0),
		"bar": Vector2(view.x / 2.0 + 184.0, y),  # 진행 막대 오른쪽
	}
	return from[KEYS[id].from] + KEYS[id].at * s


## 화면에 놓을 조작키: {id: {at: 중심의 화면 좌표, r: 반지름, size: 키별 크기}}. 꺼진 키는 빠진다.
## settings.controls = {id: [x, y, 크기]}. x·y는 화면에 대한 비율(오른손 기준, 왼손 모드에서 뒤집힌다).
## 빈 배열 = 지운 키, 없는 id = 기본 상태
static func layout(view: Vector2, m: Dictionary, settings: Dictionary) -> Dictionary:
	var custom: Dictionary = settings.get("controls", {})
	var out := {}
	for id in KEYS:
		var k: Dictionary = KEYS[id]
		var c: Array = custom.get(id, [])
		if c.is_empty() and not k.has("locked") and (custom.has(id) or k.has("extra")):
			continue
		var at := home(id, view, m, settings) if c.is_empty() else Vector2(c[0], c[1]) * view
		var size: float = k.get("size", 1.0) if c.is_empty() else clampf(c[2], SIZES[0], SIZES[1])
		var r: float = k.r if k.has("stick") else k.r * size * settings.get("button_scale", 1.0)
		if settings.get("left_hand", false):
			at.x = view.x - at.x
		at = at.clamp(Vector2(m.left + r, m.top + TOP + r), Vector2(view.x - m.right - r, view.y - m.bottom - r))
		out[id] = {"at": at, "r": r, "size": size}
	return out


## 화면 좌표를 settings.controls의 한 항목으로 (layout의 반대)
static func entry(view: Vector2, settings: Dictionary, at: Vector2, size: float) -> Array:
	return [(view.x - at.x if settings.get("left_hand", false) else at.x) / view.x, at.y / view.y, size]


## 원형 터치 버튼
class Pad extends Control:
	var text := ""
	var radius := 40.0
	var held := false
	var enabled := true
	var lit := false  # 켜져 있음 (전력질주·걷기, 들고 있는 무기): 테두리를 굵게
	var notes := {}  # 이름 위아래에 작게 적는 것 {세로 자리(반지름에 대한 비율): 글자}
	var _edge := false
	var _drop := false

	func _init(p_text: String, p_radius: float) -> void:
		text = p_text
		radius = p_radius
		custom_minimum_size = Vector2.ONE * radius * 2.0
		size = custom_minimum_size
		mouse_filter = MOUSE_FILTER_IGNORE

	func hit(p: Vector2) -> bool:
		return enabled and visible and p.distance_to(global_position + size / 2.0) <= radius

	func set_held(v: bool) -> void:
		if v and not held:
			_edge = true
		if held and not v:
			_drop = true
		held = v
		queue_redraw()

	## 눌린 순간 한 번만 true
	func take_edge() -> bool:
		var e := _edge
		_edge = false
		return e

	## 눌렀다 뗀 순간 한 번만 true
	func take_drop() -> bool:
		var d := _drop
		_drop = false
		return d

	func _draw() -> void:
		var a := 1.0 if enabled else 0.35
		draw_circle(size / 2.0, radius, Color(1, 1, 1, (0.28 if held else 0.10) * a))
		draw_arc(size / 2.0, radius, 0, TAU, 48, Color(1, 1, 1, (0.85 if lit else 0.45) * a), 5.0 if lit else 2.0, true)
		var font := get_theme_default_font()
		var fs := 16 if radius < 60 else 22
		var w := font.get_string_size(text, HORIZONTAL_ALIGNMENT_CENTER, -1, fs).x
		if w > radius * 1.8:  # 작게 줄인 키에서도 글자가 원 안에 들어가게
			fs = int(fs * radius * 1.8 / w)
			w = font.get_string_size(text, HORIZONTAL_ALIGNMENT_CENTER, -1, fs).x
		draw_string(font, size / 2.0 + Vector2(-w / 2.0, fs * 0.35), text, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, Color(1, 1, 1, 0.9 * a))
		for dy in notes:
			draw_string(font, Vector2(0, size.y / 2.0 + radius * dy + 5.0), notes[dy], HORIZONTAL_ALIGNMENT_CENTER, size.x, 15, Color(1, 1, 1, 0.8 * a))


## 떠 있는 조이스틱: 왼쪽 영역 아무 곳이나 누른 자리가 중심이 된다
class Stick extends Control:
	var origin := Vector2.ZERO
	var knob := Vector2.ZERO
	var active := false
	var home := Vector2.ZERO
	var zone := 0.0     # 안쪽 링 (왼쪽: 걷기 구간, 오른쪽: 사격 시작 경계)
	var hot := false    # 바깥 링을 굵게: 전력질주 중 (조작키 편집에서는 고른 스틱)

	func value() -> Vector2:
		return (knob - origin) / STICK_RADIUS if active else Vector2.ZERO

	func press(p: Vector2) -> void:
		active = true
		origin = p
		knob = p
		queue_redraw()

	func drag(p: Vector2) -> void:
		knob = origin + (p - origin).limit_length(STICK_RADIUS)
		queue_redraw()

	func release() -> void:
		active = false
		queue_redraw()

	func _draw() -> void:
		var o := origin if active else home
		var k := knob if active else home
		draw_circle(o - global_position, STICK_RADIUS, Color(1, 1, 1, 0.08))
		draw_arc(o - global_position, STICK_RADIUS, 0, TAU, 48, Color(1, 1, 1, 0.85 if hot else 0.3), 5.0 if hot else 2.0, true)
		if zone > 0.0:
			draw_arc(o - global_position, STICK_RADIUS * zone, 0, TAU, 40, Color(1, 1, 1, 0.15), 1.5, true)
		draw_circle(k - global_position, 28, Color(1, 1, 1, 0.35 if active else 0.18))
