## 레이드 화면 위 2D 연출: 히트마커, 데미지 숫자, 피격 방향, 화면 밖 공격자 화살표, 화면 밖 탈출 지점.
## UI라서 무채색만 쓴다. 노드를 만들지 않고 _draw로만 그린다. 좌표는 모두 화면 좌표로 받는다.
extends Control

const MARK_SEC := 0.15
const KILL_SEC := 0.3
const NUM_SEC := 0.6
const NUM_RISE := 24.0
const MAX_NUMS := 12
const DIR_SEC := 0.8
const DIR_ARC := deg_to_rad(40.0)
const EXIT_GAP := 80.0     # 탈출 표시가 캐릭터와 떨어지는 거리
const EDGE := 36.0         # 화면 밖 화살표: 가장자리에서 들어온 거리

var origin := Vector2.ZERO # 캐릭터의 화면 좌표 (매 프레임 갱신). 방향 표시는 모두 여기서 잰다
var numbers := true        # 데미지 숫자 표시 (설정)
var attackers := PackedVector2Array()  # 화면 밖 공격자의 화면 좌표 (매 프레임 갱신)
var exit_area := Rect2()               # 탈출 표시가 움직이는 영역 (버튼 없는 안쪽)
var exit_dir := Vector2.ZERO           # 화면 밖 탈출 지점 쪽 (화면에 보이면 0: 바닥 이름표로 충분하다)
var exit_text := ""
var _marks: Array = []     # {pos, t, kill}
var _nums: Array = []      # {pos, text, t, big}
var _dirs: Array = []      # {angle, t}


## 내가 맞힌 적: 화면 좌표, 피해량, 이번 탄에 죽었는지. 숫자는 체력 막대를 가리지 않게 그 오른쪽에
func hit(pos: Vector2, damage: float, kill: bool) -> void:
	_marks.append({"pos": pos, "t": KILL_SEC if kill else MARK_SEC, "kill": kill})
	if numbers:
		if _nums.size() >= MAX_NUMS:
			_nums.pop_front()
		_nums.append({"pos": pos + Vector2(randf_range(38.0, 52.0), randf_range(-34.0, -14.0)), "text": str(roundi(damage)), "t": NUM_SEC, "big": kill})
	queue_redraw()


## 내가 맞음: from = 총알이 온 쪽 (지도 방향. 지도 +y = 화면 아래)
func hurt(from: Vector2) -> void:
	_dirs.append({"angle": from.angle(), "t": DIR_SEC})
	if _dirs.size() > 4:
		_dirs.pop_front()
	queue_redraw()


func set_origin(p: Vector2) -> void:
	if not p.is_equal_approx(origin):
		origin = p
		queue_redraw()


func set_attackers(points: PackedVector2Array) -> void:
	if points.is_empty() and attackers.is_empty():
		return
	attackers = points
	queue_redraw()


func set_exit(dir: Vector2, text: String) -> void:
	if dir == exit_dir and text == exit_text:
		return
	exit_dir = dir
	exit_text = text
	queue_redraw()


## 화면 밖 target을 가리키는 가장자리 점: center에서 target으로 가는 선이 (안쪽으로 margin만큼 줄인) 화면 사각형과 만나는 곳
static func edge_point(rect: Rect2, center: Vector2, target: Vector2, margin: float) -> Vector2:
	var r := rect.grow(-margin)
	var d := target - center
	var t := INF
	if d.x != 0.0:
		t = minf(t, ((r.end.x if d.x > 0.0 else r.position.x) - center.x) / d.x)
	if d.y != 0.0:
		t = minf(t, ((r.end.y if d.y > 0.0 else r.position.y) - center.y) / d.y)
	return center + d * clampf(t, 0.0, 1.0)


func _process(dt: float) -> void:
	if _marks.is_empty() and _nums.is_empty() and _dirs.is_empty():
		return
	for list in [_marks, _nums, _dirs]:
		for it in list:
			it.t -= dt
		list.assign(list.filter(func(it): return it.t > 0.0))
	queue_redraw()


func _draw() -> void:
	var view := get_viewport_rect()
	for m in _marks:  # 맞은 자리 둘레의 짧은 사선 4개. 처치는 더 크고 굵게
		var r: float = 9.0 if m.kill else 6.0
		var w: float = 3.0 if m.kill else 2.0
		for k in 4:
			var d := Vector2.from_angle(PI / 4.0 + k * PI / 2.0)
			draw_line(m.pos + d * r, m.pos + d * (r + 8.0), Color(1, 1, 1, 0.95), w, true)
	var font := get_theme_default_font()
	for n in _nums:  # 위로 떠오르며 사라진다
		var a: float = n.t / NUM_SEC
		var size: int = 22 if n.big else 17
		var p: Vector2 = n.pos - Vector2(0, NUM_RISE * (1.0 - a))
		var w := font.get_string_size(n.text, HORIZONTAL_ALIGNMENT_LEFT, -1, size).x
		draw_string_outline(font, p - Vector2(w / 2.0, 0), n.text, HORIZONTAL_ALIGNMENT_LEFT, -1, size, 4, Color(0, 0, 0, 0.7 * a))
		draw_string(font, p - Vector2(w / 2.0, 0), n.text, HORIZONTAL_ALIGNMENT_LEFT, -1, size, Color(1, 1, 1, a))
	var ring := minf(view.size.x, view.size.y) * 0.42
	for d in _dirs:  # 캐릭터 둘레의 호: 맞은 방향. 화면 밖으로 나가지 않게 당긴다
		var a: float = d.t / DIR_SEC
		var rim := edge_point(view, origin, origin + Vector2.from_angle(d.angle) * view.size.length(), EDGE)
		draw_arc(origin, minf(ring, origin.distance_to(rim)), d.angle - DIR_ARC / 2.0, d.angle + DIR_ARC / 2.0, 20, Color(1, 1, 1, 0.75 * a), 6.0, true)
	if exit_dir != Vector2.ZERO:  # 속이 빈 꺾쇠 두 개 + 거리
		var from := origin.clamp(exit_area.position, exit_area.end)
		var p := edge_point(exit_area, from, from + exit_dir * view.size.length(), 0.0)
		if p.distance_to(origin) < EXIT_GAP:  # 캐릭터가 그쪽 가장자리에 있다: 겹치지 않게 옆에, 화면 안쪽으로
			var side := exit_dir.orthogonal()
			p = origin + side * (EXIT_GAP if side.dot(exit_area.get_center() - origin) >= 0.0 else -EXIT_GAP)
		for k in 2:
			var tip := p + exit_dir * (10.0 - k * 9.0)
			var s := exit_dir.orthogonal() * 9.0
			draw_polyline(PackedVector2Array([tip - exit_dir * 9.0 + s, tip, tip - exit_dir * 9.0 - s]), Color(1, 1, 1, 0.9 - 0.4 * k), 3.0, true)
		var w := font.get_string_size(exit_text, HORIZONTAL_ALIGNMENT_LEFT, -1, 15).x
		var at := p - exit_dir * (16.0 + w / 2.0) + Vector2(-w / 2.0, 5.0)
		draw_string_outline(font, at, exit_text, HORIZONTAL_ALIGNMENT_LEFT, -1, 15, 4, Color(0, 0, 0, 0.6))
		draw_string(font, at, exit_text, HORIZONTAL_ALIGNMENT_LEFT, -1, 15, Color(1, 1, 1, 0.9))
	for t in attackers:  # 가장자리 삼각형이 공격자 쪽을 가리킨다
		var p := edge_point(view, origin, t, EDGE)
		var f := (t - origin).normalized()
		var s := f.orthogonal()
		var tri := PackedVector2Array([p + f * 12.0, p - f * 6.0 + s * 9.0, p - f * 6.0 - s * 9.0])
		draw_colored_polygon(tri, Color(0, 0, 0, 0.5))
		draw_polyline(tri + PackedVector2Array([tri[0]]), Color(1, 1, 1, 0.9), 2.0, true)

